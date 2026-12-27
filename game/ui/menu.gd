class_name UiMenu
extends Control
## The title: name, host, join with a code, practise. title/stage.gd plays on the right, with the game's name in big letters.

var ui: Ui
var _name: LineEdit
var _code: UiCodeEntry
var _join: Button
var _address: LineEdit
var _swap: Button
var _tagline: Label
var _form: VBoxContainer
var _learn: Button
var _last_row: HBoxContainer
var _wait: VBoxContainer
var _wait_text: Label
var _note: PanelContainer
var _note_text: Label
var _keys: Label
var _title: Control        ## the name, for when title/stage.gd isn't there to show it
var _corner: HBoxContainer ## top right: put more buttons here
var _get: Button           ## only there when a newer version is out


func _ready() -> void:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 440
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	if UiLook.PAPERCRAFT:  # a taped-up sheet of card
		var sheet := PanelContainer.new()
		sheet.add_theme_stylebox_override("panel", UiLook.panel(Vector2(24, 18)))
		sheet.add_child(col)
		add_child(sheet)
		sheet.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
		sheet.grow_vertical = GROW_DIRECTION_BOTH
		sheet.offset_left = 48
		_title = UiTitle.new()
		col.add_child(_title)
	else:
		_fade()
		add_child(col)
		col.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
		col.offset_left = 72
		col.offset_right = 72 + 440
		var title := UiLook.shout(GameName.TEXT, UiLook.GIANT, UiLook.HOT)
		title.size_flags_horizontal = SIZE_FILL
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(title)
		_title = title
	_tagline = UiLook.wrapped(UiLook.label("Win a point and you make a rule for everyone. Lose and you bolt something awful onto your tank.", UiLook.TEXT, UiLook.ON_PANEL), 440)
	col.add_child(_tagline)

	_note = PanelContainer.new()
	_note.add_theme_stylebox_override("panel", UiLook.box(UiLook.KINDS.rule, 0, Vector2(12, 6)))
	_note_text = UiLook.wrapped(UiLook.label("", UiLook.TEXT, Color.WHITE, UiLook.HEAVY), 400)
	_note.add_child(_note_text)
	col.add_child(_note)

	_form = VBoxContainer.new()
	_form.add_theme_constant_override("separation", 14)
	col.add_child(_form)
	var row := _row("Your name")
	_name = LineEdit.new()
	_name.max_length = 12
	_name.placeholder_text = "Wizard"
	_name.text = ui.player_name
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.text_submitted.connect(func(_t): _code.grab_focus())
	row.add_child(_name)
	_learn = UiLook.button(ui, "", _learn_more)
	_form.add_child(_learn)
	var host := UiLook.button(ui, "Host a game", func(): ui.host_pressed.emit(_named()), "MainButton")
	_form.add_child(host)
	row = _row("Or join one")
	_code = UiCodeEntry.new()
	_code.text_changed.connect(func(_t): _check())
	_code.address_pasted.connect(func(t):
		_by_address(true)
		_address.text = t
		_address.caret_column = t.length()
		_check())
	_code.text_submitted.connect(func(_t): _try_join())
	row.add_child(_code)
	_address = LineEdit.new()
	_address.max_length = 64
	_address.placeholder_text = "203.0.113.25:24642"
	_address.size_flags_horizontal = SIZE_EXPAND_FILL
	_address.custom_minimum_size.y = UiCodeEntry.TILE.y
	_address.visible = false
	_address.text_changed.connect(func(_t): _check())
	_address.text_submitted.connect(func(_t): _try_join())
	row.add_child(_address)
	_join = UiLook.button(ui, "Join", _try_join)
	_join.disabled = true
	_join.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_join)
	_swap = UiLook.button(ui, "Join by address", func(): _by_address(not _address.visible), "SmallButton")
	_swap.size_flags_horizontal = SIZE_SHRINK_END
	_form.add_child(_swap)
	row = HBoxContainer.new()
	_form.add_child(row)
	var solo := UiLook.button(ui, "Practise with bots", func(): ui.alone_pressed.emit(_named()))
	solo.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(solo)
	row.add_child(UiLook.button(ui, "Quit", func(): ui.quit_pressed.emit()))
	_last_row = row
	show_learn()

	_wait = VBoxContainer.new()
	_wait_text = UiLook.label("", UiLook.HEAD, UiLook.ON_PANEL, UiLook.HEADING)
	_wait.add_child(_wait_text)
	var stop := UiLook.button(ui, "Back", func(): ui.cancel_pressed.emit())
	stop.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_wait.add_child(stop)
	col.add_child(_wait)

	_keys = UiLook.label("", UiLook.SMALL, UiLook.ON_PANEL)
	col.add_child(_keys)
	show_keys()
	_corner = HBoxContainer.new()
	add_child(_corner)
	_corner.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_corner.grow_horizontal = GROW_DIRECTION_BEGIN
	_corner.offset_right = -16
	_corner.offset_top = 14
	_get = UiLook.button(ui, "", func(): OS.shell_open(Newest.PAGE), "OnButton")
	_corner.add_child(_get)
	show_newer()
	_corner.add_child(UiLook.button(ui, "Achievements", func(): ui.trophies.open()))
	_corner.add_child(UiLook.button(ui, "Your tank", func(): ui.garage.open()))
	_corner.add_child(UiLook.button(ui, "Settings", func(): ui.settings.open()))
	set_busy("")
	set_message("")


