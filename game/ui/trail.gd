class_name UiTrail
extends Control
## The map of one chapter: its stops from left to right, the way walked so far, and your tank. What is drawn behind
## them belongs to the chapter's place.

signal chosen(place: int)
signal pointed(kind: String)     ## the mouse or the controller is on a stop

const START := 58.0

var _view: Dictionary
var _colour: Color
var _spots := []           # per column, the middle of each stop
var _buttons: Array[UiStop] = []  # the ones that can be picked now
var _tank: Control
var _off := false          # already on the way


func _init(view: Dictionary, colour: Color, room: Vector2, keys: bool) -> void:
	_view = view
	_colour = colour
	custom_minimum_size = room
	size = room
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	var stops: Array = view.get("stops", [])
	var taken := _taken()
	var step := (room.x - START - 170.0) / maxf(1.0, stops.size() - 1) if stops.size() > 1 else 0.0
	step = minf(step, 235.0)
	var first := START + (room.x - START - 95.0 - step * (stops.size() - 1)) * 0.55 + 20.0
	for i in stops.size():
		var spots: Array[Vector2] = []
		var many: int = stops[i].size()
		var apart := minf(118.0, (room.y - 118.0) / maxf(1.0, many - 1))
		for k in many:
			var sway := (22.0 if i % 2 else -22.0) if many == 1 and stops[i][k] != "boss" else 0.0
			var at := Vector2(first + i * step, room.y / 2.0 - 10.0 + sway + (k - (many - 1) / 2.0) * apart)
			spots.append(at)
			var state := "later"
			if i < taken.size():
				state = "done" if taken[i] == k else "passed"
			elif i == taken.size():
				state = "now"
			var b := UiStop.new(stops[i][k], state, _name_of(stops[i][k]))
			b.position = at - b.size / 2.0
			b.modulate.a = {"passed": 0.4, "later": 0.85}.get(state, 1.0)
			add_child(b)
			var name := UiLook.tag(_name_of(stops[i][k]), UiLook.HOT if state == "now" else UiLook.PAPER, 15)
			add_child(name)
			name.modulate.a = b.modulate.a
			name.position = at + Vector2(-name.get_combined_minimum_size().x / 2.0, b.size.y / 2.0 - 9.0)
			if state == "now":
				if keys and many > 1:
					b.key = str(k + 1)
				_buttons.append(b)
				b.pressed.connect(go.bind(k))
				b.mouse_entered.connect(func(): pointed.emit(b.kind))
				b.focus_entered.connect(func(): pointed.emit(b.kind))
		_spots.append(spots)
	_tank = Control.new()
	_tank.mouse_filter = MOUSE_FILTER_IGNORE
	_tank.draw.connect(_draw_tank)
	_tank.position = _here()
	add_child(_tank)


## What was picked in each finished column, as places. The kinds themselves, such as "fight", will do too.
func _taken() -> Array:
	var out := []
	for t in _view.get("taken", []):
		out.append(maxi(0, _view.stops[out.size()].find(t)) if t is String else t)
	return out


func _name_of(kind: String) -> String:
	var all: Array = _view.get("chapters", [])
	if kind == "boss" and all:
		return all[_view.get("chapter", 0)].get("boss", "Boss")
	return UiStop.title(kind)


## Left of the last stop, so its picture and the stops above and below stay visible.
func _here() -> Vector2:
	var taken := _taken()
	if taken.is_empty():
		return Vector2(START, size.y / 2.0)
	return _spots[taken.size() - 1][taken[-1]] + Vector2(-66, 0)


