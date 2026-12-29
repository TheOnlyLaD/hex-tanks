class_name Gallery
extends Node3D
## The peanut gallery on screen: the crosshair of a player who has fizzled, and everything that flies in from the sidelines.
## The rules are in sim_gallery.gd. main.gd feeds it. My own throws show at once, everyone else's when the host tells.

signal landed(bonk: Array)   ## A BONK event, at the moment it should be seen and heard.

const STICK_SPEED := 760.0   ## Of the crosshair with a controller, in arena units a second.
const PEAK := 5.0            ## Metres a throw rises above a straight line.
const TOP := 1.4             ## The height at which it lands: about the middle of a tank.
const SIZE := 1.5            ## Of the toys.
const AFTER := 0.55          ## Seconds it bounces on for.

var out := false             ## I have fizzled and can throw.
var spot := Vector2(Sim.W, Sim.H) / 2.0
var aimed := spot            ## Where my last throw went. The host is told this one again and again, in case a packet gets lost.
var throws := 0              ## in this game
var bonks := 0               ## in this match
var mice := {}               ## Colour slot -> where that player's mouse is, as things fly from there
var _ready_at := 0.0         # by the clock of what is on screen, in ms
var _now := 0.0
var _toys: Array[Dictionary] = []   # node, from, to, t, flight, turn
var _bonks: Array[Dictionary] = []  # e, wait


func clear() -> void:
	out = false
	mice.clear()
	for o in _toys:
		o.node.queue_free()
	_toys.clear()
	_bonks.clear()


func new_game() -> void:
	clear()
	throws = 0
	bonks = 0


## `now` is the game clock of the moment on screen, in ms.
func follow(am_out: bool, now: float) -> void:
	_now = now
	if am_out and not out:
		_ready_at = now + Sim.SULK * 1000.0
	out = am_out


## Moves the crosshair: to `pointer`, or by a stick.
func aim(pointer: Vector2, stick: Vector2, dt: float) -> void:
	if stick != Vector2.ZERO:
		spot += stick * STICK_SPEED * dt
	elif pointer != Vector2.INF:
		spot = pointer
	spot = spot.clamp(Vector2.ZERO, Vector2(Sim.W, Sim.H))


## How far the next throw is, 0 to 1.
func charge() -> float:
	return clampf(1.0 - (_ready_at - _now) / (Sim.THROW_EVERY * 1000.0), 0.0, 1.0)


func can_throw() -> bool:
	return out and _now >= _ready_at


## Mine, drawn without waiting for the host.
func throw_mine(slot: int, toy: int) -> void:
	_ready_at = _now + Sim.THROW_EVERY * 1000.0
	throws += 1
	aimed = spot
	_fly(slot, spot, toy, Sim.FLIGHT)


## Someone else's THROW. `behind` is how many seconds the picture lags behind the updates.
func throw_theirs(e: Array, behind: float) -> void:
	_fly(e[4], Vector2(e[2], e[3]), e[5], clampf(e[6] / 100.0 + behind, 0.15, 1.2))


func bonk(e: Array, behind: float) -> void:
	_bonks.append({"e": e, "wait": behind})


## From the player's mouse. Without one, out of the audience: from beyond the near edge, each player from a place of their own.
func _fly(slot: int, at: Vector2, toy: int, flight: float) -> void:
	var node := make(toy)
	add_child(node)
	var to := Shapes.at(at.x, at.y, TOP)
	var from := Vector3(lerpf(to.x, (slot - 1.5) * 14.0, 0.6), 4.0, maxf(to.z + 14.0, Sim.H * Shapes.U / 2.0 + 2.0))
	if mice.has(slot):
		from = Shapes.at(mice[slot].x, mice[slot].y, 1.0)
	node.position = from
	node.scale = Vector3.ONE * SIZE
	_toys.append({"node": node, "from": from, "to": to, "t": 0.0, "flight": flight, "turn": Vector3(randf_range(5, 9), randf_range(-4, 4), randf_range(-3, 3)), "side": randf_range(-1.6, 1.6)})


## In paper white, duck yellow and crust brown. Never a player's colour with a trail, so nobody takes it for a bolt.
static func make(toy: int) -> Node3D:
	var node := Node3D.new()
	match toy:
		1:
			var yellow := Shapes.paint(Color("ffd84a"), 0.05)
			Shapes.put(node, Shapes.ball(0.42, 0.8), yellow)
			Shapes.put(node, Shapes.ball(0.27), yellow, Vector3(0, 0.42, 0.2))
			Shapes.put(node, Shapes.box(Vector3(0.24, 0.1, 0.22), 0.04), Shapes.paint(Color("ff8a2c"), 0.04), Vector3(0, 0.38, 0.5))
			for x in [-0.12, 0.12]:
				Shapes.put(node, Shapes.ball(0.05), Shapes.paint(Color("2b2320"), 0.0), Vector3(x, 0.5, 0.42))
		2:
			Shapes.put(node, Shapes.ball(0.46, 0.68), Shapes.paint(Color("c98544"), 0.05))
			for x in [-0.18, 0.0, 0.18]:
				Shapes.put(node, Shapes.box(Vector3(0.07, 0.07, 0.42), 0.03), Shapes.paint(Color("f3d9a4"), 0.0), Vector3(x, 0.3, 0))
		_:
			for turn in [Vector3.ZERO, Vector3(0.8, 0.5, 0.2), Vector3(0.3, 1.0, 0.9)]:
				Shapes.put(node, Shapes.box(Vector3(0.6, 0.6, 0.6), 0.06), Shapes.paint(Color("fffaf0"), 0.04), Vector3.ZERO, turn)
	return node


func _process(dt: float) -> void:
	for o in _toys:
		o.t += dt
		var node: Node3D = o.node
		node.rotation += o.turn * dt
		if o.t < o.flight:
			var k: float = o.t / o.flight
			node.position = o.from.lerp(o.to, k) + Vector3(0, sin(k * PI) * PEAK, 0)
		else:  # up once more, off a tank or the floor, and gone
			var k: float = (o.t - o.flight) / AFTER
			node.position = o.to + Vector3(o.side * k, 5.0 * k - 6.4 * k * k, 0.9 * k)
			node.scale = Vector3.ONE * SIZE * clampf((1.0 - k) * 3.0, 0.01, 1.0)
	for o in _toys.filter(func(o): return o.t >= o.flight + AFTER):
		o.node.queue_free()
		_toys.erase(o)
	for o in _bonks:
		o.wait -= dt
	for o in _bonks.filter(func(o): return o.wait <= 0.0):
		_bonks.erase(o)
		landed.emit(o.e)
