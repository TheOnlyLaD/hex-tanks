extends Node
## A second game must begin like the first one on a freshly opened copy: no rules, cards, treasures, broken walls or anything else left over.
## Plays short, messy games in every mode and with every house rule, then starts another in every way there is.
## godot --headless --fixed-fps 60 --path . res://tests/clean_test.tscn

## What may differ in a match played with the same tanks once more. Everything else a Sim or a Tank holds must be as good as new.
const LASTS: Array[String] = ["t", "tm", "events", "map", "map_bag", "boss", "boss_kind", "hat_home", "hat_at", "goals_seen", "balls", "pot", "broken", "fused", "potato_t", "swap_t", "_ev_id", "_bolt_id", "_flags", "_paths", "_paths_of", "_boss_trick", "_hunt_turn", "_hunt_last", "_boss_beat", "_boss_turn", "hat_t", "reveal", "read_t", "slow_t", "_plain", "_dice",
	"id", "name", "pos", "home", "vel", "hop_vel", "h", "aim", "trail_at", "safe", "s", "hp", "size", "cards", "look", "mind", "move", "want_aim", "fire", "shots", "wards", "hops", "taunts", "taunt_kind", "taunt_t", "spot", "breath", "used_shots", "used_wards", "used_hops", "used_taunts", "ack", "ack_t", "bot_t", "move_t", "wobble", "struck_t", "rival", "asked"]
const MESS: Array[String] = ["glue", "itch", "frost", "mines", "decoy", "gnome", "puff", "muddle", "bubble", "vanish", "lap", "sticky", "kick"]

var game: Node
var bad := 0


func _ready() -> void:
	seed(3)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await _frames(10)
	var rules := Cards.laws()
	for m in Modes.LIST.size():
		_same_tanks_again(m, rules)
	for way in ["title", "lobby", "again"]:
		for i in range(0, rules.size(), Cards.MAX_RULES):
			await _next_game(way, i / Cards.MAX_RULES % Modes.LIST.size(), rules.slice(i, i + Cards.MAX_RULES))
	await _adventure()
	print("problems: ", bad)
	get_tree().quit(1 if bad else 0)


func _ok(what: String, good: bool, detail: Variant = "") -> void:
	if not good:
		bad += 1
	print("%s %s %s" % ["ok   " if good else "WRONG", what, "" if good else detail])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(ph: int) -> void:
	for i in 1200:
		if game.sim.ph == ph:
			return
		await get_tree().process_frame


# --- the rules of the game alone ---

func _new_sim(mode: int) -> Sim:
	var s := Sim.new()
	s.set_mode(mode)
	for i in maxi(3, Modes.seats(mode)):
		s.add("bot%d" % i, "Bot %d" % i, true)
	return s


## Every variable of a match that starts after a messy one, next to those of a match that is the first.
func _same_tanks_again(mode: int, rules: Array) -> void:
	var left := {}
	for i in range(0, rules.size(), Cards.MAX_RULES):
		for lobby in [true, false]:
			var s := _new_sim(mode)
			s.start_match()
			s.rules = rules.slice(i, i + Cards.MAX_RULES)
			for p in s.tanks:
				p.cards = MESS.map(func(id): return Cards.at(id))
			s.start_round()
			for k in 60 * 9:
				s.step(1.0 / 60.0)
			s.broken = 0xffff
			if lobby:
				s.to_lobby()
			else:
				s.ph = Sim.Ph.WIN
			var new := _new_sim(mode)
			for q in [s, new]:
				q.start_match()
				if q.broken != Maps.doors_down(q.map) and not q.has("hole"):
					left["broken walls"] = true
				q.map = 0  # and which map comes up is luck, with its goal
				q.plain = 0
				q._set_out_goal()
			for p in s.tanks:
				if p.cards.size() != 1 + Modes.LIST[mode].cards:  # a starter, and what the mode gives
					left["old cards"] = true
			for q in [s, new]:  # what each was dealt is luck
				for p in q.tanks:
					p.cards = []
				q._place()
			for v in _differ(s, new):
				left[v] = true
			for p in s.tanks:
				for v in _differ(p, new.by_colour(p.c)):
					left["tank " + v] = true
	_ok("%s: nothing is left of a match when the same tanks start another" % Modes.LIST[mode].name, left.is_empty(), left.keys())


