class_name UiTrophies
extends Control
## Achievements, statistics and the fusion book, from the title and from the menu during a game. scripts/record.gd keeps the numbers.

enum Tab { FEATS, STATS, FUSIONS }

const COLUMNS := 3
const ROWS := 5
const CELL := Vector2(372, 88)
const PICTURE := Vector2(84, 54)
const MOST_RIVALS := 8

var ui: Ui
var _tab := Tab.FEATS
var _page := 0
var _tabs: Array[Button] = []
var _body: Control
var _back: Button
var _more: Button
var _where: Label


func _ready() -> void:
	add_child(UiLook.shade(0.6))
	var mid := CenterContainer.new()
	add_child(mid)
	UiLook.fill(mid)
	var panel := PanelContainer.new()
	mid.add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	for i in Tab.size():
		_tabs.append(UiLook.button(ui, "", _turn_to.bind(i, 0), "", false))
		row.add_child(_tabs[i])
	_body = MarginContainer.new()
	_body.custom_minimum_size = Vector2(COLUMNS * CELL.x + (COLUMNS - 1) * 8, ROWS * CELL.y + (ROWS - 1) * 8)
	col.add_child(_body)
	row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	_back = UiLook.button(ui, "<", func(): _turn_to(_tab, _page - 1), "", false)
	row.add_child(_back)
	_where = UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	row.add_child(_where)
	_more = UiLook.button(ui, ">", func(): _turn_to(_tab, _page + 1), "", false)
	row.add_child(_more)
	row.add_child(UiLook.button(ui, "Done", close, "MainButton", false))


func open() -> void:
	_turn_to(Tab.FEATS, 0)
	visible = true


func close() -> void:
	visible = false


func _turn_to(tab: Tab, page: int) -> void:
	_tab = tab
	var known: Dictionary = ui.record.sets.fusions
	_tabs[Tab.FEATS].text = "Achievements %d of %d" % [Feats.LIST.filter(func(f): return ui.record.has(f.id)).size(), Feats.LIST.size()]
	_tabs[Tab.STATS].text = "Statistics"
	_tabs[Tab.FUSIONS].text = "Fusion book %d of %d" % [known.size(), Cards.FUSIONS.size()]
	for i in _tabs.size():
		_tabs[i].theme_type_variation = "OnButton" if i == tab else ""
	UiLook.clear(_body)
	var pages := 1
	if tab == Tab.STATS:
		_body.add_child(_stats())
	else:
		var each := COLUMNS * ROWS
		var all := Feats.LIST.size() if tab == Tab.FEATS else Cards.FUSIONS.size()
		pages = ceili(all / float(each))
		_page = clampi(page, 0, pages - 1)
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		for i in range(_page * each, mini(all, (_page + 1) * each)):
			grid.add_child(_feat(Feats.LIST[i]) if tab == Tab.FEATS else _fusion(i, known.has(i)))
		_body.add_child(grid)
	for c: Control in [_back, _where, _more]:
		c.visible = pages > 1
	_where.text = "Page %d of %d" % [_page + 1, pages]
	_back.disabled = _page == 0
	_more.disabled = _page >= pages - 1


## "7 of 25" put into `text`, or nothing where counting makes no sense.
static func so_far(record: Record, feat: Dictionary, text := "%d of %d") -> String:
	var goal := Feats.goal(feat)
	return text % [record.progress(feat), goal] if goal > 1 and not record.has(feat.id) else ""


## Up to two lines under a cell's title.
func _small(text: String, width := CELL.x - 90) -> Label:
	var l := UiLook.wrapped(UiLook.label(text, 14, UiLook.INK), width)
	l.add_theme_constant_override("line_spacing", -4)
	return l


func _cell(lit: bool, mark: Control, title: String, lines: Array[Label]) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = CELL
	box.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER if lit else UiLook.PAPER_LOW, 0, Vector2(6, 2), 10, 3))
	var row := HBoxContainer.new()
	box.add_child(row)
	row.add_child(mark)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -1)
	row.add_child(words)
	words.add_child(UiLook.label(title, 20, UiLook.INK, UiLook.HEADING))
	for l in lines:
		words.add_child(l)
	return box


func _feat(f: Dictionary) -> Control:
	var got := ui.record.has(f.id)
	var lines: Array[Label] = [_small(f.text)]
	var below := PackedStringArray()
	var count := so_far(ui.record, f)
	if count:
		below.append(count)
	var prize := Looks.earned_by(f.id)
	if prize:
		below.append(("Unlocked: " if got else "Unlocks: ") + prize)
	if below:
		lines.append(UiLook.label(".  ".join(below), 14, UiLook.GOOD if got else UiLook.INK, UiLook.HEAVY))
	return _cell(got, UiBadge.new(1.0 if got else ui.record.progress(f) / float(Feats.goal(f))), f.name, lines)


