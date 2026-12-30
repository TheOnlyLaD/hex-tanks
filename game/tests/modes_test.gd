extends SceneTree
## Checks the rules of each mode. Run: godot --headless -s tests/modes_test.gd

var bad := 0


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func game(mode: int, people := 0) -> Sim:
	var sim := Sim.new(3)
	sim.custom.twists = 0
	sim.custom.starters = 0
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


## The winner may throw out a house rule instead of making one.
func _throwing_out() -> void:
	var meteor := Cards.at("meteor")
	var swap := Cards.at("swap")
	var sim := game(0, 4)
	sim.winner = 0
	sim._start_draft()
	check("without house rules there is nothing to throw out", sim.tanks.all(func(p): return p.outs == 0 and p.offer.size() == 3))
	sim.rules = [meteor, swap]
	sim._start_draft()
	var a := sim.by_colour(0)
	check("the winner sees three new rules, then the ones that hold", a.outs == 2 and a.offer.size() == 5 and a.offer.slice(3) == [meteor, swap] and range(5).filter(func(k): return Sim.throws_out(a, k)) == [3, 4])
	check("nobody else can throw one out", sim.tanks.all(func(p): return p == a or p.outs == 0 and p.offer.size() == 3))
	check("guests know which they are", Codec.unpack_roster(Codec.pack_roster(sim.roster(), 0)).players.map(func(p): return [p.offer, p.outs]) == sim.tanks.map(func(p): return [p.offer, p.outs]))
	sim.choose(a, 3)
	check("it goes, and no new one comes", sim.rules == [swap] and a.pick == 3)
	check("guests see that too", Codec.unpack_roster(Codec.pack_roster(sim.roster(), 0)).players[0].pick == 3)
	sim.choose(a, 4)
	check("one is enough", sim.rules == [swap])
	sim._start_draft()
	sim.choose(a, 0)
	check("a new one still works as before", sim.rules == [swap, a.offer[0]])
	sim.start_round()
	check("nothing is left of it in the round", sim.tanks.all(func(p): return p.outs == 0 and p.offer.is_empty()))

	sim.winner = 0
	sim.custom.stay = [meteor]
	sim.rules = [meteor, swap]
	sim._start_draft()
	check("a rule that is on all match can't go", a.outs == 1 and a.offer[-1] == swap)
	sim.rules = [meteor]
	sim._start_draft()
	check("not even if it is the only one", a.outs == 0)
	sim.custom.stay = []

	sim = game(1, 4)
	a = sim.by_colour(0)
	var b := sim.by_colour(3)
	var ends := {}
	for i in 60:
		sim.winner = 0
		sim.rules = [meteor, swap]
		sim._start_draft()
		if i == 0:
			check("teammates can throw out the same ones", a.offer == b.offer and a.outs == 2 and b.outs == 2)
		sim.choose(a, 3)
		check_quiet("one vote doesn't throw it out", sim.rules == [meteor, swap])
		sim.choose(b, 1)
		ends[sim.rules.duplicate()] = b.offer[1]
		check_quiet("either a rule goes or a new one comes", sim.rules in [[swap], [swap, b.offer[1]]])
	check("a split vote can go either way there too", ends.has([swap]) and ends.size() > 1)

	sim = game(2, 4)
	sim.winner = 0
	sim.rules = [meteor]
	sim._start_draft()
	a = sim.by_colour(0)
	sim.choose(a, 3)
	check("in Chaos the only one can go", sim.rules.is_empty())

	var out := 0
	var bad_out := 0
	sim = game(0, 0)
	for p in sim.tanks:
		p.skill = 2
	for i in 400:
		sim.winner = 0
		sim.rules = [meteor, swap] if i % 2 else [Cards.at("wrap"), swap]
		sim._start_draft()
		a = sim.by_colour(0)
		a.rival = -1
		var k := sim._bot_pick(a)
		out += int(Sim.throws_out(a, k))
	print("      bots throw one out in %d of 400 picks" % out)
	check("bots throw one out now and then", out > 10 and out < 160)


func check_quiet(what: String, ok: bool) -> void:
	if not ok:
		check(what, false)


