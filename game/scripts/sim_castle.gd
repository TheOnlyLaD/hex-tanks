class_name SimCastle
extends SimClass
## Rolling Castle: the ward button holds up a shield for as long as you like. It catches bolts, and casting throws it. It bounces
## from tank to tank, harder for every bolt it caught, and flies home. What the shield covers is in sim_bolts.gd: guards().

const SHOVE_BALL := 300.0    ## The speed a thrown one gives a ball in Cauldron Ball.
const SHIELD := 15.0         ## Its radius in the air.
const PER_CATCH := 6.0       ## How much harder it hits for every bolt it caught. Without any it does s.bash.
const MOST_CAUGHT := 8       ## Bolts it remembers.
const SHIELD_PACE := 640.0
const HOME_PACE := 700.0
const DASH_PACE := 1050.0    ## Good Dog.
const PAIR := 0.13           ## How far apart a Round Table's two shields leave, each way.
const SKIPS := 2             ## Tanks and walls it bounces off before it turns around.
const SEEK := 430.0          ## How far it looks for the next tank.
const OUT := 1.2             ## Seconds until it turns around anyway.
const TAP := 0.3             ## Seconds a shield stays up after a short press.


## The buttons of a castle, instead of a ward.
func _tend(p: Tank, dt: float) -> void:
	p.guard_t -= dt
	if p.wards > p.used_wards:
		p.used_wards = p.wards
		p.guard_t = TAP
		if p.s.dog:
			for b in shields:
				if b.o == p and not b.dash and b.age > 0.1:
					b.home = true
					b.dash = true
					b.hit.clear()
					_event(Ev.HURL, b.pos, p.c, 1)
	var up: bool = p.shields > 0 and p.fumble <= 0.0 and (p.hold or p.guard_t > 0.0)
	if up and not p.guard:
		_event(Ev.GUARD, p.pos, p.c)
		if p.ward_cd <= 0.0:  # whatever else a ward does
			p.ward_cd = p.s.ward_cd
			_ward_extras(p)
	p.guard = up


## A bolt flew into the shield. Returns whether it is still flying: Hall of Mirrors sends it back, and two more with it.
func _catch(b: Bolt, p: Tank, born: Array[Bolt]) -> bool:
	if not b.fake:
		p.caught = mini(MOST_CAUGHT, p.caught + 1)
	_event(Ev.CATCH, b.pos, p.c, p.caught)
	if p.s.sip and not b.fake:
		p.hp = minf(p.s.hp, p.hp + p.s.sip)
		_event(Ev.HEAL, p.pos, p.c)
	if p.s.mend:
		_mend(p)
	if not p.s.mirror or b.fake:
		return false
	var n := p.pos.direction_to(b.pos)
	b.pos = p.pos + n * (p.s.r + 22.0 + b.r)
	_take_over(b, p, n)
	if b.mirrored > 1:  # as for a ward: two mirrors must not fill the arena
		return true
	b.mirrored += 1
	for a in [-0.35, 0.35]:
		var c := b.copy()
		c.id = _next_bolt()
		c.vel = b.vel.rotated(a)
		c.stuck = b.stuck
		born.append(c)
	return true


func _hurl(p: Tank) -> void:
	var pair: bool = p.s.castle > 1 and p.shields > 1  # a Round Table throws two, but only the first has what the shield caught
	if pair:
		_throw_shield(p, p.aim + PAIR, false)
	_throw_shield(p, p.aim - PAIR * float(pair), true)
	p.caught = 0
	p.guard = false
	p.cd = maxf(p.s.rate, 0.6)
	p.idle = 0.0
	p.vanish = 0.0
	p.shown = SHOWN
	_event(Ev.HURL, p.pos + Vector2.from_angle(p.aim) * p.s.r, p.c)


func _throw_shield(p: Tank, way: float, loaded: bool) -> void:
	var b := Shield.new()
	b.o = p
	b.pos = p.pos
	b.vel = Vector2.from_angle(way) * SHIELD_PACE
	b.skips = SKIPS + p.s.edges
	b.caught = p.caught if loaded else 0
	b.d = p.s.bash + PER_CATCH * b.caught
	if p.star and loaded:
		b.d *= 3.0
		p.star = false
	if p.pay > 0.0 and loaded:
		b.d *= p.s.payback * (0.8 if p.s.revenge else 1.0)
		if not p.s.revenge:
			p.pay = 0.0
	shields.append(b)
	p.shields -= 1


