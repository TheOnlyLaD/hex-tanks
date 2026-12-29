class_name PartyView
extends Node3D
## How sim_party.gd looks: ropes between tied tanks, the picnic blanket, signs over famous tanks and debtors, and what flies from
## one tank to another. main.gd says every frame where the tanks are. The rest comes from the snapshot and its events.

const LINKS := 18                    ## Pieces in one rope.
const TWINE := Color("d9b26a")
const TWINE_DARK := Color("b98a45")
const GOLD := Color("ffd23f")
const HEART := Color("ff5470")
const FAR := 260.0                   ## How far one sees under Lights Out.
const OVER := 4.3                    ## How high over a tank its signs are.

var _rope := MultiMeshInstance3D.new()
var _blanket: MeshInstance3D
var _hearts: Array[MeshInstance3D] = []
var _signs := {}                     # colour slot -> {"famous": star, "owing": coin}
var _fins := {}                      # colour slot -> the shark that circles a tank in debt
var _flying: Array[Dictionary] = []  # {node, from, to: colour slot, t, time}
var _rings: Array[Dictionary] = []   # hugs: {node, c, reach, t}
var _spots := {}                     # colour slot -> where that tank was drawn last
var _laid := 0.0                     # how far the blanket is unfolded
var _where := Vector2.INF


func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Shapes.rod(0.17, 0.17, 1.0, 7)
	mm.instance_count = LINKS * Sim.MAX_PLAYERS
	mm.visible_instance_count = 0
	_rope.multimesh = mm
	_rope.material_override = Shapes.merged_paint(0.05)
	_rope.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 60, 120))
	add_child(_rope)
	var heart := _heart()
	for i in 5:
		_hearts.append(Shapes.put(self, heart, Shapes.paint(HEART, 0.05, 0.4), Vector3.ZERO, Vector3.ZERO, false))
		_hearts[i].hide()


func clear() -> void:
	for f in _flying + _rings:
		f.node.queue_free()
	_flying.clear()
	_rings.clear()
	_laid = 0.0
	_where = Vector2.INF
	pose([], false, false, PackedInt32Array(), Vector2.INF, 0.0, 0.0)


## `list` holds every tank there is: colour `c`, place `at`, how high it is in the air, whether I can see it, and whether it is
## famous, owes something or is a ghost. `dark` is where I am under Lights Out, else INF.
func pose(list: Array, tied: bool, wrap: bool, things: PackedInt32Array, dark: Vector2, dt: float, time: float) -> void:
	_spots.clear()
	for q in list:
		_spots[q.c] = Shapes.at(q.at.x, q.at.y, q.up)
	_pose_ropes(list.filter(func(q): return not q.ghost) if tied else [], wrap, dark, time)
	_pose_picnic(things, dark, dt, time)
	_pose_signs(list, time)
	_pose_flying(dt, time)


func _pose_ropes(list: Array, wrap: bool, dark: Vector2, time: float) -> void:
	var by := {}
	for q in list:
		by[q.c] = q
	var linear := not Shapes.merged_paint() is StandardMaterial3D
	var n := 0
	for pair in Sim.ropes(by.keys()):
		var a: Dictionary = by[pair[0]]
		var b: Dictionary = by[pair[1]]
		var way := Sim.along(a.at, b.at, wrap)
		var long := way.length()
		if long < 45.0:
			continue
		var dir := way / long
		var from: Vector2 = a.at + dir * 14.0
		way -= dir * 28.0
		var slack := clampf(1.0 - long / Sim.ROPE, 0.0, 1.0)
		var tight := clampf(long / Sim.ROPE - 1.0, 0.0, 0.5)
		var points: Array[Vector3] = []
		for i in LINKS + 1:
			var k := i / float(LINKS)
			var bow := 4.0 * k * (1.0 - k)
			var at := from + way * k + dir.orthogonal() * bow * (sin(k * 9.0 + pair[0]) * slack * 34.0 + sin(time * 45.0 + k * 20.0) * tight * 5.0)
			var high := lerpf(1.3 + a.up, 1.3 + b.up, k) - bow * minf(1.2, slack * 5.0)
			points.append(Shapes.at(at.x, at.y, maxf(0.16, high)))
		for i in LINKS:
			var near: Dictionary = a if i < LINKS / 2 else b
			if not near.seen:  # it doesn't show where a hidden tank is, only that there is one
				continue
			var step := points[i + 1] - points[i]
			var mid := (points[i] + points[i + 1]) / 2.0
			var here := Vector2(mid.x, mid.z) - Vector2(Shapes.at(0, 0).x, Shapes.at(0, 0).z)
			if wrap:
				var edge := Vector2(Sim.W, Sim.H) * Shapes.U
				var inside := Vector2(fposmod(here.x, edge.x), fposmod(here.y, edge.y))
				mid += Vector3(inside.x - here.x, 0, inside.y - here.y)
				here = inside
			if dark != Vector2.INF and (here / Shapes.U).distance_to(dark) > FAR:
				continue
			var knot := i % 4 == 2  # tied in the colour of the tank it belongs to
			var thick := (1.0 - tight * 0.7) * (1.45 if knot else 1.0)
			var c: Color = Shapes.COLOURS[near.c] if knot else TWINE if i % 2 else TWINE_DARK
			_rope.multimesh.set_instance_transform(n, Transform3D(Basis(Quaternion(Vector3.UP, step.normalized())) * Basis.from_scale(Vector3(thick, step.length() * 1.04, thick)), mid))
			_rope.multimesh.set_instance_color(n, c.srgb_to_linear() if linear else c)
			n += 1
	_rope.multimesh.visible_instance_count = n