func _differ(a: Object, b: Object) -> Array:
	var out := []
	for v in a.get_property_list():
		if v.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not v.name in LASTS and not v.name == "tanks" and str(a.get(v.name)) != str(b.get(v.name)):
			out.append(v.name)
	return out


# --- the whole game ---

func _next_game(way: String, mode: int, rules: Array) -> void:
	game._alone("Tester")
	game.sim.set_mode(mode)
	await _frames(3)
	game._start()
	var s: Sim = game.sim
	s.rules = rules.duplicate()
	for p in s.tanks:
		p.cards = MESS.map(func(id): return Cards.at(id))
	s.start_round()
	await _until(Sim.Ph.FIGHT)
	await _frames(60)
	_ok("the screen shows the rules in play", rules.all(func(r): return _shown().has(Cards.LIST[r].name)), _shown())
	s.broken = 0xff
	await _frames(5)
	match way:
		"title":
			game._to_menu("")
			await _frames(3)
			game._alone("Tester")
			await _frames(3)
			game._start()
		"lobby":
			s.to_lobby()
			await _frames(3)
			game._start()
		"again":
			s.ph = Sim.Ph.WIN
			await _frames(3)
			game._start()
	await _begins_clean("%s, %s after %s" % [way, Modes.LIST[mode].name, rules.map(func(r): return Cards.LIST[r].id)])
	game._to_menu("")
	await _frames(3)


func _begins_clean(what: String) -> void:
	var s: Sim = game.sim
	await _frames(2)
	_ok("%s: no rules" % what, s.rules.is_empty() and game.roster.rules.is_empty(), s.rules)
	s.map = 0
	s.broken = 0
	s._place()
	s._seat()
	await _until(Sim.Ph.FIGHT)
	await _frames(5)
	_ok("%s: none on the screen either" % what, _shown().is_empty(), _shown())
	for i in 30:
		s._chip(Maps.solids(0, 0, 0.0)[0], s.tanks[0])
	_ok("%s: walls hold" % what, s.broken == 0)
	_ok("%s: every wall is there to see" % what, game.arena._walls.all(func(w): return w.visible))


## The names of the house rules at the bottom of the screen.
func _shown() -> Array:
	return game.ui.hud._rules.find_children("*", "Label", true, false).map(func(l): return l.text)


## From a match into the adventure, from a run into a new one, and back into a match.
func _adventure() -> void:
	game.ui.learned = true
	game._practice("Tester")
	game.sim.rules = [Cards.at("wind")]
	game.sim.start_round()
	await _until(Sim.Ph.FIGHT)
	await _frames(5)
	game._to_menu("")
	for way in ["a match", "a run"]:
		game._quest("Tester", true)
		await _frames(3)
		if game.story:
			game.story.skip()
			await _frames(3)
		var q: QuestSim = game.sim
		_ok("an adventure after %s starts with nothing" % way, q.run.cards.is_empty() and q.run.finds.is_empty() and q.run.rule == "" and q.you.cards.is_empty(), q.run)
		q.finds = []
		q._fight_at("fight")
		await _begins_clean("adventure after %s" % way)
		q.run.rule = "wind"
		q.run.cards = MESS.duplicate()
		q.run.finds = ["clock", "puppet", "wasps"]
		q._fight_at("fight")
		await _until(Sim.Ph.FIGHT)
		await _frames(60)
		_ok("its rule is on the screen", _shown().has(Cards.LIST[Cards.at("wind")].name), _shown())
	game._to_menu("")
	await _frames(3)
	game._practice("Tester")
	await _begins_clean("a match after an adventure")
	_ok("and it knows no treasures", not game.sim is TreasureSim)
