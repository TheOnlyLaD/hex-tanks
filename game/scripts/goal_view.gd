class_name GoalView
extends Node3D
## Draws a map's own goal, see sim_goal.gd: the trophy and everyone's home, the ring with its flag, the gem on its way down, the glow of
## a bell. Whatever is gold and has an arrow over it is what to go for. How far everyone is stands over their tanks, in overlay.gd.

const GOLD := Color("ffc21f")
const CREAM := Color("fffdf6")
const PAINT_AT := 2.3        ## How high the coloured cap on a painted bumper is.
const PIE := 40              ## Steps in which the ring fills up.

const WORDS := {"trophy": "Grab it", "ring": "Drive in", "gems": "Grab it", "bells": "Shoot it", "paint": "Shoot it", "tour": "Drive here", "race": "Drive through", "pinata": "Shoot it"}  ## At the arrow.

var tips: Array[Dictionary] = []  ## what to write over the arrow, for Overlay: at, text
var _kind := ""
var _parts := {}             # name -> node
var _homes: Array[Node3D] = []
var _at := Vector2.INF       # where the thing was drawn last
var _hop := 0.0              # a small jump when it changes hands or place
var _owner := -2
var _slice := -1


## `news` is `goal` in the snapshot, `list` the tanks as they are drawn. `hidden` is true for what a player can't see in the dark.
func pose(news: Array, map: int, list: Array, me: int, count: bool, lava: float, hidden: Callable, dt: float, time: float) -> void:
	visible = not news.is_empty()
	tips.clear()
	if not visible:
		_kind = ""
		return
	var goal: Dictionary = Maps.LIST[map].win
	if _kind != goal.kind or not _parts:
		_build(goal, map)
	_hop = move_toward(_hop, 0.0, dt * 2.2)
	_parts.arrow.visible = false
	var by: int = news[2] - 1
	if by != _owner:
		if _owner > -2:
			_hop = 1.0
		_owner = by
	var at := Vector2(news[0], news[1])
	match _kind:
		"trophy": _pose_trophy(news, map, at, by, list, me, lava, hidden, dt, time)
		"ring": _pose_ring(news, goal, by, time)
		"gems": _pose_gem(news, at, hidden, dt, time)
		"bells": _pose_bell(news, map, dt, time)
		"paint": _pose_paint(news, goal, map, me, time)
		"tour", "race": _pose_way(news, goal, me, lava, time)
		"pinata":
			_parts.arrow.visible = not popped(news)
			_parts.spot.visible = not popped(news)
			_parts.arrow.position = _parts.spot.position + Vector3.UP * 5.6
	var arrow: Node3D = _parts.arrow
	var tip := arrow.position
	arrow.position.y += absf(sin(time * 4.0)) * 0.6
	if arrow.visible:
		tips.append({"at": tip + Vector3(0, 3.0, 0), "text": "Bring it here" if _kind == "trophy" and by >= 0 else WORDS[_kind]})
	arrow.scale = Vector3.ONE * (1.35 + 0.15 * sin(time * 8.0) if count else 1.0)


## Everything again in the look of another theme.
func restyle() -> void:
	_kind = ""