## Drives to a stop of the current column, then says which.
func go(k: int) -> void:
	if _off or k < 0 or k >= _buttons.size():
		return
	_off = true
	for b in _buttons:
		b.disabled = true
	var to := _buttons[k].position + _buttons[k].size / 2.0
	var t := create_tween()
	t.tween_property(_tank, "position", to, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_interval(0.12)
	t.tween_callback(func(): chosen.emit(k))


func options() -> int:
	return _buttons.size()


func _process(_dt: float) -> void:
	_tank.queue_redraw()


func _draw_tank() -> void:
	var hop := absf(sin(Time.get_ticks_msec() / 260.0)) * (0.0 if _off else 5.0)
	var c := UiLook.player(_view.get("colour", 0))
	for y in [-15.0, 15.0]:
		_tank.draw_style_box(UiLook.box(UiLook.PANEL_LOW, 0, Vector2.ZERO, 7, 3), Rect2(-21, y - 6 - hop, 42, 12))
	_tank.draw_circle(Vector2(0, -hop), 17, UiLook.INK, true, -1, true)
	_tank.draw_circle(Vector2(0, -hop), 14, c, true, -1, true)
	_tank.draw_line(Vector2(6, -hop), Vector2(32, -hop), UiLook.INK, 9, true)
	_tank.draw_line(Vector2(6, -hop), Vector2(30, -hop), UiLook.PAPER, 4.5, true)
	UiStop._star(_tank, Vector2(0, -hop), 9.0, UiLook.HOT)


func _draw() -> void:
	draw_style_box(UiLook.box(UiLook.PAPER_LOW.lerp(_colour, 0.55), 0, Vector2.ZERO, 14, 3), Rect2(Vector2.ZERO, size))
	_scenery()
	var taken := _taken()
	var from: Array = [[Vector2(START, size.y / 2.0), true]]
	for i in _spots.size():
		var next := []
		for k in _spots[i].size():
			var walked: bool = i < taken.size() and taken[i] == k
			for f in from:
				_path(f[0], _spots[i][k], walked and f[1], (i <= taken.size() and f[1]) or i > taken.size())
			next.append([_spots[i][k], walked if i < taken.size() else true])
		from = next


## Dots of paper: solid where you have been, faint where you didn't go.
func _path(a: Vector2, b: Vector2, walked: bool, open: bool) -> void:
	var n := int(a.distance_to(b) / 17.0)
	for i in range(1, n):
		var at := a.lerp(b, i / float(n)) + Vector2(0, sin(i / float(n) * PI) * 9.0)
		draw_circle(at, 5.5 if walked else 4.0, Color(UiLook.INK, 0.85 if walked else (0.5 if open else 0.14)), true, -1, true)


## A few plain shapes that say where this chapter is.
func _scenery() -> void:
	var dark := Color(_colour.darkened(0.35), 0.4)
	var light := Color(UiLook.PAPER, 0.45)
	var w := size.x
	var h := size.y
	var all: Array = _view.get("chapters", [])
	var where: String = all[_view.get("chapter", 0)].get("place", "craft") if all else "craft"
	match where:
		"rail":
			for y in [h - 34.0, 40.0]:
				for i in int(w / 26.0):
					draw_rect(Rect2(12 + i * 26, y - 12, 9, 24), dark)
				draw_line(Vector2(8, y - 6), Vector2(w - 8, y - 6), light, 4)
				draw_line(Vector2(8, y + 6), Vector2(w - 8, y + 6), light, 4)
		"space":
			for i in 46:
				UiTrail._spark(self, Vector2(fposmod(i * 197.3, w - 30) + 15, fposmod(i * 83.7, h - 30) + 15), 3.0 + i % 4, light)
			draw_circle(Vector2(w * 0.3, h * 0.2), 34, dark, true, -1, true)
			draw_arc(Vector2(w * 0.3, h * 0.2), 50, 0.3, PI + 0.1, 30, light, 6, true)
			draw_circle(Vector2(w * 0.72, h * 0.85), 52, dark, true, -1, true)
		"haunt":
			draw_circle(Vector2(w * 0.88, 52), 34, light, true, -1, true)
			for i in 9:
				var x := 50.0 + i * (w - 70.0) / 8.0
				var tall := 34.0 + (i * 13) % 22
				draw_rect(Rect2(x - 15, h - 8 - tall, 30, tall), dark)
				draw_circle(Vector2(x, h - 8 - tall), 15, dark)
			for i in 3:  # bats
				var at := Vector2(w * (0.2 + i * 0.22), 34 + (i % 2) * 22)
				draw_colored_polygon([at + Vector2(-24, -8), at + Vector2(-9, 0), at + Vector2(0, -6), at + Vector2(9, 0), at + Vector2(24, -8), at + Vector2(10, 11), at + Vector2(0, 5), at + Vector2(-10, 11)], dark)
		"fair":
			for i in int(w / 44.0):
				var x := 12.0 + i * 44.0
				draw_colored_polygon([Vector2(x, 8), Vector2(x + 38, 8), Vector2(x + 19, 44)], light if i % 2 else dark)
			for i in 5:
				var x := 40.0 + i * (w - 80.0) / 4.0
				draw_line(Vector2(x, h - 60), Vector2(x + 6, h - 6), dark, 2.5, true)
				draw_circle(Vector2(x, h - 74), 18, light if i % 2 else dark, true, -1, true)
		_:
			for i in 14:  # offcuts on the table
				var at := Vector2(30.0 + fposmod(i * 211.0, w - 60), 24.0 if i % 2 else h - 26.0)
				var turn := i * 1.3
				draw_colored_polygon([at + Vector2.from_angle(turn) * 22, at + Vector2.from_angle(turn + 2.2) * 18, at + Vector2.from_angle(turn + 3.9) * 24], dark if i % 3 else light)
			draw_dashed_line(Vector2(14, h - 52), Vector2(w - 14, h - 52), light, 3, 14)


static func _spark(on: CanvasItem, at: Vector2, r: float, c: Color) -> void:
	on.draw_line(at - Vector2(r, 0), at + Vector2(r, 0), c, 2)
	on.draw_line(at - Vector2(0, r), at + Vector2(0, r), c, 2)
