class_name UiHearts
extends Control
## Lives left in the solo adventure: full hearts, then empty ones.

var left := 3
var most := 3
var _big := 26.0


func _init(l: int, m: int, big := 26.0) -> void:
	left = l
	most = maxi(l, m)
	_big = big
	custom_minimum_size = Vector2(most * (big + 5.0) - 5.0, big)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	for i in most:
		heart(self, Vector2(_big / 2.0 + i * (_big + 5.0), size.y / 2.0), _big, UiLook.BAD.lightened(0.15) if i < left else UiLook.PAPER_LOW)


static func heart(on: CanvasItem, at: Vector2, big: float, fill: Color) -> void:
	var shape := PackedVector2Array()
	for i in 32:
		var a := i * TAU / 32
		shape.append(at + Vector2(16.0 * pow(sin(a), 3), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))) * big / 33.0)
	on.draw_colored_polygon(shape, fill)
	shape.append(shape[0])
	on.draw_polyline(shape, UiLook.INK, maxf(2.0, big / 11.0), true)
