class_name UiLook
## The look of every screen, in one place: colours, fonts, corners, outlines. Nothing else in ui/ sets a colour.
## Which style is used comes from scripts/style.gd. To add one, add its column to the Style.pick lines in restyle().
## Card pictures come from ui/art/<style>/, or the cardboard ones recoloured, see art.gd.

# colours, set in restyle()
static var INK: Color        ## text on light surfaces
static var EDGE: Color       ## rim of every piece
static var DEEP: Color       ## the shade drawn over the arena
static var PANEL: Color
static var ON_PANEL: Color   ## text on a panel
static var PANEL_LOW: Color  ## sunken parts, with PAPER text on them
static var PAPER: Color      ## cards, light buttons, text on DEEP
static var PAPER_LOW: Color
static var MAIN: Color       ## the one button that matters
static var HOT: Color        ## titles, focus, "look here"
static var CHOSEN: Color     ## ring of the button or card a controller is on. Yellow is taken: switched-on buttons, rare cards.
static var MINE: Color       ## rim of your own score
static var KINDS: Dictionary
static var GOOD: Color       ## what a card gives, on PAPER
static var BAD: Color        ## what it costs
static var TIERS: Dictionary ## tag colours. Common cards have no tag.
static var PLACES: Dictionary ## the chapters of the adventure, under INK
const TIER_NAMES := {"uncommon": "Uncommon", "rare": "Rare"}
const KIND_NAMES := {"spell": "Spell", "part": "Tank part", "rule": "House rule"}

# shapes
static var PAPERCRAFT: bool  ## cut paper instead of flat rounded boxes
const LINE := 4        ## outline width
const CORNER := 14
const LIP := 5         ## how far buttons stand up
const GAP := 12


static func _static_init() -> void:
	restyle()


## Reads everything from the current style. Screens made before this keep their old look, so Ui makes them again.
static func restyle() -> void:
	INK = Style.pick({"cardboard": Style.colour("ink").darkened(0.3), "cartoon": Color("12303a"), "night": Color("140f2e"), "sweet": Color("3b1a14")})
	EDGE = Style.pick({"cardboard": Style.colour("line"), "cartoon": Color("12303a"), "night": Color("8a6cff"), "sweet": Color("ff8fb8")})
	DEEP = Style.pick({"cardboard": Color("2e1b10"), "cartoon": Color("0e2a32"), "night": Color("07051a"), "sweet": Color("35101f"), "ink": Color("2a160d")})
	PANEL = Style.pick({"cardboard": Style.colour("board_light"), "cartoon": Color("1d5f69"), "night": Color("2a2158"), "sweet": Color("6a3626")})
	ON_PANEL = Style.pick({"cardboard": INK, "cartoon": Color("f6ecd6"), "night": Color("ece8ff"), "sweet": Color("fff3e2")})
	PANEL_LOW = Style.pick({"cardboard": Color("8a5a34"), "cartoon": Color("174d56"), "night": Color("1a143c"), "sweet": Color("4a2219"), "ink": Color("7a4f2c")})
	PAPER = Style.pick({"cardboard": Color("fbf5e6"), "cartoon": Color("f6ecd6"), "night": Color("ddd6fb"), "sweet": Color("fff3e2"), "ink": Color("fbf1d6")})
	PAPER_LOW = Style.pick({"cardboard": Color("e6d5ae"), "cartoon": Color("d8c7a4"), "night": Color("b9aeea"), "sweet": Color("f3d3c4"), "ink": Color("e2cd9c")})
	MAIN = Style.pick({"cardboard": Color("f2702a"), "cartoon": Color("ff8a3c"), "night": Color("ff8a3c"), "ink": Color("e0703a")})
	HOT = Style.pick({"cardboard": Color("ffd84a"), "cartoon": Color("ffe04a"), "ink": Color("f0bd3a")})
	CHOSEN = Style.pick({"cardboard": Color("4fc3f7"), "cartoon": Color("4fc3f7"), "night": Color("3dffd0"), "sweet": Color("2fd0d8"), "ink": Color("3f8fd8")})
	MINE = Style.pick({"cardboard": INK, "cartoon": Color.WHITE, "ink": Color("fffaf0")})
	KINDS = Style.pick({
		"cardboard": {"spell": Color("257a94"), "part": Color("a3682c"), "rule": Color("b8404a")},
		"cartoon": {"spell": Color("2f8fb0"), "part": Color("d0893f"), "rule": Color("c2466a")},
		"night": {"spell": Color("2a78c8"), "part": Color("a8632a"), "rule": Color("b03a86")},
		"sweet": {"spell": Color("2878ac"), "part": Color("a8602a"), "rule": Color("bc3468")},
		"ink": {"spell": Color("2f5f96"), "part": Color("8f5f26"), "rule": Color("a53527")}})
	GOOD = Style.pick({"cardboard": Color("2f7d32"), "cartoon": Color("1f7a4a"), "night": Color("14663a"), "ink": Color("3d6b1c")})
	BAD = Style.pick({"cardboard": Color("b3261e"), "cartoon": Color("b8283c"), "night": Color("a8183c"), "ink": Color("a32414")})
	TIERS = Style.pick({
		"cardboard": {"uncommon": Color("8fc7d6"), "rare": Color("ffc21f")},
		"cartoon": {"uncommon": Color("8fd0e8"), "rare": Color("ffc21f")}})
	PLACES = Style.pick({
		"cardboard": {"craft": Color("f2b968"), "rail": Color("e59a78"), "space": Color("9fb6ec"), "haunt": Color("bba8dc"), "fair": Color("f4aebc")},
		"night": {"craft": Color("e8b36a"), "rail": Color("e0907a"), "space": Color("86a8ff"), "haunt": Color("b18cf5"), "fair": Color("f08fc4")},
		"ink": {"craft": Color("e0b566"), "rail": Color("cf8d62"), "space": Color("94aecb"), "haunt": Color("ab9ab8"), "fair": Color("dd9d94")}})
	PAPERCRAFT = Style.is_a("cardboard") or Style.is_a("ink")
	_theme = null

