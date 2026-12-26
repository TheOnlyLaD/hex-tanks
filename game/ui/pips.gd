class_name UiPips
extends Control
## Rounds won, as filled dots out of the number needed.

var won := 0
var need := 5


func _init(w: int, n: int) -> void:
	won = w
	need = n
	custom_minimum_size = Vector2(n * 15 - 3, 14)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	for i in need:
		var at := Vector2(6 + i * 15, size.y / 2.0)
		if i < won:
			draw_circle(at, 6, UiLook.INK, true, -1, true)
		else:
			draw_circle(at, 4.8, UiLook.INK, false, 2.0, true)
