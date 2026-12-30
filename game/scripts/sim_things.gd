class_name SimThings
extends SimClock
## Things that happen without anyone casting: hazards from house rules, echoes, trails, twins, sandwiches and the hot potion.


const BREW := 92.0  ## How far the potions of a starter reach. Others reach 74.
const BREWED := 50.0  ## What one does. Others do 50, but don't set each other off.
const HEAP := 45.0  ## A starter's potions are never closer together, or a heap of them would finish off anyone.


func _hazards(dt: float) -> void:
	var early := has("lava")
	lava = clampf((clock - sudden_death()) * 16.0, tide(clock) if early else 0.0, H / 2.0 + 10.0)
	if twisted("table"):
		lava = clampf(Twists.EDGE + maxf(0.0, clock - Twists.EDGE_WAITS) * Twists.EDGE_SPEED, lava, H / 2.0 + 10.0)
	if Modes.ball_mode(mode):  # it would swallow the cauldrons
		lava = 0.0
	elif Modes.hat_mode(mode):  # tanks have to come back somewhere, so only the rule brings lava, and not far
		lava = minf(lava, Modes.HAT.lava) if early else 0.0
	var middle := Vector2(W, H) / 2.0
	var hole := has("hole")
	for p in tanks:
		if not p.grounded():
			continue
		if lava > 0.0 and not Rect2(lava, lava, W - 2.0 * lava, maxf(0.0, H - 2.0 * lava)).has_point(p.pos):
			_burn(p, 24.0 * dt)
		if hole and p.pos.distance_to(middle) < HOLE_R:  # swallowed, and spat out again
			_event(Ev.FALL, p.pos, p.c)
			_hurt(p, FALL_HURT, _pusher(p), Why.HOLE)
			if p.alive:
				hole_toss(p, t)
				_event(Ev.SPRING, p.pos, p.c)
	_mind_mines(dt)
	if has("meteor"):
		meteor_t -= dt
		if meteor_t < 0.0:
			meteor_t = randf_range(0.4, 0.8)
			meteors.append({"pos": Vector2(randf_range(60, W - 60), randf_range(60, H - 60)), "t": 1.2})
	if meteors:
		for m in meteors:
			m.t -= dt
			if m.t <= 0.0:
				_explode(m.pos, 64.0, m.get("d", 38.0), m.get("o"), 0, Why.METEOR)
		meteors = meteors.filter(func(m): return m.t > 0.0)
	if has("quake"):
		var before := quake_t
		quake_t -= dt
		if before > QUAKE_WARN and quake_t <= QUAKE_WARN:  # tells guests in which step it comes, so that they fly off when the host's tanks do
			quake_t = QUAKE_WARN - 0.5 / 60.0
			_quake_no = roundi((t + QUAKE_WARN) * 60.0) & 255
			_event(Ev.CRACK, middle, 255, 3, _quake_no)
		if quake_t <= 0.0:
			quake_t = QUAKE_EVERY
			_event(Ev.QUAKE, middle)
			for p in tanks:
				if p.grounded() and p.ward <= 0.0:
					_toss(p, toss_way(_quake_no, p.c) * QUAKE_TOSS)
					_hurt(p, 10.0, null, Why.QUAKE)
	if has("swap"):
		swap_t -= dt
		if swap_t <= 0.0:
			swap_t = 7.0
			var alive := tanks.filter(func(p): return p.alive)
			var spots := alive.map(func(p): return p.pos)
			for i in alive.size():
				alive[i].pos = spots[(i + 1) % spots.size()]
				alive[i].air = 0.0
				_event(Ev.SWAP, alive[i].pos, alive[i].c)


