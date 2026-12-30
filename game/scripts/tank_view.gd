class_name TankView
extends Node3D
## One wizard tank. Built from the cards it holds, so every part you draft shows on it.
## Built at the size of a normal tank (radius 1 m) and scaled. Forward is +X.

var colour := 0
var cards: Array = []
var look: Array[int]         # hat, paint, face and wand tip, see looks.gd
var hull := Node3D.new()
var turret := Node3D.new()
var tilt := Node3D.new()     # leans and squashes the whole tank
var hats: Array[Node3D] = []
var _tipped: Tween
var _tip_home := 0.0
var wheels: Array[Node3D] = []
var flames: Array[Node3D] = []
var ward_ball: MeshInstance3D
var ice_block: MeshInstance3D
var eyes: Array[Node3D] = []
var spinners: Array[Node3D] = []
var last_pos := Vector3.ZERO
var _recoil := 0.0
var _squash := 0.0
var _side := -1
var _mine := false
var _golden: MeshInstance3D       # the golden hat, over its own hats
var _golden_mat: MeshInstance3D   # and its mark on the floor
var _rules: Array = []
var _floor := Node3D.new()        # marks that stay on the ground while the tank hops
var _team_flag := Node3D.new()
var _bumper := Node3D.new()
var _mine_mark: Node3D
var _key: Node3D                  # wind-up key on the back
var _full: Node3D                 # star at the wand tip when the wind-up is full
var _owls: Array[Node3D] = []
var _button: MeshInstance3D
var _alarm: Node3D
var _potato: Node3D
var _bugs: Node3D
var _held_potato := 0.0
var _parcel: Node3D         # what a boss wrapped it up in
var _hurt := 0.0                  # how hard the last hit was, 0 to 1
var _hurt_t := 9.0                # seconds since then
var _hurt_way := Vector3.ZERO     # the way it was pushed
var _rocking := false             # by a move of its own, so a real hit may cut in
var _white := false               # flashing
var _hat_home := 0.0
var gear := TankGear.new()        # the third batch of cards
var kit := ClassLooks.new()       # what its class adds
var boss := BossLooks.new()
var _boss_kind := -1              # -1 for an ordinary tank, or a place in BossLooks.KINDS


func _init(slot := 0, held: Array = [], wears: Array = []) -> void:
	colour = slot
	look = Looks.clean(wears)
	cards = held.duplicate()


func count(id: String) -> int:
	var card := Cards.at(id)
	return cards.count(card) if card >= 0 else 0


func _ready() -> void:
	add_child(tilt)
	tilt.add_child(hull)
	tilt.add_child(turret)
	add_child(_floor)
	hull.add_child(_team_flag)
	hull.add_child(_bumper)
	_build_hull()
	_build_wizard()
	_build_extras()
	gear.build(self)
	kit.build(self)
	Weld.weld(self, Weld.held(self))
	if _boss_kind >= 0:
		boss.dress(self, _boss_kind)
	if hats:
		_hat_home = hats[0].position.y
	ward_ball = Shapes.put(self, Shapes.ball(1.95), Shapes.glass(Style.colour("ward"), 0.22, 0.7), Vector3(0, 0.9, 0), Vector3.ZERO, false)
	ward_ball.visible = false
	ice_block = Shapes.put(self, Shapes.box(Vector3(2.5, 2.6, 2.5), 0.3), Shapes.glass(Color("a8e8ff"), 0.3, 0.2), Vector3(0, 1.3, 0), Vector3.ZERO, false)
	ice_block.visible = false


