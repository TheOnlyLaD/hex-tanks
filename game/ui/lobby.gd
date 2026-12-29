class_name UiLobby
extends Control
## Before a match: the address to share, who is here, and the host's options. Tanks drive around on the right meanwhile.

var ui: Ui
var _way_in: VBoxContainer
var _copy: Button
var _slots: VBoxContainer
var _host_part: VBoxContainer
var _targets := {}
var _goal: Label
var _time: Label           ## roughly how long the match takes
var _plan: Label           ## both in one line, for guests
var _starter: UiStarter     # which upgrade to start with, above that
var _side: VBoxContainer    # holds both
var _custom: PanelContainer   # what the host changed, on a sheet beside the lobby
var _changes: Label
var _called: Label
var _fun: Label
var _modes: Array[Button] = []
var _about: Label
var _mix: Button
var _cols: Array[VBoxContainer] = []
var _skill: Button
var _start: Button
var _wait: Label
var _worked := false       ## Friends could join when last drawn.
var _where: Label
var _show: Button
var _status: Label
var _help: Button
var _shown := false
var _key := 0
var _ready_button: Button   # for guests
var _asking := -1           ## Whom the host is about to remove: pressing the button once more does it.
var _asked := 0             # when, in ms


func _ready() -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 420
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	panel.offset_left = 40
	panel.grow_vertical = GROW_DIRECTION_BOTH
	UiLook.keep_inside(panel, panel, Vector2(0, 0.5))
	var col := VBoxContainer.new()
	panel.add_child(col)

	_way_in = VBoxContainer.new()
	_way_in.add_theme_constant_override("separation", 6)
	col.add_child(_way_in)
	var row := HBoxContainer.new()
	_way_in.add_child(row)
	row.add_child(UiLook.label("Your address", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY))
	_where = UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEADING)
	_where.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_where)
	_show = UiLook.button(ui, "Show", func():
		_shown = not _shown
		_draw_address(), "SmallButton", false)
	row.add_child(_show)
	_copy = UiLook.button(ui, "Copy invite", _copy_invite, "SmallButton", false)
	row.add_child(_copy)
	row = HBoxContainer.new()
	_way_in.add_child(row)
	_status = UiLook.wrapped(UiLook.label("", UiLook.SMALL, UiLook.ON_PANEL), 270)
	_status.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_status)
	_help = UiLook.button(ui, "Help", func(): ui.let_in.open(), "SmallButton", false)
	_help.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(_help)

	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	for i in Modes.LIST.size():
		var b := UiLook.button(ui, Modes.LIST[i].tab, func(): ui.mode_changed.emit(i), "", false)
		b.add_theme_font_size_override("font_size", UiLook.px(17))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		_modes.append(b)
		row.add_child(b)
	_about = UiLook.wrapped(UiLook.label("", UiLook.SMALL, UiLook.ON_PANEL), 360)
	col.add_child(_about)

	_slots = VBoxContainer.new()
	_slots.add_theme_constant_override("separation", 6)
	col.add_child(_slots)

	_host_part = VBoxContainer.new()
	col.add_child(_host_part)
	row = HBoxContainer.new()
	_host_part.add_child(row)
	_goal = UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	_time = UiLook.label("", UiLook.SMALL, UiLook.ON_PANEL)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -2)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(_goal)
	words.add_child(_time)
	row.add_child(words)
	for n in Stakes.LENGTHS.size():
		_targets[n] = UiLook.button(ui, Stakes.LENGTHS[n], func(): ui.length_changed.emit(n), "", false)
		_targets[n].add_theme_font_size_override("font_size", UiLook.px(17))
		row.add_child(_targets[n])
	row = HBoxContainer.new()
	_host_part.add_child(row)
	_skill = UiLook.button(ui, "", func(): ui.options.set_bots((ui.options.bots + 1) % Sim.SKILLS.size()), "", false)
	ui.options.changed.connect(_name_bots)
	_name_bots()
	_mix = UiLook.button(ui, "Mix teams", func(): ui.mix_pressed.emit(), "", false)
	for b in [_skill, _mix, UiLook.button(ui, "Match rules", func(): ui.match_rules.open(), "", false)]:
		b.add_theme_font_size_override("font_size", UiLook.px(17))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(b)
	_start = UiLook.button(ui, "Start", func(): ui.start_pressed.emit(), "MainButton", false)
	_start.size_flags_horizontal = SIZE_EXPAND_FILL
	_ready_button = UiLook.button(ui, "", ui.toggle_ready, "MainButton", false)
	_ready_button.size_flags_horizontal = SIZE_EXPAND_FILL
	_cols = [col, _way_in, _host_part]
	var links := ui.links()
	add_child(links)
	links.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	links.grow_horizontal = GROW_DIRECTION_BEGIN
	links.offset_right = -16
	links.offset_top = 14
	_plan = UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	col.add_child(_plan)
	_wait = UiLook.wrapped(UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL), 360)
	col.add_child(_wait)
	row = HBoxContainer.new()
	_side = VBoxContainer.new()
	_side.mouse_filter = MOUSE_FILTER_IGNORE
	_side.add_theme_constant_override("separation", 12)
	add_child(_side)
	_side.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	_side.offset_left = 496
	_side.offset_top = 84  # below the row at the top right
	_starter = UiStarter.new(ui)
	_side.add_child(_starter)
	_add_changes()
	var beside := func():  # the wider modes make the lobby wider
		_side.position.x = panel.position.x + panel.size.x * panel.scale.x + 16.0
		var room := size - _side.position - Vector2(10.0, 88.0)  # above the keys at the bottom right
		_side.scale = Vector2.ONE * clampf(minf(room.x / maxf(1.0, _side.size.x), room.y / maxf(1.0, _side.size.y)), 0.5, 1.0)
	panel.resized.connect(beside)
	_side.resized.connect(beside)
	col.add_child(row)
	row.add_child(UiLook.button(ui, "Back", func(): ui.leave_pressed.emit(), "", false))
	row.add_child(_start)
	row.add_child(_ready_button)


