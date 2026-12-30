class_name ClockLooks
extends RefCounted
## What a Grandfather Clock looks like: the deck is a big dial whose hands go round the wizard, and at the back stands the case with
## its pendulum. See ClassLooks.

const WOOD := Color("7a4426")
const RED := Color("9a5a30")
const FACE := Color("fff3d6")
const INK := Color("33241c")
const BRASS := Color("e8b23a")
const PALE := Color("d9ecff")

var _long: Node3D
var _short: Node3D
var _swing: Node3D
var _bird: Node3D
var _wound := 0.0


func build(tank: TankView) -> void:
	var lift := tank.count("wheels") * 0.22
	var hull := tank.hull
	var c: Color = Shapes.COLOURS[tank.colour]
	var gold := tank.count("twice") > 0
	var body := dial(c, 1.62).map(func(q): return [q[0], _at(Vector3(0.12, 1.02 + lift, 0)) * q[1], q[2]])
	var x := -1.42
	body.append([Shapes.box(Vector3(0.62, 0.5, 1.3), 0.06), _at(Vector3(x, 0.9 + lift, 0)), WOOD])  # the case, open to both sides
	for z in [-0.48, 0.48]:
		body.append([Shapes.box(Vector3(0.5, 1.4, 0.16), 0.04), _at(Vector3(x, 1.8 + lift, z)), RED])
	body.append([Shapes.box(Vector3(0.08, 1.4, 0.8), 0.02), _at(Vector3(x, 1.8 + lift, 0)), INK])
	body.append([Shapes.box(Vector3(0.66, 1.0, 1.3), 0.08), _at(Vector3(x, 2.9 + lift, 0)), WOOD])
	for side in [-1.0, 1.0]:  # a face to the front and one to the back
		body.append([Shapes.rod(0.44, 0.44, 0.08, 18), _at(Vector3(x + side * 0.33, 2.9 + lift, 0), Vector3(0, 0, PI / 2)), BRASS])
		body.append([Shapes.rod(0.37, 0.37, 0.1, 18), _at(Vector3(x + side * 0.335, 2.9 + lift, 0), Vector3(0, 0, PI / 2)), FACE])
		body.append([Shapes.box(Vector3(0.12, 0.3, 0.07), 0.01), _at(Vector3(x + side * 0.35, 3.02 + lift, 0)), INK])
		body.append([Shapes.box(Vector3(0.12, 0.07, 0.24), 0.01), _at(Vector3(x + side * 0.35, 2.9 + lift, 0.1)), INK])
		body.append([Shapes.box(Vector3(0.72, 0.16, 0.86), 0.04), _at(Vector3(x, 3.6 + lift, side * 0.34), Vector3(side * 0.5, 0, 0)), c])  # the gable
	body.append([Shapes.ball(0.17), _at(Vector3(x, 3.95 + lift, 0)), BRASS])
	if tank.count("wind2"):  # wings on the case
		for z in [-1.0, 1.0]:
			for k in 3:
				body.append([Shapes.box(Vector3(0.1, 0.22, 0.95 - k * 0.2), 0.05), _at(Vector3(x, 2.75 - k * 0.24 + lift, z * (1.05 - k * 0.1)), Vector3(z * -0.35, 0, 0)), Color("fffdf6") if k % 2 == 0 else PALE])
	if tank.count("bomb"):  # one on each side, ready to be left behind
		for z in [-1.15, 1.15]:
			for q in bomb(c):
				body.append([q[0], _at(Vector3(-0.35, 0.72 + lift, z)) * Transform3D(Basis.from_scale(Vector3.ONE * 0.48)) * q[1], q[2]])
	if gold:  # a second, ghostly rim
		for k in 12:
			var a := k * TAU / 12
			body.append([Shapes.star(4, 0.2, 0.08, 0.06), _at(Vector3(0.12 + cos(a) * 1.72, 1.2 + lift, sin(a) * 1.72), Vector3(-PI / 2, 0, 0)), BRASS if k % 3 else PALE])
	hull.add_child(TrainLooks._put(body))
	_long = _hand(hull, Vector3(0.12, 1.2 + lift, 0), 1.35, 0.16)
	_short = _hand(hull, Vector3(0.12, 1.16 + lift, 0), 0.98, 0.24)
	_swing = Node3D.new()
	hull.add_child(_swing)
	_swing.position = Vector3(x + 0.14, 2.42 + lift, 0)
	_swing.add_child(TrainLooks._put([[Shapes.box(Vector3(0.06, 0.95, 0.07), 0.02), _at(Vector3(0, -0.45, 0)), BRASS], [Shapes.rod(0.24, 0.24, 0.1, 14), _at(Vector3(0, -0.95, 0), Vector3(0, 0, PI / 2)), BRASS]]))
	if tank.count("cuckoo"):  # on a spring, in and out of the roof
		_bird = Node3D.new()
		hull.add_child(_bird)
		_bird.position = Vector3(x, 3.7 + lift, 0)
		var out := cuckoo(c).map(func(q): return [q[0], _at(Vector3(0.1, 0.55, 0)) * q[1], q[2]])
		for k in 5:
			out.append([Shapes.box(Vector3(0.3, 0.05, 0.3), 0.02), _at(Vector3(0, k * 0.09, 0), Vector3(0, 0, 0.25 if k % 2 else -0.25)), Color("c3ced4")])
		_bird.add_child(TrainLooks._put(out))


