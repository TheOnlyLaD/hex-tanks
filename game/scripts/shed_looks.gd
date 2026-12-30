class_name ShedLooks
extends RefCounted
## The Garden Shed for one TankView: a wooden shed on the back, flower boxes along both sides, and what its cards add. The flowers it
## plants and the stumps they leave are here too, for spells_view.gd, and so is what holds a tank that drove into a trap.

const PLANK := Color("c98f55")
const DARK := Color("7d4d26")
const LEAF := Color("5fae45")
const STEM := Color("3f7a24")
const EARTH := Color("5a3a24")
const WHITE := Color("fffdf6")
const YOLK := Color("ffc94a")
const ROOF := Color("4f7f8c")
const PETALS := [Color("ee5f96"), Color("fffdf6"), Color("f8cf3a"), Color("ff8a5c")]

var _tank: TankView
var _door: Node3D
var _jaw: Node3D
var _head: Node3D
var _sun: Node3D
var _stink: Array[Node3D] = []
var _nods: Array[Node3D] = []
var _grip: Node3D
var kraken := 0.0             # seconds a kraken holds this tank, not a flower


static func _at(pos: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), pos)


func _glue(parent: Node3D, pieces: Array) -> MeshInstance3D:
	return Shapes.put(parent, Shapes.merge(pieces), Shapes.merged_paint(0.05))


func build(tank: TankView) -> void:
	_tank = tank
	if not tank.count("shed"):
		return
	var lift := tank.count("wheels") * 0.22
	_shed(lift)
	_boxes(lift)
	if tank.count("compost"):  # a crate of leftovers
		var heap := [[Shapes.box(Vector3(0.75, 0.6, 0.75), 0.04), _at(Vector3(0, 0.3, 0)), DARK], [Shapes.ball(0.4, 0.75), _at(Vector3(0, 0.6, 0)), EARTH], [Shapes.ball(0.13), _at(Vector3(0.2, 0.84, 0.14)), Color("e0301e")],
			[Shapes.box(Vector3(0.42, 0.1, 0.12), 0.04), _at(Vector3(-0.08, 0.92, 0.1), Vector3(0, 0.7, 0.3)), Color("ffe36a")], [Shapes.ball(0.16, 0.5), _at(Vector3(-0.05, 0.86, -0.2)), LEAF]]
		for y in [0.16, 0.42]:
			heap.append([Shapes.box(Vector3(0.79, 0.1, 0.79), 0.02), _at(Vector3(0, y, 0)), PLANK])
		var crate := _tank._spot(tank.hull, Vector3(0.62, 1.1 + lift, 0.5))
		_glue(crate, heap)
		for k in 2:
			var puff := _tank._spot(crate, Vector3(k * 0.24 - 0.12, 1.2, 0))
			Shapes.put(puff, Shapes.star(5, 0.17, 0.11, 0.05), Shapes.paint(Color("a6d94a"), 0.03, 0.6), Vector3.ZERO, Vector3(-0.8, 0, 0), false)
			_stink.append(puff)
	if tank.count("trap"):  # one of them rides along, and is hungry
		var pot := _tank._spot(tank.hull, Vector3(0.62, 1.08 + lift, -0.62))
		_glue(pot, [[Shapes.rod(0.22, 0.32, 0.4, 9), _at(Vector3(0, 0.2, 0)), Color("c4623a")], [Shapes.rod(0.08, 0.07, 1.1, 6), _at(Vector3(0.02, 0.9, 0), Vector3(0, 0, -0.12)), STEM]])
		_head = _tank._spot(pot, Vector3(0.1, 1.5, 0))
		_glue(_head, _half_mouth())
		_jaw = _tank._spot(_head, Vector3.ZERO)
		_glue(_jaw, _half_mouth(-1.0))
	if tank.count("overgrown"):  # it has taken over the roof
		var green := []
		for k in 13:
			var a := k * 2.4
			green.append([Shapes.ball(0.2 + 0.07 * (k % 3), 0.7), _at(Vector3(-1.42 + cos(a) * 0.62, 2.62 + lift + 0.35 * sin(k * 1.7), sin(a) * 0.95)), LEAF if k % 2 else LEAF.lightened(0.16)])
		for k in 5:
			green.append([Shapes.rod(0.05, 0.07, 1.3, 5), _at(Vector3(-0.68 - k * 0.35, 1.8 + lift, 0.95 if k % 2 else -0.95), Vector3(0.1, 0, 0.22 * (k - 2))), STEM])
			green.append(_petal_ring(Vector3(-1.95 + k * 0.28, 2.95 + lift, 0.75 * sin(k * 2.2)), 0.2, PETALS[k % 4])[0])
			green.append([Shapes.ball(0.09), _at(Vector3(-1.95 + k * 0.28, 3.03 + lift, 0.75 * sin(k * 2.2))), YOLK])
		_glue(tank.hull, green)
		_sun = _tank._spot(tank.hull, Vector3(-1.5, 3.1 + lift, 0))
		var bloom := [[Shapes.rod(0.08, 0.08, 1.3, 6), _at(Vector3(0, 0.3, 0)), STEM]]
		bloom.append([Shapes.cutout(Shapes.circle(26, 0.8, 0.56), 0.1), _at(Vector3(0, 1.0, 0.05), Vector3(-0.7, 0, 0)), Color("ffc21f")])
		bloom.append([Shapes.cutout(Shapes.circle(14, 0.42), 0.18), _at(Vector3(0, 1.02, 0.08), Vector3(-0.7, 0, 0)), DARK])
		_glue(_sun, bloom)


