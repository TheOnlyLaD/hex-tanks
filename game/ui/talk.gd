class_name UiTalk
extends Control
## Quick chat. While Q is held (Y on a controller) a small wheel of phrases is open where the fewest tanks are. A flick
## of the mouse or the right stick chooses one, and letting go says it. The turret stands still meanwhile, see _my_aim() in main.gd.
## What someone says shows above their tank, or here, under their score, when their tank can't be seen. The phrases are in scripts/chat.gd.

const TALL := 236.0
const PLACES: Array[Vector2] = [Vector2(0, -92), Vector2(118, -48), Vector2(130, 0), Vector2(118, 48), Vector2(0, 92), Vector2(-118, 48), Vector2(-130, 0), Vector2(-118, -48)]
const FLICK := 24.0        ## Pixels the mouse has to move before a phrase counts as chosen.
const HOLD := 0.35         ## Seconds a choice stays after the stick is let go, so stick and button can be released together.

var ui: Ui
var open := false
var chosen := -1
var crowd := func() -> Array: return []   ## where the tanks are on the screen, from main.gd
var said := {}             ## colour slot -> {text, face, t}
var _lines: Array = []
var _mid := Vector2.ZERO
var _from := Vector2.ZERO
var _idle := 0.0
var _spent := false        # the button is still down from a wheel that was closed for another reason


func _process(dt: float) -> void:
	var held := _held()
	if not held:
		_spent = false
	if open and not _may():
		_close()
		_spent = true
	elif held and not open and not _spent and _may():
		_open()
	elif open and held:
		_choose(dt)
	elif open:
		if chosen >= 0:
			ui.said.emit(Chat.at(_lines[chosen]), Vector2i.ZERO)
		_close()
	for c in said.keys():
		said[c].t += dt
		if said[c].t > Overlay.said_for(said[c].text):
			said.erase(c)
	visible = not ui.in_menu and (open or not said.is_empty())
	queue_redraw()


func _held() -> bool:
	return Input.is_joy_button_pressed(ui.pad.device, JOY_BUTTON_Y) if ui.pad.active else Input.is_physical_key_pressed(KEY_Q)


func _may() -> bool:
	return not ui.in_menu and ui.phase() >= 0 and ui.my_colour >= 0 and ui.visible and not ui.wants_keyboard() and not ui.peek.visible


func _open() -> void:
	open = true
	chosen = -1
	_idle = 0.0
	_lines = Chat.wheel(ui.phase(), ui.has_mates())
	_from = get_viewport().get_mouse_position()
	_mid = _place()
	ui.ui_sound.emit("chat_open")


func _close() -> void:
	if open and not ui.pad.active and ui.phase() == Sim.Ph.FIGHT:
		Input.warp_mouse(get_viewport().get_screen_transform() * _from)  # so the aim doesn't jump
	open = false
	chosen = -1


## The middle of the wheel: of the places along the edge, the one farthest from every tank. Over the cards, the bottom right.
func _place() -> Vector2:
	var half := Vector2(0, TALL / 2.0)  # as wide as its longest phrase
	for i in _lines.size():
		var box := _box(i, Vector2.ZERO)
		half.x = maxf(half.x, maxf(-box.position.x, box.end.x))
	var right := size.x - half.x - 16.0
	var left := half.x + 16.0
	var low := size.y - half.y - 64.0
	var high := half.y + 64.0
	var places: Array[Vector2] = [Vector2(right, low), Vector2(right, high)]
	if ui.phase() in [Sim.Ph.COUNT, Sim.Ph.FIGHT, Sim.Ph.OVER]:  # in the lobby the left side is taken
		places.append_array([Vector2(left, low - 20.0), Vector2(size.x / 2.0, low), Vector2(left, high), Vector2(size.x / 2.0, high)])
	elif ui.phase() != Sim.Ph.LOBBY:
		return places[0]
	var best := places[0]
	var most := -1.0
	for at in places:
		var room := 200.0  # farther away than this makes no difference, so it mostly opens in the same place
		for tank: Vector2 in crowd.call():
			room = minf(room, tank.distance_to(tank.clamp(at - half, at + half)))
		if room > most:
			most = room
			best = at
	return best


