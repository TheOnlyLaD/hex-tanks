class_name UiCard
extends Button
## One card, face up or face down.

const SIZE := Vector2(292, 412)
const LEAD := 4            ## how much bigger the letters of the biggest gain and the biggest cost are, where there is room
const ANOTHER := "You have one already.\nThis is what one more adds."

var index := -1            ## position in Cards.LIST, or -1 for face down
var changes := []          ## what it does to the numbers of the tank it is for, see StatSheet. A plain tank until on() is called
var note := ""             ## the strip along the bottom, such as a coming fusion
var note_hot := false
var gone := false          ## a house rule that somebody threw out: it is crossed out
var partner := -1          ## the card on the tank that it fuses with
var key := ""              ## the number key that picks it
var kind := ""             ## what sort of card it says it is
var tries := []            ## what a scene of it needs to play when somebody points at it, see UiTryOut: the tank's cards, the settings, its colour
var _scene: UiTryOut
var _art: UiArt
var _known := false        # you have one, so you know its text
var _face: Control
var _lift: Tween


func _init(card := -1) -> void:
	index = card
	on([])
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2.0
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_entered.connect(_raise.bind(true))
	mouse_exited.connect(_raise.bind(false))
	focus_entered.connect(_raise.bind(true))
	focus_exited.connect(_raise.bind(false))


func _ready() -> void:
	build()


func _raise(up: bool) -> void:
	if disabled:
		return
	if _lift:
		_lift.kill()
	_lift = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_lift.tween_property(self, "scale", Vector2.ONE * (1.06 if up else 1.0), 0.16)
	_lift.tween_property(self, "rotation", -0.02 if up else 0.0, 0.16)
	z_index = 1 if up else 0
	if up:
		try_out()
	elif _scene:
		_scene.get_parent().queue_free()
		_scene = null


## The picture makes way for a short scene of what the card does.
func try_out() -> void:
	if _scene or tries.is_empty() or not UiTryOut.shows(index):
		return
	_scene = UiTryOut.new(index, tries[0], tries[1], tries[2])
	var high := maxf(_art.size.y, UiTryOut.HIGH)
	var rim := Panel.new()  # a rim where it stands out over the top of the card
	rim.mouse_filter = MOUSE_FILTER_IGNORE
	rim.position = Vector2(_art.position.x, _art.position.y + _art.size.y - high) - Vector2(6, 6)
	rim.size = Vector2(_art.size.x, high) + Vector2(12, 12)
	rim.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, Vector2.ZERO, 12))
	_face.add_child(rim)
	_face.move_child(rim, _art.get_index() + 1)
	_scene.position = Vector2(6, 6)
	_scene.size = rim.size - Vector2(12, 12)
	rim.add_child(_scene)


## Shows the numbers of a tank that holds `cards`, in a match with these house rules and settings, or an adventure with these treasures.
func on(cards: Array, rules := [], custom := Custom.plain(), finds := []) -> UiCard:
	if index >= 0:
		var c: Dictionary = Cards.LIST[index]
		kind = UiLook.KIND_NAMES[c.kind]
		var owner: String = c.get("class", "")
		if c.has("becomes"):
			kind = "Class"
		elif owner and (c.has("only") or Cards.class_of(cards) == owner):
			kind = Cards.CLASSES[owner].name + (" spell" if c.kind == "spell" else " part")
	if index >= 0 and Cards.LIST[index].kind != "rule":
		changes = StatSheet.card(index, cards, rules, custom, finds)
	return self


## The same, and says so if this is one more of a card the tank has, or completes a fusion. `whose` tank it is, if not yours.
func compare(cards: Array, rules := [], custom := Custom.plain(), finds := [], whose := "") -> void:
	on(cards, rules, custom, finds)
	var f := Cards.fusion_with(cards, index)
	if f >= 0:
		var need: Array = Cards.FUSIONS[f].need
		var other: String = need[0] if Cards.at(need[1]) == index else need[1]
		partner = Cards.at(other)
		note = "Fuses with %s into %s: %s" % [Cards.LIST[partner].name, Cards.FUSIONS[f].name, Cards.FUSIONS[f].text]
		note_hot = true
	elif Cards.LIST[index].has("becomes"):
		note = class_note(Cards.LIST[index].becomes, whose)
		note_hot = true
	elif cards.has(index):
		note = ANOTHER.replace("You have", whose + " has") if whose else ANOTHER
		_known = not whose


## What taking a class means, for the strip on its card.
static func class_note(which: String, whose := "") -> String:
	var opens := Cards.LIST.filter(func(c): return c.get("class", "") == which).size()
	return "%s can have one class. This one opens %d upgrades of its own." % [whose if whose else "You", opens]


## For cards that are only shown, not chosen.
func locked() -> UiCard:
	disabled = true
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_IGNORE
	return self