func pose(p: Dictionary, dt: float, time: float) -> void:
	if not _long:
		return
	_wound = maxf(0.0, _wound - dt * 1.6)
	var tick := floorf(time * 2.0) + minf(1.0, fposmod(time * 2.0, 1.0) * 5.0)  # it jumps from one mark to the next
	_long.rotation.y = -tick * TAU / 12.0 + _wound * TAU * 2.0
	_short.rotation.y = -tick * TAU / 144.0 - 1.0 + _wound * TAU
	_swing.rotation.x = sin(time * PI * 2.0) * 0.32
	if _bird:
		_bird.scale.y = 0.35 + 0.65 * clampf(sin(time * 1.6) * 5.0 - 3.0 + _wound * 6.0, 0.0, 1.0)


## It has just gone back: the hands race round the wrong way.
func rewind() -> void:
	_wound = 1.0


func _hand(hull: Node3D, at: Vector3, long: float, broad: float) -> Node3D:
	var out := Node3D.new()
	hull.add_child(out)
	out.position = at
	out.add_child(TrainLooks._put([[Shapes.box(Vector3(long, 0.05, broad * 0.6), 0.02), _at(Vector3(long / 2.0, 0, 0)), INK], [Shapes.star(3, broad * 1.3, broad * 0.65, 0.05), _at(Vector3(long, 0, 0), Vector3(-PI / 2, 0, 0)), INK]]))
	return out


## A dial lying flat, in pieces for Shapes.merge().
static func dial(c: Color, r: float) -> Array:
	var out := [[Shapes.rod(r, r, 0.12, 30), _at(Vector3.ZERO), BRASS], [Shapes.rod(r * 0.93, r * 0.93, 0.16, 30), _at(Vector3.ZERO), c], [Shapes.rod(r * 0.84, r * 0.84, 0.2, 30), _at(Vector3.ZERO), FACE]]
	for k in 12:
		var a := k * TAU / 12
		var long := 0.34 if k % 3 == 0 else 0.2
		out.append([Shapes.box(Vector3(long, 0.04, 0.13 if k % 3 == 0 else 0.07), 0.01), _at(Vector3(cos(a), 0, sin(a)) * r * 0.72 + Vector3(0, 0.11, 0), Vector3(0, -a, 0)), INK])
	return out


