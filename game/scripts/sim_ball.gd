class_name SimBall
extends SimHunt
## The Cauldron Ball mode. Everyone guards a cauldron in a corner of the arena. Whatever hits a ball pushes it: bolts, explosions,
## tanks, landings. A ball that ends up in a cauldron spills it, and after a few spills it is closed.
## The numbers of a round are in Modes.BALL. Who has won is decided in Modes.result(). Only the host knows where a ball is going,
## guests see where it is.

const SIZE := 30.0           ## Radius of a ball.
const POT := 142.0           ## Radius of a cauldron, around the corner itself. A ball is in once its middle is.
const PUSH := 14.0            ## Speed a ball gets for each point of damage a bolt does,
const BLAST := 4.0           ## or an explosion right next to it.
const STOMP := 380.0
const LAST_BALLS := 1.6    ## Once time is up: how much further a hit sends a ball,
const HUNGRY := 12.0         ## and how much stronger each second the closest open cauldron pulls it in, so that a round ends.
const ASIDE := 70.0         ## How far from the middle a ball starts with three tanks, away from the corner between the other two.
const FASTEST := 760.0
const DRAG := 0.3           ## How quickly it slows down by itself,
const DRAG_SLICK := 0.2      ## and on ice.
const LIVELY := 0.82         ## How much speed it keeps when it bounces.
const PAUSE := 1.1           ## Seconds until a ball that went in, or got lost, is back.
const LOST := 7.0            ## Seconds a ball may lie still where nobody gets it out.


## The corner of the arena with this number.
static func corner(pot: int) -> Vector2:
	return Vector2(W * (pot & 1), H * (pot >> 1))


## The number of the corner closest to a spot.
static func corner_at(at: Vector2) -> int:
	return int(at.x > W / 2.0) | int(at.y > H / 2.0) << 1


func _set_out_balls() -> void:
	balls.clear()
	var free := range(4)
	for p in tanks:
		p.pot = -1
		p.spills = 0
		if Modes.ball_mode(mode):  # the closest one, but never one for two on a map with odd starting spots
			var from := p.pos
			free.sort_custom(func(a, b): return corner(a).distance_squared_to(from) < corner(b).distance_squared_to(from))
			p.pot = free.pop_front()
			p.spills = int(Modes.BALL.spills) - 1 if twisted("thin") else 0
	if Modes.ball_mode(mode):
		_new_ball()
		if twisted("all_in"):  # one after the other, so that they don't land on top of each other
			for i in 2:
				_new_ball()
				balls[-1].wait += 0.8 * (i + 1)


## Someone joins in the middle of a round: a free corner, with as many spills as whoever is worst off. Without a cauldron they
## could only win.
func _late_pot(p: Tank) -> void:
	var free := range(4).filter(func(c): return not tanks.any(func(q): return q.pot == c))
	var from: Array = tanks.filter(func(q): return q != p and q.pot >= 0 and q.spills < Modes.BALL.spills).map(func(q): return q.spills)
	p.pot = free.pick_random()
	p.spills = from.max() if from else 0


func _new_ball() -> void:
	var b := Ball.new()
	balls.append(b)
	_bring_in(b)


## Sends a ball back to where the balls start.
func _bring_in(b: Ball) -> void:
	var middle := Vector2(W, H) / 2.0
	b.pos = Maps.goals(map).pick_random()
	if has("hole") and b.pos.distance_to(middle) < 130.0 or not _hat_fits(b.pos, live_walls(map, broken, t)):
		b.pos = _beside(middle)
	var empty := range(4).filter(func(c): return not tanks.any(func(p): return p.pot == c))
	if empty.size() == 1:
		var aside := b.pos.move_toward(corner(empty[0]), ASIDE)
		if _hat_fits(aside, live_walls(map, broken, t)):
			b.pos = aside
	b.vel = Vector2.ZERO
	b.last = null
	b.calm = 0.0
	b.wait = PAUSE


