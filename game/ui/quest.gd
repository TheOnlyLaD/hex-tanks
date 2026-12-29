class_name UiQuest
extends Control
## The solo adventure between battles: the map of the run, picking an upgrade or a treasure, and how the run went.
## It shows one Dictionary, see show_view(), and says what was picked through Ui's quest_ signals.

const SAFE := 0.7          ## Seconds before a pick counts, so shooting at the end of a battle never makes one.
const WIDE := 1190.0
const PICKS := {"scrap": "Give one away", "toss": "Throw one in", "copy": "Copy an upgrade", "rare": "Pick a special upgrade", "class": "Pick a class"}

var ui: Ui
var _page: VBoxContainer
var _look_up: PanelContainer  # says that Tab explains what you carry
var _trail: UiTrail
var _hint: Label
var _go: Button
var _hand: Array[UiCard] = []
var _ways: Array[Button] = []  # what to do about a surprise
var _numbers: Array[Label] = []
var _levels: Array[Button] = []
var own: Control           ## what you carry, along the bottom. A hint takes its place while it shows
var _open := 0.0
var _picked := false


func _ready() -> void:
	add_child(UiLook.shade(0.86))
	_page = VBoxContainer.new()
	_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_page)
	UiLook.fill(_page)
	UiLook.keep_inside(_page, _page, Vector2(0.5, 0), Vector2(0, 694))
	_page.offset_top = 18
	_look_up = UiLook.tag("", UiLook.PAPER, 14)
	add_child(_look_up)
	_look_up.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_look_up.grow_vertical = GROW_DIRECTION_BEGIN
	_look_up.offset_left = 16
	_look_up.offset_top = -14
	_look_up.offset_bottom = -14
	_page.offset_bottom = -8


func _process(dt: float) -> void:
	if visible:
		_open += dt


## What `view` holds:
## at          "map", "cards", "treasure", "event", "won" or "lost"
## chapters    [{name, place, boss}], chapter: which one this is
## stops       this chapter's columns, each an Array of kinds (UiStop.KINDS) to choose from. taken: what was picked so far, as places or kinds
## hearts, max_hearts
## cards       positions in Cards.LIST, finds: treasure ids. offer: the same, to pick from
## rules       house rules that hold in this chapter
## rerolls     how often the offer can still be swapped
## stats       [[words, value]] for the end of a run
## text        a line under the title
## pick        what a pick is for: "scrap", "copy", "toss", "rare" and "class" have titles of their own
## event       {id, title, do: [{say, gives}]} for a surprise, whose text is `text`
## trouble     steps of extra trouble. beaten: {name, left}, who won the last lost battle and with how much health, 0 to 1
func show_view() -> void:
	_open = 0.0
	_picked = false
	_trail = null
	_go = null
	_look_up.visible = false
	own = null
	_hand.clear()
	_ways.clear()
	_numbers.clear()
	_levels.clear()
	UiLook.clear(_page)
	_page.alignment = BoxContainer.ALIGNMENT_CENTER if ui.quest_view.get("at", "") in ["won", "lost"] else BoxContainer.ALIGNMENT_BEGIN
	match ui.quest_view.get("at", ""):
		"map": _map()
		"cards", "treasure": _offer()
		"event": _event()
		"won", "lost": _summary()


# --- the map ---

func _map() -> void:
	var v := ui.quest_view
	var chapter := _chapter()
	_head("Chapter %d: %s" % [v.get("chapter", 0) + 1, chapter.get("name", "")])
	_page.add_child(_chapters())
	var stops: Array = v.get("stops", [])
	var now: Array = stops[v.get("taken", []).size()] if v.get("taken", []).size() < stops.size() else []
	_trail = UiTrail.new(v, UiLook.PLACES.get(chapter.get("place", ""), UiLook.PAPER_LOW), Vector2(WIDE, 356), not ui.pad.active)
	_trail.size_flags_horizontal = SIZE_SHRINK_CENTER
	_trail.pointed.connect(_tell)
	_trail.chosen.connect(func(k): ui.quest_chosen.emit(k))
	_page.add_child(_trail)
	_hint = UiLook.label("", UiLook.TEXT, UiLook.PAPER, UiLook.HEAVY)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	row.custom_minimum_size.y = 60
	_page.add_child(row)
	row.add_child(_hint)
	_hint.text = str(v.get("text", ""))
	if now.size() == 1:
		if _hint.text == "":
			_tell(now[0])
		_go = UiLook.button(ui, "", pick.bind(0), "MainButton", false)
		row.add_child(_go)
	elif _hint.text == "":
		_hint.text = "Choose where to go next."
	for b in _trail._buttons:
		b.mouse_entered.connect(func(): ui.ui_sound.emit("hover"))
		b.pressed.connect(func(): ui.ui_sound.emit("quest_step"))
	_owned()
	show_keys()