# --- the picnic ---

func _pose_picnic(things: PackedInt32Array, dark: Vector2, dt: float, time: float) -> void:
	var at := Vector2.INF
	var on := false
	for i in range(0, things.size(), 3):
		if things[i + 2] >> 3 == Sim.Thing.PICNIC:
			at = Vector2(things[i], things[i + 1])
			on = things[i + 2] & 1 == 1
			break
	if at != Vector2.INF:
		if at != _where:
			_laid = 0.0
		_where = at
	_laid = move_toward(_laid, 1.0 if at != Vector2.INF else 0.0, dt * 3.5)
	var seen := _laid > 0.0 and _where != Vector2.INF and (dark == Vector2.INF or dark.distance_to(_where) < FAR)
	if seen and not _blanket:
		_blanket = Shapes.put(self, _cloth(), Shapes.merged_paint(0.04))
	if _blanket:
		_blanket.visible = seen
	for i in _hearts.size():
		var h := _hearts[i]
		h.visible = seen and on
		if h.visible:  # they rise off the blanket one after the other
			var k := fposmod(time * 0.55 + i / 5.0, 1.0)
			var spot := Vector2.from_angle(i * 2.4) * 56.0
			h.position = Shapes.at(_where.x + spot.x, _where.y + spot.y, 0.6 + k * 3.2)
			h.rotation = Vector3(-0.6, 0, sin(time * 3.0 + i) * 0.25)
			h.scale = Vector3.ONE * sin(k * PI) * 1.1
	if seen:
		_blanket.position = Shapes.at(_where.x, _where.y, 0.02)
		_blanket.scale = Vector3.ONE * maxf(0.01, ease(_laid, 0.35) * (1.0 + 0.015 * sin(time * 6.0) if on else 1.0))


## A round gingham cloth with a lace edge, and lunch in the middle. All of it is flat enough to drive over.
## Mostly white and pink: plain red on the floor means danger.
func _cloth() -> ArrayMesh:
	var flat := Basis(Vector3.RIGHT, -PI / 2)
	var r := Sim.BLANKET * Shapes.U
	var pieces := [[Shapes.cutout(Shapes.circle(32, r * 1.05, r * 0.98), 0.05), Transform3D(flat, Vector3(0, 0.02, 0)), Color("fffdf6")]]
	pieces.append([Shapes.cutout(Shapes.circle(32, r * 0.93), 0.03), Transform3D(flat, Vector3(0, 0.05, 0)), Color("f7a8a0")])
	pieces.append([Shapes.cutout(Shapes.circle(32, r * 0.88), 0.03), Transform3D(flat, Vector3(0, 0.07, 0)), Color("fffdf6")])
	var cell := r * 0.88 / 5.5
	for x in range(-5, 6):
		for y in range(-5, 6):
			var stripes := int(x % 2 != 0) + int(y % 2 != 0)
			if stripes and Vector2(absf(x) + 0.5, absf(y) + 0.5).length() * cell < r * 0.88:
				pieces.append([Shapes.box(Vector3(cell, 0.03, cell), 0.0), Transform3D(Basis.IDENTITY, Vector3(x * cell, 0.08, y * cell)), Color("f05a4e") if stripes == 2 else Color("fbc4bd")])
	var turned := Basis(Vector3.UP, 0.4)
	var basket := Vector3(-0.55, 0, -0.35)
	pieces.append([Shapes.box(Vector3(1.5, 0.42, 0.95), 0.08), Transform3D(turned, basket + Vector3(0, 0.3, 0)), Color("b97c46")])
	pieces.append([Shapes.box(Vector3(1.62, 0.12, 1.07), 0.04), Transform3D(turned, basket + Vector3(0, 0.54, 0)), Color("d99a5c")])
	pieces.append([Shapes.box(Vector3(0.18, 0.1, 1.2), 0.03), Transform3D(turned, basket + Vector3(0, 0.64, 0)), Color("8b5a34")])
	var plate := Vector3(0.95, 0, 0.55)
	pieces.append([Shapes.rod(0.62, 0.7, 0.1, 14), Transform3D(Basis.IDENTITY, plate + Vector3(0, 0.14, 0)), Color("fffdf6")])
	for layer in [[0.24, "e3b26f"], [0.36, "6fc24f"], [0.46, "e3b26f"]]:
		pieces.append([Shapes.box(Vector3(0.72, 0.12, 0.5), 0.03), Transform3D(Basis(Vector3.UP, -0.4), plate + Vector3(0, layer[0], 0)), Color(layer[1])])
	for i in 2:
		pieces.append([Shapes.ball(0.24), Transform3D(Basis.IDENTITY, Vector3(-0.35 + i * 0.5, 0.26, 1.15 + i * 0.12)), [Color("e0301e"), Color("7bdc4a")][i]])
	return Shapes.merge(pieces)


