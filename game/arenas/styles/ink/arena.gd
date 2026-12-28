extends ArenaStyle
## "Living Manuscript": castles drawn on a page of an old spellbook. Flat colour, ink outlines and pen hatching, no soft light.
## The floor is drawn from the cardboard style's list of maps, so a new map needs nothing here.
## Everything on a wall is one mesh, see _put(), because every separate piece costs another outline.

const DROP := 1.1
## What tells the places apart, see Maps.scene(): the walls' stone and roofs, the painted frame, the page, and how much of the
## map's own colour the page takes. wall() builds something else for each.
const SCENES := {
	"craft": {"stone": Color("d8c08c"), "roofs": [Color("9c5a42"), Color("6d8570"), Color("a07a48")], "frame": Color("a8322a"), "corner": Color("2f5597"), "page": Color("ecdcb4"), "lean": 0.13},
	"garden": {"stone": Color("8aa468"), "roofs": [Color("5f8450"), Color("74964e"), Color("4f7a57")], "frame": Color("4f7a40"), "corner": Color("a8322a"), "page": Color("e8e4b8"), "lean": 0.25},
	"kitchen": {"stone": Color("e8d8b0"), "roofs": [Color("c89a4a"), Color("b98640"), Color("d0a85a")], "frame": Color("b5762a"), "corner": Color("6b3a24"), "page": Color("f0dcae"), "lean": 0.2},
	"school": {"stone": Color("e6dcc4"), "roofs": [Color("8a4a44"), Color("4a6a8c"), Color("5f7f58")], "frame": Color("2f5080"), "corner": Color("c99a2e"), "page": Color("e4e2cc"), "lean": 0.2},
	"workshop": {"stone": Color("dccaa4"), "roofs": [Color("7a6a58"), Color("8a6a48"), Color("68707a")], "frame": Color("5c5a58"), "corner": Color("b5762a"), "page": Color("e2dcc8"), "lean": 0.22},
	"rail": {"stone": Color("b87a5c"), "roofs": [Color("5a6a78"), Color("68504a"), Color("5a6a78")], "frame": Color("7c4030"), "corner": Color("3c5a48"), "page": Color("ead8b4"), "lean": 0.2},
	"space": {"stone": Color("b8b4c8"), "roofs": [Color("3c5490"), Color("5a4a90"), Color("2f6a88")], "frame": Color("2a3468"), "corner": Color("c99a2e"), "page": Color("d6d4dc"), "lean": 0.24},
	"haunt": {"stone": Color("a8a294"), "roofs": [Color("4a4456"), Color("54485a"), Color("43504e")], "frame": Color("4c3a58"), "corner": Color("6a7a48"), "page": Color("d8ccb0"), "lean": 0.26},
	"fair": {"stone": Color("f0e2c0"), "roofs": [Color("b4483c"), Color("3f7a78"), Color("7a5a98")], "frame": Color("b83a34"), "corner": Color("3f7a78"), "page": Color("f2dcb4"), "lean": 0.18},
}
const MARGIN := Vector2(84, 52)  ## The whole page; the floor is the 64 x 36 in its middle.

var things := preload("../things.gd").new(self)
var page := Color("ecdcb4")
var ink := Color("24130e")
var stone: Array[Color] = [Color("d8c08c"), Color("cfb682"), Color("dec896")]
var deck := Color("eddcae")
var roofs: Array[Color] = [Color("9c5a42"), Color("6d8570"), Color("a07a48")]
var wood := Color("a87a48")
var straw := Color("cfae6a")
var red := Color("a8322a")
var blue := Color("2f5597")
var green := Color("4f7a57")
var gold := Color("c99a2e")
var rubber := Color("dc7f96")       ## Pink always means it bounces, as in every style.
var frost := Color("dfeaea")
var steel := Color("b4b6ae")

var _lines := {}


func _init() -> void:
	for t: Dictionary in load("res://arenas/styles/cardboard/arena.gd").new().themes:
		var mat: Color = t.mat
		mat.v = 0.85
		themes.append({"name": t.name, "page": SCENES[Maps.scene(themes.size())].page.lerp(mat, SCENES[Maps.scene(themes.size())].lean), "line": Color.from_hsv(mat.h, minf(0.55, mat.s + 0.15), 0.42).lerp(Color("5a3420"), 0.35), "pattern": t.pattern})
	dark = Color("140b07")
	danger = Color("b01c10")
	danger_disc = Color("8a1a10")
	danger_dashes = 18.0
	shine_from = 5.0   # nothing glows on paper
	shine_to = 6.0


# --- small helpers ---

func _scene() -> Dictionary:
	return SCENES[Maps.scene(map)]


## Things from the other places, drawn with a pen.
func tint(c: Color) -> Material:
	return Shapes.paint(c.lerp(page, 0.12), 0.07)


