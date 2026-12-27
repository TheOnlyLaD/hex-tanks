class_name UiMatchRules
extends Control
## The sheet where the host makes a custom match: numbers, and which cards, house rules and maps are in. See scripts/custom.gd.
## Everyone else in the lobby can open it too, to look. It always shows what the host's game says, so nothing is kept here.

const BODY := Vector2(1120, 408)
const LISTS := ["Spells", "Tank parts", "House rules", "Maps"]
const KINDS := ["spell", "part", "rule"]
const HINTS := ["Everything here is the same for all players.", "Point at a card to see what it does.", "Point at a part to see what it does.",
	"Point at a rule to see what it does.", "Each map comes up once before any repeats."]

var ui: Ui
var _tab := 0              # 0 is the numbers, then LISTS
var _title: Label
var _tabs: Array[Button] = []
var _body: MarginContainer
var _pieces := {}          # position in Cards.LIST or Maps.LIST -> its button
var _values := {}          # a row's id -> its buttons
var _hint: Label
var _all: Button
var _none: Button
var _last: Button
var _reset: Button
var _saved := {}
var _key := 0


func _ready() -> void:
	add_child(UiLook.shade(0.6))
	var mid := CenterContainer.new()
	add_child(mid)
	UiLook.fill(mid)
	var panel := PanelContainer.new()
	mid.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	_title = UiLook.shout("Match rules", 34, UiLook.HOT)
	col.add_child(_title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	for i in LISTS.size() + 1:
		_tabs.append(UiLook.button(ui, "", _turn_to.bind(i), "", false))
		row.add_child(_tabs[i])
	_body = MarginContainer.new()
	_body.custom_minimum_size = BODY
	col.add_child(_body)
	_hint = UiLook.wrapped(UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY), BODY.x)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_hint)
	row = HBoxContainer.new()
	col.add_child(row)
	row.add_child(UiLook.button(ui, "Back", close, "MainButton", false))
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(gap)
	_all = UiLook.button(ui, "All on", func(): _switch_all(true), "", false)
	_none = UiLook.button(ui, "All off", func(): _switch_all(false), "", false)
	_last = UiLook.button(ui, "Same as last time", func(): _change(_saved), "", false)
	_reset = UiLook.button(ui, "Normal rules", func(): _change(Custom.normal()), "", false)
	for b in [_all, _none, _last, _reset]:
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(b)


func open() -> void:
	_saved = Custom.load_last()
	_turn_to(0)
	visible = true


## What was set up is remembered for "Same as last time", unless it is simply the normal match.
func close() -> void:
	if visible and _mine() and not Custom.is_normal(_now()):
		Custom.save(_now())
	visible = false


func _now() -> Dictionary:
	return ui.roster.get("custom", Custom.normal())


## Only the host changes anything.
func _mine() -> bool:
	return ui.is_host or ui.is_solo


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
	if tab == 0:
		_body.add_child(_numbers())
	else:
		_body.add_child(_grid())
	_hint.text = HINTS[tab]
	_show()


## Positions in Cards.LIST, or in Maps.LIST on the last page.
func _list() -> Array:
	if _tab == LISTS.size():
		return Custom.all_maps()
	return range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind == KINDS[_tab - 1])


func _field() -> String:
	return "maps" if _tab == LISTS.size() else "off"


func _numbers() -> Control:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = SIZE_SHRINK_CENTER
	for r in Custom.ROWS:
		var row := HBoxContainer.new()
		col.add_child(row)
		var l := UiLook.label(r.name, 21, UiLook.ON_PANEL, UiLook.HEAVY)
		l.custom_minimum_size.x = 260
		row.add_child(l)
		_values[r.id] = []
		for v: int in r.values:
			var text: String = "Normal" if v == r.normal and r.unit else ("None" if v == 0 else str(v) + r.unit)
			var b := UiLook.button(ui, text, _set_number.bind(r.id, v), "", false)
			b.custom_minimum_size.x = 104
			_values[r.id].append(b)
			row.add_child(b)
	return col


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
	_hint.text = "%s: %s" % [c.name, c.text]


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
	_title.text = "Match rules" if mine else "Match rules, set by the host"
	for i in _tabs.size():
		_tabs[i].theme_type_variation = "OnButton" if i == _tab else ""
		if i == 0:
			_tabs[i].text = "Numbers"
			continue
		var all: Array = Custom.all_maps() if i == LISTS.size() else range(Cards.LIST.size()).filter(func(k): return Cards.LIST[k].kind == KINDS[i - 1])
		var out: Array = c.maps if i == LISTS.size() else c.off
		var left := all.filter(func(k): return not out.has(k)).size()
		_tabs[i].text = LISTS[i - 1] if left == all.size() else "%s %d of %d" % [LISTS[i - 1], left, all.size()]
	for r in Custom.ROWS:
		if _values.has(r.id):
			for k in r.values.size():
				_values[r.id][k].theme_type_variation = "OnButton" if c[r.id] == r.values[k] else ""
	for i in _pieces:
		var face: Face = _pieces[i].get_child(0)
		face.on = not c[_field()].has(i)
		face.queue_redraw()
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
	_all.visible = mine and _tab > 0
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
		var big := 18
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
		for w: Maps.Solid in Maps.solids(_i, 0, 0.0):
			var paint := Color(UiLook.MAIN if w.bumper or w.moves else UiLook.PANEL_LOW, fade)
			if not w.is_round:
				draw_rect(w.rect, paint)
			else:
				if w.a != w.b:
					draw_line(w.a, w.b, paint, w.r * 2.0)
				draw_circle(w.a, w.r, paint)
				draw_circle(w.b, w.r, paint)
		draw_set_transform(Vector2.ZERO)
