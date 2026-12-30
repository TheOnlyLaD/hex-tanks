extends SceneTree
## The player's record: what each achievement needs, that every computer in a game counts the same, and that the file survives trouble.
##   godot --headless --path . -s res://tests/record_test.gd

var folder := "user://record_test_%d" % OS.get_process_id()  # several can run at once
var bad := 0
var made := 0


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func _initialize() -> void:
	_run.call_deferred()


func fresh() -> Record:
	made += 1
	return Record.new("%s/%d.json" % [folder, made])


## A game with `people` people and `bots` bots, in the first round's fight. The first is "me".
func game(r: Record, people: int, bots: int, mode := 0, target := 3) -> Sim:
	var sim := Sim.new(target)
	for i in people:
		sim.add("me" if i == 0 else "p%d" % i, ["Ann", "Bob", "Cat", "Dan"][i])
	for i in bots:
		sim.add("bot%d" % i, "Bot %d" % i, true)
	sim.set_mode(mode)
	r.reset()
	see(r, sim)
	sim.custom.twists = 0
	if Modes.hat_mode(mode):
		sim.map_bag = [0]  # nothing there knocks the hat off
	sim.start_match()
	see(r, sim)
	fight(r, sim)
	return sim


func see(r: Record, sim: Sim) -> void:
	r.follow(sim.snapshot(), sim.roster(), sim.find("me").c)


## Straight on to the next fight, with everyone standing still.
func fight(r: Record, sim: Sim) -> void:
	for i in 60 * 120:
		if sim.ph == Sim.Ph.FIGHT:
			break
		if sim.ph == Sim.Ph.DRAFT:
			for p in sim.tanks:
				sim.choose(p, 0)
				p.ready = true
		sim.step(1.0 / 60.0)
		see(r, sim)
	for p in sim.tanks:
		p.bot_t = 999.0
		p.move_t = 999.0


func kill(sim: Sim, who: int, by: int) -> void:
	sim.tanks[who].lives = 0
	sim.tanks[who].risen = 99  # and no coming back as a ghost
	sim._hurt(sim.tanks[who], 9999.0, sim.tanks[by] if by >= 0 else null)


## Everyone but `by` is fizzled by them.
func win(r: Record, sim: Sim, by: int) -> void:
	for i in sim.tanks.size():
		if i != by and not Modes.mates(sim.mode, sim.tanks[i].c, sim.tanks[by].c):
			kill(sim, i, by)
	sim.step(1.0 / 60.0)
	see(r, sim)


