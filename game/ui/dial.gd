class_name UiDial
extends Control
## A key and how ready its move is. It fills up from the bottom and lights up when you can use it.

var _what := ""
var _key := ""
var _k := 1.0


func _init(what: String) -> void:
	_what = what
	custom_minimum_size = Vector2(76, 58)
	mouse_filter = MOUSE_FILTER_IGNORE


func rename(what: String) -> void:
	if what != _what:
		_what = what
		queue_redraw()


func show_value(key: String, k: float) -> void:
	if key != _key or absf(k - _k) > 0.01 or (k >= 1.0) != (_k >= 1.0):
		_key = key
		_k = k
		queue_redraw()


func _draw() -> void:
	var ready := _k >= 1.0
	draw_style_box(UiLook.box(UiLook.HOT if ready else UiLook.PANEL_LOW, 0, Vector2.ZERO, 12), Rect2(Vector2.ZERO, size))
	if not ready:
		var h := (size.y - 8) * _k
		draw_rect(Rect2(4, size.y - 4 - h, size.x - 8, h), UiLook.PANEL_LOW.lightened(0.16))
	var c := UiLook.INK if ready else UiLook.PAPER
	var letters := UiLook.px(21)
	while letters > 14 and UiLook.HEADING.get_string_size(_what, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > size.x - 8:
		letters -= 1
	draw_string(UiLook.HEADING, Vector2(0, 28), _what, HORIZONTAL_ALIGNMENT_CENTER, size.x, letters, c)
	draw_string(UiLook.HEAVY, Vector2(0, 46), _key, HORIZONTAL_ALIGNMENT_CENTER, size.x, UiLook.px(14), c)
