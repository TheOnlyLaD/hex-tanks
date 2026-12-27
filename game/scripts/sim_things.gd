class_name SimThings
extends SimBolts
## Things that happen without anyone casting: hazards from house rules, echoes, trails, twins, sandwiches and the hot potion.


func _hazards(dt: float) -> void:
	var early := has("lava")
	lava = clampf((clock - (3.0 if early else SUDDEN_DEATH)) * (11.0 if early else 16.0), 0.0, H / 2.0 + 10.0)
	if Modes.hat_mode(mode):  # tanks have to come back somewhere, so only the rule brings lava, and not far
		lava = minf(lava, Modes.HAT.lava) if early else 0.0
	var middle := Vector2(W, H) / 2.0
	var hole := has("hole")
	for p in tanks:
		if not p.alive or p.air > 0.0:
			continue
		if lava > 0.0 and not Rect2(lava, lava, W - 2.0 * lava, maxf(0.0, H - 2.0 * lava)).has_point(p.pos):
			_burn(p, 24.0 * dt)
		if hole and p.pos.distance_to(middle) < 34.0:
			_burn(p, 30.0 * dt)
	for m in mines.duplicate():
		m.arm -= dt
		if m.arm < 0.0 and tanks.any(func(p): return p != m.o and p.alive and p.air <= 0.0 and p.pos.distance_to(m.pos) < p.s.r + 14.0):
			mines.erase(m)
			_explode(m.pos, 74.0, 40.0 + 10.0 * maxi(1, m.o.s.mine), m.o)
	if has("meteor"):
		meteor_t -= dt
		if meteor_t < 0.0:
			meteor_t = randf_range(0.4, 0.8)
			meteors.append({"pos": Vector2(randf_range(60, W - 60), randf_range(60, H - 60)), "t": 1.2})
	if meteors:
		for m in meteors:
			m.t -= dt
			if m.t <= 0.0:
				_explode(m.pos, 64.0, m.get("d", 38.0), m.get("o"))
		meteors = meteors.filter(func(m): return m.t > 0.0)
	if has("quake"):
		quake_t -= dt
		if quake_t <= 0.0:
			quake_t = QUAKE_EVERY
			_event(Ev.QUAKE, middle)
			for p in tanks:
				if p.alive and p.air <= 0.0 and p.ward <= 0.0:
					p.vel += Vector2.from_angle(randf() * TAU) * 480.0
					p.slow = maxf(p.slow, 0.5)
					_hurt(p, 14.0, null)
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


func _floor_things(dt: float) -> void:
	for e in echoes.duplicate():
		e.t -= dt
		if e.t <= 0.0:
			echoes.erase(e)
			if e.o.alive:  # a stutter comes out wherever its caster is by now
				_volley(e.o, e.o.pos if e.has("live") else e.pos, e.o.aim if e.has("live") else e.aim, e.k, e.power, e.heal, e.casts)
	for p in tanks:
		if not p.alive or not p.s.glue or p.air > 0.0 or p.pos.distance_to(p.trail_at) < 44.0:
			continue
		p.trail_at = p.pos
		puddles.append({"pos": p.pos, "o": p, "t": 5.0})
		var own := puddles.filter(func(q): return q.o == p)
		if own.size() > 12:
			puddles.erase(own[0])
	for q in puddles:
		q.t -= dt
		for p in tanks:
			if p == q.o or not p.alive or p.air > 0.0 or p.ward > 0.0 or mates(p, q.o) or p.pos.distance_to(q.pos) > p.s.r + 18.0:
				continue
			p.slow = maxf(p.slow, 0.6)
			if q.o.s.burn and ph == Ph.FIGHT:
				_burn(p, 52.0 * dt, q.o)
	puddles = puddles.filter(func(q): return q.t > 0.0)
	for d in twins.duplicate():
		d.t -= dt
		if d.t <= 0.0:
			twins.erase(d)
		elif tanks.any(func(p): return p != d.o and p.alive and p.air <= 0.0 and not mates(p, d.o) and p.pos.distance_to(d.pos) < p.s.r + 20.0):
			_pop_twin(d)
	_mind_gnomes(dt)
	if has("snack"):
		_serve(dt)
	if has("star"):
		_shine(dt)
	if has("blood"):
		for p in tanks:
			if p.alive:
				_burn(p, 3.0 * dt)
	if has("potato"):
		_tick_potato(dt)


## Somewhere on the open floor, or Vector2.INF if it can't find a place.
func _clear_spot() -> Vector2:
	var walls := live_walls(map, broken, t)
	var edge := lava + 70.0
	if edge > H / 2.0 - 10.0:
		return Vector2.INF
	for i in 12:
		var at := Vector2(randf_range(edge, W - edge), randf_range(edge, H - edge))
		if not walls.any(func(w): return w.touches(at, 34.0)) and not Maps.over_gap(map, at, 26.0) and not (has("hole") and at.distance_to(Vector2(W, H) / 2.0) < 110.0):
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


func _mind_gnomes(dt: float) -> void:
	for p in tanks:
		if not p.alive or not p.s.gnome:
			continue
		p.gnome_t -= dt
		if p.gnome_t <= 0.0 and p.air <= 0.0:
			p.gnome_t = 3.5 if p.s.party else 6.0 / p.s.gnome
			if Maps.over_gap(map, p.pos, 0.0, t):
				continue
			gnomes.append({"pos": p.pos, "o": p, "t": 11.0, "cd": 1.0})
			_event(Ev.GNOME, p.pos, p.c, 0)
			var own := gnomes.filter(func(g): return g.o == p)
			if own.size() > maxi(3 if p.s.party else 1, p.s.gnome):
				gnomes.erase(own[0])
	for g in gnomes:
		g.t -= dt
		g.cd -= dt
		if tanks.any(func(p): return p != g.o and p.alive and p.air <= 0.0 and not mates(p, g.o) and p.pos.distance_to(g.pos) < p.s.r + 14.0):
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


func _serve(dt: float) -> void:
	snack_t -= dt
	if snack_t <= 0.0:
		snack_t = randf_range(3.5, 5.5)
		var spot := _clear_spot() if snacks.size() < 3 else Vector2.INF
		if spot != Vector2.INF:
			snacks.append(spot)
	for at in snacks.duplicate():
		for p in tanks:
			if p.alive and p.air <= 0.0 and p.pos.distance_to(at) < p.s.r + 18.0:
				snacks.erase(at)
				p.hp = minf(p.s.hp, p.hp + 35.0)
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
		_explode(p.pos, 120.0, 30.0, potato_by)
		_hurt(p, 30.0, potato_by)
		return
	var alive := tanks.filter(func(p): return p.alive)
	if alive:
		potato = alive.pick_random()
		potato_by = null
		potato_t = FUSE
		potato_wait = 0.5
		_event(Ev.POTATO, potato.pos, potato.c)
