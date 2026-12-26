class_name UiTitle
extends Control
## The game's name, with every letter cut from its own scrap of paper.

const WORDS := "HEX TANKS"


func _init() -> void:
	custom_minimum_size = Vector2(430, 92)
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var f := UiLook.HEADING
	var x := 30.0
	var n := 0
	for i in WORDS.length():
		if WORDS[i] == " ":
			x += 17.0
			continue
		var tilt: float = [-0.09, 0.05, -0.04, 0.08, -0.06, 0.03, -0.08, 0.07][n]
		var size_px := Vector2(51, 70 + (n * 5) % 9)
		draw_set_transform(Vector2(x, 46 + (-4 if n % 2 else 4)), tilt)
		draw_style_box(UiLook.box(UiLook.player([0, 3, 1, 2, 3, 0, 2, 1][n]), 3, Vector2.ZERO, 6, 3), Rect2(-size_px / 2.0, size_px))
		var w := f.get_string_size(WORDS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
		draw_string(f, Vector2(-w / 2.0, 20), WORDS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 52, UiLook.INK)
		x += 53.0
		n += 1
