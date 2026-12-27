class_name UiPips
extends Control
## Points won, as filled dots out of the number needed, or as "6 / 10" when that is too many dots.
## A round won toward the next point fills part of a dot.

const MOST := 7

var won := 0
var need := 5
var part := 0.0   ## how much of the next dot is filled, 0 to 1


func _init(w: int, n: int, toward := 0.0) -> void:
	won = w
	need = n
	part = toward
	custom_minimum_size = Vector2(n * 15 - 3, 14)
	if need > MOST:
		custom_minimum_size.x = _wide() + (18.0 if part > 0.0 else 0.0)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _text() -> String:
	return "%d / %d" % [won, need]


func _wide() -> float:
	return UiLook.HEAVY.get_string_size(_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, UiLook.px(17)).x


func _draw() -> void:
	if need > MOST:
		draw_string(UiLook.HEAVY, Vector2(0, size.y / 2.0 + 6.0), _text(), HORIZONTAL_ALIGNMENT_LEFT, -1, UiLook.px(17), UiLook.INK)
		if part > 0.0:
			_started(Vector2(_wide() + 12.0, size.y / 2.0))
		return
	for i in need:
		var at := Vector2(6 + i * 15, size.y / 2.0)
		if i < won:
			draw_circle(at, 6, UiLook.INK, true, -1, true)
		elif i == won and part > 0.0:
			_started(at)
		else:
			draw_circle(at, 4.8, UiLook.INK, false, 2.0, true)


## A dot filled from the left, as far as `part`.
func _started(at: Vector2) -> void:
	draw_circle(at, 4.8, UiLook.INK, false, 2.0, true)
	var edge := (part * 2.0 - 1.0) * 5.5
	var turn := acos(clampf(edge / 5.5, -1.0, 1.0))
	var piece := PackedVector2Array()
	for k in 17:
		piece.append(at + Vector2.from_angle(lerpf(turn, TAU - turn, k / 16.0)) * 5.5)
	draw_colored_polygon(piece, UiLook.INK)