## Potions go off under anyone but whoever dropped them. Those of a starter also go off when their owner shoots them, and one after the other.
func _mind_mines(dt: float) -> void:
	for m in mines.duplicate():
		m.arm -= dt
		if m.arm >= 0.0:
			continue
		if m.has("lit"):
			m.lit -= dt
		if m.get("lit", 1.0) < 0.0 or tanks.any(func(p): return p != m.o and p.grounded() and p.pos.distance_to(m.pos) < p.s.r + 14.0) \
				or m.o.s.brew and bolts.any(func(b): return b.o == m.o and not b.fake and b.pos.distance_squared_to(m.pos) < (b.r + 14.0) * (b.r + 14.0)):
			mines.erase(m)
			if m.o.s.brew:
				for n in mines:
					if n.o == m.o and n.pos.distance_to(m.pos) < BREW + 20.0 and not n.has("lit"):
						n.lit = 0.13
			_explode(m.pos, BREW if m.o.s.brew else 74.0, (BREWED - 10.0 if m.o.s.brew else 40.0) + 10.0 * maxi(1, m.o.s.mine), m.o, 0, Why.POTION)


func _floor_things(dt: float) -> void:
	for e in echoes.duplicate():
		e.t -= dt
		if e.t <= 0.0:
			echoes.erase(e)
			if e.o.alive:  # a stutter comes out wherever its caster is by now
				for c in _casts_from(e.o) if e.has("live") else [[e.pos, e.aim, 1.0, e.flower]]:
					_volley(e.o, c[0], c[1], e.k, e.power * c[2], e.heal, e.casts, c[3])
	for p in tanks:
		if not p.grounded() or not p.s.glue or p.pos.distance_to(p.trail_at) < 44.0:
			continue
		p.trail_at = p.pos
		puddles.append({"pos": p.pos, "o": p, "t": 5.0})
		var own := puddles.filter(func(q): return q.o == p)
		if own.size() > 12:
			puddles.erase(own[0])
	for q in puddles:
		q.t -= dt
		for p in tanks:
			if p == q.o or not p.grounded() or p.ward > 0.0 or mates(p, q.o) or p.pos.distance_to(q.pos) > p.s.r + 18.0:
				continue
			p.slow = maxf(p.slow, 0.6)
			if q.o.s.burn and ph == Ph.FIGHT:
				_burn(p, 52.0 * dt, q.o, Why.with(Why.FIRE, "Burning Rubber"))
	puddles = puddles.filter(func(q): return q.t > 0.0)
	for d in twins.duplicate():
		d.t -= dt
		if d.t <= 0.0:
			twins.erase(d)
		elif tanks.any(func(p): return p != d.o and p.grounded() and not mates(p, d.o) and p.pos.distance_to(d.pos) < p.s.r + 20.0):
			_pop_twin(d)
	_mind_gnomes(dt)
	_mind_bowls(dt)
	_mind_flowers(dt)
	_tick_ghosts(dt)
	if has("snack"):
		_serve(dt)
	if has("star"):
		_shine(dt)
	if has("blood"):
		for p in tanks:
			if p.alive:
				_burn(p, 3.0 * dt, null, Why.BLOOD)
	if has("potato"):
		_tick_potato(dt)


## Somewhere on the open floor with this much room around it, or Vector2.INF if it can't find a place. Never where a door or
## a keg can come back or the floor can drop out, or nobody could reach it later.
func _clear_spot(room := 34.0) -> Vector2:
	var walls := live_walls(map, broken, t) + Maps.every_solid(map).filter(func(w): return w.gate or w.keg)
	var edge := lava + 36.0 + room
	if edge > H / 2.0 - 10.0:
		return Vector2.INF
	for i in 12:
		var at := Vector2(randf_range(edge, W - edge), randf_range(edge, H - edge))
		if not walls.any(func(w): return w.touches(at, room)) and not Maps.over_gap(map, at, room - 8.0, -1.0, ~0) and not (has("hole") and at.distance_to(Vector2(W, H) / 2.0) < 110.0):
			return at
	return Vector2.INF


func _shine(dt: float) -> void:
	star_t -= dt
	if star_t <= 0.0:
		star_t = randf_range(3.0, 5.0)
		var spot := _clear_spot() if stars.size() < 2 else Vector2.INF
		if spot != Vector2.INF:
			stars.append(spot)
	for at in stars.duplicate():
		for p in tanks:
			if p.alive and not p.star and p.air <= 0.0 and p.pos.distance_to(at) < p.s.r + 18.0:
				stars.erase(at)
				p.star = true
				_event(Ev.STAR, at, p.c)
				break


