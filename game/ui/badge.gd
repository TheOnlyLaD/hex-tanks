class_name UiBadge
extends Control
## The medal of one achievement: a gold star once it is earned, until then a plain disc with a rim that fills up.

var _full := 0.0           # 0 to 1


func _init(full: float) -> void:
	_full = full
	custom_minimum_size = Vector2(54, 54)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var mid := size / 2.0
	var got := _full >= 1.0
	draw_circle(mid + Vector2(1.5, 3), 25, Color(0, 0, 0, 0.3), true, -1, true)
	draw_circle(mid, 25, UiLook.HOT if got else UiLook.PAPER_LOW, true, -1, true)
	draw_circle(mid, 25, UiLook.EDGE, false, 2.0, true)
	if not got and _full > 0.0:
		draw_arc(mid, 20.5, -PI / 2, -PI / 2 + TAU * _full, 40, UiLook.MAIN, 6.0, true)
	var star := PackedVector2Array()
	for i in 10:
		star.append(mid + Vector2.from_angle(i * TAU / 10 - PI / 2) * ((16.0 if got else 11.0) * (1.0 if i % 2 == 0 else 0.48)))
	draw_colored_polygon(star, UiLook.PAPER if got else UiLook.PAPER_LOW.darkened(0.25))
	star.append(star[0])
	if got:
		draw_polyline(star, UiLook.EDGE, 2.0, true)
