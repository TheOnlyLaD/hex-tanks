class_name UiMatchRules
extends UiSheet
## The sheet where the host makes a custom match: ready-made ones (scripts/presets.gd), numbers, and which cards, house rules and
## maps are in. See scripts/custom.gd.
## Everyone else in the lobby can open it too, to look. It always shows what the host's game says, so nothing is kept here.

const BODY := Vector2(1120, 408)
const LISTS := ["Spells", "Parts", "Rules", "Maps"]
const PRESETS := 5         ## The page with ready-made matches. Its tab comes first.
const KINDS := ["spell", "part", "rule"]
const HINTS := ["Everything here is the same for all players.", "Point at a card to see what it does.", "Point at a part to see what it does.",
	"Point at a rule to see what it does.", "Each map comes up once before any repeats. The crossed-out ones normally sit out: click one to add it.",
	"Pick one, then press Back and Start. You can change it further on the other pages."]

## What a row of numbers means, for whoever points at it.
const ROW_TIPS := {
	"health": "How much health everyone starts with. More makes longer rounds.",
	"damage": "How hard every bolt hits.",
	"speed": "How fast everyone drives.",
	"cards": "Everyone gets this many random upgrades before the first round.",
	"rules": "This many random house rules are on from the first round.",
	"classes": "On: some upgrades turn your tank into a class with cards of its own. Off: those never come up, and the older cards they took are open to everyone.",
	"twists": "On: now and then a round has its own start or its own end, like Tiny Table or Main Event. Off: every round is a plain one.",
	"starters": "On: everyone picks one upgrade in the lobby and has it from the first round. Off: everyone starts with a plain tank.",
}

var _tab := 0              # 0 is the numbers, then LISTS, then PRESETS
var _tabs: Array[Button] = []
var _body: MarginContainer
var _pieces := {}          # position in Cards.LIST or Maps.LIST -> its button
var _values := {}          # a row's id -> its buttons
var _cells: Array = []     # on the first page: [button or panel, custom match]
var _keep: Array[Button] = []  # empty places for a match of your own
var _hint: Label
var _any: Button
var _whose: Label
var _all: Button
var _none: Button
var _last: Button
var _reset: Button
var _saved := {}
var _key := 0


func _ready() -> void:
	build("Match rules")
	for i in PRESETS + 1:
		_tabs.append(tab("", _turn_to.bind(i)))
	head.move_child(_tabs[PRESETS], 0)
	_body = MarginContainer.new()
	_body.custom_minimum_size = BODY
	body.add_child(_body)
	_hint = UiLook.wrapped(UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY), BODY.x)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_hint)
	foot.alignment = BoxContainer.ALIGNMENT_END
	_whose = UiLook.label("The host sets these.", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	foot.add_child(_whose)
	_any = UiLook.button(ui, "Surprise me", func(): _change(Presets.surprise()), "", false)
	_all = UiLook.button(ui, "All on", func(): _switch_all(true), "", false)
	_none = UiLook.button(ui, "All off", func(): _switch_all(false), "", false)
	_last = UiLook.button(ui, "Same as last time", func(): _change(_saved), "", false)
	_reset = UiLook.button(ui, "Normal rules", func(): _change(Custom.normal()), "", false)
	for b in [_any, _all, _none, _last, _reset]:
		foot.add_child(b)


func open() -> void:
	_saved = Custom.load_last()
	_turn_to(PRESETS if _mine() else 0)
	super()


## What was set up is remembered for "Same as last time", unless it is simply the normal match.
func close() -> void:
	if visible and _mine() and not Custom.is_normal(_now()):
		Custom.save(_now())
	super()


func _now() -> Dictionary:
	return ui.roster.get("custom", Custom.normal())


## Only the host changes anything, and not in a match that carries on.
func _mine() -> bool:
	return (ui.is_host or ui.is_solo) and not ui.roster.get("carry", false)


func _change(c: Dictionary) -> void:
	if _mine():
		ui.custom_changed.emit(Custom.clean(c))


func refresh() -> void:
	var key := hash([_now(), _mine(), ui.roster.get("mode", 0), ui.roster.get("players", []).size()])
	if visible and key != _key:
		_key = key
		_show()


func _turn_to(tab: int) -> void:
	_tab = tab
	UiLook.clear(_body)
	_pieces.clear()
	_values.clear()
	_cells.clear()
	_keep.clear()
	if tab == 0:
		_body.add_child(_numbers())
	elif tab == PRESETS:
		_body.add_child(_presets())
	else:
		_body.add_child(_grid())
	_hint.text = HINTS[tab]
	_hint.custom_minimum_size.y = 50 if tab in [0, PRESETS] else 0  # room for two lines, so that nothing jumps
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_show()


## Positions in Cards.LIST, or in Maps.LIST on the last page.
func _list(tab := _tab) -> Array:
	if tab == LISTS.size():
		return Custom.all_maps()
	if KINDS[tab - 1] == "rule":
		return Cards.laws()
	return range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind == KINDS[tab - 1])


