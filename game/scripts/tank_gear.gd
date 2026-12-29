class_name TankGear
extends RefCounted
## Parts and states of the third batch of cards, for one TankView: frying pans, springs, a gnome, bubbles, a victory flag,
## a folding chair and a magic hat, and what hits do to a tank (dizzy, puffed up, signed). Also makes a tank disappear.

const FADE := preload("res://shaders/hidden.gdshader")
const PAN := 0.62      ## metres, the pan without its handle, at the size of a normal tank
const LETTERS := {"K": [[0, 0, 0, 2], [0, 1, 1, 2], [0, 1, 1, 0]], "I": [[0, 0, 0, 2]], "C": [[0, 0, 0, 2], [0, 2, 1, 2], [0, 0, 1, 0]],
	"M": [[0, 0, 0, 2], [0, 2, 0.6, 1], [0.6, 1, 1.2, 2], [1.2, 2, 1.2, 0]], "E": [[0, 0, 0, 2], [0, 2, 1, 2], [0, 1, 0.8, 1], [0, 0, 1, 0]]}

var gone := 0.0        ## 0 shown, 1 can't be seen at all
var pans: Array[Node3D] = []
var _tank: TankView
var _pans := 0
var _springs: Array[Node3D] = []
var _bubble: Node3D
var _film: StandardMaterial3D
var _grown := 0.0      # the bubble grows back
var _chair: Node3D
var _back: Node3D
var _open := 0.0
var _flag: Node3D
var _streaks: Node3D
var _dashes: Array[Node3D] = []
var _stars: Node3D
var _sign: Node3D
var _pinned := 0.0
var _puff := 0.0
var _fade: ShaderMaterial
var _glove: Node3D         # punches out when the next cast pays back
var _soup: Node3D
var _snowman: Node3D
var _punch := 0.0
var _arms := []           # Group Hug: they close when the ward goes up
var _squeeze := 0.0
var _cloud: Node3D
var _cloud_y := 0.0
var _drops := []
var _faded := false
var _reach: Node3D         # Wrong Magnet: dashes on the floor around the place where bolts crawl
var _reach_r := 0.0


