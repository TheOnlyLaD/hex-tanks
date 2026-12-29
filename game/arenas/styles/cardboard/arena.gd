extends ArenaStyle
## "Cardboard Craft": taped boxes on a cutting mat, with craft supplies around it. The look the game uses.
## No glow, no outlines on scenery, coarse shapes, hard paper edges.
## Everything this style needs is in this folder.

## Turn off for slow computers: soft contact shadows in the corners.
static var contact_shadows := true

const DROP := 0.5  ## The mat's thickness.
const PIT := 3.2

## Where each kind of map stands: the colours of the table around it, see desk.gdshader, and how its walls look.
const PLACES := {
	"craft": {"desk": 0, "a": Color("946f51"), "b": Color("bc9270"), "sky": Color("6b4630")},
	"rail": {"desk": 1, "a": Color("6d8790"), "b": Color("8fa5a6"), "sky": Color("6d8790")},
	"space": {"desk": 2, "a": Color("1d1a36"), "b": Color("3c2f5e"), "sky": Color("1d1a36")},
	"haunt": {"desk": 3, "a": Color("3d2f35"), "b": Color("57444a"), "sky": Color("3d2f35")},
	"fair": {"desk": 4, "a": Color("5b7a4b"), "b": Color("76945c"), "sky": Color("5b7a4b")},
	"garden": {"desk": 5, "a": Color("837868"), "b": Color("a3978a"), "sky": Color("4c5a3c")},
	"kitchen": {"desk": 6, "a": Color("b9b3a4"), "b": Color("7d95a3"), "sky": Color("7d95a3")},
	"school": {"desk": 7, "a": Color("c2b9a4"), "b": Color("b0665f"), "sky": Color("9c9482")},
	"workshop": {"desk": 8, "a": Color("474c55"), "b": Color("666d78"), "sky": Color("3a3e46")},
}
const LABELS: Array[String] = ["HATS", "FRAGILE", "WANDS", "SOCKS", "OLD HATS", "FROGS", "SPARE BEARDS", "NOT FROGS", "POTIONS", "WIZARDS"]

var cardboard: Array[Color] = [Color("c08a55"), Color("b98350"), Color("c7925d")]
var flap := Color("d6a570")
var tape := Color("e8cf94")
var printed := Color("5d3a20")
var cut := Color("f7f1e2")
var rubber := Color("ec7f95")
var rubber_sleeve := Color("4b66b0")
var cotton := Color("eef4f7")
var paper_ice := Color("bfe3f2")
var ruler := Color("d9b27c")
var paper_red := Color("c8321f")
var paper_orange := Color("ff9a2c")
var paper_yellow := Color("ffe36a")
var scrunched := Color("6d5a50")
var blood_mat := Color("6b2f3d")
var blood_line := Color("c98a8a")
var moon_mat := Color("99948a")
var moon_line := Color("c4bfb2")
var washi_x := Color("2fb8c9")
var washi_y := Color("c85fc0")
var bits: Array[Color] = [Color("e2503a"), Color("3f8fd2"), Color("f0c23c"), Color("6bb546"), Color("9a62c4"), Color("ef8f9c")]

var _papers := {}
var _places := preload("scenes.gd").new(self)  ## Borders, walls and props of the other places.
var _balls := {}
var _label := 0
var _bats: Array[Node3D] = []