# type sizes
const GIANT := 92
const TITLE := 44
const HEAD := 26
const TEXT := 18
const SMALL := 15
const BIGGER := 1.25   ## "Large" text in Settings: small letters grow this much, big ones less, the largest not at all

static var bigger := false  ## set by Options


## The size to draw letters in. label(), tag(), shout() and buttons do this by themselves; use it for draw_string and theme overrides.
static func px(size: int) -> int:
	return roundi(size * lerpf(BIGGER, 1.0, clampf((size - 20) / 36.0, 0.0, 1.0))) if bigger else size


## Shrinks `outer` a little if what is in it needs more than the screen, as it can with large text. `pivot` is the part that
## stays where it is, from 0 to 1. `room` is how much space there is; by default the whole screen.
static func keep_inside(outer: Control, inner: Control, pivot := Vector2(0.5, 0.5), room := Vector2.ZERO) -> void:
	var way := func(k: float) -> int:  # what doesn't fit sticks out evenly around the pivot
		return Control.GROW_DIRECTION_END if k == 0.0 else (Control.GROW_DIRECTION_BEGIN if k == 1.0 else Control.GROW_DIRECTION_BOTH)
	outer.grow_horizontal = way.call(pivot.x)
	outer.grow_vertical = way.call(pivot.y)
	var check := func():
		if not outer.is_inside_tree():
			return
		var most := outer.get_viewport_rect().size - Vector2(8, 6)
		if room.x > 0.0:
			most.x = room.x
		if room.y > 0.0:
			most.y = room.y
		var need := inner.get_combined_minimum_size()
		outer.pivot_offset = outer.size * pivot
		outer.scale = Vector2.ONE * minf(1.0, minf(most.x / maxf(need.x, 1.0), most.y / maxf(need.y, 1.0)))
	inner.minimum_size_changed.connect(check)
	outer.resized.connect(check)
	outer.ready.connect(check)

const HEADING: Font = preload("res://ui/fonts/heading.woff2")
const BODY: Font = preload("res://ui/fonts/body.woff2")
const HEAVY: Font = preload("res://ui/fonts/body_heavy.woff2")

static var _theme: Theme  # made when first asked for


## A player's colour, the same one their tank has, or a little lighter where dark lettering on it would be hard to read.
static func player(c: int) -> Color:
	return _under_text(Style.team(c))


## The colour of a side in 2v2.
static func side(team: int) -> Color:
	return _under_text(Style.side(team))


static func _under_text(c: Color) -> Color:
	var ink := INK.srgb_to_linear().get_luminance() + 0.05
	while (c.srgb_to_linear().get_luminance() + 0.05) / ink < 5.0:
		c = c.lightened(0.05)
	return c