func _choose(dt: float) -> void:
	var way := get_viewport().get_mouse_position() - _from
	if ui.pad.active:
		way = Vector2(Input.get_joy_axis(ui.pad.device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(ui.pad.device, JOY_AXIS_RIGHT_Y)) * FLICK * 2.0
	var now := chosen
	if way.length() > FLICK:
		now = posmod(roundi((way.angle() + PI / 2.0) / TAU * 8.0), 8)
		_idle = 0.0
	else:
		_idle += dt
		if not ui.pad.active or _idle > HOLD:
			now = -1
	if now != chosen:
		chosen = now
		if now >= 0:
			ui.ui_sound.emit("hover")


## Someone whose tank can't be seen says something. `face` is one of Chat.FACES by its number, or -1.
func say(c: int, text: String, face := -1) -> void:
	said[c] = {"text": text, "face": face, "t": 0.0}


func clear() -> void:
	said.clear()
	open = false


func _draw() -> void:
	_draw_said()
	if open:
		_draw_wheel()


func _draw_said() -> void:
	var list := said.keys().filter(func(c): return ui.spot(c).has_area())
	list.sort_custom(func(a, b): return ui.spot(a).position.x < ui.spot(b).position.x)
	var free := 8.0  # neighbours who talk at the same time stand side by side
	for c in list:
		var at := ui.spot(c)
		var top := ui.phase() != Sim.Ph.WIN  # there the name is on a card near the bottom
		var tip := Vector2(at.get_center().x, at.end.y + 2.0 if top else at.position.y + 4.0)
		if said[c].face >= 0:
			Chat.draw_face(self, said[c].face, tip + Vector2(0, 26 if top else -26), 18.0, Style.team(c), UiLook.INK)
			continue
		var pop := minf(1.0, said[c].t * 9.0)
		var letters := int(UiLook.px(18) * pop) + 1
		var wide := Overlay.FONT.get_string_size(said[c].text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + 30.0
		var x := clampf(tip.x, free + wide / 2.0, maxf(free + wide / 2.0, size.x - 8.0 - wide / 2.0))
		free = x + wide / 2.0
		Chat.draw_bubble(self, tip, said[c].text, letters, Style.team(c), UiLook.INK, top, x - tip.x)


## Where a phrase stands. Those at the sides grow outwards, so the middle stays free.
func _box(i: int, mid: Vector2) -> Rect2:
	var wide := UiLook.HEADING.get_string_size(_lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, UiLook.px(16)).x + 20.0
	var at := mid + PLACES[i]
	var x := at.x - wide / 2.0 if PLACES[i].x == 0.0 else at.x - 62.0 if PLACES[i].x > 0.0 else at.x + 62.0 - wide
	return Rect2(x, at.y - 17.0, wide, 34.0)


func _draw_wheel() -> void:
	var letters := UiLook.px(16)
	draw_circle(_mid, 25, Color(UiLook.INK, 0.75))
	draw_arc(_mid, 22, 0, TAU, 32, UiLook.PAPER, 3.0, true)
	if chosen >= 0:
		var way := Vector2.from_angle(chosen * TAU / 8.0 - PI / 2.0)
		draw_line(_mid, _mid + way * 16.0, UiLook.HOT, 5.0, true)
		draw_circle(_mid + way * 16.0, 5.0, UiLook.HOT)
	for i in _lines.size():
		var box := _box(i, _mid)
		var on := i == chosen
		draw_style_box(UiLook.box(UiLook.HOT if on else UiLook.PAPER, 0, Vector2.ZERO, 10, 3), box.grow(3.0 if on else 0.0))
		draw_string(UiLook.HEADING, Vector2(box.position.x + 10.0, box.get_center().y + letters * 0.36), _lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, UiLook.INK)