func _shed(lift: float) -> void:
	var c: Color = Shapes.COLOURS[_tank.colour]
	var out := []
	for side in [-1.0, 1.0]:
		for k in 5:  # upright planks, no two alike
			out.append([Shapes.box(Vector3(0.265, 1.3 + 0.04 * (k % 2), 0.1), 0.02), _at(Vector3(-1.98 + k * 0.27, 1.65 + lift, side * 0.86)), PLANK if k % 2 else PLANK.darkened(0.12)])
		out.append([Shapes.box(Vector3(0.52, 0.5, 0.06), 0.02), _at(Vector3(-1.44, 1.78 + lift, side * 0.92)), WHITE])  # a window
		out.append([Shapes.box(Vector3(0.4, 0.38, 0.07), 0.01), _at(Vector3(-1.44, 1.78 + lift, side * 0.94)), Color("8fd3e8")])
		out.append([Shapes.box(Vector3(0.05, 0.44, 0.08), 0.0), _at(Vector3(-1.44, 1.78 + lift, side * 0.95)), WHITE])
		out.append([Shapes.box(Vector3(1.6, 0.13, 1.22), 0.03), _at(Vector3(-1.44, 2.62 + lift, side * 0.5), Vector3(side * 0.62, 0, 0)), ROOF])
		for k in 3:  # rows of shingles
			out.append([Shapes.box(Vector3(1.64, 0.05, 0.08), 0.02), _at(Vector3(-1.44, 2.84 + lift - k * 0.24, side * (0.27 + k * 0.33)), Vector3(side * 0.62, 0, 0)), ROOF.lightened(0.18)])
	for k in 6:  # front and back, behind the wizard
		for x in [-2.08, -0.8]:
			out.append([Shapes.box(Vector3(0.1, 1.45 + 0.6 * (1.0 - absf(k - 2.5) / 2.5), 0.29), 0.02), _at(Vector3(x, 1.72 + lift + 0.3 * (1.0 - absf(k - 2.5) / 2.5), (k - 2.5) * 0.3)), PLANK.darkened(0.06) if k % 2 else PLANK.lightened(0.06)])
	out.append([Shapes.box(Vector3(1.72, 0.14, 0.2), 0.04), _at(Vector3(-1.44, 3.0 + lift, 0)), c])  # the ridge
	out.append([Shapes.box(Vector3(1.5, 0.14, 1.85), 0.03), _at(Vector3(-1.44, 0.98 + lift, 0)), DARK])
	_glue(_tank.hull, out)
	_door = _tank._spot(_tank.hull, Vector3(-2.15, 1.62 + lift, -0.36))
	_glue(_door, [[Shapes.box(Vector3(0.08, 1.15, 0.72), 0.02), _at(Vector3(0, 0, 0.36)), c.lerp(DARK, 0.35)], [Shapes.box(Vector3(0.1, 0.1, 0.9), 0.01), _at(Vector3(-0.02, 0, 0.36), Vector3(0.9, 0, 0)), DARK], [Shapes.ball(0.07), _at(Vector3(-0.08, 0, 0.62)), YOLK]])


