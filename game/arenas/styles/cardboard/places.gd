extends RefCounted
## Borders, walls and props for the maps that aren't on the craft table: toy railway, outer space, haunted house, fairground.
## Walls keep the exact size they are given. Props stand on y = 0 of their own node, and are named in the themes in arena.gd.

const FLAT := Vector3(0, 0, PI / 2)

var st: ArenaStyle


func _init(style: ArenaStyle) -> void:
	st = style


func _put(n: Node3D, mesh: Mesh, c: Color, at := Vector3.ZERO, turn := Vector3.ZERO, shadow := true, bare := false) -> MeshInstance3D:
	return Shapes.put(n, mesh, st.mat(c, bare), at, turn, shadow)


func _pick(list: Array) -> Color:
	return list[st.rng.randi() % list.size()]


# --- the border ---

func border(place: String, at: Vector3, along: Vector3, length: float, turn: Vector3) -> void:
	var step: float = {"rail": 4.0, "space": 6.4, "haunt": 2.0, "fair": 2.0}[place]
	var n := roundi(length / step)
	step = length / n
	for i in n:
		var here := at + along * ((i + 0.5) * step - length / 2.0)
		if place == "rail" and _train_way(here, along, step):
			continue
		match place:
			"rail":  # toy bricks
				var c: Color = [Color("c98d7c"), Color("d8c48a"), Color("8fae9a"), Color("93a7c0")][i % 4]
				_put(st.root, Shapes.box(Vector3(step - 0.08, 0.55, 1.2), 0.06), c, here + Vector3(0, 0.24, 0), turn)
				for k in [-1, 1]:
					_put(st.root, Shapes.rod(0.34, 0.34, 0.2, 8), c.lightened(0.12), here + along * k * step * 0.25 + Vector3(0, 0.6, 0), Vector3.ZERO, false)
			"space":  # riveted panels
				_put(st.root, Shapes.box(Vector3(step - 0.12, 0.5, 1.2), 0.08), Color("8f97a8") if i % 2 else Color("a5adbb"), here + Vector3(0, 0.22, 0), turn)
				for k in [-1, 1]:
					_put(st.root, Shapes.rod(0.16, 0.16, 0.1, 6), Color("5f6678"), here + along * k * step * 0.4 + Vector3(0, 0.5, 0), Vector3.ZERO, false)
			"haunt":  # crooked fence boards, lying flat
				var lean := st.rng.randf_range(-0.07, 0.07)
				_put(st.root, Shapes.box(Vector3(step - 0.18, 0.4 + 0.1 * st.rng.randi_range(0, 2), 1.2), 0.05), Color("5a474c").lightened(0.04 * st.rng.randi_range(0, 3)), here + Vector3(0, 0.2, 0), turn + Vector3(0, lean, 0))
			"fair":  # striped awning
				_put(st.root, Shapes.box(Vector3(step, 0.55, 1.2), 0.05), Color("f0e4cc") if i % 2 else Color("b85a62"), here + Vector3(0, 0.24, 0), turn)
	var corner := at + along * (length / 2.0 + 0.65)
	if absf(along.x) < 0.5:  # the long sides don't reach around the corners
		return
	for s in [-1, 1]:
		var here := corner if s > 0 else corner - along * (length + 1.3)
		match place:
			"rail":
				_put(st.root, Shapes.box(Vector3.ONE * 1.5, 0.12), Color("d8c48a"), here + Vector3(0, 0.6, 0))
			"space":
				_put(st.root, Shapes.rod(0.85, 0.7, 0.9, 8), Color("7d8496"), here + Vector3(0, 0.4, 0))
				_put(st.root, Shapes.ball(0.5), Color("d8cfa6"), here + Vector3(0, 1.0, 0))
			"haunt":
				_put(st.root, Shapes.rod(0.7, 0.75, 0.5, 8), Color("8d8580"), here + Vector3(0, 0.25, 0))
				_put(st.root, Shapes.rod(0.4, 0.36, 1.3, 7), Color("efe6d0"), here + Vector3(0, 1.1, 0))
				_put(st.root, Shapes.rod(0.2, 0.0, 0.6, 5), Color("ffc45a"), here + Vector3(0, 2.05, 0), Vector3.ZERO, false)
			"fair":
				_put(st.root, Shapes.rod(0.2, 0.2, 2.4, 6), Color("f0e4cc"), here + Vector3(0, 1.2, 0))
				_put(st.root, Shapes.cutout([Vector2(0, 0.5), Vector2(1.4, 0), Vector2(0, -0.5)], 0.05), Color("8fb5a4"), here + Vector3(0.1, 2.0, 0))


