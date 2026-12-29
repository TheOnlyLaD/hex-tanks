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
	_surprises()
	_more_trouble()
	_robbery()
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
	check("paths end in a boss", Quest.path().all(func(c): return c[-1] == ["boss"] and c[0].has("fight")) and Quest.path()[0][0] == ["fight"])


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
	sim.pick(sim.offer.find("fight"))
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


## Every choice at every surprise leads somewhere, for someone who has everything and for someone who has nothing.
func _surprises() -> void:
	var stuck := []
	var kept := []
	var met := {}
	for s in Surprises.LIST:
		if not s.do.any(func(d): return not d.has("needs")):
			stuck.append(s.id)
		if not UiArt.picture("event_" + s.id):
			stuck.append(s.id + " has no picture")
		for rich in [true, false]:
			for k in s.do.size():
				for again in 4:  # some depend on luck
					var sim := _fresh()
					sim.pick(0)
					if rich:
						sim.run.cards = ["wheels", "plate", "bouncy", "rapid"]
						sim.run.finds = ["teapot", "cat"]
						sim.run.hearts = 2
					sim._load_out()
					if not sim._can(s.get("needs", "")):
						continue
					sim.run.event = s.id
					sim.run.seen = [s.id]
					sim.run.todo = ["event"]
					sim.run.taken = [0]
					sim._next()
					var place := sim.offer.find(k)
					if place < 0:
						continue
					met["%s %d" % [s.id, k]] = true
					var before := sim.run.duplicate(true)
					var saved: Dictionary = bytes_to_var(var_to_bytes(sim.run))
					var next := QuestSim.new()
					next.begin("Tester", 1, saved)
					if next.at != "event" or next.offer != sim.offer or next.view().event.do.size() != sim.offer.size():
						kept.append(s.id)
					sim.pick(place)
					var steps := 0
					while not sim.at in ["map", "battle"] and steps < 6:
						if sim.offer.is_empty() or not sim.pick(0):
							break
						steps += 1
					if not sim.at in ["map", "battle"] or sim.run.hearts < 1 or sim.run.hearts > sim.run.max_hearts or sim.run.cards.size() < before.cards.size() - 1:
						stuck.append("%s %d" % [s.id, k])
	var all := 0
	for s in Surprises.LIST:
		all += s.do.size()
	check("every choice at a surprise leads on %s" % [stuck], stuck.is_empty())
	check("and a run saved there comes back to it %s" % [kept], kept.is_empty())
	check("all %d choices came up" % all, met.size() == all)
	var sim := _fresh()
	sim.pick(0)
	sim.run.cards = ["wheels", "plate", "bouncy"]
	sim._load_out()
	sim._do(Surprises.at("coat").do[0])
	var gone: int = sim.offer[0]
	sim.pick(0)
	check("what you give away is gone, and two picks follow", not sim.you.cards.has(gone) and sim.run.todo == ["card", "card"] and sim.run.cards.size() == 2)
	sim._do({"does": ["rare"]})
	sim.run.todo = ["rare"]
	sim._deal_for("rare")
	check("a special pick has a rare one and none that are common", sim.offer.size() == 3 and sim.offer.any(func(c): return Cards.LIST[c].tier == "rare") and sim.offer.all(func(c): return Cards.LIST[c].tier != "common"))
	sim.run.todo = ["class"]
	sim._deal_for("class")
	check("a class is a class", sim.offer.size() >= 2 and sim.offer.all(func(c): return Cards.LIST[c].has("becomes")))
	sim.run.todo = []
	var hp := []
	for by in [1.0, Quest.WEAK]:
		sim.run.next = by
		sim.run.battles = 0
		sim._fight_at("fight")
		hp.append(sim.tanks[1].s.hp)
	check("weaker enemies are weaker, once", is_equal_approx(hp[1], hp[0] * Quest.WEAK))
	_end_battle(sim, true)
	check("and only once", sim.run.next == 1.0)


