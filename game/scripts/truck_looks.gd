class_name TruckLooks
extends RefCounted
## What an Ice Cream Truck looks like: a giant cone on the back, awnings over the hatches, and frost below. See ClassLooks.

const PINK := Color("ff9cc0")
const MINT := Color("9fe3c8")
const WAFFLE := Color("d99a4e")
const CREAM := Color("fff3dc")
const ICE := Color("bfeaf8")
const RED := Color("e0303e")

var twirl := 0.0             ## 1 as a Triple Axel begins, 0 at its end.
var _cone: Node3D
var _tank: TankView


func build(tank: TankView) -> void:
	_tank = tank
	var lift := tank.count("wheels") * 0.22
	var hull := tank.hull
	var body := []
	for z in [-1.0, 1.0]:  # striped awnings, with scallops along the edge
		for k in 5:
			var c := PINK if k % 2 else CREAM
			body.append([Shapes.box(Vector3(0.42, 0.09, 0.78), 0.03), _at(Vector3((k - 2) * 0.42 - 0.1, 1.42 + lift, z * 1.12), Vector3(z * 0.42, 0, 0)), c])
			body.append([Shapes.rod(0.21, 0.21, 0.07, 10), _at(Vector3((k - 2) * 0.42 - 0.1, 1.26 + lift, z * 1.47), Vector3(PI / 2 + z * 0.42, 0, 0)), c])
		body.append([Shapes.box(Vector3(1.7, 0.4, 0.1), 0.03), _at(Vector3(-0.1, 0.92 + lift, z * 0.98)), MINT])  # the hatch
		for k in 4:  # frost hanging off the sides
			body.append([Shapes.rod(0.02, 0.1, 0.3 + 0.12 * (k % 2), 6), _at(Vector3((k - 1.5) * 0.46, 0.62, z * 1.2)), ICE])
	body.append([Shapes.box(Vector3(0.5, 0.3, 2.0), 0.08), _at(Vector3(-1.2, 0.4, 0)), Color("8fb6c8")])  # what freezes the floor
	for k in 5:
		body.append([Shapes.rod(0.02, 0.11, 0.34, 6), _at(Vector3(-1.46, 0.28, (k - 2) * 0.4), Vector3(0, 0, -0.5)), ICE])
	_glue(hull, body)
	_cone = tank._spot(hull, Vector3(-1.05, 1.15 + lift, 0))
	var cone := [[Shapes.rod(0.16, 0.66, 1.35, 14), _at(Vector3(0, 0.62, 0)), WAFFLE], [Shapes.rod(0.72, 0.72, 0.2, 14), _at(Vector3(0, 1.3, 0)), WAFFLE.lightened(0.2)]]
	for k in 3:
		cone.append([Shapes.rod(0.24 + k * 0.15, 0.29 + k * 0.15, 0.07, 14), _at(Vector3(0, 0.25 + k * 0.36, 0)), WAFFLE.darkened(0.25)])
	cone.append([Shapes.ball(0.78, 0.9), _at(Vector3(0, 1.85, 0)), PINK])
	cone.append([Shapes.ball(0.62, 0.95), _at(Vector3(0.04, 2.62, 0)), CREAM])
	for k in 7:  # it drips
		var a := k * TAU / 7
		cone.append([Shapes.ball(0.17, 1.4), _at(Vector3(cos(a) * 0.68, 1.45 - 0.09 * (k % 2), sin(a) * 0.68)), PINK])
	for k in 12:  # and has sprinkles
		var a := k * 2.4
		var up := 0.15 + (k % 4) * 0.24
		var way := Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up))
		cone.append([Shapes.box(Vector3(0.2, 0.07, 0.07), 0.02), _at(Vector3(0, 1.85, 0) + way * 0.79 if k % 2 else Vector3(0.04, 2.62, 0) + way * 0.63, Vector3(0, a, 0.6)), [RED, Color("f8cf3a"), Color("38a9e0")][k % 3]])
	cone.append([Shapes.ball(0.2), _at(Vector3(0.05, 3.3, 0)), RED])
	cone.append([Shapes.rod(0.03, 0.03, 0.35, 5), _at(Vector3(0.1, 3.52, 0), Vector3(0, 0, -0.4)), Color("5d8a3a")])
	_glue(_cone, cone)
	if tank.count("scoops"):  # a little cone at each front corner
		for z in [-0.72, 0.72]:
			_glue(tank._spot(hull, Vector3(0.78, 1.05 + lift, z)), [[Shapes.rod(0.06, 0.26, 0.5, 10), _at(Vector3(0, 0.25, 0)), WAFFLE], [Shapes.ball(0.32), _at(Vector3(0, 0.66, 0)), MINT if z > 0 else Color("8a5a3c")], [Shapes.ball(0.26), _at(Vector3(0, 1.02, 0)), CREAM], [Shapes.ball(0.09), _at(Vector3(0, 1.3, 0)), RED]])
	if tank.count("axel"):  # skates under both tracks
		var skates := []
		for z in [-1.22, 1.22]:
			skates.append([Shapes.box(Vector3(2.5, 0.3, 0.09), 0.03), _at(Vector3(0.08, 0.16, z)), Color("dfe9ee")])
			skates.append([Shapes.box(Vector3(0.5, 0.1, 0.09), 0.03), _at(Vector3(1.42, 0.36, z), Vector3(0, 0, 0.8)), Color("dfe9ee")])
			for x in [-0.7, 0.6]:
				skates.append([Shapes.box(Vector3(0.2, 0.36, 0.14), 0.03), _at(Vector3(x, 0.45, z)), RED])
		_glue(hull, skates)
	if tank.count("hard"):  # a crown of icicles in the ice cream
		var spikes := []
		for k in 8:
			var a := k * TAU / 8
			spikes.append([Shapes.rod(0.17, 0.0, 0.95 + 0.3 * (k % 2), 5), _at(Vector3(cos(a) * 0.85, 1.75, sin(a) * 0.85), Vector3(sin(a) * 0.75, 0, -cos(a) * 0.75)), ICE])
		_glue(_cone, spikes)


func pose(p: Dictionary, speed: float, dt: float, time: float) -> void:
	if not _cone:
		return
	var beat := floorf(time * 12.0) / 12.0
	_cone.rotation = Vector3(sin(beat * 2.3) * 0.05, 0, 0.12 + sin(beat * 3.1) * 0.05 + clampf(speed * 0.008, 0.0, 0.2))
	if twirl > 0.0:
		twirl = maxf(0.0, twirl - dt / Sim.HOP_TIME) if p.air > 0.0 or twirl > 0.5 else 0.0
		_tank.tilt.rotation.y = -twirl * TAU * 3.0  # three times round


static func _at(pos: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), pos)


func _glue(parent: Node3D, pieces: Array) -> MeshInstance3D:
	return Shapes.put(parent, Shapes.merge(pieces), Shapes.merged_paint(0.05))
