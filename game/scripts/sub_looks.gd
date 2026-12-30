class_name SubLooks
extends RefCounted
## What a Submarine looks like: a rounded hull with portholes, a tower, fins and a screw. When it dives the whole tank sinks through the
## floor, see sunk(), and only a periscope and the rings around it are left. See ClassLooks.

const BRASS := Color("e8b23a")
const STEEL := Color("8fa3ad")
const DARK := Color("2f3b46")
const GLASS := Color("bff0ff")
const FOAM := Color("f2fcff")
const SEA := Color("39a7d8")
const INK := Color("c2437e")   ## The kraken's arms.
const LEAP := 0.32
const DEEP := 4.6            ## Metres down, so that not even a tall hat sticks out.

var _tank: TankView
var _screw: Node3D
var _scope: Node3D           # what is left above the floor
var _eye: Node3D
var _rings: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _down := 0.0
var _leap := 0.0             # seconds left of jumping out of the water


func build(tank: TankView) -> void:
	var lift := tank.count("wheels") * 0.22
	var hull := tank.hull
	var c: Color = Shapes.COLOURS[tank.colour]
	var body := []
	for z in [-0.92, 0.92]:  # two long floats along the sides, round at both ends
		body.append([Shapes.rod(0.42, 0.42, 2.0, 14), _at(Vector3(0.05, 0.72 + lift, z), Vector3(0, 0, PI / 2)), c])
		for x in [-0.95, 1.05]:
			body.append([Shapes.ball(0.42), _at(Vector3(x, 0.72 + lift, z)), c.darkened(0.12)])
		body.append([Shapes.box(Vector3(2.1, 0.1, 0.14), 0.03), _at(Vector3(0.05, 1.12 + lift, z)), BRASS])
		for x in [-0.55, 0.05, 0.65]:  # portholes
			body.append([Shapes.rod(0.24, 0.24, 0.1, 14), _at(Vector3(x, 0.76 + lift, z * 1.44), Vector3(PI / 2, 0, 0)), BRASS])
			body.append([Shapes.rod(0.17, 0.17, 0.13, 12), _at(Vector3(x, 0.76 + lift, z * 1.44), Vector3(PI / 2, 0, 0)), GLASS])
	body.append([Shapes.ball(0.72, 0.8), _at(Vector3(1.0, 0.68 + lift, 0)), c])  # the nose, with teeth painted on
	for k in 5:
		body.append([Shapes.rod(0.1, 0.0, 0.24, 4), _at(Vector3(1.6 - absf(k - 2) * 0.09, 0.6 + lift, (k - 2) * 0.2), Vector3(0, 0, PI)), FOAM])
	for z in [-0.34, 0.34]:
		body.append([Shapes.ball(0.15), _at(Vector3(1.52, 0.94 + lift, z)), FOAM])
		body.append([Shapes.ball(0.08), _at(Vector3(1.64, 0.96 + lift, z)), DARK])
	body.append([Shapes.box(Vector3(0.9, 0.8, 0.14), 0.05), _at(Vector3(-1.5, 1.1 + lift, 0), Vector3(0, 0, 0.35)), BRASS])  # the rudder
	for z in [-0.9, 0.9]:
		body.append([Shapes.box(Vector3(0.6, 0.1, 0.9), 0.04), _at(Vector3(-1.35, 0.7 + lift, z), Vector3(0, z * 0.4, 0)), BRASS])
	body.append([Shapes.rod(0.62, 0.52, 0.75, 14), _at(Vector3(-0.75, 1.4 + lift, 0)), c.darkened(0.18)])  # the tower
	body.append([Shapes.rod(0.6, 0.6, 0.1, 14), _at(Vector3(-0.75, 1.78 + lift, 0)), BRASS])
	body.append([Shapes.rod(0.09, 0.09, 1.5, 8), _at(Vector3(-0.95, 2.5 + lift, 0)), STEEL])
	body.append([Shapes.rod(0.14, 0.14, 0.5, 8), _at(Vector3(-0.8, 3.2 + lift, 0), Vector3(0, 0, PI / 2)), STEEL])
	body.append([Shapes.ball(0.12), _at(Vector3(-0.55, 3.2 + lift, 0)), GLASS])
	if tank.count("tube"):  # a torpedo under each side of the nose
		for z in [-0.5, 0.5]:
			for q in torpedo(c):
				body.append([q[0], _at(Vector3(1.2, 0.3 + lift, z)) * Transform3D(Basis.from_scale(Vector3.ONE * 0.8)) * q[1], q[2]])
	if tank.count("splash"):  # a wave runs round the hull
		for k in 12:
			var a := k * TAU / 12
			body.append([Shapes.ball(0.26 + 0.07 * (k % 2)), _at(Vector3(cos(a) * 1.55, 0.2, sin(a) * 1.45)), FOAM if k % 2 else GLASS])
	if tank.count("whirl"):  # a pump with a spiral on the tower
		for k in 9:
			var a := k * 0.75
			body.append([Shapes.box(Vector3(0.2, 0.1, 0.13), 0.03), _at(Vector3(-0.75 + cos(a) * (0.08 + k * 0.05), 1.88 + lift, sin(a) * (0.08 + k * 0.05)), Vector3(0, -a - PI / 2, 0)), SEA if k % 2 else FOAM])
	hull.add_child(TrainLooks._put(body))
	_screw = Node3D.new()
	hull.add_child(_screw)
	_screw.position = Vector3(-1.85, 0.72 + lift, 0)
	var blades := [[Shapes.ball(0.14), _at(Vector3.ZERO), BRASS]]
	for k in 4:
		blades.append([Shapes.box(Vector3(0.08, 0.5, 0.24), 0.03), Transform3D(Basis(Vector3.RIGHT, k * PI / 2), Vector3.ZERO) * _at(Vector3(0, 0.3, 0), Vector3(0, 0.6, 0)), BRASS])
	_screw.add_child(TrainLooks._put(blades))
	if tank.count("kraken"):  # its arms hang over the sides and curl
		for k in 6:
			var arm := Node3D.new()
			var a := (k + 0.5) * TAU / 6
			hull.add_child(arm)
			arm.position = Vector3(cos(a) * 1.0, 1.05 + lift, sin(a) * 0.9)
			arm.rotation.y = -a
			arm.add_child(TrainLooks._put(tentacle(0.75)))
			_arms.append(arm)
	_tank = tank
	if is_instance_valid(_scope):
		_scope.queue_free()
	_rings.clear()
	_scope = Node3D.new()
	tank.add_child(_scope)
	_scope.visible = false
	_eye = Node3D.new()
	_scope.add_child(_eye)
	_eye.add_child(TrainLooks._put([[Shapes.rod(0.17, 0.17, 1.7, 10), _at(Vector3(0, 0.85, 0)), STEEL], [Shapes.rod(0.22, 0.22, 0.14, 10), _at(Vector3(0, 1.2, 0)), c], [Shapes.rod(0.22, 0.24, 0.75, 10), _at(Vector3(0.18, 1.75, 0), Vector3(0, 0, -PI / 2)), STEEL],
		[Shapes.rod(0.2, 0.2, 0.1, 10), _at(Vector3(0.58, 1.75, 0), Vector3(0, 0, PI / 2)), GLASS], [Shapes.rod(0.27, 0.27, 0.1, 10), _at(Vector3(0.5, 1.75, 0), Vector3(0, 0, PI / 2)), c]]))
	for k in 3:
		var ring := Node3D.new()
		_scope.add_child(ring)
		ring.add_child(TrainLooks._put([[Shapes.cutout(Shapes.circle(26, 1.0, 1.0), 0.02), _at(Vector3(0, 0.02 + k * 0.012, 0), Vector3(-PI / 2, 0, 0)), [c, FOAM, SEA][k]]]))
		_rings.append(ring)


