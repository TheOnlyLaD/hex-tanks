class_name SimTeam
extends SimHat
## What teammates do for each other: rescuing one who has fizzled, and the cards that link two tanks.
## "Teammate" is whoever mates() says, so all this also works for the hunters in a boss fight. How a rescue goes is up to the
## mode, see "rescue" in Modes.LIST.

const BESIDE := 34.0      ## How close to a hat a tank has to be to rescue, or to keep others from it. Its own radius comes on top.
const LETS_GO := 0.5         ## How fast a rescue that was broken off is lost again, compared with how fast it went.
const AID_SPEED := 2.0       ## What a First Aid Kit does.
const AID_HEALTH := 0.9
const WIRE := 430.0          ## How long jumper cables reach,
const WIRE_EVERY := 0.45     ## and how often they hurt.
const FIVE_EVERY := 6.0


func _tick_team(dt: float) -> void:
	var how := Modes.rescue(mode)
	if twisted("rescue"):
		how = how.merged(Twists.RESCUE, true)
	for p in tanks:
		if how and not p.alive:
			_lie(p, dt, how)
		elif p.alive and p.haunt <= 0.0:
			if p.s.cables > 0.0:
				_wire(p)
			if p.s.five > 0.0:
				_high_five(p)


## A fizzled tank's hat waits for a teammate. An enemy next to it holds the rescue up.
func _lie(p: Tank, dt: float, how: Dictionary) -> void:
	var was := p.down
	p.down = p.saves < how.times and tanks.any(func(q): return q.alive and mates(p, q)) \
		and not (lava > 0.0 and not Rect2(lava, lava, W - 2.0 * lava, maxf(0.0, H - 2.0 * lava)).has_point(p.pos))
	if not p.down:
		p.saved = 0.0
		return
	if not was and _over_gap(p.pos, 0.0, t):
		p.pos = _floor_near(p.safe, p.s.r)
	var helper: Tank = null
	var held_up := false
	for q in tanks:
		if q.grounded() and q.pos.distance_to(p.pos) < BESIDE + q.s.r:
			if not mates(p, q):
				held_up = true
			elif not helper or q.s.aid > helper.s.aid:
				helper = q
	if helper and not held_up:
		p.saved += dt / float(how.time) * (AID_SPEED if helper.s.aid else 1.0) * (Modes.HUNT.hearse if helper.s.hearse and Modes.boss_mode(mode) else 1.0) * _alone(helper)
	elif not helper:
		p.saved = maxf(0.0, p.saved - dt / float(how.time) * LETS_GO)
	if p.saved < 1.0:
		return
	p.saves += 1
	_return(p, p.pos)
	p.hp = p.s.hp * (AID_HEALTH if helper.s.aid else float(how.health))
	helper.tally.rescues += 1
	_event(Ev.RESCUE, p.pos, p.c, helper.c)


## In a boss fight the last hunter standing is quicker at it, or being the last would be the end.
func _alone(p: Tank) -> float:
	return Modes.HUNT.last_one if Modes.boss_mode(mode) and not tanks.any(func(q): return q != p and q.alive and mates(p, q)) else 1.0


func _wire(p: Tank) -> void:
	for q in tanks:
		if not mates(p, q) or not q.alive or q.haunt > 0.0 or p.pos.distance_to(q.pos) > WIRE:
			continue
		for foe in tanks:
			if foe == p or not foe.grounded() or foe.ward > 0.0 or t < foe.zap_t or mates(p, foe):
				continue
			if Geometry2D.get_closest_point_to_segment(foe.pos, p.pos, q.pos).distance_to(foe.pos) > foe.s.r + 5.0:
				continue
			foe.zap_t = t + WIRE_EVERY
			foe.slow = maxf(foe.slow, 0.3)
			_event(Ev.ZAP, foe.pos, foe.c)
			_hurt(foe, p.s.cables + q.s.cables, p, Why.ZAP)


func _high_five(p: Tank) -> void:
	if t < p.five_t or not p.grounded():
		return
	for q in tanks:
		if not mates(p, q) or not q.grounded() or p.pos.distance_to(q.pos) > p.s.r + q.s.r + 8.0:
			continue
		p.five_t = t + FIVE_EVERY
		for one: Tank in [p, q]:
			one.zoom = maxf(one.zoom, p.s.five)
			one.ward_cd = 0.0
			one.hop_cd = 0.0
		_event(Ev.FIVE, (p.pos + q.pos) / 2.0, p.c)
		return