func _build_hull() -> void:
	var col: Color = Shapes.COLOURS[colour]
	var dark := Shapes.paint(Color("47525a"))
	var steel := Shapes.paint(Color("c3ced4"), 0.05, 0.0, 0.35)
	var wood := Shapes.paint(Color("9a6538"))
	var big := count("wheels")
	if big:
		for x in [-0.7, 0.7]:
			for z in [-1.0, 1.0]:
				var w := Node3D.new()
				w.position = Vector3(x, 0.5 + big * 0.08, z)
				hull.add_child(w)
				Shapes.put(w, Shapes.rod(0.55 + big * 0.08, 0.55 + big * 0.08, 0.5), Shapes.paint(Color("3b3f46")), Vector3.ZERO, Vector3(PI / 2, 0, 0))
				Shapes.put(w, Shapes.rod(0.24, 0.24, 0.56), Shapes.paint(Color("ffd15c"), 0.03), Vector3.ZERO, Vector3(PI / 2, 0, 0))
				for a in 6:
					var v := Vector2.from_angle(a * TAU / 6) * (0.56 + big * 0.08)
					Shapes.put(w, Shapes.box(Vector3(0.16, 0.16, 0.5), 0.04), dark, Vector3(v.x, v.y, 0))
				wheels.append(w)
	else:
		for z in [-0.88, 0.88]:
			Shapes.put(hull, Shapes.box(Vector3(2.05, 0.62, 0.46), 0.28), dark, Vector3(0, 0.34, z))
			for x in 4:
				var w := Node3D.new()
				w.position = Vector3(-0.66 + x * 0.44, 0.33, z)
				hull.add_child(w)
				Shapes.put(w, Shapes.rod(0.17, 0.17, 0.52, 10), Shapes.paint(Color("8d9aa1"), 0.02), Vector3.ZERO, Vector3(PI / 2, 0, 0))
				Shapes.put(w, Shapes.box(Vector3(0.24, 0.07, 0.55), 0.02), dark)
				wheels.append(w)
	var lift := big * 0.22
	Shapes.put(hull, Shapes.box(Vector3(1.9, 0.62, 1.42), 0.2), LooksView.hull(look[Looks.Part.PAINT], col.darkened(0.12), Vector3(0, 0.66, 0)), Vector3(0, 0.66 + lift, 0))
	Shapes.put(hull, Shapes.box(Vector3(1.35, 0.3, 1.1), 0.12), LooksView.hull(look[Looks.Part.PAINT], col, Vector3(-0.05, 1.02, 0)), Vector3(-0.05, 1.02 + lift, 0))
	for z in [-0.42, 0.42]:
		Shapes.put(hull, Shapes.ball(0.12), Shapes.paint(Color("fff6c9"), 0.03, 1.5), Vector3(0.95, 0.72 + lift, z))
	turret.position.y = lift

	for i in count("ram"):
		var x := 1.25 + i * 0.35
		Shapes.put(hull, Shapes.rod(0.62, 0.0, 0.85, 4), steel, Vector3(x, 0.6, 0), Vector3(0, 0, -PI / 2))
		for z in [-0.45, 0.45]:
			Shapes.put(hull, Shapes.rod(0.14, 0.0, 0.5, 8), steel, Vector3(x - 0.1, 0.55, z), Vector3(0, 0, -PI / 2))
	for i in count("plate"):  # side by side across the back, a little open like wings
		for z in [-1.0, 1.0]:
			var door := Node3D.new()
			door.position = Vector3(-1.32 - i * 0.24 - (0.4 if count("rocket") else 0.0), 0.95 + i * 0.12, z * 0.72)
			door.rotation.y = z * 0.32
			hull.add_child(door)
			Shapes.put(door, Shapes.box(Vector3(0.14, 1.15, 1.36), 0.06), steel)
			Shapes.put(door, Shapes.box(Vector3(0.05, 0.5, 0.86), 0.02), Shapes.paint(Color("ff9a4a"), 0.03, 0.8), Vector3(-0.08, -0.08, 0))
			Shapes.put(door, Shapes.box(Vector3(0.1, 0.08, 1.0), 0.03), dark, Vector3(-0.13, 0.4, 0))
	for i in count("rocket"):
		for z in [-0.35, 0.35]:
			var y := 0.75 + i * 0.4
			Shapes.put(hull, Shapes.rod(0.17, 0.27, 0.65), Shapes.paint(Color("e25b4b")), Vector3(-1.2, y, z), Vector3(0, 0, PI / 2))
			var f := Shapes.put(hull, Shapes.rod(0.2, 0.0, 1.1, 10), Shapes.paint(Color("ffb13c"), 0.0, 3.0), Vector3(-2.0, y, z), Vector3(0, 0, PI / 2), false)
			f.visible = false
			flames.append(f)
	if count("mines"):
		var c := Node3D.new()
		c.position = Vector3(-0.85, 1.05, 0.3)
		hull.add_child(c)
		Shapes.put(c, Shapes.lathe([Vector2(0.0, 0.0), Vector2(0.28, 0.05), Vector2(0.4, 0.25), Vector2(0.33, 0.46), Vector2(0.4, 0.52)]), Shapes.paint(Color("3d4348")))
		Shapes.put(c, Shapes.rod(0.33, 0.33, 0.05), Shapes.paint(Color("a6ee5b"), 0.0, 1.6), Vector3(0, 0.45, 0))
		for i in count("mines"):
			Shapes.put(c, Shapes.ball(0.1), Shapes.paint(Color("c8ff8a"), 0.0, 1.6), Vector3(0.1 - i * 0.2, 0.55, 0.08))
	for i in count("quill"):
		var c := Node3D.new()
		c.position = Vector3(-0.75, 1.15 + i * 0.45, -0.42)
		hull.add_child(c)
		Shapes.put(c, Shapes.box(Vector3(0.6, 0.45, 0.6), 0.05), wood)
		for k in 9:
			var dir := Vector3(sin(k * 2.4) * 0.8, 1.1, cos(k * 2.4) * 0.8).normalized()
			var q := Shapes.put(c, Shapes.rod(0.05, 0.0, 0.55, 6), Shapes.paint(Color("f4e3c1"), 0.02), dir * 0.42)
			q.quaternion = Quaternion(Vector3.UP, dir)
	for i in count("shrub"):
		for b in [Vector3(0.55, 1.25, -0.42), Vector3(0.78, 1.2, -0.12), Vector3(0.5, 1.45, -0.2)]:
			Shapes.put(hull, Shapes.ball(0.28), Shapes.paint(Color("79c74f")), b + Vector3(0, 0, i * 0.7))
		Shapes.put(hull, Shapes.ball(0.08), Shapes.paint(Color("ff5470"), 0.02), Vector3(0.75, 1.5, -0.1 + i * 0.7))
	if count("spare"):
		var s := Node3D.new()
		s.position = Vector3(-0.55, 1.15, 0.75)
		s.scale = Vector3.ONE * 0.5
		hull.add_child(s)
		_wizard_body(s, Color("f6f6ff"))


