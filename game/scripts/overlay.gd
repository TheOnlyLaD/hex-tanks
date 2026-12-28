class_name Overlay
extends Control
## Names, health bars, cooldowns, floating notes and speech bubbles, drawn flat on top of the 3D view.

const TOP := 92.0      ## floating notes stay below the scores
const FONT := preload("res://fonts/LilitaOne.woff2")

static var INK: Color
static var flashes := 1.0    ## 0 to 1, set by Options


static func _static_init() -> void:
	restyle()


static func restyle() -> void:
	INK = Style.pick({"cardboard": Color("4a2c17"), "cartoon": Color("12303a"), "night": Color("120d2a"), "sweet": Color("3b1a14"), "ink": Color("2e1810")})


var camera: Camera3D
var bars: Array[Dictionary] = []   # filled in every frame by main.gd
var saves: Array[Dictionary] = []  # the same: rescues, as {at, k (0 to 1), team}
var notes: Array[Dictionary] = []  # floating text
var corner := ""                   # small text in the bottom right corner
var mark := {}                     # at, text, colour: words over a spot in the arena
var order := ""                    # what to do right now, under the boss's health
var hint := ""                     # one line near the bottom of the screen
var aim := PackedVector3Array()    # dots in front of my tank, for controllers
var bubbles := {}                  # colour slot -> {text, t}
var _lag := {}                     # colour slot -> {hp, shown, wait}: the health just lost stays on the bar for a moment
var _sting := 0.0                  # the screen's edges glow when I am hurt


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func note(at: Vector3, text: String, colour := Color.WHITE) -> void:
	notes.append({"at": at, "text": text, "colour": colour, "t": 0.0})


func say(slot: int, text: String) -> void:
	bubbles[slot] = {"text": text, "t": 0.0}


## I was hurt. `hard` goes from 0 to 1.
func sting(hard: float) -> void:
	_sting = maxf(_sting, hard)


func _follow_health(dt: float) -> void:
	var now := {}
	for b in bars:
		if now.has(b.c):
			continue  # a double, which shows the same
		var l: Dictionary = _lag.get(b.c, {"hp": b.hp, "shown": b.hp, "wait": 0.0})
		if b.ghost or l.get("ghost", false):  # time that runs out is nothing lost, and neither is what a ghost had left
			l = {"hp": b.hp, "shown": b.hp, "wait": 0.0}
		l.ghost = b.ghost
		if b.hp < l.hp - 2.0:
			l.wait = 0.28
		l.hp = b.hp
		l.wait = maxf(0.0, l.wait - dt)
		if l.wait <= 0.0:
			l.shown = move_toward(l.shown, b.hp, b.max * 1.8 * dt)
		l.shown = maxf(l.shown, b.hp)
		now[b.c] = l
	_lag = now


func _process(dt: float) -> void:
	_follow_health(dt)
	_sting = move_toward(_sting, 0.0, dt * 2.8)
	for n in notes:
		n.t += dt
	notes = notes.filter(func(n): return n.t < 1.7).slice(-8)
	for k in bubbles.keys():
		bubbles[k].t += dt
		if bubbles[k].t > 1.6:
			bubbles.erase(k)
	queue_redraw()


func _text(at: Vector2, text: String, size: int, colour: Color) -> void:
	size = UiLook.px(size)
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	at.x = clampf(at.x - w / 2.0, 8.0, maxf(8.0, get_viewport_rect().size.x - w - 8.0))
	draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(6, size / 3), Color(INK, colour.a))
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


