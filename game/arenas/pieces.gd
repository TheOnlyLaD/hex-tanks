extends RefCounted
## Trains, tunnels, planets, doors and fans. Every art style uses these and brings its own material, see ArenaStyle.mat().
## What touches the floor is exactly as big as in the simulation.

const TALL := 1.4                     ## How much higher a wall is that nobody can hop over.
const FLAT := Vector3(0, 0, PI / 2)   ## Turns a rod to lie along X.


static func _node(st: ArenaStyle, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = at
	st.root.add_child(n)
	return n


static func train(st: ArenaStyle, size: Vector3, no: int) -> Node3D:
	var n := _node(st)
	var body: Color = [Color("a8433c"), Color("4d7a5a"), Color("6a5590")][no % 3]
	var trim := Color("f0e3c4")
	var iron := Color("3f3b40")
	var long := size.x / 3.0
	for k in 3:
		var car := Node3D.new()
		car.position.x = size.x / 2.0 - long * (k + 0.5)
		n.add_child(car)
		var room := Vector3(long - (0.1 if k else 0.0), 0.5, size.z)
		Shapes.put(car, Shapes.box(room, 0.06), st.mat(iron), Vector3(0, 0.35, 0))
		for x in [-1, 1]:
			for z in [-1, 1]:
				Shapes.put(car, Shapes.rod(0.62, 0.62, 0.12, 10), st.mat(trim), Vector3(x * long * 0.28, 0.62, z * (size.z / 2.0 - 0.06)), Vector3(PI / 2, 0, 0), false)
		if k == 0:  # the engine
			Shapes.put(car, Shapes.rod(size.z * 0.36, size.z * 0.36, long * 0.62, 12), st.mat(body), Vector3(long * 0.14, 1.65, 0), FLAT)
			Shapes.put(car, Shapes.rod(size.z * 0.38, size.z * 0.38, 0.25, 12), st.mat(trim), Vector3(long * 0.44, 1.65, 0), FLAT)
			Shapes.put(car, Shapes.rod(size.z * 0.12, size.z * 0.12, 0.1, 8), st.mat(Color("ffe36a")), Vector3(long * 0.48, 1.65, 0), FLAT, false)
			Shapes.put(car, Shapes.box(Vector3(long * 0.32, 2.3, size.z * 0.9), 0.08), st.mat(body.darkened(0.12)), Vector3(-long * 0.32, 1.7, 0))
			Shapes.put(car, Shapes.box(Vector3(long * 0.4, 0.2, size.z), 0.05), st.mat(trim), Vector3(-long * 0.32, 2.9, 0))
			Shapes.put(car, Shapes.rod(0.3, 0.55, 1.2, 8), st.mat(iron), Vector3(long * 0.28, 3.0, 0))
			for z in [-1, 0, 1]:
				Shapes.put(car, Shapes.box(Vector3(0.7, 0.2, 0.25), 0.04), st.mat(trim), Vector3(long * 0.5 - 0.35, 0.3, z * size.z * 0.3), Vector3(0, 0, -0.35))
		else:  # open wagons with something in them
			Shapes.put(car, Shapes.box(Vector3(long * 0.88, 1.1, size.z * 0.94), 0.06), st.mat(body.lightened(0.1 * k)), Vector3(0, 1.1, 0))
			Shapes.put(car, Shapes.box(Vector3(long * 0.9, 0.16, size.z * 0.98), 0.04), st.mat(trim), Vector3(0, 1.68, 0))
			for i in 5:
				var at := Vector3((i % 3 - 1) * long * 0.24, 1.9 + 0.2 * (i % 2), (0.5 - i % 2) * size.z * 0.4)
				if k == 1:
					Shapes.put(car, Shapes.ball(0.62), st.mat([Color("9a86c8"), Color("9fdcb0"), Color("cdbfa4")][i % 3]), at)
				else:
					Shapes.put(car, Shapes.box(Vector3(1.0, 0.9, 0.9), 0.05), st.mat(Color("c08a55"), true), at, Vector3(0, i * 0.5, 0))
	return n


static func portal(st: ArenaStyle, at: Vector3, inward: Vector3, wide: float) -> void:
	var n := _node(st, at)
	n.rotation.y = atan2(-inward.z, inward.x)
	var near: bool = inward.z < -0.5  # low at the front, where it would hide the fight
	var tall := 2.5 if near else 3.9
	var stone := Color("8a8078")
	var deep := 5.6
	for s in [-1, 1]:
		Shapes.put(n, Shapes.box(Vector3(deep, tall, 0.7), 0.1), st.mat(stone), Vector3(-deep / 2.0 - 0.1, tall / 2.0, s * (wide / 2.0 + 0.45)))
	Shapes.put(n, Shapes.box(Vector3(deep, 0.6, wide + 2.0), 0.1), st.mat(stone.lightened(0.12)), Vector3(-deep / 2.0 - 0.1, tall, 0))
	Shapes.put(n, Shapes.box(Vector3(0.5, 0.9, wide + 2.5), 0.1), st.mat(Color("e9dcc0")), Vector3(-0.2, tall + 0.1, 0))
	Shapes.put(n, Shapes.box(Vector3(0.1, tall, wide + 0.2), 0.02), st.mat(Color("15100e")), Vector3(-deep, tall / 2.0, 0), Vector3.ZERO, false)
	Shapes.put(n, Shapes.box(Vector3(deep, 0.06, wide + 0.2), 0.02), st.mat(Color("2a2220")), Vector3(-deep / 2.0, 0.02, 0), Vector3.ZERO, false)


## Half a ball, so it hides little of what is behind it.
static func planet(st: ArenaStyle, at: Vector3, r: float, no: int) -> Node3D:
	var n := _node(st, at)
	var c: Color = [Color("7f6bb0"), Color("4f9a8c"), Color("b58a5a")][no % 3] if r > 2.0 else Color("c9c4b8")
	var squash := minf(1.0, 2.3 / r)
	var globe := Shapes.put(n, Shapes.ball(r), st.mat(c), Vector3.ZERO)
	var wide := 1.03 if Shapes.coarse else 1.0  # a ball with few sides would be a little small
	globe.scale = Vector3(wide, squash, wide)
	for i in 7:  # spots, each a flat disc lying on the round side
		var up := 0.25 + 0.65 * fposmod(i * 0.37, 1.0)
		var a := i * 2.4
		var dir := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
		var spot := Shapes.put(n, Shapes.rod(r * (0.1 + 0.05 * (i % 3)), r * (0.1 + 0.05 * (i % 3)), 0.08, 9), st.mat(c.darkened(0.25) if i % 2 else c.lightened(0.25)), Vector3(dir.x, dir.y * squash, dir.z) * r * 0.985, Vector3.ZERO, false)
		spot.quaternion = Quaternion(Vector3.UP, Vector3(dir.x, dir.y / squash, dir.z).normalized())
	return n


static func door(st: ArenaStyle, rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _node(st, Shapes.at(mid.x, mid.y))
	var size := rect.size * Shapes.U
	var wood := Color("7c4a3a")
	Shapes.put(n, Shapes.box(Vector3(size.x, ArenaStyle.WALL, size.y), 0.05), st.mat(wood), Vector3(0, ArenaStyle.WALL / 2.0, 0))
	Shapes.put(n, Shapes.box(Vector3(size.x * 0.6, 0.06, size.y * 0.94), 0.02), st.mat(Color("c9a45c")), Vector3(0, ArenaStyle.WALL + 0.01, 0), Vector3.ZERO, false)
	for i in 3:
		Shapes.put(n, Shapes.box(Vector3(size.x * 1.0, 0.16, 0.3), 0.03), st.mat(Color("3f3b40")), Vector3(0, ArenaStyle.WALL + 0.02, (i - 1) * size.y * 0.36), Vector3.ZERO, false)
	return n


## A wall that is too high to hop over: half as high again, with big pale spikes on red feet.
static func spikes(st: ArenaStyle, wall: Node3D, rect: Rect2) -> Node3D:
	var n := _node(st)
	var mid := rect.get_center()
	wall.get_parent().remove_child(wall)
	n.add_child(wall)
	n.scale.y = TALL
	var size := rect.size * Shapes.U
	var wide := size.x >= size.y
	var many := maxi(1, int(maxf(size.x, size.y) / 1.7))
	var red := st.mat(st.danger)
	var pale := st.mat(Color("f4ead6"))
	for i in many:
		var along := ((i + 0.5) / many - 0.5) * maxf(size.x, size.y)
		var at := Shapes.at(mid.x, mid.y) + Vector3(along if wide else 0.0, ArenaStyle.WALL, 0.0 if wide else along)
		Shapes.put(n, Shapes.rod(0.62, 0.62, 0.16, 8), red, at + Vector3(0, 0.06, 0), Vector3.ZERO, false)
		Shapes.put(n, Shapes.rod(0.42, 0.0, 1.5, 6), pale, at + Vector3(0, 0.75, 0))
	return n


static func bell(st: ArenaStyle, at: Vector3, r: float) -> Node3D:
	var n := _node(st, at)
	var brass := Color("d9a441")
	Shapes.put(n, Shapes.rod(r, r * 0.92, 0.5, 18), st.mat(Color("6b4a3a")), Vector3(0, 0.25, 0))
	Shapes.put(n, Shapes.rod(r * 0.94, r * 0.94, 0.12, 18), st.mat(Color("f0e4cc")), Vector3(0, 0.55, 0), Vector3.ZERO, false)
	var swing := Node3D.new()
	swing.name = "Bell"
	swing.position.y = 2.1
	n.add_child(swing)
	Shapes.put(swing, Shapes.lathe([Vector2(r * 0.86, -1.5), Vector2(r * 0.8, -1.2), Vector2(r * 0.58, -0.7), Vector2(r * 0.5, -0.25), Vector2(r * 0.28, 0.0), Vector2(0, 0.05)], 18), st.mat(brass))
	Shapes.put(swing, Shapes.ring(r * 0.72, r * 0.95), st.mat(brass.lightened(0.3)), Vector3(0, -1.42, 0), Vector3.ZERO, false)
	Shapes.put(swing, Shapes.ball(r * 0.2), st.mat(brass.lightened(0.3)), Vector3(0, 0.12, 0), Vector3.ZERO, false)
	return n


static func keg(st: ArenaStyle, at: Vector3, r: float) -> Node3D:
	var n := _node(st, at)
	var red := Color("c8452f")
	var tall := 2.5
	Shapes.put(n, Shapes.lathe([Vector2(r * 0.84, 0.0), Vector2(r, tall * 0.3), Vector2(r, tall * 0.7), Vector2(r * 0.84, tall), Vector2(0, tall)], 16), st.mat(red))
	for y in [0.24, 0.76]:
		Shapes.put(n, Shapes.rod(r * 1.0, r * 1.0, 0.24, 16), st.mat(Color("ffd75a")), Vector3(0, tall * y, 0), Vector3.ZERO, false)
	Shapes.put(n, Shapes.rod(r * 0.7, r * 0.7, 0.12, 14), st.mat(Color("ffd75a")), Vector3(0, tall + 0.02, 0), Vector3.ZERO, false)
	Shapes.put(n, Shapes.star(8, r * 0.58, r * 0.26, 0.12), st.mat(red.darkened(0.25)), Vector3(0, tall + 0.12, 0), Vector3(-PI / 2, 0, 0), false)
	Shapes.put(n, Shapes.rod(0.09, 0.07, 0.8, 6), st.mat(Color("f0e4cc")), Vector3(r * 0.2, tall + 0.45, 0), Vector3(0, 0, -0.4), false)
	Shapes.put(n, Shapes.ball(0.2), st.mat(Color("ffe36a")), Vector3(r * 0.38, tall + 0.85, 0), Vector3.ZERO, false)
	return n


static func gun(st: ArenaStyle, rect: Rect2, way: Vector2) -> Node3D:
	var mid := rect.get_center()
	var n := _node(st, Shapes.at(mid.x, mid.y))
	var size := rect.size * Shapes.U
	var iron := Color("4a4a58")
	var brass := Color("e0ac48")
	Shapes.put(n, Shapes.box(Vector3(size.x, 1.0, size.y), 0.08), st.mat(Color("7c4a3a")), Vector3(0, 0.5, 0))
	var turn := Node3D.new()
	turn.rotation.y = -way.angle()
	n.add_child(turn)
	var barrel := Node3D.new()
	barrel.name = "Barrel"
	turn.add_child(barrel)
	var long: float = absf(way.dot(size))
	var wide := minf(size.x, size.y) * 0.36
	Shapes.put(barrel, Shapes.rod(wide, wide * 0.8, long * 0.95, 14), st.mat(iron), Vector3(long * 0.06, 1.7, 0), Vector3(0, 0, -PI / 2))
	Shapes.put(barrel, Shapes.rod(wide * 1.02, wide * 1.02, 0.36, 14), st.mat(brass), Vector3(long * 0.42, 1.7, 0), FLAT)
	Shapes.put(barrel, Shapes.rod(wide * 1.12, wide * 1.12, 0.3, 14), st.mat(brass), Vector3(-long * 0.3, 1.7, 0), FLAT)
	Shapes.put(barrel, Shapes.ball(wide * 0.34), st.mat(brass), Vector3(-long * 0.46, 1.7, 0), Vector3.ZERO, false)
	for z in [-1, 1]:
		Shapes.put(turn, Shapes.rod(wide * 0.95, wide * 0.95, 0.3, 12), st.mat(brass.darkened(0.15)), Vector3(-long * 0.05, 1.15, z * wide * 1.05), Vector3(PI / 2, 0, 0))
	return n


static func fan(st: ArenaStyle, at: Vector3, way: Vector2, wide: float) -> Node3D:
	var n := _node(st, at)
	n.rotation.y = -way.angle()
	var steel := Color("8d98a0")
	var r := minf(wide * 0.36, 2.0)
	var blades := Node3D.new()
	blades.name = "Blades"
	blades.position = Vector3(-1.0, r + 0.5, 0)
	n.add_child(blades)
	for i in 4:
		var a := i * PI / 2.0
		Shapes.put(blades, Shapes.box(Vector3(0.12, r * 0.85, 0.7), 0.05), st.mat(Color("d9a0b4")), Vector3(0, cos(a), sin(a)) * r * 0.45, Vector3(a, 0, 0))
	Shapes.put(blades, Shapes.rod(0.35, 0.35, 0.5, 8), st.mat(steel), Vector3.ZERO, FLAT)
	Shapes.put(n, Shapes.lathe([Vector2(r + 0.1, -0.5), Vector2(r + 0.4, -0.5), Vector2(r + 0.4, 0.5), Vector2(r + 0.1, 0.5), Vector2(r + 0.1, -0.5)], 16), st.mat(steel), blades.position, FLAT)
	Shapes.put(n, Shapes.box(Vector3(1.4, 0.6, r * 1.4), 0.1), st.mat(steel.darkened(0.2)), Vector3(-1.0, 0.25, 0))
	return n