func build() -> void:
	if _face:
		_face.queue_free()
	var paper := UiLook.box(UiLook.PAPER if index >= 0 else UiLook.PANEL_LOW, UiLook.LIP, Vector2(4, 4), 18)
	for s in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(s, paper)
	add_theme_stylebox_override("focus", UiLook.rim(UiLook.box(Color.TRANSPARENT, 0, Vector2.ZERO, 22, 7), UiLook.CHOSEN, 8.0))
	_face = Control.new()
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_face)
	UiLook.fill(_face)
	if index < 0:
		var q := UiLook.label("?", 130, UiLook.PANEL, UiLook.HEADING)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_face.add_child(q)
		UiLook.fill(q)
		return
	var c: Dictionary = Cards.LIST[index]
	var plan := layout()
	var rare: String = Cards.tier(index)
	if rare == "rare":  # a gold edge as well as the tag
		UiLook.rim(paper, UiLook.TIERS.rare)
	var art := UiArt.new(index)
	_art = art
	_scene = null  # went with the old face
	art.position = Vector2(12, 12)
	art.size = Vector2(SIZE.x - 24, plan.art)
	_face.add_child(art)
	if gone:
		var cross := Control.new()
		cross.mouse_filter = MOUSE_FILTER_IGNORE
		cross.draw.connect(func(): UiLook.cross(cross, cross.size / 2.0, art.size.y * 0.36, 16.0))
		art.add_child(cross)
		UiLook.fill(cross)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.position = Vector2(18, plan.art + 18)
	col.size = Vector2(SIZE.x - 36, 140)
	_face.add_child(col)
	var top := UiLook.label("" if c.has("becomes") else kind, UiLook.SMALL, UiLook.KINDS[c.kind].darkened(0.35), UiLook.HEAVY)
	col.add_child(top)
	if plan.aside:
		var l: Array = plan.aside
		var beside := UiTrade.new(l[0], l[1], l[2], l[3], UiTrade.LETTERS - 2 if not UiLook.bigger else UiTrade.LETTERS, l[4])
		beside.custom_minimum_size.x = 0
		top.add_child(beside)
		beside.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		beside.offset_left = SIZE.x - 36 - _beside(l)
	if c.has("becomes"):  # the biggest choice there is, so it doesn't look like the rest
		UiLook.rim(paper, UiLook.HOT)
		var band := UiLook.tag(kind, UiLook.HOT, UiLook.TEXT)
		band.position = Vector2(8, plan.art + 4)
		_face.add_child(band)
	if UiLook.TIERS.has(rare):
		var mark := UiLook.tag(UiLook.TIER_NAMES[rare], UiLook.TIERS[rare], UiLook.SMALL)
		mark.name = "Tier"
		_face.add_child(mark)
		mark.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		mark.grow_horizontal = GROW_DIRECTION_BEGIN
		mark.offset_left = -8
		mark.offset_right = -8
		mark.offset_top = plan.art - 14 if plan.aside else plan.art + 4  # over the picture's lower corner
	var title := UiLook.wrapped(UiLook.label(c.name, plan.title, UiLook.INK, UiLook.HEADING), SIZE.x - 36)
	title.add_theme_constant_override("line_spacing", -4)
	col.add_child(title)
	if plan.say:
		col.add_child(UiLook.wrapped(UiLook.label(plan.say, plan.text, UiLook.INK), SIZE.x - 36))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	rows.mouse_filter = MOUSE_FILTER_IGNORE
	for l in changes.filter(func(l): return l != plan.aside):
		rows.add_child(UiTrade.new(l[0], l[1], l[2], l[3], plan.letters + (LEAD if l in plan.leads else 0), l[4]))
	col.add_child(rows)
	if note:
		var strip := PanelContainer.new()
		strip.mouse_filter = MOUSE_FILTER_IGNORE
		strip.add_theme_stylebox_override("panel", UiLook.box(UiLook.HOT if note_hot else UiLook.PAPER_LOW, 0, Vector2(6, 1), 10, 3))
		var l := UiLook.wrapped(UiLook.label(note, plan.strip, UiLook.INK, UiLook.HEAVY), SIZE.x - 48)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		strip.add_child(l)
		_face.add_child(strip)
		strip.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		strip.offset_left = 10
		strip.offset_right = -10
		strip.offset_bottom = -15
		strip.offset_top = -15
		strip.grow_vertical = GROW_DIRECTION_BEGIN
	if key:
		var k := UiLook.tag(key, UiLook.HOT, 20)
		k.position = Vector2(-8, -10)
		k.custom_minimum_size.x = 38
		_face.add_child(k)


