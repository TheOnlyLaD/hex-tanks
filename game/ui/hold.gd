class_name UiHold
extends Control
## An online match that stands still because the connection is gone: why, what is safe, and what the player can do about it.
## The game says what it shows with Ui.show_hold(). Esc still opens the menu over it.

var ui: Ui
var _title: Label
var _text: Label
var _buttons: VBoxContainer


func _ready() -> void:
	add_to_group("pad_screen")
	add_child(UiLook.shade(0.45))
	var mid := CenterContainer.new()
	add_child(mid)
	UiLook.fill(mid)
	var panel := PanelContainer.new()
	mid.add_child(panel)
	UiLook.keep_inside(mid, panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	_title = UiLook.shout("", UiLook.TITLE, UiLook.HOT)
	col.add_child(_title)
	_text = UiLook.wrapped(UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL), 560)
	col.add_child(_text)
	_buttons = VBoxContainer.new()
	col.add_child(_buttons)
	refresh()


## Shows ui.hold_view: title, text, and buttons as [what it says, which signal of Ui it sends].
func refresh() -> void:
	var v := ui.hold_view
	if v.is_empty():
		return
	_title.text = v.title
	UiLook.fit(_title, 560.0, UiLook.TITLE)
	_text.text = v.text
	var had := _buttons.get_children().map(func(b): return b.text)
	if had == v.buttons.map(func(b): return b[0]):
		return  # a button that is made again while it is being clicked would miss the click
	UiLook.clear(_buttons)
	for b in v.buttons:
		_buttons.add_child(UiLook.button(ui, b[0], func(): ui.emit_signal(b[1]), "" if b[1] == "leave_pressed" else "MainButton", false))
