extends SceneTree
## Plays whole solo adventures with no graphics, with a bot in the player's seat.
## Run: godot --headless -s tests/quest_test.gd [-- runs [level]]. More runs also say how hard each stop is.

var bad := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args else 4
	var level := int(args[1]) if args.size() > 1 else 1
	_pieces()
	_choices()
	_play_on()
	var won := 0
	var ends := {}
	var fights := {}
	var time := 0.0
	for i in runs:
		var sim := QuestSim.new()
		sim.news.connect(func(what, _facts):
			if what in ["battle", "lost_battle"]:
				var key := "%d %s" % [sim.run.chapter + 1, sim.stop]
				var f: Array = fights.get(key, [0, 0])
				f[0 if what == "battle" else 1] += 1
				fights[key] = f)
		sim.begin("Tester", 1)
		_run(sim, level)
		won += int(sim.at == "won")
		time += sim.run.seconds
		if sim.at != "won":
			ends[sim.run.chapter + 1] = ends.get(sim.run.chapter + 1, 0) + 1
	print("won %d of %d, over in chapter %s, %.1f minutes of fighting each" % [won, runs, ends, time / runs / 60.0])
	var keys := fights.keys()
	keys.sort()
	for k in keys:
		print("   %-9s won %3d%% of %d" % [k, 100 * fights[k][0] / (fights[k][0] + fights[k][1]), fights[k][0] + fights[k][1]])
	print("problems %d" % bad)
	quit(1 if bad else 0)


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


## The data fits together.
func _pieces() -> void:
	var wrong := []
	for c in Quest.CHAPTERS:
		if Bosses.at(c.boss) < 0 or Maps.solo(c.place, "boss").is_empty() or Maps.solo(c.place, "fight").is_empty():
			wrong.append(c.name)
		for f in c.foes:
			if f.name.length() > 12:
				wrong.append(f.name)
			for id in f.cards:
				if Cards.at(id) < 0 or Cards.LIST[Cards.at(id)].kind == "rule":
					wrong.append("%s: %s" % [f.name, id])
	check("chapters name real bosses, maps and cards %s" % [wrong], wrong.is_empty())
	check("a line of numbers for every chapter", Quest.STAGES.size() == Quest.CHAPTERS.size() and Quest.CROWD.size() == Quest.CHAPTERS.size())
	check("a crowd fits in the arena", Quest.STAGES.all(func(s): return s.boss.helpers <= Sim.MAX_PLAYERS - 2))
	check("paths end in a boss", Quest.path().all(func(c): return c[-1] == ["boss"] and c[0] == ["fight"]))


## What winning and losing give.
func _choices() -> void:
	var sim := _fresh()
	check("a run begins with a treasure", sim.at == "treasure" and sim.offer.size() == 3 and sim.view().at == "treasure")
	check("a pick out of range does nothing", not sim.pick(3) and not sim.pick(-1) and sim.at == "treasure")
	sim.pick(0)
	check("then the map", sim.at == "map" and sim.offer == ["fight"] and sim.run.finds.size() == 1)
	sim.pick(0)
	check("a first battle against one", sim.at == "battle" and sim.tanks.size() == 2 and sim.ph == Sim.Ph.COUNT and sim.view().is_empty())
	_end_battle(sim, true)
	check("won: an upgrade", sim.at == "cards" and sim.run.battles == 1 and sim.tanks.size() == 1)
	sim.pick(1)
	check("the tank has it, and the map moves on", sim.you.cards.size() >= 1 and sim.at == "map" and sim.run.taken.size() == 1)
	var hearts: int = sim.run.hearts
	sim.run.path[0][1] = ["fight", "rest"]
	sim._next()
	sim.pick(0)
	_end_battle(sim, false)
	check("lost: a heart less, an upgrade, and the same stop again", sim.run.hearts == hearts - 1 and sim.at == "cards")
	sim.pick(0)
	check("same stop", sim.at == "map" and sim.offer == ["fight", "rest"])
	var again := QuestSim.new()
	again.begin("Tester", 1, sim.run.duplicate(true))
	again.pick(0)
	check("fought again, its foes are tired", again.run.tries == 1 and again.at == "battle")
	sim.pick(1)
	check("passed by, they aren't", sim.run.tries == 0)
	check("a rest gives the heart back", sim.run.hearts == hearts and sim.at == "map" and sim.offer == ["boss"])
	sim.pick(0)
	check("the boss is a boss", sim.boss == sim.tanks[1].c and sim.tanks[1].s.r > sim.you.s.r)
	_end_battle(sim, true)
	var seen := []
	while sim.at != "map":
		seen.append(sim.at)
		sim.pick(0)
	check("a boss gives a treasure and a rule %s" % [seen], seen == ["treasure", "cards"] and sim.rules.size() == 1 and sim.run.chapter == 1)
	sim.run.finds.append("coin")
	sim.pick(0)
	_end_battle(sim, true)
	check("a swap deals other cards, once", sim.run.swaps == 1 and sim.reroll() and not sim.reroll() and sim.offer.size() >= 3)
	sim.run.hearts = 1
	sim.pick(0)
	sim.run.path[1][1] = ["fight"]
	sim._next()
	sim.pick(0)
	_end_battle(sim, false)
	check("no hearts left: over", sim.at == "lost" and not sim.pick(0) and sim.view().stats.size() > 3)
	sim = _fresh()
	sim.run.todo = []
	sim.run.chapter = Quest.CHAPTERS.size() - 1
	sim.run.taken = sim.run.path[-1].slice(0, -1).map(func(_c): return 0)
	sim._next()
	sim.pick(0)
	check("a helper is on the boss's side", sim.tanks.size() < 3 or (sim.mates(sim.tanks[1], sim.tanks[2]) and not sim.mates(sim.you, sim.tanks[2])))
	_end_battle(sim, true)
	check("the last boss ends the run", sim.at == "won")


