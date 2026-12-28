class_name UiPad
extends Node
## Controllers. Notices whether the player is using one, moves a highlight around whichever screen is open, and knows what
## the buttons are called. Driving, aiming and casting are read in scripts/main.gd.
##
## Most buttons can't take keyboard focus, or Space (Ward) would press them. Here they only get it while a controller is in
## use, and lose it as soon as the mouse or keyboard is touched.

signal changed             ## picked up or put down, or a different kind of controller

const REPEAT := [0.4, 0.12]    ## Seconds before a held direction repeats, and between repeats.
const GUARD := 0.6             ## Seconds before A counts on a screen that opens by itself, so a hop never presses a button.
const NAMES := {
	"xbox": {"a": "A", "b": "B", "x": "X", "y": "Y", "lb": "LB", "rt": "RT", "lt": "LT", "start": "Start", "back": "View"},
	"playstation": {"a": "Cross", "b": "Circle", "x": "Square", "y": "Triangle", "lb": "L1", "rt": "R2", "lt": "L2", "start": "Options", "back": "Create"},
	"nintendo": {"a": "B", "b": "A", "x": "Y", "y": "X", "lb": "L", "rt": "ZR", "lt": "ZL", "start": "+", "back": "-"},  # by place: Godot's A is the lowest button
}

var ui: Ui
var active := false
var device := 0
var kind := "xbox"
var _screen: Control       # the one the highlight is on
var _age := 0.0            # how long it has been open
var _lent := {}            # instance id of a control -> the focus mode it had. Not the control: a loop over freed keys never ends
var _last := Vector2.INF   # where the highlight was
var _dir := Vector2i.ZERO
var _again := 0.0
var _keep := false         # the same screen was only made again
var _rest := false         # ignore a direction that was already held when the screen opened


func _ready() -> void:
	for a in InputMap.get_actions():  # Godot would move the highlight as well
		if a.begins_with("ui_"):
			for e in InputMap.action_get_events(a):
				if e is InputEventJoypadButton or e is InputEventJoypadMotion:
					InputMap.action_erase_event(a, e)
	Input.joy_connection_changed.connect(func(id, on):
		if not on and id == device:
			_use(false))


func label(what: String) -> String:
	return NAMES[kind][what]


## Shakes the controller, if one is in use and the player wants that.
func shake(weak: float, strong: float, seconds: float) -> void:
	if active and ui.options.shake:
		Input.start_joy_vibration(device, weak, strong, seconds)


func _use(on: bool, id := device) -> void:
	var name := Input.get_joy_name(id).to_lower()
	var now := "xbox"
	if ["ps3", "ps4", "ps5", "playstation", "dualsense", "dualshock", "sony"].any(func(w): return w in name):
		now = "playstation"
	elif ["nintendo", "switch", "joy-con"].any(func(w): return w in name):
		now = "nintendo"
	if on == active and id == device and now == kind:
		return
	active = on
	device = id
	kind = now
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE
	if not on:
		_leave()
	changed.emit()


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton:
		if e.pressed:
			_use(true, e.device)
			if _pressed(e.button_index):
				get_viewport().set_input_as_handled()
	elif e is InputEventJoypadMotion:
		if absf(e.axis_value) > 0.5:
			_use(true, e.device)
	elif active and ((e is InputEventMouseMotion and e.relative.length() > 3.0) or ((e is InputEventKey or e is InputEventMouseButton) and e.is_pressed())):
		_use(false)


## Returns whether a screen used the button. If not, it is for the tank.
func _pressed(b: JoyButton) -> bool:
	_look()
	if b == JOY_BUTTON_START:
		if ui.keys.visible:
			ui.keys.close()
		elif ui.sheet():
			ui.sheet().close()
		elif not ui.in_menu:
			ui.pause.toggle()
		_look()
		return true
	if not _screen:
		return false
	if _screen == ui.corner and b in UiDraft.PAD:  # faces for the cards on the table
		ui.draft.pressed(b)
		return true
	var at := _focus()
	match b:
		JOY_BUTTON_A:
			if not at:
				return _screen != ui.lobby
			if _age >= GUARD or not (_screen in [ui.awards, ui.quest, ui.corner] or _screen.is_in_group("pad_screen")):
				_push(at)
		JOY_BUTTON_B:
			if ui.keys.visible:
				ui.keys.close()
			elif ui.sheet():
				ui.sheet().close()
			elif ui.pause.visible:
				ui.pause.close()
			elif ui.in_menu and ui.menu.busy():
				ui.cancel_pressed.emit()
			elif _screen == ui.lobby:
				if not at:
					return false
				_leave()
		JOY_BUTTON_X:
			if ui.keys.visible:
				ui.keys.erase()
	_look()
	return true


func _push(at: Control) -> void:
	if at is LineEdit:
		ui.keys.open(at)
	elif at is BaseButton:
		at.pressed.emit()


## The screen that has the controller, or nothing while driving.
func screen() -> Control:
	for s: Control in [ui.keys, ui.sheet(), ui.pause, ui.menu, ui.lobby]:
		if s and s.visible:
			return s
	if ui.quest.visible:
		return ui.quest
	if ui.hold.visible:
		return ui.hold
	if ui.draft.choosing():
		return ui.draft
	if ui.ready_button.visible and ui.corner.visible:
		return ui.corner
	if ui.awards.visible:
		return ui.awards
	for s in get_tree().get_nodes_in_group("pad_screen"):  # sheets from outside ui/
		if s.is_visible_in_tree():
			return s
	return null