func _tick_balls(dt: float) -> void:
	if balls.is_empty():
		return
	tm = maxf(0.0, Modes.BALL.limit - clock)
	for p in tanks:
		if p.alive:
			continue
		p.gone += dt
		if p.gone >= Modes.BALL.back:
			_return(p, _door(p.pot))
			_event(Ev.BACK, p.pos, p.c)
	if balls.size() == 1 and clock > Modes.BALL.second or balls.size() == 2 and clock > Modes.BALL.third:
		_new_ball()
	var walls := live_walls(map, broken, t)
	for b in balls:
		if b.wait > 0.0:
			b.wait -= dt
			if b.wait <= 0.0:
				_event(Ev.BOWL, b.pos, balls.size(), int(b.fresh))
				b.fresh = false
			continue
		_roll(b, dt, walls)
	for i in balls.size():
		for j in range(i + 1, balls.size()):
			_knock(balls[i], balls[j])


## Where a tank comes back: the starting spot at its own corner.
func _door(pot: int) -> Vector2:
	var best := Maps.corners(map)[0]
	for at in Maps.corners(map):
		if at.distance_squared_to(corner(pot)) < best.distance_squared_to(corner(pot)):
			best = at
	return best


func _roll(b: Ball, dt: float, walls: Array) -> void:
	var patch := Maps.patch_at(map, b.pos)
	var kind: String = patch.get("kind", "")
	b.vel *= exp(-(DRAG_SLICK if has("ice") or kind == "slick" else 2.5 if kind == "glue" else DRAG_SLICK * 0.3 if twisted("super") else DRAG) * dt)
	if has("wind"):
		b.vel += Vector2.from_angle(wind_angle(t)) * 280.0 * gust(t) * dt
	if kind == "spring":
		b.vel = patch.push * 1.1
	var late: float = clock - Modes.BALL.limit
	if late > 0.0:
		var open := tanks.filter(func(p): return p.pot >= 0 and p.spills < Modes.BALL.spills).map(func(p): return corner(p.pot))
		if open:
			var close: Vector2 = open.reduce(func(a, c): return c if c.distance_squared_to(b.pos) < a.distance_squared_to(b.pos) else a)
			b.vel += b.pos.direction_to(close) * HUNGRY * late * dt
	b.vel = b.vel.limit_length(FASTEST)
	var carried := Vector2.ZERO
	if kind == "belt" or kind == "fan":
		carried = patch.push
	elif kind == "turn":
		carried = (b.pos - patch.box.get_center()).orthogonal() * -float(patch.spin)
	if has("spin"):
		carried += spin_at(b.pos)
	b.pos += (b.vel + carried) * dt
	for p in tanks:
		if p.alive and p.air <= 0.0 and p.haunt <= 0.0:
			_shoulder_ball(b, p)
	for ax in 2:
		var far: float = (W if ax == 0 else H) - SIZE
		if b.pos[ax] < SIZE or b.pos[ax] > far:
			b.pos[ax] = clampf(b.pos[ax], SIZE, far)
			if (b.vel[ax] < 0.0) == (b.pos[ax] == SIZE) and b.vel[ax] != 0.0:
				_bump(b, Vector2.RIGHT if ax == 0 else Vector2.DOWN)
	for w: Maps.Solid in walls:
		var out := w.push(b.pos, SIZE)
		if out == Vector2.ZERO:
			continue
		b.pos += out
		var n := out.normalized()
		if (b.vel - w.drift).dot(n) >= 0.0:
			continue
		b.vel -= w.drift
		_bump(b, n)
		b.vel += w.drift
		if w.bumper:
			b.vel = n * maxf(430.0, b.vel.length() * 1.2)
			_event(Ev.BUMP, b.pos, b.last.c if b.last else 0, 1)
	if Maps.gaps(map) and _over_gap(b.pos, 0.0, t):
		_bring_in(b)
		return
	b.calm = b.calm + dt if b.vel.length_squared() < 600.0 else 0.0
	if b.calm > LOST:
		_bring_in(b)
		return
	var at := corner_at(b.pos)
	var off := b.pos - corner(at)
	var owner: Tank = null
	for p in tanks:
		if p.pot == at and p.spills < Modes.BALL.spills:
			owner = p
	if owner and off.length() < POT:
		_spill(b, owner)
	elif not owner and off.length() < POT + SIZE * 0.6:  # nobody's, or closed: there is a lid on it
		b.pos = corner(at) + off.normalized() * (POT + SIZE * 0.6)
		if b.vel.dot(off) < 0.0:
			_bump(b, off.normalized())


