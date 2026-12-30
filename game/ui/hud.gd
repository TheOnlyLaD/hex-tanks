class_name UiHud
extends Control
## On screen while playing: scores along the top, house rules along the bottom, your own ward and hop, and round banners.

var ui: Ui
var _chips: HBoxContainer
var _rules: HBoxContainer
var _dials: HBoxContainer
var _drive: UiDial           # these two only for someone new
var _cast: UiDial
var _ward: UiDial
var _hop: UiDial
var _banner: Label
var _under: Label
var _mid: VBoxContainer       # holds those two
var _low: Label
var _replay: PanelContainer
var _bonks: PanelContainer   # hits of a fizzled player who throws things from the sidelines
var _bonks_shown := -1
var _hurry: PanelContainer   # the bots are finishing the round at a higher speed
var _boss: VBoxContainer      # the adventure's boss: name and health
var _boss_name: Label
var _boss_bar: Control
var _boss_left := -1.0
var _key := 0
var _alive_key := 0
var _said := ""
var _point_told := []      # who could win the match in the round before, so only news gets the big banner
var _worn := {}              # colour slot -> a bar, in Golden Hat and Cauldron Ball
var _goal := false           # this round has a goal of its own
var spots := {}              ## colour slot -> where that player's name is
var _known: Array = []       # rules before the newest one
var _over: Label             # a few words above the banner: what sort of round this is
var _also: Label             # under the yellow line: a second thing to know, smaller
var _look_up: Control        # says which key tells what the rules do
var _new_rule := -1
var _old_rule := -1          # one the last winner threw out, or that the new one pushed out
var _told := {}              # hint about a map -> the round it was given in
var _twist := -1             # the one on the tag at the bottom
var objective := UiObjective.new()  ## what to do, under the scores


func _ready() -> void:
	_chips = HBoxContainer.new()
	_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_chips)
	_chips.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_chips.offset_top = 10
	_rules = HBoxContainer.new()
	_rules.alignment = BoxContainer.ALIGNMENT_CENTER
	_rules.add_theme_constant_override("separation", 8)
	add_child(_rules)
	_rules.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_rules.grow_vertical = GROW_DIRECTION_BEGIN
	_rules.offset_top = -10
	_rules.offset_bottom = -10
	UiLook.keep_inside(_chips, _chips, Vector2(0.5, 0))
	UiLook.keep_inside(_rules, _rules, Vector2(0.5, 1), Vector2(900, 0))
	_dials = HBoxContainer.new()
	add_child(_dials)
	_dials.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_dials.grow_vertical = GROW_DIRECTION_BEGIN
	_dials.offset_left = 16
	_dials.offset_bottom = -12
	_drive = UiDial.new("Drive")
	_cast = UiDial.new("Cast")
	_ward = UiDial.new("Ward")
	_hop = UiDial.new("Hop")
	_dials.add_child(_drive)
	_dials.add_child(_cast)
	_dials.add_child(_ward)
	_dials.add_child(_hop)

	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.mouse_filter = MOUSE_FILTER_IGNORE
	mid.add_theme_constant_override("separation", 8 if UiLook.PAPERCRAFT else 0)
	add_child(mid)
	UiLook.fill(mid)
	_mid = mid
	_banner = UiLook.shout("", 84)
	_under = UiLook.shout("", 28, UiLook.HOT)
	_over = UiLook.shout("", 24)
	_also = UiLook.shout("", 22)
	for l in [_over, _banner, _under, _also]:
		mid.add_child(l)
	_low = UiLook.shout("", 56)
	add_child(_low)
	_low.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_low.grow_horizontal = GROW_DIRECTION_BOTH
	_low.grow_vertical = GROW_DIRECTION_BEGIN
	_low.offset_top = -70
	_low.offset_bottom = -70
	_replay = UiLook.tag("Replay", UiLook.HOT, 22)
	add_child(_replay)
	_replay.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	_replay.position = Vector2(20, 70)
	_replay.visible = false
	_hurry = UiLook.tag("You're out: fast forward", UiLook.HOT, 22)
	add_child(_hurry)
	_hurry.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	_hurry.position = _replay.position
	_hurry.visible = false
	_bonks = UiLook.tag("Bonks: 0", UiLook.HOT, 22)
	add_child(_bonks)
	_bonks.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	_bonks.position = _replay.position
	_bonks.visible = false
	_boss = VBoxContainer.new()
	_boss.add_theme_constant_override("separation", 0)
	add_child(_boss)
	_boss.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_boss.grow_horizontal = GROW_DIRECTION_BOTH
	_boss.offset_top = 48
	_boss_name = UiLook.shout("", 24, UiLook.BAD.lightened(0.45))
	_boss.add_child(_boss_name)
	_boss_bar = Control.new()
	_boss_bar.custom_minimum_size = Vector2(460, 24)
	_boss_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_boss_bar.draw.connect(func():
		var full := Rect2(Vector2.ZERO, _boss_bar.size)
		_boss_bar.draw_style_box(UiLook.box(UiLook.PANEL_LOW, 0, Vector2.ZERO, 9), full)
		_boss_bar.draw_rect(Rect2(5, 5, (full.size.x - 10) * _boss_left, full.size.y - 10), UiLook.BAD.lightened(0.15)))
	_boss.add_child(_boss_bar)
	_boss.visible = false
	objective.ui = ui
	add_child(objective)
	for c in [_chips, _rules, _dials, _boss]:
		c.mouse_filter = MOUSE_FILTER_IGNORE