## It comes up so fast that it leaves the floor for a moment. Only for the eye.
func leap() -> void:
	_leap = LEAP


## How many metres the tank is below the floor by now.
func sunk(p: Dictionary, dt: float) -> float:
	if not _scope:
		return 0.0
	var under: bool = p.get("streak", 0) > 0
	_down = move_toward(_down, 1.0 if under else 0.0, dt * (5.0 if under else 9.0))
	_scope.visible = _down > 0.35
	_leap = maxf(0.0, _leap - dt)
	return _down * _down * DEEP - sin(_leap / LEAP * PI) * 1.1


func pose(p: Dictionary, speed: float, dt: float, time: float) -> void:
	if not _screw:
		return
	_screw.rotation.x += dt * (3.0 + minf(speed, 20.0) * 1.6)
	var beat := floorf(time * 12.0) / 12.0
	for k in _arms.size():
		_arms[k].rotation.z = 0.25 * sin(beat * 2.7 + k * 1.3)
	if _scope.visible:
		_scope.position = _tank._floor.position
		_eye.rotation.y = -p.q
		_eye.position.y = -0.15 + 0.12 * sin(beat * 5.0) - 1.6 * clampf(1.0 - (_down - 0.35) / 0.4, 0.0, 1.0)
		for k in 3:
			var wide: float = [1.45, 1.05, 0.62][k] + 0.1 * sin(beat * 6.0 + k * 1.7)
			_rings[k].scale = Vector3(wide, 1.0, wide)


