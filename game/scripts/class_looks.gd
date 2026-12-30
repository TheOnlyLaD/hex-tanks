class_name ClassLooks
extends RefCounted
## What a class does to a tank's looks, for one TankView: a Bulldozer's blade, cab and load of rubble, a Magic Show's little stage, and
## what their cards add. Everything keeps clear of the spots that other parts use, or stands above them.

const STEEL := Color("c3ced4")
const DARK := Color("3b3f46")
const BLACK := Color("26170f")
const YELLOW := Color("ffc21f")
const WHITE := Color("fffdf6")
const RED := Color("c4202f")
const GOLD := Color("d9a441")
const STONE := Color("9aa0a3")

var _rocks: Array[Node3D] = []
var _hook: Node3D            # the ball on its crane, while it isn't swinging
var _pipe: Node3D
var _drum: Node3D            # Speed Bump's roller
var _lamps: Array[Node3D] = []
var _cards: Node3D           # Full House: a fan of cards that turns
var _bunny: Node3D
var _hand: Node3D
var _tank: TankView
var _castle := CastleLooks.new()
var _grave := GraveLooks.new()
var _garden := ShedLooks.new()
var truck := TruckLooks.new()  # the Ice Cream Truck, and the Tour Van, in files of their own
var van := VanLooks.new()
var train := TrainLooks.new()
var sub := SubLooks.new()
var clock := ClockLooks.new()


func build(tank: TankView) -> void:
	_tank = tank
	var lift := tank.count("wheels") * 0.22
	if tank.count("dozer"):
		_dozer(lift)
	if tank.count("show"):
		_show(lift)
	_castle.build(tank)
	_grave.build(tank)
	_garden.build(tank)
	if tank.count("truck"):
		truck.build(tank)
	if tank.count("van"):
		van.build(tank)
	if tank.count("train"):
		train.build(tank)
	if tank.count("sub"):
		sub.build(tank)
	if tank.count("clock"):
		clock.build(tank)


static func _at(pos: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), pos)


func _glue(parent: Node3D, pieces: Array) -> MeshInstance3D:
	return Shapes.put(parent, Shapes.merge(pieces), Shapes.merged_paint(0.05))


## A boulder about 2 m across, in pieces for Shapes.merge(). spells_view.gd throws the same one.
static func boulder(size := 1.0, at := Vector3.ZERO) -> Array:
	var out := []
	for lump in [[Vector3.ZERO, Vector3(1.5, 1.35, 1.4), Vector3(0.3, 0.4, 0.2), STONE], [Vector3(0.12, 0.1, -0.05), Vector3(1.25, 1.6, 1.2), Vector3(0.9, 0.2, 0.7), STONE.lightened(0.14)],
			[Vector3(-0.1, -0.06, 0.1), Vector3(1.6, 1.1, 1.3), Vector3(0.1, 1.0, 0.8), STONE.darkened(0.14)]]:
		out.append([Shapes.box(lump[1] * size, 0.2 * size), _at(at + lump[0] * size, lump[2]), lump[3]])
	return out