## Does a train come through the border here?
func _train_way(here: Vector3, along: Vector3, step: float) -> bool:
	for s in Maps.every_solid(st.map):
		var way: Vector2 = Maps.spec(st.map, s.i).get("ride", Vector2.ZERO)
		if s.train and absf(way.normalized().dot(Vector2(along.x, along.z).normalized())) < 0.5:
			var mid := Shapes.at(s.middle().x, s.middle().y)
			var wide := (s.rect.size.x if absf(way.x) < 0.5 else s.rect.size.y) * Shapes.U
			if absf((mid - here).dot(along.normalized())) < (wide + step) / 2.0 - 0.7:
				return true
	return false


# --- walls ---

func wall(place: String, node: Node3D, box: Vector3, at: Vector3) -> void:
	var top := at + Vector3(0, box.y, 0)
	var inner := box - Vector3(0.04, 0, 0.04)
	match place:
		"rail":  # big toy blocks, with a letter
			var c: Color = _pick([Color("c98d7c"), Color("8fae9a"), Color("93a7c0"), Color("c9a86c")])
			_put(node, Shapes.box(inner, 0.12), Color("e6d3ad"), at + Vector3(0, box.y / 2.0, 0))
			_put(node, Shapes.box(Vector3(box.x * 0.82, 0.05, box.z * 0.78), 0.02), c, top + Vector3(0, 0.01, 0), Vector3.ZERO, false)
			_put(node, Shapes.box(Vector3(box.x * 0.82, box.y * 0.7, 0.05), 0.02), c, at + Vector3(0, box.y * 0.5, box.z / 2.0), Vector3.ZERO, false)
			if not st.has("ice"):
				st.call("_write", node, "ABCDEFGHKMRSTWXYZ"[st.rng.randi() % 17], top + Vector3(0, 0.05, 0), box.x * 2.6, box.z * 0.72, Color("f7f1e2"))
		"space":  # moon rock with craters
			var c := Color("a39d97").lightened(0.04 * st.rng.randi_range(0, 2))
			_put(node, Shapes.box(inner, 0.3), c, at + Vector3(0, box.y / 2.0, 0))
			for i in 2 + int(box.x * box.z / 7.0):
				var r := 0.3 + 0.1 * st.rng.randi_range(0, 3)
				var spot := top + Vector3(st.rng.randf_range(-0.5, 0.5) * (box.x - r * 2.0 - 0.6), 0.0, st.rng.randf_range(-0.5, 0.5) * (box.z - r * 2.0 - 0.6))
				_put(node, Shapes.rod(r, r, 0.04, 9), c.lightened(0.16), spot, Vector3.ZERO, false)
				_put(node, Shapes.rod(r * 0.8, r * 0.8, 0.06, 9), c.darkened(0.22), spot, Vector3.ZERO, false)
			_put(node, Shapes.rod(0.4, 0.4, 0.05, 9), c.darkened(0.2), at + Vector3(box.x * 0.16, box.y * 0.5, box.z / 2.0), Vector3(PI / 2, 0, 0), false)
		"haunt":  # bookcases
			var wood := Color("8a6350")
			_put(node, Shapes.box(inner, 0.05), wood, at + Vector3(0, box.y / 2.0, 0))
			_put(node, Shapes.box(Vector3(box.x, 0.16, box.z), 0.04), wood.lightened(0.16), top + Vector3(0, -0.07, 0))
			for row in 2:
				var y := 0.18 + row * 0.85
				_put(node, Shapes.box(Vector3(box.x - 0.3, 0.74, 0.04), 0.01), wood.darkened(0.55), at + Vector3(0, y + 0.37, box.z / 2.0), Vector3.ZERO, false)
				var x := -box.x / 2.0 + 0.25
				while x < box.x / 2.0 - 0.4:
					var w := 0.2 + 0.08 * st.rng.randi_range(0, 2)  # only a few sizes, as each new one takes time to make
					var h := 0.5 + 0.1 * st.rng.randi_range(0, 2)
					_put(node, Shapes.box(Vector3(w - 0.03, h, 0.06), 0.01), _pick([Color("9a5a52"), Color("5f7f78"), Color("c2a15e"), Color("76628c")]), at + Vector3(x + w / 2.0, y + h / 2.0, box.z / 2.0 + 0.01), Vector3.ZERO, false)
					x += w
			for a in 4:  # a cobweb in one corner
				_put(node, Shapes.box(Vector3(0.95, 0.02, 0.04), 0.005), Color("e8e4dc"), top + Vector3(-box.x / 2.0 + 0.5, 0.03, -box.z / 2.0 + 0.5) , Vector3(0, a * PI / 4.0, 0), false)
		"fair":  # stalls under a striped roof
			_put(node, Shapes.box(inner, 0.05), Color("d9b27c"), at + Vector3(0, box.y / 2.0, 0))
			var n := maxi(2, roundi(box.x / 0.9))
			if n % 2 == 0:
				n += 1
			var stripe: Color = [Color("b85a62"), Color("5f8f86"), Color("7f6aa0")][st.map % 3]
			for i in n:
				var x := ((i + 0.5) / n - 0.5) * box.x
				var c := stripe if i % 2 == 0 else Color("f0e4cc")
				_put(node, Shapes.box(Vector3(box.x / n, 0.08, box.z), 0.01), c, top + Vector3(x, 0.02, 0), Vector3.ZERO, false)
				_put(node, Shapes.box(Vector3(box.x / n, 0.55, 0.06), 0.02), c, top + Vector3(x, -0.24, box.z / 2.0), Vector3.ZERO, false)


