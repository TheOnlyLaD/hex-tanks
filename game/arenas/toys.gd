extends RefCounted
## Bells, kegs, cannons and the spikes on tall walls, with a version for each art style. What they do looks alike everywhere: bells
## are golden, things that explode are red with a spark on top, cannons have a wide mouth. Sizes come from the simulation.

const FLAT := Vector3(0, 0, PI / 2)       ## Turns a rod to lie along X.
const UP := Vector3(-PI / 2, 0, 0)        ## Turns a star or a cutout to face the sky.
const GOLD := Color("f2b632")
const RED := Color("c8452f")

## Foot, band and ribbon of a bell; plate, foot and point of a spike.
const BELLS := {
	"night": [Color("3c2f66"), Color("9a7cff"), Color("9a7cff")],
	"ink": [Color("6e3a2c"), Color("e8d8b0"), Color("8c2f2a")],
	"sweet": [Color("6b3a24"), Color("fff2dc"), Color("e8486a")],
	"": [Color("4a3a5a"), Color("f0e4cc"), Color("c8452f")],
}
const SPIKES := {
	"night": [Color("6a5aa4"), Color("ff4a6a"), Color("ffe2b8")],
	"ink": [Color("6a5a4a"), Color("b03a2c"), Color("fbf0d4")],
	"sweet": [Color("5a3020"), Color("e0324a"), Color("fff4e0")],
	"": [Color("5a4a4e"), Color("d23a2a"), Color("f8eed8")],
}


