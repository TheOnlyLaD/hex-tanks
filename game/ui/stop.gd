class_name UiStop
extends Button
## One stop on the way through a chapter of the adventure: a round piece with a picture of what waits there.

const KINDS := {
	"fight": ["Fight", "Beat them, then pick an upgrade."],
	"tough": ["Tough fight", "Harder enemies, and a treasure if you win."],
	"contest": ["Contest", "Fizzled enemies come back. Reach the goal first for a special upgrade."],
	"rest": ["Repairs", "No fight. Mends a heart."],
	"treasure": ["Treasure", "No fight. Pick a treasure."],
	"event": ["Surprise", "Nobody knows. Not a fight, probably."],
	"boss": ["Boss", "Beat the boss to finish the chapter."],
}

var kind := "fight"
var state := "later"       ## "done", "passed" (the way not taken), "now" or "later"
var key := ""              ## the number key that picks it
var _face: Texture2D       # a boss has a portrait instead of a crown
var _marks: Control        # the tick and the key, over the portrait


## `who` is the boss's name.
func _init(k: String, s: String, who := "") -> void:
	kind = k
	state = s
	var big := 118.0 if k == "boss" else 84.0
	custom_minimum_size = Vector2(big, big)
	size = custom_minimum_size
	pivot_offset = size / 2.0
	disabled = s != "now"
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if s == "now" else CURSOR_ARROW
	for part in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(part, StyleBoxEmpty.new())
	for change in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		change.connect(_lift)
	_face = portrait(who) if k == "boss" else null
	if _face:
		var front := _layer(_draw_face)
		front.material = UiArt.redrawn(_face)
		front.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_marks = _layer(_draw_marks)


## A boss's picture from ui/art, by its name. Null if there is none.
static func portrait(who: String) -> Texture2D:
	for b in Bosses.LIST:
		if b.name == who:
			return UiArt.picture("boss_" + b.id)
	return null