func _boxes(lift: float) -> void:
	var out := []
	for side in [-1.0, 1.0]:
		out.append([Shapes.box(Vector3(1.35, 0.34, 0.36), 0.03), _at(Vector3(0.12, 1.0 + lift, side * 1.06)), DARK.lightened(0.12)])
		out.append([Shapes.box(Vector3(1.24, 0.08, 0.28), 0.02), _at(Vector3(0.12, 1.18 + lift, side * 1.06)), EARTH])
		for k in 4:
			var n := _tank._spot(_tank.hull, Vector3(-0.36 + k * 0.32, 1.2 + lift, side * 1.06))
			var tall := 0.42 + 0.16 * (k % 2)
			var tone: Color = PETALS[(k + int(side > 0.0)) % 4]
			_glue(n, [[Shapes.rod(0.035, 0.03, tall, 5), _at(Vector3(0, tall / 2.0, 0)), STEM], [Shapes.ball(0.12, 0.5), _at(Vector3(0.09, tall * 0.35, 0)), LEAF]] + _petal_ring(Vector3(0, tall, 0), 0.2, tone) + [[Shapes.ball(0.085), _at(Vector3(0, tall + 0.05, 0.02)), YOLK if tone != YOLK else DARK]])
			_nods.append(n)
	_glue(_tank.hull, out)


## A small flower head lying back toward the camera.
static func _petal_ring(at: Vector3, r: float, tone: Color) -> Array:
	return [[Shapes.cutout(Shapes.circle(10, r, r * 0.62), 0.07), _at(at, Vector3(-0.9, 0, 0)), tone]]


## Half of a trap's mouth, opening toward +X, with teeth along the rim. `way` 1 is the upper half.
static func _half_mouth(way := 1.0) -> Array:
	var out := [[Shapes.ball(0.42, 0.42), _at(Vector3(0.3, 0.1 * way, 0)), LEAF], [Shapes.ball(0.34, 0.3), _at(Vector3(0.34, 0.03 * way, 0)), Color("e8436a")]]
	for k in 5:
		var a := (k - 2) * 0.55
		out.append([Shapes.rod(0.05, 0.0, 0.2, 4) if way < 0.0 else Shapes.rod(0.0, 0.05, 0.2, 4), _at(Vector3(0.3 + cos(a) * 0.38, -0.05 * way, sin(a) * 0.38)), WHITE])
	return out


