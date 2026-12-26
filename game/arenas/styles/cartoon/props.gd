extends RefCounted
## The things standing on the desk around the board. Tanks are toys here, so books and bottles are huge.
## Everything stands on y = 0 of its own node.

var st  # the cartoon style
var rng := RandomNumberGenerator.new()
var flames: Array[Node3D] = []


func _init(style, seed_no: int) -> void:
	st = style
	rng.seed = 977 + seed_no * 31


func make(kind: String) -> Node3D:
	var n := Node3D.new()
	call(kind, n)
	return n


func _pick(list: Array) -> Color:
	return list[rng.randi() % list.size()]


func book(n: Node3D) -> void:
	var y := 0.0
	for i in rng.randi_range(2, 4):
		var b := Node3D.new()
		var size := Vector3(rng.randf_range(7.5, 9.5), rng.randf_range(1.1, 1.8), rng.randf_range(5.5, 6.8))
		b.position.y = y
		b.rotation.y = rng.randf_range(-0.28, 0.28)
		n.add_child(b)
		var c: Color = _pick(st.book_covers)
		for side in [0.12, size.y - 0.12]:
			Shapes.put(b, Shapes.box(Vector3(size.x, 0.24, size.z), 0.1), st.paint(c), Vector3(0, side, 0))
		Shapes.put(b, Shapes.box(Vector3(size.x, size.y, 0.4), 0.18), st.paint(c.darkened(0.12)), Vector3(0, size.y / 2, size.z / 2 - 0.1))
		Shapes.put(b, Shapes.box(Vector3(size.x - 0.6, size.y - 0.4, size.z - 0.5), 0.05), st.paint(st.page, 0.0), Vector3(0, size.y / 2, -0.1))
		for x in [-0.32, 0.32]:
			Shapes.put(b, Shapes.box(Vector3(0.35, size.y + 0.06, 0.46), 0.1), st.paint(st.gold, 0.0), Vector3(size.x * x, size.y / 2, size.z / 2 - 0.08))
		y += size.y


func candle(n: Node3D) -> void:
	for i in 3:
		var h: float = [5.0, 3.2, 1.9][i] * rng.randf_range(0.85, 1.15)
		var at: Vector3 = [Vector3.ZERO, Vector3(2.1, 0, 0.9), Vector3(-1.7, 0, 1.5)][i]
		Shapes.put(n, Shapes.rod(1.15, 0.95, h), st.paint(st.wax), at + Vector3(0, h / 2, 0))
		Shapes.put(n, Shapes.rod(1.7, 1.5, 0.35), st.paint(st.wax.darkened(0.08)), at + Vector3(0, 0.18, 0))
		for k in 3:
			var a := rng.randf() * TAU
			Shapes.put(n, Shapes.ball(0.28, 2.4), st.paint(st.wax, 0.0), at + Vector3(cos(a) * 0.9, h - 0.5, sin(a) * 0.9))
		var f := Shapes.put(n, Shapes.lathe([Vector2(0.0, 0.0), Vector2(0.34, 0.3), Vector2(0.36, 0.6), Vector2(0.16, 1.2), Vector2(0.0, 1.7)], 12), st.paint(st.flame, 0.0, 2.6), at + Vector3(0, h + 0.2, 0), Vector3.ZERO, false)
		flames.append(f)


func bottle(n: Node3D) -> void:
	for i in 2:
		var c: Color = _pick(st.potions)
		var k := 1.0 - i * 0.35
		var at := Vector3(i * 3.6, 0, i * 1.4)
		var body := [Vector2(0, 0), Vector2(1.7, 0.1), Vector2(2.1, 1.0), Vector2(1.9, 2.4), Vector2(0.8, 3.6), Vector2(0.65, 4.8), Vector2(0.9, 5.0), Vector2(0.9, 5.3), Vector2(0, 5.3)]
		var b := Shapes.put(n, Shapes.lathe(body, 24), st.paint(c, st.prop_line, 0.22, 0.2), at)
		b.scale = Vector3.ONE * k
		Shapes.put(b, Shapes.rod(0.6, 0.72, 1.0), st.paint(st.plank), Vector3(0, 5.7, 0))
		Shapes.put(b, Shapes.box(Vector3(1.9, 1.3, 0.3), 0.1), st.paint(st.page, 0.04), Vector3(0, 1.6, 1.95), Vector3(-0.05, 0, rng.randf_range(-0.12, 0.12)))