# --- props: toy railway ---

func blocks(n: Node3D) -> void:
	var c := [Color("c98d7c"), Color("d8c48a"), Color("8fae9a"), Color("93a7c0")]
	for i in 4:
		var at: Vector3 = [Vector3(-2.2, 1.3, 0), Vector3(1.0, 1.3, 0.6), Vector3(-0.7, 3.9, 0.2), Vector3(4.2, 1.3, -0.5)][i]
		_put(n, Shapes.box(Vector3.ONE * 2.6, 0.15), c[(i + st.map) % 4], at, Vector3(0, i * 0.4, 0))
		_put(n, Shapes.box(Vector3(1.8, 1.8, 0.06), 0.02), Color("f7f1e2"), at + Vector3(sin(i * 0.4), 0, cos(i * 0.4)) * 1.3, Vector3(0, i * 0.4, 0), false)


func tree(n: Node3D) -> void:
	for i in 3:
		var at := Vector3(i * 3.4 - 3.4, 0, sin(i * 2.3) * 1.4)
		var tall := 1.0 - 0.18 * (i % 2)
		_put(n, Shapes.rod(0.4, 0.35, 1.4, 6), Color("8a6350"), at + Vector3(0, 0.7, 0))
		for k in 3:
			_put(n, Shapes.rod((1.9 - k * 0.5) * tall, 0.1, 2.0 * tall, 7), Color("5f8a5e").lightened(0.07 * k), at + Vector3(0, (2.0 + k * 1.2) * tall, 0), Vector3(0, k * 0.5, 0))


func station(n: Node3D) -> void:
	_put(n, Shapes.box(Vector3(6.5, 3.0, 3.4), 0.08), Color("e6d3ad"), Vector3(0, 1.5, 0))
	for s in [-1, 1]:
		_put(n, Shapes.box(Vector3(7.4, 0.2, 2.5), 0.05), Color("a8574c"), Vector3(0, 3.6, s * 1.0), Vector3(s * 0.55, 0, 0))
	for i in 3:
		_put(n, Shapes.box(Vector3(1.1, 1.8 if i == 1 else 1.1, 0.1), 0.02), Color("6d5140") if i == 1 else Color("86a5ad"), Vector3(i * 2.0 - 2.0, 0.9 if i == 1 else 1.6, 1.7), Vector3.ZERO, false)
	_put(n, Shapes.rod(0.7, 0.7, 0.15, 12), Color("f7f1e2"), Vector3(0, 3.0, 2.0), Vector3(PI / 2, 0, 0), false)