func _dozer(lift: float) -> void:
	var hull := _tank.hull
	var c: Color = Shapes.COLOURS[_tank.colour]
	var front := 1.75 + 0.35 * _tank.count("ram")
	var blade := []
	for k in 6:  # the blade, in stripes
		var z := (k - 2.5) * 0.46
		blade.append([Shapes.box(Vector3(0.16, 0.95, 0.47), 0.03), _at(Vector3(0, 0.62, z), Vector3(0, 0, 0.16)), YELLOW if k % 2 else BLACK])
	blade.append([Shapes.box(Vector3(0.34, 0.2, 2.86), 0.05), _at(Vector3(0.16, 0.14, 0), Vector3(0, 0, -0.35)), STEEL])
	blade.append([Shapes.box(Vector3(0.24, 0.16, 2.86), 0.05), _at(Vector3(0.05, 1.12, 0), Vector3(0, 0, 0.5)), STEEL])
	for z in [-1.36, 1.36]:
		blade.append([Shapes.box(Vector3(0.62, 0.95, 0.12), 0.04), _at(Vector3(0.2, 0.6, z), Vector3(0, z * -0.25, 0)), STEEL])
	_glue(_tank._spot(hull, Vector3(front, 0, 0)), blade)
	var body := []
	for z in [-1.24, 1.24]:  # the arms that hold it, and black and yellow on the flanks
		body.append([Shapes.box(Vector3(front + 0.35, 0.18, 0.16), 0.04), _at(Vector3(front / 2.0 - 0.2, 0.55, z)), YELLOW])
		body.append([Shapes.rod(0.19, 0.19, 0.12, 10), _at(Vector3(-0.35, 0.55, z * 1.06), Vector3(PI / 2, 0, 0)), DARK])
	for x in [-0.72, 0.6]:  # a cage around the wizard
		for z in [-0.72, 0.72]:
			body.append([Shapes.rod(0.07, 0.07, 1.5, 6), _at(Vector3(x, 1.75 + lift, z)), DARK])
	for z in [-0.72, 0.72]:
		body.append([Shapes.box(Vector3(1.5, 0.14, 0.14), 0.03), _at(Vector3(-0.06, 2.5 + lift, z)), YELLOW])
	for x in [-0.72, 0.6]:
		body.append([Shapes.box(Vector3(0.14, 0.14, 1.56), 0.03), _at(Vector3(x, 2.5 + lift, 0)), YELLOW])
	body.append([Shapes.box(Vector3(1.0, 0.16, 1.5), 0.04), _at(Vector3(-1.35, 0.95 + lift, 0)), DARK])  # the load goes here
	body.append([Shapes.box(Vector3(0.12, 0.5, 1.5), 0.04), _at(Vector3(-1.85, 1.15 + lift, 0), Vector3(0, 0, 0.2)), YELLOW])
	body.append([Shapes.rod(0.12, 0.12, 1.2, 8), _at(Vector3(0.85, 1.5 + lift, -0.62)), STEEL.darkened(0.3)])  # an exhaust pipe
	body.append([Shapes.ball(0.17), _at(Vector3(0.6, 2.68 + lift, 0)), c])
	_glue(hull, body)
	_pipe = _tank._spot(hull, Vector3(0.85, 2.1 + lift, -0.62))
	_glue(_pipe, [[Shapes.box(Vector3(0.34, 0.06, 0.3), 0.02), _at(Vector3(0.08, 0.06, 0)), STEEL]])
	for i in Sim.MOST_RUBBLE:
		var r := _tank._spot(hull, [Vector3(-1.38, 1.32 + lift, -0.38), Vector3(-1.38, 1.32 + lift, 0.38), Vector3(-1.42, 1.85 + lift, 0.0)][i])
		r.rotation.y = i * 1.9
		_glue(r, boulder(0.5))
		_rocks.append(r)
	if _tank.count("bump"):  # a striped roller under the blade
		_drum = _tank._spot(hull, Vector3(front + 0.42, 0.34, 0))
		var roll := [[Shapes.rod(0.34, 0.34, 2.5, 14), _at(Vector3.ZERO, Vector3(PI / 2, 0, 0)), DARK]]
		for k in 5:
			roll.append([Shapes.rod(0.37, 0.37, 0.2, 14), _at(Vector3(0, 0, (k - 2) * 0.5), Vector3(PI / 2, 0, 0)), WHITE if k % 2 else Color("ff5a2c")])
		for k in 4:
			roll.append([Shapes.box(Vector3(0.78, 0.1, 2.3), 0.02), _at(Vector3.ZERO, Vector3(0, 0, k * PI / 4)), DARK])
		_glue(_drum, roll)
	if _tank.count("rouser"):  # three sticks of something with a fuse
		var sticks := []
		for k in 3:
			sticks.append([Shapes.rod(0.14, 0.14, 0.85, 8), _at(Vector3(0, 0.42 + (0.05 if k == 1 else 0.0), (k - 1) * 0.27)), RED])
			sticks.append([Shapes.rod(0.02, 0.05, 0.3, 5), _at(Vector3(0.05, 0.98, (k - 1) * 0.27), Vector3(0, 0, -0.4)), WHITE])
		sticks.append([Shapes.box(Vector3(0.36, 0.14, 0.9), 0.03), _at(Vector3(0, 0.4, 0)), YELLOW])
		_glue(_tank._spot(hull, Vector3(-0.2, 1.05 + lift, 0.98)), sticks)
	if _tank.count("wrecking"):  # a crane over the back
		var arm := [[Shapes.box(Vector3(0.18, 0.18, 2.3), 0.04), _at(Vector3(0, 0.95, 0.75), Vector3(-0.95, 0, 0)), YELLOW], [Shapes.box(Vector3(0.44, 0.3, 0.44), 0.06), _at(Vector3.ZERO), DARK]]
		_glue(_tank._spot(hull, Vector3(-0.95, 1.2 + lift, -0.95)), arm)
		_hook = _tank._spot(hull, Vector3(-0.95, 3.1 + lift, 0.45))
		_glue(_hook, [[Shapes.rod(0.05, 0.05, 0.6, 5), _at(Vector3(0, -0.3, 0)), DARK], [Shapes.ball(0.42), _at(Vector3(0, -0.85, 0)), DARK], [Shapes.ball(0.11), _at(Vector3(0.25, -0.62, 0.22)), STEEL]])