func _init() -> void:
	var sim := game(1, 4)
	fight(sim)
	check("teams are 0 with 3 and 1 with 2", sim.mates(sim.by_colour(0), sim.by_colour(3)) and sim.mates(sim.by_colour(1), sim.by_colour(2)) and not sim.mates(sim.by_colour(0), sim.by_colour(1)))
	check("nobody is their own teammate", not sim.mates(sim.tanks[0], sim.tanks[0]))
	var side := func(at: Array, m: int) -> bool:  # on Conveyor Lanes everybody starts at the same wall, a team in the upper or the lower lanes
		return Maps.LIST[m].has("apart") or at[0].x == at[3].x and at[1].x == at[2].x and at[0].x != at[1].x or (at[0].y < 360.0) == (at[3].y < 360.0) and (at[1].y < 360.0) == (at[2].y < 360.0) and (at[0].y < 360.0) != (at[1].y < 360.0)
	check("teammates start on the same side, on every map", Maps.fitting(4).all(func(m): return side.call(Maps.corners(m, true), m)) and side.call(range(4).map(func(c): return sim.by_colour(c).pos), sim.map))
	check("a teammate's bolt hurts half", is_equal_approx(hits(sim, 0, 3) * 2.0, hits(sim, 0, 1)))
	sim._hurt(sim.by_colour(1), 9999, sim.by_colour(2))
	check("killing your teammate is no trophy", sim.by_colour(2).tally.kills == 0.0)
	sim._fight(0.001)
	check("the fight goes on two against one", sim.ph == Sim.Ph.FIGHT)
	sim._hurt(sim.by_colour(0), 9999, sim.by_colour(2))
	sim._hurt(sim.by_colour(2), 9999, sim.by_colour(3))
	sim._fight(0.001)
	check("one round win is half a point, for both teammates", sim.ph == Sim.Ph.OVER and not sim.scored() and sim.by_colour(0).half == 1 and sim.by_colour(3).half == 1 and sim.by_colour(1).half == 0)
	for i in 180:
		sim.step(1.0 / 60.0)
	check("without a point the next round just starts", sim.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and sim.round_no == 2 and sim.by_colour(0).offer.is_empty())
	fight(sim)
	sim._hurt(sim.by_colour(1), 9999, sim.by_colour(0))
	sim._hurt(sim.by_colour(2), 9999, sim.by_colour(3))
	sim._fight(0.001)
	check("the second win is a point, and both teammates score", sim.scored() and sim.by_colour(0).wins == 1 and sim.by_colour(3).wins == 1 and sim.by_colour(1).wins == 0)
	check("guests see the half points", Codec.unpack_roster(Codec.pack_roster(sim.roster(), 0)).players[0].half == 2)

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
	_throwing_out()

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
	check("the final hit wins, alone", sim.ph == Sim.Ph.OVER and sim.winner == hunters[1].c and hunters[1].half == 1 and hunters[2].half == 0 and boss.half == 0)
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
	check("a bot goes on as the boss when a boss leaves", sim.ph == Sim.Ph.FIGHT and sim.by_colour(sim.boss).away)
	sim.to_lobby()
	sim.set_mode(0)
	check("no boss is left over in other modes", sim.boss == -1 and not sim.mates(sim.tanks[0], sim.tanks[1]))
	_bosses()
	_golden_hat()
	_readers()
	_cauldron_ball()
	for m in Modes.LIST.size():
		sim = game(m, 4)
		sim.target = 3
		fight(sim)
		var ace := sim.tanks[0]
		if sim.boss >= 0:
			ace = sim.by_colour(sim.boss)
		sim.rules = [Cards.at("ice")]
		for p in sim.tanks:
			p.cards = [4, 5]
			p.wins = 2 if p == ace or sim.mates(p, ace) else 1
			p.half = Modes.need(m, sim.tanks.size()) - 1 if p == ace or sim.mates(p, ace) else 0
			if p != ace and not sim.mates(p, ace):
				p.lives = 0  # Chaos deals cards at the start: one is a spare life, another a bubble
				p.bubble = false
				sim._hurt(p, 9999, ace)
		if Modes.hat_mode(m):
			ace.worn = Modes.HAT.hold
		if Modes.ball_mode(m):
			for p in sim.tanks:
				p.spills = 0 if p == ace else Modes.BALL.spills
		sim.keep_playing()
		check(Modes.LIST[m].name + ": playing on needs a finished match", sim.extra == 0)
		for i in 400:
			sim.step(1.0 / 60.0)
		check("the match ends at the target, with awards", sim.ph == Sim.Ph.WIN and ace.wins == 3 and not sim.awards.is_empty())
		sim.keep_playing()
		check("playing on keeps cards, rules and scores", sim.ph == Sim.Ph.DRAFT and ace.wins == 3 and ace.half == 0 and ace.cards == [4, 5] and sim.rules == [Cards.at("ice")] and sim.roster().target == 6)
		check("the last winner still picks the rule", sim.tanks.all(func(p): return (Cards.LIST[p.offer[0]].kind == "rule") == Modes.won(sim.mode, p.c, ace.c)))
		ace.wins = 5
		sim.winner = ace.c
		ace.half = Modes.need(m, sim.tanks.size())
		sim.ph = Sim.Ph.OVER
		sim.tm = 0.0
		sim.step(1.0 / 60.0)
		check("no new ending before the new target", sim.ph == Sim.Ph.DRAFT)
		sim.custom.twists = 0
		sim.start_match()
		check("a new match starts from the first target", sim.roster().target == 3 and sim.tanks.all(func(p): return p.wins == 0 and p.half == 0))
	print("All good" if bad == 0 else "%d wrong" % bad)
	quit(bad)