func cauldron(n: Node3D) -> void:
	Shapes.put(n, Shapes.lathe([Vector2(0, 0.5), Vector2(2.0, 0.7), Vector2(2.9, 2.0), Vector2(2.7, 3.3), Vector2(2.2, 3.9), Vector2(2.6, 4.2), Vector2(2.4, 4.4)], 28), st.paint(st.metal))
	var c: Color = _pick(st.potions)
	Shapes.put(n, Shapes.rod(2.3, 2.3, 0.2), st.paint(c, 0.0, 0.8), Vector3(0, 4.15, 0))
	for i in 5:
		var a := rng.randf() * TAU
		Shapes.put(n, Shapes.ball(rng.randf_range(0.25, 0.55)), st.paint(c.lightened(0.25), 0.05, 0.6), Vector3(cos(a) * 1.3, 4.3, sin(a) * 1.3))
	for i in 3:
		var a := i * TAU / 3 + 0.5
		Shapes.put(n, Shapes.rod(0.3, 0.4, 1.2, 10), st.paint(st.metal), Vector3(cos(a) * 1.7, 0.5, sin(a) * 1.7))


func crystal(n: Node3D) -> void:
	var c: Color = _pick(st.crystals)
	for i in 6:
		var a := i * 2.4
		var lean := 0.0 if i == 0 else 0.45
		var h := 5.5 if i == 0 else rng.randf_range(2.0, 3.8)
		var r := h * 0.17
		var s := Shapes.put(n, Shapes.lathe([Vector2(r * 0.7, 0), Vector2(r, h * 0.7), Vector2(0, h)], 6), st.paint(c.lightened(0.12 * (i % 3)), st.prop_line, 0.35, 0.2), Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else 1.0))
		s.quaternion = Quaternion(Vector3(sin(a), 0, -cos(a)).normalized(), lean)


func orb(n: Node3D) -> void:
	Shapes.put(n, Shapes.lathe([Vector2(0, 0), Vector2(2.3, 0.1), Vector2(2.1, 0.7), Vector2(1.2, 1.1), Vector2(1.7, 1.7), Vector2(1.5, 1.9)], 24), st.paint(st.gold))
	Shapes.put(n, Shapes.ball(2.3), st.paint(_pick(st.crystals), st.prop_line, 0.45, 0.1), Vector3(0, 3.6, 0))
	Shapes.put(n, Shapes.ball(0.45), st.paint(Color.WHITE, 0.0, 0.5), Vector3(-0.9, 4.9, 1.45))


func mushroom(n: Node3D) -> void:
	for i in 3:
		var k: float = [1.0, 0.62, 0.42][i]
		var at: Vector3 = [Vector3.ZERO, Vector3(2.8, 0, 1.0), Vector3(-2.2, 0, 1.6)][i]
		var m := Node3D.new()
		m.position = at
		m.scale = Vector3.ONE * k
		m.rotation.z = rng.randf_range(-0.14, 0.14)
		n.add_child(m)
		Shapes.put(m, Shapes.lathe([Vector2(1.0, 0), Vector2(0.7, 1.2), Vector2(0.75, 3.4)], 16), st.paint(st.page), Vector3.ZERO)
		Shapes.put(m, Shapes.lathe([Vector2(0.4, 2.9), Vector2(2.7, 3.0), Vector2(2.8, 3.4), Vector2(2.1, 4.6), Vector2(1.0, 5.2), Vector2(0, 5.35)], 24), st.paint(_pick(st.mushrooms)))
		for j in 6:
			var a := j * 2.4 + i
			var r := 0.6 + j * 0.28
			Shapes.put(m, Shapes.ball(0.36, 0.5), st.paint(st.page, 0.0), Vector3(cos(a) * r, 5.28 - r * r * 0.17, sin(a) * r))


func ink(n: Node3D) -> void:
	Shapes.put(n, Shapes.lathe([Vector2(0, 0), Vector2(2.2, 0.1), Vector2(2.3, 1.6), Vector2(1.1, 2.3), Vector2(1.0, 2.8), Vector2(1.3, 3.0), Vector2(1.0, 3.1)], 8), st.paint(_pick(st.book_covers).darkened(0.35), st.prop_line, 0.0, 0.25))
	Shapes.put(n, Shapes.rod(1.0, 1.0, 0.1), st.paint(st.metal.darkened(0.6), 0.0), Vector3(0, 3.0, 0))
	var q := Node3D.new()
	q.position = Vector3(0.2, 2.6, 0)
	q.rotation = Vector3(-0.25, 0, -0.5)
	n.add_child(q)
	Shapes.put(q, Shapes.rod(0.08, 0.05, 8.0, 8), st.paint(st.page, 0.04), Vector3(0, 4, 0))
	for i in 7:
		var len := 2.0 * sin((i + 1.5) / 8.5 * PI) + 0.5
		Shapes.put(q, Shapes.box(Vector3(len, 0.62, 0.12), 0.05), st.paint(st.wax.lerp(st.potions[2], 0.25)), Vector3(0.1, 3.6 + i * 0.68, 0), Vector3(0, 0, 0.35))
