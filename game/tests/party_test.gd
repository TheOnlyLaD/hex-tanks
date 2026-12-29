extends SceneTree
## Everything in sim_party.gd, and Secret Santa: one check or more for each card, fusion and house rule about messing with friends.
##   godot --headless --path . -s res://tests/party_test.gd

var bad := 0


func check(what: String, ok: bool, detail: Variant = "") -> void:
	print("%s %s %s" % ["ok   " if ok else "WRONG", what, "" if ok else detail])
	bad += int(not ok)


func _init() -> void:
	seed(5)
	_steals()
	_deals()
	_debts()
	_fame()
	_hugs()
	_pain()
	_ropes()
	_picnic()
	_santa()
	_bots()
	_sends()
	print("party problems: ", bad)
	quit(1 if bad else 0)


## A fight on an open map between tanks that stand still, 200 apart, with these cards.
func _fight(hands: Array, rules := [], mode := 0) -> Sim:
	var s := Sim.new()
	s.custom.twists = 0
	s.custom.starters = 0
	for i in hands.size():
		s.add("p%d" % i, "P%d" % i)
	s.set_mode(mode)
	s.start_match()
	for i in hands.size():
		s.tanks[i].cards = hands[i].map(func(id): return Cards.at(id))
	s.rules = rules.map(func(id): return Cards.at(id))
	s.start_round()
	s.map = 0
	s.broken = 0xffff
	s._place()
	for i in hands.size():
		s.tanks[i].pos = Vector2(400 + 200 * i, 360)
	s.ph = Sim.Ph.FIGHT
	return s


## A bolt from one tank hits another.
func _hit(s: Sim, from: int, to: int, d := 20.0) -> void:
	var b := s._bolt(s.tanks[from], s.tanks[to].pos, 0.0, s.tanks[from].s)
	b.d = d
	s._strike(b, s.tanks[to])


