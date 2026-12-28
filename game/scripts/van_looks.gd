class_name VanLooks
extends RefCounted
## What a Tour Van looks like: two stacks of speakers that jump on the beat, a lamp for every cast of the streak, and the ring that
## closes on it. The ring reaches the van exactly on the beat, see "beat" in main.gd. See ClassLooks.

const BOX := Color("33323b")
const RIM := Color("c3ced4")
const FELT := Color("17151c")
const GOLD := Color("ffc94a")
const PINK := Color("ff4f9a")
const BLUE := Color("35c0ea")
const WIDE := 5.0            ## Where the ring starts, in metres from the middle of a normal tank.
const HOME := 1.9            ## And where it lands.

var _tank: TankView
var _cones: Array[Node3D] = []
var _lamps: Array[MeshInstance3D] = []
var _ring: Node3D
var _home: Node3D
var _hit: Node3D             # over _home, while a cast would count
var _sub: Node3D
var _on: Material
var _off: Material


func build(tank: TankView) -> void:
	_tank = tank
	var lift := tank.count("wheels") * 0.22
	var hull := tank.hull
	var body := []
	for z in [-1.0, 1.0]:
		var x := -0.78
		body.append([Shapes.box(Vector3(0.95, 1.15, 0.72), 0.06), _at(Vector3(x, 1.65 + lift, z * 0.98)), BOX])
		body.append([Shapes.box(Vector3(0.85, 0.85, 0.64), 0.06), _at(Vector3(x, 2.68 + lift, z * 0.98)), BOX.lightened(0.1)])
		for y in [2.24, 1.08]:
			body.append([Shapes.box(Vector3(1.0, 0.09, 0.77), 0.02), _at(Vector3(x, y + lift, z * 0.98)), GOLD])
		_speaker(hull, Vector3(x + 0.49, 1.65 + lift, z * 0.98), Vector3(0, 0, -PI / 2), 0.32)
		_speaker(hull, Vector3(x, 1.65 + lift, z * 1.36), Vector3(z * PI / 2, 0, 0), 0.4)
		_speaker(hull, Vector3(x, 2.68 + lift, z * 1.32), Vector3(z * PI / 2, 0, 0), 0.3)
		_speaker(hull, Vector3(x, 3.12 + lift, z * 0.98), Vector3.ZERO, 0.25)
		for k in 3:  # stripes along the sides
			body.append([Shapes.box(Vector3(1.5 - k * 0.3, 0.1, 0.06), 0.02), _at(Vector3(0.35 - k * 0.12, 0.92 - k * 0.14 + lift, z * 0.76)), [PINK, GOLD, BLUE][k]])
		for k in 4:
			var lamp := Shapes.put(hull, Shapes.ball(0.13), Shapes.paint(RIM), Vector3(0.95 - k * 0.32, 1.27 + lift, z * 0.62))
			_lamps.append(lamp)
	body.append([Shapes.star(5, 0.34, 0.16, 0.08), _at(Vector3(1.0, 0.72 + lift, 0), Vector3(0, PI / 2, 0)), GOLD])
	body.append([Shapes.box(Vector3(0.12, 0.12, 2.0), 0.03), _at(Vector3(-0.85, 3.22 + lift, 0)), RIM])  # a bar with lights between the stacks
	for k in 3:
		body.append([Shapes.rod(0.1, 0.17, 0.26, 8), _at(Vector3(-0.72, 3.12 + lift, (k - 1) * 0.42), Vector3(0, 0, -1.0)), [PINK, GOLD, BLUE][k]])
	_glue(hull, body)
	_on = Shapes.paint(GOLD, 0.04, 2.5)
	_off = Shapes.paint(Color("5b5a66"), 0.04)
	if tank.count("feedback"):  # a microphone on a stand
		var mic := [[Shapes.rod(0.05, 0.05, 1.1, 6), _at(Vector3(0, 0.55, 0)), RIM], [Shapes.rod(0.1, 0.14, 0.36, 8), _at(Vector3(0.1, 1.2, 0), Vector3(0, 0, -0.9)), FELT], [Shapes.ball(0.23), _at(Vector3(0.33, 1.38, 0)), RIM]]
		_glue(tank._spot(hull, Vector3(0.75, 1.1 + lift, 0.0)), mic)
	if tank.count("chord"):  # an electric guitar across the back
		var axe := [[Shapes.box(Vector3(0.14, 0.62, 0.8), 0.1), _at(Vector3(0, 0, 0.22)), Color("e0303e")], [Shapes.box(Vector3(0.14, 0.46, 0.5), 0.1), _at(Vector3(0, 0.08, -0.22), Vector3(0.6, 0, 0)), Color("e0303e")],
			[Shapes.box(Vector3(0.1, 0.17, 1.7), 0.02), _at(Vector3(-0.05, 0, -0.95)), Color("d6a570")], [Shapes.box(Vector3(0.1, 0.3, 0.42), 0.04), _at(Vector3(-0.05, 0.03, -1.9)), FELT], [Shapes.box(Vector3(0.06, 0.34, 0.24), 0.02), _at(Vector3(-0.09, 0, 0.15)), Color("fffdf6")]]
		var g := tank._spot(hull, Vector3(-1.42, 1.75 + lift, 0.4))
		g.rotation = Vector3(0.45, 0, 0.1)
		_glue(g, axe)
	if tank.count("bass"):  # and one speaker that is far too big
		_sub = tank._spot(hull, Vector3(-1.55, 1.0 + lift, 0))
		_glue(_sub, [[Shapes.box(Vector3(1.0, 1.0, 1.7), 0.08), _at(Vector3.ZERO), BOX.darkened(0.2)], [Shapes.box(Vector3(1.04, 0.1, 1.74), 0.02), _at(Vector3(0, -0.4, 0)), PINK], [Shapes.box(Vector3(1.04, 0.1, 1.74), 0.02), _at(Vector3(0, 0.4, 0)), PINK]])
		_speaker(_sub, Vector3(0, 0.52, 0), Vector3.ZERO, 0.46)
	_ring = _hoop(0.94, Color("fffdf6"), 0.9)
	_home = _hoop(0.955, Shapes.COLOURS[tank.colour].lightened(0.25), 0.7)
	_hit = _hoop(0.88, GOLD, 1.0)


