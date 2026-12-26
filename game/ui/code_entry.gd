class_name UiCodeEntry
extends LineEdit
## A text box that looks like four letter tiles. Pasting works, and anything that isn't a letter is dropped.

signal address_pasted(text: String)   ## someone put 203.0.113.25:24642 here instead of a code

const TILE := Vector2(54, 60)
const SPACE := 8.0

var _blink := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(TILE.x * 4 + SPACE * 3, TILE.y)
	context_menu_enabled = false
	for s in ["normal", "focus", "read_only"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	for c in ["font_color", "caret_color", "selection_color", "font_selected_color"]:
		add_theme_color_override(c, Color.TRANSPARENT)
	text_changed.connect(_clean)
	focus_entered.connect(func(): caret_column = text.length())


func _clean(t: String) -> void:
	if t.count(".") >= 3:
		text = ""
		address_pasted.emit(t.strip_edges())
		return
	var out := ""
	for ch in t.to_upper():
		if ch >= "A" and ch <= "Z" and out.length() < 4:
			out += ch
	if out != t:
		text = out
	caret_column = out.length()
	queue_redraw()


func _process(dt: float) -> void:
	_blink = fmod(_blink + dt, 1.0)
	queue_redraw()


func _draw() -> void:
	for i in 4:
		draw_tile(self, Vector2(i * (TILE.x + SPACE), 0), TILE, text.substr(i, 1), has_focus() and i == mini(text.length(), 3))
	if has_focus() and text.length() < 4 and _blink < 0.5:
		draw_rect(Rect2(text.length() * (TILE.x + SPACE) + TILE.x / 2 - 2, 16, 4, TILE.y - 32), UiLook.INK)


static func draw_tile(on: Control, at: Vector2, size: Vector2, letter: String, hot := false) -> void:
	var s := UiLook.box(UiLook.PAPER if letter else UiLook.PAPER_LOW, 0, Vector2.ZERO, 12)
	if hot:
		UiLook.rim(s, UiLook.HOT)
	on.draw_style_box(s, Rect2(at, size))
	if letter:
		var f := UiLook.HEADING
		var fs := int(size.y * 0.66)
		var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		on.draw_string(f, at + Vector2((size.x - w) / 2.0, size.y * 0.5 + f.get_ascent(fs) * 0.38), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiLook.INK)
