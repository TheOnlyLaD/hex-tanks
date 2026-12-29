class_name UiTrophies
extends UiSheet
## Achievements, statistics, friends and the fusion book, from the title and from the menu during a game. scripts/record.gd keeps the numbers.

enum Tab { FEATS, STATS, FRIENDS, FUSIONS }

const COLUMNS := 3
const ROWS := 5
const CELL := Vector2(372, 88)
const PICTURE := Vector2(84, 54)
const FRIENDS := 6         ## on a page
const FRIEND := Vector2(372, 232)

var _tab := Tab.FEATS
var _page := 0
var _tabs: Array[Button] = []
var _page_box: Control
var _less: Button
var _more: Button
var _where: Label


func _ready() -> void:
	build("Achievements")
	for i in Tab.size():
		_tabs.append(tab("", _turn_to.bind(i, 0)))
	_page_box = MarginContainer.new()
	_page_box.custom_minimum_size = Vector2(COLUMNS * CELL.x + (COLUMNS - 1) * 8, ROWS * CELL.y + (ROWS - 1) * 8)
	body.add_child(_page_box)
	foot.alignment = BoxContainer.ALIGNMENT_END
	_less = UiLook.button(ui, "<", func(): _turn_to(_tab, _page - 1), "", false)
	foot.add_child(_less)
	_where = UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	foot.add_child(_where)
	_more = UiLook.button(ui, ">", func(): _turn_to(_tab, _page + 1), "", false)
	foot.add_child(_more)


func open() -> void:
	_turn_to(Tab.FEATS, 0)
	super()


func _turn_to(to: Tab, page: int) -> void:
	_tab = to
	var known: Dictionary = ui.record.sets.fusions
	var feats := Feats.listed(ui.record.done)
	_tabs[Tab.FEATS].text = "Earned %d of %d" % [feats.filter(func(i): return ui.record.has(Feats.LIST[i].id)).size(), feats.size()]
	_tabs[Tab.STATS].text = "Statistics"
	_tabs[Tab.FRIENDS].text = "Friends"
	_tabs[Tab.FUSIONS].text = "Fusion book %d of %d" % [known.size(), Cards.FUSIONS.size()]
	pick_one(_tabs, to)
	UiLook.clear(_page_box)
	var pages := 1
	if to == Tab.STATS:
		_page_box.add_child(_stats())
	elif to == Tab.FRIENDS:
		pages = maxi(1, ceili(ui.record.friends.list.size() / float(FRIENDS)))
		_page = clampi(page, 0, pages - 1)
		_page_box.add_child(_friends())
	else:
		var each := COLUMNS * ROWS
		var all := feats.size() if to == Tab.FEATS else Cards.FUSIONS.size()
		pages = ceili(all / float(each))
		_page = clampi(page, 0, pages - 1)
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		for i in range(_page * each, mini(all, (_page + 1) * each)):
			grid.add_child(_feat(Feats.LIST[feats[i]]) if to == Tab.FEATS else _fusion(i, known.has(i)))
		_page_box.add_child(grid)
	for c: Control in [_less, _where, _more]:
		c.visible = pages > 1
	_where.text = "Page %d of %d" % [_page + 1, pages]
	_less.disabled = _page == 0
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
	var lines: Array[Label] = [_small(Feats.text(f))]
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
		["Adventures finished", _share(r.count("quest_won"), r.count("quest_runs"))],
		["Quickest adventure", _time(r.count("quest_best")) if r.count("quest_best") else "None yet"],
		["Different bosses beaten", _share(r.sets.foes.size(), Bosses.LIST.size())],
	], 0))
	side.add_child(UiLook.label("With friends", UiLook.HEAD, UiLook.ON_PANEL, UiLook.HEADING))
	var some := func(what: String, text: String) -> String:
		var f := r.friends.most(what)
		return text % [f.name, f[what]] if f else "None yet"
	side.add_child(_table([
		["Your favourite class", _name(Cards.LIST, r.favourite("classes"))],
		["Played against most", some.call("matches", "%s, %d")],
		["Fizzled by you most", some.call("kills", "%s, %d times")],
		["Fizzled you most", some.call("deaths", "%s, %d times")],
		["Your longest run against one friend", some.call("best", "%s, %d wins")],
		["Best teammate", some.call("with_won", "%s, %d wins")],
	], 0))
	return row