func reset() -> void:
	_key = 0
	_alive_key = 0
	_said = "?"
	set_replay(false)
	_known = []
	_told = {}
	_new_rule = -1
	_old_rule = -1
	UiLook.clear(_rules)  # a new game has none, and draw_rules() waits for the first


func refresh() -> void:
	var ph := ui.phase()
	var lobby := ph == Sim.Ph.LOBBY
	_chips.visible = not lobby
	_rules.visible = not lobby and ph != Sim.Ph.DRAFT
	if is_instance_valid(_look_up):  # in the fights of a longer match everyone knows, and the floor stays clearer
		_look_up.visible = ph != Sim.Ph.FIGHT or ui.snap.round <= 3
	var key := hash([ui.roster, ui.my_colour])
	if key != _key:
		_key = key
		var rules: Array = ui.roster.rules
		if rules != _known:
			var fresh := rules.filter(func(r): return not _known.has(r))
			_new_rule = fresh[-1] if fresh else -1
			var gone := _known.filter(func(r): return not rules.has(r))
			_old_rule = gone[0] if gone and ui.snap.ph == Sim.Ph.DRAFT else -1
			_known = rules.duplicate()
			draw_rules()
		_alive_key = 0
	if ui.snap.get("twist", -1) != _twist:
		_twist = ui.snap.get("twist", -1)
		draw_rules()
		_alive_key = 0
	var alive := 0
	for t in ui.snap.tanks:
		if t.alive:
			alive |= 1 << t.c
	if ph == Sim.Ph.DRAFT or ph == Sim.Ph.COUNT:
		alive = 255
	if (ui.snap.get("goal", []) != []) != _goal:
		_goal = not _goal
		_alive_key = 0
	if alive != _alive_key:
		_alive_key = alive
		_draw_chips(alive)
	for t in ui.snap.tanks:
		if _worn.has(t.c):
			_worn[t.c].value = t.get("worn", 0.0)
	for q in ui.snap.goal[6] if ui.snap.get("goal", []) else []:
		if _worn.has(q[0]):
			_worn[q[0]].value = q[1] / 200.0
	for q in ui.snap.get("pots", []):
		if _worn.has(q[0]):
			_worn[q[0]].value = 1.0 - q[2] / float(Modes.BALL.spills)

	var mine := ui.tank(ui.my_colour)
	var teach: bool = ui.new_here() and (lobby or ui.snap.round <= 2)
	_dials.visible = not mine.is_empty() and mine.alive and (ph == Sim.Ph.FIGHT or ph == Sim.Ph.COUNT or (lobby and teach))
	if _dials.visible:
		_place_dials(lobby)
		_drive.visible = teach
		_cast.visible = teach
		_drive.show_value(ui.key_names.drive, 1.0)
		_cast.show_value(ui.pad.label("rt") if ui.pad.active else ui.key_names.cast, 1.0)
		var worn: Array = ui.player(ui.my_colour).get("cards", [])
		_ward.rename("Rock %d" % mine.get("rubble", 0) if worn.has(Cards.at("dozer")) else "Shield" if worn.has(Cards.at("castle")) else "Ghosts %d" % mine.get("rubble", 0) if worn.has(Cards.at("hearse")) else ("Surface" if mine.get("streak", 0) else "Dive") if worn.has(Cards.at("sub")) else "Rewind" if worn.has(Cards.at("clock")) else "Ward")
		_hop.rename("Swap" if ui.snap.get("doubles", []).any(func(d): return d.c == ui.my_colour) else "Hop!" if mine.get("stuck", false) else "Hop")
		if worn.has(Cards.at("van")):  # always there: the button works in another way now
			_cast.visible = true
			_cast.rename("Beat x%d" % mine.streak if mine.get("streak", 0) > 1 else "Beat")
		else:
			_cast.rename("Cast")
		_ward.show_value(ui.key_names.ward, 1.0 - mine.ward_cd)
		_hop.show_value(ui.key_names.hop, 1.0 - minf(1.0, mine.hop_cd))
	_draw_boss()
	objective.refresh(_chips.position.y + _chips.size.y * _chips.scale.y if not _boss.visible else _boss.position.y + _boss.size.y)
	if ph != Sim.Ph.OVER:
		set_replay(false)
	_say(ph)


