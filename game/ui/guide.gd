class_name UiGuide
extends Control
## "How to play": the controls, how a match goes, every mode, and what the cards mean. From the title and the menu during a game.
## A new mode shows up by itself with its lobby text. Give it a longer line in MODES if it needs one.

enum Tab { BASICS, MODES, CARDS }

const TABS := ["Basics", "Modes", "Cards and fusions"]
const SIZE := Vector2(1000, 474)
## By mode id, on top of the text in Modes.LIST.
const MODES := {
	"solo": "Win two rounds to score a point. Cards come after each point.",
	"teams": "The winners vote on one rule. The losers each get an upgrade. Bots fill empty seats.",
	"chaos": "Every round scores a point, so cards come after every round too.",
	"boss": "The boss is slower but far tougher. Outlive everyone and you stay the boss.",
	"hat": "Your time adds up over the round. The hat slows you down, and you drop it when you fizzle. Fizzled tanks come back.",
}
const PAIR := ["split", "homing"]   ## The fusion shown as the example.

var ui: Ui
var _tabs: Array[Button] = []
var _body: MarginContainer
var _practice: Button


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
	for i in TABS.size():
		_tabs.append(UiLook.button(ui, TABS[i], turn_to.bind(i), "", false))
		row.add_child(_tabs[i])
	_body = MarginContainer.new()
	_body.custom_minimum_size = SIZE
	col.add_child(_body)
	row = HBoxContainer.new()
	col.add_child(row)
	row.add_child(UiLook.button(ui, "Back", close, "", false))
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(gap)
	_practice = UiLook.button(ui, "Play the practice round", func(): ui.learn_pressed.emit(ui.menu._named()), "MainButton", false)
	row.add_child(_practice)


func open(tab := Tab.BASICS) -> void:
	_practice.visible = ui.in_menu
	turn_to(tab)
	visible = true


func close() -> void:
	visible = false


func turn_to(tab: Tab) -> void:
	for i in _tabs.size():
		_tabs[i].theme_type_variation = "OnButton" if i == tab else ""
	UiLook.clear(_body)
	_body.add_child([_basics, _modes, _cards][tab].call())


# --- basics ---

func _basics() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var k := ui.key_names
	var left := _sheet(row, "Your tank", 484)
	for line in [
		["Drive", k.drive, "Keep moving. Lava closes in on long rounds."],
		["Cast", k.cast, "Aim, then cast. Bolts bounce off walls."],
		["Ward", k.ward, "Press just before a bolt hits to send it back."],
		["Hop", k.hop, "Jump over walls and bolts. Land on tanks to hurt them."],
		["Taunt", k.taunt, "Does nothing useful. Do it anyway."],
	]:
		var r := HBoxContainer.new()
		var name_col := VBoxContainer.new()
		name_col.add_theme_constant_override("separation", 0)
		name_col.custom_minimum_size.x = 130
		name_col.add_child(UiLook.label(line[0], 20, UiLook.INK, UiLook.HEADING))
		name_col.add_child(UiLook.wrapped(UiLook.label(line[1], UiLook.SMALL, UiLook.INK, UiLook.HEAVY), 130))
		r.add_child(name_col)
		r.add_child(_words(line[2], 300))
		left.add_child(r)
	var right := _sheet(row, "A match", 484)
	for line in [
		["1", "Be the last tank standing to win the round."],
		["2", "Win two rounds to score a point."],
		["3", "Whoever scores makes a rule for everyone. Up to %d rules count at once, then the oldest drops out." % Cards.MAX_RULES],
		["4", "Everyone else picks an upgrade. It stays on their tank for the whole match."],
		["5", "The first to reach the points the host chose wins the match."],
	]:
		var r := HBoxContainer.new()
		var n := UiLook.tag(line[0], UiLook.HOT, 20)
		n.custom_minimum_size.x = 38
		n.size_flags_vertical = SIZE_SHRINK_CENTER
		r.add_child(n)
		r.add_child(_words(line[1], 385))
		right.add_child(r)
	right.add_child(_words("Chaos, Boss fight and Golden Hat score every round.", 440, UiLook.SMALL))
	return row


# --- modes ---

