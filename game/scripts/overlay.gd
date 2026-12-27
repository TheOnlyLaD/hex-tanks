class_name Overlay
extends Control
## Names, health bars, cooldowns, floating notes and speech bubbles, drawn flat on top of the 3D view.

const FONT := preload("res://fonts/LilitaOne.woff2")

static var INK: Color = Style.pick({"cardboard": Color("4a2c17"), "cartoon": Color("12303a")})

var camera: Camera3D
var bars: Array[Dictionary] = []   # filled in every frame by main.gd
var notes: Array[Dictionary] = []  # floating text
var corner := ""                   # small text in the bottom right corner
var hint := ""                     # one line near the bottom of the screen
var aim := PackedVector3Array()    # dots in front of my tank, for controllers
var bubbles := {}                  # colour slot -> {text, t}


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func note(at: Vector3, text: String, colour := Color.WHITE) -> void:
	notes.append({"at": at, "text": text, "colour": colour, "t": 0.0})


func say(slot: int, text: String) -> void:
	bubbles[slot] = {"text": text, "t": 0.0}


func _process(dt: float) -> void:
	for n in notes:
		n.t += dt
	notes = notes.filter(func(n): return n.t < 1.7).slice(-8)
	for k in bubbles.keys():
		bubbles[k].t += dt
		if bubbles[k].t > 1.6:
			bubbles.erase(k)
	queue_redraw()


func _text(at: Vector2, text: String, size: int, colour: Color) -> void:
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	at.x = clampf(at.x - w / 2.0, 8.0, maxf(8.0, get_viewport_rect().size.x - w - 8.0))
	draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(6, size / 3), Color(INK, colour.a))
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


func _draw() -> void:
	if not camera:
		return
	for i in aim.size():
		var dot := camera.unproject_position(aim[i])
		var r := 5.0 - i * 0.5
		draw_circle(dot, r + 2.0, Color(INK, 0.7 - i * 0.08))
		draw_circle(dot, r, Color(1, 1, 1, 0.95 - i * 0.1))
	for b in bars:
		var at := camera.unproject_position(b.at)
		var w := 130.0 if b.wide else 58.0  # the boss
		var box := Rect2(at.x - w / 2.0, at.y, w, 9.0)
		draw_rect(box.grow(3.0), INK)
		draw_rect(box, Color(INK.lightened(0.15)))
		var full: float = clampf(b.hp / b.max, 0.0, 1.0)
		draw_rect(Rect2(box.position, Vector2(w * full, 9.0)), (Color.WHITE if b.team < 0 else Style.side(b.team).lightened(0.25)) if full > 0.35 else Color("ff5470"))
		if b.mine:  # your own ward and hop, as two thin lines filling up
			for i in 2:
				var cd: float = b.ward_cd if i == 0 else b.hop_cd
				var line := Rect2(box.position + Vector2(i * (w / 2.0 + 1.0), 14.0), Vector2(w / 2.0 - 1.0, 5.0))
				draw_rect(line.grow(1.5), INK)
				draw_rect(Rect2(line.position, Vector2(line.size.x * (1.0 - cd), 5.0)), (Color("bdf1ff") if i == 0 else Color("ffd15c")) if cd <= 0.0 else Color("7f9aa0"))
		if b.get("left", 0) > 0:  # seconds the golden hat still needs
			_text(camera.unproject_position(b.at + Vector3(0, 5.4, -1.0)), str(b.left), 34 if b.left > 5 else 42, Color("ffd23f"))
		if b.name != "":
			_text(at + Vector2(0, 34), b.name, 18, Color.WHITE)
		if bubbles.has(b.c):
			var s: Dictionary = bubbles[b.c]
			var pop: float = minf(1.0, s.t * 9.0)
			var size := int(20 * pop) + 2
			var tw := FONT.get_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			var top := camera.unproject_position(b.at + Vector3(0, 4.6, 0)) - Vector2(0, 14)
			var bubble := Rect2(top.x - tw / 2.0 - 12.0, top.y - 24.0, tw + 24.0, 34.0)
			draw_colored_polygon([top + Vector2(-9, 8), top + Vector2(9, 8), top + Vector2(0, 24)], INK)
			draw_rect(bubble.grow(3.0), INK)
			draw_rect(bubble, Color.WHITE)
			draw_string(FONT, Vector2(top.x - tw / 2.0, top.y), s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)
	if corner != "":
		var end := get_viewport_rect().size - Vector2(FONT.get_string_size(corner, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x / 2.0 + 16.0, 16.0)
		_text(end, corner, 20, Color.WHITE)
	if hint != "":
		var screen := get_viewport_rect().size
		_text(Vector2(screen.x / 2.0, screen.y - 70.0), hint, 26, Color.WHITE)
	for n in notes:
		var c: Color = n.colour
		c.a = clampf((1.7 - n.t) * 3.0, 0.0, 1.0)
		_text(camera.unproject_position(n.at) - Vector2(0, 30.0 + n.t * 34.0), n.text, 26, c)