## At the bottom left, but on the right in the lobby, which fills the left side.
func _place_dials(right: bool) -> void:
	_dials.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT if right else PRESET_BOTTOM_LEFT)
	_dials.grow_horizontal = GROW_DIRECTION_BEGIN if right else GROW_DIRECTION_END
	_dials.offset_left = -16 if right else 16
	_dials.offset_right = _dials.offset_left
	_dials.offset_bottom = -12


func set_hurry(on: bool) -> void:
	_hurry.visible = on


## How many tanks I have bonked from the sidelines and how much cheese my mouse has eaten, or -1 while I'm not there. `toward` is how much
## of it counts toward coming back, or -1 if I can't any more.
func set_bonks(n: int, cheese := 0, toward := -1) -> void:
	_bonks.visible = n >= 0 and (n + cheese > 0 or toward >= 0)
	var all := n + cheese * 1000 + (toward + 1) * 1000000
	if n < 0 or all == _bonks_shown:
		return
	_bonks_shown = all
	(_bonks.find_children("*", "Label", true, false)[0] as Label).text = "   ".join((["Cheese: %d of %d" % [toward, Sim.ENOUGH]] if toward >= 0 else ["Cheese: %d" % cheese] if cheese else []) + (["Bonks: %d" % n] if n else []))


func set_replay(on: bool) -> void:
	_replay.visible = on