func _build_wizard() -> void:
	Shapes.put(turret, Shapes.rod(0.62, 0.55, 0.25), Shapes.paint(Color("47525a")), Vector3(0, 1.22, 0))
	var w := Node3D.new()
	w.position.y = 1.3
	turret.add_child(w)
	_wizard_body(w, Shapes.COLOURS[colour], true)
	_wand(0.0, 1.0)
	for i in count("side"):
		_wand(PI / 2 - i * 0.4, 0.8)
		_wand(-PI / 2 + i * 0.4, 0.8)
	for i in count("rear"):
		_wand(PI + i * 0.3, 0.85)


func _wizard_body(w: Node3D, col: Color, main := false) -> void:
	var skin := Shapes.paint(Color("f4c9a0"), 0.04)
	var white := Shapes.paint(Color.WHITE, 0.04)
	Shapes.put(w, Shapes.rod(0.56, 0.4, 0.4), Shapes.paint(col.darkened(0.2)), Vector3(0, 0.12, 0))
	Shapes.put(w, Shapes.ball(0.52), skin, Vector3(0, 0.55, 0))
	Shapes.put(w, Shapes.ball(0.14), Shapes.paint(Color("eba27a"), 0.03), Vector3(0.54, 0.5, 0))
	var wears: Array[int] = look if main else Looks.PLAIN  # the spare wizard is always a plain one
	LooksView.face(w, Looks.entry(wears, Looks.Part.FACE).id)
	var kind := Looks.entry(wears, Looks.Part.HAT)
	for z in [-0.18, 0.18]:
		var e := Shapes.put(w, Shapes.ball(0.15), Shapes.paint(Color.WHITE, 0.025), Vector3(0.42, 0.72, z))
		Shapes.put(e, Shapes.ball(0.075), Shapes.paint(Shapes.INK, 0.0), Vector3(0.1, 0.02, 0))
		if main:
			eyes.append(e)
		var brow := Shapes.put(w, Shapes.box(Vector3(0.1, 0.08, 0.26), 0.03), white, Vector3(0.53, 0.88, z), Vector3(signf(z) * 0.35, 0, 0))
		brow.name = "Brow"
	var n := 1 + (count("hat") if main else 0)
	var parent: Node3D = w
	for i in n:
		var h := Node3D.new()
		h.position = Vector3(-0.03, 0.88, 0) if i == 0 else Vector3(-0.06, kind.rise * (1.12 - i * 0.12), 0)
		h.rotation.z = 0.08 + i * 0.05
		parent.add_child(h)
		var c := col if i % 2 == 0 else col.darkened(0.3)
		LooksView.hat(h, kind.id, c, 1.0 - i * 0.12, spinners)
		if main:
			hats.append(h)
		parent = h


func _wand(a: float, size: float) -> void:
	var w := Node3D.new()
	w.position.y = 1.5
	w.rotation.y = -a
	turret.add_child(w)
	Shapes.put(w, Shapes.rod(0.11, 0.17, 1.25 * size, 10), Shapes.paint(Color("8b5a34"), 0.045), Vector3(0.5 + 0.62 * size, 0, 0), Vector3(0, 0, PI / 2))
	LooksView.tip(w, Looks.entry(look, Looks.Part.TIP).id, Shapes.COLOURS[colour], Vector3(0.5 + 1.25 * size, 0, 0))