## A spinning top.
func top(n: Node3D) -> void:
	n.rotation.z = 0.2
	_put(n, Shapes.lathe([Vector2(0, 0), Vector2(0.5, 0.5), Vector2(2.7, 1.8), Vector2(2.7, 2.2), Vector2(0.9, 3.2), Vector2(0.3, 3.4), Vector2(0.3, 5.0), Vector2(0, 5.0)], 12), Color("93a7c0"))
	_put(n, Shapes.rod(2.76, 2.76, 0.35, 12), Color("d8c48a"), Vector3(0, 2.0, 0))
	_put(n, Shapes.ball(0.55), Color("c98d7c"), Vector3(0, 5.0, 0))


# --- props: outer space ---

func rocket(n: Node3D) -> void:
	n.rotation.z = 0.12
	_put(n, Shapes.lathe([Vector2(0, 0.9), Vector2(1.1, 0.9), Vector2(1.6, 2.6), Vector2(1.5, 4.6), Vector2(0.8, 6.3), Vector2(0, 7.2)], 10), Color("e9e4d8"))
	_put(n, Shapes.rod(0.95, 0.0, 1.7, 10), Color("b85a62"), Vector3(0, 6.7, 0))
	_put(n, Shapes.rod(0.7, 0.7, 0.2, 10), Color("7fa6b5"), Vector3(0, 4.2, 1.45), Vector3(PI / 2, 0, 0), false)
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		_put(n, Shapes.cutout([Vector2(0.9, 2.8), Vector2(2.5, 0.9), Vector2(2.6, 0.0), Vector2(0.9, 1.1)], 0.25), Color("b85a62"), Vector3.ZERO, Vector3(0, a, 0))


func saturn(n: Node3D) -> void:
	var c := _pick([Color("c9a26b"), Color("8f7fc0"), Color("6fa79b")])
	_put(n, Shapes.ball(2.3), c, Vector3(0, 2.4, 0))
	_put(n, Shapes.lathe([Vector2(2.9, 0), Vector2(4.1, 0), Vector2(4.1, 0.12), Vector2(2.9, 0.12), Vector2(2.9, 0)], 20), c.lightened(0.35), Vector3(0, 2.4, 0), Vector3(0.35, 0, 0.3))


func star(n: Node3D) -> void:
	for i in 3:
		_put(n, Shapes.star(5, 1.9 - i * 0.4, 0.85 - i * 0.18, 0.3), Color("e8d48c"), Vector3(i * 3.2 - 3.0, 1.6 + 1.2 * (i % 2), -i * 0.6), Vector3(-0.35, 0, i * 0.4))
		_put(n, Shapes.rod(0.09, 0.09, 2.4, 5), Color("e9e4d8"), Vector3(i * 3.2 - 3.0, 0.6, -i * 0.6 - 0.3))


# --- props: haunted house ---

func pumpkin(n: Node3D) -> void:
	for i in 2:
		var at := Vector3(i * 4.2 - 2.0, 0, i * 0.8)
		var k := 1.0 - i * 0.3
		for a in 5:
			_put(n, Shapes.ball(1.5 * k), Color("b9703a"), at + Vector3(cos(a * TAU / 5.0) * 0.7 * k, 1.35 * k, sin(a * TAU / 5.0) * 0.7 * k))
		_put(n, Shapes.rod(0.3, 0.2, 0.9, 6), Color("6f8a52"), at + Vector3(0, 3.0 * k, 0), Vector3(0, 0, 0.3))
		for x in [-1, 1]:
			_put(n, Shapes.rod(0.4 * k, 0.4 * k, 0.1, 3), Color("ffe08a"), at + Vector3(x * 0.6 * k, 1.8 * k, 2.15 * k), Vector3(PI / 2, 0, 0), false)
		_put(n, Shapes.box(Vector3(1.5 * k, 0.3, 0.1), 0.03), Color("ffe08a"), at + Vector3(0, 1.0 * k, 2.2 * k), Vector3.ZERO, false)