func _modes() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	for m in Modes.LIST:
		var box := _paper(Vector2(12, 7))
		box.size_flags_vertical = SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		box.add_child(row)
		var title := UiLook.label(m.name, 24, UiLook.INK, UiLook.HEADING)
		title.custom_minimum_size.x = 170
		row.add_child(title)
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", 0)
		row.add_child(words)
		words.add_child(UiLook.label(m.text, UiLook.TEXT, UiLook.INK, UiLook.HEAVY))
		if MODES.has(m.id):
			words.add_child(_words(MODES[m.id], 750, 16))
		col.add_child(box)
	return col


# --- cards ---

func _cards() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var kinds := _sheet(row, "Three kinds of card", 484)
	for line in [["spell", "Changes the bolts you cast."], ["part", "Bolts onto your tank."], ["rule", "Changes the game for everyone."]]:
		kinds.add_child(_explain(UiLook.tag(UiLook.KIND_NAMES[line[0]], UiLook.KINDS[line[0]], 17, Color.WHITE), line[1]))
	var marks := _sheet(row, "What the marks mean", 484)
	marks.add_child(_explain(UiTrade.new(true, "Green"), "What you gain."))
	marks.add_child(_explain(UiTrade.new(false, "Red"), "What it costs you."))
	var tiers := HBoxContainer.new()
	tiers.add_theme_constant_override("separation", 4)
	for t in UiLook.TIER_NAMES:
		tiers.add_child(UiLook.tag(UiLook.TIER_NAMES[t], UiLook.TIERS[t], UiLook.SMALL))
	marks.add_child(_explain(tiers, "Turn up less often."))

	var box := _paper(Vector2(16, 10))
	box.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(box)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 8)
	box.add_child(all)
	all.add_child(UiLook.label("Fusions", UiLook.HEAD, UiLook.INK, UiLook.HEADING))
	var sum := HBoxContainer.new()
	sum.add_theme_constant_override("separation", 14)
	all.add_child(sum)
	var fusion: Dictionary = Cards.FUSIONS.filter(func(f): return f.need == PAIR)[0]
	sum.add_child(_picture(PAIR[0], Cards.LIST[Cards.at(PAIR[0])].name))
	sum.add_child(_sign("+"))
	sum.add_child(_picture(PAIR[1], Cards.LIST[Cards.at(PAIR[1])].name))
	sum.add_child(_sign("="))
	sum.add_child(_picture("fuse_%s_%s" % PAIR, fusion.name))
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_child(_words("Some pairs of upgrades fuse into something much stronger. A yellow strip on a card says it completes one.", 270, 16))
	side.add_child(_words("Your first can come with your %dth upgrade." % Cards.FUSION_AT, 270, 16))
	sum.add_child(side)
	all.add_child(_words("There are %d to find. The fusion book under Achievements keeps the ones you've made." % Cards.FUSIONS.size(), 940, 16))
	return col


func _explain(mark: Control, text: String) -> Control:
	var r := HBoxContainer.new()
	var hold := HBoxContainer.new()
	hold.custom_minimum_size.x = 160
	mark.size_flags_vertical = SIZE_SHRINK_CENTER
	hold.add_child(mark)
	r.add_child(hold)
	r.add_child(_words(text, 280))
	return r


func _picture(id: String, title: String) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var art := TextureRect.new()
	art.texture = UiArt.picture(id)
	art.material = UiArt.redrawn(art.texture)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(187, 120)
	col.add_child(art)
	var l := UiLook.label(title, UiLook.TEXT, UiLook.INK, UiLook.HEADING)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	return col


func _sign(text: String) -> Label:
	var l := UiLook.label(text, 40, UiLook.INK, UiLook.HEADING)
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	return l


# --- pieces ---

func _paper(pad: Vector2) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, pad, 10, 3))
	return box


## A titled sheet of paper. Returns the column to fill.
func _sheet(into: Control, title: String, width: float) -> VBoxContainer:
	var box := _paper(Vector2(16, 10))
	box.custom_minimum_size.x = width
	into.add_child(box)
	var col := VBoxContainer.new()
	box.add_child(col)
	col.add_child(UiLook.label(title, UiLook.HEAD, UiLook.INK, UiLook.HEADING))
	return col


func _words(text: String, width: float, size := UiLook.TEXT) -> Label:
	var l := UiLook.wrapped(UiLook.label(text, size, UiLook.INK), width)
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	l.add_theme_constant_override("line_spacing", -2)
	return l
