extends ArenaStyle
## "Cartoon": a toy board with chunky stone walls on a wizard's desk, with dark outlines and glow.

const Props := preload("props.gd")
const DROP := 2.4  ## How far the desk is below the floor.

## Looks for the first maps. The others use the same ones in other colours. Floors stay dark and muted, so all four tank colours and white bolts stand out.
## `props` are the things standing on the desk around the board, see props.gd.
const LOOKS: Array[Dictionary] = [
	{"name": "Potion Desk", "floor": Color("23636b"), "floor2": Color("2b727a"), "line": Color("5fd6c8"), "rim": Color("8a5a3a"), "props": ["bottle", "cauldron", "candle", "bottle", "book"]},
	{"name": "Forbidden Library", "floor": Color("553a5c"), "floor2": Color("62456a"), "line": Color("e0a6ff"), "rim": Color("7a3f45"), "props": ["book", "candle", "book", "ink", "book"]},
	{"name": "Crystal Drawer", "floor": Color("34437c"), "floor2": Color("3d4f8c"), "line": Color("8fb4ff"), "rim": Color("5a5f8c"), "props": ["crystal", "orb", "crystal", "candle", "crystal"]},
	{"name": "Mushroom Patch", "floor": Color("37613f"), "floor2": Color("406f48"), "line": Color("b6ee7c"), "rim": Color("7d5b34"), "props": ["mushroom", "bottle", "mushroom", "mushroom", "candle"]},
	{"name": "Cartographer's Table", "floor": Color("6a5140"), "floor2": Color("775d49"), "line": Color("ffcf85"), "rim": Color("4d5a55"), "props": ["ink", "book", "orb", "candle", "ink"]},
	{"name": "Midnight Seance", "floor": Color("3d3d52"), "floor2": Color("48485f"), "line": Color("ff9fb8"), "rim": Color("59415f"), "props": ["candle", "orb", "candle", "book", "cauldron"]},
	{"name": "Coal Cellar", "floor": Color("35383f"), "floor2": Color("40444c"), "line": Color("ffb86b"), "rim": Color("6b4c3a"), "props": ["cauldron", "candle", "bottle", "cauldron", "ink"]},
	{"name": "Herb Drawer", "floor": Color("555a35"), "floor2": Color("61673f"), "line": Color("e6f08a"), "rim": Color("6f5636"), "props": ["bottle", "mushroom", "book", "bottle", "candle"]},
	{"name": "Tide Pool", "floor": Color("1f4a5c"), "floor2": Color("28586b"), "line": Color("7fe0ff"), "rim": Color("4f6470"), "props": ["orb", "crystal", "bottle", "crystal", "ink"]},
]

# Walls. The top is the brightest large surface, so you can read the layout at a glance.
var wall_sides: Array[Color] = [Color("b99c78"), Color("c7aa85"), Color("ad8f6d")]
var wall_tops: Array[Color] = [Color("e6d3ab"), Color("dcc79c"), Color("eddcb8")]
var rubber_sides: Array[Color] = [Color("d8386c"), Color("e4487a"), Color("cb2f62")]
var rubber_tops: Array[Color] = [Color("ff85aa"), Color("f7769d")]
var snow: Array[Color] = [Color("cfe9f5"), Color("c2e0ef"), Color("dbf0f9")]
var icicle := Color("a9e4ff")
var plank := Color("a87543")
var rubble := Color("8f7859")

# House rules on the floor.
var ice_deep := Color("2c628c")
var ice_light := Color("4384ad")
var ice_crack := Color("a5dcf2")
var lava_hot := Color("ffb02e")
var lava_mid := Color("f0480f")
var lava_crust := Color("4a1210")
var hole_glow := Color("a24dff")
var portal_x := Color("36e0ff")
var portal_y := Color("ff62d8")
var swap_ring := Color("ffe37a")
var rock := Color("6b4a3e")
var fire := Color("ff8a2a")