func ghost(n: Node3D) -> void:
	var points := []
	for i in 9:
		points.append(Vector2(cos(PI - i * PI / 8.0) * 1.7, 3.4 + sin(PI - i * PI / 8.0) * 1.7))
	for i in 7:
		points.append(Vector2(1.7 - i * 3.4 / 6.0, 0.6 if i % 2 else 0.0))
	_put(n, Shapes.cutout(points, 0.2), Color("ece8e0"), Vector3(0, 0.3, 0), Vector3(-0.2, 0, 0.08))
	for x in [-1, 1]:
		_put(n, Shapes.rod(0.28, 0.28, 0.08, 8), Color("3b3336"), Vector3(x * 0.6, 3.9, -0.55), Vector3(PI / 2 - 0.2, 0, 0), false)
	_put(n, Shapes.rod(0.36, 0.36, 0.08, 8), Color("3b3336"), Vector3(0, 3.0, -0.37), Vector3(PI / 2 - 0.2, 0, 0), false)


func candle(n: Node3D) -> void:
	for i in 3:
		var tall: float = [3.6, 2.4, 1.6][i]
		var at := Vector3([0.0, 1.8, -1.6][i], 0, [0.0, 0.5, 0.7][i])
		_put(n, Shapes.rod(0.8, 0.75, tall, 8), Color("efe6d0"), at + Vector3(0, tall / 2.0, 0))
		_put(n, Shapes.rod(1.1, 1.0, 0.25, 8), Color("efe6d0"), at + Vector3(0, 0.12, 0))
		_put(n, Shapes.rod(0.4, 0.0, 1.1, 5), Color("ffb347"), at + Vector3(0, tall + 0.6, 0), Vector3.ZERO, false)


func grave(n: Node3D) -> void:
	for i in 2:
		var points := [Vector2(-1.3, 0), Vector2(1.3, 0)]
		for k in 7:
			points.append(Vector2(cos(k * PI / 6.0) * 1.3, 2.4 + sin(k * PI / 6.0) * 1.2))
		var at := Vector3(i * 3.8 - 1.9, 0, i * 0.7)
		_put(n, Shapes.cutout(points, 0.7), Color("8d8d90"), at, Vector3(-0.08, 0, 0.09 - i * 0.2))
		_put(n, Shapes.box(Vector3(1.2, 0.2, 0.1), 0.02), Color("5d5d63"), at + Vector3(0, 2.4, 0.2), Vector3(-0.08, 0, 0.09 - i * 0.2), false)
		_put(n, Shapes.box(Vector3(0.2, 1.1, 0.1), 0.02), Color("5d5d63"), at + Vector3(0, 2.2, 0.2), Vector3(-0.08, 0, 0.09 - i * 0.2), false)
		_put(n, Shapes.ball(1.5, 0.3), Color("5f7350"), at + Vector3(0, 0.1, 0.9))


# --- props: fairground ---

func balloons(n: Node3D) -> void:
	for i in 5:
		var at := Vector3(sin(i * 2.4) * 2.0, 4.0 + 0.9 * (i % 3), cos(i * 2.4) * 1.3)
		_put(n, Shapes.ball(1.05, 1.2), [Color("b85a62"), Color("8fb5a4"), Color("9a86c8"), Color("d9b56a"), Color("c98da6")][i], at)
		var down := at - Vector3(0, 0.8, 0)
		var string := _put(n, Shapes.rod(0.05, 0.05, down.length(), 4), Color("f0e4cc"), down / 2.0, Vector3.ZERO, false)
		string.quaternion = Quaternion(Vector3.UP, down.normalized())
	_put(n, Shapes.box(Vector3(1.3, 0.9, 1.3), 0.08), Color("5f8f86"), Vector3(0, 0.45, 0))


func popcorn(n: Node3D) -> void:
	for i in 5:
		_put(n, Shapes.box(Vector3(0.62, 3.2, 2.9), 0.03), Color("f0e4cc") if i % 2 else Color("b85a62"), Vector3((i - 2) * 0.62, 1.6, 0))
	for i in 12:
		_put(n, Shapes.ball(0.55), Color("f6ecc8") if i % 3 else Color("ecd48e"), Vector3(sin(i * 2.4) * 1.2, 3.4 + 0.35 * (i % 3), cos(i * 2.4) * 1.1))


