extends "places.gd"
## More surroundings for maps that would otherwise all stand on the craft table: garden, kitchen, school desk, workshop.
## They only change the look. A theme in arena.gd names one with "scene"; the map's own place in maps.gd stays what it is.

const PASTEL: Array[Color] = [Color("e9b7c6"), Color("f3e2a0"), Color("f7f1e2"), Color("c6b2e0")]
const TINS: Array[String] = ["TEA", "OATS", "SUGAR", "RICE", "COCOA", "FLOUR", "BISCUITS", "NEWTS"]
const BOOKS: Array[String] = ["SPELLING", "SUMS", "HISTORY", "FROGS", "MAPS", "POTIONS", "LATIN"]


func border(place: String, at: Vector3, along: Vector3, length: float, turn: Vector3) -> void:
	if not place in ["garden", "kitchen", "school", "workshop"]:
		super(place, at, along, length, turn)
		return
	var n := roundi(length / {"garden": 2.0, "kitchen": 3.2, "school": 9.0, "workshop": 2.0}[place])
	var step := length / n
	for i in n:
		var here := at + along * ((i + 0.5) * step - length / 2.0)
		match place:
			"garden":  # half logs, side by side
				_put(st.root, Shapes.rod(0.52, 0.52, step - 0.1, 8), Color("9a7350").lightened(0.05 * (i * 5 % 3)), here + Vector3(0, 0.12, 0), turn + FLAT)
				for k in [-1, 1]:
					_put(st.root, Shapes.rod(0.42, 0.42, 0.04, 8), Color("dcbf92"), here + along * k * (step / 2.0 - 0.04) + Vector3(0, 0.12, 0), turn + FLAT, false)
			"kitchen":  # biscuits
				_put(st.root, Shapes.box(Vector3(step - 0.12, 0.45, 1.25), 0.12), Color("d3a868") if i % 2 else Color("dcb67c"), here + Vector3(0, 0.2, 0), turn)
				for k in [-1, 0, 1]:
					_put(st.root, Shapes.rod(0.11, 0.11, 0.04, 6), Color("a87c45"), here + along * k * step * 0.28 + Vector3(0, 0.43, 0), Vector3.ZERO, false)
			"school":  # coloured pencils, end to end
				var c: Color = [Color("c9776a"), Color("6f9fb8"), Color("d8b862"), Color("7fa878"), Color("9a83b8")][i % 5]
				_put(st.root, Shapes.rod(0.5, 0.5, step - 2.0, 6), c, here - along * 0.9 + Vector3(0, 0.2, 0), turn + FLAT)
				var tip := _put(st.root, Shapes.rod(0.5, 0.12, 1.3, 6), Color("e8cb9c"), here + along * (step / 2.0 - 1.25) + Vector3(0, 0.2, 0))
				tip.quaternion = Quaternion(Vector3.UP, along)
				_put(st.root, Shapes.ball(0.2), c.darkened(0.2), here + along * (step / 2.0 - 0.62) + Vector3(0, 0.2, 0), Vector3.ZERO, false)
			"workshop":  # warning stripes
				_put(st.root, Shapes.box(Vector3(step, 0.45, 1.2), 0.03), Color("d8b04c") if i % 2 else Color("45444a"), here + Vector3(0, 0.2, 0), turn)
	if absf(along.x) < 0.5:
		return
	for s in [-1, 1]:
		var here: Vector3 = at + along * s * (length / 2.0 + 0.65)
		match place:
			"garden":
				_put(st.root, Shapes.rod(0.6, 0.85, 1.0, 9), Color("bd7454"), here + Vector3(0, 0.5, 0))
				_put(st.root, Shapes.ball(0.85), Color("5f8f5a"), here + Vector3(0, 1.4, 0))
			"kitchen":
				_put(st.root, Shapes.box(Vector3.ONE * 1.35, 0.12), Color("f4efe4"), here + Vector3(0, 0.6, 0))
			"school":
				_put(st.root, Shapes.box(Vector3(1.7, 0.9, 1.4), 0.2), Color("dc93a0"), here + Vector3(0, 0.4, 0))
			"workshop":
				_put(st.root, Shapes.rod(0.95, 0.95, 0.55, 6), Color("a5adb5"), here + Vector3(0, 0.27, 0))
				_put(st.root, Shapes.rod(0.45, 0.45, 0.7, 10), Color("6b737c"), here + Vector3(0, 0.4, 0))