## Someone wears the golden hat for a while, out of everybody's reach.
func wear(r: Record, sim: Sim, who: int, seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		if sim.tanks[who].alive and not sim.tanks[who].hat and sim.hat_at != Vector2.INF:
			sim.tanks[who].pos = sim.hat_at
		sim.step(1.0 / 60.0)
		see(r, sim)


func to_end(r: Record, sim: Sim, by: int) -> void:
	for i in 40:
		win(r, sim, by)
		for k in 60 * 5:
			if sim.ph != Sim.Ph.OVER:
				break
			sim.step(1.0 / 60.0)
			see(r, sim)
		if sim.ph == Sim.Ph.WIN:
			return
		fight(r, sim)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(folder)

	# the list itself
	var ids := {}
	for f in Feats.LIST:
		check("%s can be reached" % f.name, not ids.has(f.id) and (Record.COUNTS.has(f.stat) or Record.SETS.has(f.stat)) and Feats.goal(f) > 0)
		ids[f.id] = true
	for list in Looks.LISTS:
		for l in list:
			if l.has("earn"):
				check("%s has an achievement" % l.name, ids.has(l.earn))
				check("%s starts locked and opens" % l.name, not Looks.open(Looks.LISTS.find(list), list.find(l)) and Looks.open(Looks.LISTS.find(list), list.find(l), {l.earn: 1}))
	for i in 200:
		var look := Looks.surprise()
		check_quiet("a surprise is never locked", range(4).all(func(p): return Looks.open(p, look[p])))

	# rounds
	var r := fresh()
	var news := []
	r.earned.connect(func(i): news.append(Feats.LIST[i].id))
	var sim := game(r, 2, 2)
	win(r, sim, 0)
	check("three at once is a hat trick and a clean round", r.count("kills") == 3 and r.count("triples") == 1 and r.count("clean") == 1 and "triple" in news and "clean" in news)
	check("only people are rivals", r.friends.list.size() == 1 and r.friends.list[0].name == "Bob" and r.friends.list[0].kills == 1)
	fight(r, sim)
	sim._hurt(sim.tanks[0], 5.0, sim.tanks[1])
	sim.step(1.0 / 60.0)
	see(r, sim)
	win(r, sim, 0)
	check("a scratch counts", r.count("clean") == 1 and r.count("rounds_won") == 2)
	fight(r, sim)
	win(r, sim, 1)
	check("losing ends the streak but not the best one", r.count("streak") == 0 and r.count("best_streak") == 2 and r.count("deaths") == 1 and r.friends.list[0].deaths == 1)
	fight(r, sim)
	kill(sim, 0, 1)
	kill(sim, 1, 0)
	sim.step(1.0 / 60.0)
	see(r, sim)
	check("the last word", r.count("last_words") == 1)
	win(r, sim, 2)
	fight(r, sim)
	sim.tanks[0].hp = 4.0
	win(r, sim, 0)
	check("by a thread", r.count("close") == 1)
	fight(r, sim)
	sim.tanks[0].lives = 1
	sim._hurt(sim.tanks[0], 9999.0, sim.tanks[1])
	win(r, sim, 0)
	check("plan B", r.count("spares") == 1)
	fight(r, sim)
	sim.tanks[1].hp = 10.0
	sim.tanks[1].lives = 0
	sim.tanks[1].risen = 99
	sim.tanks[1].shover = sim.tanks[0]
	sim.tanks[1].shoved_t = sim.t
	sim._fall(sim.tanks[1])
	sim.step(1.0 / 60.0)
	see(r, sim)
	check("mind the gap", r.count("gaps") == 1)
	sim.tanks[0].taunts += 1
	sim.step(1.0 / 60.0)
	see(r, sim)
	check("no boast without a fizzle", r.count("called") == 0 and r.count("taunts") == 1)
	win(r, sim, 0)
	check("called it", r.count("called") >= 1)

	# matches
	r = fresh()
	sim = game(r, 1, 1)
	to_end(r, sim, 0)
	check("a match without a point against", r.count("matches") == 1 and r.count("wins") == 1 and r.count("sweeps") == 1 and r.count("wins_people") == 0)
	check("five in a row", r.has("streak") and r.count("best_streak") == 9)
	check("the maps and the mode are noted", r.sets.maps.size() == 9 and r.sets.modes == {0: 1})
	check("house rules I chose are noted", r.sets.rules.size() >= 2 and r.sets.cards.is_empty())
	r.sets.rules[Cards.at("crumble")] = 99
	check("one that is gone is nobody's favourite", Cards.laws().has(r.favourite("rules")))
	r.sets.rules.erase(Cards.at("crumble"))
	check("five times the same wizard", r.count("nemeses") == 1)
	r = fresh()
	sim = game(r, 1, 1)
	sim.rules = [Cards.at("meteor")]
	sim.winner = 0
	sim._start_draft()
	see(r, sim)
	sim.choose(sim.tanks[0], 3)
	see(r, sim)
	fight(r, sim)
	check("one I threw out isn't one I chose", sim.rules.is_empty() and r.sets.rules.is_empty())
	r = fresh()
	sim = game(r, 2, 0)
	for i in 2 * Modes.DUEL_NEED:
		win(r, sim, 1)
		fight(r, sim)
	check("upgrades I took are noted", r.sets.cards.size() >= 1 and r.sets.rules.is_empty())
	to_end(r, sim, 0)
	check("winning from two behind", r.count("comebacks") == 1 and r.count("sweeps") == 0 and r.count("wins_people") == 1 and r.friends.list[0].wins == 1 and r.friends.list[0].matches == 1)
	sim.custom.twists = 0
	sim.start_match()
	see(r, sim)
	fight(r, sim)
	to_end(r, sim, 0)
	check("the next match starts from nothing", r.count("comebacks") == 1 and r.count("sweeps") == 1)

	# joining late
	r = fresh()
	sim = game(fresh(), 1, 1)
	win(fresh(), sim, 0)
	fight(fresh(), sim)
	to_end(r, sim, 0)
	check("someone who came late can't claim a sweep", r.count("wins") == 1 and r.count("sweeps") == 0)
	check("nor the fight they walked into", r.count("rounds") == 7)

	# teams and the boss
	r = fresh()
	sim = game(r, 4, 0, 1)
	var mate := range(4).filter(func(i): return Modes.mates(1, sim.tanks[0].c, sim.tanks[i].c))
	kill(sim, mate[0], 0)
	sim.step(1.0 / 60.0)
	see(r, sim)
	check("hitting a teammate is nothing to be proud of", r.count("kills") == 0)
	win(r, sim, 0)
	check("a team's round is mine", r.count("rounds_won") == 1 and r.count("kills") == 2)
	r = fresh()
	sim = game(r, 1, 3, 3)
	sim.boss = sim.tanks[1].c
	kill(sim, 2, 0)
	kill(sim, 1, 0)
	sim.step(1.0 / 60.0)
	see(r, sim)
	check("the boss goes to whoever lands the last hit, and hunters don't count", r.count("bosses") == 1 and r.count("kills") == 1)
	fight(r, sim)
	check("then I am the boss", sim.boss == sim.tanks[0].c)
	win(r, sim, 0)
	check("and win as one", r.count("boss_rounds") == 1)

	# a guest sees the same through packets, some of them lost
	var host := fresh()
	var guest := fresh()
	seed(4)
	sim = Sim.new(2)
	sim.add("me", "Ann", true)
	sim.add("bob", "Bob", true)
	sim.add("bot1", "Hexy", true)
	see(host, sim)
	var seat := sim.find("me").c
	var n := 0
	guest.follow(Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot())), Codec.unpack_roster(Codec.pack_roster(sim.roster(), seat)), seat)
	sim.custom.twists = 0
	sim.start_match()
	var late := {}
	while sim.ph != Sim.Ph.WIN or n % 2:
		sim.step(1.0 / 60.0)
		n += 1
		see(host, sim)
		if n % 12 == 0:
			late = Codec.unpack_roster(Codec.pack_roster(sim.roster(), seat))
		if n % 2 == 0 and randf() > 0.2 and late:
			guest.follow(Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot())), late, seat)
	for i in 30:
		sim.step(1.0 / 60.0)
		guest.follow(Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot())), Codec.unpack_roster(Codec.pack_roster(sim.roster(), seat)), seat)
	var differ := []
	for k in Record.COUNTS:
		if not k in ["seconds", "casts"] and host.count(k) != guest.count(k):
			differ.append("%s %d/%d" % [k, host.count(k), guest.count(k)])
	check("host and guest count the same %s" % [differ], differ.is_empty() and host.count("rounds") > 1)
	check("and collect the same", str(host.sets) == str(guest.sets))

	# coming back in Golden Hat
	r = fresh()
	sim = game(r, 2, 0, 4)
	kill(sim, 0, 1)
	for i in 60 * 4:
		sim.step(1.0 / 60.0)
		see(r, sim)
	kill(sim, 1, 0)
	sim.step(1.0 / 60.0)
	see(r, sim)
	check("a fizzle after coming back isn't the last word", r.count("kills") == 1 and r.count("last_words") == 0)

	# the golden hat
	r = fresh()
	sim = game(r, 2, 0, 4)
	wear(r, sim, 1, 13.0)
	kill(sim, 1, 0)
	wear(r, sim, 0, 1.0)
	check("fizzling the wearer", r.count("hat_kills") == 1)
	for i in 60 * 16:
		if sim.ph != Sim.Ph.FIGHT:
			break
		wear(r, sim, 0, 1.0 / 60.0)
	check("a late win without a drop (%d s worn)" % r.count("hat_seconds"), r.count("hat_rounds") == 1 and r.count("hat_straight") == 1 and r.count("hat_late") == 1 and r.count("hat_seconds") in [14, 15])

	# the third set of cards
	r = fresh()
	sim = game(r, 2, 0)
	var me: Sim.Tank = sim.tanks[0]
	for what in ["GNOME", "CLANG", "BUBBLE", "VANISH"]:
		sim._event(Sim.Ev[what], me.pos, me.c, 0)
		sim._event(Sim.Ev[what], me.pos, sim.tanks[1].c, 0)
	sim._event(Sim.Ev.GNOME, me.pos, me.c, 1)
	see(r, sim)
	check("only my own gnomes, pans and bubbles", r.count("gnomes") == 1 and r.count("pans") == 1 and r.count("bubbles") == 1)
	win(r, sim, 0)
	check("fizzled by nobody at all", r.count("unseen") == 1)
	for id in ["boomer", "boom", "split", "homing"]:
		me.cards.append(Cards.at(id))
	fight(r, sim)
	for i in Modes.DUEL_NEED:
		win(r, sim, 1)
		fight(r, sim)
	check("two fusions at once", r.count("double_fused") >= 1)
	for f in Feats.LIST:
		if f.has("place"):
			check("%s has maps" % f.name, Feats.maps(f).size() >= 2)
			r = fresh()
			for m in Feats.maps(f).slice(0, Feats.goal(f)):
				check_quiet("%s takes that many maps" % f.name, r.progress(f) < Feats.goal(f))
				r._collect("maps", m)
			check("%s: %d maps" % [f.name, Feats.goal(f)], r.progress(f) == Feats.goal(f))

	# since 14.0: match point, twists, starters, goals on maps, kegs, rescues and the ball
	r = fresh()
	sim = game(r, 2, 2)
	for i in 3:  # the same wizard, back again each time
		sim.tanks[1].alive = true
		sim.tanks[1].hp = 5.0
		kill(sim, 1, 0)
		sim.step(1.0 / 60.0)
		see(r, sim)
	check("one wizard three times is no hat trick", r.count("kills") == 3 and r.count("triples") == 0)
	r = fresh()
	sim = game(r, 2, 0)
	check("the starter is known", Custom.began(sim.roster().custom, sim.tanks[0].cards))
	sim.twist = Twists.at("cold")
	sim.ph = Sim.Ph.COUNT
	see(r, sim)
	sim.ph = Sim.Ph.FIGHT
	see(r, sim)
	win(r, sim, 0)
	check("a round won with a twist and a starter", r.sets.twists == {Twists.at("cold"): 1} and r.sets.starters == {sim.tanks[0].cards[0]: 1})
	check("nobody was about to win", r.count("saves") == 0 and r.count("deciders") == 0)
	for id in ["again", "main"]:
		r = fresh()
		sim = game(r, 2, 0)
		sim.twist = Twists.at(id)
		sim.ph = Sim.Ph.COUNT
		see(r, sim)
		sim.ph = Sim.Ph.FIGHT
		see(r, sim)
		sim._event(Sim.Ev.SPARE, Vector2.ZERO, sim.tanks[0].c, 0)
		win(r, sim, 0)
		check("a spare wizard, but not one that everybody got (%s)" % id, r.count("spares") == int(id == "main"))
	for mine in [0, 2]:  # Bob needs one more round, and so do I or not
		r = fresh()
		sim = game(r, 2, 0)
		for i in 2:
			sim.tanks[i].wins = sim.target - 1
			sim.tanks[i].half = Modes.DUEL_NEED - 1 if i or mine else 0
		sim.ph = Sim.Ph.COUNT
		see(r, sim)
		sim.ph = Sim.Ph.FIGHT
		see(r, sim)
		win(r, sim, 0)
		check("not today: %d" % mine, r.count("saves") == int(mine == 0) and r.count("deciders") == 0)
		for i in 60 * 8:
			sim.step(1.0 / 60.0)
			see(r, sim)
			if sim.ph == Sim.Ph.WIN:
				break
		check("a deciding round: %d" % mine, (sim.ph == Sim.Ph.WIN) == (mine == 2) and r.count("deciders") == int(mine == 2))
	r = fresh()
	sim = game(r, 2, 2)
	var us: Array = sim.tanks.map(func(p): return p.c)
	sim._event(Sim.Ev.BOUNTY, Vector2.ZERO, us[0], us[1])
	sim._event(Sim.Ev.BOUNTY, Vector2.ZERO, us[1], us[0])
	sim._event(Sim.Ev.BONK, Vector2.ZERO, us[0], us[1])
	sim._event(Sim.Ev.BONK, Vector2.ZERO, us[1], us[0])
	see(r, sim)
	check("bounties and bonks are mine alone", r.count("bounties") == 1 and r.count("bonks") == 1)
	sim._hurt(sim.tanks[1], 9999.0, sim.tanks[0], Why.KEG)
	sim._hurt(sim.tanks[2], 9999.0, null, Why.KEG)
	sim.step(1.0 / 60.0)
	see(r, sim)
	check("a keg of mine", r.count("kegs") == 1 and r.sets.ways == {Why.KEG: 1})
	for who in 2:  # I reach the goal, then Bob does
		r = fresh()
		sim = Sim.new(3)
		sim.add("me", "Ann")
		sim.add("p1", "Bob")
		r.reset()
		see(r, sim)
		sim.custom.twists = 0
		sim.map_bag = [20]
		sim.start_match()
		while not sim.goal:
			sim.map_bag = [20]
			sim.start_round()
		see(r, sim)
		fight(r, sim)
		sim._goal_point(sim.tanks[who], Vector2(640, 360), 99.0)
		sim.step(1.0 / 60.0)
		see(r, sim)
		check("a round won by its goal (%d)" % who, sim.ph == Sim.Ph.OVER and r.sets.goals == ({20: 1} if who == 0 else {}))
	r = fresh()
	sim = game(r, 1, 3, 1)
	var helped: int = sim.tanks.find_custom(func(p): return Modes.mates(1, p.c, sim.tanks[0].c))
	sim._event(Sim.Ev.RESCUE, Vector2.ZERO, sim.tanks[helped].c, sim.tanks[0].c)
	sim._event(Sim.Ev.RESCUE, Vector2.ZERO, sim.tanks[0].c, sim.tanks[helped].c)
	see(r, sim)
	check("a rescue counts for the helper", r.count("rescues") == 1)
	for own in [0, 1]:
		r = fresh()
		sim = game(r, 2, 0, 5)
		sim._event(Sim.Ev.SPLASH, Vector2.ZERO, sim.tanks[1].c, sim.tanks[0].c, 1)
		sim._event(Sim.Ev.SPLASH, Vector2.ZERO, sim.tanks[0].c, sim.tanks[0].c, 1)
		sim._event(Sim.Ev.SPLASH, Vector2.ZERO, sim.tanks[1].c, 255, 2)
		sim.tanks[0].spills = own
		sim.tanks[1].spills = 2
		sim.step(1.0 / 60.0)
		see(r, sim)
		check("cauldrons (%d in mine)" % own, r.count("spills") == 1 and r.count("rounds_won") == 1 and r.count("lids") == 1 - own)

	# retired achievements
	r = fresh()
	var some := Feats.listed({}).size()
	r._add("hops", 5000)
	r._check()
	check("retired ones can't be earned or seen", not r.has("hops") and some == Feats.LIST.filter(func(f): return not f.has("retired")).size())
	check("but whoever has one keeps it", Feats.listed({"hops": 1}).size() == some + 1)
	for f in Feats.LIST:
		if f.has("retired"):
			check("%s unlocks nothing" % f.name, Looks.earned_by(f.id) == "")
		check_quiet("%s says how many" % f.name, not "%" in Feats.text(f))

	# under a train
	r = fresh()
	sim = game(r, 2, 0)
	for i in 2:  # knocked under it by me, then nobody's doing
		var other: Sim.Tank = sim.tanks[1]
		other.hp = 10.0
		other.ward = 0.0
		other.shover = sim.tanks[0]
		other.shoved_t = sim.t if i == 0 else -9.0
		other.struck_t = -9.0
		other.struck = true
		sim.step(1.0 / 60.0)
		see(r, sim)
		check("a train finishes them off", not other.alive)
		fight(r, sim)
	check("right on time, once", r.count("trains") == 1 and r.count("kills") == 1)

	# bosses, in Boss Fight and in the adventure
	for solo in [false, true]:
		for by in 3:  # one finishes the boss off, or it was me, or I am the boss
			r = fresh()
			sim = game(r, 3, 0, 3)
			sim.boss = sim.tanks[0 if by == 2 else 2].c
			var ros := sim.roster()
			ros.solo = solo
			ros.boss_kind = 1
			kill(sim, 2, by % 2)
			if by == 2: kill(sim, 1, 0)
			for i in 60 * 8:
				r.follow(sim.snapshot(), ros, sim.tanks[0].c)
				sim.step(1.0 / 60.0)
				if sim.ph != Sim.Ph.FIGHT and sim.ph != Sim.Ph.OVER:
					break
			var frost := Feats.LIST[Feats.at("foe_frost")]
			check("Frostbite is beaten by hunters (%d, solo %s)" % [by, solo], r.progress(frost) == (1 if by < 2 else 0) and r.progress(Feats.LIST[Feats.at("foe_king")]) == 0)
			check("adventure rounds aren't match rounds", (r.count("rounds") == 0 and r.sets.maps.is_empty()) if solo else r.count("rounds") > 0)

	# the adventure tells the rest itself
	r = fresh()
	r.quest("start")
	r.quest("battle", {"boss": false, "hurt": 0.0})
	check("the first battle", r.count("quest_battles") == 1 and r.count("quest_clean") == 0 and r.count("quest_bosses") == 0)
	r.quest("battle", {"boss": true, "hurt": 3.0})
	r.quest("battle", {"boss": true})
	check("a hurt boss win isn't a clean one", r.count("quest_clean") == 0 and r.count("quest_bosses") == 2)
	r.quest("battle", {"boss": true, "hurt": 0.0})
	check("unhurt", r.has("quest_clean"))
	r.quest("won", {"hearts_lost": 1, "seconds": 900.0, "level": 1})
	check("a heart short", r.has("quest_won") and not r.has("quest_hearts") and not r.has("quest_hard") and r.count("quest_best") == 900)
	r.quest("won", {"hearts_lost": 0, "seconds": 1000, "level": 2})
	r.quest("won")
	check("the best time stays, junk does no harm", r.has("quest_hearts") and r.has("quest_hard") and r.count("quest_best") == 900 and r.count("quest_won") == 3)
	check("and it is saved", Record.new(r.file).count("quest_won") == 3)
	check("a finished run opens one step of extra trouble", r.count("quest_open") == 1)
	r.quest("won", {"trouble": 1, "class": "dozer"})
	r.quest("won", {"trouble": 0, "class": "show"})
	check("the next one the next, an easier one takes nothing away", r.count("quest_open") == 2 and r.has("quest_class") and r.sets.quest_classes.has(Cards.at("dozer")))
	r.quest("won", {"trouble": Quest.TROUBLE.size()})
	check("and it ends there", r.count("quest_open") == Quest.TROUBLE.size() and r.has("quest_worst"))

	# a whole adventure on Easy, with a bot in my seat
	r = fresh()
	r.reset()
	var q := QuestSim.new()
	q.news.connect(func(what, facts): r.quest(what, facts))
	q.begin("Ann", 0)
	q.you.bot = true
	q.you.skill = 2
	for i in 60 * 60 * 40:
		if q.at in ["won", "lost"]:
			break
		if q.at != "battle":
			q.pick(q.bot_choice())
		elif q.boss >= 0:
			q.tanks[1].hp = minf(q.tanks[1].hp, 40.0)  # what counts here is that the boss falls
		q.step(1.0 / 60.0)
		r.follow(q.snapshot(), q.roster(), q.you.c)
	print("%s after %d battles, %d bosses, %s" % [q.at, r.count("quest_battles"), r.count("quest_bosses"), r.sets.foes])
	check("the run counts once", r.count("quest_runs") == 1 and r.count("quest_battles") == q.run.battles and r.count("quest_won") == int(q.at == "won"))
	check("every boss on the way", r.count("quest_bosses") >= 1 and r.sets.foes.size() == r.count("quest_bosses"))
	check("nothing goes to the matches", r.count("wins") + r.count("rounds") + r.count("matches") == 0 and r.sets.maps.is_empty() and r.count("kills") > 0)

	# friends: the same one under another name, runs, and what is said about it
	r = fresh()
	var said := []
	r.rivalry.connect(func(title, text): said.append([title, text]))
	var bob := {"c": 1, "name": "Bob", "bot": false, "away": false, "mark": 7, "cards": [Cards.at("dozer")]}
	var ann := {"c": 0, "name": "Ann", "bot": false, "away": false, "mark": r.mark, "cards": [Cards.at("van")]}
	var two := {"mode": 0, "players": [ann, bob]}
	for i in 3:
		r._played(bob, two, 0, false, 1)
	check("three lost in a row (%s)" % [said], r.friends.list[0].run == -3 and r.friends.list[0].lost == 3 and said == [["On a run", "Bob won the last 3 against you."]] and r.versus("Bob") == "Bob leads you 3 to 0.")
	bob.name = "Bobby"
	r._played(bob, two, 0, true, 0)
	check("a new name is the same friend", r.friends.list.size() == 1 and r.friends.list[0].name == "Bobby" and r.versus("Bobby") == "Bobby leads you 3 to 1." and r.versus("Bob") == "")
	check("a run ended", said[-1][0] == "Streak over" and r.count("streaks_ended") == 1 and r.friends.list[0].worst == 3)
	r._played(bob, two, 0, false, 2)
	check("someone else won: no change", r.friends.list[0].run == 1 and r.friends.list[0].matches == 5 and r.friends.list[0].lost == 3)
	check("their favourite class", Friends.favourite(r.friends.list[0]) == Cards.at("dozer"))
	r._played(bob.merged({"mark": 8}, true), two, 0, true, 0)
	check("two people of one name are two people", r.friends.list.size() == 2)
	r._played(bob.merged({"mark": r.mark, "name": "Twin"}, true), two, 0, true, 0)
	check("a copy on the same computer goes by its name", r.friends.list[-1].name == "Twin" and r.friends.list[-1].mark == 0)
	r._played(bob, two.merged({"mode": 1}, true), 3, true, 1) if Modes.mates(1, 3, 1) else r._played(bob, two.merged({"mode": 1}, true), 2, true, 1)
	check("teammates have no score", r.friends.list[-1].matches == 5 and r.friends.list[-1].with_won == 1 and r.count("friend_with") == 1)
	check("still one evening", r.friends.list[-1].evenings == 1)
	r.friends.list[-1].last -= Friends.EVENING + 9
	r._played(bob, two, 0, true, 0)
	check("and then another", r.friends.list[-1].evenings == 2 and r.count("friend_evenings") == 2)
	said.clear()
	r._greet(two, 0)
	r._greet(two, 0)
	check("old scores come up once a game (%s)" % [said], said.size() == 1 and said[0] == ["Old scores", "Bobby leads you 3 to 2."])
	for i in 60:
		r.friends.meet({"name": "F%d" % i})
	check("not without end", r.friends.list.size() == Friends.MOST)
	var was := Friends.new()
	was.unpack(null, [["Bob", [5.0, 6.0, 4.0, 3.0]], ["", 2.0]])
	check("a record from before is taken over", was.list.size() == 1 and was.list[0].wins == 3 and was.list[0].lost == 1 and was.list[0].kills == 5)
	check("and gets the mark of whoever has that name", was.meet({"name": "Bob", "mark": 9}).kills == 5 and was.list[0].mark == 9)

	# whole matches, seen by a guest through the packets
	r = fresh()
	said.clear()
	r.rivalry.connect(func(title, text): said.append([title, text]))
	sim = game(r, 2, 0, 0, 1)
	sim.tanks[1].mark = 7
	to_end(r, sim, 1)
	check("a lost match", r.friends.list[-1].lost == 1 and r.friends.list[-1].mark == 7 and r.friends.list[-1].run == -1)

	# a match with other numbers
	r = fresh()
	sim = Sim.new(3)
	sim.add("me", "Ann")
	sim.add("p1", "Bob")
	sim.custom.twists = 0
	sim.start_match()
	for i in 200:
		sim.step(1.0 / 60.0)
		var just_fun := sim.roster()
		just_fun.counts = false
		r.follow(sim.snapshot(), just_fun, me.c)
	check("just for fun leaves no trace", r.counts.values().all(func(n): return n == 0))

	# the file
	r = fresh()
	sim = game(r, 2, 0)
	to_end(r, sim, 0)
	r.reset()
	var back := Record.new(r.file)
	check("everything comes back", back.counts == r.counts and back.sets == r.sets and back.done == r.done and JSON.stringify(back.friends.list) == JSON.stringify(r.friends.list) and back.mark == r.mark and r.mark > 0 and r.done.size() > 3)
	back._add("hops")
	back.save()
	var f := FileAccess.open(r.file, FileAccess.WRITE)
	f.store_string("{\"counts\": {\"wi")
	f.close()
	check("half a file falls back to the save before", Record.new(r.file).count("wins") == 1)
	for junk in ["[]", "{\"counts\": 3, \"sets\": {\"maps\": [1], \"cards\": {\"x\": 2, \"3\": -1, \"4\": 2}}, \"rivals\": [[1, 2], [\"Bo\", [1, 2, 3]], [\"Al\", [1, 2, 3, null]]], \"friends\": [3, {}, {\"name\": 4}], \"done\": {\"win1\": \"yes\"}}"]:
		f = FileAccess.open(folder + "/junk.json", FileAccess.WRITE)
		f.store_string(junk)
		f.close()
		var j := Record.new(folder + "/junk.json")
		check("junk does no harm", j.count("wins") == 0 and j.friends.list.is_empty() and j.done.is_empty() and j.sets.maps.is_empty())
	f = FileAccess.open(folder + "/new.json", FileAccess.WRITE)
	f.store_string("{\"counts\": {\"hops\": 7, \"moonwalks\": 3}, \"done\": {\"moonwalk\": 5}}")
	f.close()
	var newer := Record.new(folder + "/new.json")
	newer._add("hops")
	newer.save()
	newer = Record.new(folder + "/new.json")
	check("what a newer copy wrote is kept", newer.count("moonwalks") == 3 and newer.has("moonwalk") and newer.count("hops") == 8)
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	print("record: %d problems" % bad)
	quit(1 if bad else 0)


func check_quiet(what: String, ok: bool) -> void:
	if not ok:
		check(what, false)