func cone(n: Node3D) -> void:
	n.rotation.z = 0.0
	for i in 2:
		var at := Vector3(i * 4.0 - 2.0, 0, i * 0.6)
		_put(n, Shapes.rod(0.25, 1.3, 3.0, 8), Color("c9955a"), at + Vector3(0, 1.5, 0))
		_put(n, Shapes.ball(1.4), [Color("d9a0b4"), Color("cfe3d2")][i], at + Vector3(0, 3.6, 0))
		_put(n, Shapes.ball(1.0), [Color("f0e4cc"), Color("9c6b52")][i], at + Vector3(0, 5.0, 0))


func tent(n: Node3D) -> void:
	var c := [Color("b85a62"), Color("5f8f86"), Color("7f6aa0")]
	for i in 10:
		var a := i * TAU / 10.0
		_put(n, Shapes.box(Vector3(1.75, 2.4, 0.15), 0.03), c[st.map % 3] if i % 2 else Color("f0e4cc"), Vector3(sin(a) * 2.7, 1.2, cos(a) * 2.7), Vector3(0, a, 0))
	_put(n, Shapes.rod(3.4, 0.15, 2.4, 10), c[st.map % 3], Vector3(0, 3.6, 0))
	_put(n, Shapes.cutout([Vector2(0, 0.5), Vector2(1.3, 0.1), Vector2(0, -0.3)], 0.06), Color("d9b56a"), Vector3(0, 5.3, 0))


## A big wheel with little cabins.
func wheel(n: Node3D) -> void:
	var hub := Vector3(0, 4.4, 0)
	for s in [-1, 1]:
		_put(n, Shapes.box(Vector3(0.35, 5.0, 0.3), 0.04), Color("8d98a0"), Vector3(s * 1.1, 2.2, 0.6), Vector3(0, 0, s * 0.45))
	_put(n, Shapes.lathe([Vector2(3.5, -0.15), Vector2(3.8, -0.15), Vector2(3.8, 0.15), Vector2(3.5, 0.15), Vector2(3.5, -0.15)], 16), Color("f0e4cc"), hub, Vector3(PI / 2, 0, 0))
	for i in 8:
		var a := i * TAU / 8.0
		var out := Vector3(cos(a), sin(a), 0)
		if i < 4:
			_put(n, Shapes.box(Vector3(7.2, 0.14, 0.14), 0.02), Color("d9b56a"), hub, Vector3(0, 0, a))
		_put(n, Shapes.box(Vector3(1.0, 0.9, 1.0), 0.1), [Color("b85a62"), Color("8fb5a4"), Color("9a86c8"), Color("d9b56a")][i % 4], hub + out * 3.65 - Vector3(0, 0.5, 0))


# --- landmarks behind the boss arenas ---

## About 20 wide and 7 tall, standing on y = 0.
func landmark(at: String, n: Node3D) -> void:
	match at:
		"rail": _engine_shed(n)
		"space": _watching_planet(n)
		"haunt": _mansion(n)
		"fair": _big_top(n)
		_: _stapler(n)


## A stapler as big as a dragon, with its mouth open toward the fight.
func _stapler(n: Node3D) -> void:
	var red := Color("b4483f")
	var steel := Color("a9b0b4")
	n.rotation.y = 0.1
	_put(n, Shapes.box(Vector3(19, 0.9, 3.6), 0.3), Color("4a4348"), Vector3(0, 0.45, 0))
	_put(n, Shapes.box(Vector3(2.6, 0.2, 2.2), 0.05), steel, Vector3(7.6, 1.0, 0))
	var jaw := Node3D.new()
	jaw.position = Vector3(-8.6, 1.4, 0)
	jaw.rotation.z = 0.2
	n.add_child(jaw)
	_put(jaw, Shapes.box(Vector3(17.6, 0.7, 2.4), 0.1), steel, Vector3(8.6, 0.3, 0))
	_put(jaw, Shapes.box(Vector3(18.2, 1.5, 3.2), 0.5), red, Vector3(8.7, 1.3, 0))
	_put(jaw, Shapes.box(Vector3(15, 0.1, 1.2), 0.03), red.lightened(0.3), Vector3(8.7, 2.08, 0), Vector3.ZERO, false)
	for i in 5:  # staples like teeth
		_put(jaw, Shapes.box(Vector3(0.16, 0.9, 1.6), 0.02), Color("e2e6e6"), Vector3(14.6 + i * 0.6, -0.4, 0))
	for z in [-1, 1]:
		_put(jaw, Shapes.ball(0.75), Color("f7f1e2"), Vector3(14.6, 2.5, z * 1.0))
		_put(jaw, Shapes.ball(0.36), Color("2b2422"), Vector3(14.95, 2.75, z * 1.0 + 0.45), Vector3.ZERO, false)
	_put(n, Shapes.rod(1.1, 1.1, 3.8, 10), Color("4a4348"), Vector3(-8.4, 1.5, 0), Vector3(PI / 2, 0, 0))