func _field() -> String:
	return "maps" if _tab == LISTS.size() else "off"


func _numbers() -> Control:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = SIZE_SHRINK_CENTER
	var row: HBoxContainer = null
	var half := false  # a switch leaves room for another one beside it
	for r in Custom.ROWS:
		half = r.has("words") and row != null and not half and row.has_meta("switch")
		if not half:
			row = HBoxContainer.new()
			col.add_child(row)
			if r.has("words"):
				row.set_meta("switch", true)
		var l := UiLook.label(("      " if half else "") + r.name, 21, UiLook.ON_PANEL, UiLook.HEAVY)
		l.custom_minimum_size.x = 200 if half else 260
		row.add_child(l)
		_values[r.id] = []
		for v: int in r.values:
			var text: String = r.words[v] if r.has("words") else "Normal" if v == r.normal and r.unit else ("None" if v == 0 else str(v) + r.unit)
			var b := UiLook.button(ui, text, _set_number.bind(r.id, v), "", false)
			b.custom_minimum_size.x = 104
			b.mouse_entered.connect(_explain.bind(r.id))
			b.focus_entered.connect(_explain.bind(r.id))
			_values[r.id].append(b)
			row.add_child(b)
	return col


func _explain(id: String) -> void:
	_hint.text = ROW_TIPS.get(id, HINTS[0])


## Ten ready-made matches, and a row of places for the player's own.
func _presets() -> Control:
	var grid := GridContainer.new()
	grid.columns = 5
	var gap := 6.0
	grid.add_theme_constant_override("h_separation", int(gap))
	grid.add_theme_constant_override("v_separation", int(gap))
	var room := Vector2(floorf((BODY.x + gap) / 5.0 - gap), floorf((BODY.y + gap) / 3.0 - gap))
	for p in Presets.LIST:
		var c := Presets.make(p)
		var b := UiLook.button(ui, "", _change.bind(c), "", false)
		b.custom_minimum_size = room
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.mouse_filter = MOUSE_FILTER_IGNORE
		words.add_theme_constant_override("separation", 2)
		b.add_child(words)
		UiLook.fill(words, 12)
		var title := UiLook.label(p.name, 19, UiLook.INK, UiLook.HEADING)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(title)
		var text := UiLook.wrapped(UiLook.label(p.text, UiLook.SMALL, UiLook.INK), room.x - 24)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(text)
		var tell := func(): _hint.text = _in_words(p.name, c)
		b.mouse_entered.connect(tell)
		b.focus_entered.connect(tell)
		_cells.append([b, c])
		grid.add_child(b)
	var own := Presets.own()
	for i in own.size():
		if own[i].is_empty():
			var b := UiLook.button(ui, "Save these\nrules here", _save_own.bind(i), "SmallButton", false)
			b.custom_minimum_size = room
			_keep.append(b)
			grid.add_child(b)
		else:
			grid.add_child(_own_cell(i, own[i], room))
	return grid


func _in_words(what: String, c: Dictionary) -> String:
	return "%s: %s." % [what, ", ".join(Custom.changes(c))]


