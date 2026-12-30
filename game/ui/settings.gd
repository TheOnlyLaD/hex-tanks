class_name UiSettings
extends UiSheet
## The settings sheet, from the title and from the menu during a game. scripts/options.gd remembers and applies everything.

const TABS := ["General", "Accessibility"]
const AMOUNTS := [0.0, 0.5, 1.0]   ## what the three buttons for shake and flashes mean

var _tab := 0
var _tabs: Array[Button] = []
var _pages: Array[VBoxContainer] = []
var _music: UiSlider
var _sound: UiSlider
var _window: Array[Button] = []
var _levels: Array[Button] = []
var _themes: Array[Button] = []
var _camera: Array[Button] = []
var _shake: Array[Button] = []
var _bots: Array[Button] = []
var _colours: Array[Button] = []
var _marks: Array[Button] = []
var _text: Array[Button] = []
var _jolt: Array[Button] = []
var _aim: Array[Button] = []
var _flashes: Array[Button] = []
var _about: Label
var _keys: Label


func _ready() -> void:
	build("Settings")
	var hold := MarginContainer.new()
	body.add_child(hold)
	for i in TABS.size():
		_tabs.append(tab(TABS[i], turn_to.bind(i)))
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 7 if i == 0 else 10)  # so everything fits
		hold.add_child(page)
		_pages.append(page)
	var o := ui.options
	_music = UiSlider.new(o.music)
	_music.moved.connect(o.set_music)
	_row("Music", [_music])
	_sound = UiSlider.new(o.sound)
	_sound.moved.connect(func(to):
		o.set_sound(to)
		ui.ui_sound.emit("click"))  # so you can hear how loud it is
	_row("Sound effects", [_sound])
	for i in 2:
		_window.append(UiLook.button(ui, ["Window", "Fullscreen"][i], o.set_fullscreen.bind(i == 1), "", false))
	_row("Screen", _window)
	for i in Options.LEVELS.size():
		_levels.append(UiLook.button(ui, Options.LEVELS[i].name, o.set_graphics.bind(i), "", false))
	_row("Graphics", _levels)
	_about = UiLook.label("", UiLook.SMALL, UiLook.ON_PANEL)
	_row("", [_about])
	for id in Style.OFFERED:
		_themes.append(UiLook.button(ui, Style.ALL[id].name, o.set_theme.bind(id), "", false))
	_row("Theme", _themes)
	for i in 2:
		_camera.append(UiLook.button(ui, ["Whole arena", "Follow the fight"][i], o.set_close_up.bind(i == 1), "", false))
	_row("Camera", _camera)
	_shake = _choice(["Off", "On"], func(i): o.set_shake(i == 1))
	_row("Controller shake", _shake)
	for i in Sim.SKILLS.size():
		_bots.append(UiLook.button(ui, Sim.SKILLS[i].name, o.set_bots.bind(i), "", false))
	_row("Bots", _bots)
	_access()
	for page in _pages:  # both pages are the same size, so the sheet doesn't jump
		hold.custom_minimum_size = hold.custom_minimum_size.max(page.get_combined_minimum_size())
	turn_to(0)
	_keys = UiLook.label("", UiLook.SMALL, UiLook.ON_PANEL)
	foot.add_child(_keys)
	o.changed.connect(refresh)
	refresh()


## The second page: everything that makes the game easier to see.
func _access() -> void:
	var o := ui.options
	_colours = _choice(["Theme colors", "Colorblind friendly"], func(i): o.set_clear_colours(i == 1))
	_row("Player colors", _colours, 1)
	_marks = _choice(["Off", "On"], func(i): o.set_marks(i == 1))
	_row("Player shapes", _marks, 1)
	_row("", range(4).map(func(c): return UiLook.who(["You", "Gandolf", "Hexy", "Mort"][c], c)), 1)  # how it looks now
	_text = _choice(["Normal", "Large"], func(i): o.set_big_text(i == 1))
	_row("Text", _text, 1)
	_aim = _choice(["Off", "On"], func(i): o.set_aim_line(i == 1))
	_row("Aim line", _aim, 1)
	_jolt = _choice(["Off", "Less", "Full"], func(i): o.set_jolt(AMOUNTS[i]))
	_row("Screen shake", _jolt, 1)
	_flashes = _choice(["Off", "Softer", "Full"], func(i): o.set_flashes(AMOUNTS[i]))
	_row("Flashes", _flashes, 1)
	_row("", [UiLook.wrapped(UiLook.label("Off and Softer also slow down blinking warnings. Only you see these changes.", UiLook.SMALL, UiLook.ON_PANEL), 420)], 1)


func turn_to(page: int) -> void:
	_tab = page
	pick_one(_tabs, page)
	for i in _pages.size():
		_pages[i].visible = i == page


## The highlight of a controller starts on the page, not on the tabs.
func first() -> Control:
	return _music if _tab == 0 else _colours[0]


func _choice(names: Array, press: Callable) -> Array[Button]:
	var out: Array[Button] = []
	for i in names.size():
		out.append(UiLook.button(ui, names[i], press.bind(i), "", false))
	return out


func _row(text: String, controls: Array, page := 0) -> void:
	var r := HBoxContainer.new()
	var l := UiLook.label(text, UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	l.custom_minimum_size.x = 150
	r.add_child(l)
	for c: Control in controls:
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		r.add_child(c)
	_pages[page].add_child(r)


func refresh() -> void:
	var o := ui.options
	_music.show_amount(o.music)
	_sound.show_amount(o.sound)
	for pair in [[_window, int(o.fullscreen)], [_levels, o.graphics], [_themes, Style.OFFERED.find(Style.ACTIVE)], [_camera, int(o.close_up)], [_bots, o.bots], [_shake, int(o.shake)],
			[_colours, int(Style.CLEAR)], [_marks, int(Style.MARKS)], [_text, int(o.big_text)], [_aim, int(o.aim_line)], [_jolt, roundi(o.jolt * 2.0)], [_flashes, roundi(o.flashes * 2.0)]]:
		pick_one(pair[0], pair[1])
	_about.text = Options.LEVELS[o.graphics].text
	_keys.text = ui.controls_text()


func open() -> void:
	turn_to(0)
	refresh()
	super()