func _show(lift: float) -> void:
	var hull := _tank.hull
	var c: Color = Shapes.COLOURS[_tank.colour]
	var stage := []
	stage.append([Shapes.box(Vector3(2.5, 0.14, 2.3), 0.04), _at(Vector3(0, 1.0 + lift, 0)), Color("a56c3a")])  # boards over the tracks
	for x in [-0.8, 0.0, 0.8]:
		stage.append([Shapes.box(Vector3(0.05, 0.16, 2.3), 0.01), _at(Vector3(x, 1.0 + lift, 0)), Color("7d4d26")])
	for z in [-1.16, 1.16]:  # a skirt with stars
		stage.append([Shapes.box(Vector3(2.5, 0.42, 0.08), 0.03), _at(Vector3(0, 0.78 + lift, z)), RED])
		for x in [-0.8, 0.0, 0.8]:
			stage.append([Shapes.star(5, 0.19, 0.09, 0.05), _at(Vector3(x, 0.78 + lift, z * 1.05)), YELLOW])
	stage.append([Shapes.box(Vector3(0.08, 0.42, 2.36), 0.03), _at(Vector3(1.24, 0.78 + lift, 0)), RED])
	for z in [-1.05, 1.05]:  # posts in barber's stripes
		for k in 6:
			stage.append([Shapes.rod(0.1, 0.1, 0.42, 8), _at(Vector3(-1.1, 1.25 + k * 0.42 + lift, z)), WHITE if k % 2 else RED])
		stage.append([Shapes.ball(0.18), _at(Vector3(-1.1, 3.62 + lift, z)), YELLOW])
	for k in 7:  # the curtain behind the wizard, gathered to both sides
		var z := (k - 3) * 0.33
		var long := 1.0 + absf(k - 3) * 0.42
		stage.append([Shapes.rod(0.17, 0.12, long, 7), _at(Vector3(-1.12, 3.4 + lift - long / 2.0, z)), RED if k % 2 else RED.lightened(0.16)])
	stage.append([Shapes.box(Vector3(0.24, 0.3, 2.4), 0.06), _at(Vector3(-1.08, 3.45 + lift, 0)), c])
	_glue(hull, stage)
	for k in 5:  # lights along the front edge
		var l := _tank._spot(hull, Vector3(1.2, 1.16 + lift, (k - 2) * 0.46))
		Shapes.put(l, Shapes.ball(0.12), Shapes.paint(Color("ffe36a"), 0.03, 2.0))
		_lamps.append(l)
	if _tank.count("misdirect"):  # a big white glove that points the wrong way
		_hand = _tank._spot(hull, Vector3(0.35, 1.1 + lift, 1.0))
		var glove := [[Shapes.rod(0.06, 0.06, 0.7, 6), _at(Vector3(0, 0.35, 0)), Color("9a6538")], [Shapes.box(Vector3(0.5, 0.42, 0.24), 0.1), _at(Vector3(0, 0.9, 0)), WHITE],
			[Shapes.box(Vector3(0.62, 0.15, 0.2), 0.06), _at(Vector3(0.5, 1.03, 0)), WHITE], [Shapes.box(Vector3(0.14, 0.36, 0.18), 0.05), _at(Vector3(0.05, 1.22, 0), Vector3(0, 0, 0.3)), WHITE], [Shapes.box(Vector3(0.12, 0.5, 0.3), 0.03), _at(Vector3(-0.3, 0.9, 0)), c]]
		_glue(_hand, glove)
	if _tank.count("rabbit"):  # ears that keep popping out of a hat
		var h := _tank._spot(hull, Vector3(0.62, 1.1 + lift, -0.85))
		_glue(h, [[Shapes.rod(0.52, 0.52, 0.08, 12), _at(Vector3(0, 0.62, 0)), BLACK], [Shapes.rod(0.3, 0.38, 0.62, 12), _at(Vector3(0, 0.32, 0)), Color("3a2440")], [Shapes.rod(0.4, 0.4, 0.13, 12), _at(Vector3(0, 0.5, 0)), Color("ee5f96")]])
		_bunny = _tank._spot(h, Vector3(0, 0.7, 0))
		_glue(_bunny, rabbit().map(func(q): return [q[0], _at(Vector3(0, 0.05, 0), Vector3(0, PI / 2, 0)) * Transform3D(Basis.from_scale(Vector3.ONE * 0.62)) * q[1], q[2]]))
	if _tank.count("house"):  # five cards that turn above the curtain
		_cards = _tank._spot(hull, Vector3(-1.1, 4.0 + lift, 0))
		var fan := []
		for k in 5:
			var a := (k - 2) * 0.42
			var turn := _at(Vector3(sin(a) * 0.95, cos(a) * 0.95 - 0.5, k * 0.05), Vector3(0, 0, -a))
			fan.append([Shapes.box(Vector3(0.52, 0.78, 0.05), 0.02), turn, WHITE])
			for side in [-0.04, 0.04]:
				fan.append([Shapes.star(4, 0.19, 0.12, 0.03), turn * _at(Vector3(0, 0, side)), RED if k % 2 else BLACK])
		_glue(_cards, fan)
		_cards.rotation.y = PI / 2