func wall(place: String, node: Node3D, box: Vector3, at: Vector3) -> void:
	var top := at + Vector3(0, box.y, 0)
	var middle := at + Vector3(0, box.y / 2.0, 0)
	var inner := box - Vector3(0.04, 0, 0.04)
	var ice: bool = st.has("ice")
	match place:
		"garden":  # troughs full of flowers
			_put(node, Shapes.box(inner, 0.08), _pick([Color("bd7454"), Color("c58060"), Color("b46c4e")]), middle)
			_put(node, Shapes.box(Vector3(box.x, 0.4, box.z), 0.06), Color("d08d6c"), top + Vector3(0, -0.24, 0))
			_put(node, Shapes.box(Vector3(box.x - 0.4, 0.1, box.z - 0.4), 0.02), Color("4d7a4b"), top, Vector3.ZERO, false)
			if ice:
				return
			var nx := maxi(2, roundi(box.x / 1.1))
			var nz := maxi(2, roundi(box.z / 1.1))
			for i in nx * nz:
				var here := top + Vector3(((i % nx + 0.5) / nx - 0.5) * (box.x - 0.5), 0.06, ((i / nx + 0.5) / nz - 0.5) * (box.z - 0.5))
				_put(node, Shapes.ball(0.46, 0.5), Color("5f8f5a").lightened(0.05 * (i % 3)), here, Vector3.ZERO, false)
				if (i + i / nx) % 2 == 0:
					_put(node, Shapes.star(5, 0.36, 0.2, 0.05), PASTEL[st.rng.randi() % 4], here + Vector3(0, 0.25, 0), Vector3(-PI / 2, 0, i), false)
					_put(node, Shapes.ball(0.11), Color("c9943f"), here + Vector3(0, 0.29, 0), Vector3.ZERO, false)
		"kitchen":  # tins with a lid
			var c := _pick([Color("5f8fa0"), Color("c9806a"), Color("7d9a6c"), Color("c9a45c")])
			_put(node, Shapes.box(inner, 0.18), c, middle)
			_put(node, Shapes.box(Vector3(box.x, 0.42, box.z), 0.16), Color("d9d3c4"), top + Vector3(0, -0.21, 0))
			_put(node, Shapes.box(Vector3(box.x * 0.84, 0.05, box.z * 0.8), 0.02), c.lightened(0.2), top + Vector3(0, 0.01, 0), Vector3.ZERO, false)
			_put(node, Shapes.box(Vector3(box.x * 0.6, 0.8, 0.05), 0.02), Color("f0e8d4"), at + Vector3(0, 0.75, box.z / 2.0), Vector3.ZERO, false)
			if not ice:
				st.call("_write", node, TINS[st.rng.randi() % TINS.size()], top + Vector3(0, 0.05, 0), box.x * 0.74, box.z * 0.5)
		"school":  # two thick books, one on the other
			var a := _pick([Color("a5605a"), Color("5b7d9c"), Color("6f8f66")])
			var b := _pick([Color("c79a52"), Color("7f6a9c"), Color("4f8580")])
			for k in 2:
				var c: Color = [a, b][k]
				var y: float = 0.475 + k * 0.95
				_put(node, Shapes.box(Vector3(inner.x - 0.24, 0.72, inner.z), 0.02), Color("efe6d2"), at + Vector3(0.1, y, 0))
				for s in [-1, 1]:
					_put(node, Shapes.box(Vector3(inner.x, 0.13, box.z), 0.03), c, at + Vector3(0, y + s * 0.41, 0))
				_put(node, Shapes.box(Vector3(0.3, 0.95, box.z), 0.08), c.darkened(0.12), at + Vector3(-box.x / 2.0 + 0.15, y, 0))
				for line in 2:
					_put(node, Shapes.box(Vector3(box.x - 0.5, 0.03, 0.03), 0.005), Color("c4b595"), at + Vector3(0.12, y - 0.12 + line * 0.24, box.z / 2.0 - 0.01), Vector3.ZERO, false)
			_put(node, Shapes.box(Vector3(box.x * 0.72, 0.04, box.z * 0.56), 0.01), Color("efe6d2"), top + Vector3(0.1, 0.0, 0), Vector3.ZERO, false)
			if not ice:
				st.call("_write", node, BOOKS[st.rng.randi() % BOOKS.size()], top + Vector3(0.1, 0.04, 0), box.x * 0.66, box.z * 0.45)
		"workshop":  # tool chests
			var c := _pick([Color("5a7f9c"), Color("6b8f7a"), Color("b98a4a")])
			_put(node, Shapes.box(inner, 0.08), c, middle)
			for row in 2:  # drawers
				var y := 0.45 + row * 0.8
				_put(node, Shapes.box(Vector3(box.x - 0.5, 0.62, 0.05), 0.02), c.lightened(0.16), at + Vector3(0, y, box.z / 2.0), Vector3.ZERO, false)
				_put(node, Shapes.box(Vector3(minf(1.4, box.x * 0.4), 0.14, 0.08), 0.03), Color("d3d8da"), at + Vector3(0, y + 0.12, box.z / 2.0 + 0.02), Vector3.ZERO, false)
			_put(node, Shapes.box(Vector3(box.x - 0.35, 0.05, box.z - 0.35), 0.03), c.lightened(0.14), top + Vector3(0, 0.0, 0), Vector3.ZERO, false)
			for x in [-1, 1]:
				for z in [-1, 1]:
					_put(node, Shapes.rod(0.2, 0.2, 0.06, 6), Color("d3d8da"), top + Vector3(x * (box.x / 2.0 - 0.45), 0.04, z * (box.z / 2.0 - 0.45)), Vector3.ZERO, false)
			if not ice:  # a carrying handle
				var long := box.x >= box.z
				_put(node, Shapes.box(Vector3(1.5, 0.12, 0.3) if long else Vector3(0.3, 0.12, 1.5), 0.05), c.darkened(0.45), top + Vector3(0, 0.07, 0), Vector3.ZERO, false)
		_:
			super(place, node, box, at)