## Darkens the left side so the words read over the arena.
func _fade() -> void:
	var g := Gradient.new()
	g.colors = [Color(UiLook.DEEP, 0.94), Color(UiLook.DEEP, 0.8), Color(UiLook.DEEP, 0.0)]
	g.offsets = [0.0, 0.36, 0.52]
	var gt := GradientTexture2D.new()
	gt.gradient = g
	var bg := TextureRect.new()
	bg.texture = gt
	bg.texture_repeat = TEXTURE_REPEAT_DISABLED
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	UiLook.fill(bg)


## The scene behind the menu shows the name, so the sheet needn't.
func hide_name() -> void:
	_title.visible = false


func _row(text: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	var l := UiLook.label(text, UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	l.custom_minimum_size.x = 104
	r.add_child(l)
	_form.add_child(r)
	return r


## The practice round: bright and near the top for someone new, a plain button in the last row once they know the game.
func show_learn() -> void:
	_learn.text = "How to play" if ui.learned else "New here? Learn in 30 seconds"
	_learn.theme_type_variation = "" if ui.learned else "OnButton"
	if ui.learned and _learn.get_parent() == _form:
		_learn.reparent(_last_row, false)
		_last_row.move_child(_learn, 1)


## Someone new goes straight into the practice round. Later it is one of the things on the "How to play" sheet.
func _learn_more() -> void:
	if ui.learned:
		ui.guide.open()
	else:
		ui.learn_pressed.emit(_named())


func show_keys() -> void:
	_keys.text = ui.controls_text()


func _named() -> String:
	ui.player_name = _name.text.strip_edges().left(12)
	if ui.player_name == "":
		ui.player_name = "Wizard"
	ui.save_settings()
	return ui.player_name


func _try_join() -> void:
	_check()
	if not _join.disabled and _form.visible:
		ui.join_pressed.emit(_named(), _address.text.strip_edges() if _address.visible else _code.text.to_lower())


func _check() -> void:
	_join.disabled = _address.text.strip_edges().length() < 7 if _address.visible else _code.text.length() < 4


## Swaps the four code boxes for one box that takes the host's address, and back.
func _by_address(on: bool) -> void:
	_address.visible = on
	_code.visible = not on
	_join.size_flags_horizontal = SIZE_FILL if on else SIZE_EXPAND_FILL
	_swap.text = "Join by code" if on else "Join by address"
	_check()
	(_address if on else _code).grab_focus()


## Everything typed here and shown here, to put back after another art style: name, code, address, waiting, message.
func typed() -> Array:
	return [_name.text, _code.text, _address.text, _address.visible, _wait_text.text if busy() else "", _note_text.text if _note.visible else ""]


func type(was: Array) -> void:
	_name.text = was[0]
	_code.text = was[1]
	_address.text = was[2]
	if was[3]:
		_by_address(true)
	set_busy(was[4])
	if was[4] == "":
		set_message(was[5])
	_check()


func set_busy(text: String) -> void:
	_form.visible = text == ""
	_wait.visible = text != ""
	_wait_text.text = text
	if text:
		set_message("")


## The button opens the download page in the browser.
func show_newer() -> void:
	_get.text = "Get version %s" % ui.newer
	_get.visible = ui.newer != ""


func busy() -> bool:
	return _wait.visible


func set_message(text: String) -> void:
	_note.visible = text != ""
	_tagline.visible = text == ""  # makes room
	_note_text.text = text
