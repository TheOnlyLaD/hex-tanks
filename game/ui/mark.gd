class_name UiMark
extends Control
## The shape that goes with a player's colour, for anyone who can't rely on colours: circle, triangle, square and diamond.
## Shown when "Player shapes" is on in Settings, on every name and beside every health bar.

const NAMES: Array[String] = ["circle", "triangle", "square", "diamond"]

var _slot: int
var _colour: Color


func _init(slot: int, high := 14.0, colour := UiLook.INK) -> void:
	_slot = slot
	_colour = colour
	custom_minimum_size = Vector2(high, high)
	size_flags_vertical = SIZE_SHRINK_CENTER
	size_flags_horizontal = SIZE_SHRINK_BEGIN
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_colored_polygon(outline(_slot, size / 2.0, minf(size.x, size.y) / 2.0), _colour)


## The shape as points around `at`. All four cover about the same area.
static func outline(slot: int, at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	match posmod(slot, 4):
		0:
			for i in 20:
				out.append(Vector2.from_angle(i * TAU / 20) * r * 0.9)
		1:
			out = [Vector2(0, -r), Vector2(r * 1.05, r * 0.85), Vector2(-r * 1.05, r * 0.85)]
		2:
			out = [Vector2(-r, -r) * 0.82, Vector2(r, -r) * 0.82, Vector2(r, r) * 0.82, Vector2(-r, r) * 0.82]
		3:
			out = [Vector2(0, -r * 1.15), Vector2(r * 0.95, 0), Vector2(0, r * 1.15), Vector2(-r * 0.95, 0)]
	for i in out.size():
		out[i] += at
	return out