func _bump(b: Ball, n: Vector2) -> void:
	var hard := absf(b.vel.dot(n))
	b.vel = b.vel.bounce(n) * (1.12 if twisted("super") else LIVELY)
	if hard > 90.0:
		_thump(b, hard * 0.5)


func _thump(b: Ball, hard: float) -> void:
	if t < b.thump_t:
		return
	b.thump_t = t + 0.09
	_event(Ev.THUMP, b.pos, clampi(roundi(hard / 4.0), 1, 100))


## A ball against a tank. The ball gives way, so that nobody's tank is moved by something their own computer doesn't foresee.
func _shoulder_ball(b: Ball, p: Tank) -> void:
	var gap := b.pos - p.pos
	var reach: float = p.s.r + SIZE + (18.0 if p.ward > 0.0 or p.guard else 0.0)
	if gap.length() >= reach:
		return
	var n := gap.normalized() if gap != Vector2.ZERO else Vector2.RIGHT
	b.pos = p.pos + n * reach
	var meet := p.vel.dot(n) - b.vel.dot(n)
	if p.ward > 0.0:
		b.vel = n * maxf(460.0, b.vel.length())
	elif meet > 0.0:
		b.vel += n * (meet * (1.6 if p.guard else 1.45) + (p.s.ram * 7.0 if p.vel.dot(n) > 90.0 else 0.0))
	else:
		return
	b.last = p
	if meet > 70.0:
		_thump(b, meet)


func _knock(a: Ball, b: Ball) -> void:
	var gap := b.pos - a.pos
	if a.wait > 0.0 or b.wait > 0.0 or gap.length() >= SIZE * 2.0:
		return
	var n := gap.normalized() if gap != Vector2.ZERO else Vector2.RIGHT
	var over := (SIZE * 2.0 - gap.length()) / 2.0
	a.pos -= n * over
	b.pos += n * over
	var meet := a.vel.dot(n) - b.vel.dot(n)
	if meet > 0.0:
		a.vel -= n * meet
		b.vel += n * meet
		_thump(b, meet)


func _hits_ball(o: Bolt) -> bool:
	for b in balls:
		if b.wait > 0.0 or b.pos.distance_squared_to(o.pos) > (SIZE + o.r) * (SIZE + o.r):
			continue
		var way := (o.vel.normalized() * 0.6 + o.pos.direction_to(b.pos) * 0.4).normalized()
		var hard: float = o.d * PUSH + maxf(0.0, o.s.kb - 110.0) * 0.2
		hard *= LAST_BALLS if clock > Modes.BALL.limit else 1.0
		b.vel = (b.vel + way * hard).limit_length(FASTEST)
		b.last = o.o
		_thump(b, hard)
		return true
	return false


func _swat_ball(at: Vector2, r: float, push: Vector2, by: Tank) -> bool:
	for b in balls:
		if b.wait <= 0.0 and b.pos.distance_to(at) < SIZE + r:
			b.vel = (b.vel + push).limit_length(FASTEST)
			b.last = by
			_thump(b, push.length())
			return true
	return false


func _blow_balls(at: Vector2, r: float, dmg: float, by: Tank) -> void:
	for b in balls:
		var d := b.pos.distance_to(at)
		if b.wait > 0.0 or d > r + SIZE:
			continue
		b.vel = (b.vel + at.direction_to(b.pos) * dmg * BLAST * (1.0 - 0.5 * d / (r + SIZE))).limit_length(FASTEST)
		if by:
			b.last = by


func _stomp_balls(p: Tank) -> void:
	for b in balls:
		if b.wait <= 0.0 and b.pos.distance_to(p.pos) < p.s.r + SIZE + 22.0:
			b.vel = (b.vel + p.pos.direction_to(b.pos) * STOMP).limit_length(FASTEST)
			b.last = p
			_thump(b, STOMP)


func _spill(b: Ball, p: Tank) -> void:
	p.spills = p.spills + 1 if clock < Modes.BALL.limit else int(Modes.BALL.spills)
	if b.last and b.last != p and tanks.has(b.last):
		b.last.tally.goals += 1
	_event(Ev.SPLASH, corner(p.pot).lerp(b.pos, 0.7), p.c, b.last.c if b.last else 255, p.spills)
	_bring_in(b)