# --- props: garden ---

func flowers(n: Node3D) -> void:
	_put(n, Shapes.rod(1.5, 2.1, 2.4, 10), Color("bd7454"), Vector3(0, 1.2, 0))
	_put(n, Shapes.rod(2.3, 2.3, 0.5, 10), Color("d08d6c"), Vector3(0, 2.4, 0))
	for i in 5:
		var at := Vector3(sin(i * 2.4) * 1.3, 4.0 + 0.6 * (i % 3), cos(i * 2.4) * 0.9)
		_put(n, Shapes.rod(0.12, 0.12, at.y - 2.4, 5), Color("5f8f5a"), Vector3(at.x, (at.y + 2.4) / 2.0, at.z))
		_put(n, Shapes.star(6, 1.0, 0.5, 0.15), PASTEL[(i + st.map) % 4], at, Vector3(-0.5, 0, i * 0.5))
		_put(n, Shapes.ball(0.34), Color("c9943f"), at + Vector3(0, 0.08, 0.15), Vector3.ZERO, false)


func watering(n: Node3D) -> void:
	var c := Color("6f97a5")
	_put(n, Shapes.rod(1.7, 1.45, 2.9, 12), c, Vector3(0, 1.45, 0))
	_put(n, Shapes.rod(1.2, 1.2, 0.1, 12), c.darkened(0.45), Vector3(0, 2.92, 0), Vector3.ZERO, false)
	_put(n, Shapes.rod(0.34, 0.24, 3.4, 7), c, Vector3(2.5, 2.1, 0), Vector3(0, 0, -0.85))
	_put(n, Shapes.rod(0.3, 0.8, 0.6, 9), c.lightened(0.2), Vector3(3.9, 3.35, 0), Vector3(0, 0, -0.85))
	_put(n, Shapes.lathe([Vector2(1.15, -0.15), Vector2(1.45, -0.15), Vector2(1.45, 0.15), Vector2(1.15, 0.15), Vector2(1.15, -0.15)], 14), c.lightened(0.12), Vector3(-1.5, 2.4, 0), Vector3(PI / 2, 0, 0))


