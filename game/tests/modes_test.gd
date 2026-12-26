extends SceneTree
## Checks the rules of each mode. Run: godot --headless -s tests/modes_test.gd

var bad := 0


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func game(mode: int, people := 0) -> Sim:
	var sim := Sim.new(3)
	for i in 4:
		sim.add("p%d" % i, "P%d" % i, i >= people)
	sim.set_mode(mode)
	sim.start_match()
	return sim


func fight(sim: Sim) -> void:
	sim.ph = Sim.Ph.FIGHT
	for p in sim.tanks:
		p.ward = 0.0
		p.air = 0.0


func hits(sim: Sim, from: int, to: int) -> float:
	var a := sim.by_colour(from)
	var b := sim.by_colour(to)
	b.hp = 100.0
	sim._strike(sim._bolt(a, b.pos, 0.0, a.s), b)
	return 100.0 - b.hp


func _init() -> void:
	var sim := game(1, 4)
	fight(sim)
	check("teams are 0 with 3 and 1 with 2", sim.mates(sim.by_colour(0), sim.by_colour(3)) and sim.mates(sim.by_colour(1), sim.by_colour(2)) and not sim.mates(sim.by_colour(0), sim.by_colour(1)))
	check("nobody is their own teammate", not sim.mates(sim.tanks[0], sim.tanks[0]))
	check("teammates start on the same side", sim.by_colour(0).pos.x == sim.by_colour(3).pos.x and sim.by_colour(1).pos.x == sim.by_colour(2).pos.x and sim.by_colour(0).pos.x != sim.by_colour(1).pos.x)
	check("a teammate's bolt hurts half", is_equal_approx(hits(sim, 0, 3) * 2.0, hits(sim, 0, 1)))
	sim._hurt(sim.by_colour(1), 9999, sim.by_colour(2))
	check("killing your teammate is no trophy", sim.by_colour(2).tally.kills == 0.0)
	sim._fight(0.001)
	check("the fight goes on two against one", sim.ph == Sim.Ph.FIGHT)
	sim._hurt(sim.by_colour(0), 9999, sim.by_colour(2))
	sim._hurt(sim.by_colour(2), 9999, sim.by_colour(3))
	sim._fight(0.001)
	check("both teammates score, dead or alive", sim.ph == Sim.Ph.OVER and sim.by_colour(0).wins == 1 and sim.by_colour(3).wins == 1 and sim.by_colour(1).wins == 0)

	var split := {}
	for i in 60:
		sim.rules = []
		sim._start_draft()
		var a := sim.by_colour(0)
		var b := sim.by_colour(3)
		if i == 0:
			check("winners share three rules", a.offer == b.offer and Cards.LIST[a.offer[0]].kind == "rule")
			check("losers get upgrades", [1, 2].all(func(c): return sim.by_colour(c).offer.all(func(k): return Cards.LIST[k].kind != "rule")))
		sim.choose(a, 0)
		if not sim.rules.is_empty():
			check("one vote is not enough", false)
		sim.choose(b, 1)
		if sim.rules.size() != 1 or not sim.rules[0] in [a.offer[0], b.offer[1]]:
			check("a split vote gives one of the two rules", false)
		split[a.offer.find(sim.rules[0])] = true
	check("a split vote can go either way", split.size() == 2)
	sim.rules = []
	sim._start_draft()
	sim.by_colour(3).bot = true
	for i in 300:
		sim.step(1.0 / 60.0)
	check("a bot waits for its teammate's vote", sim.by_colour(3).pick == -1)
	sim.choose(sim.by_colour(0), 2)
	sim.step(1.0 / 60.0)
	check("and then agrees", sim.by_colour(3).pick == 2 and sim.rules == [sim.by_colour(0).offer[2]])

	sim = game(1, 4)
	fight(sim)
	sim.tanks[2].cards = [4, 5]
	sim.remove("p2")
	check("a bot takes over from someone who leaves 2v2", sim.tanks.size() == 4 and sim.tanks[2].bot and sim.tanks[2].cards == [4, 5])
	check("they can come back to their own tank", sim.add("new", "P2") == sim.tanks[2] and not sim.tanks[2].bot)
	check("a game full of people stays full", sim.add("extra", "Extra") == null)

	sim = Sim.new(3)
	for i in 2:
		sim.add("p%d" % i, "P%d" % i)
	sim.set_mode(1)
	var together := 0
	for i in 6:
		Modes.mix(sim)
		together += int(sim.mates(sim.tanks[0], sim.tanks[1]))
	check("two friends can be put on one team", together > 0 and together < 6)
	sim.add("p2", "P2"); sim.add("p3", "P3", true)
	var pairs := {}
	for i in 3:
		Modes.mix(sim)
		pairs[Modes._mate_of(sim, sim.tanks[0]).name] = true
		var slots := {}
		for p in sim.tanks:
			slots[p.c] = true
		if slots.size() != 4 or sim.tanks[0].c != 0:
			check("mixing keeps four colours", false)
	check("three mixes give every pairing", pairs.size() == 3)

	sim = game(2)
	check("chaos gives everyone three upgrades", sim.tanks.all(func(p): return p.cards.size() == 3 and p.cards.all(func(c): return Cards.LIST[c].kind != "rule")))
	check("and their stats count at once", sim.tanks.all(func(p): return p.s == Cards.stats(p.cards, [])))
	check("the mode can't change during a match", (func(): sim.set_mode(0); return sim.mode == 2).call())
	sim = game(0)
	check("free for all starts bare", sim.tanks.all(func(p): return p.cards.is_empty()))
	check("free for all has no teammates", not sim.mates(sim.tanks[0], sim.tanks[3]))
	sim = game(3, 4)
	fight(sim)
	var boss := sim.by_colour(sim.boss)
	var hunters := sim.tanks.filter(func(p): return p != boss)
	check("one tank is a tougher giant", boss != null and boss.s.r > hunters[0].s.r * 1.5 and boss.s.hp > hunters[0].s.hp * 2.0)
	check("the others are on one side", sim.mates(hunters[0], hunters[1]) and not sim.mates(hunters[0], boss))
	var crumbs: Dictionary = Codec.unpack_roster(Codec.pack_roster(sim.roster(), 0))
	check("guests learn who the boss is", crumbs.boss == sim.boss)
	sim._hurt(hunters[0], 9999, boss)
	sim._fight(0.001)
	check("the fight goes on while a hunter lives", sim.ph == Sim.Ph.FIGHT)
	sim._hurt(boss, 9999, hunters[1])
	sim._fight(0.001)
	check("the final hit wins, alone", sim.ph == Sim.Ph.OVER and sim.winner == hunters[1].c and hunters[1].wins == 1 and hunters[2].wins == 0 and boss.wins == 0)
	sim._start_draft()
	check("only they pick a rule", sim.tanks.all(func(p): return (Cards.LIST[p.offer[0]].kind == "rule") == (p == hunters[1])))
	sim.start_round()
	check("and they are the next boss", sim.boss == hunters[1].c and hunters[1].s.r > boss.s.r)
	fight(sim)
	sim._hurt(hunters[1], 30.0, hunters[2])
	sim._hurt(hunters[1], 9999, null)
	sim._fight(0.001)
	check("if lava gets the boss, most damage wins", sim.winner == hunters[2].c)
	sim.start_round()
	fight(sim)
	for p in sim.tanks:
		if p.c != sim.boss:
			sim._hurt(p, 9999, null)
	sim._fight(0.001)
	check("a boss who outlives everyone wins and stays", sim.winner == sim.boss and Modes.next_boss(sim) == sim.boss)
	sim.start_round()
	fight(sim)
	sim.remove(sim.by_colour(sim.boss).id)
	sim._fight(0.001)
	check("a boss who leaves loses the round", sim.ph == Sim.Ph.OVER and sim.by_colour(sim.winner) != null)
	sim.to_lobby()
	sim.set_mode(0)
	check("no boss is left over in other modes", sim.boss == -1 and not sim.mates(sim.tanks[0], sim.tanks[1]))
	print("All good" if bad == 0 else "%d wrong" % bad)
	quit(bad)