func build(tank: TankView) -> void:
	_tank = tank
	var lift := tank.count("wheels") * 0.22
	var steel := Shapes.paint(Color("c3ced4"), 0.05, 0.0, 0.35)
	var wood := Shapes.paint(Color("9a6538"), 0.04)
	var ink := Shapes.paint(Color("2b1a14"), 0.0)
	var white := Shapes.paint(Color("fffdf6"), 0.04)
	var red := Shapes.paint(Color("e0301e"), 0.04)
	var c: Color = Shapes.COLOURS[tank.colour]
	_pans = Cards.stats(tank.cards, []).pan  # a fusion adds more
	if tank.count("jumpy"):
		for x in [-0.72, 0.72]:
			for z in [-1.32, 1.32]:
				var s := _spot(tank.hull, Vector3(x, 0.1, z))
				for k in 5:
					Shapes.put(s, Shapes.rod(0.3, 0.3, 0.09, 10), steel if k % 2 == 0 else Shapes.paint(Color("ee5f96"), 0.04), Vector3(0, 0.1 + k * 0.2, 0), Vector3(0.22 if k % 2 else -0.22, 0, 0))
				Shapes.put(s, Shapes.box(Vector3(0.62, 0.12, 0.5), 0.03), wood, Vector3(0, 1.08, 0))
				_springs.append(s)
	if tank.count("gnome"):  # one rides along, ready to be planted
		var g := _spot(tank.hull, Vector3(0.68, 1.15 + lift, -0.5))
		g.scale = Vector3.ONE * 0.62
		Shapes.put(g, Shapes.merge(gnome(c)), Shapes.merged_paint(0.05)).rotation.y = PI / 2
	if tank.count("bubble"):  # the ring you blow through, which stays when the bubble is gone
		var b := _spot(tank.hull, Vector3(-0.35, 1.1 + lift, 0.95))
		b.rotation = Vector3(0.5, 0, 0)
		Shapes.put(b, Shapes.rod(0.06, 0.06, 0.8, 6), Shapes.paint(Color("ee5f96"), 0.03), Vector3(0, 0.3, 0))
		for k in 8:
			var a := k * TAU / 8
			Shapes.put(b, Shapes.box(Vector3(0.12, 0.36, 0.12), 0.03), Shapes.paint(Color("ee5f96"), 0.03), Vector3(cos(a) * 0.38, 1.05 + sin(a) * 0.38, 0), Vector3(0, 0, a))
	if tank.count("lap"):
		_flag = _spot(tank.hull, Vector3(-0.98, 0.9 + lift, 0.66))
		Shapes.put(_flag, Shapes.rod(0.05, 0.05, 2.5, 6), wood, Vector3(0, 1.25, 0))
		var cloth := _spot(_flag, Vector3(0, 2.0, 0))
		cloth.rotation = Vector3(0, 0, 0)
		var squares := []
		for i in 4:
			for j in 3:
				squares.append([Shapes.box(Vector3(0.3, 0.3, 0.07), 0.01), Transform3D(Basis.IDENTITY, Vector3(-0.2 - i * 0.29, j * 0.29 - 0.2, 0)), Color("fffdf6") if (i + j) % 2 else Color("26170f")])
		Shapes.put(cloth, Shapes.merge(squares), Shapes.merged_paint(0.04))
	if tank.count("chair"):  # stripes behind the wizard. Folded flat on the back until it stands still
		_chair = _spot(tank.hull, Vector3(-0.95, 1.05 + lift, 0))
		_back = _spot(_chair, Vector3.ZERO)
		for z in [-0.78, 0.78]:
			Shapes.put(_back, Shapes.box(Vector3(0.13, 1.9, 0.13), 0.02), wood, Vector3(0, 0.95, z))
		for k in 5:
			Shapes.put(_back, Shapes.box(Vector3(0.09, 1.55, 0.29), 0.01), red if k % 2 == 0 else white, Vector3(0.03, 1.02, (k - 2) * 0.29))
		for z in [-0.78, 0.78]:
			Shapes.put(_chair, Shapes.box(Vector3(1.5, 0.12, 0.12), 0.02), wood, Vector3(0.55, 0.02, z * 1.02))
	if tank.count("vanish"):  # a top hat with a wand across it
		var h := _spot(tank.hull, Vector3(0.62, 1.12 + lift, 0.42))
		Shapes.put(h, Shapes.rod(0.5, 0.5, 0.08, 12), ink)
		Shapes.put(h, Shapes.rod(0.3, 0.36, 0.62, 12), Shapes.paint(Color("3a2440"), 0.05), Vector3(0, 0.33, 0))
		Shapes.put(h, Shapes.rod(0.33, 0.34, 0.14, 12), Shapes.paint(Color("ee5f96"), 0.0), Vector3(0, 0.14, 0))
		Shapes.put(h, Shapes.star(4, 0.3, 0.09, 0.06), Shapes.paint(Color("ffe36a"), 0.03, 1.5), Vector3(0, 0.95, 0), Vector3(-0.6, 0, 0))

	_build_ward_parts(lift)
	if tank.count("magnet"):
		_reach_r = (Sim.CRAWL_OUT + Sim.CRAWL_MORE * (Cards.stats(tank.cards, []).magnet - 1.0)) * Shapes.U
		_reach = _spot(tank, Vector3.ZERO)
		var dashes := []
		var many := int(_reach_r * 3.6)
		for i in many:
			var a := i * TAU / many
			dashes.append([Shapes.box(Vector3(0.16, 0.03, TAU * _reach_r / many * 0.5), 0.0, false), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * _reach_r), Color.WHITE])
		Shapes.put(_reach, Shapes.merge(dashes), Shapes.glass(c.lerp(Color.WHITE, 0.25), 0.6, 0.5), Vector3.ZERO, Vector3.ZERO, false)
		Shapes.put(_reach, Shapes.cutout(Shapes.circle(48, _reach_r), 0.01), Shapes.glass(c, 0.07), Vector3.ZERO, Vector3(-PI / 2, 0, 0), false)
		_reach.visible = false

	_streaks = _spot(tank, Vector3(0, 0.35, 0))
	for z in [-0.9, 0.0, 0.9]:
		_dashes.append(Shapes.put(_streaks, Shapes.box(Vector3(1.5 if z else 2.1, 0.06, 0.18), 0.02), Shapes.paint(Color("fffdf6"), 0.03, 1.0), Vector3(-2.3 if z else -2.7, 0, z), Vector3.ZERO, false))
	_stars = _spot(tank, Vector3(0, 3.35, 0))
	for k in 3:
		var a := k * TAU / 3
		Shapes.put(_stars, Shapes.star(5, 0.52, 0.24, 0.12), Shapes.paint(Color("ffe36a") if k else Color("ee5f96"), 0.05, 1.5), Vector3(cos(a) * 1.15, 0, sin(a) * 1.15), Vector3(-PI / 2, 0, 0), false)
	_build_sign(white, red)
	_bubble = _spot(tank, Vector3(0, 1.05, 0))
	_film = Shapes.glass(Style.colour("ward"), 0.24, 0.6)
	Shapes.put(_bubble, Shapes.ball(1.85), _film, Vector3.ZERO, Vector3.ZERO, false)
	for at: Vector3 in [Vector3(-0.8, 1.15, 0.95), Vector3(-1.12, 0.72, 1.05)]:  # paper shine, toward the camera
		Shapes.put(_bubble, Shapes.ball(0.26 if at.y > 1.0 else 0.13, 0.7), Shapes.paint(Color.WHITE, 0.0, 1.0), at, Vector3(0.6, 0, 0.6), false)
	for n: Node3D in [_streaks, _stars, _sign, _bubble]:
		n.visible = false


