class_name UiTrade
extends Control
## One thing a card changes: a green tick or a red cross, what it is, and the number before and after. "before" is empty for something
## new, and both are for a plain sample of the mark.

const HIGH := 20.0
const LETTERS := 16
const LEFT := 20.0                         ## room for the mark
const ARROW := 13.0
const ROOM := UiCard.SIZE.x - 36.0

var _good: bool
var _what: String
var _was: String
var _now: String
var _big: int


func _init(good: bool, what: String, was := "", now := "", letters := 0) -> void:
	_big = letters if letters else UiLook.px(LETTERS)
	_good = good
	_what = what
	_was = was
	_now = now
	custom_minimum_size = Vector2(ROOM if now else LEFT + _wide(what, _big), high(_big))
	mouse_filter = MOUSE_FILTER_IGNORE


static func high(letters: int) -> float:
	return HIGH + letters - LETTERS


## The number before is less important, and keeps its normal size when the letters are large.
static func _less(letters: int) -> int:
	return mini(letters, LETTERS - 1)


static func _wide(text: String, letters: int) -> float:
	return UiLook.HEAVY.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x


## How big the letters can be for everything to fit on the line.
static func fit(what: String, was: String, now: String) -> int:
	var big := UiLook.px(LETTERS)
	while big > LETTERS - 5 and LEFT + _wide(what, big) + 8.0 + (_wide(was, _less(big)) + ARROW if was else 0.0) + _wide(now, big) > ROOM:
		big -= 1
	return big


func _draw() -> void:
	var tone := UiLook.GOOD if _good else UiLook.BAD
	var at := Vector2(7, size.y / 2.0)
	draw_circle(at, 7, tone, true, -1, true)
	if _good:
		draw_polyline([at + Vector2(-3.5, 0), at + Vector2(-1, 3), at + Vector2(3.5, -3)], UiLook.PAPER, 2.2, true)
	else:
		draw_line(at + Vector2(-2.6, -2.6), at + Vector2(2.6, 2.6), UiLook.PAPER, 2.2, true)
		draw_line(at + Vector2(2.6, -2.6), at + Vector2(-2.6, 2.6), UiLook.PAPER, 2.2, true)
	var big := _big
	var low := (size.y + UiLook.HEAVY.get_ascent(big) - UiLook.HEAVY.get_descent(big)) / 2.0
	draw_string(UiLook.HEAVY, Vector2(LEFT, low), _what, HORIZONTAL_ALIGNMENT_LEFT, -1, big, UiLook.INK if _now else tone)
	if not _now:
		return
	var x := size.x - _wide(_now, big)
	draw_string(UiLook.HEAVY, Vector2(x, low), _now, HORIZONTAL_ALIGNMENT_LEFT, -1, big, tone)
	if _was:
		var tip := Vector2(x - 4.0, at.y)
		draw_colored_polygon([tip, tip + Vector2(-5, -4), tip + Vector2(-5, 4)], tone)
		draw_string(UiLook.HEAVY, Vector2(x - ARROW - _wide(_was, _less(big)), low), _was, HORIZONTAL_ALIGNMENT_LEFT, -1, _less(big), Color(UiLook.INK, 0.7))