func toadstool(n: Node3D) -> void:
	for i in 3:
		var k: float = [1.0, 0.7, 0.5][i]
		var at: Vector3 = [Vector3(-1.2, 0, 0), Vector3(1.8, 0, 0.4), Vector3(3.6, 0, -0.3)][i]
		_put(n, Shapes.rod(0.75 * k, 0.55 * k, 2.6 * k, 8), Color("efe6d2"), at + Vector3(0, 1.3 * k, 0))
		_put(n, Shapes.lathe([Vector2(0, 0), Vector2(2.2, 0), Vector2(2.1, 0.6), Vector2(1.4, 1.4), Vector2(0, 1.8)], 12), Color("bd6a5c"), at + Vector3(0, 2.4 * k, 0)).scale = Vector3.ONE * k
		for a in 5:
			_put(n, Shapes.rod(0.28, 0.28, 0.12, 7), Color("f7f1e2"), at + Vector3(sin(a * 1.26) * 1.5, 3.75, cos(a * 1.26) * 1.5) * Vector3(k, k, k), Vector3(cos(a * 1.26) * 0.65, 0, -sin(a * 1.26) * 0.65), false).scale = Vector3.ONE * k


func snail(n: Node3D) -> void:
	_put(n, Shapes.box(Vector3(5.4, 0.8, 1.5), 0.35), Color("cdb58c"), Vector3(0.4, 0.4, 0))
	_put(n, Shapes.rod(0.65, 0.5, 2.0, 8), Color("cdb58c"), Vector3(2.7, 1.3, 0), Vector3(0, 0, -0.2))
	for i in 3:  # the shell
		_put(n, Shapes.rod(1.8 - i * 0.55, 1.8 - i * 0.55, 1.3 + i * 0.3, 14), [Color("a8765a"), Color("d3a87c"), Color("a8765a")][i], Vector3(-0.4, 2.2, 0), Vector3(PI / 2, 0, 0))
	for z in [-1, 1]:
		_put(n, Shapes.rod(0.08, 0.08, 1.2, 5), Color("cdb58c"), Vector3(3.1, 2.7, z * 0.3), Vector3(z * 0.3, 0, -0.2))
		_put(n, Shapes.ball(0.24), Color("3b3336"), Vector3(3.2, 3.3, z * 0.48))


# --- props: kitchen ---

func mug(n: Node3D) -> void:
	var c := _pick([Color("5f8fa0"), Color("c9806a"), Color("8a78a8")])
	_put(n, Shapes.lathe([Vector2(0, 0), Vector2(1.7, 0), Vector2(1.9, 0.3), Vector2(1.9, 3.6), Vector2(1.6, 3.6), Vector2(1.6, 3.0), Vector2(0, 3.0)], 14), c, Vector3.ZERO)
	_put(n, Shapes.rod(1.98, 1.98, 0.5, 14), Color("f0e8d4"), Vector3(0, 2.4, 0))
	_put(n, Shapes.rod(1.58, 1.58, 0.06, 14), Color("6b4a35"), Vector3(0, 3.05, 0), Vector3.ZERO, false)
	_put(n, Shapes.lathe([Vector2(0.75, -0.22), Vector2(1.15, -0.22), Vector2(1.15, 0.22), Vector2(0.75, 0.22), Vector2(0.75, -0.22)], 12), c, Vector3(2.1, 1.9, 0), Vector3(PI / 2, 0, 0))


func shaker(n: Node3D) -> void:
	for i in 2:
		var at := Vector3(i * 3.6 - 1.8, 0, i * 0.7)
		_put(n, Shapes.rod(1.25, 0.95, 3.4, 8), Color("f0e8d4") if i else Color("4f4a50"), at + Vector3(0, 1.7, 0))
		_put(n, Shapes.ball(1.05, 0.8), Color("b5bcc0"), at + Vector3(0, 3.5, 0))
		st.call("_write", n, "SP"[i], at + Vector3(0, 4.4, 0), 1.2, 1.2, Color("5d3a20"))