## How everything on this card fits, see _plan(). "say" is its text, which makes way for the strip if there isn't room for both.
func layout() -> Dictionary:
	var c: Dictionary = Cards.LIST[index]
	var letters := UiLook.px(UiTrade.LETTERS)
	for l in changes:
		letters = mini(letters, UiTrade.fit(l[1], l[2], l[3]))  # the same for all of them
	var leads := _leads()
	var most := LEAD
	for l in leads:
		most = mini(most, UiTrade.fit(l[1], l[2], l[3], letters + LEAD) - letters)
	if most < LEAD:
		leads = []
	var plan := {}
	var aside := _aside()
	for strip in [UiLook.SMALL, UiLook.SMALL - 2, UiLook.SMALL - 3] if UiLook.bigger else [UiLook.SMALL]:  # no smaller than normal text
		for say in [c.text, ""] if note_hot or _known else [c.text]:  # whoever has the card knows its text
			for few in [leads, []] if leads else [[]]:
				plan = _plan(c.name, say, note, changes.size() - int(not aside.is_empty()), letters, strip, few.size() * LEAD)
				plan.say = say
				plan.strip = strip
				plan.leads = few
				plan.aside = aside
				if say and partner >= 0 and plan.text < 15:  # nobody reads that: what it turns into says more
					break
				if plan.fits and (few.is_empty() or plan.text >= 16 and plan.letters == letters):
					return plan
	return plan


## The bit of health that nearly every upgrade brings. It goes beside the kind, so that the list is about what makes this card different.
func _aside() -> Array:
	var c: Dictionary = Cards.LIST[index]
	if c.has("becomes") or changes.size() < 2:
		return []
	for l in changes:
		if l[0] and l[1] == "Health" and l[2] and l[4] < UiTrade.SMALL:
			var left := UiLook.HEAVY.get_string_size(kind, HORIZONTAL_ALIGNMENT_LEFT, -1, UiLook.px(UiLook.SMALL)).x
			return l if left + 12.0 + _beside(l) <= SIZE.x - 36 else []
	return []


static func _beside(l: Array) -> float:
	return UiTrade.wide(l[1], l[2], l[3], UiTrade.LETTERS - 2 if not UiLook.bigger else UiTrade.LETTERS)


## The biggest gain and the biggest cost, which say most of what a card does. A small change is never one, nor is an only one.
func _leads() -> Array:
	if changes.size() < 3:
		return []
	var out := []
	for good in [true, false]:
		var same := changes.filter(func(l): return l[0] == good)
		if same and same[0][4] >= UiTrade.SMALL:
			out.append(same[0])
	return out


## Picture height and letter sizes that leave room for everything. Cards with a lot to say get a lower picture first,
## then smaller letters. "fits" is false if even the smallest doesn't.
static func _plan(title: String, text: String, strip: String, lines: int, letters := UiLook.px(UiTrade.LETTERS), small := UiLook.SMALL, extra := 0.0) -> Dictionary:
	var room := SIZE.y - 18.0 - 18.0 - extra
	if strip:
		room -= _tall(UiLook.HEAVY, strip, SIZE.x - 48, small) + 18.0
	room -= _tall(UiLook.HEAVY, "Kind", 200, UiLook.SMALL) + 6.0
	var sizes := [[28, 21], [28, 20], [UiLook.HEAD, 19], [UiLook.HEAD, 18], [UiLook.HEAD, 17], [UiLook.HEAD, 16], [23, 16], [23, 15], [21, 14], [20, 13]]
	if UiLook.bigger:
		sizes.append_array([[18, 12], [17, 11], [16, 10]])  # still no smaller than the smallest above
	for l in range(letters, UiTrade.LETTERS - 3, -1):  # the numbers shrink last of all
		for s in sizes:
			var words := _tall(UiLook.HEADING, title, SIZE.x - 36, s[0]) + _tall(UiLook.BODY, text, SIZE.x - 36, s[1]) + lines * UiTrade.high(l)
			for art in [180.0, 162.0, 144.0] if s[1] > 18 else [180.0, 162.0, 144.0, 128.0, 112.0, 100.0] if s[1] > 15 and not UiLook.bigger else [180.0, 162.0, 144.0, 128.0, 112.0, 100.0, 88.0, 76.0, 64.0, 52.0, 40.0]:
				if words + art <= room:
					return {"title": s[0], "text": s[1], "letters": l, "art": art, "fits": true}
	return {"title": 20, "text": 13, "letters": UiTrade.LETTERS - 2, "art": 40.0, "fits": false}


static func _tall(font: Font, text: String, width: float, size: int) -> float:
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, UiLook.px(size)).y


## Turns a face-down card over.
func flip_to(card: int) -> void:
	var t := create_tween()
	t.tween_property(self, "scale:x", 0.0, 0.13)
	t.tween_callback(func():
		index = card
		build())
	t.tween_property(self, "scale:x", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