func _init() -> void:
	# One place on the craft table per map. All are muted and middling dark, so the four teams stand out.
	# `pattern` is a number in patterns.gdshaderinc.
	themes = [
		{"name": "Cutting Mat", "mat": Color("4b958e"), "line": Color("9fcdbd"), "pattern": 0, "props": ["pencil", "pots", "tape", "scissors", "crayons"]},
		{"name": "Travel Felt", "mat": Color("7f6848"), "line": Color("d8bda0"), "pattern": 3, "props": ["hammer", "bolts", "paint", "cogs", "scissors"]},
		{"name": "Road Map", "mat": Color("5f7f58"), "line": Color("d6dcc0"), "pattern": 11, "props": ["flowers", "watering", "toadstool", "flowers", "snail"]},
		{"name": "Plum Quilt", "mat": Color("7d5f92"), "line": Color("cdb3de"), "pattern": 5, "props": ["spool", "buttons", "spool", "scissors", "buttons"]},
		{"name": "Pinwheel Paper", "mat": Color("76855a"), "line": Color("dfe6b4"), "pattern": 13, "props": ["pencil", "books", "globe", "crayons", "square"]},
		{"name": "Ink Notebook", "mat": Color("4b4a7c"), "line": Color("a5a3d6"), "pattern": 1, "props": ["books", "pencil", "square", "globe", "notes"]},
		{"name": "Drawer Liner", "mat": Color("4d6a5c"), "line": Color("a9c9b4"), "pattern": 4, "props": ["mug", "shaker", "jam", "apple", "pancakes"]},
		{"name": "Blueprint", "mat": Color("3c5474"), "line": Color("b4cdee"), "pattern": 2, "props": ["cogs", "pencil", "paint", "bolts", "tape"]},
		{"name": "Airmail", "mat": Color("3d6673"), "line": Color("b3d3de"), "pattern": 15, "props": ["notes", "tape", "glue", "pencil", "notes"]},
		{"name": "Hiking Map", "mat": Color("7d7552"), "line": Color("cfc59c"), "pattern": 12, "props": ["toadstool", "snail", "flowers", "tree", "toadstool"]},
		{"name": "The Record", "mat": Color("45414f"), "line": Color("d99a6c"), "pattern": 9, "props": ["tape", "notes", "crayons", "tape", "buttons"]},
		{"name": "Factory Plates", "mat": Color("5a6068"), "line": Color("a4adb8"), "pattern": 16, "props": ["bolts", "cogs", "hammer", "paint", "bolts"]},
		{"name": "Clock Face", "mat": Color("44566a"), "line": Color("e6c884"), "pattern": 8, "props": ["cogs", "bolts", "cogs", "hammer", "paint"]},
		{"name": "Straw Mats", "mat": Color("74784f"), "line": Color("4a4d31"), "pattern": 14, "props": ["pancakes", "jam", "mug", "shaker", "apple"]},
		{"name": "Chalkboard", "mat": Color("3f5a4c"), "line": Color("d5e2d6"), "pattern": 6, "props": ["globe", "apple", "books", "crayons", "square"]},
		{"name": "Party Paper", "mat": Color("2f6472"), "line": Color("ffd9a0"), "pattern": 18, "props": ["tape", "buttons", "scissors", "tape", "crayons"]},
		{"name": "Town Plan", "mat": Color("5c7d5a"), "line": Color("dfe0c8"), "pattern": 10, "props": ["tree", "flowers", "watering", "tree", "snail"]},
		{"name": "Paper Meadow", "mat": Color("5f8a55"), "line": Color("b4d8a4"), "pattern": 17, "props": ["snail", "flowers", "toadstool", "watering", "tree"]},
		{"name": "Practice Mat", "mat": Color("4b958e"), "line": Color("9fcdbd"), "pattern": 0, "props": ["pencil", "pots", "tape", "scissors", "crayons"]},
		{"name": "Village Green", "mat": Color("6b8455"), "line": Color("b8cf98"), "pattern": 17, "props": ["tree", "blocks", "tree", "station", "tree"]},
		{"name": "Gravel Yard", "mat": Color("776f66"), "line": Color("b9afa2"), "pattern": 3, "props": ["station", "blocks", "tree", "blocks", "top"]},
		{"name": "Station Hall", "mat": Color("56707a"), "line": Color("b2c6cc"), "pattern": 22, "props": ["top", "station", "blocks", "tree", "blocks"]},
		{"name": "Deep Space", "mat": Color("3b3a63"), "line": Color("d8cfa6"), "pattern": 18, "props": ["rocket", "saturn", "star", "saturn", "rocket"]},
		{"name": "Violet Nebula", "mat": Color("57406e"), "line": Color("dcc3dc"), "pattern": 18, "props": ["saturn", "star", "rocket", "star", "saturn"]},
		{"name": "Moon Base", "mat": Color("5f5a86"), "line": Color("e4dcb8"), "pattern": 19, "props": ["star", "rocket", "saturn", "rocket", "star"]},
		{"name": "Creaky Hall", "mat": Color("6b5145"), "line": Color("b89a80"), "pattern": 20, "props": ["pumpkin", "ghost", "candle", "grave", "ghost"]},
		{"name": "Long Corridor", "mat": Color("704354"), "line": Color("d3a86a"), "pattern": 21, "props": ["candle", "grave", "ghost", "pumpkin", "candle"]},
		{"name": "Crypt", "mat": Color("4f5c57"), "line": Color("a9b8a4"), "pattern": 22, "props": ["grave", "candle", "pumpkin", "ghost", "grave"]},
		{"name": "Big Top", "mat": Color("7a4f5c"), "line": Color("e6cfa8"), "pattern": 23, "props": ["tent", "balloons", "popcorn", "wheel", "balloons"]},
		{"name": "Bouncy Castle", "mat": Color("55689a"), "line": Color("bccbea"), "pattern": 24, "props": ["balloons", "popcorn", "tent", "balloons", "cone"]},
		{"name": "Fair Field", "mat": Color("658052"), "line": Color("bfd39c"), "pattern": 17, "props": ["wheel", "cone", "balloons", "tent", "popcorn"]},
		{"name": "Fort Cardboard", "mat": Color("8a6f4e"), "line": Color("d8bd90"), "pattern": 6, "props": ["tape", "pots", "scissors", "spool", "glue"]},
		{"name": "The Big Desk", "mat": Color("5b6b8c"), "line": Color("bccbe2"), "pattern": 1, "props": ["books", "crayons", "globe", "pencil", "square"]},
		{"name": "Night Express", "mat": Color("4c5a72"), "line": Color("aab9cc"), "pattern": 3, "props": ["station", "tree", "blocks", "station", "tree"]},
		{"name": "The Roundhouse", "mat": Color("75604f"), "line": Color("cdb592"), "pattern": 22, "props": ["blocks", "top", "station", "top", "blocks"]},
		{"name": "Green Nebula", "mat": Color("2f5560"), "line": Color("b9dccf"), "pattern": 18, "props": ["rocket", "star", "saturn", "rocket", "star"]},
		{"name": "Event Horizon", "mat": Color("4a2f52"), "line": Color("e6b98c"), "pattern": 18, "props": ["saturn", "saturn", "star", "rocket", "saturn"]},
		{"name": "Haunted Library", "mat": Color("4d6152"), "line": Color("c0b482"), "pattern": 21, "props": ["ghost", "candle", "pumpkin", "candle", "ghost"]},
		{"name": "The Crypt", "mat": Color("544f63"), "line": Color("b3a9c4"), "pattern": 22, "props": ["grave", "ghost", "grave", "candle", "grave"]},
		{"name": "Shooting Gallery", "mat": Color("8a6a4c"), "line": Color("ecd3a0"), "pattern": 20, "props": ["popcorn", "balloons", "wheel", "tent", "cone"]},
		{"name": "Centre Ring", "mat": Color("7d4040"), "line": Color("f0d59a"), "pattern": 23, "props": ["tent", "wheel", "balloons", "tent", "popcorn"]},
		{"name": "Cardboard City", "mat": Color("6a7f74"), "line": Color("c4d6c4"), "pattern": 4, "props": ["pots", "buttons", "tape", "crayons", "scissors"]},
		{"name": "Express Line", "mat": Color("7d7a52"), "line": Color("d3cf9a"), "pattern": 17, "props": ["tree", "station", "tree", "top", "blocks"]},
		{"name": "Launch Pads", "mat": Color("55596b"), "line": Color("c9cde0"), "pattern": 19, "props": ["rocket", "rocket", "star", "rocket", "saturn"]},
		{"name": "Midnight Corridor", "mat": Color("3f4a63"), "line": Color("a9a0c0"), "pattern": 20, "props": ["candle", "ghost", "candle", "pumpkin", "grave"]},
		{"name": "Dodgem Derby", "mat": Color("4f6d78"), "line": Color("bcd8d6"), "pattern": 22, "props": ["balloons", "cone", "tent", "popcorn", "wheel"]},
		{"name": "Roundabouts", "mat": Color("8a6a4c"), "line": Color("f2d8a4"), "pattern": 7, "props": ["wheel", "popcorn", "balloons", "cone", "tent"]},
		{"name": "Sushi Bar", "mat": Color("6e4a44"), "line": Color("d9b8a0"), "pattern": 14, "props": ["shaker", "mug", "apple", "jam", "pancakes"]},
		{"name": "Windy Field", "mat": Color("6f8a4c"), "line": Color("c6d69c"), "pattern": 17, "props": ["tree", "toadstool", "flowers", "snail", "watering"]},
		{"name": "Castle Moat", "mat": Color("5c5f72"), "line": Color("b4b6c8"), "pattern": 22, "props": ["ghost", "grave", "candle", "pumpkin", "candle"]},
		{"name": "Two Garages", "mat": Color("4f6466"), "line": Color("a9c0be"), "pattern": 16, "props": ["paint", "hammer", "cogs", "bolts", "tape"]},
		{"name": "Island Platform", "mat": Color("6c6256"), "line": Color("c4b69e"), "pattern": 3, "props": ["station", "blocks", "tree", "top", "station"]},
		{"name": "Green Baize", "mat": Color("3f7a5a"), "line": Color("a8d3b4"), "pattern": 3, "props": ["buttons", "pencil", "spool", "tape", "buttons"]},
		{"name": "Conveyor Cup", "mat": Color("5f5a70"), "line": Color("bdb6d0"), "pattern": 16, "props": ["cogs", "hammer", "bolts", "paint", "cogs"]},
		{"name": "Spinning Lawn", "mat": Color("5d8a4e"), "line": Color("bcdc9c"), "pattern": 17, "props": ["watering", "flowers", "tree", "toadstool", "flowers"]},
		{"name": "Midway", "mat": Color("4c6088"), "line": Color("f0d890"), "pattern": 24, "props": ["wheel", "tent", "popcorn", "balloons", "cone"]},
		{"name": "Centre Stage", "mat": Color("8a3438"), "line": Color("f4d78c"), "pattern": 23, "props": ["balloons", "star", "tent", "star", "balloons"]},
		{"name": "Boxing Ring", "mat": Color("4a6a94"), "line": Color("f2e2c0"), "pattern": 24, "props": ["popcorn", "star", "balloons", "star", "popcorn"]},
		{"name": "Throne Room", "mat": Color("6a3f5e"), "line": Color("e8c57a"), "pattern": 21, "props": ["candle", "star", "candle", "star", "candle"]},
		{"name": "Grave Goods", "mat": Color("4b5a55"), "line": Color("b9c0a4"), "pattern": 22, "props": ["grave", "candle", "ghost", "grave", "pumpkin"]},
	]
	dark = Color("0b0806")
	danger = Color("e02a1a")
	danger_disc = Color("8a1a10")
	danger_dashes = 18.0
	shine_from = 0.8
	shine_to = 0.95