func _golden_hat() -> void:
	var sim := game(4, 4)
	fight(sim)
	sim.map = 0  # nothing in the way of the places used below
	sim._set_out_hat()
	var a := sim.tanks[0]
	var b := sim.tanks[1]
	for p in sim.tanks:
		p.pos = Vector2(100, 100 + 120 * p.c)
	var home := sim.hat_at
	check("the golden hat waits for someone", home != Vector2.INF and home == sim.hat_home)
	var near := []  # maps where one tank has it closer than everybody else
	for m in range(Maps.LIST.size()).filter(func(m): return Maps.fitting(3).has(m) and Maps.fitting(4).has(m)):
		for n in [3, 4]:
			var lone := Sim.new()
			lone.custom.twists = 0
			for i in n:
				lone.add("h%d" % i, "H", true)
			lone.set_mode(sim.mode)
			lone.start_match()
			lone.map_bag = [m]
			lone.start_round()
			var far := lone.tanks.map(func(p): return p.pos.distance_to(lone.hat_home))
			far.sort()
			if lone.map == m and far[1] - far[0] > 60.0:
				near.append(Maps.LIST[m].name)
	check("and no tank alone is closest %s" % [near], near.is_empty())
	a.pos = home
	a.air = 0.2
	sim._tick_hat(0.1)
	check("it can't be picked up in the air", not a.hat)
	a.air = 0.0
	sim._tick_hat(0.1)
	check("driving over it puts it on", a.hat and sim.hat_at == Vector2.INF)
	sim._tick_hat(4.0)
	check("only the wearer's time counts", is_equal_approx(a.worn, 4.0) and b.worn == 0.0 and Modes.result(sim) == -2)
	var seen: Dictionary = Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot()))
	check("guests see who wears it and for how long", seen.tanks[0].hat and not seen.tanks[1].hat and absf(seen.tanks[0].worn - 4.0 / Modes.HAT.hold) < 0.01)
	a.pos = Vector2(200, 80)
	sim._hurt(a, 9999, b)
	sim._tick_hat(0.1)
	check("it lands where the wearer fizzled", not a.alive and not a.hat and sim.hat_at == Vector2(200, 80))
	check("one fizzle doesn't end the round", Modes.result(sim) == -2)
	sim._tick_hat(Modes.HAT.back)
	check("fizzled tanks come back with full health and their time", a.alive and a.hp == a.s.hp and is_equal_approx(a.worn, 4.0))
	sim._tick_hat(Modes.HAT.lost)
	check("a hat nobody wants goes back", sim.hat_at == home)
	a.pos = home
	sim._tick_hat(0.1)
	sim.remove("p0")
	sim._tick_hat(0.1)
	check("whoever leaves with the hat leaves it to a bot", a.hat and a.away and sim.hat_at == Vector2.INF)
	a.hat = false
	a.worn = 0.0
	a.pos = Vector2(200, 80)
	sim.hat_at = home
	b.pos = home
	sim._tick_hat(0.1)
	sim._tick_hat(Modes.HAT.hold)
	check("enough time wins, with everyone still in", Modes.result(sim) == b.c)
	b.worn = 3.0
	sim.clock = Modes.HAT.limit
	check("when time is up the longest wearer wins", Modes.result(sim) == b.c)
	b.worn = 0.0
	check("nobody wore it: nobody wins", Modes.result(sim) == -1)
	sim.clock = 80.0
	sim.rules = []
	sim._hazards(0.1)
	check("no lava without the rule", sim.lava == 0.0)
	sim.rules = [Cards.at("lava"), Cards.at("hole")]
	sim._hazards(0.1)
	check("with it, the corners stay cool", sim.lava > 0.0 and Maps.fitting(2).filter(Maps.even).size() > 25 and Maps.fitting(2).filter(Maps.even).all(func(m): return Maps.corners(m).all(func(c): return Rect2(sim.lava, sim.lava, Sim.W - 2.0 * sim.lava, Sim.H - 2.0 * sim.lava).has_point(c))))
	var fine := true
	for m in Maps.fitting(2):
		sim._clear()
		sim.map = m
		sim._set_out_hat()
		fine = fine and sim.hat_at.distance_to(Vector2(640, 360)) > 130.0 and sim._hat_fits(sim.hat_at, Sim.live_walls(m, 0))
	check("on every map the hat keeps clear of the hole and of walls", fine)
	var level := true
	for i in 40:
		sim = Sim.new(3)
		for k in 3:
			sim.add("p%d" % k, "P%d" % k)
		sim.set_mode(4)
		sim.custom.twists = 0
		sim.start_match()
		var far := sim.tanks.map(func(p): return roundi(p.pos.distance_to(Vector2(640, 360))))
		level = level and far.min() == far.max() and sim.tanks[0].pos != sim.tanks[1].pos
	check("three players start equally far from the middle", level)
	sim = game(0, 4)
	fight(sim)
	check("other modes have no hat", sim.hat_at == Vector2.INF)