func _say(ph: int) -> void:
	var big := ""
	var small := ""
	var also := ""
	var over := ""
	var low := ""
	var tint := Color.WHITE
	match ph:
		Sim.Ph.COUNT:
			big = "Round %d" % ui.snap.round
			if _new_rule >= 0:
				small = "New rule: %s. %s" % [Cards.LIST[_new_rule].name, Cards.LIST[_new_rule].text]
				if _old_rule >= 0:
					also = pushed_out(_old_rule, ui.roster)
			elif _old_rule >= 0:
				small = _news()
			elif ui.snap.round == 1:
				small = _first_words()
				if ui.need() > 1:
					also = small
					small = "Be the last %s standing. %s round wins score a point." % ["team" if Modes.teams(ui.mode()) else "one", "Three" if ui.need() == 3 else "Two"]
				if ui.boss() >= 0:  # who that is and what to do comes below
					small = ""
					also = "Two round wins score a point."
			if _twist >= 0:  # everyone has just read the new rule on its card, so its name will do
				over = "Round %d has a twist" % ui.snap.round
				small = Twists.text(_twist, _wanted())
				also = _news()
				big = Twists.LIST[_twist].name + "!"
			if ui.boss() >= 0:
				if not small:
					small = "Outlive everyone to stay the boss." if ui.boss() == ui.my_colour else "%s drives. %s" % [ui.player(ui.boss()).get("name", "Someone"), ui.boss_entry().get("hunt", ui.boss_entry().text)]
				over = "Round %d" % ui.snap.round
				big = ("You are %s!" if ui.boss() == ui.my_colour else "Beware %s!") % ui.boss_entry().name.replace("The ", "the ")
			if ui.can_win:
				var who := _who_can_win()
				if _twist >= 0 or ui.boss() >= 0 or ui.can_win == _point_told:
					over = "Whoever wins this round wins the match" if ui.all_can_win else "Match point for " + who
				else:
					over = "Round %d" % ui.snap.round
					big = "Deciding round!" if ui.all_can_win else "Match point!" if ui.stakes() == Stakes.Stage.POINT else "Showdown!"
					small = "Whoever wins this round wins the match." if ui.all_can_win else "Win this round and you win the match!" if who == "you" else "If %s wins this round, the match is over." % who
					also = _news()
			var job := UiObjective.job(ui)
			if job and _twist < 0:  # the job itself is what everyone has to read, and all other news fits around it
				var round_no := "Round %d" % ui.snap.round
				var news := _news()
				if ui.can_win:
					over = "Whoever wins this round wins the match" if ui.all_can_win else "Match point for %s!  %s" % [_who_can_win(), round_no]
				elif news:
					over = "%s.  %s" % [round_no, news]
				elif ui.snap.round == 1 and ui.need() > 1:
					over = "%s.  %s round wins score a point" % [round_no, "Three" if ui.need() == 3 else "Two"]
				else:
					over = round_no
				big = job[0]
				small = job[1]
				also = news if ui.can_win and news else job[2]
			elif _twist >= 0 and not also and Modes.back(ui.mode()) == 0.0 and ui.boss() < 0:
				also = "Be the last %s standing." % ("team" if Modes.teams(ui.mode()) else "one")
			elif _twist < 0:
				var hint := "" if small and also else _about_map(ui.snap.map)
				if not small:
					small = hint
				elif not also:
					also = hint
		Sim.Ph.OVER:
			_point_told = ui.can_win.duplicate()
			var w := ui.player(ui.snap.winner)
			var team := Modes.side(ui.mode(), ui.snap.winner)
			low = "Nobody wins" if w.is_empty() else ("You win the round" if w.c == ui.my_colour else "%s wins the round" % w.name)
			if not w.is_empty():
				tint = UiLook.player(w.c)
			if team >= 0:
				low = "Your team wins the round" if ui.won(ui.my_colour) else "%s wins the round" % Modes.TEAMS[team].name
				tint = UiLook.side(team)
			if ui.need() > 1 and ui.scored():
				low = low.replace("win the round", "score a point").replace("wins the round", "scores a point")
			if ui.can_win and not w.is_empty():
				var mine: bool = ui.won(ui.my_colour)
				var name: String = Modes.TEAMS[team].name if team >= 0 else w.name
				var end := ui.can_win.has(w.c)
				low = ("You win the match!" if team < 0 else "Your team wins the match!") if mine and end else "%s wins the match!" % name if end else ("You keep the match going!" if team < 0 else "Your team keeps the match going!") if mine else "%s keeps the match going!" % name
			elif ui.boss() >= 0 and not w.is_empty():
				if w.c == ui.boss():
					low = "You squashed them all" if w.c == ui.my_colour else "The boss scores a point" if ui.scored() else "The boss wins the round"
				else:
					low = "You are the next boss!" if w.c == ui.my_colour else "%s is the next boss" % w.name
		Sim.Ph.FIGHT:
			_new_rule = -1
			_old_rule = -1
			if ui.my_colour < 0:
				low = "Watching"
			elif _twist == Twists.at("cold"):
				low = "Wands warm up in %d" % ceili(ui.snap.tm) if ui.snap.tm > 0.0 else ""
			elif Modes.hat_mode(ui.mode()):
				if ui.snap.tm > 0.0 and ui.snap.tm <= 10.0:
					low = "Time's up in %d" % ceili(ui.snap.tm)
			elif Modes.ball_mode(ui.mode()):
				low = _ball_words()
	if ui.roster.has("quest"):
		if ph == Sim.Ph.COUNT:
			big = ui.roster.quest.get("big", big)
			small = ui.roster.quest.get("small", small)
			also = ""
			over = ""
		elif ph == Sim.Ph.OVER:
			low = ui.roster.quest.get("over", low)
	var all := over + big + small + also + low
	if all == _said:
		return
	_said = all
	var place := _banner_place() if big else 0
	_mid.offset_bottom = -size.y * 0.5 if place < 0 else 0.0
	_mid.offset_top = size.y * 0.42 if place > 0 else 0.0
	_banner.text = big
	UiLook.fit(_banner, size.x - 120.0, 84)
	_under.text = small
	_under.visible = small != ""
	_low.text = low
	UiLook.fit(_under, size.x - 120.0, 28)
	for one in [[_over, over, 24], [_also, also, 22]]:
		one[0].text = one[1]
		one[0].visible = one[1] != ""
		UiLook.fit(one[0], size.x - 120.0, one[2])
	UiLook.fit(_low, size.x - 120.0, 56)
	UiLook.tint(_low, tint)
	_low.visible = low != ""
	_banner.visible = big != ""
	var l := _banner if big else _low
	if all:
		l.pivot_offset = l.get_combined_minimum_size() / 2.0
		l.scale = Vector2.ONE * 1.5
		create_tween().tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## One thing to know about the map, and only the first time in a match, so that the banner stays short. A round with a twist has enough to read.