## Enter: the orange button.
func go_on() -> void:
	if _start.visible and not _start.disabled:
		ui.ui_sound.emit("click")
		ui.start_pressed.emit()
	elif _ready_button.visible:
		ui.toggle_ready()


## What the host changed from the normal rules, for everyone to see. Not there in a normal match.
func _add_changes() -> void:
	_custom = PanelContainer.new()
	_custom.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_side.add_child(_custom)
	var row := HBoxContainer.new()
	_custom.add_child(row)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	_called = UiLook.label("", UiLook.HEAD, UiLook.ON_PANEL, UiLook.HEADING)
	words.add_child(_called)
	_changes = UiLook.wrapped(UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY), 480)
	words.add_child(_changes)
	_fun = UiLook.label("Just for fun: achievements and statistics are off", UiLook.SMALL, UiLook.ON_PANEL)
	words.add_child(_fun)
	var look := UiLook.button(ui, "See all", func(): ui.match_rules.open(), "", false)
	look.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(look)


func _draw_address() -> void:
	_way_in.visible = ui.is_host and not ui.is_solo
	if not _way_in.visible:
		return
	var info := ui.online
	var door: Net.Door = info.get("door", Net.Door.ASKING)
	if door == Net.Door.OPEN and not _worked:
		ui.ui_sound.emit("code")
	_worked = door == Net.Door.OPEN
	var address: String = info.get("address", "")
	var asking := door == Net.Door.ASKING
	_show.disabled = address == "" or asking
	_copy.disabled = address == "" or asking
	_show.text = "Hide" if _shown else "Show"
	_where.text = "Finding it..." if asking else "None" if address == "" else address if _shown else "Hidden"
	_help.disabled = asking
	_help.theme_type_variation = "SmallButton" if door == Net.Door.OPEN or asking or info.get("proven", false) else "OnButton"
	_copy.theme_type_variation = "OnButton" if ui.friends().is_empty() and not _copy.disabled else "SmallButton"  # the first thing to do
	var trouble: String = info.get("trouble", "")  # someone tried and couldn't get in, which matters more
	_status.text = trouble if trouble else reach(door, info)
	_status.get_parent().visible = trouble != "" or ui.friends().is_empty()  # they know how by now
	_status.add_theme_font_size_override("font_size", UiLook.px(UiLook.TEXT if trouble else UiLook.SMALL))


## Who can get in, and what to do about it.
static func reach(door: Net.Door, info: Dictionary) -> String:
	if info.get("proven", false):
		return "Friends can join. Someone just did, over the internet."
	match door:
		Net.Door.ASKING:
			return "Asking your router to let friends in..."
		Net.Door.OPEN:
			return "Friends can join. Copy your address and send it to them privately." if info.get("outside", true) \
				else "Your router lets friends in, but didn't say what your internet address is. Press Help for what to do."
		Net.Door.SHARED:
			return "Your router has no internet address of its own, so only friends on your network or VPN can join. Press Help for what to do."
		Net.Door.OFFLINE:
			return "Your router says it has no internet. Only friends on your own network can join."
	return "Your router didn't open the port, so only friends on your network or VPN can join. Press Help for what to do."


## For a new game: hides the address again.
func reset() -> void:
	_shown = false
	_worked = false
	_key = 0
	_asking = -1


