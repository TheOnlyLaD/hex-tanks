extends "res://arenas/styles/cartoon/arena.gd"
## "Sweet Shop": a cake of an arena on a checked tablecloth, with walls of chocolate and wafer and sweets all around.
## Built on the cartoon style; what is here is only what differs. The floor is drawn from the cardboard style's list of maps,
## so a new map needs nothing here. It is made to be quick to draw: no outlines, no glow, and one mesh for nearly every thing.

const FALLBACK := "res://arenas/styles/cartoon/%s.gdshader"

## What tells the places apart, see Maps.scene(): the layers and topping of the walls, the edge, the tablecloth (0 checked,
## 1 striped, 2 spotted), and which sweets stand around, among the things from things.gd.
const SCENES := {
	"craft": {"a": Color("6b3a24"), "b": Color("e0a860"), "top": Color("fff2dc"), "edge": Color("d8283c"), "cloth": Color("f4e6d2"), "check": Color("7fb8c9"), "weave": 0, "own": ["_lollipop", "_cupcake", "_cone", "_macarons", "_gumdrops", "_wrapped"]},
	"garden": {"a": Color("7f9a4e"), "b": Color("f0e2b0"), "top": Color("e4f8dc"), "edge": Color("5a9a4a"), "cloth": Color("eef2d4"), "check": Color("8cc07a"), "weave": 0, "own": ["_gumdrops", "_lollipop"]},
	"kitchen": {"a": Color("c98a48"), "b": Color("f2d898"), "top": Color("ffedb8"), "edge": Color("d08a2c"), "cloth": Color("f6ead6"), "check": Color("d8a058"), "weave": 1, "own": ["_cupcake", "_macarons"]},
	"school": {"a": Color("5a68a8"), "b": Color("dcd4f0"), "top": Color("e6eeff"), "edge": Color("3f74c0"), "cloth": Color("e8ecf4"), "check": Color("88a4d0"), "weave": 0, "own": ["_wrapped", "_gumdrops"]},
	"workshop": {"a": Color("3c3440"), "b": Color("f4f0ea"), "top": Color("ece6f2"), "edge": Color("4a4050"), "cloth": Color("d8d4dc"), "check": Color("8a8698"), "weave": 1, "own": ["_wrapped", "_macarons"]},
	"rail": {"a": Color("a8622c"), "b": Color("f6ead0"), "top": Color("8c5434"), "edge": Color("9a5226"), "cloth": Color("f2e2d0"), "check": Color("a8b8c8"), "weave": 2, "own": ["_lollipop"]},
	"space": {"a": Color("4a3a80"), "b": Color("b8a4ec"), "top": Color("d6dcff"), "edge": Color("6a54b8"), "cloth": Color("3a3870"), "check": Color("5a58a0"), "weave": 2, "own": ["_gumdrops", "_macarons"]},
	"haunt": {"a": Color("38222e"), "b": Color("9a5428"), "top": Color("a4c868"), "edge": Color("6a3c78"), "cloth": Color("5a4668"), "check": Color("7c6090"), "weave": 0, "own": ["_cupcake"]},
	"fair": {"a": Color("d89048"), "b": Color("fff2dc"), "top": Color("fff2dc"), "edge": Color("d8283c"), "cloth": Color("f8ecd8"), "check": Color("e09a92"), "weave": 1, "own": ["_cone", "_lollipop"]},
}

var things := preload("../things.gd").new(self)
var choc := Color("6b3a24")
var wafer := Color("e0a860")
var cream := Color("fff2dc")
var biscuit := Color("d99a4e")
var red := Color("d8283c")
var toffee := Color("f2b23a")
var toppings: Array[Color] = [Color("fff2dc"), Color("ffe9a8"), Color("d8f5e0")]          ## on the walls. Never pink, that means it bounces
var sprinkles: Array[Color] = [Color("f0465a"), Color("38a8e8"), Color("ffc72e"), Color("55c06a"), Color("9a6ae0")]
var cloths: Array[Color] = [Color("7fb8c9"), Color("a99bd0"), Color("8cc0a0"), Color("d8b070"), Color("c98a8f")]
var sweets: Array[Color] = [Color("e8485e"), Color("4db4e6"), Color("f5bd3c"), Color("63bf74"), Color("a47be0")]


