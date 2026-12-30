class_name UiGuide
extends UiSheet
## "How to play": the controls, how a match goes, every mode, and what the cards mean. From the title and the menu during a game.
## A new mode shows up by itself with its lobby text. Give it a longer line in MODES if it needs one.

enum Tab { BASICS, MODES, CARDS, ADVENTURE, BOSSES }

const TABS := ["Basics", "Modes", "Cards and fusions", "Adventure", "Bosses"]
const ADVENTURE := [
	"Start with one treasure. It works for the whole run.",
	"Choose your stops on the map. Each of the five chapters ends with a boss.",
	"Win a battle to pick an upgrade. You keep them all.",
	"Beat a boss to make a house rule for the next chapter.",
	"Lose a battle and you lose a heart, get an upgrade and try again. With no hearts left, the run is over.",
]
const STOPS := [
	["fight", "Fizzle everyone to win an upgrade."],
	["tough", "One strong tank. Win a treasure too."],
	["contest", "Get to the goal first. Win a special upgrade."],
	["rest", "A heart back, or an upgrade if none is lost."],
	["treasure", "Choose one of three, without a fight."],
	["event", "Something odd, and a choice to make."],
	["boss", "Win a treasure, a heart and a house rule."],
]
const SIZE := Vector2(1000, 474)
## By mode id, on top of the text in Modes.LIST.
const MODES := {
	"solo": "Two round wins score a point, or three in a duel. Cards come after each point.",
	"teams": "Each of you can be brought back once a round. The winners vote on one rule. The losers each get an upgrade. Bots fill empty seats.",
	"chaos": "Every round after the first has a twist, like Tiny Table or One More Go. Only one house rule counts at a time.",
	"boss": "A different boss each round, with an attack of its own. Hunters free each other from parcels and catch crates together. Outlive everyone and you stay the boss. Two round wins score a point.",
	"hat": "Your time adds up over the round. The hat slows you down, and you drop it when you fizzle. Fizzled tanks come back.",
	"ball": "Bolts, bumps and landings push it. Two spills close a cauldron. Fizzled tanks come back. More balls come in later.",
}
const PAIR := ["split", "homing"]   ## The fusion shown as the example.

var _tabs: Array[Button] = []
var _body: MarginContainer
var _practice: Button


func _ready() -> void:
	build("How to play")
	for i in TABS.size():
		_tabs.append(tab(TABS[i], turn_to.bind(i)))
	_body = MarginContainer.new()
	_body.custom_minimum_size = SIZE
	body.add_child(_body)
	foot.alignment = BoxContainer.ALIGNMENT_END
	_practice = UiLook.button(ui, "Play the practice round", func(): ui.learn_pressed.emit(ui.menu._named()), "MainButton", false)
	foot.add_child(_practice)


func open(at := Tab.BASICS) -> void:
	_practice.visible = ui.in_menu
	turn_to(at)
	super()


func turn_to(to: Tab) -> void:
	pick_one(_tabs, to)
	UiLook.clear(_body)
	_body.add_child([_basics, _modes, _cards, _adventure, _bosses][to].call())


# --- basics ---

func _basics() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var k := ui.key_names
	var left := _sheet(row, "Your tank", 484)
	for line in [
		["Drive", k.drive, "Keep moving. Lava closes in on long rounds."],
		["Cast", k.cast, "Aim, then cast. Bolts bounce off walls and knock enemy bolts out of the air."],
		["Ward", k.ward, "Press just before a bolt hits to send it back."],
		["Hop", k.hop, "Jump over walls and bolts. Land on tanks to hurt them."],
		["Look up", "Hold " + k.peek, "What everyone's cards and the house rules do."],
		["Talk", "Hold %s, or %s" % [k.talk, k.taunt], "Say something to everyone. %s marks a spot for teammates." % k.mark],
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
		["2", "Win two rounds for a point, or three in a duel."],
		["3", "Whoever scores makes a rule for everyone, or throws one out. Up to %d count at once, then the oldest drops out." % Cards.MAX_RULES],
		["4", "Everyone else picks an upgrade. It stays on their tank for the whole match."],
		["5", "Some upgrades are classes. Your class unlocks cards that only it can get, and you can have one."],
		["6", "The first to reach the points the host chose wins the match."],
	]:
		right.add_child(_step(line[0], line[1]))
	right.add_child(_words("Golden Hat and Cauldron Ball score every round.", 440, UiLook.SMALL))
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
	var kinds := _sheet(row, "Kinds of card", 484)
	for line in [["spell", "Changes the bolts you cast."], ["part", "Bolts onto your tank."], ["rule", "Changes the game for everyone."]]:
		kinds.add_child(_explain(UiLook.tag(UiLook.KIND_NAMES[line[0]], UiLook.KINDS[line[0]], 17, Color.WHITE), line[1]))
	kinds.add_child(_explain(UiLook.tag("Class", UiLook.HOT, 17), "Changes how your whole tank plays."))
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
	side.add_child(_words("Some pairs of upgrades fuse into something much stronger. The strip on a card says when it completes one, and what you get.", 270, 16))
	side.add_child(_words("Your first can come with your %dth upgrade, or your %drd when two of you play." % [Cards.FUSION_AT, Cards.DUEL_FUSION_AT], 270, 16))
	sum.add_child(side)
	all.add_child(_words("There are %d to find. The fusion book under Achievements keeps the ones you've made." % Cards.FUSIONS.size(), 940, 16))
	return col


# --- adventure ---

func _adventure() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var left := _sheet(row, "A run", 484)
	left.add_child(_words("You alone, against wizards and their bosses.", 440, UiLook.SMALL))
	for i in ADVENTURE.size():
		left.add_child(_step(str(i + 1), ADVENTURE[i]))
	var right := _sheet(row, "Stops on the map", 484)
	for stop in STOPS:
		right.add_child(_explain(UiLook.tag(UiStop.KINDS[stop[0]][0], UiLook.HOT, 18), stop[1]))
	return row


# --- bosses ---

func _bosses() -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	var met := Quest.CHAPTERS.map(func(c): return Bosses.LIST[Bosses.at(c.boss)])  # in the order you meet them
	for b in met + Bosses.LIST.filter(func(b): return not met.has(b)):
		var box := _paper(Vector2(12, 6))
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		box.size_flags_vertical = SIZE_EXPAND_FILL
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 0)
		box.add_child(col)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		top.add_child(UiLook.label(b.name, 21, UiLook.INK, UiLook.HEADING))
		var chapter := Quest.CHAPTERS.find_custom(func(c): return c.boss == b.id)
		if chapter >= 0:
			top.add_child(UiLook.tag("Chapter %d" % (chapter + 1), UiLook.HOT, UiLook.SMALL))
		col.add_child(top)
		col.add_child(_words(ui.hints.text("boss_" + b.id), 455, 16))
		grid.add_child(box)
	return grid


func _step(number: String, text: String) -> Control:
	var r := HBoxContainer.new()
	var n := UiLook.tag(number, UiLook.HOT, 20)
	n.custom_minimum_size.x = 38
	n.size_flags_vertical = SIZE_SHRINK_CENTER
	r.add_child(n)
	r.add_child(_words(text, 385))
	return r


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
	box.size_flags_horizontal = SIZE_EXPAND_FILL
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