## Where it would go back to: a pale dial on the floor with a pointed hat's shadow on it.
static func past(c: Color) -> Array:
	var flat := Vector3(-PI / 2, 0, 0)
	var out := [[Shapes.cutout(Shapes.circle(28, 1.25, 1.25), 0.03), _at(Vector3(0, 0.02, 0), flat), c], [Shapes.cutout(Shapes.circle(28, 1.08), 0.03), _at(Vector3(0, 0.04, 0), flat), PALE]]
	for k in 12:
		var a := k * TAU / 12
		out.append([Shapes.box(Vector3(0.26 if k % 3 == 0 else 0.13, 0.03, 0.09), 0.01), _at(Vector3(cos(a) * 0.86, 0.07, sin(a) * 0.86), Vector3(0, -a, 0)), c.darkened(0.3)])
	out.append([Shapes.box(Vector3(0.72, 0.04, 0.1), 0.02), _at(Vector3(0.3, 0.1, 0)), INK])
	out.append([Shapes.box(Vector3(0.1, 0.04, 0.5), 0.02), _at(Vector3(0, 0.1, -0.22)), INK])
	return out


## Itself, three seconds late: a pale cardboard tank with its colour on the hat.
static func shade(c: Color) -> Array:
	var hat := [Vector2(-0.95, 0.68), Vector2(1.05, 0.62), Vector2(0.62, 0.86), Vector2(0.35, 1.5), Vector2(0.55, 2.0), Vector2(0.05, 1.8), Vector2(-0.45, 0.88)]
	return [[Shapes.cutout(TankView.TWIN, 0.14), _at(Vector3.ZERO), PALE], [Shapes.cutout(hat, 0.1), _at(Vector3(0, 0, 0.09)), c.lightened(0.35)],
		[Shapes.rod(0.4, 0.4, 0.1, 16), _at(Vector3(0, -0.15, 0.1), Vector3(PI / 2, 0, 0)), FACE], [Shapes.box(Vector3(0.07, 0.3, 0.06), 0.01), _at(Vector3(0, -0.02, 0.17)), INK], [Shapes.box(Vector3(0.24, 0.07, 0.06), 0.01), _at(Vector3(0.09, -0.15, 0.17)), INK]]


## A little bird facing +X.
static func cuckoo(c: Color) -> Array:
	var out := [[Shapes.ball(0.34, 0.9), _at(Vector3.ZERO), Color("fffdf6")], [Shapes.ball(0.26), _at(Vector3(0.24, 0.32, 0)), c], [Shapes.rod(0.1, 0.0, 0.32, 6), _at(Vector3(0.6, 0.32, 0), Vector3(0, 0, -PI / 2)), Color("ff8a2c")]]
	for z in [-0.13, 0.13]:
		out.append([Shapes.ball(0.06), _at(Vector3(0.42, 0.42, z)), INK])
		out.append([Shapes.box(Vector3(0.44, 0.07, 0.5), 0.03), _at(Vector3(-0.05, 0.12, z * 3.6), Vector3(z * -3.0, 0, 0)), c])
	out.append([Shapes.box(Vector3(0.45, 0.07, 0.24), 0.03), _at(Vector3(-0.44, 0.1, 0), Vector3(0, 0, -0.4)), c])
	return out


## Round, with a dial on it and a fuse.
static func bomb(c: Color) -> Array:
	var out := [[Shapes.ball(0.85), _at(Vector3(0, 0.85, 0)), INK], [Shapes.rod(0.24, 0.24, 0.24, 10), _at(Vector3(0, 1.72, 0)), Color("8d9aa1")], [Shapes.rod(0.05, 0.05, 0.42, 6), _at(Vector3(0.08, 1.98, 0), Vector3(0, 0, -0.4)), FACE], [Shapes.star(6, 0.3, 0.14, 0.1), _at(Vector3(0.2, 2.25, 0)), Color("ffc21f")]]
	var lean := _at(Vector3(0, 1.38, 0.68), Vector3(PI / 2 - 0.75, 0, 0))
	out.append([Shapes.rod(0.55, 0.55, 0.1, 18), lean, c])
	out.append([Shapes.rod(0.45, 0.45, 0.14, 18), lean, FACE])
	out.append([Shapes.box(Vector3(0.08, 0.06, 0.38), 0.01), lean * _at(Vector3(0, 0.09, -0.14)), INK])
	out.append([Shapes.box(Vector3(0.28, 0.06, 0.08), 0.01), lean * _at(Vector3(0.12, 0.09, 0)), INK])
	return out


static func _at(pos: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), pos)