## Every boss's own attack: it winds up first, then does what it should to a hunter standing nearby.
func _bosses() -> void:
	check("bosses have names and words", Bosses.LIST.all(func(b): return b.name and b.text and b.wind > 0.3) and Bosses.at("king") == 0 and Bosses.at("nobody") == -1)
	for kind in Bosses.LIST.size():
		var id: String = Bosses.LIST[kind].id
		var sim := game(3, 3)
		sim.boss_kind = kind
		sim.map = 0
		sim._place()
		fight(sim)
		var boss := sim.by_colour(sim.boss)
		var prey: Sim.Tank = sim.tanks.filter(func(p): return p != boss)[0]
		var sent := Codec.unpack_roster(Codec.pack_roster(sim.roster(), 0))
		check("guests learn it is %s" % id, sent.boss_kind == kind)
		for p in sim.tanks:
			p.bot = false
			p.pos = Vector2(60, 60)
		boss.pos = Vector2(420, 360)
		prey.pos = boss.pos + Vector2(170, 0)
		boss.aim = 0.0
		sim._boss_rest = 0.0
		sim._boss_bag = [6]
		var full := prey.hp
		var near := prey.pos.distance_to(boss.pos)
		var warned := 0.0
		var seen := {}
		var last := 0
		for i in 840 if id == "king" else 280:  # his rings have gaps, and the prey may be in one
			sim._hunt_turn = 0  # its own attack each time, and not a crate that the others throw back
			sim.step(1.0 / 60.0)
			for e in sim.events:
				if e[0] > last:
					last = e[0]
					if e[1] == Sim.Ev.BOSS:
						seen[e[5]] = true
			var snap: Dictionary = Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot()))
			if not seen.has(1):
				warned = maxf(warned, snap.wind)
				check("%s holds back during the warning" % id, prey.hp == full) if prey.hp != full else null
			elif id == "vacuum" and not seen.has(3):
				near = minf(near, prey.pos.distance_to(boss.pos))
			if prey.hp < full:
				break
		check("%s warns, then strikes" % id, warned > 0.8 and seen.has(0) and seen.has(1) and prey.hp < full)
		check("%s spares itself" % id, boss.hp == boss.s.hp)
		if id == "vacuum":
			check("the pull drags people in", near < 130.0 and seen.has(3))
		if id == "frost":
			check("the snowball freezes", prey.ice > 0.0)
	var sim := game(3, 3)
	fight(sim)
	var boss := sim.by_colour(sim.boss)
	boss.hp = boss.s.hp * 0.4
	sim._fight(0.001)
	sim._fight(0.001)
	check("a hurt boss gets angry, once", sim.events.filter(func(e): return e[1] == Sim.Ev.BOSS and e[5] == 2).size() == 1)
	var kinds := []
	for i in 12:
		sim.start_round()
		kinds.append(sim.boss_kind)
	check("a different boss each round", range(11).all(func(i): return kinds[i] != kinds[i + 1]))


