class_name UiMenu
extends Control
## The title: name, host, join with the host's address, practise. title/stage.gd plays on the right, with the game's name in big letters.

var ui: Ui
var _name: LineEdit
var _join: Button
var _address: LineEdit
var _tagline: Label
var _form: VBoxContainer
var _learn: Button
var _quest: Button         ## the solo adventure
var _back: Button          ## to an unfinished match
var _take_over: Button     ## a friend's unfinished match, hosted here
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
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiLook.panel(Vector2(24, 18)))
	sheet.add_child(col)
	add_child(sheet)
	sheet.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	sheet.grow_vertical = GROW_DIRECTION_BOTH
	sheet.offset_left = 40
	UiLook.keep_inside(sheet, sheet, Vector2(0, 0.5))
	_title = UiTitle.new()
	col.add_child(_title)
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
	_name.text_submitted.connect(func(_t): _address.grab_focus())
	row.add_child(_name)
	_back = UiLook.button(ui, "", func(): ui.back_pressed.emit(_named()), "OnButton")
	_back.size_flags_horizontal = SIZE_EXPAND_FILL
	_take_over = UiLook.button(ui, "", func(): _named(); ui.take_over_pressed.emit())
	row = HBoxContainer.new()
	row.add_child(_back)
	row.add_child(_take_over)
	_form.add_child(row)
	show_way_back()
	_learn = UiLook.button(ui, "", _learn_more)
	_form.add_child(_learn)
	var host := UiLook.button(ui, "Host a game", func(): ui.host_pressed.emit(_named()), "MainButton")
	_form.add_child(host)
	_quest = UiLook.button(ui, "", func(): ui.quest_start.open())
	_form.add_child(_quest)
	show_quest()
	row = _row("Or join one")
	_address = LineEdit.new()
	_address.max_length = 200  # room for a whole message
	_address.placeholder_text = "The host's address"
	_address.size_flags_horizontal = SIZE_EXPAND_FILL
	_address.text_changed.connect(func(_t): _check())
	_address.text_submitted.connect(func(_t): _try_join())
	row.add_child(_address)
	row = HBoxContainer.new()
	_form.add_child(row)
	row.add_child(UiLook.button(ui, "Paste address", _paste))
	_join = UiLook.button(ui, "Join", _try_join)
	_join.disabled = true
	for b in row.get_children() + [_join]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_join)
	row = HBoxContainer.new()
	_form.add_child(row)
	var solo := UiLook.button(ui, "Play with bots", func(): ui.alone_pressed.emit(_named()))
	solo.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(solo)
	row.add_child(UiLook.button(ui, "Quit", func(): ui.quit_pressed.emit()))
	_last_row = row
	show_learn()

	_wait = VBoxContainer.new()
	_wait_text = UiLook.wrapped(UiLook.label("", UiLook.HEAD, UiLook.ON_PANEL, UiLook.HEADING), 440)
	_wait.add_child(_wait_text)
	var stop := UiLook.button(ui, "Back", func(): ui.cancel_pressed.emit())
	stop.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_wait.add_child(stop)
	col.add_child(_wait)

	_keys = UiLook.label("", UiLook.SMALL, UiLook.ON_PANEL)
	col.add_child(_keys)
	show_keys()
	_corner = ui.links(true)
	add_child(_corner)
	_corner.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_corner.grow_horizontal = GROW_DIRECTION_BEGIN
	_corner.offset_right = -16
	_corner.offset_top = 14
	_get = UiLook.button(ui, "", func(): OS.shell_open(Newest.PAGE), "OnButton")
	_corner.add_child(_get)
	_corner.move_child(_get, 0)
	show_newer()
	set_busy("")
	set_message("")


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


## The adventure's button says so when there is a run to go on with.
func show_quest() -> void:
	var run := ui.quest_saved
	_quest.text = "Solo adventure" if run.is_empty() else "Solo adventure: you are in chapter %d" % (run.get("chapter", 0) + 1)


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
		ui.join_pressed.emit(_named(), _address.text.strip_edges())


func _check() -> void:
	_join.disabled = Net.parse(_address.text).is_empty()


## Takes the address out of whatever was copied, such as a friend's whole message.
func _paste() -> void:
	var found := Net.parse(DisplayServer.clipboard_get())
	if found.is_empty():
		set_message("There is no address to paste. Copy the one the host sent you first. It looks like 203.0.113.25:24642.")
		return
	set_message("")
	_address.text = " ".join(found.map(func(a): return "%s:%d" % a))
	_check()
	_join.grab_focus()


## Everything typed here and shown here, to put back after another art style: name, address, waiting, message.
func typed() -> Array:
	return [_name.text, _address.text, _wait_text.text if busy() else "", _note_text.text if _note.visible else ""]


func type(was: Array) -> void:
	_name.text = was[0]
	_address.text = was[1]
	set_busy(was[2])
	if was[2] == "":
		set_message(was[3])
	_check()


func set_busy(text: String) -> void:
	_form.visible = text == ""
	_wait.visible = text != ""
	_wait_text.text = text
	if text:
		set_message("")


func show_way_back() -> void:
	_back.text = ui.way_back
	_back.visible = ui.way_back != ""
	_take_over.text = ui.take_over
	_take_over.visible = ui.take_over != ""
	_back.get_parent().visible = _back.visible or _take_over.visible
	_make_room()


## The sheet has to fit the screen, large letters included.
func _make_room() -> void:
	_tagline.visible = not _note.visible and not _back.get_parent().visible
	if _keys:
		_keys.visible = not _back.get_parent().visible


## The button opens the download page in the browser.
func show_newer() -> void:
	_get.text = "Get version %s" % ui.newer
	_get.visible = ui.newer != ""


func busy() -> bool:
	return _wait.visible


func set_message(text: String) -> void:
	_note.visible = text != ""
	_make_room()
	_note_text.text = text
