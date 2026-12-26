class_name UiRosette
extends Control
## A prize ribbon with a place on it.

var _place := 1
var _tone := Color.WHITE


func _init(place: int, tone: Color) -> void:
	_place = place
	_tone = tone
	custom_minimum_size = Vector2(90, 92)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var mid := Vector2(45, 40)
	for s in [-1.0, 1.0]:
		var tail := PackedVector2Array([Vector2(-9, 0), Vector2(9, 0), Vector2(10, 52), Vector2(0, 43), Vector2(-10, 52)])
		for i in tail.size():
			tail[i] = mid + (tail[i] + Vector2(0, 6)).rotated(-s * 0.32)
		_cut(tail, _tone.darkened(0.2))
	for ring in 2:
		var p := PackedVector2Array()
		for i in 32:
			p.append(mid + Vector2.from_angle(i * TAU / 32.0 + ring * 0.1) * ((38.0 if i % 2 else 33.0) - ring * 9.0))
		_cut(p, _tone if ring == 0 else _tone.lightened(0.3))
	draw_circle(mid, 18, UiLook.PAPER, true, -1, true)
	draw_string(UiLook.HEADING, mid + Vector2(-20, 9), str(_place), HORIZONTAL_ALIGNMENT_CENTER, 40, 26, UiLook.INK)


func _cut(p: PackedVector2Array, c: Color) -> void:
	var low := PackedVector2Array()
	for q in p:
		low.append(q + Vector2(1.5, 3))
	draw_colored_polygon(low, Color(0, 0, 0, 0.3))
	draw_colored_polygon(p, c)
	p.append(p[0])
	draw_polyline(p, UiLook.EDGE, 2.0, true)