## A saved run goes on where it was.
func _play_on() -> void:
	var sim := _fresh()
	sim.pick(0)
	sim.pick(0)
	_end_battle(sim, true)
	var saved: Dictionary = bytes_to_var(var_to_bytes(sim.run))
	var next := QuestSim.new()
	check("a saved run fits", QuestSim.fits(saved) and not QuestSim.fits({}) and not QuestSim.fits(null))
	next.begin("Tester", 1, saved)
	check("the same cards are on offer", next.at == "cards" and next.offer == sim.offer)
	next.pick(0)
	check("and it goes on", next.at == "map" and next.run.battles == 1)
	# From before Cheap Walls was taken out of the game: once as the rule of the run, once on offer.
	var out := Cards.at("crumble")
	saved = bytes_to_var(var_to_bytes(sim.run))
	saved.rule = "crumble"
	next = QuestSim.new()
	check("a run saved with a rule that is gone still fits", QuestSim.fits(saved))
	next.begin("Tester", 1, saved)
	check("and goes on without it", next.run.rule == "" and next.rules.is_empty() and next.at == "cards" and next.offer == sim.offer)
	saved = bytes_to_var(var_to_bytes(sim.run))
	saved.todo = ["rule"]
	saved.offer = [out, Cards.at("ice"), Cards.at("fog")]
	next = QuestSim.new()
	next.begin("Tester", 1, saved)
	check("three others instead of a pick with it", next.at == "cards" and next.offer.size() == 3 and next.offer.all(func(c): return Cards.laws().has(c)))


func _fresh() -> QuestSim:
	var sim := QuestSim.new()
	sim.begin("Tester")
	return sim


func _end_battle(sim: QuestSim, win: bool) -> void:
	while sim.ph != Sim.Ph.FIGHT:
		sim.step(1.0 / 60.0)
	for p in sim.tanks:
		if (p == sim.you) != win:
			p.lives = 0
			p.alive = false
	var i := 0
	while sim.at == "battle" and i < 600:
		sim.step(1.0 / 60.0)
		i += 1
	if i >= 600:
		check("a battle ends", false)


func _run(sim: QuestSim, level: int) -> void:
	sim.you.bot = true
	sim.you.skill = level
	var steps := 0
	while not sim.at in ["won", "lost"]:
		if sim.at != "battle":
			if not sim.pick(sim.bot_choice()):
				check("a bot can choose at %s" % sim.at, false)
				return
			steps = 0
		sim.step(1.0 / 60.0)
		steps += 1
		if steps > 60 * 180:
			check("a battle ends within three minutes (map %d, %s)" % [sim.map, sim.stop], false)
			return