## The background of everything: a painted, outlined piece. `lip` is how far it stands up.
static func box(fill: Color, lip := 0, pad := Vector2(14, 8), corner := CORNER, line := LINE) -> StyleBox:
	var s: StyleBox
	if PAPERCRAFT:
		var p := UiPaperBox.new()
		p.fill = fill
		p.rim = EDGE
		p.line = line * 0.8
		p.corner = corner * 0.45
		p.drop = 2.0 + lip * 0.7
		s = p
	else:
		var f := StyleBoxFlat.new()
		f.bg_color = fill
		f.border_color = EDGE
		f.set_border_width_all(line)
		f.border_width_bottom = line + lip
		f.set_corner_radius_all(corner)
		s = f
	s.content_margin_left = pad.x + line
	s.content_margin_right = pad.x + line
	s.content_margin_top = pad.y + line
	s.content_margin_bottom = pad.y + line + lip
	return s


## Gives a box from box() another outline colour, and optionally makes it reach further out.
static func rim(s: StyleBox, colour: Color, reach := 0.0) -> StyleBox:
	if s is UiPaperBox:
		s.rim = colour
		s.grow = reach
	else:
		s.border_color = colour
		s.set_expand_margin_all(reach)
	return s


## The background of a panel: in the paper style, corrugated card held on with tape.
static func panel(pad := Vector2(20, 16)) -> StyleBox:
	var s := box(PANEL, LIP, pad, CORNER + 6)
	if s is UiPaperBox:
		s.board = Style.is_a("cardboard")
		s.taped = s.board
		s.drop = 7.0
		s.content_margin_top += 8
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = BODY
	t.default_font_size = TEXT
	t.set_color("font_color", "Label", PAPER)

	_button(t, "Button", PAPER, 20, Vector2(14, 5))
	_button(t, "MainButton", MAIN, 28, Vector2(20, 7))
	_button(t, "SmallButton", PAPER, 17, Vector2(9, 2))
	_button(t, "OnButton", HOT, 20, Vector2(14, 5))
	_button(t, "OutButton", PAPER, 17, Vector2(9, 2))  # throws something out: red edges when pointed at, and room for a cross
	for state in ["normal", "hover", "pressed"]:
		var look := t.get_stylebox(state, "OutButton")
		look.content_margin_left = 34
		if state != "normal":
			rim(look, BAD, 3.0 if state == "hover" else 0.0)

	t.set_stylebox("normal", "LineEdit", box(PAPER, 0, Vector2(12, 7)))
	var ring := rim(box(Color.TRANSPARENT, 0, Vector2.ZERO), HOT)
	t.set_stylebox("focus", "LineEdit", ring)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(INK, 0.55))
	t.set_color("selection_color", "LineEdit", Color(HOT, 0.8))
	t.set_color("font_selected_color", "LineEdit", INK)
	t.set_font_size("font_size", "LineEdit", px(20))

	t.set_stylebox("panel", "PanelContainer", panel())
	t.set_stylebox("panel", "TooltipPanel", box(PAPER, 0, Vector2(8, 5), 10))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_constant("separation", "VBoxContainer", GAP)
	t.set_constant("separation", "HBoxContainer", GAP)
	_theme = t
	return t


static func _button(t: Theme, type: String, fill: Color, size: int, pad: Vector2) -> void:
	if type != "Button":
		t.set_type_variation(type, "Button")
	var down := box(fill.darkened(0.08), 0, pad)
	down.content_margin_top += LIP      # the label moves down with the button
	if down is UiPaperBox:
		down.push = 3.0
		down.drop = 0.0
	else:
		down.expand_margin_top = -LIP
	var off := box(fill.lerp(PANEL, 0.6), LIP, pad)
	var ring := rim(box(Color.TRANSPARENT, 0, Vector2.ZERO, CORNER + 4, 6), CHOSEN, 6.0)
	t.set_stylebox("normal", type, box(fill, LIP, pad))
	t.set_stylebox("hover", type, box(fill.lightened(0.35), LIP, pad))
	t.set_stylebox("pressed", type, down)
	t.set_stylebox("disabled", type, off)
	t.set_stylebox("focus", type, ring)
	t.set_font("font", type, HEADING)
	t.set_font_size("font_size", type, px(size))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, type, INK)
	t.set_color("font_disabled_color", type, Color(INK, 0.75))


# --- small builders the screens share ---

static func label(text: String, size := TEXT, colour := PAPER, font: Font = BODY) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px(size))
	l.add_theme_color_override("font_color", colour)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Big lettering that stays readable on top of the arena: outlined, or on a strip of painted paper.
static func shout(text: String, size := TITLE, colour := Color.WHITE) -> Label:
	var l := label(text, size, colour, HEADING)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 0 if PAPERCRAFT else clampi(size / 3, 5, 12) if size < 36 else size / 4)
	tint(l, colour)
	return l