func _about_map(map: int) -> String:
	var all := []
	if Maps.rings(map):
		all.append("Shoot a bell to fire the cannons." if Maps.shoots(map) else "Shoot the bell to move the doors.")
	if Maps.tall(map):
		all.append("Walls with spikes are too high to hop over.")
	if Maps.explosive(map):
		all.append("Kegs explode when a bolt hits them.")
	if Maps.flimsy(map):
		all.append("Some walls here are flimsy: bolts break them.")
	for hint in all:
		if _told.get(hint, ui.snap.round) == ui.snap.round:
			_told[hint] = ui.snap.round
			return hint
	return ""


## How far the banner moves so that it hides as few tanks as possible, and mine least of all: 0 for the middle, -1 up, 1 down.
func _banner_place() -> int:
	var best := 0
	var fewest := 99
	var wide := 520.0 if UiObjective.job(ui) else 330.0  # those are longer
	for place: int in [0, -1, 1]:
		var hides := 0
		for t in ui.snap.tanks:
			if absf(t.x - Sim.W / 2.0) < wide and absf(t.y - Sim.H * (0.5 + 0.32 * place)) < 170.0:
				hides += 3 if t.c == ui.my_colour else 1
		var goal: Array = ui.snap.get("goal", [])
		if goal and not Maps.LIST[ui.snap.map].win.kind in ["paint", "tour", "race"]:  # nor what this map is about
			var at := Vector2(goal[0], goal[1]) if Maps.LIST[ui.snap.map].win.kind != "bells" else Maps.spec(ui.snap.map, goal[3]).at as Vector2
			hides += 3 * int(absf(at.x - Sim.W / 2.0) < wide and absf(at.y - Sim.H * (0.5 + 0.32 * place)) < 130.0)
		var things: PackedInt32Array = ui.snap.mines
		if Modes.hat_mode(ui.mode()) and things.size() > 2 and things[2] >> 3 == Sim.Thing.HAT:
			hides += 3 * int(absf(things[0] - Sim.W / 2.0) < wide and absf(things[1] - Sim.H * (0.5 + 0.32 * place)) < 180.0)
		if hides < fewest:
			fewest = hides
			best = place
	return best


