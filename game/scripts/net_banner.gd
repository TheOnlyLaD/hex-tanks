class_name NetBanner
extends Control
## Says how the connection is doing, above every other screen: a small ping, a warning when it is shaky,
## a big notice while reconnecting, and who dropped out or came back.

signal told(text: String)  ## for tests

const FONT := preload("res://fonts/LilitaOne.woff2")
const SHOW := 4.0

var _notes: Array[Dictionary] = []
var _ping := 0.0
var _late := 0.0
var _silence := 0.0
var _give_up := 45.0
var _on := false
var _held := ""            # why the match stands still, for as long as it does
var _rough := 0.0          # seconds the connection has been bad


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func say(text: String) -> void:
	_notes.append({"text": text, "t": 0.0})
	_notes = _notes.slice(-3)
	told.emit(text)


func hush() -> void:
	_notes.clear()


## A line that stays until it is "" again.
func hold(text: String) -> void:
	_held = text


## Guests call this every frame.
func show_link(ping: float, late: float, silence: float, give_up: float) -> void:
	_ping = ping
	_late = late
	_silence = silence
	_give_up = give_up
	_on = true


func clear() -> void:
	_on = false
	_held = ""
	_rough = 0.0
	_notes.clear()


func _process(dt: float) -> void:
	for n in _notes:
		n.t += dt
	_notes = _notes.filter(func(n): return n.t < SHOW)
	_rough = clampf(_rough + (dt if _ping > 220.0 or _late > 150.0 else -dt), 0.0, 3.0)
	queue_redraw()


func _line(y: float, text: String, size: int, a := 1.0) -> void:
	size = UiLook.px(size)
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := (get_viewport_rect().size.x - w) / 2.0
	var box := Rect2(x - 18.0, y, w + 36.0, size * 1.6)
	draw_rect(box.grow(3.0), Color(Overlay.INK, a))
	draw_rect(box, Color(Color("fff1cf"), a))
	draw_string(FONT, Vector2(x, y + size * 1.15), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(Overlay.INK, a))


func _draw() -> void:
	var y := 96.0
	if _held:
		_line(y, _held, 30)
		y += 58.0
	if _on:
		if _silence > 1.0 and not _held:
			_line(y, "Lost touch with the host. Reconnecting..." + (" %d" % ceili(maxf(0.0, _give_up - _silence)) if _give_up < 100.0 else ""), 30)
			y += 58.0
		var text := "%d ms" % roundi(_ping)
		if _rough > 1.5:
			text = "Shaky connection, " + text
		var size := UiLook.px(16)
		var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := Vector2(get_viewport_rect().size.x - w - 12.0, 24.0)
		draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Overlay.INK)
		draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("ff8a5c") if _rough > 1.5 else Color.WHITE)
	for n in _notes:
		_line(y, n.text, 22, clampf((SHOW - n.t) * 3.0, 0.0, 1.0))
		y += 44.0
