class_name TrainLooks
extends RefCounted
## What a Little Train looks like: a chimney, a boiler and a cow catcher on the tank, and the wagons behind it, which bolt_looks.gd
## draws, because there can be many. See ClassLooks.

const BRASS := Color("e8b23a")
const IRON := Color("3a3f4a")
const RED := Color("d8323c")
const CREAM := Color("fff3dc")
const COAL := Color("26232a")
const WOOD := Color("9a6538")

var _rods: Array[Node3D] = []
var _bell: Node3D
var _smoke: Array[Node3D] = []
var _gone := 0.0


func build(tank: TankView) -> void:
	var lift := tank.count("wheels") * 0.22
	var hull := tank.hull
	var c: Color = Shapes.COLOURS[tank.colour]
	var gold := tank.count("grand") > 0
	var trim := BRASS if gold else CREAM
	var body := []
	body.append([Shapes.rod(0.56, 0.56, 1.0, 16), _at(Vector3(1.05, 0.98 + lift, 0), Vector3(0, 0, PI / 2)), IRON])  # the boiler
	for x in [0.68, 1.5]:
		body.append([Shapes.rod(0.6, 0.6, 0.12, 16), _at(Vector3(x, 0.98 + lift, 0), Vector3(0, 0, PI / 2)), BRASS])
	body.append([Shapes.rod(0.44, 0.44, 0.1, 16), _at(Vector3(1.6, 0.98 + lift, 0), Vector3(0, 0, PI / 2)), c])
	body.append([Shapes.ball(0.17), _at(Vector3(1.68, 1.05 + lift, 0)), Color("fff6c9")])
	body.append([Shapes.rod(0.16, 0.2, 0.75, 12), _at(Vector3(1.25, 1.85 + lift, 0)), IRON])  # the chimney, wider at the top
	body.append([Shapes.rod(0.2, 0.42, 0.34, 12), _at(Vector3(1.25, 2.32 + lift, 0)), IRON])
	body.append([Shapes.rod(0.45, 0.45, 0.1, 12), _at(Vector3(1.25, 2.5 + lift, 0)), BRASS if gold else RED])
	for k in 5:  # the cow catcher
		var z := (k - 2) * 0.36
		body.append([Shapes.box(Vector3(0.95, 0.1, 0.12), 0.03), _at(Vector3(1.75 - absf(z) * 0.35, 0.36, z), Vector3(0, -z * 0.35, -0.62)), RED])
	body.append([Shapes.box(Vector3(0.18, 0.16, 1.9), 0.04), _at(Vector3(1.36, 0.6, 0)), RED])
	body.append([Shapes.box(Vector3(0.22, 0.14, 1.9), 0.04), _at(Vector3(1.98 - 0.1, 0.12, 0)), RED])
	for z in [-0.78, 0.78]:  # a cab around the wizard
		for x in [-1.15, 0.1]:
			body.append([Shapes.box(Vector3(0.14, 1.75, 0.14), 0.03), _at(Vector3(x, 1.75 + lift, z)), c.darkened(0.25)])
		body.append([Shapes.box(Vector3(1.4, 0.5, 0.1), 0.03), _at(Vector3(-0.52, 1.2 + lift, z)), c])
		body.append([Shapes.box(Vector3(1.4, 0.08, 0.13), 0.02), _at(Vector3(-0.52, 1.44 + lift, z)), trim])
	for z in [-0.88, 0.88]:  # only the edges of a roof, so that the wizard can be seen from above
		body.append([Shapes.box(Vector3(1.7, 0.12, 0.22), 0.04), _at(Vector3(-0.52, 2.66 + lift, z)), trim])
	for x in [-1.28, 0.24]:
		body.append([Shapes.box(Vector3(0.2, 0.12, 1.9), 0.04), _at(Vector3(x, 2.66 + lift, 0)), trim])
	if tank.count("dining"):  # a table on the side, laid for dinner
		body.append([Shapes.rod(0.34, 0.34, 0.07, 12), _at(Vector3(-0.5, 1.55 + lift, 1.1)), Color("fffdf6")])
		body.append([Shapes.ball(0.24, 0.8), _at(Vector3(-0.5, 1.64 + lift, 1.1)), Color("c3ced4")])
		body.append([Shapes.ball(0.06), _at(Vector3(-0.5, 1.86 + lift, 1.1)), BRASS])
	if tank.count("powder"):  # a keg on each side
		for z in [-1.08, 1.08]:
			body.append([Shapes.rod(0.3, 0.3, 0.6, 12), _at(Vector3(0.45, 0.85 + lift, z), Vector3(0, 0, PI / 2)), RED])
			for x in [0.28, 0.62]:
				body.append([Shapes.rod(0.32, 0.32, 0.07, 12), _at(Vector3(x, 0.85 + lift, z), Vector3(0, 0, PI / 2)), IRON])
	if gold:  # flags at the front, and a crown on the chimney
		for z in [-0.8, 0.8]:
			body.append([Shapes.rod(0.04, 0.04, 1.1, 6), _at(Vector3(1.3, 1.1 + lift, z)), BRASS])
			body.append([Shapes.box(Vector3(0.6, 0.36, 0.05), 0.02), _at(Vector3(1.0, 1.5 + lift, z)), c])
		for k in 6:
			var a := k * TAU / 6
			body.append([Shapes.rod(0.1, 0.0, 0.32, 5), _at(Vector3(1.25 + cos(a) * 0.4, 2.7 + lift, sin(a) * 0.4)), BRASS])
	hull.add_child(_put(body))
	for z in [-1.18, 1.18]:  # the rods that drive the wheels
		var rod := Node3D.new()
		hull.add_child(rod)
		rod.position = Vector3(0, 0.4, z)
		rod.add_child(_put([[Shapes.box(Vector3(1.6, 0.13, 0.1), 0.04), _at(Vector3.ZERO), Color("c3ced4")], [Shapes.rod(0.13, 0.13, 0.16, 8), _at(Vector3(0.7, 0, 0), Vector3(PI / 2, 0, 0)), RED], [Shapes.rod(0.13, 0.13, 0.16, 8), _at(Vector3(-0.7, 0, 0), Vector3(PI / 2, 0, 0)), RED]]))
		_rods.append(rod)
	_bell = Node3D.new()
	hull.add_child(_bell)
	_bell.position = Vector3(0.78, 1.95 + lift, 0)
	_bell.add_child(_put([[Shapes.rod(0.26, 0.12, 0.32, 10), _at(Vector3(0, -0.12, 0)), BRASS], [Shapes.ball(0.09), _at(Vector3(0, -0.32, 0)), IRON]]))
	for k in 3:  # puffs of smoke, which rise and swell
		var puff := Node3D.new()
		hull.add_child(puff)
		puff.add_child(_put([[Shapes.ball(0.34), _at(Vector3.ZERO), CREAM], [Shapes.ball(0.24), _at(Vector3(-0.28, 0.06, 0.1)), CREAM], [Shapes.ball(0.22), _at(Vector3(0.22, 0.1, -0.12)), CREAM.darkened(0.06)]]))
		puff.set_meta("up", 2.6 + lift)
		_smoke.append(puff)