func _engine_shed(n: Node3D) -> void:
	var brick := Color("a5614f")
	var trim := Color("e6d3ad")
	_put(n, Shapes.box(Vector3(20, 4.6, 4.5), 0.1), brick, Vector3(0, 2.3, 0))
	_put(n, Shapes.box(Vector3(20.8, 0.5, 5.2), 0.08), trim, Vector3(0, 4.7, 0))
	for x in [-7.2, -3.6, 3.6, 7.2]:  # dark doorways, two with an engine looking out
		_put(n, Shapes.rod(1.35, 1.35, 0.3, 12), Color("241c1c"), Vector3(x, 2.6, 2.2), Vector3(PI / 2, 0, 0), false)
		_put(n, Shapes.box(Vector3(2.7, 2.6, 0.3), 0.02), Color("241c1c"), Vector3(x, 1.3, 2.2), Vector3.ZERO, false)
		if absf(x) > 5.0:
			_put(n, Shapes.rod(1.0, 1.0, 0.8, 12), Color("4d7a5a") if x > 0.0 else Color("6a5590"), Vector3(x, 1.7, 2.4), Vector3(PI / 2, 0, 0))
			for s in [-1, 1]:
				_put(n, Shapes.rod(0.26, 0.26, 0.12, 8), Color("ffe08a"), Vector3(x + s * 0.4, 2.0, 2.86), Vector3(PI / 2, 0, 0), false)
	_put(n, Shapes.box(Vector3(3.4, 6.6, 4.8), 0.1), brick.darkened(0.12), Vector3(0, 3.3, 0.2))
	_put(n, Shapes.rod(2.9, 0.1, 1.8, 4), Color("5b6b78"), Vector3(0, 7.4, 0.2), Vector3(0, PI / 4.0, 0))
	_put(n, Shapes.rod(1.35, 1.35, 0.2, 16), trim, Vector3(0, 4.9, 2.65), Vector3(PI / 2, 0, 0), false)
	_put(n, Shapes.box(Vector3(0.18, 1.0, 0.1), 0.02), Color("2b2422"), Vector3(0, 5.3, 2.8), Vector3.ZERO, false)
	_put(n, Shapes.box(Vector3(0.8, 0.18, 0.1), 0.02), Color("2b2422"), Vector3(0.35, 4.9, 2.8), Vector3.ZERO, false)