# --- friends ---

func _friends() -> Control:
	var all := ui.record.friends.list.duplicate()
	if all.is_empty():
		var mid := CenterContainer.new()
		mid.add_child(UiLook.wrapped(UiLook.label("Play online, and everyone you meet gets a card here: who leads, who is on a run and which class they like.", UiLook.HEAD, UiLook.ON_PANEL), 620))
		return mid
	all.reverse()  # whoever you met last first
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for f in all.slice(_page * FRIENDS, (_page + 1) * FRIENDS):
		grid.add_child(_friend(f))
	return grid


func _friend(f: Dictionary) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = FRIEND
	box.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, Vector2(14, 8), 10, 3))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	box.add_child(col)
	var width := FRIEND.x - 36
	var top := HBoxContainer.new()
	col.add_child(top)
	var who := UiLook.label(f.name, UiLook.HEAD, UiLook.INK, UiLook.HEADING)
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(who)
	top.add_child(UiLook.label(_when(f.last), UiLook.SMALL, UiLook.INK))

	var score := HBoxContainer.new()
	col.add_child(score)
	for side in [["You", f.wins, HORIZONTAL_ALIGNMENT_LEFT], ["Them", f.lost, HORIZONTAL_ALIGNMENT_RIGHT]]:
		var words := [UiLook.label(str(side[1]), 34, UiLook.INK, UiLook.HEADING), UiLook.label(side[0], UiLook.SMALL, UiLook.INK, UiLook.HEAVY)]
		if side[2] == HORIZONTAL_ALIGNMENT_RIGHT:
			var gap := Control.new()
			gap.size_flags_horizontal = SIZE_EXPAND_FILL
			score.add_child(gap)
			words.reverse()
		for l in words:
			score.add_child(l)
	col.add_child(_tug(f.wins, f.lost))
	var run := ("%s won the last %d" % ["You" if f.run > 0 else "They", absi(f.run)]) if absi(f.run) >= Friends.RUN else ""
	col.add_child(UiLook.short(UiLook.label(run if run else ("Matches won against each other" if f.matches else "No match finished yet"), 14, (UiLook.GOOD if f.run > 0 else UiLook.BAD) if run else UiLook.INK, UiLook.HEAVY), width))
	var likes := Friends.favourite(f)
	var lines: Array[Array] = [["Fizzles", "You %d, them %d" % [f.kills, f.deaths]]]
	lines.append(["Favourite class", _name(Cards.LIST, likes)])
	if f["with"]:
		lines.append(["Won as a team", _share(f.with_won, f["with"])])
	if f.evenings > 1:
		lines.append(["Evenings", str(f.evenings)])
	for l in lines:
		var line := HBoxContainer.new()
		var what := UiLook.label(l[0], 14, UiLook.INK)
		what.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(what)
		line.add_child(UiLook.label(l[1], 14, UiLook.INK, UiLook.HEAVY))
		col.add_child(line)
	return box


## Whose side the matches are on, as a bar in two colours.
func _tug(mine: int, theirs: int) -> Control:
	var bar := HBoxContainer.new()
	bar.custom_minimum_size.y = 10
	bar.add_theme_constant_override("separation", 2)
	for side in [[mine, UiLook.MAIN], [theirs, UiLook.PANEL_LOW]]:
		if side[0] or mine + theirs == 0:
			var part := ColorRect.new()
			part.color = side[1] if mine + theirs else UiLook.PAPER_LOW
			part.size_flags_horizontal = SIZE_EXPAND_FILL
			part.size_flags_stretch_ratio = maxf(1.0, side[0])
			bar.add_child(part)
	return bar


static func _when(last: int) -> String:
	if last == 0:  # from before the game kept it
		return ""
	var away: int = Time.get_time_zone_from_system().bias * 60
	var days := floori((Time.get_unix_time_from_system() + away) / 86400.0) - floori((last + away) / 86400.0)
	return "today" if days <= 0 else ("yesterday" if days == 1 else "%d days ago" % days)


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