# --- signs over tanks ---

func _pose_signs(list: Array, time: float) -> void:
	var here := {}
	for q in list:
		here[q.c] = q
	for q in list:
		if not _signs.has(q.c) and (q.famous or q.owing):
			_signs[q.c] = {
				"famous": Shapes.put(self, _celebrity(), Shapes.merged_paint(0.05), Vector3.ZERO, Vector3.ZERO, false),
				"owing": Shapes.put(self, _coin(), Shapes.merged_paint(0.05), Vector3.ZERO, Vector3.ZERO, false)}
			_fins[q.c] = Shapes.put(self, _fin(), Shapes.merged_paint(0.05), Vector3.ZERO, Vector3.ZERO, false)
	for c in _signs:
		var q: Dictionary = here.get(c, {})
		var both: bool = q and q.famous and q.owing
		var fin: MeshInstance3D = _fins[c]
		fin.visible = not q.is_empty() and q.seen and q.owing
		if fin.visible:  # round and round, through the floor
			var turn: float = time * 4.2 + c
			fin.position = Vector3(_spots[c].x, 0.0, _spots[c].z) + Vector3(cos(turn), 0, sin(turn)) * 2.8
			fin.rotation = Vector3(0, -turn - PI / 2, sin(time * 9.0) * 0.08)
			fin.scale = Vector3.ONE * 1.35
		for what in _signs[c]:
			var sign_: MeshInstance3D = _signs[c][what]
			sign_.visible = not q.is_empty() and q.seen and q[what]
			if sign_.visible:
				var side := 0.0 if not both else -1.1 if what == "famous" else 1.1
				sign_.position = _spots[c] + Vector3(side, OVER + sin(time * 4.0 + c) * 0.15, 0)
				sign_.rotation = Vector3(-0.7, sin(time * 2.5 + c) * 0.7, sin(time * 3.0 + c) * 0.12 if what == "famous" else 0.0)
				if what == "famous":
					sign_.scale = Vector3.ONE * (1.0 + 0.14 * sin(time * 11.0))


## A star in sunglasses.
func _celebrity() -> ArrayMesh:
	var dark := Color("26170f")
	var pieces := [[Shapes.star(5, 1.0, 0.5, 0.3), Transform3D.IDENTITY, GOLD], [Shapes.box(Vector3(1.0, 0.1, 0.1), 0.02), Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0.2)), dark]]
	for x in [-0.27, 0.27]:
		pieces.append([Shapes.cutout([Vector2(-0.23, 0.13), Vector2(0.23, 0.13), Vector2(0.15, -0.15), Vector2(-0.15, -0.15)], 0.1), Transform3D(Basis.IDENTITY, Vector3(x, 0.1, 0.22)), dark])
		pieces.append([Shapes.box(Vector3(0.13, 0.05, 0.04), 0.0), Transform3D(Basis(Vector3.BACK, 0.7), Vector3(x - 0.06, 0.13, 0.29)), Color("fffdf6")])
	return Shapes.merge(pieces)


func _fin() -> ArrayMesh:
	return Shapes.merge([
		[Shapes.cutout([Vector2(-0.62, 0), Vector2(0.55, 0), Vector2(0.12, 0.4), Vector2(-0.16, 0.9), Vector2(-0.42, 1.24), Vector2(-0.52, 0.6)], 0.2), Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)).scaled_local(Vector3(1.0, 1.1, 1.0)), Color("7f9bb0")],
		[Shapes.rod(0.85, 0.85, 0.05, 14), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.45)), Vector3(0, 0.03, 0)), Color("d9f1fb")]])


