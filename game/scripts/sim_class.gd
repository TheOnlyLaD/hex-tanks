class_name SimClass
extends SimBolts
## What the tank classes do. Their cards are at the end of Cards.LIST.
##
## Bulldozer: pushing against a wall breaks it and gives rubble, its ward throws rubble, and its blade stops bolts from the front
## (see blocks() and _strike). With a Wrecking Ball it swings the boulder on a chain for as long as the ward is held.
## Magic Show: doubles that mirror the tank's driving. They are Tanks too, but not in `tanks`, and nothing can hurt them: one hit
## and they are gone for a while. Hopping swaps places with one. Their fake bolts are made in _volley.

const MOST_RUBBLE := 3
const DIG := 0.32            ## Seconds of pushing until a wall gives way.
const SCRAPE := 9.0          ## Seconds until an empty bulldozer has scraped up something to throw.
const RELOAD := 0.6          ## How long a thrower waits, compared with a ward.
const BOULDER := {"dmg": 32.0, "bs": 500.0, "br": 14.0, "kb": 420.0, "bounce": 0, "plough": 1, "life": 1.7}
const CHAIN := 60.0          ## How far outside the tank a wrecking ball circles.
const SWING := 34.0          ## What it does to whoever it touches.
const SWING_BALL := 420.0    ## The speed it gives a ball in Cauldron Ball.
const SWING_MOST := 5.0      ## Seconds it can be held.
const MIRRORS: Array[Vector2] = [Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]


# --- Bulldozer ---

## Pushing against a wall. The edge of the arena, bumpers, tunnels and everything that moves stay where they are.
func _dig(p: Tank, dt: float, walls: Array) -> void:
	if p.rubble > 0:
		p.scrape_t = SCRAPE
	else:
		p.scrape_t -= dt
		if p.scrape_t <= 0.0:
			_scoop(p)
	var w := digging(p, walls, broken)
	if not w:
		p.dig_t = 0.0
		return
	p.dig_t += dt
	if p.dig_t >= DIG:
		p.dig_t = 0.0
		broken |= 1 << w.i
		_event(Ev.WALL, w.middle(), w.i, 1)
		_scoop(p)


## The wall that a bulldozer pushes against and can break, or null. `gone` are the broken ones. A guest asks this too, see main.gd.
static func digging(p: Tank, walls: Array, gone: int) -> Maps.Solid:
	var way := -p.move if backward(p) else p.move
	if way == Vector2.ZERO or p.air > 0.0 or p.ice > 0.0:
		return null
	for w: Maps.Solid in walls:
		if breakable(w, gone) and w.touches(p.pos + way.normalized() * 5.0, p.s.r):
			return w
	return null


static func breakable(w: Maps.Solid, gone: int) -> bool:
	return not (w.pinata or w.bumper or w.tunnel or w.train or w.moves or w.gate or w.bell or w.keg or w.gun or w.pull > 0.0 or gone >> w.i & 1)


func _scoop(p: Tank) -> void:
	if p.rubble < MOST_RUBBLE:
		p.rubble += 1
		_event(Ev.RUBBLE, p.pos, p.c)


## What a bulldozer does instead of warding.
func _throw(p: Tank) -> void:
	if p.rubble <= 0 or p.swing:
		return
	p.rubble -= 1
	var b := _bolt(p, p.pos, p.aim, _special("boulder", BOULDER))
	b.kind = Kind.BOULDER
	if p.s.wrecking:
		b.kind = Kind.BALL
		b.orbiting = true
		b.orbit = p.aim
		b.pos += Vector2.from_angle(p.aim) * (p.s.r + CHAIN)
		b.life = SWING_MOST
		p.swing = b
		p.ward_cd = p.s.ward_cd
	else:
		_let_go(p, b, 1.0)
	bolts.append(b)


## Sends a boulder off to where its tank aims.
func _let_go(p: Tank, b: Bolt, power: float) -> void:
	b.pos = p.pos + Vector2.from_angle(p.aim) * (p.s.r + b.r)
	b.vel = Vector2.from_angle(p.aim) * float(b.s.bs) * sqrt(power)
	b.d = b.s.dmg * power
	p.ward_cd = p.s.ward_cd * RELOAD
	p.vanish = 0.0
	p.shown = SHOWN
	_event(Ev.BOULDER, b.pos, p.c)
	_ward_extras(p)


## Moves a wrecking ball around its tank. Returns whether it is still there.
func _swing(b: Bolt, dt: float, armed: bool) -> bool:
	var p := b.o
	if p.swing != b or not p.alive:
		p.swing = null
		_event(Ev.FIZZ, b.pos, p.c)
		return false
	if not p.hold or b.age > b.life:
		p.swing = null
		b.kind = Kind.BOULDER
		b.orbiting = false
		b.life = b.s.life
		_let_go(p, b, lerpf(1.1, 1.8, minf(1.0, b.age / 0.9)))
		b.age = 0.0
		return true
	b.orbit += 6.0 * dt
	b.pos = p.pos + Vector2.from_angle(b.orbit) * (p.s.r + CHAIN)
	b.vel = Vector2.from_angle(b.orbit + PI / 2.0) * 420.0
	if not armed:
		return true
	for q: Bolt in _flags.loose:
		if q.o != p and not mates(q.o, p) and not q.orbiting and q.age < q.life and q.pos.distance_squared_to(b.pos) < (q.r + b.r + 4.0) * (q.r + b.r + 4.0):
			q.age = 99.0
			_event(Ev.CLANG, b.pos, p.c)
	if b.age < b.turn_t:
		return true
	if balls and _swat_ball(b.pos, b.r, p.pos.direction_to(b.pos) * SWING_BALL, p):
		b.turn_t = b.age + 0.45
	for q in tanks:
		if q == p or mates(p, q) or not q.alive or q.out_of_reach() or q.pos.distance_to(b.pos) > q.s.r + b.r:
			continue
		b.turn_t = b.age + 0.45
		_event(Ev.CLANG if q.ward > 0.0 else Ev.HIT, b.pos, p.c, 3, q.c)
		if q.ward <= 0.0:
			q.vel += p.pos.direction_to(q.pos) * 640.0
			_hurt(q, SWING, p, Why.SWING)
	return true


