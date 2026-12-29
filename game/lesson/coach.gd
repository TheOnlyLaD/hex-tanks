class_name LessonCoach
extends CanvasLayer
## Runs the practice round on top of the normal game: one short line, the keys to press next to your tank, and an arrow.
## main.gd makes one, uses its `sim`, and adds it. It removes itself when the game moves on to something else.

const PARTS := 6                ## Dots along the top.

var sim := LessonSim.new()
var game: Node                  ## main.gd
var ui: Ui
var _all := Control.new()
var _marks := Control.new()     # keys, arrow
var _line: Label
var _dots := Control.new()
var _end: PanelContainer
var _ring: MeshInstance3D
var _part := -1
var _said := ""
var _time := 0.0


func _init(main: Node, player_name: String) -> void:
	game = main
	ui = main.ui
	sim.begin(player_name)


func _ready() -> void:
	ui.options.restyled.connect(_restyle.call_deferred)
	_build()


## Another art style: starts its own drawings over, in the same part of the lesson.
func _restyle() -> void:
	for n in get_children():
		n.queue_free()
	_all = Control.new()
	_marks = Control.new()
	_dots = Control.new()
	_said = ""
	_build()
	if _part == LessonSim.Part.DONE:
		_finish()


func _build() -> void:
	ui.hints.off = true  # the coach explains it all in its own order
	layer = ui.layer  # added later, so it is on top of the card screen
	add_child(_all)
	_all.theme = UiLook.theme()
	_all.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiLook.fill(_all)
	_all.add_child(_marks)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiLook.fill(_marks)
	_marks.draw.connect(_draw_marks)

	var top := VBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 6)
	_all.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 12
	_line = UiLook.shout("", 30)
	top.add_child(_line)
	_dots.custom_minimum_size = Vector2(PARTS * 26, 20)
	_dots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	top.add_child(_dots)

	var skip := UiLook.button(ui, "Skip practice", func(): ui.set_learned(); ui.leave_pressed.emit(), "SmallButton", false)
	_all.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip.offset_right = -16
	skip.offset_top = 14
	skip.name = "Skip"

	var ground := Node3D.new()
	add_child(ground)
	_ring = Shapes.put(ground, Shapes.ring(1.75, 2.25), Shapes.paint(UiLook.HOT, 0.05, 0.6), Vector3.ZERO, Vector3.ZERO, false)
	_ring.visible = false


func _process(dt: float) -> void:
	if game.sim != sim:
		queue_free()
		return
	_time += dt
	_all.visible = not ui.pause.visible and not ui.guide.visible
	ui.hud._chips.visible = false  # no scores to follow yet
	if sim.part != _part:
		_part = sim.part
		if _part == LessonSim.Part.DONE:
			_finish()
		elif _part > 0:
			ui.ui_sound.emit("score")
	_say(_words())
	_ring.visible = sim.ring != Vector2.INF
	if _ring.visible:
		_ring.position = Shapes.at(sim.ring.x, sim.ring.y, 0.25)
		_ring.scale = Vector3.ONE * (1.0 + 0.08 * sin(_time * 6.0))
	_marks.queue_redraw()
	_dots.queue_redraw()


func _words() -> String:
	var praise := sim.rest >= 0.0
	match sim.part:
		LessonSim.Part.DRIVE:
			return "Nice driving!" if praise else "Drive onto the ring"
		LessonSim.Part.CAST:
			return "Fizzled!" if praise else ("Aim with the right stick and cast" if ui.pad.active else "Aim with the mouse and click to cast")
		LessonSim.Part.WARD:
			if praise:
				return "Right back at them!"
			return "Ward it, now!" if sim.frozen else "Here comes a shot. Ward it back!"
		LessonSim.Part.HOP:
			return "Boing!" if praise else "Drive at the wall and hop over it"
		LessonSim.Part.PICK:
			return "Bolting it on!" if praise else "Lose a point and you get an upgrade"
		LessonSim.Part.TRY:
			return "You're good at this!" if praise else "Try it out: %s" % Cards.LIST[sim.you.cards[-1]].name
	return ""