func mat(c: Color, bare := false) -> Material:
	return paper(c, float(bare))


## What the map stands on, see Maps.scene().
func place() -> String:
	return Maps.scene(map)


# --- paper ---

## Painted card, or bare corrugated cardboard with kraft = 1.
func paper(c: Color, kraft := 0.0, line := 0.0) -> Material:
	var key := [c, kraft, line]
	if not _papers.has(key):
		var m := shader("paper", {"col": c if kraft > 0.0 else c.lerp(Color("c9a070"), 0.1), "kraft": kraft})
		if line > 0.0:
			var o := StandardMaterial3D.new()
			o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			o.albedo_color = cut
			o.cull_mode = BaseMaterial3D.CULL_FRONT
			o.grow = true
			o.grow_amount = line
			m.next_pass = o
		_papers[key] = m
	return _papers[key]


## A ball folded from few facets.
func ball(r: float, flat := 1.0) -> SphereMesh:
	var key := [r, flat]
	if not _balls.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0 * flat
		m.radial_segments = 8
		m.rings = 4
		_balls[key] = m
	return _balls[key]


# --- light and floor ---

func light() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = PLACES[place()].sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("dfe6f2")
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.ssao_enabled = contact_shadows
	e.ssao_radius = 1.2
	e.ssao_intensity = 2.5
	var world := WorldEnvironment.new()
	world.environment = e
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_color = Color("fff2dc")
	sun.light_energy = 1.0
	sun.light_angular_distance = 2.0
	sun.shadow_enabled = true
	sun.shadow_bias = 0.15
	sun.shadow_normal_bias = 3.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 135.0
	root.add_child(sun)
	if has("blood"):  # the mat turns red, not the light, so yellow and orange tanks stay easy to tell apart
		e.background_color = Color("3a1d2a")
		e.ambient_light_color = Color("e3d2e2")
		sun.light_color = Color("ffeadf")
	elif has("moon"):  # a cool night with long shadows
		e.background_color = Color("1d2140")
		e.ambient_light_color = Color("bcc3e2")
		sun.light_color = Color("eceeff")
		sun.rotation_degrees.x = -42.0


## The mat's colour under the active rules. `key` is "mat" or "line".
func _mat(key: String) -> Color:
	var c: Color = look()[key]
	if has("moon"):
		c = moon_mat if key == "mat" else moon_line
	if has("blood"):
		c = c.lerp(blood_mat if key == "mat" else blood_line, 0.8)
	return c


func floor_material() -> ShaderMaterial:
	return shader("floor", {
		"pattern": look().pattern, "mat_col": _mat("mat"), "line_col": _mat("line"), "moon": float(has("moon")), "cut": cut, "film": Color("7fc0de"),
		"tissue_a": Color("8f1f1c"), "tissue_b": Color("d2401f"), "tissue_c": Color("b0281c"), "tissue_edge": paper_yellow,
		"swirl_a": Color("6b4aa0"), "swirl_b": Color("3a2468"), "timer_col": paper_yellow, "burnt": Color("2a1a12"),
		"ice": float(has("ice")), "hole": float(has("hole")),
	})


func pit() -> void:
	var funnel := Shapes.lathe([Vector2(0.1, -PIT), Vector2(HOLE * 0.55, -2.0), Vector2(HOLE * 0.9, -0.7), Vector2(HOLE + 0.05, 0.0)], 40)
	Shapes.put(root, funnel, shader("hole", {"col": Color("8a5fd0"), "depth": PIT}), Vector3.ZERO, Vector3.ZERO, false)