## A sheet of paper that says KICK ME, on a strip of tape at the back.
func _build_sign(white: Material, red: Material) -> void:
	_sign = _spot(_tank.hull, Vector3(-1.45, 1.75, 0))
	_sign.rotation = Vector3(0, -PI / 2, 0)
	var page := _spot(_sign, Vector3.ZERO)
	page.rotation = Vector3(-0.5, 0, 0.09)
	Shapes.put(page, Shapes.box(Vector3(2.0, 1.45, 0.07), 0.01), white)
	Shapes.put(page, Shapes.box(Vector3(0.7, 0.24, 0.05), 0.01), Shapes.paint(Color("e8cf94"), 0.0), Vector3(0, 0.72, 0.03))
	var strokes := []
	for row in [["KICK", -0.78, 0.08], ["ME", -0.4, -0.55]]:
		var x: float = row[1]
		for letter in row[0]:
			for l in LETTERS[letter]:
				var a := Vector2(l[0], l[1]) * 0.24
				var b := Vector2(l[2], l[3]) * 0.24
				var mid := (a + b) / 2.0
				strokes.append([Shapes.box(Vector3(a.distance_to(b) + 0.1, 0.11, 0.05), 0.01), Transform3D(Basis(Vector3.BACK, (b - a).angle()), Vector3(x + mid.x, row[2] + mid.y, 0.05)), Color("e0301e")])
			x += 0.24 * (1.2 if letter == "M" else 0.0 if letter == "I" else 1.0) + 0.19
	for side in 2:  # readable from both sides
		Shapes.put(page, Shapes.merge(strokes), Shapes.merged_paint(0.0), Vector3.ZERO, Vector3(0, side * PI, 0))


