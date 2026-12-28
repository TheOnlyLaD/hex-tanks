class_name GraveLooks
extends RefCounted
## The Hearse for one TankView: a long car with curtains and a coffin whose lid opens, the ghost that comes out of it, and what its
## cards add. As a ghost the wizard keeps the hat, face and wand, and everything below them makes way for a sheet.

const BLACK := Color("33303c")
const PLUM := Color("6b3f78")
const GOLD := Color("d9a441")
const OAK := Color("8a5230")
const WHITE := Color("fffdf6")
const PALE := Color("bfe9f0")   ## everything ghostly
const SLAM := 0.8               ## seconds from standing up again to the lid falling shut

var _tank: TankView
var _lid: Node3D
var _sheet: Node3D
var _tails: Array[Node3D] = []
var _bell: Node3D
var _men: Array[Node3D] = []
var _candles: Array[Node3D] = []
var _was := false
var _open := 0.0
var _home := 0.0
var _riders: Array[Node3D] = []   # the ghosts it has pulled out of others


static func _at(pos: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), pos)


func _glue(parent: Node3D, pieces: Array) -> MeshInstance3D:
	return Shapes.put(parent, Shapes.merge(pieces), Shapes.merged_paint(0.05))


func build(tank: TankView) -> void:
	if not tank.count("hearse"):
		return
	_tank = tank
	var lift := tank.count("wheels") * 0.22
	_car(lift)
	_coffin(lift)
	_ghost()
	for k in 3:  # they sit on the coffin and look out
		var rider := _tank._spot(tank.hull, Vector3(-2.15 + k * 0.62, 1.95 + lift, 0.28 * (k % 2 * 2 - 1)))
		_glue(rider, little_ghost(PALE.darkened(0.12), 0.95))
		rider.visible = false
		_riders.append(rider)
	if tank.count("haunting"):  # a candlestick on the nose, with cold flames
		var stick := _tank._spot(tank.hull, Vector3(0.78, 1.1 + lift, 0.5))
		var arms := [[Shapes.rod(0.2, 0.08, 0.14, 8), _at(Vector3(0, 0.05, 0)), GOLD], [Shapes.rod(0.05, 0.05, 0.6, 6), _at(Vector3(0, 0.35, 0)), GOLD], [Shapes.box(Vector3(0.09, 0.09, 0.8), 0.02), _at(Vector3(0, 0.5, 0)), GOLD]]
		for k in 3:
			var foot := Vector3(0, 0.55 + (0.16 if k == 1 else 0.0), (k - 1) * 0.36)
			arms.append([Shapes.rod(0.09, 0.08, 0.34, 7), _at(foot + Vector3(0, 0.15, 0)), WHITE])
			var flame := _tank._spot(stick, foot + Vector3(0, 0.34, 0))
			Shapes.put(flame, Shapes.rod(0.12, 0.0, 0.42, 6), Shapes.paint(Color("6fd6ea"), 0.03, 2.0), Vector3(0, 0.2, 0), Vector3.ZERO, false)
			_candles.append(flame)
		_glue(stick, arms)
	if tank.count("bearers"):  # four little gentlemen, who do the carrying
		for x in [-2.05, -0.85]:
			for z in [-1.32, 1.32]:
				var man := _tank._spot(tank.hull, Vector3(x, 0.0, z))
				_glue(man, [[Shapes.rod(0.24, 0.18, 0.7, 8), _at(Vector3(0, 0.5, 0)), BLACK], [Shapes.box(Vector3(0.34, 0.16, 0.36), 0.04), _at(Vector3(0.04, 0.1, 0)), Color("26170f")],
					[Shapes.ball(0.23), _at(Vector3(0, 1.0, 0)), Color("f4c9a0")], [Shapes.ball(0.07), _at(Vector3(0.22, 0.98, 0)), Color("eba27a")],
					[Shapes.rod(0.34, 0.34, 0.06, 10), _at(Vector3(0, 1.15, 0)), BLACK], [Shapes.rod(0.2, 0.23, 0.42, 10), _at(Vector3(0, 1.36, 0)), BLACK], [Shapes.rod(0.215, 0.215, 0.1, 10), _at(Vector3(0, 1.23, 0)), PLUM.lightened(0.2)]])
				_men.append(man)
	if tank.count("rites"):  # a bell in a little gable at the back
		var tower := [[Shapes.box(Vector3(0.26, 0.16, 1.5), 0.03), _at(Vector3(0, 2.75, 0)), OAK]]
		for z in [-0.62, 0.62]:
			tower.append([Shapes.box(Vector3(0.16, 1.9, 0.16), 0.03), _at(Vector3(0, 1.85, z)), OAK])
			tower.append([Shapes.box(Vector3(0.5, 0.12, 1.1), 0.03), _at(Vector3(0, 3.12, z * 0.72), Vector3(signf(z) * 0.65, 0, 0)), PLUM])
		tower.append([Shapes.ball(0.14), _at(Vector3(0, 3.5, 0)), GOLD])
		_glue(_tank._spot(tank.hull, Vector3(-2.45, lift, 0)), tower)
		_bell = _tank._spot(tank.hull, Vector3(-2.45, 2.7 + lift, 0))
		_glue(_bell, [[Shapes.lathe([Vector2(0.0, -0.76), Vector2(0.46, -0.76), Vector2(0.46, -0.68), Vector2(0.27, -0.35), Vector2(0.2, -0.04), Vector2(0.0, 0.0)], 12), _at(Vector3.ZERO), Color("ffc94a")], [Shapes.ball(0.13), _at(Vector3(0, -0.84, 0)), BLACK]])