## A rabbit's head facing +Z, about 1.7 m with the ears, in pieces for Shapes.merge().
static func rabbit() -> Array:
	var out := [[Shapes.ball(0.5, 0.9), _at(Vector3.ZERO), WHITE], [Shapes.ball(0.1), _at(Vector3(0, -0.02, 0.48)), Color("ee5f96")], [Shapes.box(Vector3(0.2, 0.18, 0.06), 0.02), _at(Vector3(0, -0.22, 0.42)), WHITE]]
	for x in [-0.22, 0.22]:
		out.append([Shapes.ball(0.17, 3.2), _at(Vector3(x, 0.82, 0), Vector3(0, 0, -x * 0.9)), WHITE])
		out.append([Shapes.box(Vector3(0.12, 0.6, 0.05), 0.02), _at(Vector3(x * 1.02, 0.82, 0.15), Vector3(0, 0, -x * 0.9)), Color("ff9cc0")])
		out.append([Shapes.ball(0.09), _at(Vector3(x * 0.85, 0.13, 0.42)), BLACK])
		out.append([Shapes.box(Vector3(0.34, 0.03, 0.03), 0.0), _at(Vector3(x * 1.9, -0.06, 0.4), Vector3(0, 0, x * 0.5)), BLACK])
	return out


## `p` as in TankView.pose(). "rubble" is how much a bulldozer has on board.
func pose(p: Dictionary, speed: float, dt: float, time: float) -> void:
	_castle.pose(p, speed, dt, time)
	var beat := floorf(time * 12.0) / 12.0
	_grave.pose(p, speed, dt, time)
	_garden.pose(p, dt, time)
	for i in _rocks.size():
		_rocks[i].visible = i < p.get("rubble", Sim.MOST_RUBBLE)
	if _pipe:
		_pipe.rotation.z = 0.25 + 0.3 * absf(sin(beat * 9.0))
	if _drum and speed < 60.0:
		_drum.rotation.z -= speed * dt / 0.4
	if _hook:
		_hook.visible = not p.get("swinging", false)
		_hook.rotation.x = sin(time * 2.6) * 0.22
	for k in _lamps.size():
		_lamps[k].scale = Vector3.ONE * (1.35 if int(beat * 6.0) % _lamps.size() == k else 0.85)
	if _hand:
		_hand.rotation.y = sin(beat * 1.3) * 1.6
	if _bunny:
		_bunny.position.y = 0.55 + 0.4 * clampf(sin(beat * 1.9) * 2.0, -1.0, 1.0)
	if _cards:
		_cards.rotation.y = PI / 2 + sin(beat * 1.1) * 0.35
	truck.pose(p, speed, dt, time)
	van.pose(p, speed, dt, time)
	train.pose(speed, dt, time)
	sub.pose(p, speed, dt, time)
	clock.pose(p, dt, time)


## A kraken has this tank for so many seconds, so it isn't wrapped in the leaves of a flower.
func in_arms(seconds: float) -> void:
	_garden.kraken = seconds
