extends SceneTree
## Bots of different levels fight each other. Harder ones must win clearly more, whatever the cards, rules and maps.
## Run: godot --headless --path . -s tests/bots_test.gd -- [rounds] [seed] [level] [level] [players]
## With two levels it only tries those (-1 is the old, simple bots) and prints details. Without them it checks every step up.

const DT := 1.0 / 60.0
var bad := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var rounds := int(a[0]) if a else 60
	seed(int(a[1]) if a.size() > 1 else 1)
	if a.size() > 3:
		_versus(int(a[2]), int(a[3]), rounds, int(a[4]) if a.size() > 4 else 2, true)
	else:
		_check("Normal beats Easy", _versus(1, 0, rounds, 2, false), 0.65)
		_check("Hard beats Normal", _versus(2, 1, rounds, 2, false), 0.55)
		_check("Hard beats the old bots", _versus(2, Sim.CLASSIC, rounds, 2, false), 0.55)  # 72% over 260 rounds
		_picks()
		_answers()
		_teamwork()
		_ball_sense()
		_map_sense()
		_last_point()
		_goals()
		_plans()
		for i in Sim.SKILLS.size():
			_dark(i, "Bot", 24)
		for r in Rivals.LIST:
			_dark(1, r.name, 4)
	print("bot problems: ", bad)
	quit(1 if bad else 0)


func _check(what: String, got: float, least: float) -> void:
	var ok := got >= least
	print("%s  %s: %d%% of rounds" % ["ok   " if ok else "WRONG", what, roundi(got * 100.0)])
	bad += int(not ok)


## The share of decided rounds the first level wins. Everyone else in the round plays at the second level.
func _versus(one: int, two: int, rounds: int, players: int, tell: bool) -> float:
	var wins := 0
	var decided := 0
	var time := 0.0
	var worst := 0
	var spent := 0
	var steps := 0
	var by_map := {}
	var why := {"foe": 0, "self or world": 0}
	for g in rounds:
		var s := Sim.new(5)
		for i in players:
			s.add("bot%d" % i, "Bot", true).skill = one if i == 0 else two
		var up := range(Cards.LIST.size()).filter(func(c): return Cards.LIST[c].kind != "rule")
		var rule := Cards.laws()
		var n := randi() % 6
		for p in s.tanks:
			for i in n:
				p.cards.append(up.pick_random())
		for i in randi() % 3:
			s.rules.append(rule.pick_random())
		s.start_round()
		while s.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and s.clock < 90.0:
			var at := Time.get_ticks_usec()
			s.step(DT)
			var used := Time.get_ticks_usec() - at
			spent += used
			steps += 1
			worst = maxi(worst, used)
		time += s.clock
		for p in s.tanks:
			if not p.alive:
				why["foe" if p.killer else "self or world"] += 1
		var name: String = Maps.LIST[s.map].name
		by_map[name] = by_map.get(name, Vector2i.ZERO) + Vector2i(int(s.winner == 0), int(s.winner >= 0))
		if s.winner >= 0:
			decided += 1
			wins += int(s.winner == 0)
	if tell:
		print("%d against %d, %d players: won %d of %d, %.1f s a round, deaths %s" % [one, two, players, wins, decided, time / rounds, why])
		print("a step takes %.2f ms, at worst %.1f ms" % [spent / 1000.0 / steps, worst / 1000.0])
		print(by_map)
	return float(wins) / maxi(1, decided)


## Under Lights Out a bot must act exactly the same wherever the things it can't see are.
func _dark(level: int, who: String, times: int) -> void:
	var was := bad
	var lit := 0
	for g in times:
		var acts := []
		for far in [Vector2(1100, 120), Vector2(1000, 600), Vector2(1240, 360)]:
			acts.append(_wander(level, g, far, true, who))
		if acts[0] != acts[1] or acts[0] != acts[2] or acts[0].size() < 60:
			bad += 1
		lit += int(_wander(level, g, Vector2(1100, 120), false, who) != _wander(level, g, Vector2(1000, 600), false, who))
	print("%s  %s: knows nothing beyond the light under Lights Out" % ["ok   " if bad == was else "WRONG", Sim.SKILLS[level].name if who == "Bot" else who])
	_check("the same test notices when they can see", lit / float(times), 0.75)