## A small sheet with eyes, about 1 m high, looking at the camera. `c` is its scarf.
static func little_ghost(c: Color, k := 1.15) -> Array:
	var out := [[Shapes.rod(0.36 * k, 0.2 * k, 0.62 * k, 9), _at(Vector3.ZERO), WHITE], [Shapes.ball(0.25 * k), _at(Vector3(0, 0.33, 0) * k), WHITE], [Shapes.rod(0.31 * k, 0.28 * k, 0.12 * k, 9), _at(Vector3(0, 0.08, 0) * k), c]]
	for z in [-0.1, 0.1]:
		out.append([Shapes.ball(0.065 * k), _at(Vector3(z, 0.38, 0.22) * k), Color("26170f")])
	out.append([Shapes.ball(0.06 * k), _at(Vector3(0, 0.24, 0.25) * k), Color("26170f")])
	for q in 5:
		var a := q * TAU / 5
		out.append([Shapes.rod(0.02, 0.15 * k, 0.24 * k, 6), _at(Vector3(cos(a) * 0.23, -0.38, sin(a) * 0.23) * k), PALE])
	return out


## The bed behind the wizard, open at the top so the coffin can be seen: posts, a rail, and curtains tied back along both sides.
func _car(lift: float) -> void:
	var c: Color = Shapes.COLOURS[_tank.colour]
	var out := [[Shapes.box(Vector3(2.0, 0.3, 1.7), 0.08), _at(Vector3(-1.5, 0.82 + lift, 0)), BLACK], [Shapes.box(Vector3(2.04, 0.1, 1.76), 0.03), _at(Vector3(-1.5, 0.72 + lift, 0)), GOLD],
		[Shapes.box(Vector3(0.24, 0.24, 1.6), 0.08), _at(Vector3(-2.55, 0.55 + lift, 0)), GOLD.lightened(0.1)]]
	for z in [-0.86, 0.86]:
		for x in [-2.4, -0.68]:
			out.append([Shapes.box(Vector3(0.13, 1.35, 0.13), 0.03), _at(Vector3(x, 1.5 + lift, z)), BLACK])
			out.append([Shapes.lathe([Vector2(0.0, 0.0), Vector2(0.16, 0.12), Vector2(0.1, 0.3), Vector2(0.2, 0.52), Vector2(0.0, 0.8)], 7), _at(Vector3(x, 2.2 + lift, z)), c])  # plumes
		out.append([Shapes.box(Vector3(1.85, 0.13, 0.15), 0.03), _at(Vector3(-1.54, 2.14 + lift, z)), GOLD])
		for k in 7:  # long at the posts, short in the middle
			var far := absf(k - 3) / 3.0
			var long := 0.28 + 0.82 * far * far
			out.append([Shapes.rod(0.1, 0.13, long, 6), _at(Vector3(-1.54 + (k - 3) * 0.245, 2.08 + lift - long / 2.0, z)), PLUM if k % 2 else PLUM.lightened(0.14)])
		out.append([Shapes.rod(0.42, 0.42, 0.2, 12), _at(Vector3(-2.2, 0.42, z * 1.14), Vector3(PI / 2, 0, 0)), Color("26170f")])  # a wheel for the longer end
		out.append([Shapes.rod(0.2, 0.2, 0.26, 10), _at(Vector3(-2.2, 0.42, z * 1.14), Vector3(PI / 2, 0, 0)), GOLD])
	_glue(_tank.hull, out)


## Six corners, seen from above. The foot points backwards.
static func _outline(k: float) -> Array:
	return [Vector2(0.78, 0.24), Vector2(0.42, 0.46), Vector2(-0.84, 0.28), Vector2(-0.84, -0.28), Vector2(0.42, -0.46), Vector2(0.78, -0.24)].map(func(v): return v * k)


