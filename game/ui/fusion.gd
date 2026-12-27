class_name UiFusion
extends Control
## "Two cards became something worse", announced across the whole screen.
## Waits its turn while you are still choosing a card, so it never covers your hand.

const BAND := 70.0   ## how far below the middle the words sit, leaving room for the two cards

var ui: Ui
var _queue: Array = []
var _busy := false
var _tween: Tween


func add(colour: int, f: int) -> void:
	if f >= 0 and f < Cards.FUSIONS.size():
		_queue.append([colour, f])


func stop() -> void:
	_queue.clear()
	if _tween:
		_tween.kill()
	_busy = false
	visible = false
	UiLook.clear(self)


func _process(_dt: float) -> void:
	if ui.phase() != Sim.Ph.DRAFT:
		if _busy or _queue:
			stop()
	elif not _busy and _queue and not ui.draft.choosing():
		_play(_queue[0], Reading.fusion(_queue.pop_front()[1]))


func _play(what: Array, time: float) -> void:
	_busy = true
	visible = true
	UiLook.clear(self)
	var p := ui.player(what[0])
	var f: Dictionary = Cards.FUSIONS[what[1]]
	var tone := UiLook.player(what[0])
	var shade := UiLook.shade(0.7)
	add_child(shade)
	var band := Panel.new()
	band.add_theme_stylebox_override("panel", UiLook.box(tone, 0, Vector2.ZERO, 0, 7))
	add_child(band)
	band.set_anchors_and_offsets_preset(PRESET_HCENTER_WIDE)
	band.offset_left = -20
	band.offset_right = 20
	band.offset_top = BAND - 118
	band.offset_bottom = BAND + 118
	band.pivot_offset = Vector2(size.x / 2.0, 118)

	var cards: Array[UiCard] = []
	for i in 2:
		var c := UiCard.new(Cards.at(f.need[i])).locked()
		add_child(c)
		c.scale = Vector2.ONE * 0.85
		c.position = size / 2.0 - UiCard.SIZE / 2.0
		cards.append(c)
	var picture := _picture(f)
	var who := UiLook.shout("%s fused" % ("You" if what[0] == ui.my_colour else p.get("name", "Someone")), 32)
	var name_label := UiLook.shout(f.name, 104, Color.WHITE if tone.is_equal_approx(UiLook.HOT) else UiLook.HOT)
	var text := UiLook.shout(f.text, 28)
	UiLook.fit(name_label, size.x - 140.0, 104)
	UiLook.fit(text, size.x - 120.0, 28)
	var words: Array[Label] = [who, name_label, text]
	for i in 3:
		add_child(words[i])
		words[i].set_anchors_and_offsets_preset(PRESET_CENTER)
		words[i].grow_horizontal = GROW_DIRECTION_BOTH
		words[i].grow_vertical = GROW_DIRECTION_BOTH
		words[i].offset_top = BAND + [-94, -6, 88][i]
		words[i].offset_bottom = words[i].offset_top
		words[i].modulate.a = 0.0
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(flash)
	UiLook.fill(flash)

	var slam := minf(0.55, time * 0.28)
	var mid := size.x / 2.0 - UiCard.SIZE.x / 2.0
	band.scale.y = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(band, "scale:y", 1.0, 0.12)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		cards[i].position.x = mid + s * size.x * 0.7
		_tween.parallel().tween_property(cards[i], "position:x", mid + s * 40.0, slam).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		_tween.parallel().tween_property(cards[i], "rotation", s * 0.35, slam)
	_tween.tween_callback(func():
		ui.ui_sound.emit("fuse")
		flash.color.a = 0.9 * ui.options.flashes
		if picture:
			picture.visible = true
		else:
			_tape(cards)
		name_label.pivot_offset = name_label.size / 2.0)
	_tween.tween_property(flash, "color:a", 0.0, 0.25)
	for w in words:
		_tween.parallel().tween_property(w, "modulate:a", 1.0, 0.05)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_tween.parallel().tween_property(cards[i], "position", Vector2(mid + s * (318.0 if picture else 74.0), 122.0 + size.y / 2.0 - 360.0 - UiCard.SIZE.y / 2.0), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.parallel().tween_property(cards[i], "scale", Vector2.ONE * 0.62, 0.22)
		_tween.parallel().tween_property(cards[i], "rotation", s * 0.09, 0.22)
	if picture:
		_tween.parallel().tween_property(picture, "scale", Vector2.ONE, 0.35).from(Vector2.ONE * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(name_label, "scale", Vector2.ONE, 0.4).from(Vector2.ONE * 2.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(maxf(0.2, time - slam - 0.4 - 0.12 - 0.15))
	_tween.tween_property(self, "modulate:a", 0.0, 0.15)
	_tween.tween_callback(func():
		modulate.a = 1.0
		visible = false
		_busy = false)


## What the two cards turned into, or null if nobody has drawn it. Lands between them.
func _picture(f: Dictionary) -> Control:
	var art := UiArt.picture("fuse_%s_%s" % [f.need[0], f.need[1]])
	if not art:
		return null
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, Vector2.ZERO, 12, 6))
	box.size = Vector2(368, 240)
	box.pivot_offset = box.size / 2.0
	box.position = Vector2(size.x / 2.0, 144.0 + size.y / 2.0 - 360.0) - box.pivot_offset
	box.rotation = -0.03
	box.visible = false
	add_child(box)
	var shot := TextureRect.new()
	shot.texture = art
	shot.material = UiArt.redrawn(art)
	shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	shot.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	box.add_child(shot)
	shot.set_anchors_and_offsets_preset(PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	return box


## Sticks the two cards together with a strip of tape. It rides on the second card.
func _tape(cards: Array[UiCard]) -> void:
	var strip := Control.new()
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	strip.draw.connect(func(): UiPaperBox.tape(strip.get_canvas_item(), Vector2(6, 110), -0.2, 190.0, 40.0))
	cards[1].add_child(strip)
