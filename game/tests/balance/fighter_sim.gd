extends Sim
## The real game, keeping count of who hurt whom. Its bots are the game's own, as good as `skill` says, or with `own` a second,
## simpler kind that plays to its build: a finding that holds with both doesn't depend on how one kind of bot plays.

var own := false
var why := {}      # how each tank died: "foe", "self" or "world"
var dealt := {}    # damage dealt to others, by colour slot
var friendly := 0.0 # damage dealt to teammates
var other := 0.0   # damage from yourself or nobody
var _mind := {}
var _stomp_at := {}


## Only whole matches have starters, so that rounds compare exactly the cards they are given.
func _init(first_to := 5) -> void:
	super(first_to)
	custom.starters = 0


## Rounds are only comparable without. TWISTS=on measures matches with them, and TREADFUL_TWIST=main gives every round that one.
func _next_twist() -> int:
	var one := Twists.at(OS.get_environment("TREADFUL_TWIST"))
	if one >= 0:
		return one if Twists.fitting(mode, tanks.size()).has(one) and _can_twist(one) else -1
	return super() if OS.get_environment("TWISTS") == "on" else -1


## LAVA=15 has it come in that early in every round, as in the last rounds of a match.
func sudden_death() -> float:
	return float(OS.get_environment("LAVA")) if OS.get_environment("LAVA") else super()


func _place() -> void:
	super()
	why = {}
	dealt = {}
	friendly = 0.0
	other = 0.0
	_mind = {}


func _hurt(p: Tank, d: float, by: Tank, cause: int = Why.BOLT) -> void:
	var was := p.alive
	if was and by and by != p:
		if mates(p, by):
			friendly += minf(d, p.hp)
		dealt[by.c] = dealt.get(by.c, 0.0) + minf(d, p.hp)
	elif was:
		other += minf(d, p.hp)
	super(p, d, by, cause)
	if was and not p.alive:
		why[p.c] = "world" if by == null else ("self" if by == p else ("mate" if mates(p, by) else "foe"))


func _pref(p: Tank) -> float:
	if p == potato or p.s.ram > 20.0:
		return 0.0
	if p.s.hook and p.s.ram > 0.0 or p.s.glue:
		return 170.0
	if p.s.orbit:
		return 100.0
	if p.s.disco or p.s.cooker:
		return 150.0
	if p.s.grow:
		return 400.0
	return 290.0


func _think(p: Tank, dt: float, walls: Array, armed: bool) -> void:
	if not own:
		super(p, dt, walls, armed)
		return
	if not _mind.has(p.c):
		_mind[p.c] = {"n": randi() % 6, "see": false, "foe": null}
	var m: Dictionary = _mind[p.c]
	m.n += 1
	# Look around ten times a second: nearest foe, weakest first when close.
	if m.n % 6 == 0 or m.foe == null or not m.foe.alive:
		m.foe = null
		var best := INF
		for q in tanks:
			if q != p and q.alive and not mates(p, q):
				var v := q.pos.distance_to(p.pos) + q.hp
				if v < best:
					best = v
					m.foe = q
		m.see = m.foe != null
		if m.foe:
			for w: Maps.Solid in walls:
				if _blocks(p.pos, m.foe.pos, w):
					m.see = false
					break
	var foe: Tank = m.foe
	if foe == null:
		p.fire = false
		return
	var fd := p.pos.distance_to(foe.pos)
	var at_pos := foe.pos
	var at_vel := foe.vel
	# A fresh cardboard twin fools people for a moment.
	for d in twins:
		if d.o == foe and d.t > 5.2:
			at_pos = d.pos
			at_vel = Vector2.ZERO
	var dark := has("fog") and fd > 260.0
	var see: bool = m.see
	p.wobble = p.wobble * (1.0 - 1.5 * dt) + randfn(0.0, 0.16) * sqrt(dt) * (2.5 if dark else 1.0)
	var lead := at_pos + at_vel * minf(0.9, fd / p.s.bs) * 0.8
	var want := p.pos.angle_to_point(lead) + p.wobble
	p.want_aim = rotate_toward(p.want_aim, want, 8.0 * dt)
	var lined := absf(angle_difference(p.want_aim, want)) < 0.2
	var blind: bool = p.s.orbit or p.s.disco or (p.s.bounce > 1 and sin(t * 1.7 + p.c * 2.0) > 0.2)
	p.fire = armed and lined and (see or p.s.ghost or blind or p.s.sticky)
	if p.s.charge and _wound(p) < 0.8 and fd > 150.0:
		p.fire = false  # wind up first
	for q in tanks:  # not through a teammate
		if q.alive and mates(p, q) and q.pos.distance_to(p.pos) < fd and absf(angle_difference(p.want_aim, p.pos.angle_to_point(q.pos))) < 0.15:
			p.fire = false
	# Boom at arm's length hurts the caster too.
	if p.s.boom > 0.0 and not p.s.orbit and fd < p.s.boom + 25.0:
		p.fire = p.fire and randf() < 0.1
	p.move_t -= dt
	if p.move_t < 0.0:
		p.move_t = randf_range(0.12, 0.28)
		_drive_bot(p, foe, fd, see, walls)
	if not armed:
		return
	var danger: Bolt = null
	for b in bolts:
		if (b.o != p or not b.spares_caster()) and not mates(p, b.o) and not b.heal and b.pos.distance_squared_to(p.pos) < 105.0 * 105.0:
			var to := p.pos - b.pos
			if to.dot(b.vel) > 0.0 and absf(to.cross(b.vel.normalized())) < p.s.r + b.r + 6.0 or b.orbiting:
				danger = b
				break
	if p.ward_cd <= 0.0:
		if danger and randf() < 0.06:
			p.wards += 1
		elif p.s.cooker and fd < 125.0 and randf() < 0.12:
			p.wards += 1
		elif foe.s.ram > 20.0 and fd < 75.0 and randf() < 0.05:
			p.wards += 1
	if p.hop_cd <= 0.0 and p.air <= 0.0 and _lands(p):
		var reach: float = p.s.hop_v * HOP_TIME
		if danger and p.ward_cd > 0.0 and p.move != Vector2.ZERO and randf() < 0.05:
			p.hops += 1
		elif absf(fd - reach) < 45.0 and not foe.ward > 0.0 and randf() < (0.1 if p.s.stomp > 20.0 or p.s.soup or p.s.finale or p.s.cannon else 0.015):
			p.move = p.pos.direction_to(foe.pos + foe.vel * HOP_TIME * 0.7) * (-1.0 if p.s.flip else 1.0)
			p.move_t = 0.1
			p.hops += 1
		elif p.move != Vector2.ZERO and (_in_lava(p.pos, 5.0) or (p.itch > 0.5 and randf() < 0.03) or ((p.s.popper or p.s.decoy) and randf() < 0.02) or (not see and randf() < 0.01)):
			p.hops += 1