func _build(goal: Dictionary, map: int) -> void:
	for n in get_children():
		n.queue_free()
	_parts.clear()
	_homes.clear()
	_kind = goal.kind
	_owner = -2
	_slice = -1
	_at = Vector2.INF
	_parts.arrow = _put_arrow()
	match _kind:
		"trophy":
			_parts.cup = Shapes.put(self, Shapes.merge(trophy()), Shapes.merged_paint(0.07))
			_parts.spot = _put_spot(34.0)
			for i in 4:
				_homes.append(_put_home())
		"ring":
			var r: float = goal.r * Shapes.U
			var at := Shapes.at(goal.at.x, goal.at.y)
			_parts.edge = Shapes.put(self, Shapes.ring(r - 0.32, r), Shapes.paint(GOLD, 0.04, 0.8), at + Vector3.UP * 0.06, Vector3.ZERO, false)
			_parts.fill = Shapes.put(self, null, null, at + Vector3.UP * 0.05, Vector3(-PI / 2, 0, 0), false)
			_parts.floor = Shapes.put(self, Shapes.cutout(Shapes.circle(PIE, r - 0.2), 0.02), Shapes.glass(CREAM, 0.28), at + Vector3.UP * 0.035, Vector3(-PI / 2, 0, 0), false)
			_parts.pole = Shapes.put(self, Shapes.merge([[Shapes.rod(0.1, 0.08, 4.2, 10), Transform3D(Basis.IDENTITY, Vector3(0, 2.1, 0)), CREAM], [Shapes.ball(0.22), Transform3D(Basis.IDENTITY, Vector3(0, 4.3, 0)), GOLD]]), Shapes.merged_paint(0.05), at)
			_parts.flag = Shapes.put(self, Shapes.cutout([Vector2(0, 0.75), Vector2(2.2, 0.5), Vector2(1.7, 0.0), Vector2(2.2, -0.5), Vector2(0, -0.75)], 0.08), Shapes.paint(CREAM, 0.06), at + Vector3(0.1, 3.3, 0))
		"gems":
			_parts.gem = Shapes.put(self, Shapes.merge(gem()), Shapes.merged_paint(0.07))
			_parts.spot = _put_spot(30.0)
		"bells":
			_parts.spot = _put_spot(Maps.spec(map, goal.bells[0]).bell + 26.0)
			_parts.glow = Shapes.put(self, Shapes.cutout(Shapes.circle(24, 2.7, 1.9), 0.03), Shapes.paint(GOLD, 0.0, 1.2), Vector3.ZERO, Vector3(-PI / 2, 0, 0), false)
			_parts.halo = Shapes.put(self, Shapes.ball(2.1), Shapes.glass(Color("ffe36a"), 0.34, 1.2), Vector3.ZERO, Vector3.ZERO, false)
		"paint":
			for i: int in goal.bumpers:
				var w := Maps.every_solid(map)[i] as Maps.Solid
				var r := w.r * Shapes.U
				var at := Shapes.at(w.a.x, w.a.y)
				_homes.append(Shapes.put(self, Shapes.cutout(Shapes.circle(32, r + 0.95), 0.03), null, at + Vector3.UP * 0.05, Vector3(-PI / 2, 0, 0), false))
				_homes.append(Shapes.put(self, Shapes.rod(r * 0.8, r * 0.7, 0.22, 24), null, at + Vector3.UP * PAINT_AT))
		"tour", "race":
			for i in goal.spots.size():
				_homes.append(_put_star() if _kind == "tour" else _put_gate(goal.spots, i))
		"pinata":
			var at := Maps.every_solid(map)[goal.piece].middle() as Vector2
			_parts.spot = _put_spot(66.0)
			_parts.spot.position = Shapes.at(at.x, at.y, 0.07)


## A cup with two handles and a star, standing on its foot. In coloured pieces for Shapes.merge().
static func trophy() -> Array:
	var cup := Shapes.lathe([Vector2(0.0, 0.0), Vector2(0.78, 0.0), Vector2(0.78, 0.28), Vector2(0.3, 0.42), Vector2(0.2, 0.95), Vector2(0.62, 1.25), Vector2(0.95, 1.7), Vector2(1.05, 2.5), Vector2(0.9, 2.5), Vector2(0.75, 1.75), Vector2(0.0, 1.35)], 18)
	var pieces := [[cup, Transform3D.IDENTITY, GOLD], [Shapes.rod(0.86, 0.86, 0.3), Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0)), Color("c4202f")]]
	for s: float in [-1.0, 1.0]:
		pieces.append([Shapes.ring(0.36, 0.56), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(s * 1.12, 1.95, 0)), GOLD])
		pieces.append([Shapes.star(5, 0.5, 0.22, 0.12), Transform3D(Basis(Vector3.RIGHT, 0.2 * s) , Vector3(0, 1.98, s * 1.0)), CREAM])
	return pieces