## What a bot does for a while on the left side, with a foe, its bolts and everything else over at `far`.
func _wander(level: int, g: int, far: Vector2, dark: bool, who: String) -> Array:
	var s := Sim.new(5)
	s.skill = level
	var p := s.add("bot1", who, true)
	var foe := s.add("bot2", "Bot", true)
	var third := s.add("bot3", "Bot", true)
	s.start_match()
	s.map = 0
	s.broken = 0  # the first map may have had doors in the floor
	s.ph = Sim.Ph.FIGHT
	s.rules = [Cards.at("fog")] if dark else []
	for q in [p, foe, third]:
		q.s = Cards.stats([Cards.at("bouncy")], s.rules)
		q.hp = q.s.hp * 0.5
	p.pos = Vector2(200, 360)
	foe.pos = far
	third.pos = far + Vector2(0, 40)
	s.potato = foe
	s.snacks.assign([far + Vector2(-30, 0)])
	s.meteors.append({"pos": far, "t": 1.0})
	s.mines.append({"pos": far + Vector2(-40, 0), "o": foe, "arm": 0.0})
	s.puddles.append({"pos": far + Vector2(-50, 0), "o": foe, "t": 5.0})
	s.twins.append({"pos": far + Vector2(-60, 0), "o": foe, "t": 6.0})
	s.flowers.append({"pos": far + Vector2(-65, 0), "o": foe, "up": true, "t": 0.0})
	foe.s.ram = 50.0
	foe.haunt = 5.0 if g % 4 == 3 else 0.0
	foe.deep = 5.0 if g % 4 == 2 else 0.0
	third.wagon_at = PackedVector3Array([Vector3(far.x - 80.0, far.y, 0.0)])
	var b := s._bolt(foe, far + Vector2(-70, 0), PI, foe.s)
	b.age = 1.0
	b.id = 7
	s.bolts.append(b)
	s.goal = {}  # the first map may have had one
	if g % 3 == 0 and g % 2:  # a goal of the map's own: the foe has the trophy, or it lies next to it, or it is in the ring in the middle
		s.goal = [{"kind": "trophy", "need": 1, "at": far}, {"kind": "ring", "need": 5, "at": Vector2(640, 360), "r": 70.0}, {"kind": "gems", "need": 3, "spots": [far]},
			{"kind": "race", "need": 6, "spots": [Vector2(130, 140), far, far + Vector2(0, 30), Vector2(130, 580)]}][g / 6 % 4]
		s.goal_by = foe if s.goal.kind in ["trophy", "ring"] and g % 12 != 9 else null
		s.goal_at = Vector2(640, 360) if s.goal.kind == "ring" else far + Vector2(0, -20) if not s.goal_by else Vector2.INF
		for q in s.tanks:
			q.home = Vector2(200, 100)
			q.seen = 0  # nor its first gate: where one's own is, everybody may know
			q.got = 0.0
		foe.got = float(s.goal.need) - 1.0
	if g % 3:  # the golden hat, on the floor over there or on the foe's head
		s.mode = Modes.LIST.find_custom(func(m): return m.id == "hat")
		s.hat_at = far + Vector2(0, -40) if g % 3 == 1 else Vector2.INF
		foe.hat = g % 3 == 2
	seed(g)
	var out := []
	var walls := Sim.live_walls(0, 0)
	for i in 240:
		var near := [foe.pos, third.pos, s.snacks[0], s.meteors[0].pos, s.mines[0].pos, s.puddles[0].pos, s.twins[0].pos, b.pos] + ([s.hat_at] if s.hat_at != Vector2.INF else [])
		if p.pos.x > 660.0:  # another place for the things could come into the light from here
			break
		if dark:
			assert(near.all(func(at): return at.distance_to(p.pos) > Sim.DARK))
		s._think(p, DT, walls, true)
		Sim.move_tank(p, DT, walls, s.rules, 0)
		out.append([p.pos, p.move, p.want_aim, p.fire, p.wards, p.hops])
	return out