func _own_cell(place: int, p: Dictionary, room: Vector2) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = room
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	box.add_child(col)
	var line := LineEdit.new()
	line.max_length = Presets.NAME
	line.text = p.name
	line.tooltip_text = "Type a name for it"
	line.text_changed.connect(func(to): Presets.keep(place, to, p.custom))
	line.text_submitted.connect(func(_to): line.release_focus())
	col.add_child(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var use := UiLook.button(ui, "Use", _change.bind(p.custom), "SmallButton", false)
	var gone := UiLook.button(ui, "Delete", func(): pass, "SmallButton", false)
	gone.pressed.connect(func():
		if gone.text == "Delete":
			gone.text = "Sure?"  # there is no way back
		else:
			Presets.drop(place)
			_turn_to.call_deferred(PRESETS))
	for b: Button in [use, gone]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.mouse_entered.connect(func(): _hint.text = _in_words(line.text, p.custom))
		row.add_child(b)
	_cells.append([box, p.custom])
	return box


func _save_own(place: int) -> void:
	Presets.keep(place, "", _now())
	_turn_to.call_deferred(PRESETS)


func _set_number(id: String, to: int) -> void:
	var c := _now().duplicate(true)
	c[id] = to
	_change(c)


func _grid() -> Control:
	var all := _list()
	var maps := _field() == "maps"
	var rows := 3 if maps else 8
	while maps and ceili(all.size() / float(rows)) > 7:  # more maps than now: smaller pictures
		rows += 1
	var grid := GridContainer.new()
	grid.columns = maxi(6 if maps else 4, ceili(all.size() / float(rows)))
	var gap := 6.0
	grid.add_theme_constant_override("h_separation", int(gap))
	grid.add_theme_constant_override("v_separation", int(gap))
	grid.size_flags_vertical = SIZE_SHRINK_CENTER
	var size_of := Vector2(floorf((BODY.x + gap) / grid.columns - gap), floorf((BODY.y + gap) / rows - gap))
	for i in all:
		var b := UiLook.button(ui, "", _switch.bind(i), "SmallButton", false)
		b.custom_minimum_size = size_of
		b.add_child(Face.new(i, maps, size_of))
		b.mouse_entered.connect(_tell.bind(i))
		b.focus_entered.connect(_tell.bind(i))
		_pieces[i] = b
		grid.add_child(b)
	return grid


func _tell(i: int) -> void:
	if _field() == "maps":
		return
	var c := Cards.LIST[i]
	var owner: String = " (%s)" % Cards.CLASSES[c["class"]].name if c.has("class") else ""
	_hint.text = "%s%s: %s%s" % [c.name, owner, c.text, " It is on in every round." if _now().stay.has(i) else ""]


func _switch(i: int) -> void:
	var c := _now().duplicate(true)
	var out: Array = c[_field()]
	if out.has(i):
		out.erase(i)
	else:
		out.append(i)
	if _field() == "maps" and out.size() >= Custom.all_maps().size():
		_hint.text = "One map has to stay in."
		return
	_change(c)


func _switch_all(on: bool) -> void:
	var c := _now().duplicate(true)
	c[_field()] = c[_field()].filter(func(i): return not _list().has(i)) + ([] if on else _list())
	if _field() == "maps" and not on:
		c.maps.erase(_list()[0])  # one map has to stay in
	_change(c)


func _show() -> void:
	var c := _now()
	var mine := _mine()
	_whose.visible = not mine
	pick_one(_tabs, _tab)
	_tabs[PRESETS].text = "Presets"
	_tabs[PRESETS].visible = mine
	for i in PRESETS:
		if i == 0:
			_tabs[i].text = "Numbers"
			continue
		var all := _list(i)
		var out: Array = c.maps if i == LISTS.size() else c.off
		var left := all.filter(func(k): return not out.has(k)).size()
		_tabs[i].text = LISTS[i - 1] if left == all.size() else "%s %d/%d" % [LISTS[i - 1], left, all.size()]
	for r in Custom.ROWS:
		if _values.has(r.id):
			for k in r.values.size():
				_values[r.id][k].theme_type_variation = "OnButton" if c[r.id] == r.values[k] else ""
	for i in _pieces:
		var face: Face = _pieces[i].get_child(0)
		face.on = not c[_field()].has(i)
		face.queue_redraw()
		_pieces[i].theme_type_variation = "OnButton" if _tab != LISTS.size() and c.stay.has(i) else "SmallButton"
	for cell in _cells:
		var on: bool = cell[1] == c
		if cell[0] is Button:
			cell[0].theme_type_variation = "OnButton" if on else ""
		else:
			cell[0].add_theme_stylebox_override("panel", UiLook.box(UiLook.HOT if on else UiLook.PAPER_LOW, 0, Vector2(8, 4), 10, 3))
	for b in _keep:
		b.disabled = Custom.is_normal(c)
	if _tab == 0:
		_hint.text = HINTS[0]
		if not Custom.counts(c):
			_hint.text = "Just for fun: achievements and statistics are off."
		elif Modes.LIST[ui.mode()].cards:
			_hint.text = "%s already starts with %d upgrades. Starting upgrades come on top." % [Modes.LIST[ui.mode()].name, Modes.LIST[ui.mode()].cards]
	elif _field() == "maps":
		_hint.text = HINTS[_tab]
		var players := maxi(ui.roster.get("players", []).size(), Modes.seats(ui.mode()))
		if Maps.fitting(players).all(func(m): return c.maps.has(m)):
			_hint.text = "None of these maps suit %d players, so all the others stay in." % players
	elif _tab == PRESETS:
		var name := Presets.name_of(c)
		_hint.text = HINTS[PRESETS] if Custom.is_normal(c) else _in_words(name if name else "Now", c)
	_any.visible = mine and _tab == PRESETS
	_all.visible = mine and _tab > 0 and _tab != PRESETS
	_none.visible = _all.visible
	_last.visible = mine and not Custom.is_normal(_saved) and _saved != c
	_reset.visible = mine and not Custom.is_normal(c)


## What is on a card's or map's button: its name, and for a map a small plan of it. Crossed out when it is out.
class Face extends Control:
	var on := true
	var _i: int
	var _map: bool

	func _init(i: int, map: bool, room: Vector2) -> void:
		_i = i
		_map = map
		size = room
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var room := Rect2(Vector2.ZERO, size).grow(-3)
		if not on:
			draw_style_box(UiLook.box(UiLook.PANEL_LOW, 0, Vector2.ZERO, 10, 2), room)
		var ink := UiLook.INK if on else Color(UiLook.PAPER, 0.8)
		var text: String = Maps.LIST[_i].name if _map else Cards.LIST[_i].name
		var font := UiLook.HEADING
		var big := UiLook.px(18)
		while big > 11 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > size.x - 22.0:
			big -= 1
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		var base := size.y - 14.0 if _map else size.y / 2.0 + font.get_ascent(big) / 2.0 - 3.0
		var at := Vector2((size.x - wide) / 2.0, base)
		if _map:
			_plan(Rect2(9, 9, size.x - 18, base - big - 12))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)
		if not on:
			var y := base - big * 0.32
			draw_line(Vector2(at.x - 5, y), Vector2(at.x + wide + 5, y), ink, 2.0)

	## The map from above: walls, gaps and moving floors.
	func _plan(room: Rect2) -> void:
		var k := minf(room.size.x / Sim.W, room.size.y / Sim.H)
		var plan := Vector2(Sim.W, Sim.H) * k
		var fade := 1.0 if on else 0.45
		draw_set_transform(room.position + (room.size - plan) / 2.0, 0.0, Vector2(k, k))
		draw_rect(Rect2(0, 0, Sim.W, Sim.H), Color(UiLook.PAPER_LOW, fade))
		for f in Maps.patches(_i):
			draw_rect(f.box, Color(UiLook.TIERS.uncommon, fade))
		for g: Rect2 in Maps.gaps(_i):
			draw_rect(g, Color(UiLook.DEEP, fade))
		for w: Maps.Solid in Maps.solids(_i, Maps.doors_down(_i), 0.0):
			var paint := Color(UiLook.MAIN if w.bumper or w.moves else UiLook.PANEL_LOW, fade)
			if not w.is_round:
				draw_rect(w.rect, paint)
			else:
				if w.a != w.b:
					draw_line(w.a, w.b, paint, w.r * 2.0)
				draw_circle(w.a, w.r, paint)
				draw_circle(w.b, w.r, paint)
		draw_set_transform(Vector2.ZERO)
