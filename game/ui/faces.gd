class_name UiFaces
extends Control
## The little faces on both sides of the name above a card that someone has picked. The ones players gave it are stuck there; on the card
## you are pointing at, the others show too, with the key that gives them. Click one, or press its key.

signal pressed(face: int)      ## a number in Chat: Chat.FACE and up

const R := 14.0
const PLACES := [24.0, 66.0, -66.0, -24.0]   ## from the left edge, or the right one, so that the name fits in between
const KEYS := ["1", "2", "3", "4"]

var given := {}                ## face -> colour slots of who gave it
var aimed := false:
	set(v):
		if v != aimed:
			aimed = v
			mouse_filter = MOUSE_FILTER_STOP if v else MOUSE_FILTER_IGNORE
			queue_redraw()
var pad := false               ## arrows instead of numbers
var _new := {}                 # face -> seconds since it was last given


func _ready() -> void:
	custom_minimum_size = Vector2(UiCard.SIZE.x, 40.0)
	size = custom_minimum_size
	mouse_filter = MOUSE_FILTER_IGNORE


func give(face: int, by: int) -> void:
	for f in given:  # one each: a second thought replaces the first
		given[f].erase(by)
	given.get_or_add(face, []).append(by)
	_new[face] = 0.0
	queue_redraw()


func _process(dt: float) -> void:
	for f in _new.keys():
		_new[f] += dt
		if _new[f] > 0.3:
			_new.erase(f)
		queue_redraw()


func middle(i: int) -> Vector2:
	return Vector2(PLACES[i] if PLACES[i] > 0.0 else size.x + PLACES[i], size.y / 2.0)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for i in Chat.FACES.size():
			if middle(i).distance_to(e.position) < 22.0:
				pressed.emit(Chat.FACE + i)
				accept_event()


func _draw() -> void:
	for i in Chat.FACES.size():
		var by: Array = given.get(Chat.FACE + i, [])
		if by.is_empty() and not aimed:
			continue
		var at := middle(i)
		var r := R * (1.0 + 0.8 * maxf(0.0, 1.0 - _new.get(Chat.FACE + i, 1.0) / 0.3))
		Chat.draw_face(self, Chat.FACE + i, at, r if by else R * 0.85, Style.team(by[-1]) if by else UiLook.PAPER, UiLook.INK)
		for k in by.size() - 1:  # everyone else who thought the same
			draw_circle(at + Vector2(-R + k * 11.0, -R), 6.5, UiLook.INK)
			draw_circle(at + Vector2(-R + k * 11.0, -R), 4.5, Style.team(by[k]))
		if aimed:
			_draw_key(i, at + Vector2(R + 5.0, R * 0.55))


func _draw_key(i: int, at: Vector2) -> void:
	draw_circle(at, 9.0, UiLook.INK)
	if pad:
		var way := Vector2.from_angle(i * TAU / 4.0 - PI / 2.0)
		draw_colored_polygon([at + way * 6.0, at + way.orthogonal() * 5.0 - way * 3.0, at - way.orthogonal() * 5.0 - way * 3.0], UiLook.PAPER)
	else:
		draw_string(UiLook.HEADING, at + Vector2(-4, 5), KEYS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiLook.PAPER)