## A hard bot takes the card that completes a fusion.
func _picks() -> void:
	var s := Sim.new(5)
	var p := s.add("bot", "Bot", true)
	p.skill = 2
	p.cards = [Cards.at("frost"), Cards.at("plate"), Cards.at("wheels")]
	p.offer = [Cards.at("hat"), Cards.at("boom"), Cards.at("rapid")]
	var took := range(40).filter(func(_i): return s._bot_pick(p) == 1).size()
	_check("Hard bots nearly always finish a fusion when offered one", took / 40.0, 0.75)


## What bots know about classes: no bolts into a raised shield, not into the arms of a ghost, over an enemy's flower.
func _answers() -> void:
	for what in ["shield", "ghost", "flower"]:
		var tries := 12
		var got := {false: 0.0, true: 0.0}
		for on in [false, true]:
			for g in tries:
				seed(g)
				var s := Sim.new(5)
				s.skill = 1
				var p := s.add("bot1", "Bot", true)
				var foe := s.add("foe", "Foe")
				s.start_match()
				s.map = 0
				s.ph = Sim.Ph.FIGHT
				s.rules = []
				for q in [p, foe]:
					q.s = Cards.stats([], [])
					q.hp = q.s.hp
				p.pos = Vector2(200, 560)
				foe.pos = Vector2(420, 560)
				foe.aim = PI
				foe.guard = on and what == "shield"
				foe.haunt = 5.0 if on and what == "ghost" else 0.0
				var flower := Vector2(200, 440)
				if on and what == "flower":
					s.flowers.append({"pos": flower, "o": foe, "up": true, "t": 0.0})
				var walls := Sim.live_walls(0, 0)
				var near := INF
				for i in 90:
					s._think(p, DT, walls, true)
					Sim.move_tank(p, DT, walls, s.rules, 0)
					foe.aim = foe.pos.angle_to_point(p.pos)
					near = minf(near, p.pos.distance_to(flower))
					if what == "shield":
						got[on] += float(p.fire)
				if what == "ghost":
					got[on] += p.pos.distance_to(foe.pos)
				elif what == "flower":
					got[on] += near
		var ok: bool = got[true] > got[false] + 30.0 * tries if what == "ghost" else got[true] < got[false] * 0.8
		print("%s  Normal bots know what to do about a %s: %d, without it %d" % ["ok   " if ok else "WRONG", what, got[true] / tries, got[false] / tries])
		bad += int(not ok)


## A bot in 2v2 doesn't cast while its teammate is in the way, and goes for whoever the teammate aims at.
func _teamwork() -> void:
	var casts := {}
	var same := 0
	for blocked in [false, true]:
		casts[blocked] = 0
		for g in 12:
			seed(g)
			var s := _pairs()
			var mate := s.tanks[3]
			mate.pos = Vector2(320, 560) if blocked else Vector2(200, 660)
			var walls := Sim.live_walls(0, 0)
			for i in 60:
				s._think(s.tanks[0], DT, walls, true)
				s.tanks[0].aim = s.tanks[0].want_aim
				casts[blocked] += int(s.tanks[0].fire)
	for g in 24:
		seed(g)
		var s := _pairs()
		var prey: Sim.Tank = s.tanks[1 + g % 2]
		s.tanks[1].pos = Vector2(440, 520)
		s.tanks[2].pos = Vector2(440, 620)
		s.tanks[3].pos = Vector2(200, 660)
		s.tanks[3].aim = s.tanks[3].pos.angle_to_point(prey.pos)
		for i in 20:
			s._think(s.tanks[0], DT, Sim.live_walls(0, 0), true)
		same += int(s.tanks[0].mind.foe == prey)
	var ok: bool = casts[false] > 100 and casts[true] < casts[false] * 0.1
	print("%s  bots don't cast into a teammate's back: %d, with a clear view %d" % ["ok   " if ok else "WRONG", casts[true], casts[false]])
	bad += int(not ok)
	_check("bots go for whoever their teammate aims at", same / 24.0, 0.9)