static func gem() -> Array:
	return [[Shapes.rod(0.0, 1.35, 1.7, 6), Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0)), Color("e8860c")],
		[Shapes.rod(1.4, 1.4, 0.14, 6), Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), Color("ffe58a")],
		[Shapes.rod(1.35, 0.8, 0.6, 6), Transform3D(Basis.IDENTITY, Vector3(0, 0.65, 0)), GOLD]]


func _put_arrow() -> Node3D:
	var points := [Vector2(0, 0), Vector2(1.15, 1.25), Vector2(0.5, 1.25), Vector2(0.5, 2.4), Vector2(-0.5, 2.4), Vector2(-0.5, 1.25), Vector2(-1.15, 1.25)]
	return Shapes.put(self, Shapes.cutout(points, 0.16), Shapes.paint(GOLD, 0.1, 0.9), Vector3.ZERO, Vector3(-0.75, 0, 0), false)


## A golden ring on the floor under it.
func _put_spot(r: float) -> Node3D:
	return Shapes.put(self, Shapes.ring(r * Shapes.U - 0.22, r * Shapes.U), Shapes.paint(GOLD, 0.0, 1.0), Vector3.ZERO, Vector3.ZERO, false)


## Where a trophy has to go: a ring in its player's colour with an empty place shaped like the cup.
func _put_home() -> Node3D:
	var out := Node3D.new()
	add_child(out)
	var r := SimGoal.GOAL_HOME * Shapes.U
	var ring := Shapes.put(out, Shapes.ring(r - 0.3, r), null, Vector3(0, 0.06, 0), Vector3.ZERO, false)
	ring.name = "Ring"
	var disc := Shapes.put(out, Shapes.cutout(Shapes.circle(32, r - 0.2), 0.02), null, Vector3(0, 0.035, 0), Vector3(-PI / 2, 0, 0), false)
	disc.name = "Disc"
	var cup := []
	for s: float in [1.0, -1.0]:
		var side := [Vector2(0.75, -1.3), Vector2(0.75, -1.0), Vector2(0.2, -0.8), Vector2(0.2, -0.3), Vector2(0.8, 0.1), Vector2(1.35, 0.35), Vector2(1.35, 0.95), Vector2(1.0, 0.95), Vector2(1.0, 1.25)]
		if s < 0.0:
			side.reverse()
		cup.append_array(side.map(func(v): return Vector2(v.x * s, v.y)))
	var shape := Shapes.put(out, Shapes.cutout(cup, 0.02), Shapes.paint(Color("3a2a20"), 0.0), Vector3(0, 0.06, 0), Vector3(-PI / 2, 0, 0), false)
	shape.name = "Cup"
	return out


func _pose_trophy(news: Array, map: int, at: Vector2, by: int, list: Array, me: int, lava: float, hidden: Callable, dt: float, time: float) -> void:
	var cup: Node3D = _parts.cup
	var arrow: Node3D = _parts.arrow
	var to := Shapes.at(at.x, at.y, 0.15 + 0.25 * absf(sin(time * 2.5)))
	var shows: bool = by >= 0 or not hidden.call(at)
	for q in list:
		if q.c == by and not q.has("double"):
			to = Shapes.at(q.x, q.y, 2.9 + q.get("air", 0.0) * 2.0)
			shows = shows and not hidden.call(Vector2(q.x, q.y))
	to.y += sin(_hop * PI) * 1.6
	var from := cup.position
	cup.position = to if from.distance_to(to) > 12.0 or by < 0 and _hop <= 0.0 or by >= 0 and _hop <= 0.5 else from.lerp(to, minf(1.0, dt * 14.0))
	cup.rotation = Vector3(0, time * 0.9, 0.12 * sin(time * 5.0) if by >= 0 else 0.0)
	cup.scale = Vector3.ONE * (0.8 if by >= 0 else 1.15)
	cup.visible = shows
	_parts.spot.visible = shows and by < 0
	_parts.spot.position = Shapes.at(at.x, at.y, 0.07)
	var starts := Maps.corners(map)
	var home := Vector2.INF
	for i in _homes.size():
		var n := _homes[i]
		n.visible = i < news[6].size()
		if not n.visible:
			continue
		var c: int = news[6][i][0]
		var spot := SimGoal.goal_dry(starts[news[6][i][2]], lava)
		n.position = Shapes.at(spot.x, spot.y)
		var colour := Style.team(c)
		n.get_node("Ring").material_override = Shapes.paint(colour, 0.03, 0.7)
		n.get_node("Disc").material_override = Shapes.glass(colour, 0.35)
		n.get_node("Cup").visible = by != c
		n.scale = Vector3.ONE * (1.0 + 0.1 * sin(time * 9.0) if c == by else 1.0)
		if c == by:
			home = spot
	arrow.visible = shows and by < 0 or by == me and by >= 0  # for whoever carries it, over their home instead
	var over := home if by >= 0 and home != Vector2.INF else at
	arrow.position = Shapes.at(over.x, over.y, 3.6 if by < 0 else 1.2)


