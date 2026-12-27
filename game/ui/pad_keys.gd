class_name UiPadKeys
extends Control
## Letters to pick with a controller, for the text boxes on the title.

const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const DIGITS := "1234567890"

var ui: Ui
var box: LineEdit
var _text: Label
var _grid: GridContainer


func _ready() -> void:
	add_child(UiLook.shade(0.6))
	var mid := CenterContainer.new()
	add_child(mid)
	UiLook.fill(mid)
	var panel := PanelContainer.new()
	mid.add_child(panel)
	UiLook.keep_inside(mid, panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	_text = UiLook.shout("", UiLook.TITLE)
	col.add_child(_text)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	col.add_child(_grid)
	var row := HBoxContainer.new()
	col.add_child(row)
	for b in [UiLook.button(ui, "Delete", erase, "", false), UiLook.button(ui, "Done", close, "MainButton", false)]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(b)


func open(line: LineEdit) -> void:
	box = line
	var chars := LETTERS + DIGITS + " "
	if box is UiCodeEntry:
		chars = LETTERS
	elif box.max_length > 12:  # an address
		chars = "123.456:7890"
	_grid.columns = 4 if chars.length() == 12 else 9
	UiLook.clear(_grid)
	for ch in chars:
		var b := UiLook.button(ui, "Space" if ch == " " else ch, add.bind(ch), "SmallButton" if ch == " " else "", false)
		b.custom_minimum_size = Vector2(58, 46)
		_grid.add_child(b)
	visible = true
	_show()


func add(ch: String) -> void:
	if box is UiCodeEntry:
		if box.text.length() >= 4:
			return
	else:
		if box.text.length() >= box.max_length:
			return
		if box.text != "" and not box.text.ends_with(" "):
			ch = ch.to_lower()  # Capitals only at the start of a word.
	_put(box.text + ch)
	if box is UiCodeEntry and box.text.length() == 4:
		close()


func erase() -> void:
	_put(box.text.left(-1))


func _put(text: String) -> void:
	box.text = text
	box.caret_column = text.length()
	box.text_changed.emit(text)
	_show()


func _show() -> void:
	_text.text = box.text if box.text else " "


func close() -> void:
	visible = false