## One arm that starts at the origin and curls outward along +X, in pieces for Shapes.merge().
static func tentacle(size := 1.0) -> Array:
	var out := []
	var at := Vector2.ZERO
	var a := 0.5
	for k in 8:
		var r := (0.26 - k * 0.024) * size
		out.append([Shapes.ball(r, 1.0, false), _at(Vector3(at.x, at.y, 0)), INK])
		if k % 2:
			out.append([Shapes.ball(r * 0.55, 1.0, false), _at(Vector3(at.x + r * 0.6 * sin(a), at.y - r * 0.6 * cos(a), 0)), Color("ffc0d8")])
		at += Vector2.from_angle(a) * 0.27 * size
		a += -0.55 if k < 3 else 0.62
	return out


## A long arm that stands on the origin and bends over towards +X, with its tip curled up, in pieces for Shapes.merge().
static func long_arm() -> Array:
	var out := []
	var at := Vector2.ZERO
	var a := 1.95
	for k in 13:
		var r := 0.3 - k * 0.019
		out.append([Shapes.ball(r, 1.0, false), _at(Vector3(at.x, at.y, 0)), INK if k % 3 else INK.lightened(0.12)])
		if k % 2 and k < 12:  # suckers on the inside
			out.append([Shapes.ball(r * 0.6, 1.0, false), _at(Vector3(at.x + r * 0.65 * sin(a), at.y - r * 0.65 * cos(a), 0)), Color("ffc0d8")])
		at += Vector2.from_angle(a) * (0.33 - k * 0.012)
		a += -0.2 if k < 8 else 0.75
	return out


## Pointing along +X, about 1.3 m long, in pieces for Shapes.merge().
static func torpedo(c: Color) -> Array:
	var out := [[Shapes.rod(0.2, 0.2, 0.8, 10), _at(Vector3.ZERO, Vector3(0, 0, PI / 2)), STEEL], [Shapes.ball(0.2), _at(Vector3(0.42, 0, 0)), Color("d8323c")], [Shapes.rod(0.22, 0.22, 0.12, 10), _at(Vector3(0.12, 0, 0), Vector3(0, 0, PI / 2)), c]]
	for k in 4:
		out.append([Shapes.box(Vector3(0.28, 0.42, 0.06), 0.02), Transform3D(Basis(Vector3.RIGHT, k * PI / 2 + PI / 4), Vector3.ZERO) * _at(Vector3(-0.42, 0.2, 0)), c])
	return out


## A whirlpool seen from above, about as wide as it catches at once.
static func whirl() -> Array:
	var out := []
	var flat := Vector3(-PI / 2, 0, 0)
	for k in 4:
		out.append([Shapes.cutout(Shapes.circle(24, 3.4 - k * 0.8), 0.03), _at(Vector3(0, 0.01 + k * 0.025, 0), flat), [SEA, SEA.lightened(0.18), SEA.darkened(0.2), DARK][k]])
	for arm in 3:
		for k in 11:
			var a := arm * TAU / 3 + k * 0.42
			var r := 0.6 + k * 0.27
			out.append([Shapes.box(Vector3(0.62, 0.05, 0.1 + 0.02 * k), 0.02, false), _at(Vector3(cos(a) * r, 0.13, sin(a) * r), Vector3(0, -a - PI / 2 + 0.35, 0)), FOAM])
	return out


static func _at(pos: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), pos)
