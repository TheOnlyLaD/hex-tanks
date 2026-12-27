class_name UiTrouble
extends VBoxContainer
## How much extra trouble the next run of the adventure has: a row of buttons and what it means. Nothing at all until a first
## finished run has opened it. The choice is ui.quest_trouble, the steps are Quest.TROUBLE.

var ui: Ui
var _ink: Color
var _middle: bool          # centred, or in line with the rows of a sheet
var _buttons: Array[Button] = []
var _about: Label


func _init(to: Ui, ink: Color, middle: bool) -> void:
	_middle = middle
	ui = to
	_ink = ink


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER if _middle else BoxContainer.ALIGNMENT_BEGIN
	add_child(row)
	var l := UiLook.label("Extra trouble", 20, _ink, UiLook.HEAVY)
	l.custom_minimum_size.x = 150 if _middle else 120
	row.add_child(l)
	for i in Quest.TROUBLE.size() + 1:
		var b := UiLook.button(ui, "None" if i == 0 else str(i), _choose.bind(i), "", false)
		b.custom_minimum_size.x = 64
		_buttons.append(b)
		row.add_child(b)
	_about = UiLook.label("", UiLook.TEXT, _ink)
	if _middle:
		_about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(UiLook.wrapped(_about, 700))
	refresh()


func refresh() -> void:
	var open: int = ui.record.count("quest_open")
	visible = open > 0
	ui.quest_trouble = mini(ui.quest_trouble, open)
	UiSheet.pick_one(_buttons, ui.quest_trouble)
	for i in _buttons.size():
		_buttons[i].disabled = i > open
	_about.text = about(ui.quest_trouble) if ui.quest_trouble else "Finish a run to open the next step."


func _choose(i: int) -> void:
	ui.quest_trouble = i
	refresh()


## A step in words, with those before it.
static func about(step: int) -> String:
	return "%s: %s%s" % [Quest.TROUBLE[step - 1].name, Quest.TROUBLE[step - 1].text, "" if step == 1 else " And everything before it."]
