class_name UiLetIn
extends UiSheet
## For a host whose friends can't get in: what to do about it, one step at a time, for what the router answered.

const WIDE := 700.0

var _now: Label
var _steps: VBoxContainer
var _typed: HBoxContainer
var _address: LineEdit
var _heard: Label
var _again: Button
var _shown := []           # what the steps were made from


func _ready() -> void:
	build("Let friends in")
	body.custom_minimum_size.x = WIDE
	_now = UiLook.wrapped(UiLook.label("", 20, UiLook.ON_PANEL, UiLook.HEAVY), WIDE)
	body.add_child(_now)
	_steps = VBoxContainer.new()
	_steps.add_theme_constant_override("separation", 9)
	body.add_child(_steps)
	_typed = HBoxContainer.new()
	body.add_child(_typed)
	_typed.add_child(UiLook.label("Your internet address", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY))
	_address = LineEdit.new()
	_address.max_length = 30
	_address.placeholder_text = "From your router's page"
	_address.custom_minimum_size.x = 310
	_address.text_changed.connect(_type)
	_typed.add_child(_address)
	_heard = UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL)
	_typed.add_child(_heard)
	_again = UiLook.button(ui, "Ask the router again", func(): ui.router_pressed.emit(), "", false)
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_child(_again)
	refresh()


func open() -> void:
	refresh()
	super()


func refresh() -> void:
	var info := ui.online
	var door: Net.Door = info.get("door", Net.Door.ASKING)
	_again.disabled = door == Net.Door.ASKING
	_again.visible = door != Net.Door.OPEN
	_typed.visible = door in [Net.Door.SHUT, Net.Door.OPEN] and not info.get("said", false)
	_now.text = UiLobby.reach(door, info).trim_suffix(" Press Help for what to do.")
	var lines := steps(door, info)
	if lines == _shown:
		return
	_shown = lines
	UiLook.clear(_steps)
	for i in lines.size():
		var row := HBoxContainer.new()
		_steps.add_child(row)
		var n := UiLook.label("%d." % (i + 1), UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
		n.custom_minimum_size.x = 24
		n.size_flags_vertical = SIZE_SHRINK_BEGIN
		row.add_child(n)
		row.add_child(UiLook.wrapped(UiLook.label(lines[i], UiLook.TEXT, UiLook.ON_PANEL), WIDE - 40))


## The easiest thing to try comes first.
static func steps(door: Net.Door, info: Dictionary) -> Array:
	var home: String = info.get("home", "")
	var port: int = info.get("port", Net.PORT)
	match door:
		Net.Door.ASKING:
			return []
		Net.Door.OPEN:
			return ([] if info.get("said", false) else ["Find your internet address (WAN or IPv4) on your router's page and type it below. Then press Copy in the lobby."]) + ["Press Copy and send your address again. It can change from one day to the next.",
				"Allow %s in Windows Firewall. Search for \"Allow an app\" in the Start menu, press Change settings, and tick both Private and Public next to %s." % [GameName.TEXT, GameName.TEXT],
				"Check that everyone has the same version of the game. Yours is %d.%d, at the bottom right of the title." % [Net.VERSION, Net.BUILD],
				"If it still doesn't work, let a friend host. Only the host's router has to let people in."]
		Net.Door.OFFLINE:
			return ["Check whether this computer can open a website. If it can't, restart the router and wait a few minutes.",
				"Then press the button below.",
				"Friends in your own home can already join. Your game shows up under \"Join a friend\"."]
		Net.Door.SHARED:
			return ["Let a friend host. Only the host's router has to let people in.",
				"If you have two routers, one behind the other, set the second one to \"bridge\" or \"access point\", then press the button below.",
				"If you have only one, your internet provider shares one address between homes. Some give you your own if you ask for a public IPv4 address.",
				"Friends in your own home can already join. Your game shows up under \"Join a friend\"."]
	var out := ["Let a friend host. Only the host's router has to let people in, and many do it by themselves.",
		"Or open your router's page in a browser. The address and password are often on a sticker on the router. Turn on UPnP, then press the button below.",
		"Or forward a port there: UDP port %d, to %s." % [port, "this computer, " + home if home else "this computer"]]
	if not info.get("said", false):
		out[2] += " Then type the internet address (WAN or IPv4) that the page shows, so Copy sends it to your friends."
	return out + ["Friends in your own home can already join. Your game shows up under \"Join a friend\"."]


func _type(text: String) -> void:
	var at := Net.parse(text)
	var good: bool = at.size() > 0 and not Net.is_private(at[0][0])
	_heard.text = "Copy now sends this one." if good else "" if text.length() < 7 else "That one only works at home." if at else ""
	ui.address_typed.emit(at[0][0] if good else "")