## A 2v2 fight on an open floor: 0 and 3 against 1 and 2, with one foe close and one far away.
func _pairs() -> Sim:
	var s := Sim.new(5)
	s.skill = 1
	for i in 4:
		s.add("bot%d" % i, "Bot", true)
	s.set_mode(1)
	s.start_match()
	s.map = 0
	s.broken = 0  # the first map may have had doors in the floor
	s.ph = Sim.Ph.FIGHT
	s.rules = []
	for q in s.tanks:
		q.s = Cards.stats([], [])
		q.hp = q.s.hp
	s.tanks[0].pos = Vector2(200, 560)
	s.tanks[1].pos = Vector2(460, 560)
	s.tanks[2].pos = Vector2(1100, 100)
	return s


## Cauldron Ball: a bot knows which way a ball would go, and doesn't send it home.
func _ball_sense() -> void:
	var s := Sim.new(5)
	for i in 4:
		s.add("bot%d" % i, "Bot", true).skill = 2
	s.set_mode(Modes.LIST.find_custom(func(m): return m.id == "ball"))
	s.map_bag = [0]
	s.start_round()
	s.broken = 0xffff
	var p := s.tanks[0]
	var b := s.balls[0]
	b.wait = 0.0
	b.vel = Vector2.ZERO
	var home := SimBall.corner(p.pot)
	var middle := Vector2(Sim.W, Sim.H) / 2.0
	var in_way := home.direction_to(middle)
	b.pos = home + in_way * 230.0
	p.pos = b.pos + in_way * 90.0
	p.aim = (-in_way).angle()
	_say("sees that a bolt would be an own goal", s._own_goal(p) and s._good_kick(p, b, -in_way * 400.0) < 0.0)
	var k := Sim.SKILLS[2]
	_say("rather drives away from it than into it", s._dribble(p, p.pos - in_way * 80.0, k) < s._dribble(p, p.pos + in_way * 80.0, k) - 50.0)
	p.pos = b.pos + in_way * 60.0
	_say("keeps its ward when that would throw the ball home", s._ward_kick(p) < 0.0)
	p.pos = b.pos - in_way * 60.0
	b.vel = -in_way * 300.0
	_say("but wards off a ball that comes for its cauldron", s._ward_kick(p) > 0.0)
	b.pos = middle
	b.vel = Vector2.ZERO
	p.pos = middle + in_way * -90.0
	p.aim = in_way.angle()
	_say("and sends it to another one", not s._own_goal(p) and s._good_kick(p, b, in_way * 600.0) > 0.0)
	s.rules = [Cards.at("fog")]
	s.start_round()
	b = s.balls[0]
	b.wait = 0.0
	p = s.tanks[0]
	p.pos = home + in_way * 700.0
	b.pos = home + in_way * 230.0
	p.aim = (-in_way).angle()
	_say("knows nothing of a ball in the dark", not s._own_goal(p) and s._dribble(p, b.pos, k) == 0.0)


## A bot that always thinks of the map, and somebody who stands still at `foe`.
func _on(place: String, at: Vector2, foe: Vector2, cards := [], seconds := 0.15) -> Sim:
	var s := Sim.new(5)
	s.add("me", "Me")
	s.add("bot", "Bot", true).skill = 2
	s.tanks[1].cards.assign(cards.map(func(id): return Cards.at(id)))
	s.map_bag = [Maps.LIST.find_custom(func(m): return m.name == place)]
	s.start_round()
	while s.ph == Sim.Ph.COUNT:
		s.step(DT)
	s.tanks[0].pos = foe
	s.tanks[1].pos = at
	for i in roundi(seconds / DT):
		s.step(DT)
	return s


