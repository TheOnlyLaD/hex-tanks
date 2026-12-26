class_name UiPaperBox
extends StyleBox
## A piece of cut paper or cardboard: slightly crooked edges, a pale cut rim and a short hard shadow.

const PAINT: Texture2D = preload("res://ui/paper/paint.png")
const BOARD: Texture2D = preload("res://ui/paper/board.png")
const TILE := 512.0

var fill := Color.WHITE
var rim := Color.WHITE
var line := 4.0
var corner := 6.0
var drop := 3.0          ## how far it stands off the page
var push := 0.0          ## moved down, for a pressed button
var grow := 0.0
var board := false       ## bare corrugated card instead of painted paper
var taped := false       ## strips of tape over the top corners


func _draw(on: RID, rect: Rect2) -> void:
	if rect.size.x < line * 2.0 + 4.0 or rect.size.y < line * 2.0 + 4.0:
		return
	rect = rect.grow(grow)
	rect.position.y += push
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash(rect.size.round())
	var wob: Array[Vector2] = []
	for i in 8:
		wob.append(Vector2(rnd.randf_range(-1.0, 1.0), rnd.randf_range(-1.0, 1.0)) * minf(1.2, rect.size.y * 0.04))
	var outer := _shape(rect, corner, wob)
	if fill.a <= 0.0:
		outer.append(outer[0])
		RenderingServer.canvas_item_add_polyline(on, outer, [rim], line, true)
		return
	if drop > 0.0:
		var under := PackedVector2Array()
		for p in outer:
			under.append(p + Vector2(drop * 0.55, drop))
		_piece(on, under, Color(0.13, 0.06, 0.02, 0.5), null, Vector2.ZERO)
	_piece(on, outer, rim, null, Vector2.ZERO)
	_piece(on, _shape(rect.grow(-line), corner - line * 0.4, wob), fill, BOARD if board else PAINT, Vector2(rnd.randf(), rnd.randf()) * TILE)
	if taped:
		tape(on, rect.position + Vector2(10, 8), -0.72, 74.0)
		tape(on, rect.position + Vector2(rect.size.x - 10, 8), 0.72, 74.0)


func _shape(r: Rect2, c: float, wob: Array[Vector2]) -> PackedVector2Array:
	c = minf(maxf(c, 3.0), minf(r.size.x, r.size.y) * 0.4)  # corners stay bigger than the wobble, or the outline crosses itself
	var a := r.position
	var b := r.end
	var out := PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])
	for i in 8:
		out[i] += wob[i]
	return out


static func _piece(on: RID, points: PackedVector2Array, colour: Color, texture: Texture2D, shift: Vector2) -> void:
	var uv := PackedVector2Array()
	if texture:
		for p in points:
			uv.append((p + shift) / TILE)
	RenderingServer.canvas_item_add_polygon(on, points, [colour], uv, texture.get_rid() if texture else RID())
	if colour.a >= 1.0:  # smooths the edge
		var edge := points.duplicate()
		edge.append(points[0])
		RenderingServer.canvas_item_add_polyline(on, edge, [colour.darkened(0.05) if texture else colour], 1.0, true)


## A strip of masking tape with zigzag ends, centred on `at`.
static func tape(on: RID, at: Vector2, angle: float, length: float, wide := 22.0) -> void:
	var p := PackedVector2Array()
	for side in [1.0, -1.0]:
		for i in 7:
			p.append(at + Vector2(side * (length / 2.0 - (4.0 if i % 2 else 0.0)), side * wide * (i / 6.0 - 0.5)).rotated(angle))
	var under := PackedVector2Array()
	for q in p:
		under.append(q + Vector2(1, 2))
	_piece(on, under, Color(0.13, 0.06, 0.02, 0.25), null, Vector2.ZERO)
	_piece(on, p, Color(Style.colour("tape"), 0.93), PAINT, at)