func _init() -> void:
	for t: Dictionary in load("res://arenas/styles/cardboard/arena.gd").new().themes:
		var c: Color = t.mat
		if c.s < 0.22:  # greys and browns become fruit flavours
			c.h = [0.56, 0.74, 0.46][themes.size() % 3]
		elif c.h > 0.07 and c.h < 0.24:
			c.h = 0.27 if c.h > 0.13 else 0.43
		elif c.h <= 0.07 or c.h > 0.96:
			c.h = 0.92  # orange tanks would be hard to see on red
		c.s = clampf(c.s * 1.25, 0.34, 0.46)
		c.v = clampf(c.v * 1.25, 0.5, 0.68)   # dark enough for white bolts, light enough for a sweet shop
		themes.append({"name": t.name, "icing": c, "line": c.lerp(Color("fff4e2"), 0.6), "pattern": t.pattern, "rim": wafer})
	dark = Color("12060a")
	danger = Color("e01830")
	danger_disc = Color("8a0a1c")
	danger_dashes = 18.0
	background = Color("5a3038")
	sun_color = Color("fff4e4")
	sun_energy = 1.0
	ambient_color = Color("f0dce8")
	ambient_energy = 0.5
	glow_intensity = 0.0
	tonemap = Environment.TONE_MAPPER_LINEAR
	board_side = Color("f0cf96")
	rubber_sides = [Color("ee5a94"), Color("f46ba2"), Color("e64c88")]
	rubber_tops = [Color("ff9cc4"), Color("ff8ab8")]
	snow = [Color("e6f7ff"), Color("d6f0fc"), Color("f0fbff")]
	icicle = Color("9fdcf8")
	rubble = biscuit
	metal = Color("a98fd8")
	gold = toffee
	rock = Color("4a2418")
	hole_glow = Color("7a3a20")
	prop_line = 0.0


func _scene() -> Dictionary:
	return SCENES[Maps.scene(map)]


## Things from the other places, as marzipan.
func tint(c: Color) -> Material:
	return paint(Color.from_hsv(c.h, minf(1.0, c.s * 1.25), minf(1.0, c.v * 1.18)))


func shader(file: String, values := {}) -> ShaderMaterial:
	var own := "res://arenas/styles/sweet/%s.gdshader" % file
	return load_shader(own if ResourceLoader.exists(own) else FALLBACK % file, values)


## One part of a mesh: [mesh, where, colour].
func _part(mesh: Mesh, at: Vector3, c: Color, turn := Vector3.ZERO) -> Array:
	return [mesh, Transform3D(Basis.from_euler(turn), at), c]


static var _glaze: StandardMaterial3D

func _put(n: Node3D, parts: Array, shadow := true) -> MeshInstance3D:
	if not _glaze:
		_glaze = StandardMaterial3D.new()
		_glaze.vertex_color_use_as_albedo = true
		_glaze.vertex_color_is_srgb = true
		_glaze.roughness = 0.35
	return Shapes.put(n, Shapes.merge(parts), _glaze, Vector3.ZERO, Vector3.ZERO, shadow)


func floor_material() -> ShaderMaterial:
	var icing: Color = look().icing
	var line: Color = look().line
	if has("blood"):
		icing = Color("a04a5c")
		line = Color("f0b8b8")
	elif has("moon"):
		icing = Color("8a8c9e")
		line = Color("d4d6e2")
	return shader("floor", {
		"rune": preload("res://arenas/styles/rune.webp"), "pattern": look().pattern, "icing": icing, "line_col": line, "choc": choc,
		"portal_x": portal_x, "portal_y": portal_y, "swap_col": swap_ring,
		"moon": float(has("moon")), "ice": float(has("ice")), "hole": float(has("hole")), "wrap": float(has("wrap")),
	})


