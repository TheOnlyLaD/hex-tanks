class_name SimShed
extends SimGrave
## Garden Shed: every hop plants a flower where the tank took off, and flowers cast instead of the tank, at the spot it aims at.
## An enemy's bolt or wheels destroy one. _casts_from() and _wilt() are called from sim_bolts.gd, _plant() when a tank takes off.

const FLOWER_R := 14.0
const APART := 40.0          ## Two flowers of one tank are never closer than this.
const SHARE: Array[float] = [1.0, 1.28, 1.08, 0.92, 0.77, 0.75, 0.71]  ## How strong each cast is with this many flowers.
const PLOT := 74.0           ## How far around the tank an Overgrown garden starts.
const SPOT := 380.0          ## How far ahead flowers aim when a controller points at nobody.


## A flower that is up, or with Overgrown a root that will grow back: pos, o, up, t (seconds until it is back).
func _plant(p: Tank) -> void:
	if _over_gap(p.pos, 0.0, t) or flowers.any(func(f): return f.o == p and f.pos.distance_to(p.pos) < APART):
		return
	flowers.append({"pos": p.pos, "o": p, "up": true, "t": 0.0})
	_event(Ev.PLANT, p.pos, p.c)
	var own := flowers.filter(func(f): return f.o == p)
	if own.size() > p.s.shed:
		var roots := own.filter(func(f): return not f.up)
		flowers.erase(roots[0] if roots else own[0])


## Overgrown: a ring of flowers around it as the round begins, wherever one fits.
func _sow() -> void:
	for p in tanks:
		if not p.s.regrow or not p.alive:
			continue
		var walls := live_walls(map, broken, t)
		for i in p.s.shed:
			var at := p.pos + Vector2.from_angle(p.h + PI / 6.0 + i * TAU / p.s.shed) * PLOT
			if Rect2(0, 0, W, H).grow(-FLOWER_R).has_point(at) and not _over_gap(at, 4.0, t) and not walls.any(func(w): return w.touches(at, FLOWER_R)):
				flowers.append({"pos": at, "o": p, "up": true, "t": 0.0})
				_event(Ev.PLANT, at, p.c, 1)


## Where a cast of `p` starts and which way it goes: [place, direction, share of the damage, whether it is a flower].
func _casts_from(p: Tank) -> Array:
	var own := flowers.filter(func(f): return f.o == p and f.up) if p.s.shed else []
	if own.is_empty():
		return [[p.pos, p.aim, 1.0, 0]]
	var spot := _spot(p)
	var share: float = SHARE[mini(own.size(), SHARE.size() - 1)]
	return own.map(func(f): return [f.pos, f.pos.angle_to_point(spot) if f.pos.distance_squared_to(spot) > 64.0 else p.aim, share, 1])


## The spot `p` aims at. A controller only gives a direction, so then it is whoever is closest to that line.
func _spot(p: Tank) -> Vector2:
	if p.far > 0.0:
		return p.pos + Vector2.from_angle(p.aim) * p.far
	var far := SPOT
	var off := 0.3
	for q in tanks:
		if q == p or not q.alive or mates(p, q) or unseen(q, p.pos):
			continue
		var by := absf(angle_difference(p.aim, p.pos.angle_to_point(q.pos)))
		if by < off:
			off = by
			far = p.pos.distance_to(q.pos)
	return p.pos + Vector2.from_angle(p.aim) * far


func _wilt(f: Dictionary) -> void:
	var p: Tank = f.o
	_event(Ev.WILT, f.pos, p.c, int(p.s.compost > 0))
	if p.s.regrow > 0.0:
		f.up = false
		f.t = p.s.regrow
	else:
		flowers.erase(f)
	if p.s.compost:
		var turn := randf() * TAU
		for i in p.s.compost:
			var a: float = turn + i * TAU / p.s.compost
			var b := _bolt(p, f.pos + Vector2.from_angle(a) * FLOWER_R, a, _plain)
			b.vel *= 0.8
			b.d = 20.0
			b.life = 0.7
			b.safe = true
			_pending.append(b)


func _mind_flowers(dt: float) -> void:
	for f in flowers.duplicate():
		var p: Tank = f.o
		if not p.alive or lava > 0.0 and not Rect2(lava, lava, W - 2.0 * lava, maxf(0.0, H - 2.0 * lava)).has_point(f.pos):
			flowers.erase(f)
			continue
		var on: Tank = null
		for q in tanks:
			if q != p and q.grounded() and not mates(p, q) and q.pos.distance_to(f.pos) < q.s.r + FLOWER_R:
				on = q
		if not f.up:
			f.t -= dt
			if f.t <= 0.0 and not on:
				f.up = true
				_event(Ev.PLANT, f.pos, p.c, 1)
		elif on:
			if p.s.trap > 0.0 and on.ward <= 0.0:
				on.held = p.s.trap
				on.vel = Vector2.ZERO
				_event(Ev.CHOMP, on.pos, p.c, on.c)
			_wilt(f)