func _say(text: String) -> void:
	if text == _said:
		return
	_said = text
	_line.text = text
	_line.visible = text != ""
	UiLook.tint(_line, UiLook.HOT if sim.rest >= 0.0 or sim.frozen else Color.WHITE)
	_line.pivot_offset = _line.get_combined_minimum_size() / 2.0
	_line.scale = Vector2.ONE * 1.25
	create_tween().tween_property(_line, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _finish() -> void:
	ui.ui_sound.emit("award")
	ui.set_learned()
	_dots.visible = false
	_all.get_node("Skip").visible = false
	_end = PanelContainer.new()
	_end.add_to_group("pad_screen")
	_all.add_child(_end)
	_end.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_end.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_end.offset_top = 24
	var col := VBoxContainer.new()
	_end.add_child(col)
	col.add_child(UiLook.shout("You're ready!", UiLook.TITLE, UiLook.HOT))
	var l := UiLook.wrapped(UiLook.label("Two round wins make a point. Enough points win the match.\nWin a point: make a rule. Lose one: bolt on an upgrade.", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY), 580)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	var who := sim.you.name
	row.add_child(UiLook.button(ui, "Play with bots", func(): ui.practice_pressed.emit(who), "MainButton", false))
	row.add_child(UiLook.button(ui, "Solo adventure", func(): ui.leave_pressed.emit(); ui.quest_start.open(), "", false))
	row.add_child(UiLook.button(ui, "Host a game", func(): ui.host_pressed.emit(who), "", false))
	row.add_child(UiLook.button(ui, "Modes and fusions", func(): ui.guide.open(UiGuide.Tab.MODES), "", false))
	row.add_child(UiLook.button(ui, "Main menu", func(): ui.leave_pressed.emit(), "", false))


# --- drawing ---

func _draw_dots() -> void:
	for i in PARTS:
		var at := Vector2(13 + i * 26, 10)
		_dots.draw_circle(at, 9.0, UiLook.INK)
		_dots.draw_circle(at, 6.5, UiLook.HOT if i < sim.part else (UiLook.PAPER if i == sim.part else UiLook.PANEL_LOW))


func _spot(at: Vector2, height := 0.0) -> Vector2:
	return game.camera.unproject_position(Shapes.at(at.x, at.y, height))


func _draw_marks() -> void:
	if sim.rest >= 0.0 or sim.part == LessonSim.Part.PICK or sim.part == LessonSim.Part.DONE:
		return
	var beat := 0.5 + 0.5 * sin(_time * 6.0)
	if sim.ring != Vector2.INF:
		_arrow(_spot(sim.ring, 1.2) - Vector2(0, 14 + beat * 12))
	var me := _spot(sim.you.pos) + Vector2(0, 62)
	match sim.part:
		LessonSim.Part.DRIVE:
			if ui.pad.active:
				_key(me, "Left stick", false)
			else:
				_key(me, "W", Input.is_physical_key_pressed(KEY_W))
				for i in 3:
					_key(me + Vector2((i - 1) * 42, 42), "ASD"[i], Input.is_physical_key_pressed([KEY_A, KEY_S, KEY_D][i]))
		LessonSim.Part.CAST, LessonSim.Part.TRY:
			for d in sim.dummies:
				if d.alive:
					_arrow(_spot(d.pos, 3.8) - Vector2(0, 8 + beat * 12))
			if sim.part == LessonSim.Part.CAST:
				if ui.pad.active:
					_key(me, ui.pad.label("rt"), false)
				else:
					_mouse(me, beat > 0.5)
		LessonSim.Part.WARD:
			_key(me, ui.key_names.ward, false, 1.5 + 0.25 * beat if sim.frozen else 1.0)
		LessonSim.Part.HOP:
			_key(me, ui.key_names.hop, Input.is_physical_key_pressed(KEY_SHIFT), 1.0 + 0.15 * beat)


func _key(at: Vector2, text: String, down: bool, scale := 1.0) -> void:
	var size := int(UiLook.px(20) * scale)
	var wide := UiLook.HEADING.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var box := Vector2(maxf(38.0 * scale, wide + 24.0 * scale), 36.0 * scale)
	var hot := down or scale > 1.3
	at.x = clampf(at.x, box.x / 2.0 + 8.0, _marks.size.x - box.x / 2.0 - 8.0)
	at.y = clampf(at.y, 90.0, _marks.size.y - box.y / 2.0 - 8.0)
	var r := Rect2(at - box / 2.0 + Vector2(0, 3 if down else 0), box)
	_marks.draw_style_box(UiLook.box(UiLook.HOT if hot else UiLook.PAPER, 0 if down else 4, Vector2.ZERO, 10, 3), r)
	_marks.draw_string(UiLook.HEADING, Vector2(at.x - wide / 2.0, r.get_center().y + size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiLook.INK)


## A mouse with its left button lit.
func _mouse(at: Vector2, lit: bool) -> void:
	var r := Rect2(at - Vector2(19, 20), Vector2(38, 54))
	_marks.draw_style_box(UiLook.box(UiLook.PAPER, 2, Vector2.ZERO, 22, 3), r)
	_marks.draw_rect(Rect2(r.position + Vector2(9, 5), Vector2(9, 18)), UiLook.HOT if lit else UiLook.PAPER_LOW)
	_marks.draw_line(r.position + Vector2(19, 4), r.position + Vector2(19, 24), UiLook.INK, 2.0)
	_marks.draw_line(r.position + Vector2(4, 24), r.position + Vector2(34, 24), UiLook.INK, 2.0)


func _arrow(tip: Vector2) -> void:
	var shape := PackedVector2Array([Vector2(0, 0), Vector2(-20, -22), Vector2(-8, -22), Vector2(-8, -44), Vector2(8, -44), Vector2(8, -22), Vector2(20, -22)])
	for i in shape.size():
		shape[i] += tip
	_marks.draw_colored_polygon(shape, UiLook.HOT)
	shape.append(shape[0])
	_marks.draw_polyline(shape, UiLook.INK, 4.0, true)