## Everyone who wins the match by winning this round: "you", "Ada", "Ada or you".
func _who_can_win() -> String:
	var names := []
	for c in ui.can_win:
		var team := Modes.side(ui.mode(), c)
		var word: String = "you" if c == ui.my_colour else ui.player(c).get("name", "")
		if team >= 0:
			word = "your team" if ui.my_colour >= 0 and Modes.side(ui.mode(), ui.my_colour) == team else Modes.TEAMS[team].name
		if not names.has(word):
			names.append(word)
	return " or ".join(names)


func _wanted() -> String:
	var c := Twists.ahead(ui.roster.players, ui.mode())
	return "Someone" if c < 0 else ui.player(c).get("name", "")


## Under "Round 1": what is special about your start.
func _ball_words() -> String:
	if ui.snap.tm > 0.0 and ui.snap.tm <= 10.0:
		return "Time's up in %d" % ceili(ui.snap.tm)
	if ui.snap.tm <= 0.0:
		return "Next spill closes! The soup pulls the ball in"
	return ""


func _first_words() -> String:
	var me := ui.me()
	if me.is_empty():
		return ""
	var mate := ui.mate()
	if not mate.is_empty():
		return "You and %s are %s" % [mate.name, Modes.TEAMS[Modes.side(ui.mode(), ui.my_colour)].name]
	var names: Array = me.cards.map(func(c): return Cards.LIST[c].name)
	if names.size() < 2:
		return "You start with %s. %s" % [names[0], Cards.text(me.cards[0], Custom.began(ui.roster.get("custom", Custom.plain()), me.cards))] if names else ""
	return "You start with %s and %s" % [", ".join(names.slice(0, -1)), names[-1]]


## What the last winner did to the house rules, in a few words.
func _news() -> String:
	if _new_rule >= 0:
		return "New rule: %s" % Cards.LIST[_new_rule].name + (", in place of %s" % Cards.LIST[_old_rule].name if _old_rule >= 0 else "")
	return "%s is gone." % Cards.LIST[_old_rule].name if _old_rule >= 0 else ""


## Why a rule went that nobody threw out.
static func pushed_out(rule: int, roster: Dictionary) -> String:
	var most := Custom.most_rules(roster.get("custom", Custom.plain()), roster.mode)
	return "%s drops out: only %s at once." % [Cards.LIST[rule].name, "one rule counts" if most == 1 else "%d rules count" % most]


func draw_rules() -> void:
	UiLook.clear(_rules)
	var many: int = ui.roster.rules.size() + int(_twist >= 0)
	var big := 18 if many < 4 else 16
	if _twist >= 0:
		_rules.add_child(UiLook.tag("This round only: " + Twists.LIST[_twist].name, UiLook.HOT, big))
	for r in ui.roster.rules:
		var t := UiLook.tag(Cards.LIST[r].name, UiLook.KINDS.rule, big, Color.WHITE)
		_rules.add_child(t)
	if many and many < 4:  # beside more there is no room
		_look_up = UiLook.tag("Hold %s: what cards do" % ui.key_names.peek, UiLook.PAPER, 14)
		_rules.add_child(_look_up)


func _draw_chips(alive: int) -> void:
	_worn.clear()
	spots.clear()
	UiLook.clear(_chips)
	if ui.roster.has("quest"):
		_draw_quest()
		return
	if Modes.teams(ui.mode()):
		_draw_teams(alive)
		return
	for p in ui.roster.players:
		var chip := PanelContainer.new()
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		var s := UiLook.box(UiLook.player(p.c), 0, Vector2(9, 1), 10, 3)
		if p.c == ui.my_colour:  # yours has a bright ring
			UiLook.rim(s, UiLook.MINE)
		chip.add_theme_stylebox_override("panel", s)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		chip.add_child(row)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		if Style.MARKS:
			row.add_child(UiMark.new(p.c, 15.0))
		row.add_child(UiLook.short(UiLook.label(p.name, 19, UiLook.INK, UiLook.HEADING), 130.0))
		if p.c == ui.boss():
			row.add_child(UiLook.label("Boss", 15, UiLook.INK, UiLook.HEAVY))
		if _twist >= 0 and Twists.LIST[_twist].id == "wanted" and p.c == Twists.ahead(ui.roster.players, ui.mode()):
			row.add_child(UiLook.label("Wanted", 15, UiLook.INK, UiLook.HEAVY))
		elif ui.can_win.has(p.c) and not ui.all_can_win:
			row.add_child(UiLook.label("Match point", 15, UiLook.INK, UiLook.HEAVY))
		if p.get("away", false):  # a bot drives until they are back
			row.add_child(UiLook.label("Away", 15, UiLook.INK, UiLook.HEAVY))
		if Modes.hat_mode(ui.mode()) or _goal:
			_worn[int(p.c)] = _gold_bar()
			row.add_child(_worn[int(p.c)])
		elif Modes.ball_mode(ui.mode()):
			_worn[int(p.c)] = _gold_bar(Color("8fe04a"))
			row.add_child(_worn[int(p.c)])
		row.add_child(UiPips.new(p.wins, ui.roster.target, ui.toward(p)))
		if not (alive >> int(p.c) & 1):
			chip.modulate.a = 0.45
		spots[int(p.c)] = chip
		_chips.add_child(chip)