## Parts and states from the second batch of cards. Each part has its own spot, so they can pile up:
## owls on the left, right and back, magnet and glue behind, ball in front, mirrors on the turret.
func _build_extras() -> void:
	var lift := count("wheels") * 0.22
	var iron := Shapes.paint(Color("3b3f46"))
	var steel := Shapes.paint(Color("c3ced4"), 0.05, 0.0, 0.35)
	var wood := Shapes.paint(Color("9a6538"), 0.04)
	var red := Shapes.paint(Color("e0301e"))
	var yellow := Shapes.paint(Color("f8cf3a"), 0.05)
	for i in count("magnet"):  # a big horseshoe, tips up
		var m := _spot(hull, Vector3(-1.15 - i * 0.4, 1.35 + lift, 0))
		m.rotation.z = 0.35
		for k in 7:
			var a := PI + k * PI / 6.0
			Shapes.put(m, Shapes.box(Vector3(0.36, 0.44, 0.4), 0.05), red, Vector3(0, sin(a) * 0.62, cos(a) * 0.62), Vector3(-a, 0, 0))
		for z in [-0.62, 0.62]:
			Shapes.put(m, Shapes.box(Vector3(0.36, 0.4, 0.4), 0.05), red, Vector3(0, 0.3, z))
			Shapes.put(m, Shapes.box(Vector3(0.38, 0.36, 0.44), 0.05), steel, Vector3(0, 0.66, z))
	var owls := 0
	if count("owl"):
		owls = clampi(Cards.stats(cards, []).get("owl", 1), 1, 3)
	for i in owls:
		var perch := _spot(hull, [Vector3(-0.15, 1.25 + lift, -1.45), Vector3(-0.15, 1.25 + lift, 1.45), Vector3(-1.75, 1.25 + lift, 0)][i])
		var inward: Vector3 = Vector3(-perch.position.x, 0, -perch.position.z) * 0.32
		Shapes.put(perch, Shapes.box(Vector3(absf(inward.x) * 2.0 + 0.16, 0.14, absf(inward.z) * 2.0 + 0.16), 0.03), wood, inward * 0.6)
		var o := _spot(perch, Vector3(0, 0.08, 0))
		_owl(o)
		_owls.append(o)
	for i in count("glue"):  # a bottle on its side, dripping behind
		var g := _spot(hull, Vector3(-1.05, 1.0 + lift + i * 0.7, 0.45))
		g.rotation = Vector3(0, -0.25, PI / 2 + 0.35)
		Shapes.put(g, Shapes.rod(0.42, 0.42, 0.95, 10), Shapes.paint(Color("fffdf6")))
		Shapes.put(g, Shapes.rod(0.45, 0.45, 0.34, 10), Shapes.paint(Color("3f8fd2"), 0.02))
		Shapes.put(g, Shapes.rod(0.3, 0.1, 0.5, 8), Shapes.paint(Color("ffa62c"), 0.04), Vector3(0, 0.72, 0))
		Shapes.put(g, Shapes.ball(0.17), Shapes.paint(Color("fff4cf"), 0.03), Vector3(0, 1.02, 0))
	for i in count("cannon"):  # an iron ball strapped to the nose
		var at := Vector3(1.05, 1.2, 0) if count("ram") else Vector3(1.4, 0.66, 0)
		var c := _spot(hull, at + Vector3(0, lift + i * 0.7, 0))
		Shapes.put(c, Shapes.ball(0.6), iron)
		Shapes.put(c, Shapes.rod(0.63, 0.63, 0.14, 10), Shapes.paint(Color("e8cf94"), 0.03), Vector3.ZERO, Vector3(0, 0, PI / 2))
		Shapes.put(c, Shapes.box(Vector3(0.14, 0.04, 0.2), 0.01), Shapes.paint(Color("dfe6ea"), 0.0), Vector3(0.17, 0.54, -0.14), Vector3(0, 0, -0.35))
	for i in count("mirror"):  # hand mirrors held out at both sides
		for z in [-1.0, 1.0]:
			var m := _spot(turret, Vector3(-0.25 - i * 0.55, 1.35, z * 0.95))
			m.rotation = Vector3(z * 0.35, 0, 0.5)
			Shapes.put(m, Shapes.rod(0.08, 0.08, 0.7, 6), wood, Vector3(0, 0.25, 0))
			var face := Vector3(0, 0, -PI / 2)
			Shapes.put(m, Shapes.rod(0.5, 0.5, 0.14, 8), Shapes.paint(Color("d9a441")), Vector3(0, 0.98, 0), face)
			Shapes.put(m, Shapes.rod(0.38, 0.38, 0.2, 8), Shapes.paint(Color("bfe6f2"), 0.0, 0.8), Vector3(0, 0.98, 0), face)
			Shapes.put(m, Shapes.box(Vector3(0.24, 0.5, 0.09), 0.01), Shapes.paint(Color.WHITE, 0.0, 1.0), Vector3(0, 0.98, 0), Vector3(0.6, 0, 0))
	if count("panic"):  # the big red button
		var b := _spot(hull, Vector3(0.55, 1.15 + lift, 0.62))
		Shapes.put(b, Shapes.box(Vector3(0.95, 0.24, 0.95), 0.05), yellow)
		for k in 3:
			Shapes.put(b, Shapes.box(Vector3(0.14, 0.26, 0.97), 0.02), Shapes.paint(Color("3b3f46"), 0.0), Vector3(-0.32 + k * 0.32, 0.005, 0))
		_button = Shapes.put(b, Shapes.rod(0.36, 0.28, 0.3, 8), red, Vector3(0, 0.26, 0))
		_alarm = _spot(b, Vector3(0, 0.6, 0))
		for k in 5:
			var a := (k - 2) * 0.65
			Shapes.put(_alarm, Shapes.box(Vector3(0.12, 0.42, 0.1), 0.02), Shapes.paint(Color("ffe36a"), 0.03, 1.5), Vector3(sin(a) * 0.62, cos(a) * 0.62, 0), Vector3(0, 0, -a), false)
	for i in count("popper"):  # two party cones, mouths up
		for z in [-1.0, 1.0]:
			var c := _spot(hull, Vector3(-0.75 - i * 0.4, 1.2 + lift, z * 0.85))
			c.rotation = Vector3(z * 0.6, 0, 0.45)
			for k in 4:
				Shapes.put(c, Shapes.rod(0.06 + k * 0.1, 0.16 + k * 0.1, 0.27, 8), Shapes.paint(Color("38a9e0") if k % 2 else Color("f8cf3a"), 0.04), Vector3(0, k * 0.27, 0))
			Shapes.put(c, Shapes.ball(0.32, 0.6), Shapes.paint(Color("ee5f96"), 0.03), Vector3(0, 1.0, 0))
	if count("decoy"):  # a folded cardboard you, strapped to the back
		var d := _spot(hull, Vector3(-1.35, 1.35 + lift, 0))
		d.rotation = Vector3(0, -PI / 2, 0)
		var kraft := Shapes.card(Color("d6a570"), 0.05, 0.0, true) if Style.is_a("cardboard") else Shapes.paint(Color("d6a570"))
		Shapes.put(d, Shapes.cutout(TWIN, 0.1), kraft).scale = Vector3(0.75, 0.75, 1)
		Shapes.put(d, Shapes.box(Vector3(1.75, 0.16, 0.16), 0.02), Shapes.paint(Color("e8cf94"), 0.0), Vector3(0, -0.2, 0))
	if count("charge"):  # a wind-up key
		_key = _spot(hull, Vector3(-1.2, 0.85 + lift, -0.45))
		Shapes.put(_key, Shapes.rod(0.1, 0.1, 0.6, 6), steel, Vector3(-0.2, 0, 0), Vector3(0, 0, PI / 2))
		for y in [-0.3, 0.3]:
			Shapes.put(_key, Shapes.rod(0.3, 0.3, 0.14, 8), steel, Vector3(-0.55, y, 0), Vector3(0, 0, PI / 2))
	_full = _spot(turret, Vector3(1.85, 1.5, 0))
	Shapes.put(_full, Shapes.star(8, 1.0, 0.42, 0.1), Shapes.paint(Color("ffe36a"), 0.05, 2.0), Vector3.ZERO, Vector3.ZERO, false)
	_full.visible = false

	_potato = _spot(self, Vector3(0, 4.6, 0))
	Shapes.put(_potato, Shapes.lathe([Vector2(0.0, -0.7), Vector2(0.62, -0.62), Vector2(0.85, -0.1), Vector2(0.6, 0.4), Vector2(0.26, 0.62), Vector2(0.26, 0.95), Vector2(0.0, 0.95)], 8), Shapes.paint(Style.colour("potion"), 0.08, 0.9), Vector3.ZERO, Vector3.ZERO, false)
	Shapes.put(_potato, Shapes.rod(0.32, 0.3, 0.3, 8), wood, Vector3(0, 1.0, 0), Vector3.ZERO, false)
	Shapes.put(_potato, Shapes.star(8, 0.55, 0.26, 0.1), Shapes.paint(Color("ff5a2c"), 0.05, 2.0), Vector3(0, 1.45, 0.1), Vector3.ZERO, false)
	_potato.visible = false
	_bugs = _spot(self, Vector3(0, 1.7, 0))
	for k in 5:
		var at := Vector3(cos(k * TAU / 5) * 1.5, sin(k * 2.4) * 0.7, sin(k * TAU / 5) * 1.5)
		var bug := Shapes.put(_bugs, Shapes.ball(0.24, 0.7), Shapes.paint(Color("8fe04a"), 0.05, 0.8), at, Vector3(0, -k * TAU / 5, 0), false)
		Shapes.put(bug, Shapes.ball(0.13), Shapes.paint(Color("3f7a24"), 0.03), Vector3(0, 0.02, 0.24), Vector3.ZERO, false)
	_bugs.visible = false
	_build_marks()