## A candy cane all the way round. Under No Edges only a low biscuit edge and curtains of light are left.
func rim() -> void:
	if has("wrap"):
		super()
		return
	var springy := has("rubber")
	var cane := shader("stripes", {"a": rubber_sides[0] if springy else cream, "b": rubber_tops[0] if springy else _scene().edge})
	for side in 4:
		var long: bool = side < 2
		var length: float = (HALF.x if long else HALF.y) * 2.0
		var out: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][side]
		var edge := out * (HALF.y if long else HALF.x)
		var turn := Vector3(0, 0.0 if long else PI / 2.0, 0)
		var n := _at(edge)
		n.rotation = turn
		var way := (out if long else out.rotated(Vector3.UP, -PI / 2.0)) * 0.65
		_put(n, [_part(Shapes.box(Vector3(length + (2.6 if long else 0.0), 1.2, 1.3), 0.1), way + Vector3(0, -DROP + 0.6, 0), wafer),
			_part(Shapes.box(Vector3(length + (2.6 if long else 0.0), 1.2, 1.3), 0.1), way + Vector3(0, -0.62, 0), choc)])
		Shapes.put(n, Shapes.box(Vector3(length + 0.6, 0.6, 1.3), 0.29), cane, way + Vector3(0, 0.26, 0))
	for x in [-1, 1]:
		for z in [-1, 1]:
			var n := _at(Vector3(x * (HALF.x + 0.65), 0, z * (HALF.y + 0.65)))
			_put(n, [_part(Shapes.lathe([Vector2(1.0, -0.2), Vector2(1.05, 0.5), Vector2(0.6, 1.3), Vector2(0.0, 1.6)], 14), Vector3.ZERO, sweets[(map + x + z * 2 + 5) % 5])])


func _sprinkled(parts: Array, size: Vector2, y: float, n: int) -> void:
	for i in n:
		var at := Vector3(rng.randf_range(-0.42, 0.42) * size.x, y, rng.randf_range(-0.42, 0.42) * size.y)
		parts.append(_part(Shapes.box(Vector3(0.42, 0.13, 0.13), 0.06, false), at, sprinkles[i % 5], Vector3(0, rng.randf() * PI, 0)))