func _at(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	root.add_child(n)
	return n


## One part of a drawing: [mesh, where, colour].
func _part(mesh: Mesh, at: Vector3, c: Color, turn := Vector3.ZERO) -> Array:
	return [mesh, Transform3D(Basis.from_euler(turn), at), c]


func _put(n: Node3D, parts: Array, line := 0.07, shadow := true) -> MeshInstance3D:
	return Shapes.put(n, Shapes.merge(parts), Shapes.merged_paint(line), Vector3.ZERO, Vector3.ZERO, shadow)


## Trains, tunnels, doors and fans: plain greys become the yellow stone of the castles.
func mat(c: Color, _bare := false) -> Material:
	return Shapes.paint(c.lerp(stone[1] * (0.35 + 0.8 * c.v), 0.75) if c.s < 0.2 and c.v > 0.3 else c, 0.07)


# --- light and floor ---

func light() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("3a2418")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = e
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.15
	sun.shadow_normal_bias = 3.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 135.0
	root.add_child(sun)


## The page's colour under the active rules.
func _page() -> Color:
	var c: Color = look().page
	if has("moon"):
		c = Color("c3c6cc")
	if has("blood"):
		c = Color("dfb5a4")
	return c


func floor_material() -> ShaderMaterial:
	return shader("floor", {
		"rune": preload("res://arenas/styles/rune.webp"), "pattern": look().pattern, "page": _page(), "line_col": look().line, "ink": ink,
		"moon": float(has("moon")), "ice": float(has("ice")), "hole": float(has("hole")),
	})


func pit() -> void:
	var funnel := Shapes.lathe([Vector2(0.1, -3.2), Vector2(HOLE * 0.55, -2.0), Vector2(HOLE * 0.9, -0.7), Vector2(HOLE + 0.05, 0.0)], 40)
	Shapes.put(root, funnel, shader("hole", {"col": Color("4a3a86"), "depth": 3.2}), Vector3.ZERO, Vector3.ZERO, false)


## A painted frame. Rubber Walls makes it pink and round, No Edges swaps it for a ribbon with arrows.
func rim() -> void:
	for side in 4:
		var long: bool = side < 2
		var length: float = (HALF.x if long else HALF.y) * 2.0
		var out: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][side]
		var edge := out * (HALF.y if long else HALF.x)
		if has("wrap"):
			var q := PlaneMesh.new()
			q.size = Vector2(length, 1.5)
			Shapes.put(root, q, shader("open_edge", {"col": green if long else blue, "pale": page, "ink": ink, "len": length}), edge + out * 0.75 + Vector3(0, 0.03, 0), Vector3(0, atan2(out.x, out.z), 0), false)
			continue
		var parts := []
		var more := 2.0 if long else 0.0
		if has("rubber"):
			var n := 8 if long else 5
			for i in n:
				parts.append(_part(Shapes.box(Vector3(length / n - 0.1, 0.7, 1.1), 0.3), Vector3((i + 0.5) * length / n - length / 2.0, 0.3, 0), rubber if i % 2 else rubber.lightened(0.2)))
		else:
			parts.append(_part(Shapes.box(Vector3(length + more, 0.45, 1.0), 0.05), Vector3(0, 0.2, 0), _scene().frame))
			var n := roundi(length / 4.0)
			for i in n:
				parts.append(_part(Shapes.box(Vector3(1.5, 0.05, 0.42), 0.02), Vector3((i + 0.5) * length / n - length / 2.0, 0.44, 0), gold))
		var bar := _put(root, parts, 0.06)
		bar.position = edge + out * 0.55
		bar.rotation.y = 0.0 if long else PI / 2.0
	if not has("wrap"):
		for x in [-1, 1]:
			for z in [-1, 1]:
				var n := _at(Vector3(x * (HALF.x + 0.55), 0, z * (HALF.y + 0.55)))
				_put(n, [_part(Shapes.box(Vector3(1.6, 0.7, 1.6), 0.08), Vector3(0, 0.33, 0), _scene().corner), _part(Shapes.box(Vector3(0.7, 0.1, 0.7), 0.03), Vector3(0, 0.7, 0), gold, Vector3(0, PI / 4, 0))], 0.06)


# --- walls ---