## A paper-cut tank and wizard seen from the front quarter, about 2 m wide. Also used for Cardboard Twins.
const TWIN: Array = [
	Vector2(-1.1, -0.9), Vector2(1.1, -0.9), Vector2(1.25, -0.6), Vector2(1.05, -0.2), Vector2(0.6, -0.1), Vector2(0.62, 0.55),
	Vector2(1.05, 0.62), Vector2(0.62, 0.86), Vector2(0.35, 1.5), Vector2(0.55, 2.0), Vector2(0.05, 1.8), Vector2(-0.45, 0.88),
	Vector2(-0.95, 0.68), Vector2(-0.5, 0.55), Vector2(-0.6, -0.1), Vector2(-1.05, -0.2), Vector2(-1.25, -0.6)]


func _owl(o: Node3D) -> void:
	var brown := Shapes.paint(Color("8a5a36"), 0.05)
	Shapes.put(o, Shapes.ball(0.42, 1.25), brown, Vector3(0, 0.5, 0))
	Shapes.put(o, Shapes.ball(0.3, 1.2), Shapes.paint(Color("e8cf94"), 0.0), Vector3(0.17, 0.42, 0))
	for z in [-0.19, 0.19]:
		Shapes.put(o, Shapes.rod(0.2, 0.2, 0.1, 8), Shapes.paint(Color.WHITE, 0.025, 0.6), Vector3(0.36, 0.76, z), Vector3(0, 0, -PI / 2 + 0.5))
		Shapes.put(o, Shapes.rod(0.09, 0.09, 0.13, 6), Shapes.paint(Color("26170f"), 0.0), Vector3(0.38, 0.78, z), Vector3(0, 0, -PI / 2 + 0.5))
		Shapes.put(o, Shapes.box(Vector3(0.12, 0.1, 0.36), 0.02), Shapes.paint(Color("4a2c17"), 0.0), Vector3(0.38, 0.95, z * 1.05), Vector3(signf(z) * 0.55, 0, 0))
		Shapes.put(o, Shapes.rod(0.14, 0.0, 0.32, 4), brown, Vector3(0.02, 1.1, z * 1.5))
	Shapes.put(o, Shapes.rod(0.1, 0.0, 0.24, 4), Shapes.paint(Color("ffa62c"), 0.02), Vector3(0.5, 0.62, 0), Vector3(0, 0, -PI / 2 - 0.5))