## The cards that make a ward do more.
func _build_ward_parts(lift: float) -> void:
	var gold := Color("ffc21f")
	var white := Color("fffdf6")
	var red := Color("e0301e")
	var steel := Color("c3ced4")
	var ink := Color("2b1a14")
	if _tank.count("mend"):  # a pot of soup on the side
		var pot := _spot(_tank.hull, Vector3(-0.35, 1.05 + lift, -1.15))
		_glue(pot, [[Shapes.lathe([Vector2(0.0, 0.0), Vector2(0.34, 0.0), Vector2(0.44, 0.5), Vector2(0.48, 0.52), Vector2(0.4, 0.5)], 12), _at(Vector3.ZERO), red], [Shapes.rod(0.4, 0.4, 0.05, 12), _at(Vector3(0, 0.45, 0)), Color("ffa62c")],
			[Shapes.box(Vector3(0.2, 0.08, 0.1), 0.02), _at(Vector3(0.52, 0.34, 0)), steel], [Shapes.box(Vector3(0.2, 0.08, 0.1), 0.02), _at(Vector3(-0.52, 0.34, 0)), steel],
			[Shapes.box(Vector3(0.09, 0.09, 0.1), 0.02), _at(Vector3(0.14, 0.5, 0.1)), Color("ff6a2c")], [Shapes.box(Vector3(0.1, 0.09, 0.09), 0.02), _at(Vector3(-0.13, 0.5, 0.14)), Color("5fae45")],
			[Shapes.rod(0.04, 0.04, 0.8, 6), _at(Vector3(-0.1, 0.75, -0.16), Vector3(-0.35, 0, 0.35)), steel]])
		_soup = _spot(pot, Vector3(0, 0.75, 0))
		for k in 2:
			Shapes.put(_soup, Shapes.ball(0.12 + k * 0.04), Shapes.paint(white, 0.03), Vector3(0.1 - k * 0.22, k * 0.3, 0.05), Vector3.ZERO, false)
	if _tank.count("space"):  # a velvet rope across the front
		var rope := []
		for z in [-0.92, 0.92]:
			rope.append([Shapes.rod(0.07, 0.07, 1.0, 8), _at(Vector3(1.16, 1.0, z)), gold])
			rope.append([Shapes.ball(0.14), _at(Vector3(1.16, 1.55, z)), gold])
			rope.append([Shapes.rod(0.2, 0.14, 0.1, 10), _at(Vector3(1.16, 0.5, z)), gold])
		for k in 9:
			var t := (k + 0.5) / 9.0 * 2.0 - 1.0
			rope.append([Shapes.box(Vector3(0.13, 0.13, 0.24), 0.05), _at(Vector3(1.16, 1.02 + 0.36 * t * t, t * 0.9), Vector3(-0.75 * t, 0, 0)), Color("c4202f")])
		_glue(_spot(_tank.hull, Vector3(0, lift, 0)), rope)
	if _tank.count("payback"):  # a boxing glove on a spring, looking over the wizard's shoulder
		var arm := _spot(_tank.turret, Vector3(0.0, 1.6, 1.12))
		_glue(arm, [[Shapes.box(Vector3(0.4, 0.34, 0.34), 0.05), _at(Vector3(-0.35, 0, 0)), ink], [Shapes.box(Vector3(0.4, 0.12, 0.5), 0.04), _at(Vector3(-0.35, -0.12, -0.3)), ink]])
		_glove = _spot(arm, Vector3.ZERO)
		var fist := []
		for k in 4:
			fist.append([Shapes.rod(0.15, 0.15, 0.06, 8), _at(Vector3(-0.1 + k * 0.12, 0, 0), Vector3(0, 0.25 if k % 2 else -0.25, PI / 2)), steel])
		fist.append([Shapes.rod(0.2, 0.2, 0.18, 10), _at(Vector3(0.42, 0, 0), Vector3(0, 0, PI / 2)), white])
		fist.append([Shapes.ball(0.34), _at(Vector3(0.75, 0.02, 0)), red])
		fist.append([Shapes.ball(0.15), _at(Vector3(0.72, 0.2, -0.24)), red])
		_glue(_glove, fist)
	if _tank.count("snap"):  # a snowman riding along
		_snowman = _spot(_tank.hull, Vector3(0.62, 1.0 + lift, -1.05))
		var snow := [[Shapes.ball(0.36), _at(Vector3(0, 0.24, 0)), white], [Shapes.ball(0.25), _at(Vector3(0, 0.72, 0)), white], [Shapes.rod(0.26, 0.26, 0.11, 10), _at(Vector3(0, 0.52, 0)), Color("3a8fd0")],
			[Shapes.rod(0.3, 0.3, 0.05, 10), _at(Vector3(0, 0.92, 0)), ink], [Shapes.rod(0.19, 0.19, 0.26, 10), _at(Vector3(0, 1.06, 0)), ink], [Shapes.rod(0.07, 0.0, 0.3, 6), _at(Vector3(0.3, 0.72, 0), Vector3(0, 0, -PI / 2)), Color("ff8a2c")]]
		for z in [-1.0, 1.0]:
			snow.append([Shapes.ball(0.045), _at(Vector3(0.22, 0.8, z * 0.09)), ink])
			snow.append([Shapes.rod(0.03, 0.03, 0.45, 5), _at(Vector3(0, 0.55, z * 0.45), Vector3(z * 1.0, 0, 0)), Color("8b5a34")])
		_glue(_snowman, snow)
	if _tank.count("blink"):  # a stage door on the back
		var door := []
		for z in [-0.5, 0.5]:
			door.append([Shapes.box(Vector3(0.16, 1.7, 0.16), 0.03), _at(Vector3(0, 0.85, z)), gold])
		door.append([Shapes.box(Vector3(0.2, 0.2, 1.3), 0.03), _at(Vector3(0, 1.75, 0)), gold])
		door.append([Shapes.box(Vector3(0.05, 1.6, 0.9), 0.01), _at(Vector3(0, 0.8, 0)), ink])
		door.append([Shapes.box(Vector3(0.07, 1.55, 0.84), 0.02), _at(Vector3(-0.32, 0.78, 0.14), Vector3(0, 0.75, 0)), Color("c4202f")])
		door.append([Shapes.star(5, 0.24, 0.11, 0.06), _at(Vector3(-0.4, 1.12, 0.1), Vector3(0, -PI / 2 + 0.75, 0)), gold])
		_glue(_spot(_tank.hull, Vector3(-1.12, 0.9 + lift, 0.1)), door)

	if _tank.count("shark"):  # a fin on the back and teeth at the front
		var skin := Color("7f9bb0")
		var shark := [[Shapes.cutout([Vector2(-0.62, 0), Vector2(0.5, 0), Vector2(0.12, 0.36), Vector2(-0.16, 0.86), Vector2(-0.42, 1.24), Vector2(-0.52, 0.6)], 0.2), _at(Vector3(-1.05, 1.0 + lift, 0)).scaled_local(Vector3(1.45, 1.5, 1.4)), skin]]
		for side in [-1.0, 1.0]:
			shark.append([Shapes.cutout([Vector2(-0.4, 0), Vector2(0.3, 0), Vector2(-0.38, 0.6)], 0.14), _at(Vector3(-0.35, 0.85 + lift, side * 1.12), Vector3(side * 1.15, 0, 0)), skin])
			for k in 3:
				shark.append([Shapes.cutout([Vector2(-0.13, 0.12), Vector2(0.13, 0.12), Vector2(0, -0.2)], 0.07), _at(Vector3(1.14, 0.86 + lift, side * (0.14 + k * 0.27)), Vector3(0, PI / 2, 0)), white])
		_glue(_spot(_tank.hull, Vector3.ZERO), shark)
	if _tank.count("hug"):  # two padded arms, held out wide
		var tone: Color = Shapes.COLOURS[_tank.colour]
		for side in [-1.0, 1.0]:
			var arm := _spot(_tank.hull, Vector3(0.25, 1.05 + lift, side * 1.02))
			var sleeve := []
			for k in 4:
				sleeve.append([Shapes.ball(0.27), _at(Vector3(0.1 + k * 0.27, 0, side * (0.34 * sin(k * 0.75)))), tone if k % 2 == 0 else tone.lightened(0.3)])
			sleeve.append([Shapes.ball(0.33), _at(Vector3(1.18, 0, side * 0.2)), white])
			sleeve.append([Shapes.ball(0.14), _at(Vector3(1.12, 0.16, -side * 0.1)), white])
			_glue(arm, sleeve)
			_arms.append([arm, side])
	if _tank.count("misery"):  # a rain cloud of its own
		_cloud = _spot(_tank.hull, Vector3(-1.15, 2.6 + lift, 0.2))
		_cloud_y = _cloud.position.y
		var grey := Color("c3cddb")
		var puffs := [[Shapes.ball(0.42), _at(Vector3(0, 0, 0)), grey], [Shapes.ball(0.34), _at(Vector3(0.05, -0.1, 0.55)), grey], [Shapes.ball(0.34), _at(Vector3(-0.05, -0.1, -0.55)), grey], [Shapes.ball(0.26), _at(Vector3(0.3, -0.1, 0.16)), Color("e6ecf2")]]
		_glue(_cloud, puffs)
		for k in 4:
			_drops.append(Shapes.put(_cloud, Shapes.box(Vector3(0.11, 0.36, 0.11), 0.03), Shapes.paint(Color("3fa9ea"), 0.03), Vector3(0.1 * (k % 2), -0.5, -0.48 + k * 0.32), Vector3.ZERO, false))