func _layer(paint: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(paint.bind(c))
	add_child(c)
	return c


static func title(k: String) -> String:
	return KINDS[k][0] if KINDS.has(k) else k.capitalize()


static func about(k: String) -> String:
	return KINDS[k][1] if KINDS.has(k) else ""


func _lift() -> void:
	if disabled:
		return
	create_tween().tween_property(self, "scale", Vector2.ONE * (1.1 if is_hovered() or has_focus() else 1.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _draw() -> void:
	var mid := size / 2.0
	var r := size.x / 2.0 - 6.0
	var fill := UiLook.PAPER
	if state == "now":
		fill = UiLook.HOT
	elif state == "done":
		fill = UiLook.GOOD.lerp(UiLook.PAPER, 0.55)
	if has_focus():
		draw_circle(mid, r + 8.0, UiLook.CHOSEN, true, -1, true)
	draw_circle(mid + Vector2(2, 5), r, Color(0, 0, 0, 0.3), true, -1, true)
	draw_circle(mid, r, fill, true, -1, true)
	draw_circle(mid, r, UiLook.EDGE, false, 3.5, true)
	draw_circle(mid, r - 6.0, Color(UiLook.INK, 0.25), false, 1.5, true)
	if not _face:
		draw_set_transform(mid, 0.0, Vector2.ONE * r / 41.0)
		picture(self, kind)
		draw_set_transform(Vector2.ZERO)
	_marks.queue_redraw()


## The middle of the portrait, cut out round.
func _draw_face(on: Control) -> void:
	var mid := size / 2.0
	var r := size.x / 2.0 - 11.0
	var wide := _face.get_size()
	var ring := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 48:
		var way := Vector2.from_angle(i * TAU / 48)
		ring.append(mid + way * r)
		uv.append(Vector2(0.5, 0.5) + way * wide.y * 0.5 / wide)
	on.draw_colored_polygon(ring, Color.WHITE, uv, _face)
	ring.append(ring[0])
	on.draw_polyline(ring, UiLook.INK, 2.5, true)


func _draw_marks(on: Control) -> void:
	var mid := size / 2.0
	var r := size.x / 2.0 - 6.0
	if state == "done":
		var at := mid + Vector2(r, r) * 0.68
		on.draw_circle(at, 14, UiLook.GOOD, true, -1, true)
		on.draw_circle(at, 14, UiLook.EDGE, false, 2.5, true)
		on.draw_polyline([at + Vector2(-6, 0), at + Vector2(-1.5, 5), at + Vector2(6.5, -5)], Color.WHITE, 3.5, true)
	if key:
		var at := mid - Vector2(r, r) * 0.7
		on.draw_circle(at, 14, UiLook.PAPER, true, -1, true)
		on.draw_circle(at, 14, UiLook.INK, false, 2.5, true)
		on.draw_string(UiLook.HEADING, at + Vector2(-20, 7), key, HORIZONTAL_ALIGNMENT_CENTER, 40, 19, UiLook.INK)


## Drawn around the middle, within about 25 of it.
static func picture(on: CanvasItem, k: String) -> void:
	var ink := UiLook.INK
	match k:
		"fight", "tough":
			for side in [-1.0, 1.0]:  # crossed wands
				var a := Vector2(-17 * side, 18)
				var b := Vector2(15 * side, -14)
				on.draw_line(a, b, ink, 9, true)
				on.draw_line(a, b, UiLook.KINDS.part, 4.5, true)
				_star(on, Vector2(17 * side, -17), 9.0, UiLook.MAIN)
			if k == "tough":
				for i in 3:
					_star(on, Vector2((i - 1) * 13, 25 - absi(i - 1) * 2), 6.5, UiLook.BAD)
		"contest":  # a cup
			var gold: Color = UiLook.TIERS.rare
			for side in [-1.0, 1.0]:
				on.draw_arc(Vector2(15 * side, -9), 8, 0, TAU, 20, ink, 7, true)
				on.draw_arc(Vector2(15 * side, -9), 8, 0, TAU, 20, gold, 3, true)
			var cup := PackedVector2Array([Vector2(-16, -21), Vector2(16, -21), Vector2(13, -3), Vector2(4, 7), Vector2(4, 13), Vector2(12, 20), Vector2(-12, 20), Vector2(-4, 13), Vector2(-4, 7), Vector2(-13, -3)])
			on.draw_colored_polygon(cup, gold)
			cup.append(cup[0])
			on.draw_polyline(cup, ink, 3.0, true)
			_star(on, Vector2(0, -10), 7.0, UiLook.PAPER)
		"rest":
			on.draw_line(Vector2(-14, 17), Vector2(8, -7), ink, 13, true)  # a spanner
			on.draw_line(Vector2(-14, 17), Vector2(8, -7), UiLook.PAPER_LOW, 7, true)
			on.draw_arc(Vector2(13, -13), 9, deg_to_rad(-15), deg_to_rad(-15 + 290), 20, ink, 10, true)
			on.draw_arc(Vector2(13, -13), 9, deg_to_rad(-8), deg_to_rad(-22 + 290), 20, UiLook.PAPER_LOW, 5, true)
			UiHearts.heart(on, Vector2(-13, -11), 20, UiLook.BAD.lightened(0.15))
		"treasure":
			on.draw_style_box(UiLook.box(UiLook.KINDS.part, 0, Vector2.ZERO, 7, 3), Rect2(-22, -4, 44, 23))
			on.draw_style_box(UiLook.box(UiLook.KINDS.part.lightened(0.2), 0, Vector2.ZERO, 14, 3), Rect2(-22, -19, 44, 17))
			on.draw_rect(Rect2(-5, -8, 10, 12), ink)
			on.draw_rect(Rect2(-2.5, -5.5, 5, 7), UiLook.TIERS.rare)
		"boss":
			var crown := PackedVector2Array([Vector2(-23, 17), Vector2(-26, -14), Vector2(-12, -1), Vector2(0, -21), Vector2(12, -1), Vector2(26, -14), Vector2(23, 17)])
			on.draw_colored_polygon(crown, UiLook.BAD.lightened(0.1))
			crown.append(crown[0])
			on.draw_polyline(crown, ink, 3.5, true)
			for x in [-26, 0, 26]:
				var at := Vector2(x, -16 if x else -23)
				on.draw_circle(at, 5.5, ink, true, -1, true)
				on.draw_circle(at, 3.2, UiLook.TIERS.rare, true, -1, true)
			on.draw_line(Vector2(-20, 10), Vector2(20, 10), ink, 2.5, true)
		_:
			on.draw_string(UiLook.HEADING, Vector2(-30, 14), "?", HORIZONTAL_ALIGNMENT_CENTER, 60, 40, ink)


static func _star(on: CanvasItem, at: Vector2, r: float, fill: Color) -> void:
	var star := PackedVector2Array()
	for i in 10:
		star.append(at + Vector2.from_angle(i * TAU / 10 - PI / 2) * r * (1.0 if i % 2 == 0 else 0.5))
	on.draw_colored_polygon(star, fill)
	star.append(star[0])
	on.draw_polyline(star, UiLook.INK, 2.0, true)