## What makes a later run different from the first.
func _more_trouble() -> void:
	var usual := Quest.CHAPTERS.map(func(c): return c.boss)
	check("a first run has the usual bosses", _fresh().run.bosses == usual)
	var seen := {}
	var twice := false
	for i in 60:
		var them := Quest.bosses(true)
		for b in them:
			seen[b] = true
			twice = twice or them.count(b) > 1
			if Bosses.at(b) < 0:
				twice = true
	check("later runs meet them all, nobody twice, the Recycler last", seen.size() == Bosses.LIST.size() and not twice and Quest.bosses(true)[-1] == "recycler")
	for step in range(1, Quest.TROUBLE.size() + 1):
		var sim := QuestSim.new()
		sim.begin("Tester", 1, {}, step)
		var plain := _fresh()
		for s in [sim, plain]:
			s.offer = ["teapot"]  # not the treasure that is a heart
			s.pick(0)
			s.pick(0)
		var ok: bool = [sim.tanks[1].cards.size() > plain.tanks[1].cards.size(), sim.run.rule != "", true, true, sim.run.hearts == plain.run.hearts - 1][step - 1]
		if step in [3, 4]:
			sim.run.todo = []
			sim.run.hearts = 1
			sim._fight_at("boss")
			ok = sim._boss_angry
			_end_battle(sim, true)
			ok = ok and sim.run.hearts == (2 if step == 3 else 1)
		check("extra trouble %d: %s" % [step, Quest.TROUBLE[step - 1].text], ok)
	var sim := _fresh()
	sim.run.todo = []
	sim.run.chapter = Quest.CHAPTERS.size() - 1
	sim.run.cards = ["rapid", "bouncy", "homing", "tiny"]
	sim._fight_at("boss")
	var boss := sim.tanks[1]
	boss.cards.clear()  # it may have been dealt one of the player's upgrades
	var had := boss.cards.size()
	while sim.ph != Sim.Ph.FIGHT:
		sim.step(1.0 / 60.0)
	for i in 90:  # it has just said hello, and doesn't talk over itself
		sim.step(1.0 / 60.0)
		boss.hp = boss.s.hp
		sim.you.hp = sim.you.s.hp
	var full: float = boss.s.hp
	var said: int = boss.taunts
	var wide: float = boss.s.r
	boss.hp = full * 0.45
	sim.step(1.0 / 60.0)
	sim.step(1.0 / 60.0)
	check("at half health the last boss copies two upgrades, not its size, and says so", boss.cards.size() == had + Quest.RECYCLED and boss.s.hp == full
		and boss.s.r == wide and not boss.cards.has(Cards.at("tiny")) and boss.taunts == said + 1 and Rivals.words(boss.taunt_kind) == Bosses.LIST[sim.boss_kind].say[1])
	check("in a speech bubble", sim.events.any(func(e): return e[1] == Sim.Ev.TAUNT and e[4] == boss.c and e[5] == Rivals.boss_taunt(sim.boss_kind, Bosses.Say.ANGRY)))
	check("once", boss.cards.size() == had + Quest.RECYCLED)
	sim.run.hearts = 1
	_end_battle(sim, false)
	check("the end says how near it was", sim.at == "lost" and sim.view().beaten.name.begins_with("The Recycler") and sim.view().beaten.left > 0.0 and sim.view().beaten.left < 1.0)
	_classes()
	_contests()
	_late()


## Contests are won by their goal and nothing else, and some fights have a twist.
func _contests() -> void:
	var ok := true
	var wins := true
	var back := true
	for chapter in range(1, Quest.CHAPTERS.size()):
		for theirs in [false, true]:
			var sim := _fresh()
			sim.run.todo = []
			sim.run.chapter = chapter
			sim.run.battles = 1
			sim._fight_at("contest")
			ok = ok and not sim.goal.is_empty() and sim.tanks.size() == 3 and sim.twist < 0 and sim._words().small.length() < 100
			while sim.ph != Sim.Ph.FIGHT:
				sim.step(1.0 / 60.0)
			if not theirs:
				for p in sim.tanks.slice(1):
					p.lives = 0
					p.risen = 99
					sim._hurt(p, 99999.0, sim.you)
				for i in int(Quest.BACK * 60.0) + 50:
					sim.you.hp = sim.you.s.hp
					sim.you.air = 0.5  # touches nothing
					sim.step(1.0 / 60.0)
				back = back and sim.at == "battle" and sim.ph == Sim.Ph.FIGHT and sim.tanks.slice(1).all(func(p): return p.gone == 0.0 or p.alive)
			var who := sim.tanks[1] if theirs else sim.you
			var hearts: int = sim.run.hearts
			who.got = 99.0
			var guard := 0
			while sim.at == "battle" and guard < 2000:
				guard += 1
				sim.step(1.0 / 60.0)
			wins = wins and (sim.run.hearts == hearts - 1 and sim.run.todo[0] == "card" and sim.line.contains("won the contest") if theirs else sim.run.hearts == hearts and sim.run.todo[0] == "rare")
	check("every chapter but the first has a contest, against two", ok)
	check("fizzled enemies come back in one, and it goes on", back)
	check("whoever reaches the goal wins it: a special upgrade, or a heart less", wins)
	var seen := {}
	var early := false
	for i in 200:
		var sim := _fresh()
		sim.run.todo = []
		sim.run.battles = 1
		sim.run.chapter = i % 5
		sim._fight_at("fight")
		if sim.twist >= 0:
			seen[Twists.LIST[sim.twist].id] = true
			early = early or sim.run.chapter == 0
			ok = ok and sim._words().small.begins_with(Twists.LIST[sim.twist].name)
	check("some fights after the first chapter have a twist, and say so %s" % [seen.keys()], ok and not early and seen.size() == Quest.TWISTS.size())