func _coffin(lift: float) -> void:
	var flat := Vector3(-PI / 2, 0, 0)
	var box := _tank._spot(_tank.hull, Vector3(-1.55, 1.0 + lift, 0))
	_glue(box, [[Shapes.cutout(_outline(1.0), 0.5), _at(Vector3(0, 0.26, 0), flat), OAK], [Shapes.cutout(_outline(0.82), 0.06), _at(Vector3(0, 0.51, 0), flat), Color("26170f")]])
	_lid = _tank._spot(box, Vector3(0, 0.52, -0.42))
	var top := [[Shapes.cutout(_outline(1.1), 0.12), _at(Vector3(0, 0.08, 0.42), flat), OAK.lightened(0.12)], [Shapes.cutout(_outline(0.8), 0.08), _at(Vector3(0, 0.15, 0.42), flat), OAK]]
	top.append([Shapes.box(Vector3(0.9, 0.07, 0.13), 0.02), _at(Vector3(-0.02, 0.21, 0.42)), GOLD])
	top.append([Shapes.box(Vector3(0.13, 0.07, 0.46), 0.02), _at(Vector3(0.2, 0.21, 0.42)), GOLD])
	_glue(_lid, top)


func _ghost() -> void:
	_sheet = _tank._spot(_tank.tilt, Vector3.ZERO)
	_sheet.visible = false
	var c: Color = Shapes.COLOURS[_tank.colour]
	var cloth := [[Shapes.rod(1.02, 0.46, 1.3, 14), _at(Vector3(0, 1.0, 0)), WHITE], [Shapes.rod(0.74, 0.66, 0.2, 14), _at(Vector3(0, 1.12, 0)), c]]
	for z in [-0.74, 0.74]:  # sleeves
		cloth.append([Shapes.rod(0.34, 0.15, 0.85, 8), _at(Vector3(0.36, 1.05, z), Vector3(signf(z) * 0.5, 0, 1.0)), WHITE])
	_glue(_sheet, cloth)
	for k in 7:  # the ragged hem
		var a := k * TAU / 7
		var tail := _tank._spot(_sheet, Vector3(cos(a) * 0.7, 0.42, sin(a) * 0.7))
		Shapes.put(tail, Shapes.rod(0.05, 0.36, 0.7, 7), Shapes.paint(WHITE if k % 2 else PALE, 0.05, 0.3), Vector3(0, -0.3, 0))
		_tails.append(tail)
	var wisp := []
	for k in 4:  # and what it trails behind
		wisp.append([Shapes.ball(0.42 - k * 0.09, 0.8), _at(Vector3(-1.05 - k * 0.42, 0.5 - k * 0.05, 0.12 * (k % 2))), PALE if k % 2 else WHITE])
	_tails.append(_tank._spot(_sheet, Vector3.ZERO))
	_glue(_tails[-1], wisp)


func pose(p: Dictionary, speed: float, dt: float, time: float) -> void:
	if not _tank:
		return
	var beat := floorf(time * 12.0) / 12.0
	var out: bool = p.get("ghost", false)
	if out != _was:
		_was = out
		_tank.hull.visible = not out
		_sheet.visible = out
		if out:
			_home = _tank.turret.position.y
		else:
			_tank.turret.position.y = _home
			_open = 1.0
	if out:
		var bob := 0.75 + 0.16 * sin(time * 3.4 + _tank.colour)
		_tank.turret.position.y = bob
		_sheet.position.y = bob
		_sheet.rotation.y = -p.q
		for k in _tails.size() - 1:
			_tails[k].rotation = Vector3(sin(beat * 7.0 + k * 1.9) * 0.3, 0, cos(beat * 6.0 + k * 1.3) * 0.3)
		_tails[-1].rotation.y = sin(beat * 5.0) * 0.4
		return
	_open = move_toward(_open, 0.0, dt / SLAM)
	var knock := 0.09 * maxf(0.0, sin(beat * 23.0)) if fmod(time + _tank.colour, 4.0) < 0.5 else 0.0  # now and then, from inside
	_lid.rotation.x = -1.9 * minf(1.0, _open * 3.0) - knock
	if _bell:
		_bell.rotation.x = sin(time * 3.0) * (0.25 + 0.5 * _open)
	for k in _men.size():
		_men[k].position.y = absf(sin(time * 11.0 + k * 1.6)) * 0.16 * clampf(speed / 6.0, 0.0, 1.0)
	for k in _riders.size():
		var on: bool = k < p.get("rubble", 0)
		_riders[k].visible = on
		if on:
			_riders[k].rotation = Vector3(0, p.h, sin(beat * 6.0 + k * 2.0) * 0.18)  # always facing whoever is watching
			_riders[k].scale = Vector3.ONE * (1.0 + 0.08 * sin(time * 7.0 + k * 1.7))
	for k in _candles.size():
		_candles[k].scale.y = 0.8 + 0.35 * absf(sin(beat * 9.0 + k * 2.0))