static func _at(pos: Vector3, turn := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), pos)


func _glue(parent: Node3D, pieces: Array) -> void:
	Shapes.put(parent, Shapes.merge(pieces), Shapes.merged_paint(0.05))


func pose(p: Dictionary, r: float, dt: float, time: float) -> void:
	var beat := floorf(time * 12.0) / 12.0  # paper moves in visible steps
	for i in _springs.size():
		_springs[i].scale.y = 1.0 + 0.1 * sin(beat * 7.0 + i) - _tank._squash * 0.5
	_tank.hull.scale.z = 1.0 + 0.07 * _puff
	_puff = move_toward(_puff, p.get("puff", 0), dt * 6.0)
	if _puff > 0.0:
		_tank.tilt.scale *= Vector3(1.0, 1.0 + 0.03 * _puff * sin(beat * 6.0), 1.0)
		_tank.position.y += 0.06 * _puff * (1.0 + sin(beat * 6.0))  # nearly floats
	if _glove:
		_punch = move_toward(_punch, float(p.get("charged", false)), dt * 7.0)
		_glove.scale.x = 0.55 + 0.75 * _punch + (0.06 * sin(beat * 20.0) if _punch >= 1.0 else 0.0)
	if _soup:
		_soup.position.y = 0.7 + 0.12 * fmod(beat * 0.8, 1.0)
		_soup.scale = Vector3.ONE * (1.1 - 0.6 * fmod(beat * 0.8, 1.0))
	if _arms:
		_squeeze = move_toward(_squeeze, float(p.get("ward", false)), dt * 6.0)
		for arm in _arms:
			arm[0].rotation.y = arm[1] * (-0.6 + 1.25 * _squeeze + sin(beat * 3.0) * 0.06)
	if _cloud:
		_cloud.position.y = _cloud_y + sin(beat * 2.0) * 0.08
		for k in _drops.size():
			_drops[k].position.y = -0.4 - 1.1 * fmod(beat * 1.3 + k * 0.37, 1.0)
	if _snowman:
		_snowman.rotation.x = sin(beat * 4.0) * 0.08
	_bubble.visible = p.get("bubble", false)
	_grown = move_toward(_grown, 1.0, dt * 3.0) if _bubble.visible else 0.0
	if _bubble.visible:
		var wobble := 0.03 * sin(beat * 5.0 + _tank.colour)
		_bubble.scale = Vector3(1.0 + wobble, 1.0 - wobble, 1.0 + wobble) * (0.3 + 0.7 * _grown)
	if _chair:
		_open = move_toward(_open, float(p.get("seated", false)), dt * 5.0)
		_back.rotation.z = lerpf(1.5, 0.32, _open)
		_chair.scale = Vector3.ONE * lerpf(0.72, 1.12, _open)
	if _flag:
		_flag.rotation.z = sin(beat * 5.0) * 0.08 + (0.35 if p.get("zoom", false) else 0.0)
	_streaks.visible = p.get("zoom", false)
	if _streaks.visible:
		_streaks.rotation.y = -p.h
		for i in 3:
			_dashes[i].scale.x = 0.5 + 0.6 * absf(sin(beat * 11.0 + i * 2.0))
	_stars.visible = p.get("muddle", false)
	if _stars.visible:
		_stars.rotation = Vector3(sin(beat * 3.0) * 0.12, -beat * 5.0, 0)
		_tank.turret.rotation.z = sin(beat * 6.0) * 0.14
	else:
		_tank.turret.rotation.z = 0.0
	_sign.visible = p.get("sign", false)
	_pinned = move_toward(_pinned, 1.0, dt * 5.0) if _sign.visible else 0.0
	_sign.scale = Vector3.ONE * lerpf(1.7, 1.0, _pinned)
	_sign.rotation.z = sin(beat * 4.0) * 0.06
	if _reach:  # not on the title screen or the podium, and it never gives a hidden tank away
		_reach.visible = p.has("puff") and not p.get("ghost", false) and gone < 0.01
		_reach.position.y = (0.06 - _tank.position.y) / maxf(_tank.scale.y, 0.01)
		_reach.scale = Vector3.ONE / maxf(_tank.scale.x, 0.01)
		_reach.rotation.y = -beat * 0.15
	if _pans:
		set_pans(Sim.pans(Vector2(p.x, p.y), r, _tank.colour, p.get("pans", _pans), p.get("clock", 0.0)))
	_hide()