## After the card picks: whoever is ready doesn't wait long for the others, but everybody gets some time to read.
func _readers() -> void:
	for ready in [0, 1, 2, 4]:
		var sim := game(0, 4)
		for p in sim.tanks:
			p.bot = false
		sim._start_draft()
		for p in sim.tanks:
			sim.choose(p, 0)
		sim.step(1.0 / 60.0)
		var most := sim.read_t
		for p in sim.tanks.slice(0, ready):
			p.ready = true
		var took := 0.0
		while sim.ph == Sim.Ph.DRAFT and took < 60.0:
			sim.step(1.0 / 60.0)
			took += 1.0 / 60.0
		var want: float = most if ready < 2 else minf(most, Sim.LAST_READER) if ready < 4 else 0.6
		check("%d of 4 ready: on after %.1f s" % [ready, took], absf(took - want) < 0.2)

	# One slow reader can ask for more time, whatever the others do, until they are ready too.
	for ends in [false, true]:
		var slow := game(0, 4)
		for p in slow.tanks:
			p.bot = false
		slow._start_draft()
		var asks := {"k": 1, "move": Vector2.ZERO, "aim": 0.0, "fire": false, "shots": 0, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": Sim.MORE, "pick_round": slow.round_no}
		slow.controls(slow.tanks[0].id, asks)
		check("no more time before picking", not slow.tanks[0].more)
		for p in slow.tanks:
			slow.choose(p, 0)
		slow.step(1.0 / 60.0)
		var usual := slow.read_t
		slow.controls(slow.tanks[0].id, asks)
		for p in slow.tanks.slice(1):
			p.ready = true
		var stayed := 0.0
		while slow.ph == Sim.Ph.DRAFT and stayed < 60.0:
			slow.step(1.0 / 60.0)
			stayed += 1.0 / 60.0
			if ends and stayed > 10.0 and slow.ph == Sim.Ph.DRAFT:
				asks.pick = Sim.READY
				slow.controls(slow.tanks[0].id, asks)
		check("more time: %.1f s instead of %.1f" % [stayed, usual], absf(stayed - 10.0) < 0.3 if ends else stayed >= minf(usual + 9.8, 44.8) and stayed < 45.2)
		slow._start_draft()
		check("and not in the next draft", not slow.tanks[0].more)

	# Those who have picked can say that they are ready while the last one still chooses, who then has a while left, but not all of it.
	var sim := game(0, 3)
	sim._start_draft()
	sim.choose(sim.tanks[3], 0)
	var says := {"k": 1, "move": Vector2.ZERO, "aim": 0.0, "fire": false, "shots": 0, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": Sim.READY, "pick_round": sim.round_no}
	sim.controls(sim.tanks[0].id, says)
	check("nobody is ready before picking", not sim.tanks[0].ready)
	for i in 2:
		sim.choose(sim.tanks[i], 0)
		sim.step(1.0 / 60.0)
		sim.controls(sim.tanks[i].id, says)
		sim.step(1.0 / 60.0)
		check("%d ready while others choose: %.1f s left" % [i + 1, sim.tm], sim.tanks[i].ready and (sim.tm > 25.0 if i == 0 else absf(sim.tm - Sim.LAST_CHOOSER) < 0.1))
	sim.choose(sim.tanks[2], 0)
	sim.step(1.0 / 60.0)
	check("then the last one gets %.1f s with the others' cards" % sim.tm, sim.ph == Sim.Ph.DRAFT and sim.tm > 4.0 and sim.tm <= Sim.LAST_READER)


func _cauldron_ball() -> void:
	var dt := 1.0 / 60.0
	var sim := game(5, 4)
	fight(sim)
	sim.map = 0
	sim.broken = 255
	check("Cauldron Ball: everyone has a corner of their own, and one ball starts", sim.balls.size() == 1 and [0, 1, 2, 3].all(func(i): return sim.tanks.filter(func(p): return p.pot == i).size() == 1))
	check("a tank starts at its own cauldron", sim.tanks.all(func(p): return p.pos.distance_to(SimBall.corner(p.pot)) < 260.0))
	for i in 80:
		sim._fight(dt)
	var b: Sim.Ball = sim.balls[0]
	check("the ball comes in after a moment", b.wait <= 0.0)
	b.pos = Vector2(640, 150)
	b.vel = Vector2.ZERO
	var o := sim._bolt(sim.tanks[0], Vector2(500, 150), 0.0, sim.tanks[0].s)
	sim.bolts.append(o)
	for i in 40:
		sim._fight(dt)
	check("a bolt pushes it and is spent", b.vel.x > 60.0 and b.pos.x > 660.0 and b.last == sim.tanks[0] and not sim.bolts.has(o))
	var p := sim.tanks[1]
	b.pos = Vector2(400, 160)
	b.vel = Vector2.ZERO
	p.pos = Vector2(352, 160)
	p.vel = Vector2(200, 0)
	sim._roll(b, dt, [])
	check("so does a tank", b.vel.x > 100.0 and b.last == p)
	b.pos = Vector2(400, 160)
	b.vel = Vector2.ZERO
	sim._explode(Vector2(400, 200), 100.0, 30.0, sim.tanks[2])
	check("so does an explosion", b.vel.y < -50.0)
	for what in ["a wrecking ball on its chain", "a thrown shield", "a ring of bolts"]:
		b.pos = Vector2(400, 160)
		b.vel = Vector2.ZERO
		b.last = null
		if what == "a thrown shield":
			var flat := SimState.Shield.new()
			flat.o = p
			flat.pos = Vector2(370, 160)
			flat.vel = Vector2(500, 0)
			sim._shield_hits(flat)
			check("which sends it home", flat.home)
		else:
			var thing := sim._bolt(p, Vector2(370, 160), 0.0, p.s)
			p.pos = Vector2(400 - p.s.r - 60, 160)
			thing.orbiting = true
			thing.orbit_r = 100.0
			if what == "a ring of bolts":
				p.pos = Vector2(300, 160)
				sim._flags.rings = {}
				sim._flags.loose = []
				sim._orbit_bolt(thing, dt, true)
			else:
				p.swing = thing
				p.hold = true
				thing.life = 9.0
				thing.age = 1.0
				sim._flags.loose = []
				sim._swing(thing, dt, true)
				p.swing = null
		check("so does " + what, b.vel.length() > 60.0 and b.last == p)
	b.vel = Vector2(-300, 0)
	b.pos = Vector2(32, 360)
	sim._roll(b, dt, [])
	check("it bounces off the edge", b.vel.x > 200.0)
	b.pos = SimBall.corner(p.pot).move_toward(Vector2(640, 360), 80.0)
	b.last = sim.tanks[0]
	sim._roll(b, dt, [])
	check("a ball in a cauldron spills it", p.spills == 1 and sim.tanks[0].tally.goals == 1.0 and b.wait > 0.0)
	var seen := Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot()))
	check("guests see the balls and the spills", seen.balls.size() == 1 and seen.balls[0][2] == 1 and seen.balls[0][0] == roundi(b.pos.x) and seen.pots.has([p.c, p.pot, 1]))
	_ball_ahead()
	p.spills = 3
	b.wait = 0.0
	b.pos = SimBall.corner(p.pot).move_toward(Vector2(640, 360), 100.0)
	b.vel = b.pos.direction_to(SimBall.corner(p.pot)) * 200.0
	sim._roll(b, dt, [])
	check("a closed one has a lid", p.spills == 3 and b.vel.dot(SimBall.corner(p.pot) - b.pos) < 0.0)
	sim._hurt(p, 9999.0, null)
	for i in 200:
		sim._fight(dt)
	check("fizzled tanks come back to their own corner", p.alive and p.pos.distance_to(SimBall.corner(p.pot)) < 330.0)
	check("the lava stays out", sim.lava == 0.0)
	sim.clock = Modes.BALL.second + 0.1
	sim._fight(dt)
	check("a second ball comes in later", sim.balls.size() == 2)
	sim.clock = Modes.BALL.third + 0.1
	sim._fight(dt)
	check("and a third", sim.balls.size() == 3)
	sim.tanks[2].spills = 3
	check("two open cauldrons: it goes on", Modes.result(sim) == -2)
	sim.tanks[3].spills = 3
	check("the last open one wins", Modes.result(sim) == sim.tanks[0].c)
	sim.tanks[3].spills = 1
	sim.tanks[0].spills = 1
	sim.clock = Modes.BALL.limit + 1.0
	check("level when time is up: it goes on", Modes.result(sim) == -2)
	sim._fight(dt)
	check("with no more balls than that", sim.balls.size() == 3)
	var near: Sim.Ball = sim.balls[0]
	sim.clock = Modes.BALL.limit + 20.0
	near.pos = SimBall.corner(sim.tanks[0].pot).move_toward(Vector2(640, 360), 250.0)
	near.vel = Vector2.ZERO
	sim._roll(near, 0.1, [])
	check("and the closest open cauldron pulls a ball in", near.vel.dot(SimBall.corner(sim.tanks[0].pot) - near.pos) > 0.0)
	sim.clock = Modes.BALL.limit + 1.0
	sim.balls[0].last = null
	sim._spill(sim.balls[0], sim.tanks[3])
	check("one more spill decides", Modes.result(sim) == sim.tanks[0].c)
	check("and that is a point", Modes.need(sim.mode, sim.tanks.size()) == 1)
	sim = Sim.new(3)
	for i in 3:
		sim.add("t%d" % i, "T%d" % i, true)
	sim.set_mode(5)
	sim.custom.twists = 0
	sim.start_match()
	check("three players have three corners", sim.tanks.map(func(q): return q.pot).all(func(c): return sim.tanks.filter(func(q): return q.pot == c).size() == 1))
	for i in 20:
		sim.start_round()
		if not Maps.has_room(sim.map):
			check("only maps with room for it", false)
	sim = Sim.new(5)
	sim.set_mode(5)
	for i in 2:
		sim.add("late%d" % i, "L%d" % i, true)
	sim.start_match()
	while sim.ph == Sim.Ph.COUNT:
		sim.step(1.0 / 60.0)
	sim.tanks[1].spills = 1
	var late := sim.add("late", "Late", true)
	check("someone who joins in the middle of a round gets a corner and as many spills as the worst off, or they could only win", late.spills == 1 and late.pot >= 0 and not sim.tanks.slice(0, 2).any(func(q): return q.pot == late.pot))
	check("no ball in other modes", game(0).balls.is_empty())
	var ball_mode: int = range(Modes.LIST.size()).filter(func(m): return Modes.ball_mode(m))[0]
	check("nobody is offered lava where there never is any", game(ball_mode)._unfit().has(Cards.at("lava")) and not game(0)._unfit().has(Cards.at("lava")))