func _spot(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


## 2v2: -1 for no sides, 0 for Team Sun, 1 for Team Storm. The marks differ in shape as well as colour.
func set_team(side: int) -> void:
	if side != _side:
		_side = side
		_build_marks()


## 0 shown, 0.5 see-through for its own player, 1 gone. Works from the next pose().
func set_hidden(amount: float) -> void:
	gear.gone = amount


## Boss Fight: dressed as one of BossLooks.KINDS. Adds nothing to the body's size, and comes off again.
func set_boss(on: bool, kind := 0) -> void:
	var now := maxi(kind, 0) if on else -1
	if now == _boss_kind:
		return
	_boss_kind = now
	if hats.is_empty():
		return  # _ready() dresses it
	hull.position.y = 0.0
	turret.position.y = count("wheels") * 0.22
	if now < 0:
		boss.undress()
	else:
		boss.dress(self, now)


## Copies of everything the boss wears, placed where they are now, to throw about. Not what lies on the floor.
func boss_bits() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in boss.bits:
		if n.get_parent() != _floor and n.is_inside_tree():
			var copy: Node3D = n.duplicate()
			copy.transform = n.global_transform
			out.append(copy)
	return out


## Golden Hat: the wearer's own hats make way for the big one.
func set_golden(on: bool) -> void:
	if hats.is_empty() or on != hats[0].visible or boss.kind > 0:  # most bosses have hidden it already
		return
	hats[0].visible = not on
	if on and not _golden:
		_golden = Shapes.put(hats[0].get_parent(), Shapes.merge(golden_hat()), Shapes.merged_paint(0.07), Vector3(-0.03, 0.86, 0))
		var burst := Shapes.cutout(Shapes.circle(24, 2.3, 1.75), 0.04)
		_golden_mat = Shapes.put(self, burst, Shapes.paint(Color("ffd23f"), 0.0, 1.0), Vector3(0, 0.04, 0), Vector3(-PI / 2, 0, 0), false)
	if _golden:
		_golden.visible = on
		_golden_mat.visible = on


## About 2.4 m wide, standing on its brim. In coloured pieces for Shapes.merge(), because spells_view.gd lays the same one on the floor.
static func golden_hat() -> Array:
	var gold := Color("ffc21f")
	var pieces := [
		[Shapes.rod(1.25, 1.15, 0.14), Transform3D.IDENTITY, gold],
		[Shapes.hat(0.86, 2.2, 0.55), Transform3D(Basis.IDENTITY, Vector3(0, 0.04, 0)), gold],
		[Shapes.rod(0.9, 0.8, 0.24), Transform3D(Basis.IDENTITY, Vector3(0, 0.17, 0)), Color("c4202f")],
		[Shapes.ball(0.2), Transform3D(Basis.IDENTITY, Vector3(-0.55, 1.98, 0.27)), Color("fffdf6")],
	]
	for i in 5:  # stars all around, so one always faces the camera
		var a := i * TAU / 5
		pieces.append([Shapes.star(5, 0.34, 0.15, 0.08), Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.35), Vector3(sin(a) * 0.68, 0.72, cos(a) * 0.68)), Color("fffdf6")])
	return pieces


## Marks your own tank with turning paper arcs on the floor.
func set_mine(on: bool) -> void:
	if on != _mine:
		_mine = on
		_build_marks()


## Active house rules that show on a tank: Bumper Cars gives everybody a rubber ring.
func set_rules(rules: Array) -> void:
	if rules != _rules:
		_rules = rules.duplicate()
		_build_marks()


func _build_marks() -> void:
	if not is_node_ready() and not _potato:
		return  # _ready() builds them
	for n in [_floor, _team_flag, _bumper]:
		for old in n.get_children():
			if boss.bits.has(old):
				continue
			n.remove_child(old)
			old.queue_free()
	_mine_mark = null
	var flat := Vector3(-PI / 2, 0, 0)
	if _side >= 0:
		var c := Style.side(_side)
		var shape: Array = Shapes.circle(24, 2.15, 1.65) if _side == 0 else _cloud()
		Shapes.put(_floor, Shapes.cutout(shape, 0.05), Shapes.paint(Style.colour("mark"), 0.0, 0.6), Vector3(0, 0.05, 0), flat, false).scale = Vector3(1.09, 1.09, 1)
		Shapes.put(_floor, Shapes.cutout(shape, 0.05), Shapes.paint(c, 0.0, 1.0), Vector3(0, 0.08, 0), flat, false)
		var lift := count("wheels") * 0.22
		_team_flag.position = Vector3(-0.95, 0.9 + lift, -0.62)
		Shapes.put(_team_flag, Shapes.rod(0.06, 0.06, 2.9, 6), Shapes.paint(Color("9a6538"), 0.03), Vector3(0, 1.45, 0))
		var sign_mesh := Shapes.cutout(Shapes.circle(16, 0.62, 0.42), 0.1) if _side == 0 else Shapes.cutout([Vector2(0.1, 0.75), Vector2(-0.45, -0.1), Vector2(-0.05, -0.05), Vector2(-0.25, -0.75), Vector2(0.45, 0.15), Vector2(0.05, 0.12), Vector2(0.4, 0.75)], 0.1)
		Shapes.put(_team_flag, sign_mesh, Shapes.paint(c, 0.08, 1.0), Vector3(0, 3.1, 0), Vector3(-0.6, 0, 0))
	if _mine:
		_mine_mark = _spot(_floor, Vector3(0, 0.11, 0))
		var r := 2.4 if _side >= 0 else 1.95
		for k in 3:
			var arc := []
			for i in 9:
				arc.append(Vector2.from_angle(k * TAU / 3 + i * 0.17) * (r + 0.24))
			for i in range(8, -1, -1):
				arc.append(Vector2.from_angle(k * TAU / 3 + i * 0.17) * r)
			Shapes.put(_mine_mark, Shapes.cutout(arc, 0.05), Shapes.paint(Style.colour("mark"), 0.0, 1.0), Vector3.ZERO, flat, false)
	if Cards.at("bumper") >= 0 and _rules.has(Cards.at("bumper")):
		_bumper.position = Vector3(0, 0.62, 0)
		for k in 14:
			var a := k * TAU / 14
			var at := Vector3(cos(a) * 1.42, 0, sin(a) * 1.32)
			Shapes.put(_bumper, Shapes.box(Vector3(0.38, 0.44, 0.68), 0.12), Shapes.paint(Color("ff7f9c") if k % 2 else Color("fffdf6"), 0.05), at, Vector3(0, -a, 0))