## Chicken Soup: the first hurt tank to drive over a bowl gets it. With Second Helping it also puts its owner's hat back on.
func _mind_bowls(dt: float) -> void:
	for b in bowls:
		b.t -= dt
		for p in tanks:
			var hatless: bool = p == b.o and p.s.helping > 0 and p.hats < p.s.hats
			if b.t <= 0.0 or not p.grounded() or p.hp >= p.s.hp and not hatless or p.pos.distance_to(b.pos) > p.s.r + 18.0:
				continue
			b.t = 0.0
			p.hp = minf(p.s.hp, p.hp + b.heal)
			if hatless:
				p.hats += 1
			_event(Ev.HEAL, p.pos, p.c)
	bowls = bowls.filter(func(b): return b.t > 0.0)


func _mind_gnomes(dt: float) -> void:
	for p in tanks:
		if not p.alive or not p.s.gnome:
			continue
		p.gnome_t -= dt
		if p.gnome_t <= 0.0 and p.air <= 0.0:
			p.gnome_t = 3.5 if p.s.party else 6.0 / p.s.gnome
			if _over_gap(p.pos, 0.0, t):
				continue
			gnomes.append({"pos": p.pos, "o": p, "t": 11.0, "cd": 1.0})
			_event(Ev.GNOME, p.pos, p.c, 0)
			var own := gnomes.filter(func(g): return g.o == p)
			if own.size() > maxi(3 if p.s.party else 1, p.s.gnome):
				gnomes.erase(own[0])
	for g in gnomes:
		g.t -= dt
		g.cd -= dt
		if tanks.any(func(p): return p != g.o and p.grounded() and not mates(p, g.o) and p.pos.distance_to(g.pos) < p.s.r + 14.0):
			g.t = -1.0
		if g.t <= 0.0:
			_event(Ev.GNOME, g.pos, g.o.c, 2)
			continue
		if g.o.s.party and g.o.alive and g.o.pos.distance_to(g.pos) < 110.0:
			g.o.hp = minf(g.o.s.hp, g.o.hp + 8.0 * dt)
		if g.cd <= 0.0:
			var prey := _prey(g.o, g.pos, 360.0)
			if prey == Vector2.INF:
				g.cd = 0.2
				continue
			g.cd = 1.3
			var a: float = g.pos.angle_to_point(prey) + randf_range(-0.08, 0.08)
			var b := _bolt(g.o, g.pos + Vector2.from_angle(a) * 14.0, a, _plain)
			b.d = 13.0 if g.o.s.party else 9.0 + g.o.s.gnome
			b.r *= 0.75
			b.safe = true
			bolts.append(b)
			_event(Ev.GNOME, g.pos, g.o.c, 1)
	gnomes = gnomes.filter(func(g): return g.t > 0.0)


## Room Service: one sandwich at a time, about as far from everyone.
func _serve(dt: float) -> void:
	snack_t -= dt * float(snacks.is_empty())
	if snack_t <= 0.0 and snacks.is_empty():
		var best := Vector2.INF
		var least := INF
		for i in 10:
			var spot := _clear_spot()
			var far := tanks.filter(func(p): return p.alive).map(func(p): return p.pos.distance_to(spot)) if spot != Vector2.INF else []
			if far and far.max() - far.min() * 0.8 < least:
				least = far.max() - far.min() * 0.8
				best = spot
		if best != Vector2.INF:
			snacks.append(best)
			snack_t = 4.0
	for at in snacks.duplicate():
		for p in tanks:
			if p.grounded() and p.pos.distance_to(at) < p.s.r + 18.0:
				snacks.erase(at)
				p.hp = p.s.hp if p.c != boss else minf(p.s.hp, p.hp + 60.0)
				p.tally.snacks += 1
				_event(Ev.SNACK, at, p.c)
				break


