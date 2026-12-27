class_name UiArt
extends Control
## A card's picture. Uses res://ui/art/<style>/<card id>.webp, .png or .svg when there is one (672 x 432), or else the
## cardboard one, redrawn in the current style by picture.gdshader. Without either it draws a plain stand-in for its kind.

var _kind := "spell"
var _picture: Texture2D


func _init(card: int) -> void:
	var c: Dictionary = Cards.LIST[card]
	_kind = c.kind
	_picture = picture(c.id)
	material = redrawn(_picture)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## What anything that shows a picture() needs as its material: it redraws a cardboard picture in the current style.
static func redrawn(art: Texture2D) -> Material:
	if not art or Style.is_a("cardboard") or not art.resource_path.contains("/cardboard/"):
		return null
	var m := ShaderMaterial.new()
	m.shader = preload("res://ui/art/picture.gdshader")
	m.set_shader_parameter("ink", Style.is_a("ink"))
	m.set_shader_parameter("sweet", Style.is_a("sweet"))
	return m


static func picture(id: String) -> Texture2D:
	for style in [Style.ACTIVE, "cardboard"]:
		for ext in ["webp", "png", "svg"]:
			var path := "res://ui/art/%s/%s.%s" % [style, id, ext]
			if ResourceLoader.exists(path):
				return load(path)
	return null


func _draw() -> void:
	var tone: Color = UiLook.KINDS[_kind]
	draw_style_box(UiLook.box(tone, 0, Vector2.ZERO, 10, 3), Rect2(Vector2.ZERO, size))
	if _picture:
		var k := maxf((size.x - 6) / _picture.get_width(), (size.y - 6) / _picture.get_height())
		var want := (size - Vector2(6, 6)) / k
		draw_texture_rect_region(_picture, Rect2(Vector2(3, 3), size - Vector2(6, 6)), Rect2((_picture.get_size() - want) / 2.0, want))
		return
	var mid := size / 2.0
	var r := size.y * 0.27
	match _kind:
		"spell":
			draw_colored_polygon([mid + Vector2(-r * 3.1, r * 0.5), mid + Vector2(0, -r * 0.9), mid + Vector2(r * 0.3, r * 0.9)], tone.lightened(0.35))
			_ball(mid + Vector2(r * 0.4, 0), r, UiLook.PAPER)
		"part":
			var teeth := PackedVector2Array()
			for i in 32:
				teeth.append(mid + Vector2.from_angle(i * TAU / 32) * r * (1.45 if i % 4 < 2 else 1.1))
			draw_colored_polygon(teeth, UiLook.PAPER)
			teeth.append(teeth[0])
			draw_polyline(teeth, UiLook.INK, 4, true)
			_ball(mid, r * 0.45, tone)
		"rule":
			var s := UiLook.box(UiLook.PAPER, 0, Vector2.ZERO, 8, 4)
			draw_style_box(s, Rect2(mid - Vector2(r * 1.15, r * 1.4), Vector2(r * 2.3, r * 2.8)))
			for i in 3:
				draw_line(mid + Vector2(-r * 0.7, (i - 1) * r * 0.7), mid + Vector2(r * (0.7 if i < 2 else 0.1), (i - 1) * r * 0.7), UiLook.INK, 5, true)


func _ball(at: Vector2, r: float, c: Color) -> void:
	draw_circle(at, r + 4, UiLook.INK, true, -1, true)
	draw_circle(at, r, c, true, -1, true)
