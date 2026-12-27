class_name UiSheet
extends Control
## What every sheet that opens over another screen shares: a dimmed background, a title at the top left, tabs beside it if there
## are any, and Back at the bottom left. Settings, Your tank and Achievements are made this way.
##
## To add one: extend this, call build("Title") first in _ready(), and fill `body`, `head` (right of the title) and
## `foot` (right of Back). Then add it to the list in Ui._make_sheets(): Esc, Start, B and the highlight work by themselves.

const SHADE := 0.72

var ui: Ui
var head: HBoxContainer
var body: VBoxContainer
var foot: HBoxContainer


func build(title: String) -> void:
	add_child(UiLook.shade(SHADE))
	var mid := CenterContainer.new()
	add_child(mid)
	UiLook.fill(mid)
	var panel := PanelContainer.new()
	mid.add_child(panel)
	UiLook.keep_inside(mid, panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	top.add_child(UiLook.shout(title, UiLook.TITLE, UiLook.HOT))
	head = HBoxContainer.new()
	head.size_flags_horizontal = SIZE_EXPAND_FILL
	head.alignment = BoxContainer.ALIGNMENT_END
	top.add_child(head)
	body = VBoxContainer.new()
	col.add_child(body)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 20)
	col.add_child(bottom)
	bottom.add_child(UiLook.button(ui, "Back", close, "", false))
	foot = HBoxContainer.new()
	foot.size_flags_horizontal = SIZE_EXPAND_FILL
	bottom.add_child(foot)


## A tab for `head`. Light it with pick_one().
func tab(text: String, press: Callable) -> Button:
	var b := UiLook.button(ui, text, press, "", false)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(b)
	return b


## Lights one of a row of buttons, the way every choice in the game is shown.
static func pick_one(buttons: Array[Button], chosen: int) -> void:
	for i in buttons.size():
		buttons[i].theme_type_variation = "OnButton" if i == chosen else ""


func open() -> void:
	visible = true


func close() -> void:
	visible = false