func _speaker(parent: Node3D, at: Vector3, turn: Vector3, r: float) -> void:
	var s := _tank._spot(parent, at)
	s.rotation = turn
	_glue(s, [[Shapes.rod(r, r, 0.08, 14), _at(Vector3.ZERO), RIM], [Shapes.rod(r * 0.84, r * 0.84, 0.12, 14), _at(Vector3.ZERO), FELT], [Shapes.ball(r * 0.4), _at(Vector3(0, 0.04, 0)), Color("6a6875")]])
	_cones.append(s)


## A flat ring on the floor, 1 m in radius until it is scaled.
func _hoop(inner: float, c: Color, alpha: float) -> Node3D:
	var n := _tank._spot(_tank, Vector3.ZERO)
	var m := Shapes.glass(c, alpha, 1.0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if Style.is_a("ink") and c.s < 0.3:
		m.albedo_color = Color(Style.colour("line"), alpha)
	Shapes.put(n, Shapes.ring(inner, 1.0), m, Vector3.ZERO, Vector3.ZERO, false)
	return n


func pose(p: Dictionary, _speed: float, _dt: float, _time: float) -> void:
	if not _ring:
		return
	var beat: float = p.get("beat", 0.0)
	var thump := exp(-beat * 6.0)
	for s in _cones:
		s.scale = Vector3(1.0 + thump * 0.18, 1.0 + thump * 1.6, 1.0 + thump * 0.18)
	if _sub:
		_sub.scale = Vector3.ONE * (1.0 + thump * 0.08)
	var streak: int = p.get("streak", 0)
	for k in _lamps.size():
		_lamps[k].material_override = _on if (k % 4) * 2 + k / 4 < streak else _off
	var ground: float = -_tank.position.y / maxf(_tank.scale.y, 0.01)
	var shows: bool = p.has("beat")
	for n in [_ring, _home, _hit]:
		n.visible = shows
	if not _tank._mine:  # only its driver has to press in time, and to anyone else a white ring means "this is you"
		_ring.visible = false
	_ring.position.y = ground + 0.14
	_home.position.y = ground + 0.10
	_hit.position.y = ground + 0.12
	var far := lerpf(WIDE, HOME, beat)
	_ring.scale = Vector3(far, 0.6, far)
	_home.scale = Vector3(HOME, 0.4, HOME)
	_hit.visible = shows and _tank._mine and (beat > 0.8 or beat < 0.16)
	var wide := HOME * (1.0 + 0.16 * thump)
	_hit.scale = Vector3(wide, 0.6, wide)


static func _at(pos: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), pos)


func _glue(parent: Node3D, pieces: Array) -> MeshInstance3D:
	return Shapes.put(parent, Shapes.merge(pieces), Shapes.merged_paint(0.05))
