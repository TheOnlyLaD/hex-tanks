class_name UiPeek
extends Control
## Held open with Tab: the house rules and what everyone's cards and your treasures do, for looking up what just hit you. It only shows things.
## A game played alone waits meanwhile, see Ui.stopped().

const WIDE := 1216.0
const TALL := 676.0
const GAP := 12
const PAD := Vector2(14, 10)

var ui: Ui
var _col: VBoxContainer
var _drawn := 0


func _ready() -> void:
	var shade := UiLook.shade(0.8)
	shade.mouse_filter = MOUSE_FILTER_IGNORE  # online the fight goes on, and so does casting
	add_child(shade)
	var mid := CenterContainer.new()
	mid.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(mid)
	UiLook.fill(mid)
	_col = VBoxContainer.new()
	_col.mouse_filter = MOUSE_FILTER_IGNORE
	_col.add_theme_constant_override("separation", GAP)
	mid.add_child(_col)


## Asked every frame rather than on the key's release, which never comes if the window loses the keyboard first.
func _process(_dt: float) -> void:
	visible = _held() and ui.can_peek()
	if visible:
		refresh()


func _held() -> bool:
	if ui.pad.active:
		return Input.is_joy_button_pressed(ui.pad.device, JOY_BUTTON_BACK)
	return Input.is_physical_key_pressed(KEY_TAB) and not Input.is_key_pressed(KEY_ALT)


func refresh() -> void:
	var key := hash([ui.roster, ui.my_colour, ui.snap.get("twist", -1)])
	if key == _drawn:
		return
	_drawn = key
	UiLook.clear(_col)
	var tall := TALL
	var rules: Array = ui.roster.rules
	var twist: int = ui.snap.get("twist", -1)
	var many := rules.size() + int(twist >= 0)
	if many:
		var row := _row()
		var most := 0.0
		if twist >= 0:
			var ahead := Twists.ahead(ui.roster.players, ui.mode())
			var words := Twists.text(twist, ui.player(ahead).get("name", "Someone") if ahead >= 0 else "Someone")
			_add(_box(row, _wide(many)), Twists.LIST[twist].name + ", this round only", words, UiLook.HOT, _inside(many))
			most = _height(words, _inside(many))
		for r in rules:
			var box := _box(row, _wide(many))
			_add(box, Cards.LIST[r].name, Cards.LIST[r].text, UiLook.KINDS.rule, _inside(many))
			most = maxf(most, _height(Cards.LIST[r].text, _inside(many)))
		tall -= most + PAD.y * 2.0 + GAP
	var players: Array = ui.roster.players.duplicate()
	players.sort_custom(func(a, b): return a.c == ui.my_colour and b.c != ui.my_colour)  # yours first
	var finds: Array = ui.roster.get("quest", {}).get("finds", [])
	var boxes := players.size() + (1 if finds else 0)
	var row := _row()
	for p in players:
		_player(_box(row, _wide(boxes)), p, _inside(boxes), tall - PAD.y * 2.0)
		if p.c == ui.my_colour and finds:
			_finds(_box(row, _wide(boxes)), finds, _inside(boxes), tall - PAD.y * 2.0)


## One player's cards: fusions and the newest cards with what they do, and only the names of whatever doesn't fit.
func _player(box: VBoxContainer, p: Dictionary, wide: float, tall: float) -> void:
	var who := UiLook.tag(p.name + (" (you)" if p.c == ui.my_colour else ""), UiLook.player(p.c), 20)
	who.size_flags_horizontal = SIZE_SHRINK_BEGIN
	UiLook.short(who.get_node("Text"), wide - 24.0)
	box.add_child(who)
	var cards := Cards.held_by(p)
	if cards.is_empty():
		box.add_child(UiLook.label("No upgrades yet", UiLook.SMALL, UiLook.INK))
		return
	var list := []
	var left := cards.duplicate()
	for f in Cards.fusions(cards):
		list.append([Cards.FUSIONS[f].name, Cards.FUSIONS[f].text, UiLook.HOT])
		for id in Cards.FUSIONS[f].need:
			left = left.filter(func(c): return c != Cards.at(id))
	left.reverse()
	var is_class := func(c): return Cards.LIST[c].has("becomes")  # it says the most about a tank, so it comes first
	left = left.filter(is_class) + left.filter(func(c): return not is_class.call(c))
	var first: int = p.cards[0] if Custom.began(ui.roster.get("custom", Custom.plain()), p.cards) else -1
	for c in left:
		var n := left.count(c)
		var card: Dictionary = Cards.LIST[c]
		var one := [card.name + (" x%d" % n if n > 1 else ""), Cards.text(c, c == first), UiLook.HOT if card.has("becomes") else UiLook.KINDS[card.kind]]
		if not one in list:
			list.append(one)
	_list(box, list, wide, tall)


func _finds(box: VBoxContainer, finds: Array, wide: float, tall: float) -> void:
	var title := UiLook.tag("Your treasures", UiLook.HOT, 20)
	title.size_flags_horizontal = SIZE_SHRINK_BEGIN
	box.add_child(title)
	var list := finds.map(func(id): return [UiFind.info(id).name, UiFind.info(id).text, UiLook.HOT])
	list.reverse()
	_list(box, list, wide, tall)


## Each of `list` is [name, text, colour].
func _list(box: VBoxContainer, list: Array, wide: float, tall: float) -> void:
	tall -= 40.0 + 84.0  # the title, and three rows of short ones
	var rest: HFlowContainer = null
	for one in list:
		tall -= _height(one[1], wide) + box.get_theme_constant("separation")
		if tall >= 0.0:
			_add(box, one[0], one[1], one[2], wide)
			continue
		if not rest:
			rest = HFlowContainer.new()
			rest.custom_minimum_size.x = wide
			rest.add_theme_constant_override("h_separation", 5)
			rest.add_theme_constant_override("v_separation", 4)
			box.add_child(rest)
		rest.add_child(_name(one[0], one[2], 14))


func _add(box: VBoxContainer, title: String, text: String, colour: Color, wide: float) -> void:
	var one := VBoxContainer.new()
	one.add_theme_constant_override("separation", 1)
	box.add_child(one)
	var name_tag := _name(title, colour, 16)
	name_tag.size_flags_horizontal = SIZE_SHRINK_BEGIN
	one.add_child(name_tag)
	one.add_child(UiLook.wrapped(UiLook.label(text, UiLook.SMALL, UiLook.INK, UiLook.HEAVY), wide))


func _name(text: String, colour: Color, size_: int) -> Control:
	return UiLook.tag(text, colour, size_, UiLook.INK if colour == UiLook.HOT else Color.WHITE)


## Room that _add() takes for a text.
func _height(text: String, wide: float) -> float:
	return 32.0 + UiLook.HEAVY.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide, UiLook.SMALL).y


func _wide(count: int) -> float:
	return minf(400.0, (WIDE - GAP * (count - 1)) / count)


func _inside(count: int) -> float:
	return _wide(count) - PAD.x * 2.0


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", GAP)
	_col.add_child(row)
	return row


func _box(row: HBoxContainer, wide: float) -> VBoxContainer:
	var box := PanelContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.custom_minimum_size.x = wide
	box.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, PAD, 10, 3))
	row.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	box.add_child(col)
	return col
