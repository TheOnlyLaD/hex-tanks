class_name UiStarter
extends PanelContainer
## In the lobby, beside the seats: the upgrade everyone may start a match with, one of Cards.STARTERS, or a surprise.
## There is no timer and nothing to confirm. What is chosen counts when the host starts, and the tank in the lobby has it already.
## The words below are about the one that is pointed at, with every number it changes, or else about the chosen one, and then short:
## the tank should be in sight while it is tried out.

const WIDE := 536.0
const COLS := 4
const GAP := 6
const TILE := Vector2((WIDE - GAP * (COLS - 1)) / COLS, 68)

signal chosen

var ui: Ui
var _tiles := {}          # place in Cards.STARTERS, or -1 for a surprise -> its button
var _grid: GridContainer
var _words: VBoxContainer
var _shown := []          # what _grid and _words were made from
var _told := []           # what _words are about
var _over := -2           # the one that is pointed at, or -2


func _init(owner_ui: Ui) -> void:
	ui = owner_ui


func _ready() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	col.add_child(UiLook.label("Your first upgrade", UiLook.HEAD, UiLook.ON_PANEL, UiLook.HEADING))
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", GAP)
	_grid.add_theme_constant_override("v_separation", GAP)
	col.add_child(_grid)
	_words = VBoxContainer.new()
	_words.add_theme_constant_override("separation", 2)
	_words.custom_minimum_size.x = WIDE
	col.add_child(_words)


## Is there one to choose in this match?
func offers() -> bool:
	return not Custom.starters(ui.roster.get("custom", Custom.normal())).is_empty() and not ui.roster.get("carry", false) and not ui.roster.has("quest") and not ui.me().is_empty()


func refresh() -> void:
	var custom: Dictionary = ui.roster.get("custom", Custom.normal())
	var open: Array = Custom.starters(custom)
	visible = offers()
	if not visible:
		return
	if not ui.starter in open:  # the host has switched it off
		_choose(-1)
	if _shown != [open, custom]:
		_shown = [open.duplicate(), custom.duplicate(true)]
		_make(open)
	_mark()
	_tell()


func _make(open: Array) -> void:
	UiLook.clear(_grid)
	_tiles.clear()
	_over = -2
	_told = []
	var letters := UiLook.px(15)  # the same for all of them
	for i in [-1] + open:
		while letters > 11 and UiLook.HEAVY.get_string_size(_name(i), HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > TILE.x - 12:
			letters -= 1
	for i in [-1] + open:
		var b := UiLook.button(ui, "", func():
			_choose(i)
			chosen.emit(), "", false)
		b.custom_minimum_size = TILE
		b.mouse_entered.connect(_point.bind(i))
		b.focus_entered.connect(_point.bind(i))
		b.mouse_exited.connect(_leave.bind(i))
		b.focus_exited.connect(_leave.bind(i))
		var picture: Control
		if i >= 0:
			picture = UiArt.new(_card(i))
		else:
			picture = UiLook.label("?", 28, UiLook.INK, UiLook.HEADING)
			(picture as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			(picture as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(picture)
		picture.position = Vector2(8, 6)
		picture.size = Vector2(TILE.x - 16, 36)
		var l := UiLook.label(_name(i), 15, UiLook.INK, UiLook.HEAVY)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
		l.add_theme_font_size_override("font_size", letters)
		l.size = Vector2(TILE.x - 8, 0)
		l.position = Vector2(4, 51.0 - l.get_combined_minimum_size().y / 2.0)
		_tiles[i] = b
		_grid.add_child(b)
	_tell()
	if ui.lobby.visible:
		ui.pad.keep_near()


static func _card(i: int) -> int:
	return Cards.at(Cards.STARTERS[i])


static func _name(i: int) -> String:
	return Cards.LIST[_card(i)].name if i >= 0 else "Surprise me"


func _choose(i: int) -> void:
	if i == ui.starter:
		return
	ui.starter = i
	ui.save_settings()
	_mark()
	_tell()


func _mark() -> void:
	for i in _tiles:
		_tiles[i].theme_type_variation = "OnButton" if i == ui.starter else ""


func _point(i: int) -> void:
	_over = i
	_tell()


func _leave(i: int) -> void:
	if _over == i:
		_over = -2
		_tell()


## What it does, on a plain tank.
func _tell() -> void:
	var i: int = ui.starter if _over == -2 else _over
	if _told == [i, _over]:
		return
	_told = [i, _over]
	UiLook.clear(_words)
	if i < 0:
		_words.add_child(UiLook.wrapped(UiLook.label("One that nobody else has, and another one every match.", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY), WIDE))
		return
	_words.add_child(UiLook.wrapped(UiLook.label("%s: %s" % [_name(i), Cards.text(_card(i), true)], UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY), WIDE))
	if _over == -2:
		return
	var paper := PanelContainer.new()
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	paper.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, Vector2(8, 3), 10, 3))
	_words.add_child(paper)
	var sheet := GridContainer.new()
	sheet.columns = 2
	sheet.add_theme_constant_override("v_separation", 0)
	sheet.add_theme_constant_override("h_separation", 8)
	paper.add_child(sheet)
	for l in StatSheet.card(_card(i), [], [], ui.roster.get("custom", Custom.normal())):
		sheet.add_child(UiTrade.new(l[0], l[1], l[2], l[3], UiTrade.fit(l[1], l[2], l[3]), l[4]))