func pose(speed: float, dt: float, time: float) -> void:
	if not _bell:
		return
	_gone += speed * dt
	for i in _rods.size():
		var a := -_gone * 2.6 + i * PI / 2
		_rods[i].position.x = cos(a) * 0.14
		_rods[i].position.y = 0.4 + sin(a) * 0.14
	var beat := floorf(time * 12.0) / 12.0
	_bell.rotation.z = sin(beat * 7.0) * (0.12 + minf(0.4, speed * 0.04))
	for k in _smoke.size():
		var way := fposmod(beat * 0.7 + k / 3.0, 1.0)
		_smoke[k].position = Vector3(1.25 - way * (0.5 + minf(1.6, speed * 0.16)), float(_smoke[k].get_meta("up")) + way * 1.0, 0.12 * sin(k * 2.0 + way * 4.0))
		_smoke[k].scale = Vector3.ONE * (0.35 + 0.6 * way) * (1.0 if way < 0.85 else (1.0 - way) / 0.15 + 0.01)


## What the `i`th of `count` wagons is, for a train with these cards.
static func kind(i: int, count: int, stats: Dictionary) -> String:
	if stats.runaway and i == count - 1:
		return "rocket"
	if stats.dining and i == 0:
		return "dining"
	return "powder" if stats.powder else "grand" if stats.wagons > 5 else "coal"