# The desk and the things on it.
var desk := Color("6d3f25")
var desk_dark := Color("4a2817")
var board_side := Color("4a3428")
var wax := Color("d8c39a")
var flame := Color("ffc45a")
var gold := Color("e0ad45")
var metal := Color("3c444c")
var page := Color("f1e3c2")
var book_covers: Array[Color] = [Color("8f2f3a"), Color("2f5a7d"), Color("3f6b45"), Color("7a4a86"), Color("a8662c")]
var potions: Array[Color] = [Color("6fe07a"), Color("e25fc0"), Color("55b8f5"), Color("f5a742")]
var crystals: Array[Color] = [Color("7f9bff"), Color("b58cff"), Color("6fe0ea")]
var mushrooms: Array[Color] = [Color("d6453d"), Color("d98a3a"), Color("8a62c9")]
var prop_line := 0.09  ## Outline width of props and walls, in metres. 0 turns outlines off.

# Light.
var background := Color("1a0f0c")
var sun_color := Color("fff0d8")
var sun_energy := 0.95
var sun_turn := Vector3(-58, -32, 0)  ## Degrees. Shadows fall down and to the right.
var ambient_color := Color("a9b9d8")
var ambient_energy := 0.42
var glow_intensity := 0.7
var glow_bloom := 0.02
var tonemap := Environment.TONE_MAPPER_FILMIC
var exposure := 1.0


var flames: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []


func _init() -> void:
	themes = LOOKS.duplicate()
	while themes.size() < Maps.LIST.size():
		var one: Dictionary = LOOKS[themes.size() % LOOKS.size()].duplicate()
		for k in ["floor", "floor2", "line"]:
			one[k].h = fposmod(one[k].h + 0.28, 1.0)
			one[k].s *= 0.65
		themes.append(one)
	dark = Color("05080f")
	danger = Color("ff4a2a")


func environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = background
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = ambient_color
	e.ambient_light_energy = ambient_energy
	e.tonemap_mode = tonemap
	e.tonemap_exposure = exposure
	e.glow_enabled = glow_intensity > 0.0
	e.glow_intensity = glow_intensity
	e.glow_bloom = glow_bloom
	e.glow_hdr_threshold = 1.0
	return e


func light() -> void:
	var env := WorldEnvironment.new()
	env.environment = environment()
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = sun_turn
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 135.0
	root.add_child(sun)
	if has("blood"):
		env.environment.ambient_light_color = Color("c4a2bd")
		sun.light_color = Color("ffd6c4")
	elif has("moon"):
		env.environment.ambient_light_color = Color("8fa0e0")
		sun.light_color = Color("cfd8ff")


func floor_material() -> ShaderMaterial:
	return shader("floor", {
		"tile_a": look().floor, "tile_b": look().floor2, "line_col": look().line,
		"ice_deep": ice_deep, "ice_light": ice_light, "ice_crack": ice_crack,
		"lava_hot": lava_hot, "lava_mid": lava_mid, "lava_crust": lava_crust,
		"hole_glow": hole_glow, "portal_x": portal_x, "portal_y": portal_y, "swap_col": swap_ring,
		"ice": float(has("ice")), "hole": float(has("hole")), "wrap": float(has("wrap")),
	})


func pit() -> void:
	var funnel := Shapes.lathe([Vector2(0.1, -DROP + 0.1), Vector2(HOLE * 0.6, -1.4), Vector2(HOLE * 0.9, -0.5), Vector2(HOLE + 0.05, 0.0)], 40)
	Shapes.put(root, funnel, shader("hole", {"glow_col": hole_glow, "depth": DROP}), Vector3.ZERO, Vector3.ZERO, false)