## Frying pans, given where they are in arena units. They stand up beside the tank, so what you see is what bolts hit.
func set_pans(spots: Array, r := Sim.PAN) -> void:
	while pans.size() < spots.size():
		var n := _spot(_tank, Vector3.ZERO)
		var iron := Shapes.paint(Color("3b3f46"), 0.06)
		Shapes.put(n, Shapes.rod(PAN, PAN * 0.86, 0.26, 14), iron, Vector3.ZERO, Vector3(0, 0, PI / 2))
		Shapes.put(n, Shapes.rod(PAN * 0.74, PAN * 0.74, 0.3, 14), Shapes.paint(Color("6b737c"), 0.0), Vector3(0.0, 0, 0), Vector3(0, 0, PI / 2))
		Shapes.put(n, Shapes.box(Vector3(0.16, 0.95, 0.2), 0.05), Shapes.paint(Color("9a6538"), 0.05), Vector3(0, -PAN - 0.35, 0))
		pans.append(n)
		if _faded:
			_dress(true)
	var size := _tank.scale.x
	for i in pans.size():
		pans[i].visible = i < spots.size()
		if pans[i].visible:
			var at := Shapes.at(spots[i].x, spots[i].y) - Vector3(_tank.position.x, 0, _tank.position.z)
			pans[i].position = Vector3(at.x, SpellsView.BOLT_HEIGHT + 0.1, at.z) / size
			pans[i].rotation = Vector3(0, -Vector2(at.x, at.z).angle(), 0)
			pans[i].scale = Vector3.ONE * (r * Shapes.U / PAN / size)


