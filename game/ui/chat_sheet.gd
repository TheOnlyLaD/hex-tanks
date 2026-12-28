class_name UiChatSheet
extends UiSheet
## "Quick chat", from the menu of an online game: how it works, and whom to mute. Only this player notices, and nobody is told.

var _on: Array[Button] = []
var _list: VBoxContainer
var _how: Label
var _key := 0


func _ready() -> void:
	build("Quick chat")
	body.custom_minimum_size.x = 560
	_how = UiLook.wrapped(UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL), 560)
	body.add_child(_how)
	var row := _row(UiLook.label("Messages from others", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY))
	for i in 2:
		_on.append(UiLook.button(ui, ["Off", "On"][i], ui.options.set_chat.bind(i == 1), "", false))
		row.add_child(_on[i])
	body.add_child(row)
	_list = VBoxContainer.new()
	body.add_child(_list)
	ui.options.changed.connect(refresh)


func _row(first: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_child(first)
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(gap)
	return row


func open() -> void:
	_key = 0
	super()
	refresh()


func refresh() -> void:
	var others: Array = ui.roster.get("players", []).filter(func(p): return p.c != ui.my_colour)
	var key := hash([others.map(func(p): return [p.name, p.c]), ui.muted, ui.options.chat, ui.key_names])
	if key == _key or not visible:
		return
	_key = key
	var k := ui.key_names
	_how.text = "Hold %s, flick towards a phrase and let go. %s are quick taunts, or faces for the cards that others picked. With teammates, %s marks a spot only they can see." % [k.talk, k.taunt, k.mark]
	pick_one(_on, int(ui.options.chat))
	UiLook.clear(_list)
	for p in others:
		var row := _row(UiLook.who(p.name, p.c, 20))
		var quiet := ui.muted.has(p.name)
		var b := UiLook.button(ui, "Unmute" if quiet else "Mute", func():
			ui.mute(p.name, not ui.muted.has(p.name))
			refresh(), "OnButton" if quiet else "", false)
		b.disabled = not ui.options.chat
		row.add_child(b)
		_list.add_child(row)
	ui.pad.keep_near()