func _in_lava(at: Vector2, extra: float) -> bool:
	var e := lava + extra
	return lava > 0.0 and not Rect2(e, e, W - 2.0 * e, maxf(0.0, H - 2.0 * e)).has_point(at)


func _drive_bot(p: Tank, foe: Tank, fd: float, see: bool, walls: Array) -> void:
	var best := -INF
	var edge := lava + 40.0
	var safe := Rect2(edge, edge, W - 2.0 * edge, maxf(0.0, H - 2.0 * edge))
	var hole := has("hole")
	var pref := _pref(p) if see else 90.0
	var middle := Vector2(W, H) / 2.0
	var near := bolts.filter(func(b): return (b.o != p or not b.spares_caster()) and b.pos.distance_squared_to(p.pos) < 40000.0).slice(0, 16)
	for i in 9:
		var dir := Vector2.from_angle(i * PI / 4.0) if i < 8 else Vector2.ZERO
		var at := p.pos + dir * 70.0 + p.vel * 0.12
		var v := randf() * 40.0
		if not safe.has_point(at):
			v -= 150.0 + (at.distance_to(middle) * 0.4 if lava > 0.0 else 0.0)
		for w: Maps.Solid in walls:
			if w.touches(at, p.s.r + 4.0):
				v -= 140.0
		v -= _pitfall(p, dir)
		if hole:
			v -= maxf(0.0, 170.0 - at.distance_to(middle)) * 1.5
		v -= absf(foe.pos.distance_to(at) - pref) * 0.35
		for q in tanks:
			if q != p and q != foe and q.alive:
				v -= maxf(0.0, 150.0 - q.pos.distance_to(at)) * 0.3
			if q != p and q.alive and q.s.orbit and pref > 0.0:
				v -= maxf(0.0, 170.0 - q.pos.distance_to(at)) * 0.8
		for b: Bolt in near:
			v -= maxf(0.0, 75.0 - at.distance_to(b.pos + b.vel * 0.2))
		for r in meteors:
			if r.pos.distance_to(at) < 85.0:
				v -= 120.0
		for q in puddles:
			if q.o != p and not mates(p, q.o) and q.pos.distance_to(at) < 40.0:
				v -= 60.0 if q.o.s.burn else 30.0
		if p.hp < p.s.hp - 15.0:
			for snack in snacks:
				v += maxf(0.0, 400.0 - snack.distance_to(at)) * 0.5
		if potato and potato != p and not mates(p, potato):
			v -= maxf(0.0, 260.0 - potato.pos.distance_to(at)) * 0.8
		for r in mines:
			if r.o != p and r.pos.distance_to(at) < 60.0:
				v -= 90.0
		if v > best:
			best = v
			p.move = -dir if p.s.flip else dir


static func _blocks(a: Vector2, b: Vector2, w: Maps.Solid) -> bool:
	if not w.is_round:
		return _crosses(a, b, w.rect.grow(5.0))
	var near := Geometry2D.get_closest_points_between_segments(a, b, w.a, w.b)
	return near[0].distance_to(near[1]) < w.r + 5.0


static func _crosses(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null:
			return true
	return false