## Everything that stands on the tank turns into tracing paper. At 1 nothing is left, not even a shadow.
func _hide() -> void:
	var on := gone > 0.01
	if on != _faded:
		_faded = on
		_dress(on)
	var here := gone < 0.97
	_tank.tilt.visible = here
	_tank._floor.visible = here
	if on:
		_fade.set_shader_parameter("gone", gone)
		for n: Node3D in [_stars, _bubble, _tank._potato, _tank._bugs, _tank.ward_ball, _tank.ice_block] + pans:
			n.visible = n.visible and here
		_streaks.visible = false


func _dress(on: bool) -> void:
	if not _fade:
		_fade = ShaderMaterial.new()
		_fade.shader = FADE
		_fade.set_shader_parameter("tint", Shapes.COLOURS[_tank.colour])
		if Style.is_a("ink"):
			_fade.set_shader_parameter("sheet", Vector3(0.12, 0.08, 0.05))
	for root: Node3D in [_tank.tilt] + pans:
		for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if on and not m.has_meta("solid"):
				m.set_meta("solid", [m.material_override, m.cast_shadow])
				m.material_override = _fade
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif not on and m.has_meta("solid"):
				var was: Array = m.get_meta("solid")
				m.material_override = was[0]
				m.cast_shadow = was[1]
				m.remove_meta("solid")


func _spot(parent: Node3D, at: Vector3) -> Node3D:
	return _tank._spot(parent, at)


## A garden gnome facing +Z, 1.9 m tall, as pieces for Shapes.merge(). His hat has his owner's colour.
static func gnome(c: Color) -> Array:
	var coat := Color("3f7fc4") if c.b < 0.6 else Color("5fae45")
	var stand := func(y: float, x := 0.0, z := 0.0) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	var out := [
		[Shapes.rod(0.46, 0.34, 0.62, 9), stand.call(0.45), coat],
		[Shapes.rod(0.45, 0.43, 0.13, 9), stand.call(0.42), Color("4a2c17")],
		[Shapes.box(Vector3(0.2, 0.18, 0.1), 0.02), stand.call(0.42, 0.0, 0.42), Color("ffc94a")],
		[Shapes.ball(0.33), stand.call(0.92), Color("f4c9a0")],
		[Shapes.cutout([Vector2(-0.34, 0.12), Vector2(0.34, 0.12), Vector2(0.24, -0.3), Vector2(0.0, -0.55), Vector2(-0.24, -0.3)], 0.12), Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0, 0.82, 0.33)), Color("fffdf6")],
		[Shapes.ball(0.1), stand.call(0.97, 0.0, 0.4), Color("eba27a")],
		[Shapes.rod(0.46, 0.02, 1.0, 8), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 1.55, -0.02)), c],
		[Shapes.rod(0.05, 0.07, 0.62, 6), Transform3D(Basis(Vector3.RIGHT, PI / 2 - 0.3), Vector3(0.46, 0.75, 0.3)), Color("8b5a34")],
		[Shapes.ball(0.12), stand.call(0.85, 0.46, 0.6), c.lerp(Color.WHITE, 0.4)]]
	for x in [-0.2, 0.2]:
		out.append([Shapes.box(Vector3(0.3, 0.2, 0.46), 0.05), stand.call(0.1, x, 0.1), Color("3b3f46")])
		out.append([Shapes.ball(0.055), stand.call(1.04, x * 0.65, 0.31), Color("26170f")])
	return out