## Chocolate and wafer in layers, under a thick topping that has run down a little. The topping is the brightest thing on the floor.
func wall(rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _at(Shapes.at(mid.x, mid.y))
	var size := rect.size * U
	if has("rubber"):  # jelly
		_put(n, [_part(Shapes.box(Vector3(size.x, WALL, size.y), 0.35), Vector3(0, WALL / 2.0, 0), rubber_sides[0]),
			_part(Shapes.box(Vector3(size.x - 0.7, 0.1, size.y - 0.7), 0.05), Vector3(0, WALL + 0.02, 0), rubber_tops[0])])
		return n
	var parts := []
	var y := 0.0
	for i in 3:  # thin bright layers between thick ones
		parts.append(_part(Shapes.box(Vector3(size.x, 0.42, size.y), 0.06, false), Vector3(0, y + 0.21, 0), _scene().a))
		parts.append(_part(Shapes.box(Vector3(size.x - 0.1, 0.12, size.y - 0.1), 0.02, false), Vector3(0, y + 0.46, 0), _scene().b))
		y += 0.5
	_put(n, parts)
	parts = []
	var top := snow[0] if has("ice") else _scene().top as Color
	parts.append(_part(Shapes.box(Vector3(size.x + 0.08, 0.42, size.y + 0.08), 0.18), Vector3(0, WALL - 0.21, 0), top))
	var x := -size.x / 2.0 + 0.45
	while x < size.x / 2.0 - 0.3:
		var h := rng.randf_range(0.35, 0.8)
		if has("ice"):
			parts.append(_part(Shapes.rod(0.0, 0.15, h, 5), Vector3(x, WALL - 0.3 - h / 2.0, size.y / 2.0 + 0.02), icicle))
		else:
			parts.append(_part(Shapes.box(Vector3(0.5, h, 0.2), 0.09, false), Vector3(x, WALL - 0.2 - h / 2.0, size.y / 2.0 - 0.02), top))
		x += rng.randf_range(0.7, 1.3)
	if not has("ice"):
		_topped(parts, size)
	_put(n, parts)
	return n


## What lies on the topping.
func _topped(parts: Array, size: Vector2) -> void:
	var many := Vector2i(maxi(1, roundi(size.x / 1.7)), maxi(1, roundi(size.y / 1.7)))
	var cell := Vector2(size.x - 0.4, size.y - 0.4) / Vector2(many)
	var r := minf(0.75, minf(cell.x, cell.y) * 0.42)
	var kind := Maps.scene(map)
	if kind == "fair":  # stripes
		var n := maxi(2, roundi(size.x / 0.95)) | 1
		for i in n:
			if i % 2 == 0:
				parts.append(_part(Shapes.box(Vector3(size.x / n, 0.08, size.y - 0.2), 0.02, false), Vector3(((i + 0.5) / n - 0.5) * (size.x - 0.2), WALL + 0.01, 0), [Color("4db4c6"), Color("a47be0"), Color("63bf74")][map % 3]))
		return
	if kind == "rail":  # zigzags of icing
		var wide := size.x >= size.y
		var long := maxf(size.x, size.y) - 0.5
		var n := maxi(3, roundi(long / 0.9))
		for i in n:
			var at := ((i + 0.5) / n - 0.5) * long
			var lean := 0.6 if i % 2 else -0.6
			var bar := Vector3(minf(size.x, size.y) * 0.75, 0.1, 0.2)
			parts.append(_part(Shapes.box(bar, 0.04, false), Vector3(at, WALL + 0.03, 0) if wide else Vector3(0, WALL + 0.03, at), cream, Vector3(0, (PI / 2 if wide else 0.0) + lean, 0)))
		return
	if kind == "craft":
		_sprinkled(parts, size, WALL + 0.02, clampi(int(size.x * size.y / 1.2), 5, 22))
		return
	for i in many.x * many.y:
		var at := Vector3((i % many.x + 0.5 - many.x / 2.0) * cell.x, WALL, (i / many.x + 0.5 - many.y / 2.0) * cell.y)
		match kind:
			"garden":  # sugar flowers
				parts.append(_part(Shapes.star(6, r, r * 0.55, 0.12), at + Vector3(0, 0.05, 0), [Color("f0a0b8"), Color("f8d868"), Color("b8a0e8")][(i + i / many.x) % 3], Vector3(-PI / 2, 0, i)))
				parts.append(_part(Shapes.rod(r * 0.3, r * 0.25, 0.1, 8), at + Vector3(0, 0.14, 0), cream))
			"kitchen":  # slices of kiwi. No biscuits, those are the walls that break
				parts.append(_part(Shapes.rod(r, r, 0.14, 16), at + Vector3(0, 0.05, 0), Color("8a6a3c")))
				parts.append(_part(Shapes.rod(r * 0.88, r * 0.88, 0.05, 16), at + Vector3(0, 0.13, 0), Color("9cc850")))
				parts.append(_part(Shapes.rod(r * 0.3, r * 0.3, 0.05, 10), at + Vector3(0, 0.17, 0), cream))
				for k in 6:
					parts.append(_part(Shapes.box(Vector3(0.16, 0.05, 0.07), 0.01, false), at + Vector3(cos(k * TAU / 6) * r * 0.5, 0.15, sin(k * TAU / 6) * r * 0.5), choc, Vector3(0, -k * TAU / 6, 0)))
			"school":  # squares of chocolate
				parts.append(_part(Shapes.box(Vector3(cell.x * 0.86, 0.16, cell.y * 0.86), 0.06), at + Vector3(0, 0.05, 0), Color("7a4a34")))
				parts.append(_part(Shapes.box(Vector3(cell.x * 0.56, 0.06, cell.y * 0.56), 0.02, false), at + Vector3(0, 0.15, 0), Color("96604a")))
			"workshop":  # liquorice wheels
				parts.append(_part(Shapes.rod(r, r, 0.16, 16), at + Vector3(0, 0.06, 0), Color("3c3440")))
				parts.append(_part(Shapes.rod(r * 0.68, r * 0.68, 0.05, 14), at + Vector3(0, 0.15, 0), [Color("f0a03c"), Color("58b8d8"), Color("f0d048")][i % 3]))
				parts.append(_part(Shapes.rod(r * 0.3, r * 0.3, 0.05, 10), at + Vector3(0, 0.19, 0), Color("3c3440")))
			"space":  # stars
				if (i + i / many.x) % 2 == 0:
					parts.append(_part(Shapes.star(5, r, r * 0.48, 0.12), at + Vector3(0, 0.05, 0), toffee, Vector3(-PI / 2, 0, i)))
				else:
					parts.append(_part(Shapes.rod(r * 0.7, r * 0.6, 0.1, 12), at + Vector3(0, 0.03, 0), Color("a89ce0")))
			"haunt":  # it looks back
				parts.append(_part(Shapes.ball(r * 0.8, 0.6, false), at, Color.WHITE))
				parts.append(_part(Shapes.rod(r * 0.36, r * 0.3, 0.1, 10), at + Vector3(sin(i * 2.1) * r * 0.25, r * 0.46, cos(i * 2.1) * r * 0.25), Color("241420")))


## A stack of biscuits with holes in them: clearly easier to break than a wall.
func soft_wall(rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _at(Shapes.at(mid.x, mid.y))
	var size := rect.size * U
	var parts := []
	for i in 3:
		parts.append(_part(Shapes.box(Vector3(size.x, WALL / 3.0 - 0.08, size.y) - Vector3(0.12, 0, 0.12) * (i % 2), 0.14), Vector3(0, WALL * (i + 0.5) / 3.0, 0), biscuit.lightened(0.12 * (i % 2))))
	var many := Vector2i(maxi(2, roundi(size.x / 0.9)), maxi(2, roundi(size.y / 0.9)))
	for i in many.x:
		for j in many.y:
			parts.append(_part(Shapes.rod(0.13, 0.13, 0.03, 7), Vector3(((i + 0.5) / many.x - 0.5) * size.x * 0.9, WALL - 0.03, ((j + 0.5) / many.y - 0.5) * size.y * 0.9), choc))
	_put(n, parts)
	return n


## A bar in a shiny wrapper. The arrows show that it slides.
func sliding_wall(rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _at(Shapes.at(mid.x, mid.y))
	var size := rect.size * U
	var wide := size.x >= size.y
	var parts := [_part(Shapes.box(Vector3(size.x, WALL, size.y), 0.16), Vector3(0, WALL / 2.0, 0), metal),
		_part(Shapes.box(Vector3(size.x * (0.8 if wide else 1.0) + 0.03, WALL - 0.4, size.y * (1.0 if wide else 0.8) + 0.03), 0.05), Vector3(0, WALL / 2.0 + 0.22, 0), metal.darkened(0.35))]
	for s in [-1, 1]:
		var at: float = s * maxf(size.x, size.y) * 0.22
		parts.append(_part(Shapes.cutout([Vector2(0, 0.75), Vector2(1.0, 0), Vector2(0, -0.75)], 0.04), Vector3(at, WALL + 0.06, 0) if wide else Vector3(0, WALL + 0.06, at), toffee, Vector3(-PI / 2, 0, (0.0 if s > 0 else PI) if wide else -s * PI / 2.0)))
	_put(n, parts)
	return n


## A pink gumdrop with a ring of sugar.
func bumper(at: Vector3, r: float) -> Node3D:
	var n := _at(at)
	_put(n, [_part(Shapes.lathe([Vector2(r, 0), Vector2(r, 0.5), Vector2(r * 0.86, 1.1), Vector2(r * 0.5, 1.5), Vector2(0, 1.6)], 20), Vector3.ZERO, rubber_sides[0]),
		_part(Shapes.ring(r * 0.84, r * 1.0), Vector3(0, 0.75, 0), cream), _part(Shapes.star(5, r * 0.5, r * 0.24, 0.1), Vector3(0, 1.6, 0), cream, Vector3(-PI / 2, 0, 0))])
	return n


func arm(at: Vector3, long: float, thick: float) -> Node3D:
	var n := _at(at)
	Shapes.put(n, Shapes.box(Vector3((long + thick) * 2.0, 1.2, thick * 2.0), thick * 0.9), shader("stripes", {"a": cream, "b": toffee, "wide": 2.0}), Vector3(0, 0.75, 0))
	_put(n, [_part(Shapes.rod(1.0, 0.8, 0.5, 18), Vector3(0, 1.55, 0), choc)])
	return n


## A rolled wafer with a coloured filling.
func tube(at: Vector3, out: Vector2, pair: int) -> void:
	var n := _at(at)
	n.rotation.y = -out.angle()
	var side := Vector3(0, 0, -PI / 2)
	var c: Color = [Color("35c8d8"), Color("9a6ae0")][pair % 2]
	var parts := [_part(Shapes.lathe([Vector2(1.55, -3.1), Vector2(1.55, 0.1), Vector2(1.3, 0.1), Vector2(1.3, -3.1)], 20), Vector3(0, 1.3, 0), wafer, side), _part(Shapes.rod(1.32, 1.32, 0.05, 20), Vector3(-0.4, 1.3, 0), c, side)]
	for i in 3:
		parts.append(_part(Shapes.ring(1.45, 1.68), Vector3(-0.3 - i, 1.3, 0), c, side))
	_put(n, parts)


func gap_look() -> Dictionary:
	return {"top": Color("9a5a38"), "deep": Color("1c0a06"), "lip": cream}


## Trains, tunnels, doors and fans: greys become toffee and chocolate.
func mat(c: Color, _bare := false) -> Material:
	if c.s < 0.2 and c.v > 0.3:
		c = c.lerp(wafer if c.v < 0.7 else cream, 0.7)
	return paint(c)


func gust(parent: Node3D, kind: int) -> Node3D:
	if kind == 0:
		return super(parent, kind)
	var n := Node3D.new()  # candy floss
	parent.add_child(n)
	_put(n, [_part(Shapes.ball(0.5, 1.0, false), Vector3.ZERO, cream), _part(Shapes.ball(0.36, 1.0, false), Vector3(0.5, 0.05, 0.1), toppings[1]), _part(Shapes.ball(0.33, 1.0, false), Vector3(-0.5, 0, -0.1), toppings[2])], false)
	return n


# --- the table ---

func scenery() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(320, 260)
	desk_mat = shader("desk", {"cloth": _scene().cloth, "check": _scene().check, "weave": _scene().weave})
	Shapes.put(root, plane, desk_mat, Vector3(0, -DROP, 0), Vector3.ZERO, false)
	var own := RandomNumberGenerator.new()
	own.seed = map * 31 + 5
	var kinds: Array = _scene().own
	var others: Array = things.KINDS.get(Maps.scene(map), [])
	# Tall things stand behind the board or beside it, where they can't cover the fight. In front, only small ones.
	var spots := [[-27, -25.5, 1.0], [-11, -27, 1.0], [4, -26, 1.0], [16, -27, 1.0], [30, -25.5, 1.0], [-41, -13, 1.0], [41, -11, 1.0],
		[-40, 7, 0.9], [41, 9, 0.9], [-26, 25.5, 0.6], [25, 25.5, 0.6], [-39, 21, 0.8], [39, 22, 0.8]]
	var boss: bool = Maps.LIST[map].get("solo", "") == "boss"
	if boss:
		var n := _at(Vector3(0, -DROP, -24.8))
		n.scale = Vector3(1.05, 0.5, 0.55)  # low and wide, or the camera wouldn't see the top
		_put(n, _castle(sweets[map % 5], sweets[(map + 2) % 5]))
	for i in spots.size():
		if boss and i in [1, 2, 3]:
			continue
		var n := _at(Vector3(spots[i][0] + own.randf_range(-1.5, 1.5), -DROP, spots[i][1]))
		n.scale = Vector3.ONE * float(spots[i][2])
		n.rotation.y = own.randf_range(-0.35, 0.35)
		if others and i % 3 != 2:
			var thing: Node3D = things.make(others[(i - i / 3 + map) % others.size()])
			n.add_child(thing)
			continue
		var flat: bool = i in [9, 10] and kinds.size() == 6
		_put(n, Callable(self, kinds[3 + (i + map) % 3] if flat else kinds[(i * 5 + map) % kinds.size()]).call(sweets[(i + map) % 5], sweets[(i * 2 + map + 1) % 5]))


## Stands behind the arenas where a boss waits: a cake castle with cone towers.
func _castle(a: Color, b: Color) -> Array:
	var out := []
	var ice := a.lerp(cream, 0.45)
	for i in 3:  # layers of cake, each with a ruff of icing
		var r := 7.5 - i * 1.9
		var y := i * 3.0
		out.append(_part(Shapes.rod(r, r, 2.6, 24), Vector3(0, y + 1.3, 0), [choc, wafer, choc][i]))
		out.append(_part(Shapes.rod(r + 0.15, r + 0.25, 0.7, 24), Vector3(0, y + 2.6, 0), ice if i % 2 == 0 else cream))
		for k in 7:
			var turn := (k - 3) * 0.42
			out.append(_part(Shapes.ball(0.55, 1.0, false), Vector3(sin(turn) * r, y + 3.1, cos(turn) * r), red if i == 1 else b))
	for s in [-1, 1]:
		out.append(_part(Shapes.rod(2.1, 1.9, 7.5, 14), Vector3(s * 9.0, 3.75, 0.5), wafer))
		out.append(_part(Shapes.rod(2.3, 2.3, 0.6, 14), Vector3(s * 9.0, 7.3, 0.5), cream))
		out.append(_part(Shapes.rod(2.3, 0.05, 4.0, 14), Vector3(s * 9.0, 9.5, 0.5), b.lerp(cream, 0.25)))
		out.append(_part(Shapes.ball(0.5, 1.0, false), Vector3(s * 9.0, 11.6, 0.5), red))
		out.append(_part(Shapes.box(Vector3(1.0, 1.5, 0.3), 0.14, false), Vector3(s * 9.0, 4.8, 2.45), toffee))
	out.append(_part(Shapes.rod(1.7, 0.05, 3.4, 14), Vector3(0, 10.9, 0), a.lerp(cream, 0.2)))
	out.append(_part(Shapes.star(5, 1.2, 0.55, 0.3), Vector3(0, 13.2, 0), toffee))
	out.append(_part(Shapes.box(Vector3(2.6, 2.5, 0.5), 0.2, false), Vector3(0, 1.2, 7.4), Color("4a2418")))
	return out


func _lollipop(a: Color, _b: Color) -> Array:
	var up := Vector3(0, 7.0, 0)
	var lean := Vector3(PI / 2 - 0.5, 0, 0)  # facing the camera
	var out := [_part(Shapes.rod(0.16, 0.16, 6.0, 8), Vector3(0, 3.0, 0), cream)]
	for i in 5:
		out.append(_part(Shapes.rod(2.7 - i * 0.56, 2.7 - i * 0.56, 0.7 + i * 0.08, 24), up, cream if i % 2 else a, lean))
	return out


func _cupcake(a: Color, b: Color) -> Array:
	var out := [_part(Shapes.lathe([Vector2(1.5, 0), Vector2(2.1, 2.2), Vector2(0, 2.2)], 12), Vector3.ZERO, b)]
	for i in 3:
		out.append(_part(Shapes.ball(2.3 - i * 0.65, 0.5, false), Vector3(0.1 * i, 2.5 + i * 0.85, 0), a.lerp(cream, 0.55 + 0.12 * i)))
	out.append(_part(Shapes.ball(0.5, 1.0, false), Vector3(0.2, 5.0, 0), red))
	return out


func _cone(a: Color, b: Color) -> Array:  # upside down, melting
	return [_part(Shapes.lathe([Vector2(2.6, 0), Vector2(2.2, 0.25), Vector2(0, 0.3)], 14), Vector3.ZERO, a.lerp(cream, 0.45)),
		_part(Shapes.ball(1.75, 1.0, false), Vector3(0, 1.4, 0), a.lerp(cream, 0.4)), _part(Shapes.ball(1.5, 1.0, false), Vector3(0.1, 2.7, 0), b.lerp(cream, 0.4)),
		_part(Shapes.rod(1.45, 0.05, 3.8, 10), Vector3(0.35, 5.2, 0), wafer, Vector3(0, 0, -0.12))]


func _macarons(a: Color, b: Color) -> Array:
	var out := []
	for i in 3:
		var c: Color = [a, b, a][i].lerp(cream, 0.4)
		var x: float = [0.0, 0.3, -0.2][i]
		out.append(_part(Shapes.rod(1.6, 1.7, 0.6, 16), Vector3(x, 0.3 + i * 1.6, 0), c))
		out.append(_part(Shapes.rod(1.5, 1.5, 0.35, 16), Vector3(x, 0.75 + i * 1.6, 0), cream))
		out.append(_part(Shapes.lathe([Vector2(1.7, 0), Vector2(1.6, 0.4), Vector2(0.9, 0.65), Vector2(0, 0.7)], 16), Vector3(x, 0.9 + i * 1.6, 0), c))
	return out


func _gumdrops(a: Color, b: Color) -> Array:
	var drop := Shapes.lathe([Vector2(1.2, 0), Vector2(1.15, 0.6), Vector2(0.75, 1.6), Vector2(0, 1.9)], 12)
	return [_part(drop, Vector3(-1.5, 0, 0), a), _part(drop, Vector3(1.4, 0, 0.3), b), _part(drop, Vector3(0, 0, 1.9), toffee), _part(drop, Vector3(0, 1.5, 0.6), sweets[3])]


func _wrapped(a: Color, b: Color) -> Array:
	var out := []
	for i in 2:
		var at := Vector3(-1.2 + i * 2.6, 0.9, i * 1.6)
		var c := b if i else a
		out.append(_part(Shapes.ball(1.0, 1.0, false), at, c))
		for s in [-1, 1]:
			out.append(_part(Shapes.rod(0.15, 0.85, 0.9, 7), at + Vector3(s * 1.35, 0, 0), c.lerp(cream, 0.5), Vector3(0, 0, -s * PI / 2)))
	return out
