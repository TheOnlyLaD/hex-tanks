class_name CastleLooks
extends RefCounted
## A Rolling Castle: towers and battlements around the wizard, and its shields. One is held out in front while the ward button is
## down, the others hang on the back. A thrown one is drawn by spells_view.gd with shield().

const STONE := Color("b9b2a6")
const SLATE := Color("8f887d")
const WOOD := Color("8a5a34")
const IRON := Color("c3ced4")
const DARK := Color("3b3f46")
const GOLD := Color("ffc21f")
const WHITE := Color("fffdf6")

var _held: Node3D            # the shield in front
var _slung: Array[Node3D] = []
var _flags: Array[Node3D] = []
var _tail: Node3D
var _head: Node3D
var _lid: Node3D
var _tank: TankView


static func _at(pos: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), pos)


func _glue(parent: Node3D, pieces: Array) -> MeshInstance3D:
	return Shapes.put(parent, Shapes.merge(pieces), Shapes.merged_paint(0.05))


## A round shield about 2 m across that faces up, in pieces for Shapes.merge(). `spikes` for Pointy Edges.
static func shield(c: Color, spikes := false) -> Array:
	var out := [[Shapes.rod(1.0, 1.0, 0.16, 16), _at(Vector3.ZERO), IRON], [Shapes.rod(0.84, 0.84, 0.22, 16), _at(Vector3.ZERO), c],
		[Shapes.box(Vector3(1.62, 0.25, 0.3), 0.03), _at(Vector3.ZERO), WHITE], [Shapes.box(Vector3(0.3, 0.25, 1.62), 0.03), _at(Vector3.ZERO), WHITE], [Shapes.ball(0.27, 0.8), _at(Vector3(0, 0.1, 0)), GOLD]]
	for k in 8:
		var a := k * TAU / 8.0 + 0.39
		var way := Vector3(cos(a), 0, sin(a))
		if spikes:
			out.append([Shapes.rod(0.17, 0.0, 0.5, 6), Transform3D(Basis(Quaternion(Vector3.UP, way)), way * 1.18), IRON])
		else:
			out.append([Shapes.ball(0.08), _at(way * 0.92 + Vector3(0, 0.09, 0)), DARK])
	return out


func build(tank: TankView) -> void:
	if not tank.count("castle"):
		return
	_tank = tank
	var hull := tank.hull
	var c: Color = Shapes.COLOURS[tank.colour]
	var lift := tank.count("wheels") * 0.22
	var walls := []
	for x in [-1.05, 0.95]:
		for z in [-1.02, 1.02]:
			var top := 1.55 if x > 0.0 else 2.25
			walls.append([Shapes.rod(0.36, 0.32, top - 0.35, 10), _at(Vector3(x, 0.35 + (top - 0.35) / 2.0 + lift, z)), STONE])
			walls.append([Shapes.rod(0.33, 0.42, 0.2, 10), _at(Vector3(x, top + lift, z)), SLATE])
			for k in 4:  # battlements
				var a := k * TAU / 4.0 + 0.78
				walls.append([Shapes.box(Vector3(0.2, 0.2, 0.2), 0.03), _at(Vector3(x + cos(a) * 0.31, top + 0.2 + lift, z + sin(a) * 0.31), Vector3(0, -a, 0)), STONE])
			walls.append([Shapes.box(Vector3(0.12, 0.3, 0.1), 0.02), _at(Vector3(x, top - 0.45 + lift, z * 1.33)), DARK])
	for z in [-1.12, 1.12]:
		walls.append([Shapes.box(Vector3(1.5, 0.62, 0.22), 0.04), _at(Vector3(-0.05, 0.95 + lift, z)), STONE])
		for k in 3:
			walls.append([Shapes.box(Vector3(0.27, 0.2, 0.22), 0.03), _at(Vector3(-0.5 + k * 0.45, 1.34 + lift, z)), SLATE])
	walls.append([Shapes.box(Vector3(0.22, 0.75, 1.5), 0.04), _at(Vector3(1.1, 0.8 + lift, 0)), STONE])  # the gate
	walls.append([Shapes.box(Vector3(0.12, 0.62, 0.74), 0.03), _at(Vector3(1.2, 0.72 + lift, 0)), WOOD])
	for k in 3:
		walls.append([Shapes.box(Vector3(0.14, 0.64, 0.05), 0.0), _at(Vector3(1.22, 0.72 + lift, (k - 1) * 0.22)), DARK])
	_glue(hull, walls)
	for z in [-1.02, 1.02]:  # flags on the towers at the back
		_glue(hull, [[Shapes.rod(0.04, 0.04, 0.9, 5), _at(Vector3(-1.05, 2.85 + lift, z)), WOOD], [Shapes.ball(0.08), _at(Vector3(-1.05, 3.32 + lift, z)), GOLD]])
		var f := tank._spot(hull, Vector3(-1.05, 3.1 + lift, z))
		_glue(f, [[Shapes.box(Vector3(0.62, 0.36, 0.05), 0.01), _at(Vector3(-0.32, 0, 0)), c], [Shapes.box(Vector3(0.24, 0.24, 0.05), 0.01), _at(Vector3(-0.62, 0, 0), Vector3(0, 0, PI / 4)), c]])
		_flags.append(f)
	_shields(c, lift)
	if tank.count("change"):  # a chest of coins
		var chest := [[Shapes.box(Vector3(0.75, 0.42, 0.5), 0.05), _at(Vector3(0, 0.21, 0)), WOOD], [Shapes.box(Vector3(0.14, 0.45, 0.53), 0.02), _at(Vector3(0, 0.22, 0)), GOLD]]
		for k in 6:
			chest.append([Shapes.rod(0.13, 0.13, 0.05, 8), _at(Vector3((k % 3 - 1) * 0.2, 0.45, (k / 3 - 0.5) * 0.2), Vector3(0.3 * (k % 2), 0, 0.3)), GOLD])
		var box := tank._spot(hull, Vector3(-0.1, 1.4 + lift, 1.2))
		_glue(box, chest)
		_lid = tank._spot(box, Vector3(0, 0.42, -0.24))
		_glue(_lid, [[Shapes.box(Vector3(0.77, 0.12, 0.5), 0.04), _at(Vector3(0, 0.05, 0.25)), WOOD.lightened(0.12)]])
	if tank.count("dog"):  # sits on the wall and wags
		var d := tank._spot(hull, Vector3(0.05, 1.42 + lift, -1.12))
		var fur := Color("d99a5c")
		_glue(d, [[Shapes.ball(0.3, 1.2), _at(Vector3(0, 0.26, 0)), fur], [Shapes.ball(0.18, 1.0), _at(Vector3(0.18, 0.16, 0)), WHITE]])
		_head = tank._spot(d, Vector3(0.1, 0.72, 0))
		_glue(_head, [[Shapes.ball(0.27), _at(Vector3.ZERO), fur], [Shapes.box(Vector3(0.24, 0.16, 0.2), 0.06), _at(Vector3(0.26, -0.06, 0)), WHITE], [Shapes.ball(0.07), _at(Vector3(0.39, 0.0, 0)), DARK],
			[Shapes.box(Vector3(0.12, 0.3, 0.08), 0.03), _at(Vector3(-0.04, 0.06, 0.26), Vector3(0.3, 0, 0)), WOOD], [Shapes.box(Vector3(0.12, 0.3, 0.08), 0.03), _at(Vector3(-0.04, 0.06, -0.26), Vector3(-0.3, 0, 0)), WOOD],
			[Shapes.ball(0.045), _at(Vector3(0.22, 0.1, 0.12)), DARK], [Shapes.ball(0.045), _at(Vector3(0.22, 0.1, -0.12)), DARK], [Shapes.rod(0.24, 0.24, 0.08, 10), _at(Vector3(-0.03, -0.26, 0)), Color("c4202f")]])
		_tail = tank._spot(d, Vector3(-0.26, 0.2, 0))
		_glue(_tail, [[Shapes.rod(0.07, 0.04, 0.42, 6), _at(Vector3(-0.1, 0.17, 0), Vector3(0, 0, 0.5)), fur]])