func _move_shields(dt: float) -> void:
	if shields.is_empty():
		return
	var walls := live_walls(map, broken, t)
	var out: Array[Shield] = []
	for b in shields:
		if _fly(b, dt, walls):
			out.append(b)
	shields = out


## Moves one shield. Returns whether it is still out.
func _fly(b: Shield, dt: float, walls: Array) -> bool:
	var p := b.o
	b.age += dt
	if not p.alive:
		_event(Ev.FIZZ, b.pos, p.c)
		return false
	if not b.home and b.age > OUT:
		b.home = true
	if b.home:  # through walls, and only a dashing one hurts anyone
		b.vel = b.pos.direction_to(p.pos) * (DASH_PACE if b.dash else HOME_PACE)
		if b.pos.distance_to(p.pos) < p.s.r + SHIELD + b.vel.length() * dt:
			p.shields = mini(p.s.castle, p.shields + 1)
			_event(Ev.HOME, p.pos, p.c)
			return false
	b.pos += b.vel * dt
	if not b.home:
		_skip_off(b, walls)
	if not b.home or b.dash:
		_shield_hits(b)
	return true


## Off walls and the edge of the arena.
func _skip_off(b: Shield, walls: Array) -> void:
	var box := Rect2(0, 0, W, H).grow(-SHIELD)
	var out := b.pos.clamp(box.position, box.end) - b.pos
	for w: Maps.Solid in walls:
		if out == Vector2.ZERO and not broken >> w.i & 1:
			out = w.push(b.pos, SHIELD)
			if out != Vector2.ZERO:
				_chip(w, b.o)
	if out == Vector2.ZERO:
		return
	b.pos += out
	if b.vel.dot(out) < 0.0:
		b.vel = b.vel.bounce(out.normalized())
	b.hit.clear()
	_event(Ev.TICK, b.pos, b.o.c, 1)
	_use_skip(b)


func _use_skip(b: Shield) -> void:
	b.skips -= 1
	b.home = b.home or b.skips < 0


func _shield_hits(b: Shield) -> void:
	var p := b.o
	if balls and not b.home and _swat_ball(b.pos, SHIELD, b.vel.normalized() * SHOVE_BALL, p):
		b.home = true
		return
	for d in twins.duplicate():
		if d.o != p and not mates(d.o, p) and d.pos.distance_to(b.pos) < 20.0 + SHIELD:
			_pop_twin(d)
	for q in tanks:
		if q == p or not q.alive or mates(p, q) or b.hit.has(q):
			continue
		for d: Tank in q.doubles.duplicate():
			if d.air <= 0.0 and d.pos.distance_to(b.pos) < d.s.r + SHIELD:
				_pop_double(q, d, p)
		if q.out_of_reach() or q.pos.distance_to(b.pos) > q.s.r + SHIELD:
			continue
		b.hit.append(q)
		var gap := b.pos - q.pos
		if q.ward > 0.0 or blocks(q, gap) or guards(q, gap):
			_event(Ev.CLANG, b.pos, p.c)
			b.home = true
			return
		_event(Ev.HIT, b.pos, p.c, 2, q.c)
		q.vel += b.vel.normalized() * 380.0
		_hurt(q, b.d * _share(q, p), p, Why.SHIELD)
		if p.s.change and b.caught:  # it only has them once
			_pour_out(b)
		b.d *= 0.85
		if b.dash:
			continue
		_use_skip(b)
		var next := _next_for(b)
		if next:
			b.vel = b.pos.direction_to(next.pos + next.vel * 0.2) * SHIELD_PACE
		else:
			b.home = true
		return


func _next_for(b: Shield) -> Tank:
	var out: Tank = null
	var best := SEEK
	for q in tanks:
		if q != b.o and q.alive and q.air <= 0.0 and not mates(q, b.o) and not b.hit.has(q) and not unseen(q, b.pos) and q.pos.distance_to(b.pos) < best:
			best = q.pos.distance_to(b.pos)
			out = q
	return out


## Loose Change: the bolts it caught, in a ring.
func _pour_out(b: Shield) -> void:
	var n := b.caught + 3
	var turn := randf() * TAU
	_event(Ev.SPILL, b.pos, b.o.c, n)
	for i in n:
		var c := _bolt(b.o, b.pos, turn + i * TAU / n, _plain)
		c.d = 11.0
		c.life = 0.7
		c.safe = true
		c.why = Why.SHIELD
		bolts.append(c)
	b.caught = 0