func _wait(s: Sim, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		s.step(1.0 / 60.0)


func _seen(s: Sim, what: Sim.Ev) -> int:
	return s.events.filter(func(e): return e[1] == what).size()


func _steals() -> void:
	var s := _fight([["fingers"], ["wheels", "wheels"], ["plate"]])
	var p := s.tanks[0]
	var q := s.tanks[1]
	var fast: float = q.s.spd
	_hit(s, 0, 1)
	check("a hit steals an upgrade", p.loot == [Cards.at("wheels")] and q.lost == p.loot and p.tally.stolen == 1.0 and _seen(s, Sim.Ev.STEAL) == 1, [p.loot, q.lost])
	check("it works for the thief and no longer for its owner", p.s.spd > 250.0 and q.s.spd < fast and q.cards.size() == 2, [p.s.spd, q.s.spd, fast])
	_hit(s, 0, 1)
	_hit(s, 0, 2)
	var pan := _fight([["fingers", "fingers"], ["pan", "magnet"]])
	pan.tanks[1].stuck_on = [10.0, 10.0] as Array[float]
	_hit(pan, 0, 1)
	pan.snapshot()
	pan._cast(pan.tanks[1])
	check("what stuck to a stolen frying pan is gone with it", pan.tanks[1].lost.size() == 1 and pan.tanks[1].stuck_on.is_empty() and not pan.tanks[1].s.fridge)
	check("only the first hit of a round", p.loot.size() == 1 and s.tanks[2].lost.is_empty())
	s.start_round()
	check("in the next round everyone has their own again", p.loot.is_empty() and q.lost.is_empty() and q.s.spd == fast and p.robbed.is_empty())
	s = _fight([["fingers"], []])
	s.tanks[0].hp = 50.0
	_hit(s, 0, 1, 0.0)
	check("somebody without upgrades pays with health", s.tanks[0].hp == 50.0 + Sim.CRUMBS and s.tanks[0].loot.is_empty() and s.tanks[1].hp < s.tanks[1].s.hp, s.tanks[0].hp)
	s = _fight([["fingers"], ["dozer", "bump"]])
	_hit(s, 0, 1)
	check("a class and what only it can use stay where they are", s.tanks[0].loot.is_empty() and s.tanks[1].s.dozer == 1)
	s = _fight([["fingers"], ["spare", "bubble"]])
	for i in 2:
		s.tanks[0].robbed = {}
		_wait(s, 0.1)
		s.tanks[1].bubble = false
		_hit(s, 0, 1)
	check("comebacks and bubbles move along", s.tanks[0].lives == 1 and s.tanks[1].lives == 0 and s.tanks[0].bubble and not s.tanks[1].bubble, [s.tanks[0].lives, s.tanks[1].lives, s.tanks[0].bubble, s.tanks[1].bubble])
	s = _fight([["fingers", "plate"], ["fingers", "wheels"]])
	_hit(s, 0, 1)
	_hit(s, 1, 0)
	var all := s.tanks.map(func(t): return Cards.held(t.cards, t.loan, t.loot, t.lost))
	var sum: Array = all[0] + all[1]
	sum.sort()
	var want := ["fingers", "plate", "fingers", "wheels"].map(func(id): return Cards.at(id))
	want.sort()
	check("two thieves never make a card appear or vanish", sum == want, all)
	s = _fight([["fingers", "deal"], ["wheels", "plate", "tiny"], ["hat", "express"]])
	for i in 4:
		_hit(s, 0, 1, 1.0)
		_hit(s, 0, 2, 1.0)
	check("a Tank Robbery takes two from everyone", s.tanks[0].loot.size() == 4 and s.tanks[1].lost.size() == 2 and s.tanks[2].lost.size() == 2, s.tanks[0].loot)
	s = _fight([["fingers"], ["wheels"], ["plate"], ["hat"]], [], 1)
	_hit(s, 0, 3)
	check("not from a teammate", s.tanks[0].loot.is_empty())


func _deals() -> void:
	var s := _fight([["deal"], [], []])
	var p := s.tanks[0]
	var q := s.tanks[1]
	_hit(s, 0, 1, 10.0)
	check("no deal with someone who is worse off", not p.dealt and q.hp == q.s.hp - 10.0)
	p.hp = 30.0
	_hit(s, 0, 1, 10.0)
	check("two tanks swap health", p.hp == 100.0 and q.hp == 30.0 and _seen(s, Sim.Ev.DEAL) == 1, [p.hp, q.hp])
	p.hp = 20.0
	_hit(s, 0, 2, 10.0)
	check("once a round", p.hp == 20.0 and p.dealt)
	s.start_round()
	check("and again in the next", not p.dealt)
	s = _fight([["deal"], [], []], [], 3)
	s.boss = 1
	s._place()
	s.tanks[0].hp = 10.0
	var full := s.tanks[1].hp
	_hit(s, 0, 1, 0.0)
	check("a boss only loses some of it", s.tanks[1].hp == full - Sim.BOSS_SHARE and s.tanks[0].hp == 10.0 + Sim.BOSS_SHARE, [s.tanks[0].hp, full - s.tanks[1].hp])


func _debts() -> void:
	var s := _fight([["shark"], [], []])
	var p := s.tanks[0]
	p.hp = 40.0
	_hit(s, 0, 1, 10.0)
	check("a tank that was hit owes", s.tanks[1].owe > 2.9 and s.tanks[1].owe_to == p and _seen(s, Sim.Ev.OWE) == 1)
	_hit(s, 1, 2, 20.0)
	var left := s.tanks[1].hp
	check("hitting anyone clears the debt", s.tanks[1].owe == 0.0 and not s.snapshot().tanks[1].owing)
	_wait(s, 3.2)
	check("and nothing bites", s.tanks[1].hp == left and p.hp == 40.0 and _seen(s, Sim.Ev.SHARK) == 0)
	_hit(s, 0, 1, 10.0)
	_wait(s, 2.0)
	_hit(s, 0, 1, 10.0)
	check("a second hit gives no more time", s.tanks[1].owe < 1.1)
	left = s.tanks[1].hp
	_wait(s, 1.2)
	check("then the shark bites", is_equal_approx(s.tanks[1].hp, left - p.s.shark) and _seen(s, Sim.Ev.SHARK) == 1, [left, s.tanks[1].hp])
	check("and brings the health", is_equal_approx(p.hp, 40.0 + p.s.shark), p.hp)
	_hit(s, 0, 1, 1.0)
	s.tanks[1].hp = 5.0
	p.hp = 40.0
	_wait(s, 3.2)
	check("never more than there was", not s.tanks[1].alive and is_equal_approx(p.hp, 45.0), p.hp)
	s = _fight([["shark"], [], []])
	_hit(s, 0, 1, 1.0)
	s.tanks[0].alive = false
	left = s.tanks[1].hp
	_wait(s, 3.2)
	check("a debt ends with the shark", s.tanks[1].hp == left)


func _fame() -> void:
	var s := _fight([["fame"], ["vanish"], []])
	_hit(s, 0, 1, 1.0)
	check("a hit makes famous", s.tanks[1].fame == 5.0 and _seen(s, Sim.Ev.FAME) == 1)
	s.tanks[1].vanish = 3.0
	check("nobody famous can hide", not s.hidden(s.tanks[1]))
	s.tanks[1].pos = Vector2(700, 200)
	s.tanks[0].pos = Vector2(100, 600)
	var b := s._bolt(s.tanks[2], Vector2(400, 300), 0.0, s.tanks[2].s)
	s.bolts = [b]
	_wait(s, 0.3)
	check("anyone's bolts bend toward them", b.vel.angle() < -0.2, b.vel.angle())
	b = s._bolt(s.tanks[1], Vector2(400, 300), 0.0, s.tanks[1].s)
	s.bolts = [b]
	_wait(s, 0.3)
	check("but not their own", absf(b.vel.angle()) < 0.01, b.vel.angle())
	s = _fight([["fame", "shark"], [], []])
	s.tanks[0].hp = 40.0
	_hit(s, 0, 1, 1.0)
	var was := s.tanks[0].hp
	_hit(s, 2, 1, 20.0)
	check("a Talent Agent earns from other people's hits", is_equal_approx(s.tanks[0].hp, was + 20.0 * s.tanks[0].s.agent), s.tanks[0].hp)


func _hugs() -> void:
	var s := _fight([["hug"], [], []])
	var p := s.tanks[0]
	p.pos = Vector2(600, 360)
	s.tanks[1].pos = Vector2(800, 360)
	s.tanks[2].pos = Vector2(600, 60)
	p.wards += 1
	_wait(s, 0.6)
	check("a ward pulls enemies in, but not all the way across the floor", s.tanks[1].pos.x < 690.0 and s.tanks[1].pos.x > 630.0 and s.tanks[2].pos.y < 61.0, [s.tanks[1].pos, s.tanks[2].pos])
	s = _fight([["hug"], [], [], []], [], 1)
	s.tanks[3].pos = Vector2(400, 500)
	s.tanks[0].wards += 1
	_wait(s, 0.5)
	check("teammates stay where they are", s.tanks[3].pos.y == 500.0)


func _pain() -> void:
	var s := _fight([["misery"], [], []])
	var p := s.tanks[0]
	_hit(s, 2, 0, 20.0)
	check("the closest enemy feels part of it", is_equal_approx(s.tanks[1].hp, s.tanks[1].s.hp - 20.0 * p.s.misery) and s.tanks[2].hp == s.tanks[2].s.hp and _seen(s, Sim.Ev.PAIN) == 1, s.tanks[1].hp)
	s = _fight([["misery", "spare"], []])
	s.tanks[0].hp = 30.0
	_hit(s, 1, 0, 9999.0)
	check("a huge last blow is not shared in full", is_equal_approx(s.tanks[1].hp, s.tanks[1].s.hp - 30.0 * p.s.misery), s.tanks[1].hp)
	s = _fight([["misery"], ["misery"]])
	_hit(s, 1, 0, 20.0)
	check("pain goes one way only", s.tanks[0].hp == s.tanks[0].s.hp - 20.0, s.tanks[0].hp)
	s = _fight([["misery", "hug"], [], []])
	s.tanks[2].pos = Vector2(400, 200)
	_hit(s, 2, 0, 20.0)
	check("with Group Therapy everyone near does", s.tanks[1].hp < s.tanks[1].s.hp and s.tanks[2].hp < s.tanks[2].s.hp)
	s = _fight([["misery"], ["spare", "hat"]])
	s.tanks[0].hp = 10.0
	s.tanks[1].hp = 1.0
	_hit(s, 1, 0, 60.0)
	check("a comeback set off by pain is no trouble", _seen(s, Sim.Ev.DIE) == 1 and not s.tanks[0].alive, _seen(s, Sim.Ev.DIE))


func _ropes() -> void:
	check("two tanks share one rope, three and four make a ring", Sim.ropes([3, 1]) == [[1, 3]] and Sim.ropes([0, 1, 2]).size() == 3 and Sim.ropes([0, 1, 2, 3]) == [[0, 1], [1, 2], [2, 3], [3, 0]] and Sim.ropes([2]).is_empty())
	var s := _fight([[], []], ["rope"])
	_wait(s, 1.0)
	check("a slack rope does nothing", s.tanks[0].pos.x == 400.0)
	s.tanks[0].pos = Vector2(100, 360)
	s.tanks[1].pos = Vector2(1100, 360)
	_wait(s, 6.0)
	var far := s.tanks[0].pos.distance_to(s.tanks[1].pos)
	check("a long one pulls both together", far < Sim.ROPE + 12.0 and far > Sim.ROPE - 5.0, far)
	var at := s.tanks[1].pos.x
	s.tanks[1].bot = false
	s.tanks[0].move = Vector2.LEFT
	_wait(s, 1.2)
	check("driving off drags the other along", s.tanks[1].pos.x < at - 60.0 and s.tanks[0].pos.distance_to(s.tanks[1].pos) < Sim.ROPE + 110.0, [at, s.tanks[1].pos.x])
	check("around the back with No Edges", Sim.along(Vector2(20, 100), Vector2(1260, 100), true) == Vector2(-40, 0))
	for m in Maps.LIST.size():
		if Maps.gaps(m):
			for x in range(60, 1240, 40):
				for y in range(60, 680, 40):
					var here := Vector2(x, y)
					if Maps.over_gap(m, here, 24.0):
						continue
					var pull := Sim.tug_at(0, {0: here, 1: Vector2(640, 360)}, 20.0, false, m)
					if pull and Maps.over_gap(m, here + pull.normalized() * 30.0, 0.0):
						check("a rope never pulls anyone into a hole", false, [m, here])
						return
	check("a rope never pulls anyone into a hole", true)


func _picnic() -> void:
	var s := _fight([[], [], []], ["picnic"])
	for p in s.tanks:
		p.hp = 50.0
	_wait(s, 3.2)
	check("a blanket is laid out", s.picnic != Vector2.INF)
	s.tanks[0].pos = s.picnic
	s.tanks[1].pos = Vector2(100, 100)
	s.tanks[2].pos = Vector2(1180, 620)
	_wait(s, 1.0)
	check("alone it does nothing", s.tanks[0].hp == 50.0 and not s.picnic_on)
	s.tanks[1].pos = s.picnic + Vector2(60, 0)
	_wait(s, 1.0)
	check("two enemies on it both heal", s.tanks[0].hp > 64.0 and s.tanks[1].hp > 64.0 and s.tanks[2].hp == 50.0 and s.picnic_on, [s.tanks[0].hp, s.tanks[1].hp])
	var packed := s.snapshot().mines as PackedInt32Array
	check("everyone sees it, and that it works", packed[2] == Sim.Thing.PICNIC * 8 + 1)
	_hit(s, 0, 1, 10.0)
	check("a bad guest is remembered", s.tanks[0].tally.picnic == 1.0)
	_wait(s, 13.0)
	check("then it is packed up", s.picnic == Vector2.INF or s.picnic_t > 10.0)
	s = _fight([[], [], [], []], ["picnic"], 1)
	_wait(s, 3.2)
	s.tanks[0].hp = 50.0
	s.tanks[0].pos = s.picnic
	s.tanks[3].pos = s.picnic + Vector2(60, 0)
	_wait(s, 0.5)
	check("teammates can't have one by themselves", s.tanks[0].hp == 50.0)


func _santa() -> void:
	var s := _fight([[], [], [], []], ["santa"])
	s.winner = 2
	s.ph = Sim.Ph.OVER
	s._start_draft()
	var others := s.tanks.filter(func(p): return p.c != 2)
	check("the winner has no part in it", s.tanks[2].gift == -1 and Cards.LIST[s.tanks[2].offer[0]].kind == "rule")
	var got := others.map(func(p): return p.gift)
	got.sort()
	check("everyone else picks for one other, and gets one", got == [0, 1, 3] and others.all(func(p): return p.gift != p.c), got)
	var p: Sim.Tank = others[0]
	var q := s.gets(p)
	s.choose(p, 1)
	check("the upgrade goes to them", q.cards == [p.offer[1]] and p.cards.is_empty())
	var left: Sim.Tank = others.filter(func(x): return x.pick < 0)[0]
	var bob := s.gets(left)
	s.kick(left.id)
	check("nobody goes without because their Santa was sent away", bob.cards.size() == 1, bob.cards)
	s = _fight([[], [], [], []], ["santa"])
	s.winner = 2
	s.ph = Sim.Ph.OVER
	s._start_draft()
	left = s.tanks[0]
	var santa: Sim.Tank = s.tanks.filter(func(x): return x.gift == left.c)[0]
	s.kick(left.id)
	check("whoever picked for them picks for themselves", santa.gift == -1 and s.gets(santa) == santa and santa.offer.size() == 3)
	s = _fight([[], []], ["santa"])
	s.winner = 0
	s.ph = Sim.Ph.OVER
	s._start_draft()
	check("with one loser everyone picks for themselves", s.tanks[1].gift == -1 and s.gets(s.tanks[1]) == s.tanks[1])
	s = _fight([["dozer"], ["show"], [], ["castle"]], ["santa"])
	s.winner = 2
	var fine := true
	for i in 300:
		s.ph = Sim.Ph.OVER
		for x in s.tanks:
			x.offer = []
		s._start_draft()
		for x in s.tanks:
			if x.c != 2:
				fine = fine and x.offer.all(func(c): return Cards.LIST[c].get("class", "") in ["", Cards.class_of(s.gets(x).cards)])
	check("what is on offer suits whoever gets it", fine)


func _bots() -> void:
	var s: Sim
	var met := 0
	for go in 8:  # not every bot feels like it every time
		s = _fight([["fame"], [], []], ["picnic"])
		for p in s.tanks:
			p.bot = true
			p.pos = Vector2(300 + 250 * p.c, 500)
		s.picnic = Vector2(550, 360)
		s.picnic_t = 60.0
		s.tanks[2].hp = s.tanks[2].s.hp
		var shared := 0
		for i in 100:
			s.tanks[0].hp = 40.0
			s.tanks[1].hp = 40.0
			_wait(s, 0.1)
			shared += int(s.picnic_on)
		met += int(shared > 25)
	check("hurt bots meet at the picnic", met >= 6, met)
	var peace := 0
	for i in 60:
		s = _fight([[], []], ["picnic"])
		s.picnic = Vector2(500, 360)
		s.picnic_t = 60.0
		for p in s.tanks:
			p.bot = true
			p.pos = s.picnic + Vector2(50 * (p.c * 2 - 1), 0)
			p.hp = 50.0
		_wait(s, 1.5)
		peace += int(s.tanks[0].hp > 50.0 and s.tanks[1].hp > 50.0)
	check("some bots keep the peace there and some don't", peace > 8 and peace < 56, peace)
	var good := {true: 0, false: 0}
	for mode in [0, 1]:
		for i in 200:
			s = _fight([[], [], [], []], ["santa"], mode)
			s.skill = 2
			for p in s.tanks:
				p.bot = true
			s.tanks[0].cards = [Cards.at("boom")]
			s.tanks[2].gift = 0
			s.tanks[3].gift = 0
			var by := s.tanks[2 if Modes.mates(1, 0, 2) else 3] if mode == 1 else s.tanks[2]
			by.offer = [Cards.at("hat"), Cards.at("plate"), Cards.at("tiny")]
			good[mode == 1] += int(s._bot_pick(by) == 1)
	check("bots give friends the best upgrade and enemies the worst", good[true] > 130 and good[false] < 50, good)


func _sends() -> void:
	var s := _fight([["fingers", "fame", "shark"], ["wheels"], []], ["picnic", "rope"])
	_hit(s, 0, 1, 1.0)
	s.tanks[2].gift = 0
	var snap := Codec.unpack_snapshot(Codec.pack_snapshot(s.snapshot()))
	check("guests see who is famous and who owes", snap.tanks[1].famous and snap.tanks[1].owing and not snap.tanks[0].famous and not snap.tanks[2].owing)
	check("and still everything else in that byte", snap.tanks[1].rubble == 0 and not snap.tanks[1].hat)
	var there := Codec.unpack_roster(Codec.pack_roster(s.roster(), 0))
	check("and what was stolen, and who picks for whom", there.players[0].loot == [Cards.at("wheels")] and there.players[1].lost == [Cards.at("wheels")] and there.players[2].gift == 0)
	check("and work out the same tanks", Modes.stats(Cards.held_by(there.players[0]), there.rules, there.custom) == s.tanks[0].s and Cards.held_by(there.players[1]).is_empty())