## Recolours a shout().
static func tint(l: Label, colour: Color) -> void:
	if PAPERCRAFT:
		l.add_theme_color_override("font_color", INK)
		var big := l.get_theme_font_size("font_size") > 36
		l.add_theme_stylebox_override("normal", box(PAPER if colour == Color.WHITE else colour, 4 if big else 1, Vector2(16, 2) if big else Vector2(10, 0), 10, 4 if big else 3))
	else:
		l.add_theme_color_override("font_color", colour)


static func wrapped(l: Label, width := 0.0) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


## Shrinks lettering until it fits, for long names. Call it after setting the text.
static func fit(l: Label, width: float, largest: int) -> void:
	var s := px(largest)
	var f := l.get_theme_font("font")
	while s > 16 and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > width:
		s -= 2
	l.add_theme_font_size_override("font_size", s)


## Cuts a long name off with dots.
static func short(l: Label, width: float) -> Label:
	var f := l.get_theme_font("font")
	var w := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	if w > width:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size.x = width
	return l


## A coloured tag, such as a player's name or an active rule.
static func tag(text: String, fill: Color, size := TEXT, ink := INK) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(fill, 0, Vector2(9, 1), 10, 3))
	var l := label(text, size, ink, HEADING)
	l.name = "Text"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A player's name on their colour, with their shape if the player wants shapes.
static func who(text: String, slot: int, size := TEXT) -> PanelContainer:
	var p := tag(text, player(slot), size)
	if Style.MARKS:
		var l: Label = p.get_node("Text")
		var high := px(size) * 0.72
		var room := StyleBoxEmpty.new()
		room.content_margin_left = high + 7.0
		l.add_theme_stylebox_override("normal", room)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		p.add_child(UiMark.new(slot, high))
	return p


## Buttons that leave a screen sound like it: a step down instead of up.
const WAYS_BACK := ["Back", "Done", "Main menu", "Lobby", "Quit", "Forget"]


## Every button makes the same sounds. Buttons used while tanks are driving must not take keyboard focus, or Space would press them.
static func button(ui: Ui, text: String, press: Callable, type := "", focusable := true) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = type
	if not focusable:
		b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func():
		ui.ui_sound.emit("back" if text in WAYS_BACK else "click")
		press.call())
	b.mouse_entered.connect(func():
		if not b.disabled:
			ui.ui_sound.emit("hover"))
	return b


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


## Shows cards as tags: fusions first, then the newest single cards, leaving out those already inside a fusion.
## Stops when `rows` lines of `width` are full, or after `most` tags, and says how many are missing.
static func show_cards(into: HFlowContainer, cards: Array, width: float, rows: int, most := 99, colour := PAPER, size := 16) -> void:
	clear(into)
	into.custom_minimum_size.x = width
	var fused := Cards.fusions(cards)
	var tags: Array[Control] = []
	for f in fused:
		tags.append(tag(Cards.FUSIONS[f].name, HOT, size))
	var seen := {}
	for i in range(cards.size() - 1, -1, -1):
		seen[cards[i]] = seen.get(cards[i], 0) + 1
	for c in seen:
		if fused.any(func(f): return Cards.LIST[c].id in Cards.FUSIONS[f].need):
			continue
		tags.append(tag(Cards.LIST[c].name + (" x%d" % seen[c] if seen[c] > 1 else ""), KINDS[Cards.LIST[c].kind], size, Color.WHITE))
	var gap := into.get_theme_constant("h_separation")
	var more := 96.0 * (BIGGER if bigger else 1.0)  # room for "and 12 more"
	var x := 0.0
	var row := 1
	for i in tags.size():
		into.add_child(tags[i])
		var w := tags[i].get_combined_minimum_size().x
		if x > 0.0 and x + w > width:
			row += 1
			x = 0.0
		var last := i == tags.size() - 1
		if row > rows or i >= most or (row == rows and not last and x + w + gap + more > width):
			for k in range(i, tags.size()):
				if k > i:
					tags[k].free()
			into.remove_child(tags[i])
			tags[i].free()
			var l := label("and %d more" % (tags.size() - i), SMALL, colour, HEAVY)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			into.add_child(l)
			return
		x += w + gap


## Draws a red cross with a light edge, `reach` from its middle to the tips' sides.
static func cross(on: CanvasItem, at: Vector2, reach: float, thick: float) -> void:
	for pass_ in [[PAPER, thick * 1.7, reach + thick * 0.35], [BAD, thick, reach]]:
		for d in [Vector2(1, 1), Vector2(1, -1)]:
			on.draw_line(at - d * pass_[2], at + d * pass_[2], pass_[0], pass_[1], true)


## Fills the parent.
static func fill(c: Control, margin := 0.0) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(margin))
	return c


static func shade(alpha: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(DEEP, alpha)
	fill(r)
	return r