## A planted flower, about 2 m tall and facing the camera, in pieces for Shapes.merge(). Its petals have its owner's colour.
static func flower(c: Color) -> Array:
	var lean := Vector3(-0.55, 0, 0)
	var out := [[Shapes.cutout(Shapes.circle(12, 0.78, 0.62), 0.06), _at(Vector3(0, 0.03, 0), Vector3(-PI / 2, 0, 0)), EARTH], [Shapes.rod(0.09, 0.07, 1.4, 6), _at(Vector3(0, 0.7, 0)), STEM]]
	for x in [-1.0, 1.0]:
		out.append([Shapes.cutout([Vector2(0, 0), Vector2(0.3 * x, 0.32), Vector2(0.82 * x, 0.34), Vector2(0.45 * x, 0.02)], 0.07), _at(Vector3(0, 0.3 + 0.12 * x, 0.06), Vector3(-0.5, 0, 0)), LEAF])
	var face := _at(Vector3(0, 1.55, 0.08), lean)
	for k in 7:
		var a := k * TAU / 7
		out.append([Shapes.cutout(Shapes.circle(10, 0.31), 0.1), face * _at(Vector3(cos(a) * 0.5, sin(a) * 0.5, 0.02 * (k % 2))), c if k % 2 else c.lightened(0.16)])
	out.append([Shapes.cutout(Shapes.circle(14, 0.4), 0.2), face * _at(Vector3(0, 0, 0.06)), YOLK])
	for x in [-0.14, 0.14]:
		out.append([Shapes.box(Vector3(0.09, 0.17, 0.06), 0.02), face * _at(Vector3(x, 0.07, 0.17)), Color("26170f")])
	out.append([Shapes.box(Vector3(0.2, 0.06, 0.06), 0.02), face * _at(Vector3(0, -0.13, 0.17)), Color("26170f")])
	return out


## What is left while a flower grows back: a stump with one bud.
static func stump(c: Color) -> Array:
	return [[Shapes.cutout(Shapes.circle(12, 0.66, 0.52), 0.06), _at(Vector3(0, 0.03, 0), Vector3(-PI / 2, 0, 0)), EARTH], [Shapes.rod(0.1, 0.07, 0.42, 6), _at(Vector3(0, 0.2, 0)), STEM],
		[Shapes.ball(0.15, 1.3), _at(Vector3(0.04, 0.5, 0)), c], [Shapes.ball(0.16, 0.5), _at(Vector3(0.22, 0.24, 0.1)), LEAF]]


## Any tank can be caught, so this is only made for one that is.
func _hold() -> void:
	_grip = _tank._spot(_tank, Vector3.ZERO)
	var out := []
	for k in 6:
		var a := k * TAU / 6 + 0.3
		var root := Vector3(cos(a) * 1.55, 0, sin(a) * 1.55)
		out.append([Shapes.rod(0.17, 0.1, 1.3, 6), _at(root + Vector3(0, 0.55, 0), Vector3(-sin(a) * 0.6, 0, cos(a) * 0.6)), STEM])
		out.append([Shapes.ball(0.2, 0.6), _at(root * 0.78 + Vector3(0, 1.15, 0)), LEAF])
		out.append([Shapes.rod(0.09, 0.0, 0.3, 4), _at(root * 1.05 + Vector3(0, 0.5, 0), Vector3(0, -a, -1.2)), WHITE])
	out.append([Shapes.ring(1.22, 1.5), _at(Vector3(0, 0.62, 0)), LEAF])
	_glue(_grip, out)


func pose(p: Dictionary, dt: float, time: float) -> void:
	var beat := floorf(time * 12.0) / 12.0
	kraken -= dt
	var caught: bool = p.get("held", false) and kraken <= 0.0
	if caught and not _grip:
		_hold()
	if _grip:
		_grip.visible = caught
		_grip.scale = Vector3.ONE * (1.0 + 0.06 * sin(beat * 16.0))
	for k in _nods.size():
		_nods[k].rotation.z = sin(beat * 2.4 + k * 1.3) * 0.14
	if _door:  # it was never hung quite straight
		_door.rotation.y = -0.25 - 0.25 * absf(sin(beat * 1.6)) - (0.7 if p.air > 0.0 else 0.0)
	if _head:
		var bite := absf(sin(beat * 2.2 + _tank.colour))
		_head.rotation = Vector3(0, sin(beat * 0.9) * 0.6, 0.15 + 0.5 * bite)
		_jaw.rotation.z = -0.95 * bite
	if _sun:
		_sun.rotation.z = sin(beat * 1.5) * 0.1
	for k in _stink.size():
		var rise := fmod(time * 0.5 + k * 0.5, 1.0)
		_stink[k].position.y = 0.95 + rise * 0.8
		_stink[k].scale = Vector3.ONE * maxf(0.05, sin(rise * PI))