func _cloud() -> Array:
	var out := []
	for i in 48:
		var a := i * TAU / 48
		out.append(Vector2.from_angle(a) * (1.65 + 0.42 * absf(sin(a * 3.0))))
	return out


func kick() -> void:
	_recoil = 1.0


func land() -> void:
	_squash = 1.0


## A squash of its own making, 0 to 1.
func bounce(much: float) -> void:
	_squash = maxf(_squash, much)


## Lurches along `way`, for a move of its own. Like hurt(), but it doesn't flash, and a hit always wins.
func rock(way: Vector3, much: float) -> void:
	if _hurt_t < 0.22 and (not _rocking or much <= _hurt):
		return
	_rocking = true
	_hurt = much
	_hurt_t = 0.0
	_hurt_way = way


## Flinches away from a hit that took `lost` health, and flashes white for a moment. `way` is the push, in arena directions.
func hurt(lost: float, way: Vector2) -> void:
	var hard := clampf(lost / 40.0, 0.25, 1.0)
	if _hurt_t < 0.22 and hard <= _hurt and not _rocking:
		return  # rapid fire doesn't make it flicker
	if _hurt_t >= 0.22 or _rocking:
		_flash(true)
	_rocking = false
	_hurt = hard
	_hurt_t = 0.0
	_hurt_way = Vector3(way.x, 0, way.y).normalized()


func _flash(on: bool) -> void:
	if on == _white:
		return
	_white = on
	for m: MeshInstance3D in tilt.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = Shapes.flash_paint() if on else null


func _pose_hurt(dt: float) -> void:
	tilt.rotation = Vector3(0, 0, tilt.rotation.z)
	tilt.position.x = 0.0
	tilt.position.z = 0.0
	_hurt_t += dt
	if _hurt_t > 0.07:
		_flash(false)
	if _hurt_t > 0.8:
		return
	var swing := _hurt * exp(-7.0 * _hurt_t)
	if _hurt_way != Vector3.ZERO:
		tilt.basis = Basis(Vector3.UP.cross(_hurt_way), 0.5 * swing * cos(_hurt_t * 20.0)) * tilt.basis
	var squeeze := _hurt * maxf(0.0, 1.0 - _hurt_t * 7.0)
	tilt.scale *= Vector3(1.0 + squeeze * 0.16, 1.0 - squeeze * 0.24, 1.0 + squeeze * 0.16)
	if _hurt_t < 0.12:
		tilt.position += Vector3(sin(_hurt_t * 160.0), 0, cos(_hurt_t * 130.0)) * 0.1 * _hurt
	if hats:  # the hat jumps
		hats[0].position.y = _hat_home + 0.9 * _hurt * sin(minf(1.0, _hurt_t / 0.3) * PI)


