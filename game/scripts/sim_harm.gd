class_name SimHarm
extends SimState
## Damage, explosions, and what happens to whoever is hit.

const BODY_REACH := 340.0     ## How close a bodyguard has to be.
const BODY_SOFT := 0.5        ## How much of the damage it takes over it feels.
const BOWL := 8.0             ## Seconds a bowl of Chicken Soup stays, and how many one tank can have lying around.
const MOST_BOWLS := 4
const KICKED := 760.0         ## How hard a Kick Me Sign sends a tank off.
const LEAP := 230.0          ## How far Jumpy Springs carry a tank that is driving when it is hit, in units a second,
const LEAP_AGAIN := 1.0      ## and seconds until they can do it again.
const SHOW_BACK := 3.5       ## Seconds until popped doubles are back.
const RABBIT := {"dmg": 24.0, "bs": 300.0, "br": 11.0, "homing": 5.0, "boom": 55.0, "bounce": 6, "life": 3.2}  ## A bolt that chases, bounces and explodes.


var _shouldering := false


func _bolt(o: Tank, at: Vector2, a: float, s: Dictionary) -> Bolt:
	var b := Bolt.new()
	b.id = _next_bolt()
	b.o = o
	b.pos = at
	b.vel = Vector2.from_angle(a) * float(s.bs)
	b.s = s
	b.r = s.br
	b.d = s.dmg
	b.life = s.life
	b.bounces = s.bounce
	return b


## A burst of bolts out of a tank. They wait in _pending so the bolt list isn't changed while it is walked.
func _ring(p: Tank, n: int, dmg: float) -> void:
	var s := _plain
	var turn := randf() * TAU
	for i in n:
		var a := turn + i * TAU / n
		var b := _bolt(p, p.pos + Vector2.from_angle(a) * (p.s.r + 12.0), a, s)
		b.vel *= 0.75
		b.d = dmg
		b.safe = true
		b.life *= 0.7
		_pending.append(b)


## Stats for things that a class throws: those of a bare tank, with `with` on top. Made once a round.
func _special(what: String, with: Dictionary) -> Dictionary:
	if not _specials.has(what):
		_specials[what] = _plain.duplicate()
		_specials[what].merge(with, true)
	return _specials[what]


## You hurt yourself and your teammate half as much as anyone else.
func _share(p: Tank, by: Tank) -> float:
	return 0.5 if p == by or mates(p, by) else 1.0


func _explode(at: Vector2, r: float, dmg: float, o: Tank, freeze := 0, why: int = Why.BOOM) -> void:
	if why != Why.KEG:  # that has an event of its own
		_event(Ev.BOOM, at, roundi(r), freeze, o.c + 1 if o else 0)  # whose it was, for spells_view.gd
	_light_near(at, r, o)
	if why == Why.BOOM and freeze:
		why = Why.with(why, "Snow Globe")
	elif why == Why.BOOM and o and o.s.orbit:
		why = Why.with(why, "Ring of Ruin")
	if balls:
		_blow_balls(at, r, dmg, o)
	_shake_wagons(at, r, dmg, o)
	for p in tanks:
		var d := p.pos.distance_to(at)
		if p == o and (p.s.orbit or p.s.soup or why == Why.TIME or p.s.brew and why == Why.POTION or why == Why.WAGON or p.c == boss):  # your own ring or potions never hurt you, nor a boss its own attacks
			continue
		if not p.alive or p.out_of_reach() or p.ward > 0.0 or d > r + p.s.r:
			continue
		if freeze and p != o and not mates(p, o):
			p.ice = maxf(p.ice, 1.1)
		var k: float = 1.0 - 0.5 * d / (r + p.s.r)
		p.vel += at.direction_to(p.pos) * 260.0 * k
		_hurt(p, dmg * k * _share(p, o), o, why)
	for p in tanks:
		if p.doubles and p != o and not mates(p, o):
			for d: Tank in p.doubles.duplicate():
				if d.air <= 0.0 and d.ward <= 0.0 and d.pos.distance_to(at) < r + d.s.r:
					_pop_double(p, d, o)


## Sets a keg off, `late` seconds from now.
func _light(i: int, by: Tank) -> void:
	if ph == Ph.FIGHT and not broken >> i & 1 and not fuses.has(i):
		fuses[i] = [t + KEG_WARN - 0.5 / 60.0, by]  # half a step early, or rounding decides in which step it blows
		_event(Ev.CRACK, Maps.spec(map, i).at, i, 2, roundi((t + KEG_WARN) * 60.0) & 255)