## The edge bolts bounce off. Under No Edges it is gone and light curtains hang there instead.
func rim() -> void:
	var open := has("wrap")
	var c: Color = look().rim
	if has("rubber"):
		c = rubber_sides[0]
	for side in 4:
		var long: bool = side < 2
		var length: float = (HALF.x if long else HALF.y) * 2.0
		var out := Vector3(0, 0, -1) if side == 0 else Vector3(0, 0, 1) if side == 1 else Vector3(-1, 0, 0) if side == 2 else Vector3(1, 0, 0)
		var edge := out * (HALF.y if long else HALF.x)
		var along := Vector3.RIGHT if long else Vector3.BACK
		var width := 0.5 if open else 1.3
		var base := Vector3(length + width * 2.0, DROP, width) if long else Vector3(width, DROP, length)
		Shapes.put(root, Shapes.box(base, 0.1), paint(board_side), edge + out * width / 2.0 + Vector3(0, -DROP / 2.0 - 0.02, 0))
		if open:
			var q := QuadMesh.new()
			q.size = Vector2(length, 1.7)
			var turn := 0.0 if long else PI / 2.0
			Shapes.put(root, q, shader("portal", {"col": portal_y if long else portal_x, "len": length}), edge + Vector3(0, 0.85, 0), Vector3(0, turn, 0), false)
			continue
		var n := 12 if long else 7
		for i in n:
			var step := length / n
			var size := Vector3(step - 0.08, 0.6, 1.2)
			var shade := c.lightened(0.10 * (i % 2)) if not has("rubber") else c.lightened(0.12 * (i % 2))
			var at := edge + out * 0.62 + along * ((i + 0.5) * step - length / 2.0) + Vector3(0, 0.26, 0)
			Shapes.put(root, Shapes.box(size, 0.3 if has("rubber") else 0.14), paint(shade), at, Vector3(0, 0.0 if long else PI / 2.0, 0))
	if not open:
		for x in [-1, 1]:
			for z in [-1, 1]:
				var at := Vector3(x * (HALF.x + 0.65), 0, z * (HALF.y + 0.65))
				Shapes.put(root, Shapes.box(Vector3(1.7, 1.2, 1.7), 0.2), paint(c.darkened(0.15)), at + Vector3(0, 0.3, 0))
				Shapes.put(root, Shapes.ball(0.55), paint(look().line, 0.05, 0.9), at + Vector3(0, 1.2, 0))


func scenery() -> void:
	lamps.clear()
	var plane := PlaneMesh.new()
	plane.size = Vector2(320, 260)
	desk_mat = shader("desk", {"wood_a": desk, "wood_b": desk_dark, "far": background})
	Shapes.put(root, plane, desk_mat, Vector3(0, -DROP, 0), Vector3.ZERO, false)
	var props := Props.new(self, map)
	# Tall things stand behind the board or beside it, where they can't cover the fight. In front, only small ones.
	var spots := [
		[Vector3(-27, 0, -25.5), 1.0], [Vector3(-11, 0, -27), 1.0], [Vector3(4, 0, -26), 0.9], [Vector3(16, 0, -27), 1.0], [Vector3(30, 0, -25.5), 1.0],
		[Vector3(-41, 0, -13), 1.0], [Vector3(41, 0, -11), 1.0], [Vector3(-40, 0, 7), 0.9], [Vector3(41, 0, 9), 0.9],
		[Vector3(-26, 0, 25.5), 0.5], [Vector3(25, 0, 25.5), 0.5], [Vector3(-39, 0, 21), 0.75], [Vector3(39, 0, 22), 0.75],
	]
	for i in spots.size():
		var kind: String = look().props[(i * 2 + i / 5) % look().props.size()]
		var n := props.make(kind)
		n.position = spots[i][0] + Vector3(props.rng.randf_range(-1.5, 1.5), -DROP, 0)
		n.scale = Vector3.ONE * float(spots[i][1])
		n.rotation.y = props.rng.randf_range(-0.35, 0.35)
		root.add_child(n)
		if kind == "candle" and lamps.size() < 4:
			var l := OmniLight3D.new()
			l.light_color = flame
			l.light_energy = 3.0
			l.omni_range = 17.0
			l.position = n.position + Vector3(0, 6.5 * n.scale.y, 1.0)
			root.add_child(l)
			lamps.append(l)
	flames = props.flames


func animate(time: float) -> void:
	for i in flames.size():
		flames[i].scale = Vector3(1.0, 1.0 + 0.16 * sin(time * 9.0 + i * 2.1) + 0.08 * sin(time * 23.0 + i), 1.0)
		flames[i].rotation.z = 0.10 * sin(time * 5.0 + i * 1.3)
	for i in lamps.size():
		lamps[i].light_energy = 3.0 + 0.35 * sin(time * 11.0 + i * 4.0) + 0.2 * sin(time * 27.0 + i)


