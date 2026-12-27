extends "res://arenas/styles/cartoon/arena.gd"
## "Midnight Magic": a slab of slate floating in the night, with glowing runes, crystals and mushrooms around it.
## Built on the cartoon style; what is here is only what differs. Files missing in this folder come from there.
## The floor is drawn from the cardboard style's list of maps, so a new map needs nothing here.

const FALLBACK := "res://arenas/styles/cartoon/%s.gdshader"

var stone := Color("5c4c84")
var stone_top := Color("8272ac")
var trim := Color("9a7cff")
var stick := Color("5a3f63")
var mint := Color("35e0b0")


func _init() -> void:
	var sets := [["mushroom", "crystal", "mushroom", "candle", "orb"], ["crystal", "crystal", "mushroom", "orb", "candle"], ["mushroom", "candle", "crystal", "mushroom", "cauldron"], ["book", "candle", "crystal", "mushroom", "orb"]]
	for t: Dictionary in load("res://arenas/styles/cardboard/arena.gd").new().themes:
		var mat: Color = t.mat
		var line: Color = t.line
		var hue := lerpf(mat.h, 0.68, 0.35 if mat.s > 0.2 else 0.85)  # leaning to blue, so it always feels like night
		themes.append({"name": t.name, "floor": Color.from_hsv(hue, 0.45, 0.27), "line": Color.from_hsv(line.h if line.s > 0.12 else hue, 0.55, 1.0), "pattern": t.pattern, "rim": stone, "props": sets[themes.size() % sets.size()]})
	dark = Color("010104")
	danger = Color("ff3a3a")
	danger_disc = Color("7a0a18")
	shine_from = 1.3
	shine_to = 2.6
	background = Color("07060f")
	sun_color = Color("bcc6ff")
	sun_energy = 0.75
	ambient_color = Color("8f8fd8")
	ambient_energy = 0.55
	glow_intensity = 0.6
	glow_bloom = 0.03
	tonemap = Environment.TONE_MAPPER_ACES
	exposure = 1.05
	board_side = Color("1d1838")
	rubber_sides = [Color("a02a72"), Color("b03480"), Color("952468")]
	rubber_tops = [Color("ff5fb4"), Color("f552a8")]
	snow = [Color("a9c4ee"), Color("9ab6e6"), Color("b8d0f4")]
	icicle = Color("8fd0ff")
	plank = Color("7c5a8a")
	rubble = Color("4a4080")
	metal = Color("2c2a48")
	gold = Color("d8a83a")
	hole_glow = Color("b45aff")
	portal_x = Color("36e0ff")
	portal_y = Color("ff62d8")
	rock = Color("3a2030")
	mushrooms = [mint, Color("9a5cff"), Color("2f8fff")]
	crystals = [Color("6a7cff"), Color("a860ff"), Color("3fd0e0")]
	book_covers = [Color("4a2f6a"), Color("2f3f7a"), Color("2a5a66")]
	page = Color("c4bce6")
	wax = Color("b8a8d8")
	prop_line = 0.0


func shader(file: String, values := {}) -> ShaderMaterial:
	var own := "res://arenas/styles/night/%s.gdshader" % file
	return load_shader(own if ResourceLoader.exists(own) else FALLBACK % file, values)


## Mushroom caps and crystals glow by themselves.
func paint(c: Color, line := prop_line, glow := 0.0, rough := 0.8) -> Material:
	return Shapes.paint(c, line, 0.45 if glow == 0.0 and (c in mushrooms or c in crystals) else glow, rough)


## Trains, tunnels, doors and fans: plain greys lean to the colour of the walls here, lamps and planets glow a little.
func mat(c: Color, _bare := false) -> Material:
	if c.s < 0.2:
		c = c.lerp(stone_top if c.v > 0.3 else metal, 0.55)
	return paint(c, prop_line, 0.9 if c.v > 0.98 else 0.0)


func scenery() -> void:
	super()
	desk_mat.set_shader_parameter("sky", Color("0c0a22"))
	desk_mat.set_shader_parameter("mist", Color("2c2360"))


func environment() -> Environment:
	var e := super()
	e.ssao_enabled = true
	return e