func _light_near(at: Vector2, r: float, by: Tank) -> void:
	if Maps.explosive(map):
		for i in Maps.LIST[map].solids.size():
			var e := Maps.spec(map, i)
			if e.has("keg") and e.at.distance_to(at) < r + e.keg:
				_light(i, by)


func _burn_fuses() -> void:
	for i: int in fuses.keys():
		if t < fuses[i][0]:
			continue
		var by: Tank = fuses[i][1]
		fuses.erase(i)
		if Maps.spec(map, i).has("gun"):
			if not broken >> i & 1:
				_shoot_gun(i, by)
		else:
			_blow_keg(i, by)


func _shoot_gun(i: int, by: Tank) -> void:
	var way: Vector2 = Maps.spec(map, i).gun
	var b := _bolt(by, Maps.gun_line(map, i)[0], way.angle(), _special("gun", GUN_SHOT))
	b.hot = true
	b.why = Why.GUN
	_pending.append(b)
	_event(Ev.GUN, b.pos, i, by.c)


func _blow_keg(i: int, by: Tank) -> void:
	var at: Vector2 = Maps.spec(map, i).at
	broken |= 1 << i
	rising[i] = t + KEG_BACK
	_event(Ev.KEG, at, i, by.c if by else 0)
	_explode(at, Maps.KEG_REACH, KEG_HURT, by, 0, Why.KEG)
	for p in tanks:
		if p.alive and p.ward <= 0.0 and p.c != boss:
			keg_throw(p, at)


## `why` is a cause from why.gd, for the knockout if this is one.
func _hurt(p: Tank, d: float, by: Tank, why: int = Why.BOLT) -> void:
	if not p.alive or ph != Ph.FIGHT or p.deep > 0.0:
		return
	if p.haunt > 0.0:
		_pop_ghost(p, by)
		return
	if p.bubble and d > 4.0:
		p.bubble = false
		p.bubble_t = 7.0 / p.s.bubble
		_event(Ev.BUBBLE, p.pos, p.c)
		if p.s.popstar:
			_ring(p, 10, 14.0)
		return
	if d > 4.0 and by and by.haunt > 0.0 and by.alive and by != p and not mates(p, by):
		_rise(by, p)
		if not p.alive or p.haunt > 0.0:
			return
	if d > 4.0 and by and by != p:
		if p.sign > 0.0:
			d *= 1.0 + p.sign
			p.sign = 0.0
			_event(Ev.KICK, p.pos, p.c)
			if by.s.swift and p.grounded():
				_toss(p, by.pos.direction_to(p.pos) * 620.0)
			else:
				p.vel += by.pos.direction_to(p.pos) * KICKED
		if p.s.smoke and t >= p.smoke_t:
			p.smoke_t = t + 4.0
			_vanish(p)
	if by and by.s.scoop and p.ground == Rink.SLIPS:
		d *= 1.0 + by.s.scoop
	if by:
		d *= custom.damage / 100.0
	d = _shoulder(p, d, by, why)
	p.shown = SHOWN
	p.tally.taken += d
	if by and by != p:
		p.shover = by
		p.shoved_t = t
	if by == p:
		p.tally["self"] += d
	if p.c == boss and by and by != p:
		boss_harm[by.c] = boss_harm.get(by.c, 0.0) + minf(d, p.hp)
	p.hp -= d
	if Why.cause(why) in [Why.KEG, Why.GUN, Why.GAP, Why.TRAIN]:
		map_harm += d
		map_kills += int(p.hp <= 0.0)
	if p.s.quill and d > 4.0 and t > p.quill_t:
		p.quill_t = t + 0.5
		_ring(p, p.s.quill, 15.0)
		if p.s.cactus:
			p.hp += 3.0
	_after_hurt(p, d, by)
	if by and by.s.train and by != p and d > 4.0 and not mates(p, by):
		_couple(by)
	if not p.alive or p.haunt > 0.0:  # what it did to someone else has come back to it
		return
	if p.s.jumpy and d > 4.0 and p.hp > 0.0 and by and by != p and t >= p.leap_t and p.grounded():
		p.leap_t = t + LEAP_AGAIN
		_toss(p, p.move.limit_length(1.0) * LEAP)
		_event(Ev.SPRING, p.pos, p.c)
		_take_off(p)
	if p.hp > 0.0:
		if p.rival >= 0 and p.hp < p.s.hp * 0.3 and p.hp + d >= p.s.hp * 0.3:
			_say(p, Rivals.Say.HURT, 0.4)
		return
	if p.lives > 0:
		p.lives -= 1
		p.hp = p.s.hp * 0.5 if p.s.council or twisted("again") else minf(25.0, p.s.hp)
		p.ward = 0.5
		_event(Ev.SPARE, p.pos, p.c, p.s.council)
		if p.s.council:
			_explode(p.pos, 150.0, 30.0, p, 0, Why.with(Why.BOOM, "Wizard Council"))
		return
	p.fell = why
	if not _pass_on(p, by):
		_fizzle(p, by, why)