func _pose_ring(news: Array, goal: Dictionary, by: int, time: float) -> void:
	var colour := Style.team(by) if by >= 0 else CREAM
	var fought: bool = news[5] > 0
	_parts.edge.material_override = Shapes.paint(colour if by >= 0 else GOLD, 0.04, 1.4 if fought and fmod(time, 0.3) < 0.15 else 0.7)
	_parts.flag.material_override = Shapes.paint(colour, 0.06, 0.3)
	_parts.flag.rotation = Vector3(0, 0.25 * sin(time * 3.0), 0.06 * sin(time * 4.3))
	_parts.flag.position.y = 3.3 - sin(_hop * PI) * 1.8
	var part := 0
	for q in news[6]:
		if q[0] == by:
			part = roundi(q[1] / 200.0 * PIE)
	_parts.fill.visible = by >= 0 and part > 0
	if _parts.fill.visible:
		if part != _slice:
			_slice = part
			_parts.fill.mesh = _pie(part, goal.r * Shapes.U - 0.3)
		_parts.fill.material_override = Shapes.glass(colour, 0.6, 0.4)
	_parts.arrow.visible = by < 0
	_parts.arrow.position = Shapes.at(goal.at.x, goal.at.y, 5.0)


## A slice of a cake, from the top and clockwise.
static func _pie(part: int, r: float) -> ArrayMesh:
	var out := [] if part >= PIE else [Vector2.ZERO]
	for i in (PIE if part >= PIE else part + 1):
		out.append(Vector2.from_angle(PI / 2.0 - i * TAU / PIE) * r)
	return Shapes.cutout(out, 0.02)


func _pose_gem(news: Array, at: Vector2, hidden: Callable, dt: float, time: float) -> void:
	if _at.distance_to(at) > 1.0:
		_at = at
		_hop = 1.0 if news[4] else 0.0
	if not news[4]:
		_hop = 0.0
	var gem_node: Node3D = _parts.gem
	gem_node.position = Shapes.at(at.x, at.y, 1.7 + 0.25 * sin(time * 3.0) + 20.0 * _hop * _hop)
	gem_node.basis = Basis(Vector3.RIGHT, -0.75) * Basis(Vector3.UP, time * 2.0)  # leans back, to show the shape of a cut stone from above
	var shows: bool = not hidden.call(at)
	gem_node.visible = shows
	_parts.spot.visible = shows
	_parts.spot.position = Shapes.at(at.x, at.y, 0.07)
	_parts.spot.scale = Vector3.ONE * (1.0 + _hop * 1.6)
	_parts.arrow.visible = shows and _hop < 0.3
	_parts.arrow.position = Shapes.at(at.x, at.y, 3.8)


func _pose_bell(news: Array, map: int, _dt: float, time: float) -> void:
	var at: Vector2 = Maps.spec(map, news[3]).at
	if _at != at:
		if _at != Vector2.INF:
			_hop = 1.0
		_at = at
	_parts.spot.position = Shapes.at(at.x, at.y, 0.07)
	_parts.glow.position = Shapes.at(at.x, at.y, 0.06)
	_parts.glow.rotation.y = time * 0.8
	_parts.glow.scale = Vector3.ONE * (1.0 + 0.12 * sin(time * 6.0) + sin(_hop * PI) * 0.6)
	_parts.halo.position = Shapes.at(at.x, at.y, 1.9)
	_parts.halo.scale = Vector3.ONE * (1.0 + 0.06 * sin(time * 6.0) + sin(_hop * PI) * 0.4)
	_parts.arrow.visible = true
	_parts.arrow.position = Shapes.at(at.x, at.y, 4.4)


