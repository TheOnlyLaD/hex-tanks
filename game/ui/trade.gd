class_name UiTrade
extends Control
## One thing a card gives or costs: a green tick or a red cross, then the words in the same colour.

const HIGH := 20.0
const LETTERS := 15
const ROOM := UiCard.SIZE.x - 59.0

var _good: bool


func _init(good: bool, text: String) -> void:
	_good = good
	custom_minimum_size.y = high()
	mouse_filter = MOUSE_FILTER_IGNORE
	var l := UiLook.label(text, LETTERS, UiLook.GOOD if good else UiLook.BAD, UiLook.HEAVY)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var big := UiLook.px(LETTERS)
	while big > LETTERS - 2 and UiLook.HEAVY.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > ROOM:
		big -= 1
	l.add_theme_font_size_override("font_size", big)
	add_child(l)
	UiLook.fill(l)
	l.offset_left = 23


static func high() -> float:
	return HIGH + UiLook.px(LETTERS) - LETTERS


func _draw() -> void:
	var at := Vector2(8, high() / 2.0)
	draw_circle(at, 8, UiLook.GOOD if _good else UiLook.BAD, true, -1, true)
	if _good:
		draw_polyline([at + Vector2(-4, 0), at + Vector2(-1, 3.5), at + Vector2(4, -3.5)], UiLook.PAPER, 2.4, true)
	else:
		draw_line(at + Vector2(-3, -3), at + Vector2(3, 3), UiLook.PAPER, 2.4, true)
		draw_line(at + Vector2(3, -3), at + Vector2(-3, 3), UiLook.PAPER, 2.4, true)