func _tell(kind: String) -> void:
	_hint.text = "%s: %s" % [UiStop.title(kind) if kind != "boss" else _chapter().get("boss", "Boss"), UiStop.about(kind)]


func _chapter() -> Dictionary:
	var all: Array = ui.quest_view.get("chapters", [])
	var i: int = ui.quest_view.get("chapter", 0)
	return all[i] if i < all.size() else {}


## All chapters in a row: beaten, here, still to come.
func _chapters() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var all: Array = ui.quest_view.get("chapters", [])
	var here: int = ui.quest_view.get("chapter", 0)
	var won: bool = ui.quest_view.get("at", "") == "won"
	for i in all.size():
		var piece := PanelContainer.new()
		piece.mouse_filter = MOUSE_FILTER_IGNORE
		piece.custom_minimum_size.x = (WIDE - 10.0 * (all.size() - 1)) / all.size()
		var s := UiLook.box(UiLook.PLACES.get(all[i].get("place", ""), UiLook.PAPER), 0, Vector2(10, 3), 10, 3)
		var beaten := i < here or won
		if i == here and not won:
			UiLook.rim(s, UiLook.HOT, 3.0)
		elif not beaten:
			piece.modulate = Color(0.62, 0.62, 0.62)
		piece.add_theme_stylebox_override("panel", s)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -2)
		piece.add_child(col)
		col.add_child(UiLook.short(UiLook.label("%d. %s" % [i + 1, all[i].get("name", "")], 18, UiLook.INK, UiLook.HEADING), piece.custom_minimum_size.x - 34))
		col.add_child(UiLook.short(UiLook.label(("%s beaten" if beaten else "Boss: %s") % all[i].get("boss", ""), 14, UiLook.INK, UiLook.HEAVY), piece.custom_minimum_size.x - 34))
		row.add_child(piece)
	return row


# --- picking a card or a treasure ---