## Part of the damage goes to a teammate with a Bodyguard card who is close, and hurts it less. Returns what is left.
func _shoulder(p: Tank, d: float, by: Tank, why: int) -> float:
	if d <= 4.0 or _shouldering:
		return d
	for q in tanks:
		if q.s.body > 0.0 and mates(p, q) and q.alive and q.haunt <= 0.0 and q.ward <= 0.0 and p.pos.distance_to(q.pos) < BODY_REACH:
			_shouldering = true  # two bodyguards don't pass it back and forth
			_hurt(q, d * q.s.body * BODY_SOFT, by, why)
			_shouldering = false
			return d * (1.0 - q.s.body)
	return d


## Out for this round.
func _fizzle(p: Tank, by: Tank, why: int = Why.BOLT) -> void:
	p.alive = false
	p.hp = 0.0
	var foe := by if by != p else null
	p.killer = foe
	p.sore_t = t + 1.0
	var times := 0
	if foe:
		if not mates(foe, p):
			foe.tally.kills += 1
		var key := "%s>%s" % [foe.id, p.id]
		_feud[key] = _feud.get(key, 0) + 1
		times = _feud[key]
		if foe.bot and foe.rival >= 0:
			_say(foe, Rivals.Say.GOTCHA, 0.6)
		elif foe.bot and randf() < 0.4:
			foe.taunts += 1
			foe.taunt_kind = randi() % Cards.TAUNTS.size()
	if foe and p.c == wanted and foe.alive:
		wanted = -1
		foe.hp = maxf(foe.hp, foe.s.hp)
		foe.star = true
		_event(Ev.BOUNTY, foe.pos, foe.c, p.c)
	_event(Ev.WHY, p.pos, p.c, Why.cause(why), Why.fusion(why) + 1)
	_event(Ev.DIE, p.pos, p.c, foe.c if foe else 255, times)
	if has("burst"):
		_ring(p, 14, 22.0)


## A rival says something, `often` of the times.
func _say(p: Tank, what: Rivals.Say, often: float) -> void:
	if p.bot and p.rival >= 0 and randf() < often:
		p.taunts += 1
		p.taunt_kind = Rivals.taunt(p.rival, what)


func _burn(p: Tank, d: float, by: Tank = null, why: int = Why.LAVA) -> void:
	p.quill_t = maxf(p.quill_t, t + 0.1)
	_hurt(p, d, by, why)


func _drop_mine(p: Tank, at: Vector2, arm: float) -> void:
	if _over_gap(at):
		return
	mines.append({"pos": at, "o": p, "arm": arm})
	var own := mines.filter(func(m): return m.o == p)
	if own.size() > maxi(6 if p.s.soup else 5 if p.s.brew else 3, 3 * p.s.mine):
		mines.erase(own[0])


## Whoever just hit this tank gets the credit for what it is knocked into.
func _pusher(p: Tank) -> Tank:
	return p.shover if t - p.shoved_t < SHOVED and tanks.has(p.shover) else null


## What else happens when a tank hops. In sim_drive.gd.
func _take_off(_p: Tank) -> void:
	pass


## A Second Hat flies off when a ward catches something, and the next ward is ready at once. The hats come back after a while.
func _tip_hat(p: Tank) -> void:
	if p.hats > 0 and p.ward_cd > 0.0:
		p.hats -= 1
		p.ward_cd = 0.0
		p.hats_t = p.s.ward_cd
		_event(Ev.TIP, p.pos, p.c, p.hats)