## A little castle: solid stone with battlements, all inside its rectangle and no taller than walls in other styles.
func wall(rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _at(Shapes.at(mid.x, mid.y))
	var size := rect.size * U
	var parts := []
	var floor_y := 1.45
	if has("rubber"):
		parts.append(_part(Shapes.box(Vector3(size.x, WALL, size.y), 0.35), Vector3(0, WALL / 2.0, 0), rubber))
		for i in maxi(1, roundi(maxf(size.x, size.y) / 2.4)):
			var k := (i + 0.5) / maxi(1, roundi(maxf(size.x, size.y) / 2.4)) - 0.5
			parts.append(_part(Shapes.rod(0.5, 0.5, 0.05, 14), Vector3(k * size.x if size.x >= size.y else 0.0, WALL + 0.01, k * size.y if size.y > size.x else 0.0), rubber.lightened(0.35)))
		_put(n, parts)
		return n
	if Maps.scene(map) not in ["craft", "haunt"]:
		_building(parts, size)
		_put(n, parts)
		return n
	var ruin := Maps.scene(map) == "haunt"
	var c: Color = frost.darkened(0.12) if has("ice") else (_scene().stone as Color).lightened(0.05 * (rng.randi() % 3))
	var top: Color = frost if has("ice") else c.lightened(0.25) if ruin else deck
	parts.append(_part(Shapes.box(Vector3(size.x, floor_y, size.y), 0.06), Vector3(0, floor_y / 2.0, 0), c))
	parts.append(_part(Shapes.box(Vector3(size.x - 1.1, 0.06, size.y - 1.1), 0.02), Vector3(0, floor_y + 0.01, 0), top))
	var tooth := Vector3(0.62, WALL - floor_y + 0.1, 0.5)
	for long in [true, false]:
		var length: float = size.x if long else size.y
		var count := maxi(2, roundi(length / 1.25))
		for i in count:
			for s in [-1, 1]:
				if ruin and rng.randf() < 0.3:
					continue  # fallen off long ago
				if not long and (i == 0 or i == count - 1):
					continue  # the corners have one already
				var along := (tooth.x / 2.0) + i * (length - tooth.x) / (count - 1) - length / 2.0
				var away: float = s * ((size.y if long else size.x) / 2.0 - tooth.z / 2.0)
				var h := tooth
				parts.append(_part(Shapes.box(h if long else Vector3(h.z, h.y, h.x), 0.05), Vector3(along, floor_y + h.y / 2.0 - 0.1, away) if long else Vector3(away, floor_y + h.y / 2.0 - 0.1, along), top if has("ice") else c))
	# bricks drawn on the front
	for y in 3:
		var x := -size.x / 2.0 + 0.5 + 0.5 * (y % 2)
		while x < size.x / 2.0 - 0.4:
			parts.append(_part(Shapes.box(Vector3(0.55, 0.035, 0.03), 0.005), Vector3(x, 0.3 + y * 0.42, size.y / 2.0), ink))
			x += rng.randf_range(1.0, 1.6)
	var towers := maxi(1, roundi(maxf(size.x, size.y) / 5.0))
	if minf(size.x, size.y) > 2.2:
		for i in towers:
			var k := (i + 0.5) / towers - 0.5
			var at := Vector3(k * size.x, 0, 0) if size.x >= size.y else Vector3(0, 0, k * size.y)
			var house := Vector2(minf((size.x - 1.5) / (towers if size.x >= size.y else 1) - 0.3, 2.6), minf((size.y - 1.5) / (1 if size.x >= size.y else towers) - 0.3, 1.9))
			if house.x < 0.8 or house.y < 0.8:
				continue
			var tile: Color = frost if has("ice") else _scene().roofs[(i + map) % 3]
			parts.append(_part(Shapes.box(Vector3(house.x - 0.2, 0.4, house.y - 0.1), 0.03), at + Vector3(0, floor_y + 0.2, 0), c))
			for s in [-1, 1]:  # two slopes meeting in a ridge
				parts.append(_part(Shapes.box(Vector3(house.x, 0.08, house.y * 0.56), 0.02), at + Vector3(0, floor_y + 0.52, s * house.y * 0.26), tile if s > 0 else tile.lightened(0.18), Vector3(s * 0.4, 0, 0)))
				for j in 2:
					parts.append(_part(Shapes.box(Vector3(house.x - 0.1, 0.03, 0.04), 0.005), at + Vector3(0, floor_y + 0.6 - j * 0.12, s * house.y * (0.2 + j * 0.16)), ink, Vector3(s * 0.4, 0, 0)))
	_put(n, parts)
	return n


## Everything but castles. Each fills its rectangle exactly, and its top is about as high as any wall.
func _building(parts: Array, size: Vector2) -> void:
	var ice := has("ice")
	var c: Color = frost.darkened(0.12) if ice else _scene().stone
	var tile: Color = frost if ice else _scene().roofs[rng.randi() % 3]
	var wide := size.x >= size.y
	var long := maxf(size.x, size.y)
	var deep := minf(size.x, size.y)
	# A place on top, `along` the longer side and `off` across it, as fractions from the middle.
	var on := func(along: float, off: float, y: float) -> Vector3: return Vector3(along * size.x, y, off * size.y) if wide else Vector3(off * size.x, y, along * size.y)
	var bar := func(along: float, across: float, h: float) -> Vector3: return Vector3(along, h, across) if wide else Vector3(across, h, along)
	match Maps.scene(map):
		"garden":  # a clipped hedge
			parts.append(_part(Shapes.box(Vector3(size.x, WALL - 0.1, size.y), 0.22), Vector3(0, (WALL - 0.1) / 2.0, 0), c))
			var n := maxi(1, roundi(long / 2.0))
			for i in n:
				var at := (i + 0.5) / n - 0.5
				parts.append(_part(Shapes.ball(minf(0.75, deep * 0.32), 0.7, false), on.call(at, 0.0, WALL - 0.15), tile))
			for i in int(size.x * size.y * 1.2) + 4:  # leaves, a pen stroke each
				parts.append(_part(Shapes.box(Vector3(0.28, 0.03, 0.06), 0.005), Vector3(rng.randf_range(-0.42, 0.42) * size.x, WALL - 0.09, rng.randf_range(-0.42, 0.42) * size.y), ink if i % 3 == 0 else c.lightened(0.3), Vector3(0, rng.randf() * PI, 0)))
			for i in int(size.x * 1.2):
				parts.append(_part(Shapes.box(Vector3(0.26, 0.05, 0.03), 0.005), Vector3(rng.randf_range(-0.45, 0.45) * size.x, rng.randf_range(0.3, 1.5), size.y / 2.0), ink, Vector3(0, 0, rng.randf_range(-0.8, 0.8))))
		"kitchen":  # a thatched cottage
			parts.append(_part(Shapes.box(Vector3(size.x, 1.3, size.y), 0.04), Vector3(0, 0.65, 0), c))
			for s in [-1, 1]:
				var turn := Vector3(s * 0.24, 0, 0) if wide else Vector3(0, 0, -s * 0.24)
				parts.append(_part(Shapes.box(bar.call(long, deep * 0.52, 0.34), 0.1), on.call(0.0, s * 0.245, 1.5), tile.lightened(0.14 * float(s < 0)), turn))
				var strokes := maxi(3, roundi(long / 0.6))
				for i in strokes:
					parts.append(_part(Shapes.box(bar.call(0.04, deep * 0.3, 0.03), 0.005), on.call((i + 0.5) / strokes - 0.5, s * 0.26, 1.69), tile.darkened(0.35), turn))
			parts.append(_part(Shapes.box(bar.call(long, 0.4, 0.2), 0.08), Vector3(0, WALL - 0.08, 0), tile.darkened(0.15)))
			parts.append(_part(Shapes.box(Vector3(0.55, 0.6, 0.55), 0.04), on.call(0.28, 0.0, WALL + 0.12), Color("b87a5c")))
			for i in maxi(1, roundi(size.x / 2.4)):
				parts.append(_part(Shapes.box(Vector3(0.55, 0.6, 0.04), 0.01), Vector3(((i + 0.5) / maxi(1, roundi(size.x / 2.4)) - 0.5) * size.x, 0.65, size.y / 2.0), ink))
		"school":  # books lying on each other
			for k in 2:
				var y := 0.475 + k * 0.95
				var cover: Color = frost.darkened(0.1 * k) if ice else _scene().roofs[(rng.randi() + k) % 3]
				parts.append(_part(Shapes.box(Vector3(size.x - 0.24, 0.68, size.y - 0.16), 0.02), Vector3(0.1, y, 0), c))
				for s in [-1, 1]:
					parts.append(_part(Shapes.box(Vector3(size.x, 0.15, size.y), 0.04), Vector3(0, y + s * 0.4, 0), cover))
				parts.append(_part(Shapes.box(Vector3(0.3, 0.95, size.y), 0.08), Vector3(-size.x / 2.0 + 0.15, y, 0), cover.darkened(0.15)))
			parts.append(_part(Shapes.box(Vector3(size.x - 1.0, 0.04, size.y - 0.7), 0.01), Vector3(0.1, WALL, 0), gold))
			parts.append(_part(Shapes.box(Vector3(size.x - 1.2, 0.05, size.y - 0.9), 0.01), Vector3(0.1, WALL, 0), c))
			for i in maxi(1, roundi(long / 2.6)):
				var at := (i + 0.5) / maxi(1, roundi(long / 2.6)) - 0.5
				parts.append(_part(Shapes.star([4, 6, 5][i % 3], minf(0.6, deep * 0.24), minf(0.28, deep * 0.1), 0.05), on.call(at * 0.8, 0.0, WALL + 0.04), ink, Vector3(-PI / 2, 0, 0)))
		"workshop":  # a half-timbered workshop, seen from above
			parts.append(_part(Shapes.box(Vector3(size.x, WALL - 0.05, size.y), 0.03), Vector3(0, WALL / 2.0, 0), c))
			for s in [-1, 1]:
				parts.append(_part(Shapes.box(bar.call(long, 0.3, 0.14), 0.02), on.call(0.0, s * (0.5 - 0.15 / deep), WALL), wood.darkened(0.3)))
			var n := maxi(1, roundi(long / 2.3))
			for i in n + 1:
				parts.append(_part(Shapes.box(bar.call(0.3, deep, 0.14), 0.02), on.call((float(i) / n - 0.5) * (1.0 - 0.3 / long), 0.0, WALL), wood.darkened(0.3)))
				if i < n:
					var way := atan2(deep - 0.4, long / n) * (1 if i % 2 else -1)
					parts.append(_part(Shapes.box(Vector3(Vector2(deep - 0.5, long / n - 0.3).length(), 0.1, 0.2), 0.02), on.call((i + 0.5) / n - 0.5, 0.0, WALL), wood.darkened(0.15), Vector3(0, way if wide else way + PI / 2, 0)))
			for i in maxi(2, roundi(size.x / 1.2)) + 1:
				parts.append(_part(Shapes.box(Vector3(0.2, 1.6, 0.05), 0.01), Vector3((float(i) / maxi(2, roundi(size.x / 1.2)) - 0.5) * (size.x - 0.2), 0.9, size.y / 2.0), wood.darkened(0.3)))
		"rail":  # an engine shed of brick
			parts.append(_part(Shapes.box(Vector3(size.x, 1.6, size.y), 0.04), Vector3(0, 0.8, 0), c))
			parts.append(_part(Shapes.box(Vector3(size.x, 0.2, size.y), 0.03), Vector3(0, 1.6, 0), c.lightened(0.3)))
			parts.append(_part(Shapes.box(Vector3(size.x - 0.7, 0.24, size.y - 0.7), 0.04), Vector3(0, 1.72, 0), tile.lightened(0.15)))
			var n := maxi(1, roundi(long / 1.5))
			for i in n:  # glass in the roof
				parts.append(_part(Shapes.box(bar.call(long / n * 0.55, deep * 0.4, 0.08), 0.02), on.call(((i + 0.5) / n - 0.5) * (1.0 - 0.7 / long), 0.0, 1.86), Color("cfe0dc")))
			for y in 4:
				var x := -size.x / 2.0 + 0.4 + 0.4 * (y % 2)
				while x < size.x / 2.0 - 0.3:
					parts.append(_part(Shapes.box(Vector3(0.5, 0.035, 0.03), 0.005), Vector3(x, 0.25 + y * 0.35, size.y / 2.0), ink))
					x += rng.randf_range(0.8, 1.3)
		"space":  # an observatory, a dome beside a dome
			parts.append(_part(Shapes.box(Vector3(size.x, 1.35, size.y), 0.04), Vector3(0, 0.675, 0), c))
			parts.append(_part(Shapes.box(Vector3(size.x - 0.3, 0.1, size.y - 0.3), 0.02), Vector3(0, 1.38, 0), c.lightened(0.35)))
			var n := maxi(1, roundi(long / maxf(deep, 1.8)))
			for i in n:
				var r := minf(deep, long / n) * 0.44
				var at: Vector3 = on.call((i + 0.5) / n - 0.5, 0.0, 1.35)
				parts.append(_part(Shapes.lathe([Vector2(r, 0), Vector2(r * 0.9, 0.35), Vector2(r * 0.6, 0.62), Vector2(0, 0.75)], 16), at, tile))
				parts.append(_part(Shapes.star(5, r * 0.42, r * 0.2, 0.04), at + Vector3(0, 0.77, 0), gold, Vector3(-PI / 2, 0, 0)))
		"fair":  # a striped pavilion
			var n := maxi(3, roundi(long / 0.9)) | 1
			for i in n:
				var cloth := c if i % 2 else tile
				var at := (i + 0.5) / n - 0.5
				parts.append(_part(Shapes.box(bar.call(long / n, deep, 1.45), 0.01), on.call(at, 0.0, 0.725), cloth))
				for s in [-1, 1]:
					parts.append(_part(Shapes.box(bar.call(long / n, deep * 0.52, 0.12), 0.01), on.call(at, s * 0.245, 1.62), cloth.lightened(0.12 * float(s < 0)), Vector3(s * 0.3, 0, 0) if wide else Vector3(0, 0, -s * 0.3)))
			for s in [-1, 1]:
				parts.append(_part(Shapes.ball(0.22, 1.0, false), on.call(s * (0.5 - 0.3 / long), 0.0, WALL + 0.05), gold))


## Bales of straw: soft, and they burst.
func soft_wall(rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _at(Shapes.at(mid.x, mid.y))
	var size := rect.size * U
	var parts := []
	var c := frost.darkened(0.06) if has("ice") else straw
	for i in 2:
		parts.append(_part(Shapes.box(Vector3(size.x, WALL / 2.0 - 0.02, size.y), 0.22), Vector3(0, WALL * (i + 0.5) / 2.0, 0), c.lightened(0.12 * i)))
	var count := maxi(2, roundi(size.x / 1.4))
	for i in count:  # twine
		var x := ((i + 0.5) / count - 0.5) * size.x
		parts.append(_part(Shapes.box(Vector3(0.1, WALL + 0.02, size.y + 0.02), 0.02), Vector3(x, WALL / 2.0 + 0.01, 0), red))
	for i in int(size.x * size.y * 0.8) + 3:  # stray stalks
		parts.append(_part(Shapes.box(Vector3(0.5, 0.03, 0.05), 0.005), Vector3(rng.randf_range(-0.38, 0.38) * size.x, WALL + 0.01, rng.randf_range(-0.38, 0.38) * size.y), ink, Vector3(0, rng.randf() * PI, 0)))
	_put(n, parts)
	return n


## A siege cart, with arrows for the way it goes.
func sliding_wall(rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _at(Shapes.at(mid.x, mid.y))
	var size := rect.size * U
	var wide := size.x >= size.y
	var parts := [_part(Shapes.box(Vector3(size.x, WALL, size.y), 0.05), Vector3(0, WALL / 2.0, 0), rubber if has("rubber") else wood),
		_part(Shapes.box(Vector3(size.x - 0.6, 0.05, size.y - 0.6), 0.02), Vector3(0, WALL + 0.01, 0), deck)]
	for i in 3:  # planks
		parts.append(_part(Shapes.box(Vector3(size.x - 0.2, 0.04, 0.03), 0.01), Vector3(0, 0.45 + i * 0.5, size.y / 2.0), ink))
	for s in [-1, 1]:
		parts.append(_part(Shapes.rod(0.42, 0.42, 0.06, 14), Vector3(s * (size.x / 2.0 - 0.6), 0.45, size.y / 2.0), gold, Vector3(PI / 2, 0, 0)))
		var at: float = s * maxf(size.x, size.y) * 0.22
		parts.append(_part(Shapes.cutout([Vector2(0, 0.75), Vector2(1.0, 0), Vector2(0, -0.75)], 0.03), Vector3(at, WALL + 0.06, 0) if wide else Vector3(0, WALL + 0.06, at), red, Vector3(-PI / 2, 0, (0.0 if s > 0 else PI) if wide else -s * PI / 2.0)))
	_put(n, parts)
	return n


## A jester's drum.
func bumper(at: Vector3, r: float) -> Node3D:
	var n := _at(at)
	var parts := [_part(Shapes.rod(r, r, 1.3, 20), Vector3(0, 0.65, 0), rubber), _part(Shapes.rod(r * 0.9, r * 0.9, 0.12, 20), Vector3(0, 1.36, 0), Color("fbf1d6")),
		_part(Shapes.star(5, r * 0.6, r * 0.28, 0.05), Vector3(0, 1.45, 0), rubber.darkened(0.2), Vector3(-PI / 2, 0, 0))]
	for i in 12:
		var a := i * TAU / 12
		parts.append(_part(Shapes.box(Vector3(0.07, 1.15, 0.05), 0.01), Vector3(cos(a) * r, 0.65, sin(a) * r), ink, Vector3(0, PI / 2 - a, 0) + Vector3(0, 0, 0.35 if i % 2 else -0.35)))
	_put(n, parts)
	return n


## A great sword turning on a shield. Blunt ends, so what you see is what you hit.
func arm(at: Vector3, long: float, thick: float) -> Node3D:
	var n := _at(at)
	var y := 0.8
	_put(n, [_part(Shapes.box(Vector3(long + thick, 0.9, thick * 1.9), 0.1), Vector3((long + thick) / 2.0, y, 0), steel),
		_part(Shapes.box(Vector3(long * 0.9, 0.04, 0.1), 0.01), Vector3(long * 0.5, y + 0.47, 0), ink),
		_part(Shapes.box(Vector3(long + thick, 0.9, thick * 1.9), 0.25), Vector3(-(long + thick) / 2.0, y, 0), red),
		_part(Shapes.box(Vector3(thick * 1.2, 1.0, thick * 2.0), 0.15), Vector3(-long - thick * 0.4, y, 0), gold),
		_part(Shapes.rod(thick * 0.95, thick * 0.85, 0.5, 14), Vector3(0, 1.5, 0), blue), _part(Shapes.rod(0.4, 0.3, 0.3, 10), Vector3(0, 1.85, 0), gold)])
	return n


## A stone tunnel. The painted ring says which mouth it leads to.
func tube(at: Vector3, out: Vector2, pair: int) -> void:
	var n := _at(at)
	n.rotation.y = -out.angle()
	var side := Vector3(0, 0, -PI / 2)
	var c: Color = [green.lightened(0.25), Color("8a76b4")][pair % 2]
	var r := 1.55
	_put(n, [_part(Shapes.lathe([Vector2(r, -3.1), Vector2(r, 0.1), Vector2(r - 0.22, 0.1), Vector2(r - 0.22, -3.1)], 16), Vector3(0, r - 0.25, 0), stone[0], side),
		_part(Shapes.lathe([Vector2(r + 0.05, -0.75), Vector2(r + 0.05, 0.14), Vector2(r - 0.26, 0.14)], 16), Vector3(0, r - 0.25, 0), c, side)])
	Shapes.put(n, Shapes.rod(r - 0.2, r - 0.2, 0.05, 16), Shapes.inked(ink), Vector3(-1.0, r - 0.25, 0), side, false)
	for s in 2:
		Shapes.put(n, Shapes.cutout([Vector2(-0.45, 0.45), Vector2(0.45, 0), Vector2(-0.45, -0.45)], 0.03), Shapes.inked(c, 0.04), Vector3(1.0 + s * 0.7, 0.04, 0), Vector3(-PI / 2, 0, PI), false)


func gap_look() -> Dictionary:
	if look().name == "Paper Meadow":  # the ponds
		return {"top": Color("9a7a4a"), "deep": Color("4f86a0"), "lip": ink, "depth": 1.3, "waves": 1.0}
	return {"top": Color("a08250"), "deep": Color("120a06"), "lip": ink}


func scrap(parent: Node3D, at: Vector3) -> void:
	var s := Shapes.put(parent, Shapes.box(Vector3(0.6, 0.08, 0.45), 0.02), Shapes.inked(rubber if has("rubber") else _scene().stone, 0.03), at, Vector3(0, rng.randf() * TAU, 0), false)
	s.scale = Vector3(rng.randf_range(0.5, 1.2), 1.0, rng.randf_range(0.5, 1.1))


func debris(kind: String) -> Array:
	if kind == "dust":
		return [Shapes.box(Vector3(0.3, 0.05, 0.22), 0.01), Shapes.inked(frost if has("ice") else page, 0.03)]
	return [Shapes.box(Vector3(0.5, 0.4, 0.45), 0.04), Shapes.inked(rubber if has("rubber") else _scene().stone, 0.05)]


## A comet, as the old chronicles drew them.
func rock_model(parent: Node3D) -> Array:
	var body := Node3D.new()
	parent.add_child(body)
	var ball := Node3D.new()
	body.add_child(ball)
	_put(ball, [_part(Shapes.lathe([Vector2(0, -1.05), Vector2(0.85, -0.6), Vector2(1.15, 0.05), Vector2(0.75, 0.8), Vector2(0, 1.0)], 9), Vector3.ZERO, Color("7a6258")),
		_part(Shapes.ball(0.3), Vector3(0.7, 0.4, 0.5), Color("5c473f")), _part(Shapes.ball(0.35), Vector3(-0.6, -0.3, 0.7), Color("5c473f"))], 0.08, false)
	var up := Vector3(-7, 26, 0).normalized()
	var tilt := Quaternion(Vector3.UP, up)
	for i in 5:
		var side: float = [-0.9, 0.9, -0.45, 0.45, 0.0][i]
		var tall: float = [2.6, 2.6, 3.8, 3.8, 5.0][i]
		var f := Shapes.put(body, Shapes.rod(0.42, 0.0, tall, 6), Shapes.inked([red, red, gold, gold, red][i], 0.05), tilt * Vector3(side, tall / 2.0 + 0.5, 0), Vector3.ZERO, false)
		f.quaternion = tilt * Quaternion(Vector3.BACK, -side * 0.16)
	return [body, ball]


# --- the book and the table ---

func scenery() -> void:
	var under := PlaneMesh.new()
	under.size = Vector2(400, 300)
	desk_mat = shader("page", {"wood": 1.0, "tint": Color("6b4227"), "hole": HOLE + 0.3 if has("hole") else 0.0})
	Shapes.put(root, under, desk_mat, Vector3(0, -DROP, 0), Vector3.ZERO, false)
	# The margins, as a frame around the floor.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var out := MARGIN / 2.0
	for r: Rect2 in [Rect2(-out.x, -out.y, MARGIN.x, out.y - HALF.y), Rect2(-out.x, HALF.y, MARGIN.x, out.y - HALF.y), Rect2(-out.x, -HALF.y, out.x - HALF.x, HALF.y * 2.0), Rect2(HALF.x, -HALF.y, out.x - HALF.x, HALF.y * 2.0)]:
		for v: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, r.position, r.end, Vector2(r.position.x, r.end.y)]:
			st.set_normal(Vector3.UP)
			st.set_uv(v / MARGIN + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(v.x, 0, v.y))
	Shapes.put(root, st.commit(), shader("page", {"page": preload("page.webp"), "tint": _page().lerp(Color.WHITE, 0.35) / page.lerp(Color.WHITE, 0.35)}), Vector3(0, -0.02, 0), Vector3.ZERO, false)
	# more pages underneath, and the cover
	for side in 4:
		var long: bool = side < 2
		var way: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][side]
		var at := way * (out.y if long else out.x)
		var n := _at(at)
		n.rotation.y = 0.0 if long else PI / 2.0
		var length := (MARGIN.x if long else MARGIN.y)
		_put(n, [_part(Shapes.box(Vector3(length + 0.5, 0.35, 0.6), 0.05), Vector3(0, -0.25, 0), page.darkened(0.08)), _part(Shapes.box(Vector3(length + 1.0, 0.35, 0.6), 0.05), Vector3(0, -0.6, 0), page.darkened(0.16)), _part(Shapes.box(Vector3(length + 3.0, 0.3, 2.4), 0.1), Vector3(0, -0.95, 0), red.darkened(0.35))])
	var others: Array = things.KINDS.get(Maps.scene(map), [])
	for i in (4 if others else 0):  # what the page is about has come out of it
		var thing: Node3D = things.make(others[(i + map) % others.size()])
		thing.position = Vector3([-34.0, -8.0, 9.0, 35.0][i], -DROP, -29.5)
		thing.scale = Vector3.ONE * 0.85
		root.add_child(thing)
	_quill(_at(Vector3(-20, 0, -27.5)))
	_inkwell(_at(Vector3(24, -DROP, -29.5)))
	_seal(_at(Vector3(-37, 0, 6)), _scene().frame)
	_seal(_at(Vector3(37.2, 0, -9)), _scene().corner)


func _quill(n: Node3D) -> void:
	n.rotation.y = 0.08
	n.position.y = 0.4
	var parts := [_part(Shapes.rod(0.14, 0.05, 13.0, 6), Vector3.ZERO, deck, Vector3(0, 0, PI / 2))]
	for i in 12:
		var wide := 1.5 * sin((i + 1.5) / 13.0 * PI) + 0.3
		for s in [-1, 1]:
			parts.append(_part(Shapes.box(Vector3(0.62, 0.08, wide), 0.02), Vector3(-6.0 + i * 0.66, 0, s * wide / 2.0), [Color("e9dfc6"), Color("d8ccb0")][i % 2], Vector3(0, s * 0.5, 0)))
	parts.append(_part(Shapes.rod(0.14, 0.02, 1.0, 6), Vector3(7.0, 0, 0), ink, Vector3(0, 0, -PI / 2)))
	_put(n, parts)


func _inkwell(n: Node3D) -> void:
	_put(n, [_part(Shapes.lathe([Vector2(0, 0), Vector2(2.6, 0.1), Vector2(2.7, 1.6), Vector2(1.4, 2.5), Vector2(1.3, 3.0), Vector2(1.7, 3.2), Vector2(1.7, 3.5), Vector2(1.2, 3.5)], 14), Vector3.ZERO, blue.darkened(0.2)),
		_part(Shapes.rod(1.25, 1.25, 0.1, 14), Vector3(0, 3.35, 0), ink)])


## A drop of sealing wax with a star pressed into it.
func _seal(n: Node3D, c: Color) -> void:
	var blob := range(20).map(func(i): return Vector2.from_angle(i * TAU / 20) * (2.0 + 0.22 * sin(i * 2.3)))
	_put(n, [_part(Shapes.cutout(blob, 0.35), Vector3(0, 0.15, 0), c, Vector3(-PI / 2, 0, 0)), _part(Shapes.rod(1.45, 1.35, 0.12, 20), Vector3(0, 0.35, 0), c.lightened(0.15)),
		_part(Shapes.star(5, 1.05, 0.45, 0.08), Vector3(0, 0.44, 0), c.darkened(0.25), Vector3(-PI / 2, 0, 0))], 0.05)


## Wind: curling pen strokes, and torn page corners overhead.
func gust(parent: Node3D, kind: int) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	if kind == 0:
		_put(n, [_part(Shapes.box(Vector3(2.6, 0.03, 0.1), 0.01), Vector3.ZERO, look().line), _part(Shapes.box(Vector3(1.3, 0.03, 0.08), 0.01), Vector3(-0.5, 0, 0.32), look().line)], 0.0, false)
	else:
		_put(n, [_part(Shapes.cutout([Vector2(-0.9, -0.6), Vector2(0.8, -0.7), Vector2(1.0, 0.5), Vector2(-0.3, 0.75), Vector2(-1.0, 0.3)], 0.05), Vector3.ZERO, Color("fbf1d6"), Vector3(-PI / 2, 0, 0))], 0.05)
	return n
