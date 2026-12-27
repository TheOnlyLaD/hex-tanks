class_name TitleLetter
extends Node3D
## One letter of the title: painted card on a thick piece of cardboard, hinged at its foot.
## A knock makes it wobble. A hard one lays it flat for a moment.

signal slammed  ## it hit whatever is behind it

const STIFF := 62.0
const DRAG := 5.5
const FLAT := -1.42     ## radians, lying on its back
const EDGE := 0.34      ## how far the cardboard sticks out around the letter, in metres

static var _cuts := {}  ## letter -> outline and middle, for a letter one metre tall

var wide := 0.0         ## in metres, with its edge
var tall := 0.0
var _angle := FLAT
var _speed := 0.0
var _down := 0.0        ## seconds left lying flat


func _init(letter: String, height: float, colour: Color, wait: float) -> void:
	_down = wait
	rotation.x = _angle
	var shape := _outline(letter)
	var box: Rect2 = shape.box
	var edge: Array = Geometry2D.offset_polygon(_scaled(shape.points, height), EDGE, Geometry2D.JOIN_ROUND)
	edge.sort_custom(func(a, b): return a.size() > b.size())
	var middle := box.get_center() * height
	var foot := box.size.y * height / 2.0 + EDGE
	var outline: Array = Array(edge[0]).map(func(p): return p - middle)
	wide = box.size.x * height + EDGE * 2.0
	tall = foot * 2.0
	var paper := Node3D.new()
	paper.position.y = foot
	add_child(paper)
	Shapes.put(paper, Shapes.cutout(outline, 0.7), Shapes.card(Style.colour("board_light"), 0.0, 0.0, true), Vector3(0, 0, -0.4))
	Shapes.put(paper, Shapes.cutout(outline, 0.12), Shapes.paint(Style.colour("line"), 0.0, 0.5))
	var text := TextMesh.new()
	text.font = UiLook.HEADING
	text.font_size = 96
	text.curve_step = 3.0
	text.text = letter
	text.depth = 0.35
	text.pixel_size = 1.0
	text.pixel_size = height * box.size.y / text.get_aabb().size.y
	var face := Shapes.put(paper, text, Shapes.paint(colour, 0.0, 0.5))
	face.position = Vector3(0, 0, 0.2) - text.get_aabb().get_center()


## The letter's outer edge, from the font. Capitals come out about one metre tall.
static func _outline(letter: String) -> Dictionary:
	if _cuts.has(letter):
		return _cuts[letter]
	var server := TextServerManager.get_primary_interface()
	var font: RID = UiLook.HEADING.get_rids()[0]
	var data := server.font_get_glyph_contours(font, 100, server.font_get_glyph_index(font, 100, letter.unicode_at(0), 0))
	var best := PackedVector2Array()
	var from := 0
	for last: int in data.contours:
		var one := _flatten(data.points.slice(from, last + 1))
		from = last + 1
		if _box(one).get_area() > _box(best).get_area():
			best = one
	var capital := server.font_get_glyph_contours(font, 100, server.font_get_glyph_index(font, 100, "H".unicode_at(0), 0))
	var top := 1.0
	for p: Vector3 in capital.points:
		top = maxf(top, -p.y)
	best = _scaled(best, 1.0 / top)
	_cuts[letter] = {"points": best, "box": _box(best)}
	return _cuts[letter]


## Turns the font's curves into short straight cuts. z is 1 for a point on the line, 0 or 2 for one that bends it.
static func _flatten(raw: PackedVector3Array) -> PackedVector2Array:
	var full: Array[Vector3] = []
	for i in raw.size():
		var a := raw[i] * Vector3(1, -1, 1)  # the font counts downward
		var b := raw[(i + 1) % raw.size()] * Vector3(1, -1, 1)
		full.append(a)
		if a.z == 0.0 and b.z == 0.0:  # two bends in a row have a point on the line halfway
			full.append(Vector3((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, 1.0))
	while full[0].z != 1.0:
		full.append(full.pop_front())
	full.append(full[0])
	var out := PackedVector2Array()
	var i := 0
	while i < full.size() - 1:
		var bends := 0
		while full[i + bends + 1].z != 1.0:
			bends += 1
		var p: Array = range(bends + 2).map(func(k): return Vector2(full[i + k].x, full[i + k].y))
		out.append(p[0])
		for k in ([] if bends == 0 else [0.25, 0.5, 0.75]):
			out.append(p[0].lerp(p[1], k).lerp(p[1].lerp(p[2], k), k) if bends == 1 else p[0].bezier_interpolate(p[1], p[2], p[3], k))
		i += bends + 1
	return out


static func _scaled(points: PackedVector2Array, by: float) -> PackedVector2Array:
	return Transform2D.IDENTITY.scaled(Vector2(by, by)) * points


static func _box(points: PackedVector2Array) -> Rect2:
	if points.is_empty():
		return Rect2()
	var r := Rect2(points[0], Vector2.ZERO)
	for p in points:
		r = r.expand(p)
	return r


## Width of a letter one metre tall, without its cardboard edge.
static func width_of(letter: String) -> float:
	return _outline(letter).box.size.x


func knock(strength: float) -> void:
	if _down <= 0.0:
		_speed = minf(_speed, 0.0) - strength  # one that was rocking forward falls as easily


## Where to aim to hit it.
func middle() -> Vector3:
	return global_position + Vector3(0, tall * 0.5, 0.4)


func _process(dt: float) -> void:
	if _down > 0.0:
		_down -= dt
		return
	_speed += (-STIFF * _angle - DRAG * _speed) * minf(dt, 0.05)
	_angle += _speed * minf(dt, 0.05)
	if _angle < FLAT:
		_angle = FLAT
		_speed = 0.0
		_down = 0.9
		slammed.emit()
	rotation.x = minf(_angle, 0.45)