## A bowl of soup from a ward, or from a bolt it caught. It lands behind the tank, seen from where that aims.
func _mend(p: Tank) -> void:
	if bowls.filter(func(b): return b.o == p).size() >= MOST_BOWLS:
		return
	var walls := live_walls(map, broken, t)
	var rim := lava + 30.0
	var at := p.pos
	for i in 8:
		var to := p.pos + Vector2.from_angle(p.aim + PI + randf_range(-1.0, 1.0) * (1.0 + i * 0.3)) * randf_range(75.0, 120.0)
		if Rect2(rim, rim, W - 2.0 * rim, maxf(0.0, H - 2.0 * rim)).has_point(to) and not _over_gap(to, 12.0) and not walls.any(func(w): return w.touches(to, 22.0)):
			at = to
			break
	bowls.append({"pos": at, "o": p, "t": BOWL, "heal": p.s.mend})


## Makes a bolt `p`'s own and sends it off along `n`.
func _take_over(b: Bolt, p: Tank, n: Vector2) -> void:
	b.vel = n * maxf(320.0, b.vel.length()) * 1.15
	b.sent = b.o != p
	b.rico = 0
	b.why = 0
	b.o = p
	b.hot = false
	b.safe = false
	b.home = 0
	b.age = 0.1
	b.hang = 0.0  # or it would hang on, and then fly the way it came
	b.turn_t = b.age
	b.stuck = 2 if b.stuck else 0
	b.bend_t = 0.0
	p.tally.reflect += 1
	_event(Ev.REFLECT, b.pos, p.c)


func _pass_potato(to: Tank, from: Tank) -> void:
	if potato_wait > 0.0 or not to.alive or not potato:
		return
	potato = to
	potato_by = from
	potato_wait = 0.7
	potato_t = maxf(potato_t, 1.2)  # always a moment to do something about it
	_event(Ev.POTATO, to.pos, to.c)


## One of `p`'s doubles is gone. `by` is who did it, if anyone.
func _pop_double(p: Tank, d: Tank, by: Tank) -> void:
	if not p.doubles.has(d):
		return  # its own rabbit's explosion got there first
	p.doubles.erase(d)
	p.show_t = SHOW_BACK
	_event(Ev.DOUBLE, d.pos, p.c)
	if p.s.rabbit and by and by != p and by.alive:
		var b := _bolt(p, d.pos, d.pos.angle_to_point(by.pos) + randf_range(-0.9, 0.9), _special("rabbit", RABBIT))
		b.kind = Kind.RABBIT
		b.mark = by
		b.safe = true
		_pending.append(b)


func _pop_twin(d: Dictionary) -> void:
	twins.erase(d)
	if d.o.s.trojan:
		_explode(d.pos, 115.0, 60.0, d.o, 0, Why.with(Why.BOOM, "Trojan Tank"))
	else:
		_event(Ev.FIZZ, d.pos, d.o.c)


# --- in sim_party.gd ---

func _after_hurt(_p: Tank, _d: float, _by: Tank) -> void:
	pass


# --- in sim_grave.gd ---

func _couple(_p: Tank) -> void:
	pass  # in sim_rail.gd, and the next one


func _shake_wagons(_at: Vector2, _r: float, _d: float, _by: Tank) -> void:
	pass


func _pull_soul(_p: Tank, _from: Tank) -> void:
	pass


func _send_souls(_p: Tank) -> void:
	pass


func _soul_hit(_p: Tank, _q: Tank, _d: float) -> void:
	pass


## In sim_floor.gd.
func _splat(_b: Bolt) -> void:
	pass


func _pass_on(_p: Tank, _by: Tank) -> bool:
	return false


func _pop_ghost(_p: Tank, _by: Tank) -> void:
	pass


func _rise(_p: Tank, _q: Tank) -> void:
	pass


# --- in sim_ball.gd ---

## Whether a bolt has hit a ball, which pushes it.
func _hits_ball(_b: Bolt) -> bool:
	return false


## Whether something solid of this size, thrown or swung by a tank, has hit a ball and pushed it.
func _swat_ball(_at: Vector2, _r: float, _push: Vector2, _by: Tank) -> bool:
	return false


func _blow_balls(_at: Vector2, _r: float, _dmg: float, _by: Tank) -> void:
	pass


## A tank landed from a hop.
func _stomp_balls(_p: Tank) -> void:
	pass
