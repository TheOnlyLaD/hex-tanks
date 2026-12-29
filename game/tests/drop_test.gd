extends SceneTree
## Players who lose their connection, come back, or share a name.
##   godot --headless --path . -s res://tests/drop_test.gd

var bad := 0


func check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
		print("WRONG: " + what)


func press(k: int, shots := 0) -> Dictionary:
	return {"k": k, "move": Vector2.RIGHT, "aim": 0.0, "fire": false, "shots": shots, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": 0, "name": "Sam"}


func game(mode: int, people: int) -> Sim:
	var sim := Sim.new(5)
	sim.set_mode(mode)
	for i in people:
		sim.add("p%d" % i, "Sam" if i == 1 else "P%d" % i)
	while sim.tanks.size() < Modes.seats(mode):
		sim.add("bot%d" % sim.tanks.size(), "Bot%d" % sim.tanks.size(), true)
	sim.start_match()
	for i in 150:
		sim.step(1.0 / 60.0)
	return sim


## Being ready for the next match, and the score that stays from match to match.
func _ready_and_wins() -> void:
	var sim := Sim.new(1)
	for i in 3:
		sim.add("p%d" % i, "P%d" % i)
	var up := press(1)
	up.up = true
	up = Codec.unpack_controls(Codec.pack_controls(up))
	sim.controls("p1", up)
	check("ready in the lobby", sim.tanks[1].ready and not sim.tanks[2].ready and Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot())).tanks[1].ready)
	sim.controls("p1", press(2))
	check("and not any more", not sim.tanks[1].ready)
	sim.start_match()
	for round in 2:
		for p in sim.tanks:
			p.ready = true  # left over from the card picks
		sim.winner = 1
		sim.tanks[1].wins = 1
		sim.tanks[1].half = Modes.need(sim.mode, sim.tanks.size())
		sim.ph = Sim.Ph.OVER
		sim.tm = -Sim.LAST_REPLAY  # the winning round is shown a little longer
		sim._after_round()
		check("a won match", sim.ph == Sim.Ph.WIN and not sim.tanks.any(func(p): return p.ready) and sim.tonight == {"P1": round + 1})
		sim.controls("p2", up)
		check("ready for another", sim.tanks[2].ready)
		sim.to_lobby()
		check("which starts over in the lobby", not sim.tanks[2].ready)
		sim.start_match()
	var r := Codec.unpack_roster(Codec.pack_roster(sim.roster(), 0))
	check("everyone sees the match wins", r.players.map(func(p): return p.won) == [0, 2, 0])
	var two := Sim.new(1)
	CarryOn.unpack(two, CarryOn.pack(sim))
	check("which survive a crash", two.tonight == sim.tonight)