func _coin() -> ArrayMesh:
	var stands := Basis(Vector3.RIGHT, PI / 2)
	return Shapes.merge([
		[Shapes.rod(0.7, 0.7, 0.2, 20), Transform3D(stands, Vector3.ZERO), Color("e8a51e")],
		[Shapes.rod(0.54, 0.54, 0.26, 20), Transform3D(stands, Vector3.ZERO), Color("ffd84a")],
		[Shapes.box(Vector3(0.16, 0.6, 0.32), 0.03), Transform3D.IDENTITY, Color("b8751a")]])


func _heart() -> ArrayMesh:
	return Shapes.cutout(range(24).map(func(i):
		var a: float = i * TAU / 24.0
		return Vector2(16.0 * pow(sin(a), 3.0), 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * 0.034), 0.2)


# --- what goes from one tank to another ---

func event(e: Array) -> void:
	var at := Shapes.at(e[2], e[3], 1.5)
	match e[1]:
		Sim.Ev.STEAL:
			_send(_card(e[5]), Shapes.merged_paint(0.05), at, e[4], 0.65)
		Sim.Ev.DEAL:
			_send(_heart(), Shapes.paint(HEART, 0.06, 0.4), at, e[4], 0.6)
			_send(_heart(), Shapes.paint(HEART.darkened(0.45), 0.06), _spots.get(e[4], at), e[5], 0.6)
		Sim.Ev.PAY:
			_send(_coin(), Shapes.merged_paint(0.05), at, e[4], 0.45)
		Sim.Ev.PAIN:
			_send(Shapes.star(6, 0.8, 0.38, 0.2), Shapes.paint(Color("9a86d8"), 0.06, 0.3), _spots.get(e[5], at), e[4], 0.25)
		Sim.Ev.HUG:
			var ring := Shapes.put(self, Shapes.ring(0.95, 1.0), Shapes.paint(Shapes.COLOURS[mini(e[4], 4)], 0.0, 0.7), at, Vector3.ZERO, false)
			_rings.append({"node": ring, "c": e[4], "reach": (e[5] + 26.0) * Shapes.U, "t": 0.0})


## An upgrade as a small card, in the colour of its kind.
func _card(i: int) -> ArrayMesh:
	var spell: bool = Cards.LIST[clampi(i, 0, Cards.LIST.size() - 1)].kind == "spell"
	return Shapes.merge([
		[Shapes.box(Vector3(1.5, 2.1, 0.12), 0.05), Transform3D.IDENTITY, Color("fff8ea")],
		[Shapes.box(Vector3(1.2, 0.95, 0.2), 0.03), Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 0)), Color("2f8fb3") if spell else Color("c98a3f")],
		[Shapes.box(Vector3(1.0, 0.14, 0.2), 0.02), Transform3D(Basis.IDENTITY, Vector3(0, -0.4, 0)), Color("4a2c17")],
		[Shapes.box(Vector3(0.7, 0.14, 0.2), 0.02), Transform3D(Basis.IDENTITY, Vector3(-0.15, -0.68, 0)), Color("4a2c17")]])


func _send(mesh: Mesh, paint: Material, from: Vector3, to: int, time: float) -> void:
	if _flying.size() > 24:
		return
	_flying.append({"node": Shapes.put(self, mesh, paint, from, Vector3.ZERO, false), "from": from, "to": to, "t": 0.0, "time": time})


func _pose_flying(dt: float, time: float) -> void:
	for f in _flying:
		f.t += dt / f.time
		var to: Vector3 = _spots.get(f.to, f.from) + Vector3(0, 2.0, 0)
		var k: float = ease(minf(f.t, 1.0), -1.6)
		f.node.position = f.from.lerp(to, k) + Vector3(0, sin(k * PI) * 3.2, 0)
		f.node.rotation = Vector3(-0.7, 0, sin(time * 14.0) * 0.35)
		f.node.scale = Vector3.ONE * (1.0 if f.t < 0.8 else maxf(0.05, (1.0 - f.t) * 5.0))
		if f.t >= 1.0:
			f.node.queue_free()
	_flying = _flying.filter(func(f): return f.t < 1.0)
	for r in _rings:
		r.t += dt / 0.35
		r.node.position = _spots.get(r.c, r.node.position) * Vector3(1, 0, 1) + Vector3(0, 0.3, 0)
		var wide: float = lerpf(r.reach, 1.2, ease(minf(r.t, 1.0), 2.0))
		r.node.scale = Vector3(wide, 1.0, wide)
		if r.t >= 1.0:
			r.node.queue_free()
	_rings = _rings.filter(func(r): return r.t < 1.0)
