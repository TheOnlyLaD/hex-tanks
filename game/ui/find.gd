class_name UiFind
extends UiCard
## A treasure from the solo adventure, shown as a card with a golden edge.

const LIST := "res://scripts/treasures.gd"

var _what: Dictionary


func _init(id: String) -> void:
	super(-1)
	_what = info(id)


## Name, text and picture of a treasure.
static func info(id: String) -> Dictionary:
	if ResourceLoader.exists(LIST):
		for t in load(LIST).get("LIST"):
			if t.id == id:
				return t
	return {"id": id, "name": id.capitalize(), "text": ""}


func build() -> void:
	if _face:
		_face.queue_free()
	var paper := UiLook.box(UiLook.PAPER, UiLook.LIP, Vector2(4, 4), 18)
	UiLook.rim(paper, UiLook.TIERS.rare)
	for s in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(s, paper)
	add_theme_stylebox_override("focus", UiLook.rim(UiLook.box(Color.TRANSPARENT, 0, Vector2.ZERO, 22, 7), UiLook.CHOSEN, 8.0))
	_face = Control.new()
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_face)
	UiLook.fill(_face)
	var plan := _plan(_what.name, _what.text, "", 0)
	var art := Control.new()
	art.mouse_filter = MOUSE_FILTER_IGNORE
	art.position = Vector2(12, 12)
	art.size = Vector2(SIZE.x - 24, plan.art)
	var shown := UiArt.picture("find_" + str(_what.id))
	if not shown:  # a card's picture stands in
		shown = UiArt.picture(str(_what.get("card", "")))
	art.material = UiArt.redrawn(shown)
	art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.draw.connect(func():
		art.draw_style_box(UiLook.box(UiLook.TIERS.rare.lerp(UiLook.PAPER, 0.35), 0, Vector2.ZERO, 10, 3), Rect2(Vector2.ZERO, art.size))
		if shown:
			var k := maxf((art.size.x - 6) / shown.get_width(), (art.size.y - 6) / shown.get_height())
			var want := (art.size - Vector2(6, 6)) / k
			art.draw_texture_rect_region(shown, Rect2(Vector2(3, 3), art.size - Vector2(6, 6)), Rect2((shown.get_size() - want) / 2.0, want))
		else:
			for i in 12:  # it shines
				var a := i * TAU / 12
				art.draw_line(art.size / 2.0 + Vector2.from_angle(a) * 48, art.size / 2.0 + Vector2.from_angle(a) * 62, UiLook.PAPER, 5, true)
			art.draw_set_transform(art.size / 2.0, 0.0, Vector2.ONE * 1.7)
			UiStop.picture(art, "treasure"))
	_face.add_child(art)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.position = Vector2(18, plan.art + 18)
	_face.add_child(col)
	col.add_child(UiLook.label("Treasure", UiLook.SMALL, UiLook.KINDS.part.darkened(0.35), UiLook.HEAVY))
	col.add_child(UiLook.wrapped(UiLook.label(_what.name, plan.title, UiLook.INK, UiLook.HEADING), SIZE.x - 36))
	col.add_child(UiLook.wrapped(UiLook.label(_what.text, plan.text, UiLook.INK), SIZE.x - 36))
	if key:
		var k := UiLook.tag(key, UiLook.HOT, 20)
		k.position = Vector2(-8, -10)
		k.custom_minimum_size.x = 38
		_face.add_child(k)