## A fusion you haven't made yet only gives away one of its two cards.
func _fusion(i: int, known: bool) -> Control:
	var f := Cards.FUSIONS[i]
	var need: Array = f.need.map(func(id): return Cards.LIST[Cards.at(id)].name)
	var lines: Array[Label] = [UiLook.label("%s + %s" % [need[0], need[1] if known else "?"], 14, UiLook.INK, UiLook.HEAVY)]
	if known:
		lines.append(_small(f.text, CELL.x - PICTURE.x - 36))
	var mark: Control = UiBadge.new(0.0)
	var picture := UiArt.picture("fuse_%s_%s" % f.need)
	if known and picture:
		mark = TextureRect.new()
		mark.texture = picture
		mark.material = UiArt.redrawn(picture)
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		mark.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mark.custom_minimum_size = PICTURE
		mark.size_flags_vertical = SIZE_SHRINK_CENTER
	return _cell(known, mark, f.name if known else "???", lines)


# --- statistics ---

func _stats() -> Control:
	var r := ui.record
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(_table([
		["Matches won", _share(r.count("wins"), r.count("matches"))],
		["Against people online", _share(r.count("wins_people"), r.count("matches_people"))],
		["Rounds won", _share(r.count("rounds_won"), r.count("rounds"))],
		["Most rounds won in a row", str(r.count("best_streak"))],
		["Wizards fizzled", str(r.count("kills"))],
		["Times fizzled out", str(r.count("deaths"))],
		["Spells cast", str(r.count("casts"))],
		["Bolts sent back", str(r.count("reflects"))],
		["Hops", str(r.count("hops"))],
		["Falls into gaps", str(r.count("falls"))],
		["Taunts", str(r.count("taunts"))],
		["Sandwiches eaten", str(r.count("snacks"))],
		["Golden hat worn", _time(r.count("hat_seconds"))],
		["Time played", _time(r.count("seconds"))],
	], 380))
	var side := VBoxContainer.new()
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(side)
	side.add_child(_table([
		["Favourite upgrade", _name(Cards.LIST, r.favourite("cards"))],
		["Favourite house rule", _name(Cards.LIST, r.favourite("rules"))],
		["Luckiest map", _name(Maps.LIST, r.favourite("maps"))],
	], 0))
	side.add_child(UiLook.label("You and your friends", UiLook.HEAD, UiLook.ON_PANEL, UiLook.HEADING))
	if r.rivals.is_empty():
		side.add_child(UiLook.wrapped(UiLook.label("Play online, and how you do against each person shows up here.", UiLook.TEXT, UiLook.ON_PANEL), 420))
		return row
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 5)
	side.add_child(grid)
	for head in ["", "You fizzled them", "They fizzled you", "Matches you won"]:
		grid.add_child(UiLook.label(head, UiLook.SMALL, UiLook.ON_PANEL))
	var names: Array = r.rivals.keys()
	names.reverse()  # whoever you met last first
	for n in names.slice(0, MOST_RIVALS):
		var line: Array = r.rivals[n]
		var who := UiLook.label(n, UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEADING)
		who.custom_minimum_size.x = 160
		grid.add_child(who)
		for text in [str(line[Record.Rival.KILLS]), str(line[Record.Rival.DEATHS]), _share(line[Record.Rival.WINS], line[Record.Rival.MATCHES])]:
			grid.add_child(UiLook.label(text, UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY))
	return row


func _table(rows: Array, width: float) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, Vector2(14, 8), 10, 3))
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = width
	col.add_theme_constant_override("separation", 6)
	box.add_child(col)
	for r in rows:
		var line := HBoxContainer.new()
		var what := UiLook.label(r[0], UiLook.TEXT, UiLook.INK)
		what.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(what)
		line.add_child(UiLook.label(r[1], UiLook.TEXT, UiLook.INK, UiLook.HEAVY))
		col.add_child(line)
	return box


static func _share(part: int, all: int) -> String:
	return "%d of %d" % [part, all]


static func _name(list: Array, i: int) -> String:
	return list[i].name if i >= 0 and i < list.size() else "None yet"


static func _time(seconds: int) -> String:
	var minutes := seconds / 60
	return "%d min" % minutes if minutes < 60 else "%d h %d min" % [minutes / 60, minutes % 60]