## Soft coral edges, clear in the middle where the fight is.
func _draw_sting() -> void:
	var s := get_viewport_rect().size
	var deep := s.y * 0.09
	var a := Color(1.0, 0.33, 0.3, 0.36 * _sting * flashes)
	var none := Color(a, 0.0)
	var inner := Rect2(Vector2.ZERO, s).grow(-deep)
	var o := [Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]
	var n := [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for i in 4:
		var j := (i + 1) % 4
		draw_polygon([o[i], o[j], n[j], n[i]], [a, a, none, none])


func _draw() -> void:
	if not camera:
		return
	if _sting > 0.0:
		_draw_sting()
	for i in aim.size():
		var dot := camera.unproject_position(aim[i])
		var r := 5.0 - i * 0.5
		draw_circle(dot, r + 2.0, Color(INK, 0.7 - i * 0.08))
		draw_circle(dot, r, Color(1, 1, 1, 0.95 - i * 0.1))
	for b in bars:
		var at := camera.unproject_position(b.at)
		var lag: Dictionary = _lag.get(b.c, {"shown": b.hp, "wait": 0.0})
		at.y += sin(lag.wait * 75.0) * lag.wait * 14.0  # rattles
		var w := 130.0 if b.wide else 58.0  # the boss
		var box := Rect2(at.x - w / 2.0, at.y, w, 9.0)
		draw_rect(box.grow(3.0), INK)
		draw_rect(box, Color(INK.lightened(0.15)))
		var full: float = clampf(b.hp / b.max, 0.0, 1.0)
		draw_rect(Rect2(box.position, Vector2(w * clampf(lag.shown / b.max, 0.0, 1.0), 9.0)), Color("ff9a3c"))
		draw_rect(Rect2(box.position, Vector2(w * full, 9.0)), (Color.WHITE if b.team < 0 else Style.side(b.team).lightened(0.25)) if full > 0.35 else Color("ff5470"))
		if b.ghost:  # not health but time, so it doesn't look like either
			draw_rect(Rect2(box.position, Vector2(w * full, 9.0)), Color("6fd6ea"))
		if b.mine:  # your own ward and hop, as two thin lines filling up
			for i in 2:
				var cd: float = b.ward_cd if i == 0 else b.hop_cd
				var line := Rect2(box.position + Vector2(i * (w / 2.0 + 1.0), 14.0), Vector2(w / 2.0 - 1.0, 5.0))
				draw_rect(line.grow(1.5), INK)
				draw_rect(Rect2(line.position, Vector2(line.size.x * (1.0 - cd), 5.0)), (Color("bdf1ff") if i == 0 else Color("ffd15c")) if cd <= 0.0 else Color("7f9aa0"))
		if Style.MARKS:
			var spot := box.position + Vector2(-15.0, 4.5)
			draw_colored_polygon(UiMark.outline(b.c, spot, 13.0), INK)
			draw_colored_polygon(UiMark.outline(b.c, spot, 11.0), Color.WHITE)
			draw_colored_polygon(UiMark.outline(b.c, spot, 8.0), Style.team(b.c))
		if b.get("left", 0) > 0:  # seconds the golden hat still needs
			_text(camera.unproject_position(b.at + Vector3(0, 5.4, -1.0)), str(b.left), 34 if b.left > 5 else 42, Color("ffd23f"))
		if b.name != "":
			_text(at + Vector2(0, 34), b.name, 18, Color.WHITE)
		if bubbles.has(b.c):
			var s: Dictionary = bubbles[b.c]
			var pop: float = minf(1.0, s.t * 9.0)
			var size := int(UiLook.px(20) * pop) + 2
			var tw := FONT.get_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			var top := camera.unproject_position(b.at + Vector3(0, 4.6, 0)) - Vector2(0, 14)
			var bubble := Rect2(top.x - tw / 2.0 - 12.0, top.y - size - 2.0, tw + 24.0, size + 12.0)
			draw_colored_polygon([top + Vector2(-9, 8), top + Vector2(9, 8), top + Vector2(0, 24)], INK)
			draw_rect(bubble.grow(3.0), INK)
			draw_rect(bubble, Color.WHITE)
			draw_string(FONT, Vector2(top.x - tw / 2.0, top.y), s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)
	for s in saves:
		var at := camera.unproject_position(s.at)
		draw_arc(at, 27.0, 0.0, TAU, 32, INK, 13.0, true)
		draw_arc(at, 27.0, 0.0, TAU, 32, INK.lightened(0.25), 7.0, true)
		if s.k > 0.0:
			draw_arc(at, 27.0, -PI / 2.0, -PI / 2.0 + TAU * s.k, 32, Style.side(s.team).lightened(0.3) if s.team >= 0 else Color.WHITE, 7.0, true)
	if corner != "":
		var end := get_viewport_rect().size - Vector2(FONT.get_string_size(corner, HORIZONTAL_ALIGNMENT_LEFT, -1, UiLook.px(20)).x / 2.0 + 16.0, 16.0)
		_text(end, corner, 20, Color.WHITE)
	if mark:  # how many are under a boss's crate
		_text(camera.unproject_position(mark.at), mark.text, 40, mark.colour)
	if order != "":
		_text(Vector2(get_viewport_rect().size.x / 2.0, 136.0), order, 26, Color("ffe36a"))
	if hint != "":
		var screen := get_viewport_rect().size
		_text(Vector2(screen.x / 2.0, screen.y - 70.0), hint, 26, Color.WHITE)
	for n in notes:
		var c: Color = n.colour
		c.a = clampf((1.7 - n.t) * 3.0, 0.0, 1.0)
		var at := camera.unproject_position(n.at) - Vector2(0, 30.0 + n.t * 34.0)
		_text(Vector2(at.x, maxf(at.y, TOP)), n.text, 26, c)
