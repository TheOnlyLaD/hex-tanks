class_name MouseRun
extends RefCounted
## My own wind-up mouse, once my tank has fizzled in an online match. My computer alone decides where it goes and when it is squashed,
## by what my screen shows, and tells the host. What the host makes of it is in sim_mice.gd, how it looks in mice_view.gd.

const POP_OUT := 0.6         ## Seconds after the fizzle until it comes out of the wreck.
const SPEED := 270.0         ## A little faster than a plain tank.
const HOP := [430.0, 0.36]   ## Speed and seconds.
const HOP_EVERY := 1.1
const DAZED := 1.0           ## Seconds nothing can squash it after it is back up.
const PRESSES := 40.0        ## Only a tank that moves this fast squashes it. Under one that stands still there is room to hide.
const FELT: Array[String] = ["ice", "hole", "spin", "wrap"]  ## House rules that move a mouse as well.
const NOBODY := 7

var body: Sim.Tank           ## null while there is none
var squashed := 0            ## how often, 0 to 31 and round again
var squasher := NOBODY       ## the slot of the tank that did it last
var cheese := 0              ## in this match, as the host counts
var ever := 0                ## in this game
var bites := 0               ## the same, as seen here
var _out := 0.0              # seconds since the fizzle
var _flat := 0.0             # seconds left
var _calm := 0.0             # seconds left in which nothing squashes it
var _eaten := {}             # cheese -> when, as the host needs a moment to take it away


func clear() -> void:
	body = null
	_out = 0.0
	_flat = 0.0
	_eaten.clear()


func new_game() -> void:
	clear()
	cheese = 0
	ever = 0
	bites = 0


func is_flat() -> bool:
	return _flat > 0.0


func dazed() -> bool:
	return _calm > 0.0 and _flat <= 0.0


## What goes to the host with the controls.
func news() -> Dictionary:
	return {"mouse": body.pos if body else Vector2.INF, "mouse_air": body != null and body.air > 0.0, "squashed": squashed, "squasher": squasher}


func hop() -> bool:
	if not body or _flat > 0.0 or not Sim.can_hop(body):
		return false
	Sim.start_hop(body)
	body.hop_cd = HOP_EVERY
	return true


## The host says I ate this one. Whether that is news.
func missed(at: Vector2) -> bool:
	if _eaten.has(at):
		return false
	_eaten[at] = INF
	bites += 1
	return true


## The cheeses that still lie there for me.
func left(cheeses: Array) -> Array:
	return cheeses.filter(func(at): return not _eaten.has(at))


## One picture's worth of driving. `now` is the game clock of what is on screen, in seconds, and `world` what it shows: map, broken, lava,
## rules, tanks as [where, radius, slot, speed], bolts as [where, radius] and cheeses. Tells what happened: "pop", "squish" and "nibble".
func run(dt: float, now: float, wreck: Vector2, move: Vector2, world: Dictionary) -> Array[String]:
	var news: Array[String] = []
	_out += dt
	var walls := Sim.live_walls(world.map, world.broken, now)
	if not body:
		if _out < POP_OUT:
			return news
		body = Sim.Tank.new()
		body.s = Cards.stats([], [])
		body.s.merge({"r": Sim.MOUSE_R, "spd": SPEED, "hop_v": HOP[0], "hop_t": HOP[1]}, true)
		body.hp = 1.0
		body.s.hp = 1.0
		body.pos = _dry(wreck, world, walls, now)
		body.safe = body.pos
		_calm = DAZED
		news.append("pop")
	for at in _eaten.keys():
		if now - _eaten[at] > 1.5 or now < _eaten[at]:
			_eaten.erase(at)
	if _flat > 0.0:
		_flat -= dt
		if _flat > 0.0:
			return news
		body.pos = _dry(body.safe, world, walls, now)
		body.vel = Vector2.ZERO
		_calm = DAZED
		news.append("pop")
	_calm = maxf(0.0, _calm - dt)
	body.hop_cd -= dt
	body.move = move
	var active: Array = world.rules.filter(func(r): return FELT.has(Cards.LIST[r].id))
	var left_dt := minf(dt, 0.1)
	while left_dt > 0.0:  # small steps, or it would slip through thin walls on a slow computer
		Sim.move_tank(body, minf(left_dt, 1.0 / 60.0), walls, active, world.map)
		left_dt -= 1.0 / 60.0
	var hurt := body.struck and _calm <= 0.0
	body.struck = false
	if body.air <= 0.0:
		if not _dry_at(body.pos, 0.0, world, now):
			hurt = true  # a fall doesn't wait until it is no longer dazed
			squasher = NOBODY
		elif _dry_at(body.pos, 14.0, world, now):
			body.safe = body.pos
		if not hurt and _calm <= 0.0:
			squasher = _under(world)
			hurt = squasher >= 0
			squasher = squasher if hurt else NOBODY
	if hurt:
		_flat = Sim.FLAT
		body.air = 0.0
		squashed = (squashed + 1) & 31
		news.append("squish")
		return news
	for at: Vector2 in left(world.cheeses):
		if body.pos.distance_to(at) < Sim.NIBBLE - 3.0:  # a little less than the host's, so that it always agrees
			_eaten[at] = now
			bites += 1
			news.append("nibble")
	return news


## Who or what is on top of it: a slot, NOBODY for a bolt, or -1.
func _under(world: Dictionary) -> int:
	for q in world.tanks:
		if q[3] > PRESSES and body.pos.distance_to(q[0]) < q[1] + Sim.MOUSE_R * 0.4:
			return q[2]
	for o in world.bolts:
		if body.pos.distance_to(o[0]) < o[1] + Sim.MOUSE_R * 0.8:
			return NOBODY
	return -1


static func _dry_at(at: Vector2, margin: float, world: Dictionary, now: float) -> bool:
	var edge: float = world.lava + margin if world.lava > 0.0 else 0.0
	return Rect2(edge, edge, Sim.W - 2.0 * edge, maxf(0.0, Sim.H - 2.0 * edge)).has_point(at) and not Maps.over_gap(world.map, at, margin, now, world.broken)


## The nearest place to `at` with solid ground and no wall.
static func _dry(at: Vector2, world: Dictionary, walls: Array, now: float) -> Vector2:
	var r := Sim.MOUSE_R
	at = at.clamp(Vector2(r, r), Vector2(Sim.W - r, Sim.H - r))
	for ring in 40:
		for i in 1 if ring == 0 else 12:
			var to := at + Vector2.from_angle(TAU * i / 12.0) * ring * 18.0
			if Rect2(r, r, Sim.W - 2.0 * r, Sim.H - 2.0 * r).has_point(to) and _dry_at(to, 14.0, world, now) and not walls.any(func(w): return w.touches(to, r + 2.0)):
				return to
	return at