static func _node(st: ArenaStyle, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = at
	st.root.add_child(n)
	return n


static func _of(table: Dictionary) -> Array:
	return table.get(ArenaStyle.id(), table[""])


## It leans back, so that from above you see the shape of a bell and not only its round top.
static func bell(st: ArenaStyle, at: Vector3, r: float) -> Node3D:
	var n := _node(st, at)
	var c := _of(BELLS)
	var glow := 0.45 if ArenaStyle.id() == "night" else 0.0
	var gold := Shapes.paint(GOLD, 0.08, glow)
	var pale := Shapes.paint(GOLD.lightened(0.35), 0.05, glow)
	Shapes.put(n, Shapes.rod(r, r * 0.92, 0.5, 18), st.mat(c[0]), Vector3(0, 0.25, 0))
	Shapes.put(n, Shapes.ring(r * 0.78, r * 0.94), Shapes.paint(c[1], 0.0, glow * 2.0), Vector3(0, 0.52, 0), Vector3.ZERO, false)
	var swing := Node3D.new()
	swing.name = "Bell"
	swing.position.y = 2.1
	n.add_child(swing)
	var b := Node3D.new()
	b.rotation.x = -0.85
	b.position = Vector3(0, 0.1, -r * 0.35)
	swing.add_child(b)
	Shapes.put(b, Shapes.lathe([Vector2(0, -r * 1.05), Vector2(r * 0.9, -r * 1.05), Vector2(r * 0.98, -r * 0.95), Vector2(r * 0.72, -r * 0.6), Vector2(r * 0.6, -r * 0.1), Vector2(r * 0.52, r * 0.25), Vector2(r * 0.3, r * 0.5), Vector2(0, r * 0.56)], 20), gold)
	Shapes.put(b, Shapes.ring(r * 0.78, r * 1.0), pale, Vector3(0, -r * 0.98, 0), Vector3.ZERO, false)
	Shapes.put(b, Shapes.rod(r * 0.68, r * 0.655, r * 0.16, 20), Shapes.paint(c[2], 0.0, glow), Vector3(0, -r * 0.42, 0), Vector3.ZERO, false)
	Shapes.put(b, Shapes.ball(r * 0.27), pale, Vector3(0, -r * 1.2, r * 0.1))
	Shapes.put(b, Shapes.ring(r * 0.12, r * 0.27), pale, Vector3(0, r * 0.66, 0), Vector3(PI / 2, 0, 0), false)
	return n


static func _spark(n: Node3D, at: Vector3) -> void:
	Shapes.put(n, Shapes.star(6, 0.42, 0.2, 0.14), Shapes.paint(Color("ffe36a"), 0.05, 1.2), at, Vector3(-0.9, 0, 0), false)


static func keg(st: ArenaStyle, at: Vector3, r: float) -> Node3D:
	var n := _node(st, at)
	match ArenaStyle.id():
		"night":  # a bottle of something that boils
			var brew := Shapes.paint(Color("ff4d3a"), 0.08, 0.55)
			Shapes.put(n, Shapes.lathe([Vector2(r * 0.7, 0.0), Vector2(r, r * 0.55), Vector2(r, r * 0.95), Vector2(r * 0.72, r * 1.5), Vector2(r * 0.36, r * 1.75), Vector2(0, r * 1.75)], 18), brew)
			Shapes.put(n, Shapes.rod(r * 0.36, r * 0.36, 0.7, 12), Shapes.paint(Color("ff9a78"), 0.07, 0.4), Vector3(0, r * 1.75 + 0.3, 0))
			Shapes.put(n, Shapes.ring(r * 0.3, r * 0.5), Shapes.paint(Color("ffd15c"), 0.04, 0.6), Vector3(0, r * 1.75 + 0.6, 0), Vector3.ZERO, false)
			Shapes.put(n, Shapes.rod(r * 0.28, r * 0.33, 0.5, 10), st.mat(Color("8a5a3c")), Vector3(0, r * 1.75 + 0.85, 0))
			for i in 7:
				var a := i * 2.4
				Shapes.put(n, Shapes.ball(r * (0.1 + 0.05 * (i % 3))), Shapes.paint(Color("ffd9a0"), 0.0, 1.0), Vector3(cos(a) * r * 0.86, r * (0.75 + 0.1 * (i % 4)), sin(a) * r * 0.86), Vector3.ZERO, false)
			_spark(n, Vector3(0, r * 1.75 + 1.35, 0))
		"sweet":  # a cherry bomb
			Shapes.put(n, Shapes.ball(r, 0.95), Shapes.paint(Color("d81e34"), 0.08), Vector3(0, r * 0.92, 0))
			Shapes.put(n, Shapes.ball(r * 0.2, 0.7), Shapes.paint(Color("ffc9cc"), 0.0, 0.6), Vector3(-r * 0.42, r * 1.6, r * 0.42), Vector3.ZERO, false)
			Shapes.put(n, Shapes.rod(r * 0.34, r * 0.24, 0.16, 12), st.mat(Color("8a1424")), Vector3(0, r * 1.86, 0), Vector3.ZERO, false)
			Shapes.put(n, Shapes.rod(0.13, 0.1, 1.2, 8), st.mat(Color("5a8a34")), Vector3(0.18, r * 1.87 + 0.5, 0), Vector3(0, 0, -0.35))
			for s in [-1, 1]:
				Shapes.put(n, Shapes.ball(r * 0.4, 0.22), st.mat(Color("6fb23e")), Vector3(s * r * 0.36, r * 1.9 + 0.08, 0.1), Vector3(0, s * 0.4, s * 0.25), false)
			_spark(n, Vector3(0.42, r * 1.87 + 1.15, 0))
		"ink":  # oak staves, iron hoops and a wax seal
			var tall := 2.5
			Shapes.put(n, Shapes.lathe([Vector2(r * 0.84, 0.0), Vector2(r, tall * 0.3), Vector2(r, tall * 0.7), Vector2(r * 0.84, tall), Vector2(0, tall)], 14), st.mat(Color("b5402e")))
			for y in [0.2, 0.5, 0.8]:
				Shapes.put(n, Shapes.rod(r * 1.01, r * 1.01, 0.18, 14), st.mat(Color("3a2c26")), Vector3(0, tall * y, 0), Vector3.ZERO, false)
			Shapes.put(n, Shapes.rod(r * 0.7, r * 0.7, 0.1, 14), st.mat(Color("d9a860")), Vector3(0, tall + 0.02, 0), Vector3.ZERO, false)
			for i in 3:
				Shapes.put(n, Shapes.box(Vector3(0.06, 0.04, r * 1.2), 0.0, false), st.mat(Color("7a5030")), Vector3((i - 1) * r * 0.34, tall + 0.08, 0), Vector3.ZERO, false)
			Shapes.put(n, Shapes.star(11, r * 0.5, r * 0.42, 0.16), st.mat(Color("a01f22")), Vector3(0, tall + 0.14, 0), UP, false)
			Shapes.put(n, Shapes.rod(0.09, 0.07, 0.8, 6), st.mat(Color("f0e4cc")), Vector3(r * 0.2, tall + 0.45, 0), Vector3(0, 0, -0.4), false)
			_spark(n, Vector3(r * 0.38, tall + 0.95, 0))
		_:
			var tall := 2.5
			var yellow := Color("ffd75a")
			Shapes.put(n, Shapes.lathe([Vector2(r * 0.84, 0.0), Vector2(r, tall * 0.3), Vector2(r, tall * 0.7), Vector2(r * 0.84, tall), Vector2(0, tall)], 16), st.mat(RED))
			for y in [0.24, 0.76]:
				Shapes.put(n, Shapes.rod(r, r, 0.24, 16), st.mat(yellow), Vector3(0, tall * y, 0), Vector3.ZERO, false)
			Shapes.put(n, Shapes.rod(r * 0.7, r * 0.7, 0.12, 14), st.mat(yellow), Vector3(0, tall + 0.02, 0), Vector3.ZERO, false)
			Shapes.put(n, Shapes.star(8, r * 0.58, r * 0.26, 0.12), st.mat(RED.darkened(0.25)), Vector3(0, tall + 0.12, 0), UP, false)
			Shapes.put(n, Shapes.rod(0.09, 0.07, 0.8, 6), st.mat(Color("f0e4cc")), Vector3(r * 0.2, tall + 0.45, 0), Vector3(0, 0, -0.4), false)
			_spark(n, Vector3(r * 0.38, tall + 0.95, 0))
	return n


static func gun(st: ArenaStyle, rect: Rect2, way: Vector2) -> Node3D:
	var mid := rect.get_center()
	var n := _node(st, Shapes.at(mid.x, mid.y))
	var size := rect.size * Shapes.U
	var look := ArenaStyle.id()
	var block := st.mat({"night": Color("5a4690"), "ink": Color("7a4a34"), "sweet": Color("6b3a24")}.get(look, Color("7c4a3a")))
	var iron := st.mat({"night": Color("7a68c8"), "ink": Color("3f6a56"), "sweet": Color("fff2dc")}.get(look, Color("4a4a58")))
	var trim := Shapes.paint({"night": Color("7ef0ff"), "ink": Color("e0ac38"), "sweet": Color("e8486a")}.get(look, Color("e0ac48")), 0.05, 0.9 if look == "night" else 0.0)
	var mouth := Shapes.paint(Color("ff8a4a") if look == "night" else Color("241a1e"), 0.0, 1.0 if look == "night" else 0.0)
	Shapes.put(n, Shapes.box(Vector3(size.x, 1.0, size.y), 0.08), block, Vector3(0, 0.5, 0))
	var turn := Node3D.new()
	turn.rotation.y = -way.angle()
	n.add_child(turn)
	var barrel := Node3D.new()
	barrel.name = "Barrel"
	turn.add_child(barrel)
	var long: float = absf(way.dot(size))
	var wide := minf(size.x, size.y) * 0.36
	Shapes.put(barrel, Shapes.lathe([Vector2(0, -long * 0.42), Vector2(wide * 0.8, -long * 0.4), Vector2(wide * 1.02, -long * 0.28), Vector2(wide * 0.8, long * 0.36), Vector2(wide * 1.0, long * 0.42), Vector2(wide * 1.0, long * 0.5), Vector2(wide * 0.66, long * 0.5)], 18), iron, Vector3(0, 1.7, 0), Vector3(0, 0, -PI / 2))
	Shapes.put(barrel, Shapes.rod(wide * 0.7, wide * 0.7, 0.05, 16), mouth, Vector3(long * 0.485, 1.7, 0), FLAT, false)
	Shapes.put(barrel, Shapes.ball(wide * 0.32), trim, Vector3(-long * 0.47, 1.7, 0), Vector3.ZERO, false)
	if look == "sweet":  # striped like a stick of rock
		for i in 5:
			var x := -0.27 + i * 0.145
			var r := wide * lerpf(1.04, 0.84, i / 4.0)
			Shapes.put(barrel, Shapes.rod(r, r, long * 0.07, 18), trim, Vector3(long * x, 1.7, 0), FLAT, false)
		Shapes.put(barrel, Shapes.rod(wide * 1.04, wide * 1.04, long * 0.05, 18), trim, Vector3(long * 0.46, 1.7, 0), FLAT, false)
	else:
		for x in [-0.28, 0.02, 0.44]:
			var r: float = wide * {-0.28: 1.1, 0.02: 0.98, 0.44: 1.07}[x]
			Shapes.put(barrel, Shapes.rod(r, r, 0.3, 18), trim, Vector3(long * x, 1.7, 0), FLAT, false)
	for z in [-1, 1]:
		var side := Vector3(-long * 0.05, 1.15, z * wide * 1.05)
		Shapes.put(turn, Shapes.rod(wide * 0.95, wide * 0.95, 0.3, 14), Shapes.paint(Color("fff2dc"), 0.05) if look == "sweet" else block, side, Vector3(PI / 2, 0, 0))
		Shapes.put(turn, Shapes.rod(wide * 0.55, wide * 0.55, 0.36, 12), trim, side, Vector3(PI / 2, 0, 0), false)
	return n


## Makes a wall too high to hop over: half as high again, with a plain dark top and big pale spikes on it.
static func spikes(st: ArenaStyle, wall: Node3D, rect: Rect2, tall: float) -> Node3D:
	var n := _node(st)
	var mid := rect.get_center()
	wall.get_parent().remove_child(wall)
	n.add_child(wall)
	n.scale.y = tall
	var size := rect.size * Shapes.U
	var wide := size.x >= size.y
	var many := maxi(1, int(maxf(size.x, size.y) / 1.7))
	var c := _of(SPIKES)
	var glow := 0.35 if ArenaStyle.id() == "night" else 0.0
	Shapes.put(n, Shapes.box(Vector3(size.x - 0.06, 0.34, size.y - 0.06), 0.05), st.mat(c[0]), Shapes.at(mid.x, mid.y) + Vector3(0, ArenaStyle.WALL + 0.12, 0), Vector3.ZERO, false)
	for i in many:
		var along := ((i + 0.5) / many - 0.5) * maxf(size.x, size.y)
		var at := Shapes.at(mid.x, mid.y) + Vector3(along if wide else 0.0, ArenaStyle.WALL + 0.26, 0.0 if wide else along)
		Shapes.put(n, Shapes.rod(0.62, 0.56, 0.14, 10), Shapes.paint(c[1], 0.04), at + Vector3(0, 0.08, 0), Vector3.ZERO, false)
		Shapes.put(n, Shapes.rod(0.42, 0.0, 1.3, 8), Shapes.paint(c[2], 0.06, glow), at + Vector3(0, 0.68, 0))
	return n