## A wall fills its rectangle exactly at floor level.
func wall(rect: Rect2) -> Node3D:
	var node := Node3D.new()
	var mid := rect.get_center()
	node.position = Shapes.at(mid.x, mid.y)
	root.add_child(node)
	var size := rect.size * U
	var rubber := has("rubber")
	var cheap := has("crumble")
	var sides := rubber_sides if rubber else wall_sides
	var bend := 0.3 if rubber else 0.13
	var cap := 0.32
	var row := (WALL - cap) / 2.0
	var long := 0 if size.x >= size.y else 1
	for r in 2:
		var cuts := [0.0]
		var n := maxi(1, roundi(size[long] / 2.4))
		for i in n:
			var at := (i + (0.5 if r == 1 else 1.0)) * size[long] / n
			if at < size[long] - 0.1:
				cuts.append(at)
		cuts.append(size[long])
		for i in cuts.size() - 1:
			var block := Vector3(size.x, row - 0.03, size.y)
			var at := Vector3(0, row * (r + 0.5), 0)
			var axis := 0 if long == 0 else 2
			block[axis] = cuts[i + 1] - cuts[i] - 0.05
			at[axis] = (cuts[i] + cuts[i + 1] - size[long]) / 2.0
			var turn := Vector3(0, rng.randf_range(-0.05, 0.05), 0) if cheap else Vector3.ZERO
			Shapes.put(node, Shapes.box(block, bend), paint(sides[rng.randi() % sides.size()]), at, turn)
	var tops := snow if has("ice") else rubber_tops if rubber else wall_tops
	var slabs := maxi(1, roundi(size[long] / 2.4))
	for i in slabs:
		var slab := Vector3(size.x, cap, size.y)
		var at := Vector3(0, WALL - cap / 2.0, 0)
		var axis := 0 if long == 0 else 2
		slab[axis] = size[long] / slabs - 0.05
		at[axis] = (i + 0.5) * size[long] / slabs - size[long] / 2.0
		Shapes.put(node, Shapes.box(slab, 0.15), paint(tops[rng.randi() % tops.size()]), at, Vector3(0, 0, rng.randf_range(-0.03, 0.03) if cheap else 0.0))
	if cheap:  # cracks and a plank nailed over them
		for i in 1 + int(size[long] / 4.0):
			var at := Vector3(rng.randf_range(-0.35, 0.35) * size.x, WALL + 0.01, rng.randf_range(-0.35, 0.35) * size.y)
			var turn := rng.randf() * PI
			for k in 3:
				Shapes.put(node, Shapes.box(Vector3(0.75, 0.03, 0.08), 0.01), paint(Shapes.INK, 0.0), at + Vector3(k * 0.55 - 0.55, 0, 0.16 * (k % 2)).rotated(Vector3.UP, turn), Vector3(0, turn + (0.6 if k % 2 else -0.6), 0), false)
		Shapes.put(node, Shapes.box(Vector3(minf(size.x * 0.8, 2.6), 0.35, 0.14), 0.05), paint(plank), Vector3(0, WALL * 0.45, size.y / 2.0 + 0.03), Vector3(0, 0, 0.3))
	if has("ice"):
		var x := -size.x / 2.0 + 0.25
		while x < size.x / 2.0 - 0.1:
			var h := rng.randf_range(0.3, 0.85)
			Shapes.put(node, Shapes.rod(0.0, 0.12, h, 6), paint(icicle, 0.03, 0.2, 0.2), Vector3(x, WALL - 0.25 - h / 2.0, size.y / 2.0 + 0.02), Vector3.ZERO, false)
			x += rng.randf_range(0.3, 0.65)
	return node