## One wagon pointing along +X, 1.5 m long, in pieces for Shapes.merge().
static func wagon(what: String, c: Color) -> Array:
	var out := []
	out.append([Shapes.box(Vector3(1.5, 0.16, 0.95), 0.04), _at(Vector3(0, 0.42, 0)), IRON])
	out.append([Shapes.box(Vector3(0.6, 0.1, 0.12), 0.03), _at(Vector3(0.95, 0.42, 0)), Color("8d9aa1")])  # what couples it on
	for x in [-0.46, 0.46]:
		for z in [-0.5, 0.5]:
			out.append([Shapes.rod(0.27, 0.27, 0.14, 12), _at(Vector3(x, 0.27, z), Vector3(PI / 2, 0, 0)), COAL])
			out.append([Shapes.rod(0.13, 0.13, 0.17, 8), _at(Vector3(x, 0.27, z), Vector3(PI / 2, 0, 0)), BRASS])
	match what:
		"dining":
			out.append([Shapes.box(Vector3(1.4, 0.95, 0.95), 0.1), _at(Vector3(0, 0.98, 0)), c])
			for x in [-0.42, 0.0, 0.42]:
				out.append([Shapes.box(Vector3(0.28, 0.36, 1.0), 0.04), _at(Vector3(x, 1.08, 0)), Color("ffe9a0")])
			out.append([Shapes.box(Vector3(1.55, 0.16, 1.1), 0.07), _at(Vector3(0, 1.52, 0)), CREAM])
			for k in 2:  # a knife and fork on the roof
				out.append([Shapes.box(Vector3(0.9, 0.06, 0.09), 0.02), _at(Vector3(0, 1.63, -0.2 + k * 0.4)), Color("8d9aa1")])
				out.append([Shapes.box(Vector3(0.28, 0.06, 0.24 if k else 0.14), 0.03), _at(Vector3(0.36, 1.63, -0.2 + k * 0.4)), Color("8d9aa1")])
		"powder":
			out.append([Shapes.rod(0.5, 0.5, 1.3, 14), _at(Vector3(0, 0.95, 0), Vector3(0, 0, PI / 2)), RED])
			for x in [-0.48, 0.0, 0.48]:
				out.append([Shapes.rod(0.53, 0.53, 0.1, 14), _at(Vector3(x, 0.95, 0), Vector3(0, 0, PI / 2)), IRON if x else c])
			out.append([Shapes.rod(0.05, 0.05, 0.36, 6), _at(Vector3(0.1, 1.6, 0), Vector3(0, 0, -0.3)), CREAM])
			out.append([Shapes.ball(0.13), _at(Vector3(0.17, 1.8, 0)), Color("ffc21f")])
		"rocket":
			out.append([Shapes.box(Vector3(1.0, 0.55, 0.85), 0.08), _at(Vector3(-0.12, 0.78, 0)), c])
			out.append([Shapes.rod(0.3, 0.3, 1.2, 12), _at(Vector3(0.05, 1.28, 0), Vector3(0, 0, PI / 2)), RED])
			out.append([Shapes.rod(0.32, 0.02, 0.5, 12), _at(Vector3(0.88, 1.28, 0), Vector3(0, 0, -PI / 2)), CREAM])
			for z in [-0.34, 0.34]:
				out.append([Shapes.box(Vector3(0.42, 0.07, 0.34), 0.02), _at(Vector3(-0.42, 1.28, z)), CREAM])
			out.append([Shapes.rod(0.16, 0.24, 0.22, 10), _at(Vector3(-0.62, 1.28, 0), Vector3(0, 0, PI / 2)), IRON])
		_:
			var gold := what == "grand"
			out.append([Shapes.box(Vector3(1.4, 0.6, 0.12), 0.04), _at(Vector3(0, 0.8, -0.46)), c])
			out.append([Shapes.box(Vector3(1.4, 0.6, 0.12), 0.04), _at(Vector3(0, 0.8, 0.46)), c])
			for x in [-0.66, 0.66]:
				out.append([Shapes.box(Vector3(0.12, 0.6, 0.95), 0.04), _at(Vector3(x, 0.8, 0)), c.darkened(0.15)])
			for z in [-0.48, 0.48]:
				out.append([Shapes.box(Vector3(1.46, 0.1, 0.16), 0.03), _at(Vector3(0, 1.1, z)), BRASS if gold else CREAM])
			for k in 9:  # coal, or a load of gold
				out.append([Shapes.box(Vector3(0.36, 0.3, 0.34), 0.08, false), _at(Vector3((k % 3 - 1) * 0.38, 1.0 + 0.09 * (k % 2) + (0.12 if k == 4 else 0.0), (k / 3 - 1) * 0.26), Vector3(k * 0.7, k * 1.3, k * 0.4)), BRASS.lightened(0.08 * (k % 3)) if gold else COAL.lightened(0.07 * (k % 3))])
	return out


static func _put(pieces: Array) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = Shapes.merge(pieces)
	out.material_override = Shapes.merged_paint(0.05)
	return out


static func _at(pos: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), pos)