func _pose_paint(news: Array, goal: Dictionary, map: int, me: int, time: float) -> void:
	for i in goal.bumpers.size():
		var c := -1
		for q in news[6]:
			if q[3] >> i & 1:
				c = q[0]
		var pad := _homes[i * 2] as MeshInstance3D
		var cap := _homes[i * 2 + 1] as MeshInstance3D
		pad.material_override = Shapes.paint(Style.team(c), 0.0, 0.6) if c >= 0 else Shapes.glass(CREAM, 0.35)
		cap.visible = c >= 0
		if c >= 0:
			cap.material_override = Shapes.paint(Style.team(c), 0.07, 0.4)
	if news[6].all(func(q): return q[3] == 0 or me >= 0 and q[0] != me):  # until I have one: that is what to shoot
		var w := Maps.every_solid(map)[goal.bumpers[int(time / 1.6) * 3 % goal.bumpers.size()]] as Maps.Solid
		_parts.arrow.visible = true
		_parts.arrow.position = Shapes.at(w.a.x, w.a.y, 3.4)


## The stars of a tour, or the gates of a race. Mine are gold and jump, the rest are pale. Who only watches sees them all in gold.
func _pose_way(news: Array, goal: Dictionary, me: int, lava: float, time: float) -> void:
	var left := 255 if _kind == "tour" else 0
	var close := INF
	for q in news[6]:
		if q[0] == me:
			left = q[3]
	for i in goal.spots.size():
		var on := bool(left >> i & 1)
		var at := SimGoal.goal_dry(goal.spots[i], lava)
		var n := _homes[i]
		n.position = Shapes.at(at.x, at.y)
		var paint := Shapes.paint(GOLD if on else Color("a99f90"), 0.05, 0.9 if on else 0.0)
		for part in n.get_children():
			if part is MeshInstance3D and part.name != "Pole":
				part.material_override = paint
		if _kind == "tour":
			var star: Node3D = n.get_node("Star")
			star.visible = on
			star.position.y = 1.7 + 0.3 * sin(time * 3.0 + i)
			star.rotation.y = 0.5 * sin(time * 2.0 + i)
		elif on:
			_parts.arrow.visible = true
			_parts.arrow.position = Shapes.at(at.x, at.y, 5.6)
			close = 0.0
	if _kind == "tour" and left:
		var i: int = int(time / 1.6) % goal.spots.size()
		while not left >> i & 1:
			i = (i + 1) % goal.spots.size()
		var at := SimGoal.goal_dry(goal.spots[i], lava)
		_parts.arrow.visible = true
		_parts.arrow.position = Shapes.at(at.x, at.y, 3.6)


func _put_star() -> Node3D:
	var out := Node3D.new()
	add_child(out)
	var r := SimGoal.STAMP * Shapes.U + 0.6
	Shapes.put(out, Shapes.ring(r - 0.28, r), null, Vector3(0, 0.07, 0), Vector3.ZERO, false)
	Shapes.put(out, Shapes.star(5, 1.35, 0.6, 0.35), null, Vector3(0, 1.7, 0)).name = "Star"
	return out