func _at(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	root.add_child(n)
	return n


## Stacked planks, clearly weaker than stone.
func soft_wall(rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _at(Shapes.at(mid.x, mid.y))
	var size := rect.size * U
	for i in 3:
		Shapes.put(n, Shapes.box(Vector3(size.x, WALL / 3.0 - 0.04, size.y), 0.08), paint(plank.lightened(0.1 * (i % 2))), Vector3(0, WALL * (i + 0.5) / 3.0, 0))
	for s in [-1, 1]:
		Shapes.put(n, Shapes.box(Vector3(minf(size.x, size.y) * 0.8, 0.04, 0.3), 0.02), paint(plank.darkened(0.35)), Vector3(0, WALL + 0.02, 0), Vector3(0, s * 0.7, 0), false)
	return n


func sliding_wall(rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _at(Shapes.at(mid.x, mid.y))
	var size := rect.size * U
	Shapes.put(n, Shapes.box(Vector3(size.x, WALL, size.y), 0.15), paint(metal.lightened(0.3)), Vector3(0, WALL / 2.0, 0))
	Shapes.put(n, Shapes.box(Vector3(size.x * 0.8, 0.06, size.y * 0.8), 0.03), paint(gold), Vector3(0, WALL + 0.02, 0), Vector3.ZERO, false)
	return n


func bumper(at: Vector3, r: float) -> Node3D:
	var n := _at(at)
	Shapes.put(n, Shapes.rod(r, r, 0.7, 24), paint(rubber_sides[0]), Vector3(0, 0.35, 0))
	Shapes.put(n, Shapes.rod(r * 0.8, r * 0.6, 0.8, 24), paint(rubber_tops[0], prop_line, 0.3), Vector3(0, 1.1, 0))
	return n


func arm(at: Vector3, long: float, thick: float) -> Node3D:
	var n := _at(at)
	Shapes.put(n, Shapes.box(Vector3((long + thick) * 2.0, 1.2, thick * 2.0), thick * 0.9), paint(gold), Vector3(0, 0.75, 0))
	Shapes.put(n, Shapes.rod(1.0, 0.9, 0.6, 20), paint(metal), Vector3(0, 1.6, 0))
	return n


func tube(at: Vector3, out: Vector2, pair: int) -> void:
	var n := _at(at)
	n.rotation.y = -out.angle()
	var side := Vector3(0, 0, -PI / 2)
	Shapes.put(n, Shapes.lathe([Vector2(1.55, -3.1), Vector2(1.55, 0.1), Vector2(1.3, 0.1), Vector2(1.3, -3.1)], 24), paint(metal.lightened(0.2)), Vector3(0, 1.3, 0), side)
	Shapes.put(n, Shapes.rod(1.32, 1.32, 0.05, 24), paint([portal_x, portal_y][pair % 2], 0.0, 0.8), Vector3(-0.4, 1.3, 0), side, false)


func gap_look() -> Dictionary:
	return {"top": board_side.lightened(0.15), "deep": Color("07040a"), "lip": look().rim.lightened(0.2)}


func scrap(parent: Node3D, at: Vector3) -> void:
	var s := rng.randf_range(0.36, 1.0)
	Shapes.put(parent, Shapes.box(Vector3(0.5, 0.14, 0.36), 0.05), paint(rubble, 0.05), at, Vector3(0, rng.randf() * TAU, 0), false).scale = Vector3(s, 1.2, s)


func rock_model(n: Node3D) -> Array:
	var body := Node3D.new()
	n.add_child(body)
	var ball := Node3D.new()
	body.add_child(ball)
	Shapes.put(ball, Shapes.lathe([Vector2(0, -1.0), Vector2(0.8, -0.65), Vector2(1.1, 0.1), Vector2(0.7, 0.8), Vector2(0, 1.0)], 7), paint(rock, 0.08), Vector3.ZERO, Vector3.ZERO, false)
	for d in [Vector3(0.75, 0.4, 0.4), Vector3(-0.6, 0.5, -0.5), Vector3(0.1, -0.6, 0.75)]:
		Shapes.put(ball, Shapes.ball(0.3), paint(fire, 0.0, 2.0), d, Vector3.ZERO, false)
	var up := Vector3(-7, 26, 0).normalized()
	for i in 2:
		var f := Shapes.put(body, Shapes.rod(0.8 - i * 0.3, 0.0, 5.2 - i * 1.4, 10), paint(lava_hot if i else fire, 0.0, 1.6 + i), up * (3.0 - i * 0.7), Vector3.ZERO, false)
		f.quaternion = Quaternion(Vector3.UP, up)
	return [body, ball]


func debris(kind: String) -> Array:
	if kind == "dust":
		return [Shapes.box(Vector3.ONE * 0.26, 0.05), paint(snow[0] if has("ice") else wall_tops[0], 0.04)]
	return [Shapes.box(Vector3.ONE * 0.42, 0.08), paint(rubber_sides[0] if has("rubber") else wall_sides[0], 0.04)]


func paint(c: Color, line := prop_line, glow := 0.0, rough := 0.8) -> Material:
	return Shapes.paint(c, line, glow, rough)


## Wind: pale streaks, and leaves overhead.
func gust(parent: Node3D, kind: int) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	if kind == 0:
		Shapes.put(n, Shapes.box(Vector3(2.8, 0.03, 0.12), 0.01), Shapes.glass(Color.WHITE, 0.45, 0.4), Vector3.ZERO, Vector3.ZERO, false)
	else:
		Shapes.put(n, Shapes.ball(0.7, 0.2), Shapes.paint(Color("8fbf4d"), 0.05)).scale = Vector3(1.4, 1, 0.7)
	return n
