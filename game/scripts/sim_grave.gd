class_name SimGrave
extends SimCastle
## Hearse: whoever fizzles in one is a ghost for a few seconds. It floats through walls and tanks, and nothing on the floor touches it,
## but it can't hop or ward, and it casts more slowly.
## Hurting an enemy brings it back. A hit from an enemy, or running out of time, ends it for good.
## Before that, its hits pull little ghosts out of tanks. They ride along until it wards, or fizzles, and then go after someone.
## A ghost is `alive` for all the other rules, with `haunt` above 0. The hooks that _hurt() calls are at the end of sim_harm.gd.

const FRESH_GHOST := 0.6     ## Seconds nothing can hurt a new ghost, or the rest of the same volley would end it.
const FRESH_BODY := 0.7      ## Seconds of ward after coming back.
const SOUL := {"dmg": 6.0, "bs": 300.0, "br": 8.0, "kb": 60.0, "homing": 2.0, "ghost": 1, "bounce": 0, "life": 2.0, "soul": 1}
const SOUL_AGAIN := 0.5      ## Seconds until the next one can be pulled out, or a stream of little bolts would fill the car at once.
const HAUNT_AGAIN := 0.8     ## Seconds until the same ghost can steal again.


## Whether `p` becomes a ghost instead of fizzling. A boss never does: it has health for several.
func _pass_on(p: Tank, by: Tank) -> bool:
	var time: float = p.s.hearse - p.risen
	if p.s.hearse <= 0.0 or p.c == boss or time < 1.0:
		return false
	p.haunt = time
	p.haunt_all = time
	p.slain = by if by != p else null
	p.hp = 1.0
	p.cd = maxf(p.cd, FRESH_GHOST)
	p.slow = 0.0; p.ice = 0.0; p.held = 0.0; p.itch = 0.0; p.muddle = 0.0; p.fumble = 0.0; p.sign = 0.0; p.ward = 0.0
	p.bubble = false
	p.bubble_t = 2.0
	if potato == p:
		potato = null
		potato_t = 1.5
	_event(Ev.GHOST, p.pos, p.c, roundi(time))
	_send_souls(p)
	return true


## A hit on `from` pulls a little ghost out of it.
func _pull_soul(p: Tank, from: Tank) -> void:
	if p.souls >= p.s.souls or t < p.soul_t or not p.alive or p.haunt > 0.0:
		return
	p.soul_t = t + SOUL_AGAIN
	p.souls += 1
	_event(Ev.SOUL, from.pos, p.c, p.souls, from.c)


## What a little ghost does to `q` besides hurting it: with Haunting it brings the health home, and Pallbearers hold on.
func _soul_hit(p: Tank, q: Tank, d: float) -> void:
	if p.s.steals and p.alive and p.haunt <= 0.0:
		p.hp = minf(p.s.hp, p.hp + d)
		_event(Ev.HAUNT, q.pos, p.c, q.c)
	if p.s.carry and q.grounded() and q.haunt <= 0.0:
		q.held = maxf(q.held, p.s.carry)
		q.vel = Vector2.ZERO


## All of them leave at once, spread out, and turn towards whoever is near them on the way. A Magic Show's double fools them too.
func _send_souls(p: Tank) -> void:
	if p.souls <= 0:
		return
	var prey := _prey(p, p.pos, 2000.0)
	var way := p.pos.angle_to_point(prey) if prey != Vector2.INF else p.aim
	for i in p.souls:
		var a := way + (i - (p.souls - 1) / 2.0) * 0.8
		var b := _bolt(p, p.pos + Vector2.from_angle(a) * (p.s.r + 8.0), a, _special("soul", SOUL))
		b.kind = Kind.SOUL
		b.safe = true
		_pending.append(b)
	_event(Ev.SEND, p.pos, p.c, p.souls)
	p.souls = 0


## Someone hits a ghost. The floor, the lava and its own friends can't.
func _pop_ghost(p: Tank, by: Tank) -> void:
	if by == null or by == p or mates(p, by) or p.haunt > p.haunt_all - FRESH_GHOST:
		return
	_fade(p, by, 1, Why.POPPED)


func _fade(p: Tank, by: Tank, popped: int, why: int) -> void:
	p.haunt = 0.0
	_event(Ev.FADE, p.pos, p.c, popped)
	_fizzle(p, by, why)


## A ghost has hurt `q` and climbs back out of its coffin, on solid ground.
func _rise(p: Tank, q: Tank) -> void:
	p.haunt = 0.0
	p.risen += 1
	p.hp = minf(p.s.grave, p.s.hp)
	p.pos = _solid_ground(p)
	p.safe = p.pos
	p.ward = FRESH_BODY
	p.ward_cd = maxf(p.ward_cd, FRESH_BODY)
	_event(Ev.RISE, p.pos, p.c, p.s.rites, q.c)
	if p.s.rites:
		_hurt(q, p.s.grave, p, Why.HAUNT)


## The nearest place to where it is that a tank can stand.
func _solid_ground(p: Tank) -> Vector2:
	var walls := live_walls(map, broken, t)
	for far in range(0, 420, 20):
		for i in (1 if far == 0 else 12):
			var at := _keep_in(p.pos + Vector2.from_angle(i * TAU / 12.0) * far, p.s.r, false)
			if not _over_gap(at, 6.0, t) and not walls.any(func(w): return w.touches(at, p.s.r)):
				return at
	return p.pos


func _tick_ghosts(dt: float) -> void:
	for p in tanks:
		if not p.alive or p.haunt <= 0.0:
			continue
		p.haunt -= dt
		p.ward_cd = maxf(p.ward_cd, 0.1)
		p.haunt_t -= dt
		if p.haunt <= 0.0:
			_fade(p, p.slain if tanks.has(p.slain) else null, 0, p.fell)
			continue
		p.hp = 1.0
		if p.s.steals <= 0.0 or p.haunt_t > 0.0:
			continue
		for q in tanks:
			if q == p or not q.alive or q.out_of_reach() or q.ward > 0.0 or q.haunt > 0.0 or mates(p, q) or q.pos.distance_to(p.pos) > p.s.r + q.s.r:
				continue
			p.haunt_t = HAUNT_AGAIN
			_event(Ev.HAUNT, q.pos, p.c, q.c)
			_hurt(q, p.s.steals, p, Why.HAUNT)  # which brings it back, unless a bubble was in the way
			if p.haunt <= 0.0:
				p.hp = minf(p.s.hp, p.hp + p.s.steals)
			break
