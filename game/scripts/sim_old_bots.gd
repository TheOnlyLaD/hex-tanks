class_name SimOldBots
extends SimParty
## The first, simple bots. Nobody meets them in a match. They stay the same on purpose, so balance tests give the same answers
## from one version to the next: set `skill = Sim.CLASSIC` to use them. The bots people play against are in sim_bots.gd.


func _think_classic(p: Tank, dt: float, walls: Array, armed: bool) -> void:
	var foe: Tank = null
	var fd := INF
	for q in tanks:
		if q != p and q.alive and not mates(p, q) and q.pos.distance_to(p.pos) < fd:
			fd = q.pos.distance_to(p.pos)
			foe = q
	var target_at := foe.pos if foe else Vector2.ZERO
	var target_vel := foe.vel if foe else Vector2.ZERO
	for d in twins:  # fooled by cardboard
		if d.o != p and not mates(p, d.o) and d.pos.distance_to(p.pos) < fd:
			fd = d.pos.distance_to(p.pos)
			target_at = d.pos
			target_vel = Vector2.ZERO
	p.wobble = p.wobble * (1.0 - dt) + randf_range(-1.6, 1.6) * dt
	var see := foe != null
	var safe := true  # no teammate in the way
	p.fire = false
	if foe:
		for i in range(1, 16):
			var at := p.pos.lerp(target_at, i / 16.0)
			if walls.any(func(w): return w.touches(at, 6.0)):
				see = false
				break
			if tanks.any(func(q): return q.alive and mates(p, q) and q.pos.distance_to(at) < q.s.r + 12.0):
				safe = false
		var lead: Vector2 = target_at + target_vel * (fd / p.s.bs * 0.7)
		var want := p.pos.angle_to_point(lead) + p.wobble
		p.want_aim = rotate_toward(p.want_aim, want, 6.0 * dt)
		p.fire = armed and safe and (see or p.s.ghost) and absf(angle_difference(p.want_aim, want)) < 0.25 and sin(t * 2.0 + p.c * 2.0) > -0.6
		if p.s.charge and _wound(p) < 0.8 and fd > 160.0:
			p.fire = false
	p.move_t -= dt
	if p.move_t < 0.0:
		p.move_t = randf_range(0.25, 0.55)
		var best := -INF
		var edge := lava + 45.0
		for i in 9:
			var dir := Vector2.from_angle(i * PI / 4.0) if i < 8 else Vector2.ZERO
			var at := p.pos + dir * 75.0
			var v := randf() * 45.0
			if not Rect2(edge, edge, W - 2.0 * edge, maxf(0.0, H - 2.0 * edge)).has_point(at):
				v -= 150.0
			for w in walls:
				if w.touches(at, p.s.r + 4.0):
					v -= 140.0
			v -= _pitfall(p, dir)
			if foe:
				v -= absf(foe.pos.distance_to(at) - (0.0 if potato == p or p.s.scorpion else (300.0 if see else 120.0))) * 0.35
			for b in bolts:
				if b.o != p:
					v -= maxf(0.0, 70.0 - at.distance_to(b.pos + b.vel * 0.15))
			for m in meteors:
				if m.pos.distance_to(at) < 85.0:
					v -= 120.0
			for m in mines:
				if m.pos.distance_to(at) < 60.0:
					v -= 90.0
			for q in puddles:
				if q.o != p and q.pos.distance_to(at) < 40.0:
					v -= 40.0
			for snack in snacks:
				if p.hp < p.s.hp - 15.0:
					v += maxf(0.0, 400.0 - snack.distance_to(at)) * 0.5
			if v > best:
				best = v
				p.move = -dir if p.s.flip else dir
	if not armed:
		return
	if p.itch > 0.0 and p.hop_cd <= 0.0 and p.move != Vector2.ZERO and randf() < 0.02 and _lands(p):
		p.hops += 1
	if p.ward_cd <= 0.0 and randf() < 0.05:
		for b in bolts:
			if b.o != p and b.pos.distance_to(p.pos) < 95.0 and (p.pos - b.pos).dot(b.vel) > 0.0:
				p.wards += 1
				break
	if p.hop_cd <= 0.0 and p.move != Vector2.ZERO and randf() < (0.012 if see else 0.03) and _lands(p):
		p.hops += 1


## For bots: how bad it is to drive this way because of a gap.
func _pitfall(p: Tank, dir: Vector2) -> float:
	if not Maps.gaps(map):
		return 0.0
	for far in [30.0, 75.0]:
		if Maps.over_gap(map, p.pos + dir * far + p.vel * 0.08, 10.0):
			return 400.0 - far
	return 0.0


## For bots: would a hop come down on the floor?
func _lands(p: Tank) -> bool:
	var way := p.move * (-1.0 if p.s.flip else 1.0)
	return not Maps.over_gap(map, _keep_in(p.pos + way.normalized() * float(p.s.hop_v * p.s.hop_t), p.s.r, false), 14.0)