func _map_sense() -> void:
	var tell := func(what: String, good: bool): _tell("a bot " + what, good)
	var s := _on("Crossroads", Vector2(640, 440), Vector2(640, 640))
	tell.call("rings a bell to get at someone behind a door", s.tanks[1].mind.spot.distance_to(Vector2(640, 360)) < 1.0)
	s = _on("Paper Town", Vector2(200, 200), Vector2(440, 200))
	tell.call("shoots through paper", s.tanks[1].mind.spot != Vector2.INF and not s.tanks[1].mind.clear)
	s = _on("Mail Tubes", Vector2(200, 360), Vector2(1100, 360))
	tell.call("shoots through a tunnel", s.tanks[1].mind.spot.distance_to(Vector2(62, 360)) < 1.0)
	s = _on("Two Bridges", Vector2(400, 360), Vector2(553, 360), ["shove"])
	tell.call("sees that a push would drop someone into the water", s._over_the_edge(s.tanks[1].mind, Vector2.RIGHT) > 0.9 and s._over_the_edge(s.tanks[1].mind, Vector2.LEFT) == 0.0)
	var fell := 0
	for i in 10:
		s = _on("Two Bridges", Vector2(400, 360), Vector2(549, 360), ["ram"], 0.02)
		for n in 300:
			s.tanks[0].hp = 100.0
			s.step(DT)
			if s.events.any(func(e): return e[1] == Sim.Ev.FALL and e[4] == 0):
				fell += 1
				break
	tell.call("with a Battering Ram drives people into the water (%d of 10)" % fell, fell >= 5)
	s = _on("Conveyor Lanes", Vector2(640, 250), Vector2(300, 464))
	tell.call("allows for belts", s._carried(s.tanks[1].mind).x > 100.0)
	var place := Maps.LIST.find_custom(func(m): return m.has("solids") and not m.get("retired", false) and m.solids.any(func(w): return w is Dictionary and w.has("keg")))
	var keg: Vector2 = Maps.LIST[place].solids.filter(func(w): return w is Dictionary and w.has("keg"))[0].at
	s = _on(Maps.LIST[place].name, Vector2(60, 60), Vector2(60, 660))
	s.broken = Maps.every_solid(place).reduce(func(bits, w): return bits | (0 if w.keg and w.a == keg else 1 << w.i), 0)
	var walls := s.live_walls(place, s.broken, s.t)
	var bot := s.tanks[1]
	bot.pos = keg + (Vector2(640, 360) - keg).normalized() * 250.0 if keg.distance_to(Vector2(640, 360)) > 60.0 else keg + Vector2(250, 0)
	var way := keg.direction_to(bot.pos)
	s.tanks[0].pos = keg - way * 70.0
	bot.mind.trick_t = 9.0
	bot.mind.tricky = true
	bot.mind.foe = s.tanks[0]
	bot.mind.body = s.tanks[0]
	tell.call("shoots a keg next to someone", s._worth_a_shot(bot, bot.mind, walls).distance_to(keg) < 1.0)
	bot.pos = keg + way * 90.0
	tell.call("but not one next to itself", s._worth_a_shot(bot, bot.mind, walls) == Vector2.INF)
	s._light(Maps.every_solid(place).filter(func(w): return w.keg and w.a == keg)[0].i, bot)
	tell.call("and gets away from one that is lit", s._bangs(bot, bot.mind, keg + way * 80.0) > s._bangs(bot, bot.mind, keg + way * 160.0) + 50.0)
	s = _on("The Cutting Mat", Vector2(300, 200), Vector2(640, 200), ["mines"])
	var cook := s.tanks[1]
	cook.s.brew = 1
	s.mines.assign([{"pos": Vector2(330, 120), "o": cook, "arm": -1.0}, {"pos": Vector2(430, 120), "o": cook, "arm": -1.0}])
	cook.pos = Vector2(200, 120)
	cook.want_aim = 0.0
	cook.mind.foe = s.tanks[0]
	cook.mind.body = s.tanks[0]
	s.tanks[0].vel = Vector2.ZERO
	s.tanks[0].pos = Vector2(480, 120)
	tell.call("shoots its nearest potion when that sets off one next to the foe", s._good_potion(cook, cook.mind, []) == Vector2(330, 120))
	s.tanks[0].pos = Vector2(900, 500)
	tell.call("but not for nothing", s._good_potion(cook, cook.mind, []) == Vector2.INF)
	s = _on("Trapdoor Hall", Vector2(200, 150), Vector2(700, 100))
	var brave := s.tanks[1]
	var trap: Dictionary = Maps.LIST[s.map].traps[0]
	var on := trap.box.get_center() as Vector2
	brave.mind.tricky = true
	s.t = trap.every * (trap.open + 0.05 - trap.get("phase", 0.0))
	tell.call("drives over a trapdoor that has just shut", not s._no_floor(brave, on, 0.0))
	s.t = trap.every * (1.0 - trap.get("phase", 0.0)) - 0.4
	tell.call("but not over one that is about to open", s._no_floor(brave, on, 0.0))
	brave.mind.tricky = false
	s.t = trap.every * (trap.open + 0.05 - trap.get("phase", 0.0))
	tell.call("nor over any while it doesn't think of it", s._no_floor(brave, on, 0.0))