## The top one of several hats flies up and lands again.
func tip() -> void:
	if hats.size() < 2:
		return
	var top := hats[-1]
	var home := Vector3(-0.06, top.position.y if not _tipped else _tip_home, 0)
	_tip_home = home.y
	if _tipped:
		_tipped.kill()
	_tipped = create_tween()
	_tipped.tween_property(top, "position:y", home.y + 2.4, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tipped.parallel().tween_property(top, "rotation:y", TAU * 2.0, 0.6).from(0.0)
	_tipped.tween_property(top, "position:y", home.y, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## `p` is one tank from a snapshot, with x, y, h, q smoothed. `r` is its radius in arena units.
func pose(p: Dictionary, r: float, dt: float, time: float) -> void:
	var up: float = sin(clampf(p.air, 0.0, 1.0) * PI) * (6.5 if _rules.has(Cards.at("moon")) else 3.6) - kit.sub.sunk(p, dt)
	position = Shapes.at(p.x, p.y, up)
	scale = Vector3.ONE * (r / 20.0)
	hull.rotation.y = -p.h
	turret.rotation.y = -p.q
	_recoil = move_toward(_recoil, 0.0, dt * 6.0)
	_squash = move_toward(_squash, 0.0, dt * 5.0)
	turret.position.x = -cos(p.q) * _recoil * 0.25
	turret.position.z = -sin(p.q) * _recoil * 0.25
	var moved := position - last_pos
	last_pos = position
	var speed := Vector2(moved.x, moved.z).length() / maxf(dt, 0.001)
	if speed < 60.0:
		for w in wheels:
			w.rotation.z -= speed * dt / 0.4
	_floor.position.y = -up / maxf(scale.y, 0.01)
	if _mine_mark:
		_mine_mark.rotation.y = -time * 1.4
	_pose_extras(p, dt, time)
	set_golden(p.get("hat", false))
	if _golden and _golden.visible:
		_golden.rotation.z = 0.08 + sin(time * 3.0) * 0.06 + clampf(speed * 0.012, 0.0, 0.25)
		_golden_mat.position.y = 0.04 - up / maxf(scale.y, 0.01)
		_golden_mat.rotation.y = time * 0.8
	tilt.scale = Vector3(1.0 + _squash * 0.22, 1.0 - _squash * 0.32, 1.0 + _squash * 0.22)
	tilt.position.y = absf(sin(time * 17.0 + colour)) * 0.05 * clampf(speed / 10.0, 0.0, 1.0)
	hull.rotation.z = -0.35 * (p.air - 0.5) if p.air > 0.0 else 0.0
	for i in hats.size():
		hats[i].rotation.z = 0.08 + sin(time * 3.0 + colour * 2.0 - i * 0.7) * 0.06 + clampf(speed * 0.012, 0.0, 0.25)
		hats[i].rotation.x = cos(time * 2.3 + colour) * 0.05
	for s in spinners:
		s.rotation.y += dt * (3.0 + minf(speed, 20.0))
	for e in eyes:
		e.scale.y = 0.1 if fmod(time + colour * 1.7, 3.4) < 0.12 else 1.0
	for f in flames:
		f.visible = p.air > 0.0
		f.scale = Vector3.ONE * (0.8 + 0.4 * absf(sin(time * 50.0)))
	ward_ball.visible = p.ward
	ward_ball.scale = Vector3.ONE * (1.0 + 0.05 * sin(time * 40.0))
	ice_block.visible = p.ice or p.slow
	ice_block.scale = Vector3.ONE if p.ice else Vector3(1.05, 0.3, 1.05)
	ice_block.position.y = 1.3 if p.ice else 0.4
	_pose_parcel(p.get("parcel", false), dt, time)
	_pose_hurt(dt)
	gear.pose(p, r, dt, time)
	kit.pose(p, speed, dt, time)
	boss.pose(p, dt, time)


## Wrapped up by a boss: a box around the hull with only the hat sticking out. It rattles.
func _pose_parcel(on: bool, dt: float, time: float) -> void:
	if on and not _parcel:
		_parcel = Node3D.new()
		add_child(_parcel)
		var kraft := Shapes.card(Color("d9a566"), 0.06, 0.0, true)
		var tape := Shapes.paint(Color("ff5a5f"), 0.03)
		Shapes.put(_parcel, Shapes.box(Vector3(2.9, 2.1, 2.9), 0.08), kraft, Vector3(0, 1.05, 0))
		for i in 2:
			Shapes.put(_parcel, Shapes.box(Vector3(2.98, 2.18, 0.42) if i else Vector3(0.42, 2.18, 2.98), 0.04), tape, Vector3(0, 1.05, 0))
			Shapes.put(_parcel, Shapes.box(Vector3(1.5, 0.08, 0.5), 0.03), kraft, Vector3(0, 2.25, 1.6 if i else -1.6), Vector3(0.7 if i else -0.7, 0, 0))
	if not _parcel:
		return
	_parcel.visible = on
	if not on:
		_parcel.scale = Vector3.ONE * 1.5
		return
	_parcel.scale = _parcel.scale.lerp(Vector3.ONE, minf(1.0, dt * 14.0))
	_parcel.rotation = Vector3(sin(time * 31.0) * 0.05, 0.3, cos(time * 27.0) * 0.05) * (0.4 + 0.6 * absf(sin(time * 3.0)))


## Small moving parts. Newer snapshot fields are read with a default, so older ones still work.
func _pose_extras(p: Dictionary, dt: float, time: float) -> void:
	var beat := floorf(time * 12.0) / 12.0  # paper moves in visible steps
	for i in _owls.size():
		_owls[i].rotation.y = -p.q + p.h + sin(beat * 1.7 + i * 2.0) * 0.5
		_owls[i].position.y = 0.08 + maxf(0.0, sin(beat * 6.0 + i)) * 0.06
	if _key:
		_key.rotation.x += dt * (0.0 if p.get("charged", false) else 5.0)
	_full.visible = p.get("charged", false)
	if _full.visible:
		_full.scale = Vector3.ONE * (0.85 + 0.2 * sin(beat * 14.0))
		_full.rotation = Vector3(-0.8, 0, beat * 3.0)
	if _button:
		var scared: bool = count("plate") > 0 or p.get("hp", 1.0) < p.get("max", 1.0) * 0.5
		_button.position.y = 0.16 if scared else 0.26
		_alarm.visible = scared and fmod(beat, 0.4) < 0.25
	var hot: bool = p.get("potato", false)
	_held_potato = _held_potato + dt if hot else 0.0
	_potato.visible = hot
	if hot:
		var left: float = p.get("fuse", 5.0)
		var rate := lerpf(22.0, 6.0, clampf(left / 8.0, 0.0, 1.0))
		_potato.scale = Vector3.ONE * (1.0 + 0.16 * sin(time * rate)) * minf(1.0, _held_potato * 6.0)
		_potato.rotation = Vector3(-0.35, 0, sin(beat * 9.0) * 0.2)
	_bugs.visible = p.get("itch", false)
	if _bugs.visible:
		_bugs.rotation.y = time * 4.0
		tilt.rotation.z = sin(time * 45.0) * 0.06
	else:
		tilt.rotation.z = 0.0