func _process(dt: float) -> void:
	if not active:
		return
	_age += dt
	_look()
	var want := _held()
	if want == Vector2i.ZERO:
		_rest = false
	if _rest or not _screen:
		want = Vector2i.ZERO
	if want != _dir:
		_dir = want
		_again = REPEAT[0]
		if want:
			_move(want)
	elif want:
		_again -= dt
		if _again <= 0.0:
			_again = REPEAT[1]
			_move(want)


func _held() -> Vector2i:
	var v := Vector2i(int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT)),
		int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP)))
	if v == Vector2i.ZERO and _screen != ui.lobby:  # the stick drives in the lobby
		var s := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if s.length() > (0.6 if _dir == Vector2i.ZERO else 0.4):
			v = Vector2i(int(signf(s.x)), 0) if absf(s.x) > absf(s.y) else Vector2i(0, int(signf(s.y)))
	if v.x and v.y:
		v.x = 0
	return v


## Follows the screens as they open and close, and keeps the highlight on something that can be pressed.
func _look() -> void:
	var now := screen()
	if now != _screen:
		var place := _last
		_leave()
		if _keep:
			_last = place
			_keep = false
		if _screen == ui.keys:
			_last = ui.keys.box.get_global_rect().get_center()  # back to the box that was filled in
		_screen = now
		_age = 0.0
		_rest = true
	if not now or not active or now == ui.lobby:  # in the lobby A hops until the D-pad picks a button
		if now == ui.lobby and _last != Vector2.INF and not _focus():
			_take(_nearest(_last))
		return
	if not _focus():
		_take(_first() if _last == Vector2.INF else _nearest(_last))


## Every screen was made again, for another theme for example: the highlight stays where it was.
func keep_place() -> void:
	_keep = active


## A list on this screen was made again: the highlight goes to whatever is there now.
func keep_near() -> void:
	if active and _last != Vector2.INF and not _focus():
		_take.call_deferred(_nearest(_last))


## The highlighted control, if it is on this screen and still works.
func _focus() -> Control:
	var at := get_viewport().gui_get_focus_owner()
	return at if at and at in _choices() else null


func _choices() -> Array[Control]:
	var out: Array[Control] = []
	if _screen == ui.corner:
		if not ui.ready_button.disabled:
			out.append(ui.ready_button)
		return out
	if _screen:
		for c: Control in _screen.find_children("*", "Control", true, false):
			if (c is LineEdit or c is UiSlider or (c is BaseButton and not c.disabled)) and c.is_visible_in_tree() and not c.is_queued_for_deletion() and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				out.append(c)
	return out


func _first() -> Control:
	var all := _choices()
	if _screen == ui.menu and not ui.learned and ui.menu._learn in all:
		return ui.menu._learn
	if _screen == ui.settings and ui.settings.first() in all:
		return ui.settings.first()
	if not _screen is UiSheet and _screen != ui.keys:
		for c in all:
			if c.theme_type_variation == "MainButton":
				return c
	return all[0] if all else null


func _nearest(to: Vector2) -> Control:
	var best: Control = null
	for c in _choices():
		if not best or c.get_global_rect().get_center().distance_to(to) < best.get_global_rect().get_center().distance_to(to):
			best = c
	return best


func _take(c: Control) -> void:
	if not c:
		return
	if not _lent.has(c.get_instance_id()):
		_lent[c.get_instance_id()] = c.focus_mode
	c.focus_mode = Control.FOCUS_ALL
	c.grab_focus()
	_last = c.get_global_rect().get_center()


## Puts every control back the way it was.
func _leave() -> void:
	for id: int in _lent:
		var c := instance_from_id(id) as Control
		if c:
			if c.has_focus():
				c.release_focus()
			c.focus_mode = _lent[id]
	_lent.clear()
	_last = Vector2.INF


func _move(d: Vector2i) -> void:
	var at := _focus()
	if not at:
		_take(_first())
		ui.ui_sound.emit("hover")
		return
	if at is UiSlider and d.x:
		at.nudge(d.x)
		return
	var next := beside(at, d)
	if next:
		_take(next)
		ui.ui_sound.emit("hover")


## The closest control in a direction, preferring one straight ahead.
func beside(from: Control, d: Vector2i) -> Control:
	var a := from.get_global_rect()
	var x := 0 if d.x else 1
	var y := 1 - x
	var best: Control = null
	var least := INF
	for c in _choices():
		if c == from:
			continue
		var b := c.get_global_rect()
		var ahead: float = b.position[x] - a.end[x] if d[x] > 0 else a.position[x] - b.end[x]
		if ahead < -6.0:
			continue
		var aside: float = maxf(0.0, maxf(b.position[y] - a.end[y], a.position[y] - b.end[y]))
		var score := maxf(0.0, ahead) + aside * 2.0 + absf(b.get_center()[y] - a.get_center()[y]) * 0.05
		if score < least:
			least = score
			best = c
	return best
