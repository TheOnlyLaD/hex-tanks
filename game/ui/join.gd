class_name UiJoin
extends UiSheet
## "Join a friend": games that are open right now, friends from before, and a box for an address someone sent.

const WIDE := 640.0
const ROWS := 5            ## As many as fit with large text.

var _note: PanelContainer
var _note_text: Label
var _list: VBoxContainer
var _none: Label
var _address: LineEdit
var _join: Button


func _ready() -> void:
	build("Join a friend")
	body.custom_minimum_size.x = WIDE
	_note = PanelContainer.new()
	_note.add_theme_stylebox_override("panel", UiLook.box(UiLook.KINDS.rule, 0, Vector2(12, 6)))
	_note_text = UiLook.wrapped(UiLook.label("", UiLook.TEXT, Color.WHITE, UiLook.HEAVY), WIDE - 40)
	_note.add_child(_note_text)
	body.add_child(_note)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	body.add_child(_list)
	_none = UiLook.wrapped(UiLook.label("Friends you have joined before show up here, so you only need their address once. Games on your own network show up by themselves.", UiLook.TEXT, UiLook.ON_PANEL), WIDE)
	body.add_child(_none)
	body.add_child(UiLook.label("Did a friend send you an address?", 20, UiLook.ON_PANEL, UiLook.HEAVY))
	var row := HBoxContainer.new()
	body.add_child(row)
	_address = LineEdit.new()
	_address.max_length = 200  # room for a whole message
	_address.placeholder_text = "The host's address"
	_address.size_flags_horizontal = SIZE_EXPAND_FILL
	_address.text_changed.connect(func(_t): check())
	_address.text_submitted.connect(func(_t): _try_join())
	row.add_child(_address)
	row.add_child(UiLook.button(ui, "Paste address", _paste, "", false))
	_join = UiLook.button(ui, "Join", _try_join, "MainButton", false)
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_child(_join)
	check()
	tell("")
	refresh()


func open() -> void:
	tell("")
	refresh()
	super()


## Why the last try didn't work, or "".
func tell(text: String) -> void:
	_note.visible = text != ""
	_note_text.text = text
	if text:
		ui.ui_sound.emit("error")


func check() -> void:
	_join.disabled = Net.parse(_address.text).is_empty()


## The rows: open games first, then friends from before, the newest first.
func refresh() -> void:
	var held := get_viewport().gui_get_focus_owner()
	var row := held.get_index() if held and _list.is_ancestor_of(held) else -1
	var line := held.get_parent().get_parent().get_index() if row >= 0 else 0
	UiLook.clear(_list)
	var rows := entries()
	_none.visible = rows.is_empty()
	for e in rows:
		_list.add_child(_row(e))
	if row >= 0:  # a controller is on this list, and stays about where it was
		var on := _list.get_child(mini(line, rows.size() - 1)).get_child(0) if rows else null
		ui.pad._take(on.get_child(mini(row, on.get_child_count() - 1)) if on else _address)


## Each is {name, room, text, open, friend}.
func entries() -> Array:
	var out := []
	var shown := []
	for f in Hosts.all():
		var g: Dictionary = ui.nearby.find(f.name, f.room) if ui.nearby else {}
		if g and shown.has(g):
			continue
		if g:
			shown.append(g)
			out.append({"name": f.name, "room": Hosts.write(g.at), "text": _about(g), "open": true, "friend": f.room})
		else:
			out.append({"name": f.name, "room": f.room, "text": "Last played " + Hosts.when(f.at), "open": false, "friend": f.room})
	if ui.nearby:
		for g in ui.nearby.games.values():
			if g.name and not shown.has(g):
				out.append({"name": g.name, "room": Hosts.write(g.at), "text": _about(g), "open": true, "friend": ""})
	var open_now := out.filter(func(e): return e.open)
	return (open_now + out.filter(func(e): return not e.open)).slice(0, ROWS)


func _about(g: Dictionary) -> String:
	if g.version != Net.VERSION:
		return "Open now, but %s version of the game (%d)" % ["an older" if g.version < Net.VERSION else "a newer", g.version]
	if g.full:
		return "Open now, but full"
	return "Open now, on your network. %d of %d players" % [g.players, g.seats] if g.name else "Open now"


func _row(e: Dictionary) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER if e.open else UiLook.PAPER_LOW, 0, Vector2(12, 4), 10, 3))
	var row := HBoxContainer.new()
	box.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -2)
	row.add_child(words)
	words.add_child(UiLook.label(e.name, 21, UiLook.INK, UiLook.HEADING))
	words.add_child(UiLook.label(e.text, UiLook.SMALL, UiLook.INK, UiLook.HEAVY if e.open else UiLook.BODY))
	if e.friend:
		var b := UiLook.button(ui, "Forget", _forget.bind(e.friend), "SmallButton", false)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(b)
	var go := UiLook.button(ui, "Join", _go.bind(e.room), "OnButton" if e.open else "", false)
	go.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(go)
	return box


func _forget(room: String) -> void:
	Hosts.forget(room)
	if ui.nearby:
		ui.nearby.refresh()
	ui.show_nearby.call_deferred()  # after the button that asked for it is done


func _go(room: String) -> void:
	close()
	ui.join_pressed.emit(ui.menu._named(), room)


func _try_join() -> void:
	check()
	if not _join.disabled:
		_go(_address.text.strip_edges())


## Takes the address out of whatever was copied, such as a friend's whole message.
func _paste() -> void:
	var found := Net.parse(DisplayServer.clipboard_get())
	if found.is_empty():
		tell("There is no address to paste. Copy the message the host sent you first. The address in it looks like 203.0.113.25:24642.")
		return
	tell("")
	_address.text = Hosts.write(found)
	check()