func floor_material() -> ShaderMaterial:
	var slate: Color = look().floor
	var line: Color = look().line
	if has("blood"):
		slate = Color.from_hsv(0.95, 0.55, 0.25)
		line = Color("ff6a86")
	elif has("moon"):
		slate = Color.from_hsv(0.64, 0.2, 0.34)
	if has("fog"):  # Lights Out needs a floor that is clearly lighter than the dark
		slate = slate.lightened(0.12)
	return shader("floor", {
		"rune": preload("res://arenas/styles/rune.webp"), "pattern": look().pattern, "slate": slate, "line_col": line,
		"lava_hot": lava_hot, "lava_mid": lava_mid, "hole_glow": hole_glow, "portal_x": portal_x, "portal_y": portal_y, "swap_col": swap_ring,
		"moon": float(has("moon")), "ice": float(has("ice")), "hole": float(has("hole")), "wrap": float(has("wrap")),
	})


## A stone edge with a bright line on top: that is what bolts bounce off. Under No Edges there are curtains of light.
func rim() -> void:
	if has("wrap"):
		super()
		return
	var c := rubber_sides[0] if has("rubber") else stone
	var lit := rubber_tops[0] if has("rubber") else trim
	for side in 4:
		var long: bool = side < 2
		var length: float = (HALF.x if long else HALF.y) * 2.0
		var out: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][side]
		var edge := out * (HALF.y if long else HALF.x)
		var turn := Vector3(0, 0.0 if long else PI / 2.0, 0)
		var more := 2.6 if long else 0.0
		Shapes.put(root, Shapes.box(Vector3(length + more, DROP, 1.3), 0.1), paint(board_side), edge + out * 0.65 + Vector3(0, -DROP / 2.0 - 0.02, 0), turn)
		Shapes.put(root, Shapes.box(Vector3(length + more, 0.55, 1.3), 0.25 if has("rubber") else 0.06), paint(c), edge + out * 0.65 + Vector3(0, 0.25, 0), turn)
		Shapes.put(root, Shapes.box(Vector3(length + 0.6, 0.08, 0.16), 0.02), paint(lit, 0.0, 1.3), edge + out * 0.22 + Vector3(0, 0.55, 0), turn, false)
	for x in [-1, 1]:
		for z in [-1, 1]:
			var at := Vector3(x * (HALF.x + 0.65), 0, z * (HALF.y + 0.65))
			Shapes.put(root, Shapes.box(Vector3(1.7, 1.2, 1.7), 0.1), paint(c.darkened(0.15)), at + Vector3(0, 0.3, 0))
			Shapes.put(root, _gem(0.5, 1.3), paint(crystals[1], 0.0, 0.9), at + Vector3(0, 0.9, 0), Vector3.ZERO, false)


func _gem(r: float, tall: float) -> ArrayMesh:
	return Shapes.lathe([Vector2(r * 0.7, 0), Vector2(r, tall * 0.6), Vector2(0, tall)], 5)


## A dark block with a glowing line around its top, so its outline reads at a glance.
func wall(rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _at(Shapes.at(mid.x, mid.y))
	var size := rect.size * U
	var rubber := has("rubber")
	var top := 0.3
	var lit := rubber_tops[0] if rubber else trim
	Shapes.put(n, Shapes.box(Vector3(size.x, WALL - top, size.y), 0.25 if rubber else 0.06), paint(rubber_sides[0] if rubber else stone), Vector3(0, (WALL - top) / 2.0, 0))
	Shapes.put(n, Shapes.box(Vector3(size.x - 0.04, top, size.y - 0.04), 0.1), paint(snow[0] if has("ice") else rubber_sides[1] if rubber else stone_top), Vector3(0, WALL - top / 2.0, 0))
	_outline(n, size, WALL - top, lit, has("crumble"))
	if has("ice"):
		var x := -size.x / 2.0 + 0.3
		while x < size.x / 2.0 - 0.1:
			var h := rng.randf_range(0.3, 0.85)
			Shapes.put(n, Shapes.rod(0.0, 0.12, h, 5), paint(icicle, 0.0, 0.5), Vector3(x, WALL - 0.35 - h / 2.0, size.y / 2.0 + 0.03), Vector3.ZERO, false)
			x += rng.randf_range(0.4, 0.8)
	elif not rubber:  # low crystals, so they never hide a tank
		for i in clampi(int(size.x * size.y / 5.0), 2, 6):
			var at := Vector3(rng.randf_range(-0.34, 0.34) * size.x, WALL - 0.05, rng.randf_range(-0.34, 0.34) * size.y)
			var g := Shapes.put(n, _gem(0.24, [0.55, 0.8, 0.65][i % 3]), paint(crystals[(i + map) % 3], 0.0, 0.5), at, Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)))
			g.name = "Gem%d" % i
	if has("crumble"):
		for i in 1 + int(maxf(size.x, size.y) / 3.0):
			var at := Vector3(rng.randf_range(-0.35, 0.35) * size.x, WALL + 0.01, rng.randf_range(-0.35, 0.35) * size.y)
			var turn := rng.randf() * PI
			for k in 3:
				Shapes.put(n, Shapes.box(Vector3(0.75, 0.03, 0.1), 0.01), paint(fire, 0.0, 1.0), at + Vector3(k * 0.55 - 0.55, 0, 0.16 * (k % 2)).rotated(Vector3.UP, turn), Vector3(0, turn + (0.6 if k % 2 else -0.6), 0), false)
	return n