func _tick_potato(dt: float) -> void:
	potato_t -= dt
	potato_wait -= dt
	if potato and (not potato.alive or not tanks.has(potato)):  # the holder is gone: someone else gets a fresh one
		potato = null
		potato_t = 1.5
	if potato_t > 0.0:
		return
	if potato:
		var p := potato
		potato = null
		potato_t = 1.5
		p.tally.potions += 1
		_explode(p.pos, 120.0, 30.0, potato_by, 0, Why.POTATO)
		_hurt(p, 30.0, potato_by, Why.POTATO)
		return
	var alive := tanks.filter(func(p): return p.alive and p.haunt <= 0.0)
	if alive:
		potato = alive.pick_random()
		potato_by = null
		potato_t = FUSE
		potato_wait = 0.5
		_event(Ev.POTATO, potato.pos, potato.c)


## What else happens when a tank wards.
func _ward_extras(p: Tank) -> void:
	_send_souls(p)
	if p.s.runaway:
		_let_roll(p)
	if p.s.feedback:
		_feed_back(p)
	if p.s.hard and p.s.truck:
		rink.paint(p.pos, map, FROST)
		_event(Ev.SHOCK, p.pos, p.c, roundi(FROST))
	if p.s.vanish:
		_vanish(p)
	if p.s.cooker:
		_explode(p.pos, 130.0, 50.0, p, p.s.freeze, Why.with(Why.WARD, "Pressure Cooker"))
	if p.s.mend:
		_mend(p)
	if p.s.payback > 1.0:
		p.pay = 2.0 if p.s.revenge else 4.0
	if p.s.space or p.s.snap:
		_event(Ev.SHOCK, p.pos, p.c, AROUND)
	for q in tanks:
		if q == p or not q.alive or q.out_of_reach() or q.ward > 0.0 or mates(p, q) or p.pos.distance_to(q.pos) > AROUND + q.s.r:
			continue
		if p.s.space:
			q.vel += p.pos.direction_to(q.pos) * p.s.space
		if p.s.snap:
			q.slow = maxf(q.slow, p.s.snap)
			if p.s.freezer:
				q.ice = maxf(q.ice, 1.0)
		if p.s.lost:
			_event(Ev.HIT, q.pos, p.c)
			_hurt(q, 18.0, p, Why.with(Why.WARD, "Get Lost"))
	if p.s.lost:
		for b in bolts:
			if b.o != p and not mates(p, b.o) and b.pos.distance_to(p.pos) < AROUND + b.r and not b.orbiting:
				_take_over(b, p, p.pos.direction_to(b.pos))
	if p.s.blink:
		_blink(p)


## Zaps a tank ahead, the way it is driving or else aiming, to the first good spot: not in a wall, over a gap or in the lava.
func _blink(p: Tank) -> void:
	var way := p.vel.normalized() if p.vel.length() > 60.0 else Vector2.from_angle(p.aim)
	var walls := live_walls(map, broken, t)
	var rim: float = lava + p.s.r + 2.0
	for k in [1.0, 1.15, 0.85, 1.3, 0.7]:
		var at: Vector2 = p.pos + way * p.s.blink * k
		if has("wrap"):
			at = _keep_in(at, 0.0, true)
		elif not Rect2(rim, rim, W - 2.0 * rim, maxf(0.0, H - 2.0 * rim)).has_point(at):
			continue
		if _over_gap(at, 4.0, t) or walls.any(func(w): return w.touches(at, p.s.r + 1.0)) or tanks.any(func(q): return q != p and q.alive and q.pos.distance_to(at) < p.s.r + q.s.r):
			continue
		_event(Ev.SWAP, p.pos, p.c)
		if p.s.gift:
			for i in 3:
				_drop_mine(p, _keep_in(p.pos + Vector2.from_angle(i * TAU / 3.0) * 30.0, 20.0, false), 0.4)
		p.pos = at
		_event(Ev.SWAP, p.pos, p.c)
		return