## Two posts with a banner between them, across the way to go, and arrows on the floor that say which way that is.
func _put_gate(spots: Array, i: int) -> Node3D:
	var out := Node3D.new()
	add_child(out)
	var to: Vector2 = spots[(i + 1) % spots.size()] - spots[i]
	var from: Vector2 = spots[i] - spots[(i + spots.size() - 1) % spots.size()]
	var r := SimGoal.GATE * Shapes.U
	var way := (from.normalized() + to.normalized()).normalized()  # half way through the bend, so that none is seen from its edge
	var side := Vector3(-way.y, 0, way.x) * r * 0.82
	for s: float in [-1.0, 1.0]:
		var pole := Shapes.put(out, Shapes.merge([[Shapes.rod(0.2, 0.16, 3.6, 10), Transform3D(Basis.IDENTITY, Vector3(0, 1.8, 0)), CREAM], [Shapes.ball(0.34), Transform3D(Basis.IDENTITY, Vector3(0, 3.7, 0)), Color("c4202f")]]), Shapes.merged_paint(0.05), side * s)
		pole.name = "Pole" if s < 0.0 else "Pole2"
	var points := [Vector2(-0.9, -1.0), Vector2(0.0, -1.0), Vector2(0.9, 0.0), Vector2(0.0, 1.0), Vector2(-0.9, 1.0), Vector2(0.0, 0.0)]
	for k in 2:  # on the floor, toward the next one
		var ahead := to.normalized() * (0.2 + k * 1.5)
		Shapes.put(out, Shapes.cutout(points, 0.03), null, Vector3(ahead.x, 0.07, ahead.y), Vector3(-PI / 2, -to.angle(), 0), false)
	Shapes.put(out, Shapes.box(Vector3(side.length() * 2.0, 0.7, 0.14)), null, Vector3(0, 3.1, 0), Vector3(0, -way.angle() + PI / 2, 0), false)
	return out


## Whether somebody has done all of a goal, from the snapshot.
static func popped(news: Array) -> bool:
	return not news.is_empty() and news[6].any(func(g): return g[1] >= 200)


## A paper donkey in coloured stripes, as wide as the piece of the map it stands for.
static func pinata(parent: Node3D, at: Vector3, size: Vector2) -> Node3D:
	var colours := [Color("ee5f96"), Color("ffc21f"), Color("38a9e0"), Color("6fcf4a"), Color("ff7a2c")]
	var pieces := []
	var wide := size.x * 0.92
	var deep := size.y * 0.62
	for i in 7:  # the body, in stripes that show from above
		pieces.append([Shapes.box(Vector3(wide / 7.0, 1.75 + 0.1 * (i % 2), deep + 0.14 * (i % 2)), 0.05), Transform3D(Basis.IDENTITY, Vector3((i - 3) * wide / 7.0, 1.95, 0)), colours[i % 5]])
	for x: float in [-0.36, 0.28]:
		for z: float in [-0.32, 0.32]:
			pieces.append([Shapes.box(Vector3(0.55, 1.1, 0.55), 0.05), Transform3D(Basis.IDENTITY, Vector3(x * wide, 0.55, z * size.y)), colours[int(x > 0.0) + int(z > 0.0) * 2]])
	for i in 4:  # neck and head
		pieces.append([Shapes.box(Vector3(0.85, 0.4, 0.95), 0.05), Transform3D(Basis.IDENTITY, Vector3(wide * 0.36 + i * 0.08, 2.95 + i * 0.36, 0)), colours[(i + 2) % 5]])
	pieces.append([Shapes.box(Vector3(1.5, 0.75, 0.9), 0.05), Transform3D(Basis.IDENTITY, Vector3(wide * 0.36 + 0.75, 3.95, 0)), colours[0]])
	for z: float in [-0.3, 0.3]:
		pieces.append([Shapes.box(Vector3(0.24, 0.85, 0.24), 0.05), Transform3D(Basis(Vector3.BACK, 0.2), Vector3(wide * 0.36 + 0.1, 4.7, z)), colours[1]])
		pieces.append([Shapes.ball(0.13), Transform3D(Basis.IDENTITY, Vector3(wide * 0.36 + 0.85, 4.15, z * 1.6)), Color("26170f")])
	pieces.append([Shapes.box(Vector3(0.22, 1.1, 0.22), 0.05), Transform3D(Basis(Vector3.BACK, -0.5), Vector3(-wide * 0.55, 2.2, 0)), colours[4]])
	return Shapes.put(parent, Shapes.merge(pieces), Shapes.merged_paint(0.06), at)