## Rulers around the mat. Rubber Walls swaps them for erasers, No Edges for marching tape.
func rim() -> void:
	var under: Color = look().mat.darkened(0.5)
	for side in 4:
		var long: bool = side < 2
		var length: float = (HALF.x if long else HALF.y) * 2.0
		var out := Vector3(0, 0, -1) if side == 0 else Vector3(0, 0, 1) if side == 1 else Vector3(-1, 0, 0) if side == 2 else Vector3(1, 0, 0)
		var edge := out * (HALF.y if long else HALF.x)
		var along := Vector3.RIGHT if long else Vector3.BACK
		var turn := Vector3(0, 0.0 if long else PI / 2.0, 0)
		var size := Vector3(length + (3.2 if long else 0.0), DROP - 0.02, 1.6)
		Shapes.put(root, Shapes.box(size, 0.05), paper(under), edge + out * 0.8 + Vector3(0, -DROP / 2.0 - 0.02, 0), turn)
		if has("wrap"):
			var q := PlaneMesh.new()
			q.size = Vector2(length, 1.5)
			var facing: float = atan2(out.x, out.z)  # turns the strip's own +Z, where UV.y = 1, outward
			Shapes.put(root, q, shader("washi", {"col": washi_y if long else washi_x, "pale": cut, "len": length}), edge + out * 0.75 + Vector3(0, 0.03, 0), Vector3(0, facing, 0), false)
			Shapes.put(root, Shapes.box(Vector3(1.6, 0.06, 1.6), 0.02), paper(cut), Vector3([-1, 1, -1, 1][side] * (HALF.x + 0.78), 0.02, [-1, -1, 1, 1][side] * (HALF.y + 0.78)), Vector3.ZERO, false)
		elif has("rubber"):
			var n := 8 if long else 5
			for i in n:
				var step := length / n
				var at := edge + out * 0.65 + along * ((i + 0.5) * step - length / 2.0) + Vector3(0, 0.3, 0)
				Shapes.put(root, Shapes.box(Vector3(step - 0.1, 0.7, 1.25), 0.25), paper(rubber if i % 2 == 0 else rubber.lightened(0.18)), at, turn)
		elif place() != "craft":
			_places.border(place(), edge + out * 0.65, along, length, turn)
		else:
			Shapes.put(root, Shapes.box(Vector3(length + (2.6 if long else 0.0), 0.5, 1.3), 0.06), shader("ruler", {"wood": ruler, "ink": printed, "inner": HALF}), edge + out * 0.65 + Vector3(0, 0.22, 0), turn)
	if not has("wrap"):
		for x in ([-1, 1] if place() == "craft" or has("rubber") else []):
			for z in [-1, 1]:  # a push pin holds each corner
				var at := Vector3(x * (HALF.x + 0.65), 0.45, z * (HALF.y + 0.65))
				Shapes.put(root, Shapes.rod(0.75, 0.65, 0.25, 8), paper(cut), at + Vector3(0, 0.12, 0))
				Shapes.put(root, Shapes.rod(0.38, 0.32, 0.7, 8), paper(cut), at + Vector3(0, 0.55, 0))
				Shapes.put(root, Shapes.rod(0.55, 0.62, 0.22, 8), paper(cut), at + Vector3(0, 0.95, 0))


# --- walls ---

func wall(rect: Rect2) -> Node3D:
	var node := Node3D.new()
	var mid := rect.get_center()
	node.position = Shapes.at(mid.x, mid.y)
	root.add_child(node)
	var size := rect.size * U
	var long := 0 if size.x >= size.y else 1
	var n := maxi(1, roundi(size[long] / 5.2))  # a long wall is a row of boxes
	for i in n:
		var box := Vector3(size.x, WALL, size.y)
		var at := Vector3.ZERO
		var axis := long * 2
		box[axis] = size[long] / n
		at[axis] = (i + 0.5) * size[long] / n - size[long] / 2.0
		if has("rubber"):
			_eraser(node, box, at)
		elif place() != "craft":
			_places.wall(place(), node, box, at)
		else:
			_carton(node, box, at, i == 0 or long == 1, i == n - 1 or long == 1)
		if has("ice"):
			_snow(node, box, at)
	return node


func _carton(node: Node3D, box: Vector3, at: Vector3, left: bool, right: bool) -> void:
	var top := at + Vector3(0, WALL, 0)
	Shapes.put(node, Shapes.box(box - Vector3(0.04, 0, 0.04), 0.03), paper(cardboard[rng.randi() % 3], 1.0), at + Vector3(0, WALL / 2.0, 0))
	Shapes.put(node, Shapes.box(Vector3(box.x + 0.02, 0.9, 0.7), 0.02), paper(tape), top + Vector3(0, -0.44, 0))
	# Short, steep flaps: decoration that can't be mistaken for more wall.
	for s in [-1, 1]:
		if (s < 0 and not left) or (s > 0 and not right):
			continue
		var hinge := Node3D.new()
		hinge.position = top + Vector3(s * box.x / 2.0, -0.02, 0)
		hinge.rotation.z = -s * 1.0
		node.add_child(hinge)
		Shapes.put(hinge, Shapes.box(Vector3(0.75, 0.07, box.z - 0.08), 0.02), paper(flap, 1.0), Vector3(s * 0.37, 0, 0))
	# Printed on the front: which way is up.
	for s in [-1, 1]:
		var x: float = s * minf(0.62, box.x * 0.22)
		Shapes.put(node, Shapes.box(Vector3(0.2, 0.62, 0.03), 0.01), paper(printed), at + Vector3(x, 0.6, box.z / 2.0), Vector3.ZERO, false)
		Shapes.put(node, Shapes.rod(0.38, 0.0, 0.45, 3), paper(printed), at + Vector3(x, 1.12, box.z / 2.0), Vector3.ZERO, false).scale = Vector3(1, 1, 0.08)
	if not has("ice"):
		_write(node, LABELS[(_label + map * 3) % LABELS.size()], top + Vector3(0, 0.02, box.z / 4.0 + 0.17), box.x * 0.8, (box.z / 2.0 - 0.35) * 0.75)
		_label += 1


## Rubber Walls: giant pink erasers in paper sleeves.
func _eraser(node: Node3D, box: Vector3, at: Vector3) -> void:
	Shapes.put(node, Shapes.box(box - Vector3(0.05, 0, 0.05), 0.32), paper(rubber), at + Vector3(0, WALL / 2.0, 0))
	var sleeve := Vector3(box.x * 0.5, WALL + 0.02, box.z + 0.02) if box.x >= box.z else Vector3(box.x + 0.02, WALL + 0.02, box.z * 0.5)
	Shapes.put(node, Shapes.box(sleeve, 0.2), paper(rubber_sleeve), at + Vector3(0, WALL / 2.0 + 0.01, 0))
	if not has("ice"):
		_write(node, "BOING", at + Vector3(0, WALL + 0.05, 0.35), sleeve.x * 0.75, sleeve.z * 0.6, cut)


