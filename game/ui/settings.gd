class_name UiSettings
extends Control
## The settings sheet, from the title and from the menu during a game. scripts/options.gd remembers and applies everything.

var ui: Ui
var _music: UiSlider
var _sound: UiSlider
var _window: Array[Button] = []
var _levels: Array[Button] = []
var _themes: Array[Button] = []
var _camera: Array[Button] = []
var _shake: Array[Button] = []
var _bots: Array[Button] = []
var _about: Label
var _keys: Label
var _rows: VBoxContainer


func _ready() -> void:
	add_child(UiLook.shade(0.6))
	var mid := CenterContainer.new()
	add_child(mid)
	UiLook.fill(mid)
	var panel := PanelContainer.new()
	mid.add_child(panel)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	_rows.add_theme_constant_override("separation", 7)  # so everything fits
	panel.add_child(_rows)
	_rows.add_child(UiLook.shout("Settings", UiLook.TITLE, UiLook.HOT))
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
	_shake = [UiLook.button(ui, "Screen", func(): o.set_jolt(not o.jolt), "", false), UiLook.button(ui, "Controller", func(): o.set_shake(not o.shake), "", false)]
	_row("Shake", _shake)  # each turns on and off by itself
	for i in Sim.SKILLS.size():
		_bots.append(UiLook.button(ui, Sim.SKILLS[i].name, o.set_bots.bind(i), "", false))
	_row("Bots", _bots)
	_keys = UiLook.label("", UiLook.SMALL, UiLook.ON_PANEL)
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows.add_child(_keys)
	_rows.add_child(UiLook.button(ui, "Done", close, "MainButton", false))
	o.changed.connect(refresh)
	refresh()


func _row(text: String, controls: Array) -> void:
	var r := HBoxContainer.new()
	var l := UiLook.label(text, UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	l.custom_minimum_size.x = 150
	r.add_child(l)
	for c: Control in controls:
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		r.add_child(c)
	_rows.add_child(r)


func refresh() -> void:
	var o := ui.options
	_music.show_amount(o.music)
	_sound.show_amount(o.sound)
	for pair in [[_window, int(o.fullscreen)], [_levels, o.graphics], [_themes, Style.OFFERED.find(Style.ACTIVE)], [_camera, int(o.close_up)], [_bots, o.bots]]:
		for i in pair[0].size():
			pair[0][i].theme_type_variation = "OnButton" if i == pair[1] else ""
	for i in 2:
		_shake[i].theme_type_variation = "OnButton" if [o.jolt, o.shake][i] else ""
	_about.text = Options.LEVELS[o.graphics].text
	_keys.text = ui.controls_text()


func open() -> void:
	refresh()
	visible = true


func close() -> void:
	visible = false