# --- Magic Show ---

## Keeps the doubles of a tank company: brings them back, drives them, and sees what they run into.
func _lead(p: Tank, dt: float, walls: Array, armed: bool) -> void:
	if p.c == boss:
		return
	p.trick_t -= dt
	if armed and p.doubles.size() < p.s.show:
		p.show_t -= dt
		if p.show_t <= 0.0 and p.air <= 0.0:
			_split(p)
	for d: Tank in p.doubles.duplicate():
		d.s = p.s
		d.hp = p.hp
		d.hat = p.hat
		d.ward = p.ward
		d.slow = p.slow
		d.ice = p.ice
		d.muddle = p.muddle
		d.zoom = p.zoom
		d.move = p.move * d.mirror
		move_tank(d, dt, walls, rules, map)
		d.landed = false
		d.bumped = false
		d.tubed = false
		d.sprung = false
		_point(p, d, dt)
		if armed and (d.struck or _is_lost(d)):
			_pop_double(p, d, null)
		d.struck = false
	if not armed:
		return
	for q in tanks:
		if q == p or not q.alive or q.out_of_reach() or mates(p, q):
			continue
		for d: Tank in p.doubles.duplicate():
			if d.air <= 0.0 and q.pos.distance_to(d.pos) < q.s.r + d.s.r:
				_pop_double(p, d, q)


## All doubles step out of the tank itself, so nobody can tell which one is new.
func _split(p: Tank) -> void:
	for way in MIRRORS.slice(0, p.s.show):
		if p.doubles.any(func(d): return d.mirror == way):
			continue
		var d := Tank.new()
		d.c = p.c
		d.mirror = way
		d.alive = true
		d.pos = p.pos
		d.vel = p.vel * way
		d.h = p.h
		d.aim = p.aim
		d.s = p.s
		d.size = p.size
		p.doubles.append(d)
	p.show_t = 0.0


## A double aims at whoever its tank aims at, missing by as much. With nobody there it aims like a mirror.
func _point(p: Tank, d: Tank, dt: float) -> void:
	var off := 0.8
	var foe: Tank = null
	for q in tanks:
		if q != p and q.alive and not mates(p, q) and not unseen(q, p.pos):
			var by := angle_difference(p.pos.angle_to_point(q.pos), p.aim)
			if absf(by) < absf(off):
				off = by
				foe = q
	var want := d.pos.angle_to_point(foe.pos) + off if foe else (Vector2.from_angle(p.aim) * d.mirror).angle()
	d.aim = p.aim if d.pos.distance_squared_to(p.pos) < 100.0 else rotate_toward(d.aim, want, 14.0 * dt)


## Whether a double has driven into something that a tank would suffer from.
func _is_lost(d: Tank) -> bool:
	if d.air > 0.0:
		return false
	return Maps.gaps(map) and _over_gap(d.pos, -4.0, t) or has("hole") and d.pos.distance_to(Vector2(W, H) / 2.0) < 34.0 \
		or lava > 0.0 and not Rect2(lava, lava, W - 2.0 * lava, maxf(0.0, H - 2.0 * lava)).has_point(d.pos)


## The double that a hop would swap places with: the one that is most in the direction of driving. null if all of them are too close,
## and then it is a hop like any other.
## Right at that distance two computers can disagree, so with `trade` the player's own one has decided: 1 for a hop, 2 for swapping.
static func stand_in(at: Vector2, move: Vector2, doubles: Array, trade := 0) -> Variant:
	var out: Variant = null
	var best := -INF
	for d in doubles:
		var to: Vector2 = Vector2(d.x, d.y) - at if d is Dictionary else d.pos - at
		if trade != 1 and to.length() > SWAP_FROM * (0.6 if trade == 2 else 1.0) and to.normalized().dot(move) > best:
			best = to.normalized().dot(move)
			out = d
	return out


## Nobody else is told. Everything a hop does, happens where the tank was.
func _switch(p: Tank, d: Tank) -> void:
	var was := [p.pos, p.vel, p.h]
	p.pos = d.pos; p.vel = d.vel; p.h = d.h
	d.pos = was[0]; d.vel = was[1]; d.h = was[2]
	p.trick_t = 3.0
	p.safe = p.pos
	p.trail_at = p.pos
	_mixed_up(p, d)
	_event(Ev.SWITCH, p.pos, p.c)


## In sim_bots.gd: bots don't notice either.
func _mixed_up(_p: Tank, _d: Tank) -> void:
	pass


## In sim_things.gd, because it does more than this file knows about.
func _ward_extras(_p: Tank) -> void:
	pass
