class_name UiSlider
extends Control
## A bar to drag, with the amount beside it. Goes from 0 to 1.

signal moved(amount: float)

const STEP := 0.05
const WORDS := 58.0        ## room for "100%"

var amount := 1.0
var _held := false


func _init(start := 1.0) -> void:
	amount = start
	custom_minimum_size = Vector2(300, 38)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for s in [focus_entered, focus_exited, mouse_entered, mouse_exited]:
		s.connect(queue_redraw)


## Moves by whole steps, for the D-pad.
func nudge(steps: int) -> void:
	_to(amount + steps * STEP)


func show_amount(to: float) -> void:
	amount = to
	queue_redraw()


func _to(want: float) -> void:
	want = clampf(snappedf(want, STEP), 0.0, 1.0)
	if want != amount:
		show_amount(want)
		moved.emit(want)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_held = e.pressed
	if _held and e is InputEventMouse:
		_to((e.position.x - 14.0) / (size.x - WORDS - 28.0))
		accept_event()


func _draw() -> void:
	var bar := Rect2(0, size.y / 2.0 - 9.0, size.x - WORDS, 18)
	draw_style_box(UiLook.box(UiLook.PANEL_LOW, 0, Vector2.ZERO, 9, 3), bar)
	var x := 14.0 + (bar.size.x - 28.0) * amount
	if amount > 0.0:
		draw_rect(Rect2(bar.position + Vector2(4, 4), Vector2(x - 4.0, 10)), UiLook.HOT)
	draw_style_box(UiLook.box(UiLook.PAPER, 3, Vector2.ZERO, 10, 3), Rect2(x - 13.0, size.y / 2.0 - 17.0, 26, 32))
	var words := "%d%%" % roundi(amount * 100.0) if amount > 0.0 else "Off"
	draw_string(UiLook.HEAVY, Vector2(size.x - WORDS + 8.0, size.y / 2.0 + 6.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, UiLook.px(UiLook.TEXT), UiLook.ON_PANEL)
	if has_focus():
		draw_style_box(UiLook.rim(UiLook.box(Color.TRANSPARENT, 0, Vector2.ZERO, UiLook.CORNER, 6), UiLook.CHOSEN, 5.0), Rect2(Vector2.ZERO, size))