func jam(n: Node3D) -> void:
	var c := _pick([Color("a04a58"), Color("c9883f"), Color("6d4a78")])
	_put(n, Shapes.rod(1.8, 1.8, 3.0, 12), c, Vector3(0, 1.5, 0))
	_put(n, Shapes.box(Vector3(2.2, 1.3, 0.1), 0.03), Color("f7f1e2"), Vector3(0, 1.5, 1.82), Vector3.ZERO, false)
	_put(n, Shapes.star(12, 2.6, 2.1, 0.1), Color("f0e4cc"), Vector3(0, 3.1, 0), Vector3(-PI / 2, 0, 0))
	_put(n, Shapes.rod(1.95, 1.9, 0.6, 12), Color("c9675f"), Vector3(0, 3.4, 0))


func apple(n: Node3D) -> void:
	for i in 2:
		var at := Vector3(i * 4.0 - 2.0, 0, i * 0.8)
		_put(n, Shapes.lathe([Vector2(0, 0.3), Vector2(0.9, 0), Vector2(1.7, 1.0), Vector2(1.9, 2.1), Vector2(1.3, 3.1), Vector2(0.5, 3.2), Vector2(0, 2.8)], 12), [Color("b85a50"), Color("9aad58")][i], at)
		_put(n, Shapes.rod(0.12, 0.16, 1.2, 5), Color("6b4a35"), at + Vector3(0.1, 3.4, 0), Vector3(0, 0, -0.25))
		_put(n, Shapes.ball(0.7, 0.3), Color("6b9a58"), at + Vector3(0.9, 3.6, 0), Vector3(0, 0, 0.35))


## Pancakes with a pat of butter.
func pancakes(n: Node3D) -> void:
	_put(n, Shapes.rod(2.4, 3.1, 0.4, 16), Color("e6e2da"), Vector3(0, 0.2, 0))
	for i in 5:
		_put(n, Shapes.rod(2.1, 2.1, 0.42, 14), Color("c98f50") if i % 2 else Color("e0b87a"), Vector3(sin(i * 2.0) * 0.18, 0.65 + i * 0.44, cos(i * 2.0) * 0.18))
	_put(n, Shapes.box(Vector3(1.1, 0.45, 1.1), 0.1), Color("f6e39a"), Vector3(0, 2.9, 0), Vector3(0, 0.4, 0))


# --- props: school desk ---

func globe(n: Node3D) -> void:
	_put(n, Shapes.rod(1.7, 1.2, 0.5, 12), Color("8a6350"), Vector3(0, 0.25, 0))
	_put(n, Shapes.rod(0.25, 0.25, 1.0, 6), Color("c9a45c"), Vector3(0, 0.9, 0))
	_put(n, Shapes.ball(2.2), Color("6f9fb8"), Vector3(0, 3.4, 0))
	for i in 5:  # lands
		var out := Vector3(sin(i * 1.3 - 2.0), 0.5 - 0.35 * (i % 3), cos(i * 1.3 - 2.0) + 0.6).normalized()
		var land := _put(n, Shapes.ball(1.0, 0.3), Color("8fae6c"), Vector3(0, 3.4, 0) + out * 2.02, Vector3.ZERO, false)
		land.quaternion = Quaternion(Vector3.UP, out)
	_put(n, Shapes.lathe([Vector2(2.35, -0.12), Vector2(2.6, -0.12), Vector2(2.6, 0.12), Vector2(2.35, 0.12), Vector2(2.35, -0.12)], 20), Color("c9a45c"), Vector3(0, 3.4, 0), Vector3(PI / 2, 0, 0.4))


func books(n: Node3D) -> void:
	var c := [Color("a5605a"), Color("5b7d9c"), Color("c79a52"), Color("6f8f66")]
	for i in 4:
		var y := 0.55 + i * 1.1
		var turn := Vector3(0, sin(i * 2.2 + st.map) * 0.25, 0)
		_put(n, Shapes.box(Vector3(5.6 - i * 0.4, 0.8, 3.6), 0.03), Color("efe6d2"), Vector3(0, y, 0), turn)
		for s in [-1, 1]:
			_put(n, Shapes.box(Vector3(5.9 - i * 0.4, 0.16, 3.8), 0.04), c[(i + st.map) % 4], Vector3(0, y + s * 0.46, 0), turn)