## A ringed planet with an eye on the fight.
func _watching_planet(n: Node3D) -> void:
	var c := Color("b06a5a")
	n.scale = Vector3.ONE * 0.8
	_put(n, Shapes.ball(4.6), c, Vector3(0, 2.4, -1.5))
	_put(n, Shapes.lathe([Vector2(5.6, 0), Vector2(8.6, 0), Vector2(8.6, 0.15), Vector2(5.6, 0.15), Vector2(5.6, 0)], 28), Color("e6b98c"), Vector3(0, 2.4, -1.5), Vector3(0.45, 0, 0.12))
	_put(n, Shapes.lathe([Vector2(9.0, 0), Vector2(9.8, 0), Vector2(9.8, 0.12), Vector2(9.0, 0.12), Vector2(9.0, 0)], 28), Color("c98d7c"), Vector3(0, 2.4, -1.5), Vector3(0.45, 0, 0.12))
	var eye := Node3D.new()
	eye.position = Vector3(0, 4.6, 2.2)
	eye.rotation.x = -0.55
	n.add_child(eye)
	_put(eye, Shapes.ball(1.7, 0.6), Color("f7f1e2"), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	_put(eye, Shapes.rod(0.85, 0.85, 0.2, 14), Color("e0a545"), Vector3(0, 0, 0.98), Vector3(PI / 2, 0, 0), false)
	_put(eye, Shapes.box(Vector3(0.36, 1.4, 0.2), 0.1), Color("201a2c"), Vector3(0, 0, 1.08), Vector3.ZERO, false)


func _mansion(n: Node3D) -> void:
	var wall := Color("5d5468")
	var roof := Color("372f45")
	var light := Color("ffcf6a")
	_put(n, Shapes.box(Vector3(12, 4.2, 4), 0.08), wall, Vector3(0, 2.1, 0))
	for s in [-1, 1]:
		_put(n, Shapes.box(Vector3(12.6, 0.3, 3.0), 0.05), roof, Vector3(0, 4.9, s * 1.15), Vector3(s * 0.65, 0, 0))
		_put(n, Shapes.box(Vector3(3.4, 5.8, 4.4), 0.08), wall.lightened(0.07), Vector3(s * 7.4, 2.9, 0.2), Vector3(0, 0, s * -0.04))
		_put(n, Shapes.rod(3.0, 0.08, 2.8, 4), roof, Vector3(s * 7.3, 7.0, 0.2), Vector3(0, PI / 4.0, 0))
		_put(n, Shapes.box(Vector3(1.1, 1.6, 0.1), 0.03), light, Vector3(s * 7.4, 4.0, 2.5), Vector3.ZERO, false)
		_put(n, Shapes.box(Vector3(1.1, 1.3, 0.1), 0.03), light, Vector3(s * 7.5, 1.6, 2.5), Vector3.ZERO, false)
		for x in [1.9, 4.2]:
			_put(n, Shapes.box(Vector3(1.0, 1.4, 0.1), 0.03), light, Vector3(s * x, 2.5, 2.05), Vector3.ZERO, false)
			_put(n, Shapes.box(Vector3(0.12, 1.4, 0.14), 0.02), roof, Vector3(s * x, 2.5, 2.06), Vector3.ZERO, false)
	_put(n, Shapes.box(Vector3(1.8, 2.6, 0.2), 0.05), Color("241c1c"), Vector3(0, 1.3, 2.05), Vector3.ZERO, false)
	_put(n, Shapes.rod(0.9, 0.9, 0.2, 12), Color("241c1c"), Vector3(0, 2.6, 2.05), Vector3(PI / 2, 0, 0), false)


func _big_top(n: Node3D) -> void:
	var red := Color("b85a62")
	var cream := Color("f0e4cc")
	for i in 20:
		var a := i * TAU / 20.0
		_put(n, Shapes.box(Vector3(2.75, 3.2, 0.2), 0.03), red if i % 2 else cream, Vector3(sin(a) * 8.6, 1.6, cos(a) * 3.4), Vector3(0, atan2(sin(a) * 3.4, cos(a) * 8.6), 0))
	var top := _put(n, Shapes.rod(9.6, 1.2, 3.2, 20), red, Vector3(0, 4.7, 0))
	top.scale.z = 0.42
	for i in 5:  # pale stripes down the front of the roof
		var x := (i - 2) * 3.4
		var from := Vector3(x, 3.2, sqrt(maxf(0.0, 1.0 - x * x / 92.0)) * 4.1)
		var to := Vector3(x * 0.12, 6.3, 0.5)
		var strip := _put(n, Shapes.box(Vector3(1.0, 0.1, from.distance_to(to)), 0.02), cream, (from + to) / 2.0, Vector3.ZERO, false)
		strip.basis = Basis.looking_at(to - from)
	_put(n, Shapes.box(Vector3(2.6, 2.8, 0.2), 0.05), Color("241c1c"), Vector3(0, 1.4, 3.6), Vector3.ZERO, false)
	for s in [-1, 0, 1]:
		_put(n, Shapes.rod(0.1, 0.1, 2.0, 5), cream, Vector3(s * 5.2, 5.0 + 1.6 * float(s == 0), 0))
		_put(n, Shapes.cutout([Vector2(0, 0.55), Vector2(1.7, 0.1), Vector2(0, -0.35)], 0.06), Color("d9b56a"), Vector3(s * 5.2, 5.7 + 1.6 * float(s == 0), 0))