## A whole message, so a friend who gets it knows what to do. Their game picks the addresses out of it.
func _copy_invite() -> void:
	_copied(_copy, "Join my %s game! Copy this message, then press \"Join a friend\" and \"Paste address\" in the game (version %d). %s" % [GameName.TEXT, Net.VERSION, ui.online.get("invite", "")])


func _copied(b: Button, text: String) -> void:
	DisplayServer.clipboard_set(text)
	b.text = "Copied"
	await get_tree().create_timer(1.5).timeout
	b.text = "Copy invite"


func refresh() -> void:
	if Time.get_ticks_msec() - _asked > 4000:
		_asking = -1
	var friends := ui.friends()
	var missing := ui.missing()
	var key := hash([ui.roster, ui.is_host, ui.my_colour, ui.online, ui.snap.tanks.map(func(p): return p.ready), _asking, ui.pad.active])
	if key == _key:
		return
	_key = key
	_draw_address()
	UiLook.clear(_slots)
	var players: Array = ui.roster.players
	var teams := Modes.teams(ui.mode())
	if teams:
		for team in Modes.TEAMS.size():
			_slots.add_child(_team(team, players))
	else:
		for i in Sim.MAX_PLAYERS:
			_slots.add_child(_slot(players[i], i) if i < players.size() else _empty("Open seat", i == players.size()))
	var controls := ui.is_host or ui.is_solo
	var carry: bool = ui.roster.get("carry", false)  # the same match goes on, so there is nothing to choose
	for i in _modes.size():
		_modes[i].theme_type_variation = "OnButton" if i == ui.mode() else ""
		_modes[i].text = Modes.LIST[i].tab if controls else Modes.LIST[i].name
		_modes[i].visible = (controls and not carry) or i == ui.mode()
		_modes[i].disabled = not controls and i != ui.mode()
		_modes[i].mouse_filter = MOUSE_FILTER_STOP if controls else MOUSE_FILTER_IGNORE
	_about.text = _so_far(players) if carry else Modes.LIST[ui.mode()].text
	_mix.visible = teams and not carry
	_skill.visible = players.any(func(p): return p.bot) or players.size() < Modes.seats(ui.mode())
	_name_bots()
	for c in _cols:  # the team boxes need the room
		c.add_theme_constant_override("separation", 7 if teams else UiLook.GAP)
	_mix.disabled = players.size() < 2
	_host_part.visible = controls and not carry
	_start.visible = controls
	_wait.visible = not controls
	_ready_button.visible = not controls
	var set_to_go := ui.is_ready(ui.my_colour)
	_ready_button.text = ui.enter("Not ready after all" if set_to_go else "Ready")
	_ready_button.theme_type_variation = "" if set_to_go else "MainButton"
	if not set_to_go:
		_wait.text = "Pick an upgrade and try it out: nothing hurts in here. Then press Ready." if _starter.offers() else "Drive around, and press Ready when you want to start."
	else:
		_wait.text = "Waiting for %s." % Ui.names(missing) if missing else "Everyone is ready. %s starts the match." % (players[0].name if players else "The host")
	_start.disabled = players.size() < 2 and Modes.seats(ui.mode()) < 3  # bots fill the bigger modes
	_start.text = "Needs a friend or a bot" if _start.disabled else ui.enter("Carry on" if carry else "Start anyway" if missing else "Start")
	_goal.text = "First to %d %s" % [ui.roster.target, "points" if ui.need() > 1 else "wins"]
	_time.text = about(Stakes.minutes(ui.mode(), players.size(), ui.roster.target))
	_plan.text = "%s, %s" % [_goal.text, _time.text]
	_plan.visible = not controls and not carry
	var custom: Dictionary = ui.roster.get("custom", Custom.normal())
	_custom.visible = not Custom.is_normal(custom)
	var name := Presets.name_of(custom)
	_called.text = name if name else "Custom match"
	_changes.text = _sentence(Custom.changes(custom))
	_fun.visible = not ui.roster.get("counts", true)
	_starter.refresh()
	_side.reset_size()
	for n in _targets:
		_targets[n].theme_type_variation = "OnButton" if n == ui.roster.get("length", -1) else ""


## Roughly is all anybody knows: people take longer over cards and fights than others.
static func about(minutes: float) -> String:
	return "about %d minutes" % maxi(2, roundi(minutes))


## The score of a match that is about to go on.
func _so_far(players: Array) -> String:
	return "So far: %s. Friends get their tank back when they join with the same name. Until then, bots drive for them." % ", ".join(players.map(func(p): return "%s %d" % [p.name, p.wins]))


func _sentence(parts: PackedStringArray) -> String:
	var all := ", ".join(parts)
	return all.left(1).to_upper() + all.substr(1)


## The button says how good the bots are now. Pressing it goes on to the next level.
func _name_bots() -> void:
	_skill.text = "Bots: " + Sim.SKILLS[ui.options.bots].name


