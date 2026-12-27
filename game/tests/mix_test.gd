extends Node
## Plays the whole game, pictures and sounds included, with cards, rules, maps, modes and looks nobody would think of putting
## together, and leaves at awkward moments. The soak test does the same for the rules alone.
## godot --headless --fixed-fps 60 --path . res://tests/mix_test.tscn -- [seed] [games]
## run_all.sh also looks for script errors in what it prints.

var game: Node
var wrong := 0
var seen := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var from := int(args[0]) if args else 1
	var games := int(args[1]) if args.size() > 1 else 5
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await _frames(30)
	var before := 0
	for i in games:
		seed(from + i)
		await _game(i)
		game._to_menu("")
		await _frames(20)
		check("nobody left on the floor after game %d" % i, game.tanks.is_empty() and game.podium == null)
		if i == 0:  # by now everything that is made once has been made
			before = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var after := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	check("no parts pile up (%d, then %d)" % [before, after], after < before + 250)
	check("no parts are forgotten (%d)" % Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) < 20)
	print("events seen: %s" % ", ".join(seen.keys()))
	print("%d wrong" % wrong)
	get_tree().quit(1 if wrong else 0)


func check(what: String, good: bool) -> void:
	print(("ok    " if good else "WRONG ") + what)
	wrong += int(not good)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _game(number: int) -> void:
	game.ui.look = Looks.surprise()
	game._alone("Tester")
	var s: Sim = game.sim
	s.set_mode(number % Modes.LIST.size())
	if number % 2:
		var custom := Custom.normal()
		for r in Custom.ROWS:
			custom[r.id] = r.values.pick_random()
		s.set_custom(custom)
	while s.tanks.size() < 4:
		s.add("bot%d" % randi(), "Bot", true)
	await _frames(20)
	game._start()
	for r in 5:
		_wild(s)
		note("mode %s, map %s, rules %s, cards %s" % [Modes.LIST[s.mode].id, Maps.LIST[s.map].name, _ids(s.rules), s.tanks.map(func(p): return _ids(p.cards))])
		await _until(Sim.Ph.FIGHT, 400)
		for f in 420:
			if s.ph != Sim.Ph.FIGHT:
				break
			_play(s)
			if f == 200:
				game.ui.pause.toggle()
				_theme()
				await _frames(5)
				game.ui.pause.toggle()
			await get_tree().process_frame
		if number == 1 and r == 2:  # walks out in the middle of a fight
			return
		_finish(s)
		await _until(Sim.Ph.DRAFT, 400)
		if number == 2 and r == 2:  # and here while choosing a card
			return
		s.start_round()
	s.target = 1
	s.extra = 0
	for i in 3:
		if s.ph == Sim.Ph.WIN:
			break
		await _until(Sim.Ph.FIGHT, 400)
		_finish(s, 0)  # always the same one, or three rounds may not be enough
		await _until(Sim.Ph.WIN, 400)
	check("game %d reaches the podium" % number, s.ph == Sim.Ph.WIN and game.podium != null)
	await _frames(60)
	_theme()
	await _frames(60)
	s.keep_playing()
	await _until(Sim.Ph.FIGHT, 1200)
	check("and can be played on", s.ph == Sim.Ph.FIGHT and game.podium == null)


func note(text: String) -> void:
	print("      " + text)


func _theme() -> void:
	game.ui.options.set_theme(Style.OFFERED.pick_random())


func _ids(cards: Array) -> Array:
	return cards.map(func(c): return Cards.LIST[c].id)


func _until(ph: int, most: int) -> void:
	for i in most:
		if game.sim.ph == ph:
			return
		_play(game.sim)
		await get_tree().process_frame


## The player's own tank does something at random.
func _play(s: Sim) -> void:
	for e in s.events:
		seen[Sim.Ev.keys()[e[1]]] = true
	var me: Sim.Tank = s.by_colour(game.me)
	if me:
		me.bot = true


## Only the first tank of the winning side is left.
## A random tank wins the round, or the one at `who`.
func _finish(s: Sim, who := -1) -> void:
	if s.ph != Sim.Ph.FIGHT:
		return
	var best := s.tanks[who if who >= 0 else randi() % s.tanks.size()]
	if Modes.hat_mode(s.mode):
		best.worn = Modes.HAT.hold
		return
	for p in s.tanks:
		if p != best and not s.mates(p, best):
			for i in 9:  # spare wizards
				p.bubble = false
				s._hurt(p, 9999.0, best)


func _wild(s: Sim) -> void:
	var ups := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind != "rule")
	var laws := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind == "rule")
	laws.shuffle()
	s.rules = laws.slice(0, Cards.MAX_RULES)
	for p in s.tanks:
		p.cards = []
		for i in randi_range(4, Cards.MAX_UPGRADES):
			var c: int = ups.pick_random()
			if p.cards.count(c) < (1 if Cards.LIST[c].get("once", false) else Cards.MAX_COPIES):
				p.cards.append(c)
	s.map = randi() % Maps.LIST.size()
	s._place()
	s._seat()
	s._set_out_hat()