## Late in a run a shield, a boulder and a long fight do more.
func _late() -> void:
	var sim := _fresh()
	sim.run.todo = []
	sim._fight_at("boss")
	while sim.ph != Sim.Ph.FIGHT:
		sim.step(1.0 / 60.0)
	var harm := func() -> float:
		var foe := sim.tanks[1]
		foe.ward = 0.0
		foe.hp = foe.s.hp
		sim._hurt(foe, 10.0, sim.you)
		return foe.s.hp - foe.hp
	var fresh: float = harm.call()
	sim._long = Quest.LONG
	var same := is_equal_approx(harm.call(), fresh)
	sim._long = Quest.LONG + 25.0
	check("a boss gets tired after half a minute", fresh > 0.0 and same and is_equal_approx(harm.call(), fresh * 2.0))
	var boulder := func() -> float:
		sim.you.rubble = 1
		sim._throw(sim.you)
		return sim.bolts[-1].d
	var one: float = boulder.call()
	sim.you.s.dmg *= 3.0
	check("boulders grow with the bolts", is_equal_approx(boulder.call(), one * 3.0))


## Classes, rivals and maps in a run.
func _classes() -> void:
	var sim := _fresh()
	sim.run.todo = []
	sim.run.chapter = 3
	sim.run.cards = ["castle", "kick", "rapid"]
	sim._fight_at("boss")
	while sim.ph != Sim.Ph.FIGHT:
		sim.step(1.0 / 60.0)
	var you := sim.you
	var boss := sim.tanks[1]
	boss.pos = Vector2(640, 360)
	you.pos = Vector2(760, 360)
	you.aim = PI
	you.guard = true
	sim.broken = -1  # no walls to hide behind
	you.hp = you.s.hp
	sim._blast(boss, Bosses.BLAST, 46.0, 0.0)
	var safe: bool = you.hp == you.s.hp
	you.aim = 0.0
	sim._blast(boss, Bosses.BLAST, 46.0, 0.0)
	check("a castle's shield stops a boss's blast, from the front only", safe and you.hp < you.s.hp)
	you.s.dmg = 52.0
	you.s.rate = 0.44
	sim._hurl(you)
	var strong: float = sim.shields[-1].d
	you.s.dmg = 26.0
	sim._hurl(you)
	check("a thrown shield is as much stronger as the bolts are", is_equal_approx(strong, sim.shields[-1].d * 2.0) and sim.shields[-1].d >= you.s.bash)
	var ok := true
	for chapter in Quest.CHAPTERS.size():
		for rival in Rivals.at_home(Quest.CHAPTERS[chapter].place):
			var its: Array = Rivals.LIST[rival].cards.filter(func(id): return Cards.LIST[Cards.at(id)].has("becomes"))
			var battle := _fresh()
			battle.run.todo = []
			battle.run.chapter = chapter
			battle._fight_at("tough", rival)
			var its_class := Cards.class_of(battle.tanks[1].cards)
			ok = ok and battle.tanks[1].cards.size() == Quest.STAGES[chapter].tough.cards and (its_class != "") == (chapter >= Quest.CLASSY and not its.is_empty())
	check("late rivals have their class, for the same number of upgrades", ok)
	var seen := {}
	for i in 60:
		var later := QuestSim.new()
		later.begin("Tester", 1, {}, 0, true)
		later.run.chapter = 1
		seen[later._some_map("fight")] = true
		var first := _fresh()
		ok = ok and Maps.LIST[first._some_map("fight")].has("solo")
	check("a first run begins on the maps made for it, later ones on any of the place", ok and seen.keys().any(func(m): return not Maps.LIST[m].has("solo")))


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


## A foe that loses an upgrade in the middle of a battle is as tough as before.
func _robbery() -> void:
	var sim := _fresh()
	sim.offer = ["teapot"]
	sim.pick(0)
	sim.pick(0)
	var foe := sim.tanks[1]
	foe.set_meta("tough", [3.0, 2.0])
	foe.cards = [Cards.at("wheels")]
	sim.start_round()
	var was := foe.s
	check("a foe starts a battle with all its health", foe.hp == was.hp and was.hp > 200.0)
	sim.ph = Sim.Ph.FIGHT
	sim._steal(sim.you, foe)
	check("a robbed foe stays tough", foe.lost.size() == 1 and foe.s.hp > was.hp * 0.85 and foe.hp == foe.s.hp and foe.s.dmg > was.dmg * 0.85)  # each upgrade is worth a little health
	sim.you.cards = []
	sim._recycle(foe)  # what the last boss does at half health
	var speed := func(cards: Array) -> float: return Modes.stats(cards, sim.rules, sim.custom, true, 1, sim.boss_kind).spd
	check("and the last boss doesn't get back what was stolen from it by copying more", foe.s.spd == speed.call([]) and foe.s.spd < speed.call(foe.cards))


func _fresh() -> QuestSim:
	var sim := QuestSim.new()
	sim.begin("Tester")
	return sim


func _end_battle(sim: QuestSim, win: bool) -> void:
	while sim.ph != Sim.Ph.FIGHT:
		sim.step(1.0 / 60.0)
	var i := 0
	while sim.at == "battle" and i < 600:
		for p in sim.tanks:  # again and again, because of One More Go
			if (p == sim.you) != win:
				p.lives = 0
				p.alive = false
		if win and sim.goal:  # in a contest they come back
			sim.you.got = sim.goal.need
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
