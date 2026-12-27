class_name UiGarage
extends Control
## "Your tank": choose a hat, paint, face and wand tip, with the tank turning beside them. Opened from the title and the lobby.
## Looks only. The colour isn't a choice, because it is how everyone tells the tanks apart.

const SPIN := 0.7          ## How fast the tank turns, in radians a second.

var ui: Ui
var _names: Array[Label] = []
var _view: SubViewport
var _tank: TankView
var _note: Label
var _time := 0.0
var _turn := 0.6
var _shown: Array[int] = []   # what the tank here wears. Something still locked can be tried on, but isn't worn in the game.


func _ready() -> void:
	add_child(UiLook.shade(0.6))
	var mid := CenterContainer.new()
	add_child(mid)
	UiLook.fill(mid)
	var panel := PanelContainer.new()
	mid.add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	col.add_child(UiLook.shout("Your tank", UiLook.TITLE, UiLook.HOT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	col.add_child(row)
	row.add_child(_stage())

	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	for part in Looks.PARTS.size():
		side.add_child(_choice(part))
	var both := HBoxContainer.new()
	side.add_child(both)
	for b: Button in [UiLook.button(ui, "Surprise me", _surprise, "", false), UiLook.button(ui, "Plain", func(): _wear(Looks.PLAIN), "", false)]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		both.add_child(b)
	_note = UiLook.wrapped(UiLook.label("", UiLook.SMALL, UiLook.ON_PANEL), 380)
	side.add_child(_note)
	side.add_child(UiLook.button(ui, "Done", close, "MainButton", false))


## The tank on a little stage of its own, with its own light.
func _stage() -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, Vector2(2, 2)))
	var box := SubViewportContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(box)
	_view = SubViewport.new()
	_view.size = Vector2i(400, 400)
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	box.add_child(_view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = UiLook.PANEL_LOW
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("fff1dc")
	world.environment.ambient_light_energy = 0.55
	_view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	_view.add_child(sun)
	var floor_at := Node3D.new()
	_view.add_child(floor_at)
	Shapes.put(floor_at, Shapes.rod(2.5, 2.5, 0.2, 24), Shapes.card(UiLook.PANEL, 0.05, 0.0, true) if UiLook.PAPERCRAFT else Shapes.paint(UiLook.PANEL), Vector3(0, -0.1, 0))
	var camera := Camera3D.new()
	camera.fov = 30.0
	_view.add_child(camera)
	camera.look_at_from_position(Vector3(0, 4.6, 8.4), Vector3(0, 1.6, 0))
	return frame


func _choice(part: int) -> Control:
	var row := HBoxContainer.new()
	var l := UiLook.label(Looks.PARTS[part], UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	l.custom_minimum_size.x = 60
	row.add_child(l)
	row.add_child(UiLook.button(ui, "<", _step.bind(part, -1), "", false))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, Vector2(6, 4)))
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	var n := UiLook.label("", 20, UiLook.INK, UiLook.HEADING)
	n.custom_minimum_size.x = 190
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(n)
	_names.append(n)
	row.add_child(card)
	row.add_child(UiLook.button(ui, ">", _step.bind(part, 1), "", false))
	return row


func _step(part: int, by: int) -> void:
	var look := _shown.duplicate()
	look[part] = posmod(look[part] + by, Looks.LISTS[part].size())
	_wear(look)
	ui.ui_sound.emit(["wear_hat", "wear_paint", "wear_face", "wear_wand"][part])
	if part == Looks.Part.FACE:
		_turn = PI / 2  # show the face


func _surprise() -> void:
	var look := ui.look
	while look == ui.look:
		look = Looks.surprise(RandomNumberGenerator.new(), ui.record.done)
	_wear(look)
	ui.ui_sound.emit("wear_all")


func _wear(look: Array[int]) -> void:
	_shown = look.duplicate()
	var worn := ui.look.duplicate()
	for part in look.size():
		if Looks.open(part, look[part], ui.record.done):
			worn[part] = look[part]
	ui.look = worn
	_show()


func _show() -> void:
	var locked := PackedStringArray()
	for part in _names.size():
		var l := Looks.entry(_shown, part)
		var open := Looks.open(part, _shown[part], ui.record.done)
		_names[part].text = l.name
		_names[part].add_theme_color_override("font_color", UiLook.INK if open else UiLook.BAD)
		if not open:
			var feat := Feats.LIST[Feats.at(l.earn)]
			locked.append("%s is locked. %s%s" % [l.name, feat.text, UiTrophies.so_far(ui.record, feat, " You have %d of %d.")])
	if _tank:
		_tank.queue_free()
	_tank = TankView.new(maxi(0, ui.my_colour), [], _shown)
	_view.add_child(_tank)
	_pose(0.0)
	_note.add_theme_color_override("font_color", UiLook.BAD if locked else UiLook.ON_PANEL)
	_note.text = "\n".join(locked) if locked else "Just for show: it changes nothing about how your tank plays. " + ("The game gives you a colour when you join." if ui.in_menu else "Your colour comes from your seat in the game.")


func _pose(dt: float) -> void:
	_time += dt
	_turn += dt * SPIN
	_tank.pose({"x": Sim.W / 2.0, "y": Sim.H / 2.0, "h": _turn, "q": _turn, "air": 0.0, "ward": false, "ice": false, "slow": false}, 20.0, dt, _time)


func _process(dt: float) -> void:
	if _tank:
		if _tank.colour != ui.my_colour and ui.my_colour >= 0:
			_show()  # the host mixed the teams
		_pose(dt)


func open() -> void:
	_turn = 0.9
	visible = true
	_shown = ui.look.duplicate()
	_show()


func close() -> void:
	if not visible:
		return
	visible = false
	if _tank:
		_tank.queue_free()
		_tank = null
	ui.save_settings()