## A set square and a pair of compasses.
func square(n: Node3D) -> void:
	_put(n, Shapes.cutout([Vector2(-2.6, 0), Vector2(2.6, 0), Vector2(-2.6, 5.0)], 0.2), Color("d9b27c"), Vector3(-1.0, 0.1, 0), Vector3(-0.35, 0.1, 0))
	for s in [-1, 1]:
		_put(n, Shapes.rod(0.1, 0.22, 4.6, 6), Color("a5adb5"), Vector3(3.6 + s * 0.8, 2.2, 0), Vector3(0, 0, s * 0.35))
	_put(n, Shapes.ball(0.5), Color("6b737c"), Vector3(3.6, 4.4, 0))


# --- props: workshop ---

func hammer(n: Node3D) -> void:
	_put(n, Shapes.rod(0.45, 0.35, 6.4, 8), Color("d3a868"), Vector3(-0.6, 0.9, 0), Vector3(0, 0, PI / 2 - 0.12))
	_put(n, Shapes.box(Vector3(1.4, 1.3, 3.6), 0.2), Color("7d868f"), Vector3(2.7, 1.3, 0.2))
	_put(n, Shapes.rod(0.85, 0.85, 0.6, 10), Color("a5adb5"), Vector3(2.7, 1.3, 2.1), Vector3(PI / 2, 0, 0))


func bolts(n: Node3D) -> void:
	for i in 3:
		var at: Vector3 = [Vector3(-2.4, 0, 0), Vector3(0.8, 0, 0.9), Vector3(3.2, 0, -0.4)][i]
		var tall: float = [3.4, 1.0, 2.4][i]
		_put(n, Shapes.rod(1.4, 1.4, 0.9, 6), Color("a5adb5"), at + Vector3(0, 0.45, 0), Vector3(0, i * 0.5, 0))
		_put(n, Shapes.rod(0.7, 0.7, tall, 10), Color("7d868f") if i != 1 else Color("4a4d55"), at + Vector3(0, tall / 2.0, 0))
		for k in int(tall / 0.7) - 1:
			_put(n, Shapes.rod(0.8, 0.8, 0.16, 10), Color("bcc3c8"), at + Vector3(0, 1.3 + k * 0.6, 0), Vector3.ZERO, false)


func cogs(n: Node3D) -> void:
	for i in 2:
		var r: float = [2.5, 1.6][i]
		var at: Vector3 = [Vector3(-1.4, 2.7, 0), Vector3(2.6, 1.8, 0.4)][i]
		var c: Color = [Color("b98a4a"), Color("8d979f")][i]
		_put(n, Shapes.rod(r * 0.82, r * 0.82, 0.7, 14), c, at, Vector3(PI / 2, 0, 0))
		for a in 5:
			_put(n, Shapes.box(Vector3(r * 0.34, r * 2.0, 0.6), 0.05), c, at, Vector3(0, 0, a * PI / 5.0))
		_put(n, Shapes.rod(r * 0.3, r * 0.3, 0.8, 10), Color("3b3a40"), at, Vector3(PI / 2, 0, 0), false)


func paint(n: Node3D) -> void:
	var c := _pick([Color("c9675f"), Color("5a8fa8"), Color("7d9a6c")])
	_put(n, Shapes.rod(1.9, 1.9, 3.4, 14), Color("b5bcc0"), Vector3(0, 1.7, 0))
	_put(n, Shapes.rod(1.94, 1.94, 2.0, 14), c, Vector3(0, 1.6, 0))
	_put(n, Shapes.rod(1.7, 1.7, 0.1, 14), c.lightened(0.15), Vector3(0, 3.42, 0), Vector3.ZERO, false)
	_put(n, Shapes.rod(0.25, 0.35, 4.0, 6), Color("d3a868"), Vector3(0.5, 4.4, 0), Vector3(0, 0, -0.35))
	_put(n, Shapes.box(Vector3(1.2, 0.9, 0.5), 0.05), Color("7d868f"), Vector3(3.6, 0.3, 1.0))
	_put(n, Shapes.rod(1.0, 1.0, 0.06, 12), c, Vector3(3.2, 0.03, 0.9), Vector3.ZERO, false)