## Four bright lines around a box, dashed for things that break.
func _outline(n: Node3D, size: Vector2, y: float, c: Color, dashed := false) -> void:
	for s in [-1, 1]:
		for long in [true, false]:
			var length: float = size.x if long else size.y
			var out: float = (size.y if long else size.x) / 2.0
			var parts := maxi(2, roundi(length / 1.1)) if dashed else 1
			for i in parts:
				var bar := Vector3(length / parts * (0.55 if dashed else 1.0) + 0.02, 0.09, 0.09)
				var along := (i + 0.5) * length / parts - length / 2.0
				Shapes.put(n, Shapes.box(bar, 0.02), paint(c, 0.0, 1.2), Vector3(along, y, s * out) if long else Vector3(s * out, y, along), Vector3(0, 0.0 if long else PI / 2.0, 0), false)


func soft_wall(rect: Rect2) -> Node3D:
	var n := super(rect)
	_outline(n, rect.size * U, WALL - 0.1, mint, true)
	return n


## Arrows on top show that it slides.
func sliding_wall(rect: Rect2) -> Node3D:
	var mid := rect.get_center()
	var n := _at(Shapes.at(mid.x, mid.y))
	var size := rect.size * U
	var wide := size.x >= size.y
	Shapes.put(n, Shapes.box(Vector3(size.x, WALL, size.y), 0.12), paint(rubber_sides[0] if has("rubber") else metal.lightened(0.18)), Vector3(0, WALL / 2.0, 0))
	_outline(n, size, WALL - 0.15, gold)
	for s in [-1, 1]:
		var at: float = s * maxf(size.x, size.y) * 0.22
		Shapes.put(n, Shapes.cutout([Vector2(0, 0.75), Vector2(1.0, 0), Vector2(0, -0.75)], 0.04), paint(gold, 0.0, 1.0), Vector3(at, WALL + 0.03, 0) if wide else Vector3(0, WALL + 0.03, at), Vector3(-PI / 2, 0, (0.0 if s > 0 else PI) if wide else -s * PI / 2.0), false)
	return n


func bumper(at: Vector3, r: float) -> Node3D:
	var n := _at(at)
	Shapes.put(n, Shapes.rod(r, r, 0.8, 24), paint(rubber_sides[0]), Vector3(0, 0.4, 0))
	Shapes.put(n, Shapes.rod(r * 0.82, r * 0.7, 0.75, 24), paint(rubber_sides[2]), Vector3(0, 1.1, 0))
	Shapes.put(n, Shapes.ring(r * 0.86, r * 1.0), paint(rubber_tops[0], 0.0, 1.3), Vector3(0, 0.8, 0), Vector3.ZERO, false)
	Shapes.put(n, Shapes.star(5, r * 0.6, r * 0.28, 0.05), paint(rubber_tops[0], 0.0, 1.0), Vector3(0, 1.52, 0), Vector3(-PI / 2, 0, 0), false)
	return n


func arm(at: Vector3, long: float, thick: float) -> Node3D:
	var n := super(at, long, thick)
	Shapes.put(n, Shapes.box(Vector3(long * 2.0, 0.06, thick * 0.5), 0.02), paint(swap_ring, 0.0, 1.3), Vector3(0, 1.38, 0), Vector3.ZERO, false)
	return n


func gap_look() -> Dictionary:
	return {"top": Color("3a3172"), "deep": Color("020107"), "lip": trim}


func debris(kind: String) -> Array:
	var bits := super(kind)
	return bits if kind == "dust" or has("rubber") else [bits[0], paint(stone_top)]


func gust(parent: Node3D, kind: int) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	if kind == 0:
		Shapes.put(n, Shapes.box(Vector3(2.8, 0.03, 0.1), 0.01), Shapes.glass(Color("bfe8ff"), 0.35, 0.5), Vector3.ZERO, Vector3.ZERO, false)
	else:  # fireflies
		for i in 3:
			Shapes.put(n, Shapes.ball(0.2), paint(Color("c8ffb0"), 0.0, 1.5), Vector3(i * 0.9 - 0.9, 0.3 * (i % 2), 0.5 * sin(i * 2.0)), Vector3.ZERO, false)
	return n