func _init() -> void:
	for m in Modes.LIST.size():
		var name: String = Modes.LIST[m].name + ": "
		var sim := game(m, 3)
		var p := sim.find("p1")
		sim.controls("p1", press(7))
		p.cards = [4, 5]
		p.wins = 2
		p.half = 1
		sim.set_away("p1")
		var r: Dictionary = Codec.unpack_roster(Codec.pack_roster(sim.roster(), 0, 9))
		check(name + "the others hear about it", r.players[1].away and r.players[1].bot and not r.players[0].away and r.stamp == 9)
		for i in 60:
			sim.step(1.0 / 60.0)
		sim.controls("p1", press(90, 6))
		check(name + "back with the same tank", sim.find("p1") == p and not p.bot and not p.away and p.cards == [4, 5] and p.wins == 2 and p.half == 1)
		check(name + "clicks from the time away are forgotten", p.used_shots == 6)

		sim.set_away("p1")
		check(name + "someone else can't take the seat", sim.add("x", "Eve") != p)
		check(name + "back after closing the game", sim.add("new", "Sam") == p and not p.bot and p.name == "Sam" and p.wins == 2 and p.ack == 0)
		sim.controls("new", press(1))
		check(name + "and driving again", p.ack == 1 and p.move == Vector2.RIGHT)

		sim.set_away("new")
		var n := sim.tanks.size()
		sim.remove("new")
		check(name + "after two minutes a bot keeps the tank", sim.tanks.size() == n and p.bot and sim.find("new") == null)
		check(name + "but they can still come back", sim.add("later", "Sam") == p and not p.bot and p.wins == 2 and p.cards == [4, 5])

		# The host's computer stops, in a round, in a card pick and right after a round, and it opens the match again from its file.
		for ph in [Sim.Ph.COUNT, Sim.Ph.DRAFT, Sim.Ph.OVER]:
			sim = Sim.new(5)
			sim.set_mode(m)
			sim.set_custom({"cards": 2, "health": 150})
			sim.add("me", "Host")
			sim.add("k1", "Sam")
			sim.add("k2", "Ann")
			while sim.tanks.size() < Modes.seats(m):
				sim.add("bot%d" % sim.tanks.size(), "Bot", true)
			Modes.mix(sim)
			sim.start_match()
			sim.tanks[1].wins = 3
			sim.tanks[2].half = 1
			sim.round_no = 4
			sim.winner = sim.tanks[1].c
			sim.extra = 2
			if ph == Sim.Ph.COUNT:
				sim.start_round()
			elif ph == Sim.Ph.DRAFT:
				sim._start_draft()
			else:  # tank 1 has just won a point, and that must not be lost
				sim.tanks[1].half = Modes.need(m, sim.tanks.size())
				sim.ph = Sim.Ph.OVER
			sim.t = 100.0
			CarryOn._save("host", {"at": Time.get_unix_time_from_system(), "version": Net.VERSION, "match": CarryOn.pack(sim)})
			var two := Sim.new(5)
			CarryOn.unpack(two, CarryOn.saved_match().match)
			var kept := func(q: Sim.Tank): return [q.id, q.asked, q.name, q.c, q.wins, q.half, q.cards, q.look, q.tally]
			check(name + "the same tanks after a crash", two.tanks.map(kept) == sim.tanks.map(kept))
			check(name + "people are missed, bots are not", two.tanks.map(func(q): return q.away).slice(0, 3) == [false, true, true] and not two.tanks.slice(3).any(func(q): return q.away))
			two.set_mode(0)
			two.set_custom({})
			check(name + "nothing else can be changed", two.mode == m and two.custom == sim.custom)
			two.controls("k1", press(500, 3))
			check(name + "a friend who never left is back", not two.tanks[1].away and not two.tanks[1].bot)
			two.remove("k1")
			check(name + "and keeps the place when they drop again", two.tanks[1].away and two.add("k3", "Sam") == two.tanks[1])
			two.start_match()
			check(name + "it goes on where it was", two.ph == (Sim.Ph.DRAFT if ph == Sim.Ph.OVER else ph) and two.round_no == sim.round_no and two.extra == 2 and two.boss == sim.boss and two.rules == sim.rules and two.tanks[1].wins == 3 and two.tanks[2].half == (0 if ph == Sim.Ph.OVER else sim.tanks[2].half) and two.t > 600.0)
			for i in 6000:  # nobody touches the cards, so they take their time
				two.step(1.0 / 60.0)
			check(name + "and is played", two.ph != ph or two.round_no != sim.round_no)
			CarryOn.forget_match()
			if ph != Sim.Ph.OVER:  # a guest opens it instead, from what it knows
				for q in sim.tanks:
					q.away = q.id == "k2"
					q.bot = q.away or q.id.begins_with("bot")
				var known_now: Dictionary = Codec.unpack_roster(Codec.pack_roster(sim.roster(), sim.tanks[1].c, 9))
				for q in known_now.players:
					q.look = []
				CarryOn.save_copy("Host", CarryOn.pack_copy(Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot())), known_now, known_now.you))
				var three := Sim.new(5)
				CarryOn.unpack(three, CarryOn.saved_copy().match)
				var known := func(all: Array): return all.map(func(q): return [q.c, q.name, q.wins, q.half, q.cards])
				var first := func(all: Array): return [all[1]] + all.slice(0, 1) + all.slice(2)
				check(name + "a guest can host the rest", known.call(three.tanks) == known.call(first.call(sim.tanks)) and three.tanks[0].id == "me" and not three.tanks[0].bot)
				check(name + "and waits for the others, the old host too", three.tanks.slice(1, 3).all(func(q): return q.away) and not three.tanks.slice(3).any(func(q): return q.away))
				check(name + "who find their tanks", three.add("h", "Host").c == sim.tanks[0].c and three.add("a", "Ann").c == sim.tanks[2].c)
				three.start_match()
				check(name + "and it goes on where it was, there too", three.ph == ph and three.round_no == sim.round_no and three.boss == sim.boss and three.rules == sim.rules and three.target == sim.target + sim.extra)
				CarryOn.forget_copy()
			check(name + "and can be forgotten", CarryOn.saved_match().is_empty())
			CarryOn._save("host", {"at": Time.get_unix_time_from_system(), "version": Net.VERSION - 1, "match": CarryOn.pack(sim)})
			check(name + "one from another version isn't offered, and the player hears of it once", CarryOn.saved_match().is_empty() and CarryOn.outdated() and not CarryOn.outdated())
			CarryOn.forget_match()
			check(name + "nor is there anything to hear without one", not CarryOn.outdated())

		sim = game(m, 3)
		sim.set_away("p1")
		sim.kick("p1")
		check(name + "a removed player's seat isn't kept", not sim.find("p1") and not sim.tanks.any(func(q): return q.away) and sim.tanks.size() == Modes.seats(m) - (0 if Modes.teams(m) else 1) if Modes.seats(m) > 2 else sim.tanks.size() == 2)

	_ready_and_wins()
	var sim := Sim.new(1)
	for i in 3:
		sim.add("p%d" % i, "P%d" % i)
	sim.start_match()
	var gone := sim.tanks[2]
	gone.wins = 2
	gone.cards = [4, 5]
	sim.remove("p2")
	check("whoever leaves a match leaves a bot in the tank", sim.tanks.size() == 3 and gone.bot and gone.away and gone.wins == 2)
	sim.remove("p1")
	check("the last one plays on against bots", sim.ph != Sim.Ph.LOBBY and sim.tanks.size() == 3)
	check("and gets it back", sim.add("p9", "P2") == gone and gone.wins == 2 and gone.cards == [4, 5] and not gone.bot and not gone.away)
	sim._start_draft()
	sim.remove("p9")
	for q in sim.tanks:
		q.offer = [1, 2, 3]
		q.pick = -1
	for i in 60 * 8:
		sim.step(1.0 / 60.0)
	check("a bot waits for the people before it picks for someone", gone.pick < 0)
	sim.choose(sim.tanks[0], 0)
	for i in 5:
		sim.step(1.0 / 60.0)
	check("and then it does", gone.pick >= 0)
	sim.to_lobby()
	check("the next match is without those who left", sim.tanks.size() == 1)
	check("and they can join it", sim.add("p5", "P2") != null and sim.tanks.size() == 2 and sim.tanks[1].cards.size() == 1)

	sim = Sim.new(1)
	for i in 3:
		sim.add("p%d" % i, "Sam")
	for i in 3:
		for k in 3:  # the lobby repeats it all the time
			sim.rename("p%d" % i, "Sam")
	check("three Sams", sim.tanks.map(func(p): return p.name) == ["Sam", "Sam 2", "Sam 3"])
	sim.set_away("p2")
	check("the third Sam comes back", sim.add("q", "Sam") == sim.tanks[2])
	sim.set_away("q")
	sim.remove("q")
	check("in the lobby a lost player's tank goes away", sim.tanks.size() == 2)
	sim.controls("p0", press(1))
	for i in 6:
		sim.step(1.0 / 60.0)
	var s := Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot()))
	check("speed and age arrive", absf(s.tanks[0].vx - sim.tanks[0].vel.x) < 0.1 and absf(s.tanks[0].age - 0.1) < 0.002 and s.tanks[0].ack == 1)
	print("All good" if bad == 0 else "%d wrong" % bad)
	quit(bad)