func _snow(node: Node3D, box: Vector3, at: Vector3) -> void:
	var nx := maxi(2, roundi(box.x / 1.5))
	var nz := maxi(2, roundi(box.z / 1.5))
	for x in nx:
		for z in nz:
			var puff := Shapes.put(node, ball(1.0, 0.45), paper(cotton), at + Vector3(((x + 0.5) / nx - 0.5) * (box.x - 0.35), WALL + 0.02, ((z + 0.5) / nz - 0.5) * (box.z - 0.35)), Vector3(0, rng.randf() * TAU, 0))
			puff.scale = Vector3.ONE * rng.randf_range(0.72, 0.95)
	var i := 0
	var w := -box.x / 2.0 + 0.3
	while w < box.x / 2.0 - 0.1:  # paper icicles
		var h := rng.randf_range(0.5, 1.1)
		Shapes.put(node, Shapes.rod(0.0, 0.24, h, 3), paper(paper_ice), at + Vector3(w, WALL - h / 2.0, box.z / 2.0), Vector3.ZERO, false).scale = Vector3(1, 1, 0.2)
		w += rng.randf_range(0.36, 0.5)
		i += 1


func _write(node: Node3D, text: String, at: Vector3, wide: float, tall: float, c := printed) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 0
	l.modulate = c
	l.shaded = true
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.pixel_size = minf(minf(wide / (text.length() * 42.0), tall / 64.0), 0.02)
	l.position = at
	l.rotation = Vector3(-PI / 2, 0, 0)
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(l)


# --- moving, bouncy and flimsy things. Pink rubber always means it bounces.

## A paper box that rips open: pale, with dashed lines to cut along. In Paper Town they are little houses.
func soft_wall(rect: Rect2) -> Node3D:
	var node := Node3D.new()
	var mid := rect.get_center()
	node.position = Shapes.at(mid.x, mid.y)
	root.add_child(node)
	var size := rect.size * U
	var box := Vector3(size.x - 0.04, WALL, size.y - 0.04)
	var house: bool = look().pattern == 10
	var white := Color("f3ead6")
	Shapes.put(node, Shapes.box(box, 0.02), paper(white), Vector3(0, WALL / 2.0, 0))
	if house:
		var roof: Color = [Color("c98d7c"), Color("8fa6a0"), Color("b9a27c"), Color("a58db0")][rng.randi() % 4]
		for s in [-1, 1]:  # two folded halves, meeting in a ridge
			Shapes.put(node, Shapes.box(Vector3(box.x, 0.08, box.z * 0.53), 0.02), paper(roof if s < 0 else roof.lightened(0.14)), Vector3(0, WALL + 0.24, s * box.z * 0.25), Vector3(s * 0.22, 0, 0))
		for i in 3:
			var pane := Vector3(0.7, 1.15, 0.05) if i == 1 else Vector3(0.8, 0.7, 0.05)
			Shapes.put(node, Shapes.box(pane, 0.01), paper(printed if i == 1 else Color("7f9fb0")), Vector3((i - 1) * box.x * 0.3, 0.6 if i == 1 else 0.95, box.z / 2.0), Vector3.ZERO, false)
	else:
		var top := WALL + 0.015
		var across := maxi(3, roundi(box.x / 0.7))
		var down := maxi(3, roundi(box.z / 0.7))
		for i in across:
			for s in [-1, 1]:
				Shapes.put(node, Shapes.box(Vector3(0.36, 0.03, 0.1), 0.01), paper(printed), Vector3(((i + 0.5) / across - 0.5) * (box.x - 0.4), top, s * (box.z / 2.0 - 0.25)), Vector3.ZERO, false)
		for i in down:
			for s in [-1, 1]:
				Shapes.put(node, Shapes.box(Vector3(0.1, 0.03, 0.36), 0.01), paper(printed), Vector3(s * (box.x / 2.0 - 0.25), top, ((i + 0.5) / down - 0.5) * (box.z - 0.4)), Vector3.ZERO, false)
		if not has("ice"):
			_write(node, "RIP ME" if box.x > 3.0 else "RIP", Vector3(0, WALL + 0.03, 0), box.x * 0.6, box.z * 0.5)
	if has("ice"):
		_snow(node, box, Vector3.ZERO)
	return node


## A matchbox: arrows on top show that it slides.
func sliding_wall(rect: Rect2) -> Node3D:
	var node := Node3D.new()
	root.add_child(node)
	var mid := rect.get_center()
	node.position = Shapes.at(mid.x, mid.y)
	var size := rect.size * U
	var box := Vector3(size.x, WALL, size.y)
	var wide := box.x >= box.z  # it slides the long way
	Shapes.put(node, Shapes.box(box - Vector3(0.04, 0, 0.04), 0.04), paper(rubber if has("rubber") else Color("b7584a")), Vector3(0, WALL / 2.0, 0))
	Shapes.put(node, Shapes.box(Vector3(box.x * (0.86 if wide else 0.8), 0.04, box.z * (0.8 if wide else 0.86)), 0.01), paper(cut), Vector3(0, WALL + 0.01, 0), Vector3.ZERO, false)
	Shapes.put(node, Shapes.box(Vector3(box.x * 0.9, 0.8, 0.05), 0.01), paper(Color("4a3a36")), Vector3(0, 0.95, box.z / 2.0), Vector3.ZERO, false)
	if has("ice"):
		_snow(node, box, Vector3.ZERO)
		return node
	var long := maxf(box.x, box.z)
	for s in [-1, 1]:
		var arrow := Shapes.cutout([Vector2(0, 0.75), Vector2(1.0, 0), Vector2(0, -0.75)], 0.03)
		Shapes.put(node, arrow, paper(printed), Vector3(s * long * 0.2, WALL + 0.05, 0) if wide else Vector3(0, WALL + 0.05, s * long * 0.2), Vector3(-PI / 2, 0, (0.0 if s > 0 else PI) if wide else -s * PI / 2.0), false)
	return node