## The solo adventure has no scores: where you are, and your hearts.
func _draw_quest() -> void:
	var q: Dictionary = ui.roster.quest
	_chips.add_child(UiLook.tag(q.get("title", ""), UiLook.HOT, 20))
	if q.has("hearts"):
		_chips.add_child(UiHearts.new(q.hearts, q.get("max_hearts", q.hearts), 28.0))


## The boss's name and a long bar at the top, in the adventure and in a boss fight.
func _draw_boss() -> void:
	var quest: bool = ui.roster.has("quest")
	var on: bool = ui.boss() >= 0 and _chips.visible and (ui.boss() != ui.my_colour if quest else ui.phase() in [Sim.Ph.COUNT, Sim.Ph.FIGHT])
	_boss.visible = on
	if on:
		var foe := ui.tank(ui.boss())
		_boss_name.text = ui.player(ui.boss()).get("name", "Boss") if quest else ui.boss_entry().name
		var left: float = clampf(foe.get("hp", 0.0) / maxf(1.0, foe.get("max", 1.0)), 0.0, 1.0) if foe.get("alive", false) else 0.0
		if left != _boss_left:
			_boss_left = left
			_boss_bar.queue_redraw()


## Fills up while its player wears the golden hat. In Cauldron Ball it shows how much soup is left.
func _gold_bar(tint := Color("ffd23f")) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(54, 14)
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	for part in [["background", UiLook.INK], ["fill", tint]]:
		var s := StyleBoxFlat.new()
		s.bg_color = part[1]
		s.set_corner_radius_all(4)
		s.border_color = UiLook.INK
		s.set_border_width_all(2)
		bar.add_theme_stylebox_override(part[0], s)
	return bar


## One piece per team: both names and one shared score.
func _draw_teams(alive: int) -> void:
	for team in Modes.TEAMS.size():
		var chip := PanelContainer.new()
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", UiLook.box(UiLook.side(team), 0, Vector2(9, 3), 10, 3))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		chip.add_child(row)
		var wins := 0
		var toward := 0.0
		var bar := -1  # both have the same
		for p in ui.roster.players:
			if Modes.side(ui.mode(), p.c) != team:
				continue
			wins = p.wins
			toward = ui.toward(p)
			var who := UiLook.who(p.name, p.c, 18)
			UiLook.short(who.get_node("Text"), 150.0 if Style.MARKS else 120.0)
			if p.c == ui.my_colour:
				UiLook.rim(who.get_theme_stylebox("panel"), UiLook.MINE)
			if not (alive >> int(p.c) & 1):
				who.modulate.a = 0.45
			row.add_child(who)
			spots[int(p.c)] = who
			if p.get("away", false):
				row.add_child(UiLook.label("Away", 15, UiLook.INK, UiLook.HEAVY))
			if _goal:
				bar = int(p.c)
		if bar >= 0:
			_worn[bar] = _gold_bar()
			row.add_child(_worn[bar])
		row.add_child(UiPips.new(wins, ui.roster.target, toward))
		_chips.add_child(chip)