## Only one bot goes for somebody who is about to win the match, and not always the same one.
func _last_point() -> void:
	var s := Sim.new(5)
	for i in 4:
		s.add_rival(["hexy", "mort", "prestor", "gandolf"][i])
	s.start_match()
	var lead := s.tanks[0]
	lead.wins = s.target - 1
	lead.half = Modes.need(s.mode, s.tanks.size()) - 1
	s.stakes = Stakes.Stage.POINT
	var who := {}
	var one := true
	for r in range(1, 7):
		s.round_no = r
		var after := s.tanks.filter(func(p): return s._is_after(p, lead))
		one = one and after.size() == 1 and after[0] != lead
		who[after[0] if after else null] = true
	for p in s.tanks:
		p.rival = Rivals.find("hexy")
	_tell("and only those it suits", not s.tanks.any(func(p): return s._is_after(p, lead)))
	s.stakes = Stakes.Stage.LATE
	_tell("one bot goes for whoever is about to win, taking turns", one and who.size() == 3 and not s.tanks.any(func(p): return s._is_after(p, lead)))


## Maps with a goal of their own: bots go for it, and get in the way of whoever is about to reach it.
func _goals() -> void:
	var at_map := func(kind: String) -> Sim:
		var s := Sim.new(5)
		s.skill = 1
		for i in 2:
			s.add("b%d" % i, "Plain", true)
		s.map_bag = [Maps.LIST.find_custom(func(m): return m.get("win", {}).get("kind", "") == kind)]
		s.start_round()
		while s.ph == Sim.Ph.COUNT:
			s.step(1.0 / 60.0)
		for i in 12:
			s.step(1.0 / 60.0)
		for p in s.tanks:
			p.mind.wants = true
			p.mind.goal_t = INF
			p.mind.prize = Vector2.INF
		return s
	var s: Sim = at_map.call("trophy")
	var a := s.tanks[0]
	var b := s.tanks[1]
	s._mind_the_goal(a, a.mind)
	_tell("a bot goes for the trophy", a.mind.prize == s.goal_at)
	s.goal_by = a
	s.goal_at = Vector2.INF
	a.pos = Vector2(640, 360)
	b.pos = s.goal_home(a).move_toward(a.pos, 80.0)
	b.mind.wants = false
	s._mind_the_goal(a, a.mind)
	s._mind_the_goal(b, b.mind)
	_tell("brings it home", a.mind.prize == s.goal_home(a))
	_tell("and is stopped on the way, even by those who don't care", b.mind.prize != Vector2.INF and b.mind.prize.distance_to(s.goal_home(a)) < a.pos.distance_to(s.goal_home(a)) and s._goal_foe(b, a) > 0.0)
	s = at_map.call("ring")
	a = s.tanks[0]
	b = s.tanks[1]
	s.goal_by = null
	a.pos = s.goal_at + Vector2(0, 250)
	b.pos = s.goal_at + Vector2(0, -250)
	s._mind_the_goal(a, a.mind)
	_tell("a bot goes for an empty ring", a.mind.prize == s.goal_at)
	b.pos = s.goal_at
	s.goal_by = b
	a.mind.prize = Vector2.INF
	s._mind_the_goal(a, a.mind)
	_tell("but not into one with an enemy in it", a.mind.prize != s.goal_at)
	b.got = float(s.goal.need) - 0.5
	s._mind_the_goal(a, a.mind)
	_tell("unless that enemy has nearly won", a.mind.prize == s.goal_at)
	a.mind.prize = Vector2.INF
	s.goal_by = a
	s._mind_the_goal(a, a.mind)
	_tell("and it doesn't stay in a ring of its own", a.mind.prize == Vector2.INF)
	s = at_map.call("race")
	a = s.tanks[0]
	b = s.tanks[1]
	b.got = float(s.goal.need) - 1.0
	var last: Vector2 = s._next_spot(b)
	b.pos = last.move_toward(Vector2(640, 360), 300.0)
	a.pos = last.move_toward(Vector2(640, 360), 150.0)
	s._mind_the_goal(a, a.mind)
	_tell("a bot gets in the way of whoever has one gate left", a.mind.prize.distance_to(b.pos) < last.distance_to(b.pos) and a.mind.prize != s._next_spot(a))
	b.got = 1.0
	s._mind_the_goal(a, a.mind)
	_tell("and races on otherwise", a.mind.prize == s._next_spot(a))
	s = at_map.call("paint")
	a = s.tanks[0]
	b = s.tanks[1]
	a.mind.foe = null
	b.pos = Vector2(60, 60)
	var at := func(i: int) -> Vector2: return Maps.every_solid(s.map)[i].middle()
	var picks := func() -> Array:
		var out := []
		for x in 12:
			for y in 7:
				a.pos = Vector2(90 + x * 100, 60 + y * 100)
				out.append(s._goal_shot(a, a.mind, []))
		return out
	for i: int in s.goal.bumpers:
		s.goal_paint[i] = a
	_tell("a bot leaves its own bumpers alone", picks.call().all(func(v): return v == Vector2.INF))
	s.goal_paint[s.goal.bumpers[0]] = b
	s.goal_paint.erase(s.goal.bumpers[1])
	var before: int = picks.call().count(at.call(s.goal.bumpers[0]))
	b.got = float(s.goal.need) - 1.0
	_tell("and rather paints over one of whoever has the most", picks.call().count(at.call(s.goal.bumpers[0])) > before)


func _plans() -> void:
	var seen := {}
	var few := {}
	for i in 60:
		var s := Sim.new(5)
		s.add("one", "One", true)
		s.add("two", "Mort", true)
		for n in 2 if i % 2 else 0:
			s.add("more%d" % n, "More", true)
		s.start_round()
		while s.ph != Sim.Ph.FIGHT or s.clock < 0.2:
			s.step(DT)
		(seen if i % 2 else few)[s.tanks[0].mind.plan] = true
		if s.tanks[1].mind.plan and not Rivals.LIST[Rivals.find("mort")].plans.has(s.tanks[1].mind.plan):
			_tell("a rival only does what suits them", false)
	_tell("bots set out with different plans: " + ", ".join(seen.keys()), seen.size() >= 5 and seen.has("late"))
	_tell("nobody lets the others fight first when there is only one of them", not few.has("late"))


func _tell(what: String, good: bool) -> void:
	print("%s  %s" % ["ok   " if good else "WRONG", what])
	bad += int(not good)


func _say(what: String, good: bool) -> void:
	print("%s  Cauldron Ball, a bot %s" % ["ok   " if good else "WRONG", what])
	bad += int(not good)