func _slot(p: Dictionary, place: int) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiLook.box(UiLook.player(p.c), 0, Vector2(12, 3), 10, 3))
	var row := HBoxContainer.new()
	box.add_child(row)
	if Style.MARKS:
		row.add_child(UiMark.new(p.c, 16.0))
	var n := UiLook.label(p.name, 21, UiLook.INK, UiLook.HEADING)
	n.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(n)
	var starter := _started_with(p)
	if starter >= 0:
		var picture := UiArt.new(starter)
		picture.custom_minimum_size = Vector2(34, 25)
		picture.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(picture)
	var what := []
	if p.c == ui.my_colour:
		what.append("you")
	if p.bot:
		what.append("away" if p.get("away", false) else ("bot" if Rivals.find(p.name) < 0 else "bot, " + Rivals.LIST[Rivals.find(p.name)].tag))  # away: a bot drives until they are back
	elif place == 0 and not ui.is_solo:
		what.append("host")
	elif not ui.is_solo and not ui.is_ready(p.c):
		what.append("not ready")
	if p.get("won", 0):
		what.append("%d win%s" % [p.won, "" if p.won == 1 else "s"])
	row.add_child(UiLook.label(", ".join(what), UiLook.SMALL, UiLook.INK, UiLook.HEAVY))
	if place > 0 and not p.bot and ui.is_ready(p.c):
		row.add_child(UiLook.tag("Ready", UiLook.GOOD, 15, Color.WHITE))
	if ui.is_host and not ui.is_solo and place > 0 and (not p.bot or (p.get("away", false) and not ui.roster.get("carry", false))):
		var b := UiLook.button(ui, "Sure?" if _asking == p.c else "Remove", _remove.bind(p.c), "SmallButton", false)
		b.add_theme_font_size_override("font_size", UiLook.px(14))
		row.add_child(b)
	elif p.bot and not p.get("away", false) and _may_seat():
		var b := UiLook.button(ui, "Remove", func(): ui.remove_bot_pressed.emit(p.c), "SmallButton", false)
		b.add_theme_font_size_override("font_size", UiLook.px(14))
		row.add_child(b)
	return box


## The upgrade somebody starts with, or -1 while that is a surprise. Before a match it is the only card anyone has.
func _started_with(p: Dictionary) -> int:
	if ui.roster.get("carry", false):
		return -1
	for c in p.get("cards", []):
		if Cards.LIST[c].id in Cards.STARTERS:
			return c
	return -1


## Can this player put bots in seats and take them out? Not in a match that goes on.
func _may_seat() -> bool:
	return (ui.is_host or ui.is_solo) and not ui.roster.get("carry", false)


func _remove(c: int) -> void:
	if _asking == c:
		_asking = -1
		ui.remove_player_pressed.emit(c)
	else:
		_asking = c
		_asked = Time.get_ticks_msec()


## A team's name with its two seats underneath.
func _team(team: int, players: Array) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiLook.box(UiLook.side(team), 0, Vector2(8, 3), 10, 3))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	box.add_child(col)
	col.add_child(UiLook.label(Modes.TEAMS[team].name, UiLook.TEXT, UiLook.INK, UiLook.HEADING))
	var free := 2
	for i in players.size():
		if Modes.side(ui.mode(), players[i].c) == team:
			col.add_child(_slot(players[i], i))
			free -= 1
	var next := range(Sim.MAX_PLAYERS).filter(func(c): return ui.player(c).is_empty())  # a bot gets the first colour that is free
	for i in free:
		col.add_child(_empty("Open seat, or a bot", i == 0 and next.size() > 0 and Modes.side(ui.mode(), next[0]) == team))
	return box


## `next`: the next bot sits here, so the button for it is here too.
func _empty(text: String, next: bool) -> Control:
	var box := PanelContainer.new()
	var s := UiLook.box(UiLook.PANEL_LOW, 0, Vector2(12, 3), 10, 3)
	box.add_theme_stylebox_override("panel", s)
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = UiLook.px(21) * 1.4  # as high as a seat that is taken
	box.add_child(row)
	var l := UiLook.label(text, UiLook.TEXT, Color(UiLook.PAPER, 0.85))
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(l)
	if next and _may_seat():
		var b := UiLook.button(ui, "Add bot", func(): ui.add_bot_pressed.emit(), "SmallButton", false)
		b.add_theme_font_size_override("font_size", UiLook.px(14))
		row.add_child(b)
	return box


## Is there no room for a hint below the sheets on the right?
func full() -> bool:
	return _side.position.y + _side.size.y * _side.scale.y > size.y - 150.0


## Where the free part of the screen begins, right of the lobby.
func edge() -> float:
	return get_child(0).get_global_rect().end.x