func _offer() -> void:
	var v := ui.quest_view
	var treasure: bool = v.at == "treasure"
	var rule: bool = not treasure and not v.offer.is_empty() and Cards.LIST[v.offer[0]].kind == "rule"
	_head(PICKS.get(v.get("pick", ""), "Pick a treasure" if treasure else ("Pick a house rule" if rule else "Pick an upgrade")))
	var text: String = v.get("text", "")
	if text == "":
		text = "It holds for you and for your enemies." if rule else "You keep it for the whole run." if treasure else "It stays on your tank for the whole run."
	_hint = UiLook.label(text, UiLook.TEXT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page.add_child(_hint)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26 if v.offer.size() < 5 else 12)
	row.custom_minimum_size.y = UiCard.SIZE.y + 24
	_page.add_child(row)
	for i in v.offer.size():
		var card: UiCard = UiFind.new(v.offer[i]) if treasure else UiCard.new(v.offer[i])
		if not treasure and not rule and v.get("pick", "") != "scrap":
			card.compare(v.get("cards", []), v.get("rules", []), Custom.plain(), v.get("finds", []))
		if not treasure and v.get("pick", "") != "scrap":
			card.tries = [v.get("cards", []), Custom.plain(), ui.my_colour]
		card.focus_mode = FOCUS_NONE
		card.modulate.a = 0.0
		card.pressed.connect(pick.bind(i))
		card.mouse_entered.connect(func(): ui.ui_sound.emit("hover"))
		_hand.append(card)
		var spot := Control.new()
		spot.custom_minimum_size = UiCard.SIZE
		spot.size_flags_vertical = SIZE_SHRINK_CENTER
		spot.add_child(card)
		row.add_child(spot)
		var t := card.create_tween()
		t.tween_interval(0.12 * i)
		t.tween_callback(func(): ui.ui_sound.emit("deal"))
		t.tween_property(card, "modulate:a", 1.0, 0.08)
		t.parallel().tween_property(card, "position:y", 0.0, 0.3).from(90.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var left: int = v.get("rerolls", 0)
	if left > 0:
		var swap := UiLook.button(ui, "Swap these for others (%d left)" % left, _swap, "", false)
		swap.size_flags_horizontal = SIZE_SHRINK_CENTER
		_page.add_child(swap)
	if treasure:
		ui.ui_sound.emit("quest_chest")
	_owned()
	show_keys()


func _swap() -> void:
	if not _picked:
		ui.quest_reroll.emit()


# --- a surprise ---

func _event() -> void:
	var what: Dictionary = ui.quest_view.get("event", {})
	_head(what.get("title", "Surprise"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	row.custom_minimum_size.y = UiCard.SIZE.y + 24
	_page.add_child(row)
	var art := Control.new()
	art.custom_minimum_size = Vector2(430, 268)
	art.size_flags_vertical = SIZE_SHRINK_CENTER
	art.mouse_filter = MOUSE_FILTER_IGNORE
	var shown := UiArt.picture("event_" + str(what.get("id", "")))
	art.material = UiArt.redrawn(shown)
	art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.draw.connect(func():
		art.draw_style_box(UiLook.box(UiLook.PAPER, 0, Vector2.ZERO, 14, 3), Rect2(Vector2.ZERO, art.size))
		if shown:
			var room := art.size - Vector2(20, 20)
			var want := room / maxf(room.x / shown.get_width(), room.y / shown.get_height())
			art.draw_texture_rect_region(shown, Rect2(Vector2(10, 10), room), Rect2((shown.get_size() - want) / 2.0, want)))
	row.add_child(art)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	row.add_child(col)
	col.add_child(UiLook.wrapped(UiLook.label(ui.quest_view.get("text", ""), 22, UiLook.PAPER, UiLook.HEAVY), 640))
	for i in what.get("do", []).size():
		var b := UiLook.button(ui, "", pick.bind(i), "", false)
		b.custom_minimum_size = Vector2(640, 70)
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		var inside := HBoxContainer.new()
		inside.mouse_filter = MOUSE_FILTER_IGNORE
		inside.add_theme_constant_override("separation", 14)
		b.add_child(inside)
		UiLook.fill(inside)
		inside.offset_left = 18
		var number := UiLook.label("", 26, UiLook.INK, UiLook.HEADING)
		number.custom_minimum_size.x = 22
		inside.add_child(number)
		_numbers.append(number)
		var words := VBoxContainer.new()
		words.mouse_filter = MOUSE_FILTER_IGNORE
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", -3)
		inside.add_child(words)
		words.add_child(UiLook.label(what.do[i].say, 22, UiLook.INK, UiLook.HEADING))
		words.add_child(UiLook.label(what.do[i].gives, UiLook.TEXT, UiLook.INK))
		_ways.append(b)
		col.add_child(b)
	ui.ui_sound.emit("quest_open")
	_owned()
	show_keys()


## A stop, a card, a treasure or what to do about a surprise, by its place.
func pick(i: int) -> void:
	if _open < SAFE or _picked or ui.peek.visible:
		return
	if _trail:
		if i < _trail.options():
			if _go:
				_go.disabled = true
			_picked = true
			ui.ui_sound.emit("quest_step")
			_trail.go(i)
	elif i < _ways.size():
		_picked = true
		for k in _ways.size():
			_ways[k].disabled = true
			if k != i:
				_ways[k].modulate.a = 0.35
		var t := create_tween()
		t.tween_interval(0.25)
		t.tween_callback(func(): ui.quest_chosen.emit(i))
	elif i < _hand.size():
		_picked = true
		ui.ui_sound.emit("pick")
		for k in _hand.size():
			if k != i:
				create_tween().tween_property(_hand[k], "modulate:a", 0.25, 0.2)
			_hand[k].disabled = true
		var t := create_tween()
		t.tween_property(_hand[i], "scale", Vector2.ONE * 1.12, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.3)
		t.tween_callback(func(): ui.quest_chosen.emit(i))


## Space and Enter: the big button, if there is one.
func go_on() -> void:
	if _go and not _go.disabled and _open >= SAFE and not ui.peek.visible:
		_go.pressed.emit()


func show_keys() -> void:
	var by_pad := ui.pad.active
	(_look_up.get_node("Text") as Label).text = "Hold %s: what yours do" % ui.key_names.peek
	for i in _hand.size():
		_hand[i].key = "" if by_pad else str(i + 1)
		_hand[i].build()
	for i in _numbers.size():
		_numbers[i].text = "" if by_pad else str(i + 1)
	if _trail:
		for i in _trail._buttons.size():
			_trail._buttons[i].key = "" if by_pad or _trail.options() == 1 else str(i + 1)
			_trail._buttons[i].queue_redraw()
	if _go and _trail:
		_go.text = "Go (%s)" % (ui.pad.label("a") if by_pad else "Space")


# --- the end of a run ---

func _summary() -> void:
	var v := ui.quest_view
	var won: bool = v.at == "won"
	var title := UiLook.shout("You finished the adventure!" if won else "The run is over", 64, UiLook.HOT if won else Color.WHITE)
	_page.add_child(title)
	var text: String = v.get("text", "")
	if text == "" and not won:
		text = "You made it to chapter %d: %s." % [v.get("chapter", 0) + 1, _chapter().get("name", "")]
		if v.get("beaten", {}):
			text += " %s %s." % [v.beaten.name, Quest.close_call(v.beaten.left)]
	if won and v.get("trouble", 0) < Quest.TROUBLE.size():
		text = ("Extra trouble is open now. " if v.get("trouble", 0) == 0 else "The next step is open now. ") + "%s: %s" % [Quest.TROUBLE[v.get("trouble", 0)].name, Quest.TROUBLE[v.get("trouble", 0)].text]
	elif won:
		text = "With all the extra trouble there is. There is nothing left to throw at you."
	if text:
		var l := UiLook.label(text, 20, UiLook.PAPER, UiLook.HEAVY)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_page.add_child(l)
	_page.add_child(_chapters())
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	_page.add_child(row)
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(470, 250)
	row.add_child(left)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 5)
	left.add_child(lines)
	for s in v.get("stats", []):
		var line := HBoxContainer.new()
		var what := UiLook.label(str(s[0]), 20, UiLook.ON_PANEL, UiLook.HEAVY)
		what.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(what)
		line.add_child(UiLook.label(str(s[1]), 22, UiLook.ON_PANEL, UiLook.HEADING))
		lines.add_child(line)
	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(WIDE - 490, 250)
	row.add_child(right)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	right.add_child(col)
	for part in [["Your tank at the end", v.get("cards", [])], ["Treasures", v.get("finds", [])]]:
		if part[1].is_empty():
			continue
		col.add_child(UiLook.label(part[0], 20, UiLook.ON_PANEL, UiLook.HEADING))
		var tags := _tags()
		tags.alignment = FlowContainer.ALIGNMENT_BEGIN
		col.add_child(tags)
		if part[0] == "Treasures":
			_show_finds(tags, part[1], WIDE - 540)
		else:
			UiLook.show_cards(tags, part[1], WIDE - 540, 4, 99, UiLook.ON_PANEL)
	_page.add_child(UiTrouble.new(ui, UiLook.PAPER, true))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_page.add_child(foot)
	for i in Sim.SKILLS.size():
		var b := UiLook.button(ui, Sim.SKILLS[i].name, _level.bind(i), "", false)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		_levels.append(b)
		foot.add_child(b)
	UiSheet.pick_one(_levels, ui.options.bots)
	_go = UiLook.button(ui, "New run", func(): ui.quest_again.emit(), "MainButton", false)
	foot.add_child(_go)
	foot.add_child(UiLook.button(ui, "Main menu", func(): ui.leave_pressed.emit(), "", false))
	ui.ui_sound.emit("quest_won" if won else "quest_over")
	title.modulate.a = 0.0
	create_tween().tween_property(title, "modulate:a", 1.0, 0.25)


## How hard the next run will be.
func _level(i: int) -> void:
	ui.options.set_bots(i)
	UiSheet.pick_one(_levels, i)


# --- shared by the pages ---

## The title, with this chapter's house rule and the hearts at the right.
func _head(text: String) -> void:
	var v := ui.quest_view
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = WIDE
	row.size_flags_horizontal = SIZE_SHRINK_CENTER
	_page.add_child(row)
	var title := UiLook.shout(text, UiLook.TITLE, UiLook.HOT)
	row.add_child(title)
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(gap)
	if v.get("trouble", 0):
		var more := UiLook.tag("Trouble %d" % v.trouble, UiLook.BAD, UiLook.TEXT, Color.WHITE)
		more.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(more)
	for r in v.get("rules", []):
		var t := UiLook.tag("House rule: " + Cards.LIST[r].name, UiLook.KINDS.rule, UiLook.TEXT, Color.WHITE)
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		t.tooltip_text = Cards.LIST[r].text
		t.mouse_filter = MOUSE_FILTER_PASS
		row.add_child(t)
	if v.has("hearts"):
		row.add_child(UiHearts.new(v.hearts, v.get("max_hearts", v.hearts), 34.0))


func _tags() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 4)
	f.alignment = FlowContainer.ALIGNMENT_CENTER
	f.size_flags_horizontal = SIZE_SHRINK_CENTER
	return f


## What you carry: treasures in gold, then cards.
func _owned() -> void:
	var cards: Array = ui.quest_view.get("cards", [])
	var finds: Array = ui.quest_view.get("finds", [])
	_look_up.visible = not (cards.is_empty() and finds.is_empty())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.custom_minimum_size.y = 64
	_page.add_child(box)
	own = box
	if finds:
		var row := _tags()
		box.add_child(row)
		_show_finds(row, finds, 990.0)
	if cards:
		var row := _tags()
		box.add_child(row)
		UiLook.show_cards(row, cards, 990.0, 1 if finds else 2)


func _show_finds(into: HFlowContainer, finds: Array, width: float) -> void:
	into.custom_minimum_size.x = width
	for id in finds:
		var t := UiLook.tag(UiFind.info(id).name, UiLook.TIERS.rare, 16)
		t.tooltip_text = UiFind.info(id).text
		t.mouse_filter = MOUSE_FILTER_PASS
		into.add_child(t)