## A guest rolls a ball near its own tank on by itself, and gets where the host's ball will be.
func _ball_ahead() -> void:
	for way in [Vector2(300, 40), Vector2(-260, 200)]:
		var host := Sim.new()
		for i in 2:
			host.add("p%d" % i, "P%d" % i)
		host.set_mode(range(Modes.LIST.size()).filter(func(m): return Modes.ball_mode(m))[0])
		host.start_round()
		host.map = 0
		host.broken = 255
		host.rules = []
		host.ph = Sim.Ph.FIGHT
		var tank: Sim.Tank = host.tanks[1]
		tank.pos = Vector2(760, 380)
		host.tanks[0].pos = Vector2(200, 100)
		var ball: Sim.Ball = host.balls[0]
		ball.wait = 0.0
		ball.pos = Vector2(640, 360)
		ball.vel = way
		var snap := Codec.unpack_snapshot(Codec.pack_snapshot(host.snapshot()))
		var was := ball.pos
		for i in 15:
			host._tick_balls(1.0 / 60.0)
		var ahead := BallAhead.new()
		var got := ahead.pose([[was, false]], snap, tank, [], [], 0.25, 1.0 / 60.0)
		check("a guest sees a ball where it is by now", got[0][0].distance_to(ball.pos) < 6.0)
		check("one that waits stays as it is", ahead.pose([[was, true]], snap, tank, [], [], 0.25, 1.0 / 60.0) == [[was, true]])