func _shields(c: Color, lift: float) -> void:
	var spikes := _tank.count("edges") > 0
	var wide := _tank.count("umbrella") > 0
	_held = _tank._spot(_tank.turret, Vector3(0, 1.0, 0))
	var front := _tank._spot(_held, Vector3(1.75, 0, 0))
	front.rotation.z = -PI / 2 + 0.2
	front.scale = Vector3.ONE * 1.12
	_glue(front, shield(c, spikes))
	if wide:  # an umbrella's panels, as far round as they reach
		var arc := acos(SimBolts.UMBRELLA_ARC)
		var panes := []
		for k in 13:
			var a := lerpf(-arc, arc, k / 12.0)
			panes.append([Shapes.box(Vector3(0.1, 1.1, 0.52), 0.03), _at(Vector3(cos(a), 0, sin(a)) * 1.72, Vector3(0, -a, 0)) * _at(Vector3.ZERO, Vector3(0, 0, 0.35)), c if k % 2 else WHITE])
			panes.append([Shapes.ball(0.08), _at(Vector3(cos(a) * 1.9, -0.5, sin(a) * 1.9)), GOLD])
		_glue(_held, panes)
	for i in maxi(1, 3 * mini(1, _tank.count("table"))):  # on the back, and leaning against the walls
		var s := _tank._spot(_tank.hull, [Vector3(-1.52, 1.25 + lift, 0), Vector3(-0.2, 1.0 + lift, 1.42), Vector3(-0.2, 1.0 + lift, -1.42)][i])
		s.rotation = [Vector3(0, 0, PI / 2 + 0.12), Vector3(PI / 2, 0, 0), Vector3(-PI / 2, 0, 0)][i]
		s.scale = Vector3.ONE * (0.85 if i == 0 else 0.6)
		_glue(s, shield(c, spikes))
		_slung.append(s)


## `p` as in TankView.pose(): "ward" is true while the shield is up, and "rubble" says how many it has with it.
func pose(p: Dictionary, _speed: float, _dt: float, time: float) -> void:
	if not _held:
		return
	var beat := floorf(time * 12.0) / 12.0
	var have: int = p.get("rubble", _slung.size())
	_tank.ward_ball.visible = false
	_held.visible = p.get("ward", false)
	for i in _slung.size():
		_slung[i].visible = i < have - int(_held.visible)
	for i in _flags.size():
		_flags[i].rotation.y = sin(beat * 5.0 + i * 1.7) * 0.45
	if _tail:
		_tail.rotation.x = sin(beat * 16.0) * 0.7
		_head.rotation.x = sin(beat * 1.6) * 0.3
	if _lid:
		_lid.rotation.x = -0.5 - 0.35 * absf(sin(beat * 3.0))