## A pinball bumper made of a jar lid with a thick rubber ring.
func bumper(at: Vector3, r: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	root.add_child(node)
	Shapes.put(node, Shapes.rod(r * 0.8, r * 0.72, 1.3, 14), paper(cut), Vector3(0, 0.65, 0))
	Shapes.put(node, Shapes.lathe([Vector2(r * 0.7, 0.05), Vector2(r * 0.95, 0.0), Vector2(r, 0.35), Vector2(r * 0.95, 0.75), Vector2(r * 0.7, 0.8)], 16), paper(rubber))
	Shapes.put(node, Shapes.rod(r * 0.86, r * 0.8, 0.3, 14), paper(rubber.darkened(0.12)), Vector3(0, 1.4, 0))
	Shapes.put(node, Shapes.star(5, r * 0.62, r * 0.3, 0.05), paper(cut), Vector3(0, 1.58, 0), Vector3(-PI / 2, 0, 0), false)
	if has("ice"):
		for i in 5:
			Shapes.put(node, ball(r * 0.24, 0.5), paper(cotton), Vector3(cos(i * TAU / 5.0) * r * 0.66, 1.5, sin(i * TAU / 5.0) * r * 0.66))
	return node


## A pencil spinning on a push pin, or a clock hand if it is very long.
func arm(at: Vector3, long: float, thick: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	root.add_child(node)
	var flat := Vector3(0, 0, PI / 2)
	if long > 8.0:
		var dark_card := Color("3b3336")
		Shapes.put(node, Shapes.box(Vector3((long + thick) * 2.0 - 2.4, 1.0, thick * 1.7), 0.08), paper(dark_card), Vector3(0, 0.75, 0))
		for s in [-1, 1]:  # blunt, so what you see is what you hit
			Shapes.put(node, Shapes.rod(thick, thick, 1.1, 10), paper(paper_red if s > 0 else dark_card), Vector3(s * long, 0.75, 0))
		Shapes.put(node, Shapes.box(Vector3(long * 1.6, 0.04, thick * 0.4), 0.01), paper(cut), Vector3(0, 1.27, 0), Vector3.ZERO, false)
	else:
		var c := Color("63a06a")
		var y := maxf(thick, 0.85)
		Shapes.put(node, Shapes.rod(thick, thick, long * 2.0 - 1.4, 6), paper(c), Vector3(0, y, 0), flat)
		Shapes.put(node, Shapes.rod(thick * 0.45, thick, 1.0, 6), paper(Color("e5c08d")), Vector3(-long + 0.2, y, 0), flat)
		Shapes.put(node, Shapes.rod(thick * 0.2, thick * 0.45, thick, 6), paper(printed), Vector3(-long - thick * 0.5, y, 0), flat)
		Shapes.put(node, Shapes.rod(thick * 1.04, thick * 1.04, 0.6, 6), paper(Color("c9c4b8")), Vector3(long - 0.5, y, 0), flat)
		Shapes.put(node, Shapes.rod(thick * 0.96, thick * 0.96, 0.2 + thick, 8), paper(rubber), Vector3(long - 0.1 + thick * 0.5, y, 0), flat)
	Shapes.put(node, Shapes.rod(0.85, 0.75, 0.3, 10), paper(cut), Vector3(0, 1.6, 0))
	Shapes.put(node, Shapes.rod(0.42, 0.36, 0.7, 8), paper(cut), Vector3(0, 2.0, 0))
	return node


## A cardboard roll. The coloured ring says which mouth it leads to.
func tube(at: Vector3, out: Vector2, pair: int) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = -out.angle()
	root.add_child(node)
	var c: Color = [Color("9fdcb0"), Color("cbbcf0")][pair % 2]
	var back := 3.1
	var on_side := Vector3(0, 0, -PI / 2)  # the lathe's up becomes +X, where it opens
	var r := 1.55
	Shapes.put(node, Shapes.lathe([Vector2(r, -back), Vector2(r, 0.1), Vector2(r - 0.22, 0.1), Vector2(r - 0.22, -back)], 16), paper(flap, 1.0), Vector3(0, r - 0.25, 0), on_side)
	Shapes.put(node, Shapes.lathe([Vector2(r + 0.05, -0.75), Vector2(r + 0.05, 0.14), Vector2(r - 0.26, 0.14)], 16), paper(c), Vector3(0, r - 0.25, 0), on_side)
	Shapes.put(node, Shapes.rod(r - 0.2, r - 0.2, 0.05, 16), paper(Color("1a120e")), Vector3(-1.0, r - 0.25, 0), on_side, false)
	var arrow := Shapes.cutout([Vector2(-0.45, 0.45), Vector2(0.45, 0), Vector2(-0.45, -0.45)], 0.03)
	for s in 2:
		Shapes.put(node, arrow, paper(c), Vector3(1.0 + s * 0.7, 0.04, 0), Vector3(-PI / 2, 0, PI), false)


func gap_look() -> Dictionary:
	if look().name == "Paper Meadow":  # the ponds
		return {"top": Color("a98a5e"), "deep": Color("3f8fb5"), "lip": cut, "depth": 1.3, "waves": 1.0}
	return {"top": Color("a87a4c"), "deep": Color("140d0a"), "lip": cut}


func scrap(parent: Node3D, at: Vector3) -> void:
	var c: Color = rubber if has("rubber") else cardboard[rng.randi() % 3]
	var s := Shapes.put(parent, Shapes.rod(0.5, 0.5, 0.05, rng.randi_range(3, 5)), paper(c, 0.0 if has("rubber") else 1.0), at, Vector3(0, rng.randf() * TAU, 0), false)
	s.scale = Vector3(rng.randf_range(0.5, 1.3), 1.0, rng.randf_range(0.4, 0.9))


func debris(kind: String) -> Array:
	if kind == "dust":
		return [Shapes.box(Vector3(0.3, 0.03, 0.22), 0.01), paper(cotton if has("ice") else tape)]
	return [Shapes.box(Vector3(0.7, 0.06, 0.5), 0.02), paper(rubber) if has("rubber") else paper(cardboard[0], 1.0)]


## A scrunched paper ball with cut-out flames.
func rock_model(n: Node3D) -> Array:
	var body := Node3D.new()
	n.add_child(body)
	var tumbling := Node3D.new()
	body.add_child(tumbling)
	Shapes.put(tumbling, Shapes.lathe([Vector2(0, -1.05), Vector2(0.85, -0.6), Vector2(1.15, 0.05), Vector2(0.75, 0.8), Vector2(0, 1.0)], 7), paper(scrunched, 0.0, 0.07))
	for i in 4:
		Shapes.put(tumbling, Shapes.box(Vector3(1.0, 0.75, 0.9), 0.05), paper(scrunched.lightened(0.12 * (i % 2))), Vector3(cos(i * 1.9), sin(i * 2.7), sin(i * 1.9)) * 0.4, Vector3(i, i * 2.0, i * 0.7))
	var up := Vector3(-7, 26, 0).normalized()
	var tilt := Quaternion(Vector3.UP, up)
	for i in 5:
		var tall: float = [4.6, 3.4, 3.4, 2.6, 2.0][i]
		var side: float = [0.0, -0.55, 0.55, 0.0, 0.0][i]
		var c: Color = [paper_red, paper_red, paper_red, paper_orange, paper_yellow][i]
		var wide: float = [0.9, 0.6, 0.6, 0.62, 0.36][i]
		var f := Shapes.put(body, Shapes.rod(wide, 0.0, tall, 3), paper(c, 0.0, 0.05 if i < 3 else 0.0), tilt * Vector3(side, tall / 2.0 + 0.4, i * 0.06 - 0.3))
		f.quaternion = tilt * Quaternion(Vector3.BACK, -side * 0.35)
		f.scale.z = 0.1
	return [body, tumbling]


# --- the desk ---

func scenery() -> void:
	_label = 0
	_bats.clear()
	if has("blood"):
		_bat_flock()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 300)
	desk_mat = shader("desk", {"wood_a": PLACES[place()].a, "wood_b": PLACES[place()].b, "place": PLACES[place()].desk, "hole": HOLE + 0.3 if has("hole") else 0.0})
	Shapes.put(root, plane, desk_mat, Vector3(0, -DROP, 0), Vector3.ZERO, false)
	# [where, size, turn]. Things in front stay low, so they can't cover the fight.
	var spots := [
		[Vector3(-23, 0, -25), 1.0], [Vector3(-6, 0, -25.5), 1.0], [Vector3(9, 0, -25), 1.0], [Vector3(24, 0, -25.5), 1.0],
		[Vector3(-40, 0, -10), 1.0], [Vector3(40.5, 0, -9), 1.0], [Vector3(-40, 0, 9), 1.0], [Vector3(40, 0, 10), 1.0],
		[Vector3(-17, 0, 25), 0.7], [Vector3(19, 0, 25), 0.7],
	]
	var boss: bool = Maps.LIST[map].get("solo", "") == "boss"
	if boss:  # something grand behind the arena
		var n := Node3D.new()
		n.position = Vector3(0, -DROP, -24.6)
		root.add_child(n)
		_places.landmark(place(), n)
	for i in spots.size():
		if boss and i in [1, 2]:
			continue
		var kind: String = look().props[(i * 2 + i / 5) % look().props.size()]
		var n := Node3D.new()
		n.position = spots[i][0] + Vector3(rng.randf_range(-1.5, 1.5), -DROP, 0)
		n.scale = Vector3.ONE * float(spots[i][1])
		var upright := i >= 4 and i < 8
		n.rotation.y = rng.randf_range(-0.16, 0.16) + (PI / 2.0 if upright and kind in ["pencil", "scissors"] else 0.0)
		root.add_child(n)
		if has_method("_" + kind):
			call("_" + kind, n)
		else:
			_places.call(kind, n)


## Wind: strips of white paper, and paper planes.
func gust(parent: Node3D, kind: int) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	if kind == 0:
		Shapes.put(n, Shapes.box(Vector3(2.6, 0.03, 0.13), 0.01), paper(cut), Vector3.ZERO, Vector3.ZERO, false)
		Shapes.put(n, Shapes.box(Vector3(1.3, 0.03, 0.1), 0.01), paper(cut), Vector3(-0.5, 0, 0.32), Vector3.ZERO, false)
		return n
	var page: Color = [Color("9fdcb0"), Color("cbbcf0"), cut][rng.randi_range(0, 2)]  # no team colours
	for s in [-1, 1]:
		var wing := Shapes.cutout([Vector2(1.3, 0.0), Vector2(-1.0, 0.0), Vector2(-1.0, 0.85)], 0.05)
		var w := Shapes.put(n, wing, paper(page if s > 0 else page.darkened(0.12), 0.0, 0.05), Vector3.ZERO, Vector3(-PI / 2 - s * 0.25, 0, 0))
		w.scale.y = -s
	return n


## Vampire Hours: paper bats around the mat. They stay off it, so they can't be mistaken for anything in play.
func _bat_flock() -> void:
	for i in 7:
		var n := Node3D.new()
		root.add_child(n)
		for s in [-1, 1]:
			var hinge := Node3D.new()
			hinge.name = "L" if s < 0 else "R"
			n.add_child(hinge)
			var wing := Shapes.cutout([Vector2(0, 0.35), Vector2(0.9, 0.75), Vector2(2.0, 0.1), Vector2(1.45, 0.2), Vector2(1.1, -0.35), Vector2(0.6, -0.05), Vector2(0, -0.6)], 0.06)
			Shapes.put(hinge, wing, paper(Color("43294a"), 0.0, 0.06), Vector3.ZERO, Vector3(-PI / 2, 0, 0)).scale.x = s
		Shapes.put(n, ball(0.36), paper(Color("5a3a62")), Vector3(0, 0.05, -0.1))
		_bats.append(n)


func animate(time: float) -> void:
	var beat := floorf(time * 14.0) / 14.0
	for i in _bats.size():
		var a := time * 0.32 + i * TAU / _bats.size()
		var at := Vector3(cos(a) * (HALF.x + 4.5), 3.5 + sin(time * 1.3 + i) * 0.8, sin(a) * (HALF.y + 4.2))
		_bats[i].position = at
		_bats[i].rotation.y = -a + PI
		for wing in ["L", "R"]:
			_bats[i].get_node(wing).rotation.z = (1.0 if wing == "R" else -1.0) * sin(beat * 13.0 + i) * 0.6


func _bit() -> Color:
	return bits[rng.randi() % bits.size()]


func _pencil(n: Node3D) -> void:
	var c := _bit()
	var flat := Vector3(0, 0, PI / 2)
	Shapes.put(n, Shapes.rod(0.9, 0.9, 11, 6), paper(c), Vector3(0, 0.8, 0), flat)
	Shapes.put(n, Shapes.rod(0.9, 0.24, 2.6, 6), paper(Color("e5c08d")), Vector3(-6.8, 0.8, 0), flat)
	Shapes.put(n, Shapes.rod(0.24, 0.0, 0.8, 6), paper(c.darkened(0.5)), Vector3(-8.5, 0.8, 0), flat)
	Shapes.put(n, Shapes.rod(0.95, 0.95, 0.9, 6), paper(Color("c9c4b8")), Vector3(5.9, 0.8, 0), flat)
	Shapes.put(n, Shapes.rod(0.86, 0.86, 1.2, 6), paper(rubber), Vector3(6.9, 0.8, 0), flat)


func _pots(n: Node3D) -> void:
	for i in 3:
		var at := Vector3(i * 4.6 - 4.6, 0, sin(i * 2.0) * 1.2)
		Shapes.put(n, Shapes.rod(1.9, 2.0, 3.0, 12), paper(Color("e9e4d8")), at + Vector3(0, 1.5, 0))
		Shapes.put(n, Shapes.rod(1.75, 1.75, 0.1, 12), paper(bits[(i + map) % bits.size()]), at + Vector3(0, 3.0, 0))
		Shapes.put(n, Shapes.box(Vector3(2.0, 1.1, 0.1), 0.03), paper(bits[(i + map) % bits.size()]), at + Vector3(0, 1.4, 1.95), Vector3.ZERO, false)


func _tape(n: Node3D) -> void:
	var side := [Vector2(2.0, 0.0), Vector2(3.6, 0.0), Vector2(3.6, 1.7), Vector2(2.0, 1.7), Vector2(2.0, 0.0)]
	Shapes.put(n, Shapes.lathe(side, 16), paper(_bit()))
	Shapes.put(n, Shapes.lathe([Vector2(1.75, 0.0), Vector2(2.05, 0.0), Vector2(2.05, 1.8), Vector2(1.75, 1.8), Vector2(1.75, 0.0)], 16), paper(flap, 1.0))


func _scissors(n: Node3D) -> void:
	var c := _bit()
	for s in [-1, 1]:
		var half := Node3D.new()
		half.position.y = 0.3 + 0.12 * s
		half.rotation.y = s * 0.24
		n.add_child(half)
		Shapes.put(half, Shapes.box(Vector3(8.0, 0.16, 1.0), 0.04), paper(Color("bcc4c8")), Vector3(-3.4, 0, 0))
		var loop := Shapes.put(half, Shapes.lathe([Vector2(1.0, 0.0), Vector2(1.7, 0.0), Vector2(1.7, 0.6), Vector2(1.0, 0.6), Vector2(1.0, 0.0)], 10), paper(c), Vector3(3.6, -0.3, s * -0.9))
		loop.scale = Vector3(1.4, 1, 1)
	Shapes.put(n, Shapes.rod(0.4, 0.4, 0.4, 8), paper(Color("8d9599")), Vector3(0, 0.5, 0))


func _crayons(n: Node3D) -> void:
	for i in 3:
		var c := bits[(i * 2 + map) % bits.size()]
		var one := Node3D.new()
		one.position = Vector3(sin(i * 2.4) * 1.5, 0.65, i * 1.7 - 1.7)
		one.rotation.y = sin(i * 3.1) * 0.2
		n.add_child(one)
		var flat := Vector3(0, 0, PI / 2)
		Shapes.put(one, Shapes.rod(0.65, 0.65, 6.0, 8), paper(c), Vector3.ZERO, flat)
		Shapes.put(one, Shapes.rod(0.69, 0.69, 4.0, 8), paper(c.lightened(0.35)), Vector3(0.2, 0, 0), flat)
		Shapes.put(one, Shapes.rod(0.5, 0.2, 1.0, 8), paper(c), Vector3(-3.5, 0, 0), flat)


func _glue(n: Node3D) -> void:
	Shapes.put(n, Shapes.lathe([Vector2(0, 0), Vector2(1.9, 0), Vector2(1.9, 3.6), Vector2(1.1, 4.6), Vector2(0, 4.6)], 10), paper(cut))
	Shapes.put(n, Shapes.rod(1.0, 0.3, 1.8, 8), paper(paper_orange), Vector3(0, 5.4, 0))
	Shapes.put(n, Shapes.box(Vector3(2.4, 1.7, 0.1), 0.03), paper(_bit()), Vector3(0, 1.9, 1.85))
	Shapes.put(n, Shapes.rod(1.3, 1.1, 0.1, 9), paper(cut.darkened(0.04)), Vector3(3.2, 0.05, 0.8))


func _spool(n: Node3D) -> void:
	for i in 2:
		var c := _bit()
		var at := Vector3(i * 4.6 - 2.3, 0, i * 0.9)
		for y in [0.2, 3.2]:
			Shapes.put(n, Shapes.rod(1.8, 1.8, 0.4, 10), paper(Color("d9b27c")), at + Vector3(0, y, 0))
		for k in 4:
			Shapes.put(n, Shapes.rod(1.45, 1.45, 0.62, 10), paper(c if k % 2 else c.lightened(0.1)), at + Vector3(0, 0.75 + k * 0.63, 0), Vector3(0, k * 0.3, 0))
		Shapes.put(n, Shapes.rod(0.5, 0.5, 0.05, 8), paper(printed), at + Vector3(0, 3.42, 0))


func _buttons(n: Node3D) -> void:
	for i in 4:
		var c := bits[(i + map) % bits.size()]
		var at := Vector3(i * 3.1 - 4.6, 0.2 + 0.35 * (i % 2), sin(i * 2.2) * 1.3)
		Shapes.put(n, Shapes.rod(1.7, 1.6, 0.4, 12), paper(c), at, Vector3(0.12 * (i % 2), 0, 0))
		for x in [-0.4, 0.4]:
			for z in [-0.4, 0.4]:
				Shapes.put(n, Shapes.rod(0.2, 0.2, 0.05, 6), paper(printed), at + Vector3(x, 0.25, z), Vector3.ZERO, false)


func _notes(n: Node3D) -> void:
	for i in 5:
		Shapes.put(n, Shapes.box(Vector3(6.0, 0.28, 5.4), 0.03), paper([paper_yellow, bits[5], paper_yellow, Color("9fdcb0"), paper_yellow][i]), Vector3(0, 0.15 + i * 0.28, 0), Vector3(0, sin(i * 2.0) * 0.12, 0))
	for i in 3:
		Shapes.put(n, Shapes.box(Vector3(4.0 - i * 0.7, 0.02, 0.22), 0.005), paper(printed), Vector3(-0.3 * i, 1.44, i * 1.2 - 1.2), Vector3(0, 0.05, 0), false)
