extends SceneTree
## Rounds with a twist: when they come, what each one does, and that it reaches a guest.
## godot --headless --path . -s tests/twists_test.gd

const DT := 1.0 / 60.0

var bad := 0


func _init() -> void:
	seed(5)
	_how_often()
	_where_none()
	_starts()
	_table()
	_cold()
	_main()
	_again()
	_wanted()
	_first()
	_own()
	_travels()
	_first_maps()
	print("problems: ", bad)
	quit(1 if bad else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("WRONG: ", what)


func _sim(players := 4, mode := 0) -> Sim:
	var s := Sim.new(9)
	s.custom.starters = 0
	for i in players:
		s.add("p%d" % i, "P%d" % i)
	s.set_mode(mode)
	s.start_match()
	return s


## A round with this twist, at the end of its countdown. On the first map unless told otherwise.
func _round(id: String, players := 4, mode := 0, map := 0) -> Sim:
	var s := _sim(players, mode)
	s.map = map
	s.broken = Maps.doors_down(map)
	s._clear()
	s._set_twist(Twists.at(id))
	s._place()
	s._seat()
	s._start_twist()
	s.ph = Sim.Ph.FIGHT
	return s


func _run(s: Sim, seconds: float) -> void:
	for i in roundi(seconds / DT):
		s.step(DT)


func _how_often() -> void:
	var with := 0
	var all := 0
	var goals := 0
	var seen := {}
	for n in 60:
		var s := _sim()
		_check(s.twist == -1, "the first round is a plain one")
		s.tanks[1].wins = 1
		var row := 0
		for i in 12:
			s.start_round()
			all += 1
			with += int(s.twist >= 0)
			goals += int(not s.goal.is_empty())
			row = 0 if s.twist >= 0 or s.goal else row + 1
			_check(row <= 3, "at most three plain rounds in a row after the first")
			if s.twist >= 0:
				seen[s.twist] = true
				_check(s.tm >= Twists.COUNT, "time to read it")
	var all_here := Twists.fitting(0, 4).size()
	_check(seen.size() == all_here, "every twist comes up, not only %s" % [seen.keys()])
	_check(with > all * 0.15 and with + goals > all * 0.4 and with + goals < all * 0.7, "%d of %d rounds have one, and %d a goal" % [with, all, goals])


func _where_none() -> void:
	var s := _sim(4, _mode("boss"))
	for i in 12:
		s.start_round()
		_check(s.twist == -1, "no twists in Boss Fight")
	var off := _sim()
	off.custom.twists = 0
	for i in 12:
		off.start_round()
		_check(off.twist == -1, "the host switched them off")
	_check(Custom.counts(off.custom), "a match without them still counts")
	var new := _sim()
	new.gentle = true
	new.start_round()
	_check(new.twist == -1, "someone new has two plain rounds first")
	_check(not Twists.fitting(1, 4).has(Twists.at("wanted")), "nobody is wanted in 2v2")
	_check(not Twists.fitting(0, 2).has(Twists.at("wanted")), "or with two tanks")


## On every map, for two to four tanks and for teams: nobody starts in a wall, over a gap, in lava or on top of someone.
func _starts() -> void:
	var rings := 0
	for n in [2, 3, 4]:
		for m in Maps.fitting(n):
			for id in ["back", "table"]:
				if Maps.LIST[m].has("lopsided"):  # no twist moves anyone here, and there is no room for it
					continue
				var s := _round(id, n, 0, m)
				if id == "back":
					if s._ring_spots().is_empty():
						continue
					rings += 1
				var walls := s.live_walls(m, s.broken, 0.0)
				for p in s.tanks:
					var where := "%s on %s with %d" % [id, Maps.LIST[m].name, n]
					_check(not walls.any(func(w): return w.touches(p.pos, p.s.r)), "in a wall: " + where)
					_check(not Maps.over_gap(m, p.pos), "over a gap: " + where)
					_check(Rect2(s.lava, s.lava, Sim.W - 2 * s.lava, Sim.H - 2 * s.lava).grow(-p.s.r).has_point(p.pos), "in the lava: " + where)
					for q in s.tanks:
						_check(q == p or q.pos.distance_to(p.pos) > p.s.r + q.s.r + 20.0, "too close: " + where)
	print("maps with room in the middle, for 2, 3 and 4 tanks: ", rings)
	var t := _round("back", 4, 1)
	var by := t.tanks.duplicate()
	by.sort_custom(func(a, b): return t.tanks[0].pos.distance_to(a.pos) < t.tanks[0].pos.distance_to(b.pos))
	_check(by[3].c != t.tanks.filter(func(q): return t.mates(q, t.tanks[0]))[0].c, "teammates stand next to each other")


func _table() -> void:
	var s := _round("table")
	_run(s, 1.0)
	_check(s.lava == Twists.EDGE, "the lava waits at first")
	_run(s, Twists.EDGE_WAITS + 4.0)
	_check(s.lava > Twists.EDGE + 40.0, "then it comes on")


func _cold() -> void:
	var s := _round("cold")
	s.tanks[0].fire = true
	s.tanks[1].shots += 1
	_run(s, Twists.COLD - 0.1)
	_check(s.bolts.is_empty(), "nobody casts while the wands are cold")
	_check(s.snapshot().tm > 0.0, "the time left is on screen")
	_run(s, 0.2)
	_check(s.bolts.size() == 1 and s.bolts[0].o == s.tanks[0], "then they do, and a press from before is forgotten")
	_check(s.snapshot().tm == 0.0, "no time is left")


func _main() -> void:
	var plain := _round("")
	var s := _round("main")
	_check(s.tanks[0].hp == plain.tanks[0].hp * Twists.HEALTH, "more health")
	for i in [1, 2, 3]:
		s._fizzle(s.tanks[i], s.tanks[0])
	s.step(DT)
	_check(s.tanks[0].wins == 1 and s.scored(), "one win is a whole point")
	var c := _round("main", 4, _mode("chaos"))
	for i in [1, 2, 3]:
		c._fizzle(c.tanks[i], c.tanks[0])
	c.step(DT)
	_check(c.tanks[0].wins == 1 and c.scored(), "and in Chaos")


func _again() -> void:
	var s := _round("again")
	s._hurt(s.tanks[0], 999.0, s.tanks[1])
	_check(s.tanks[0].alive and s.tanks[0].hp == s.tanks[0].s.hp * 0.5, "back with half")
	s._hurt(s.tanks[0], 999.0, s.tanks[1])
	_check(not s.tanks[0].alive, "but only once")


func _wanted() -> void:
	var s := _sim()
	s.tanks[2].wins = 1
	s._set_twist(Twists.at("wanted"))
	_check(s.wanted == s.tanks[2].c, "whoever leads is wanted")
	s.ph = Sim.Ph.FIGHT
	s.tanks[0].hp = 5.0
	s._fizzle(s.tanks[1], s.tanks[0])
	_check(s.tanks[0].hp == 5.0, "nothing for anyone else")
	s._fizzle(s.tanks[2], s.tanks[0])
	_check(s.tanks[0].hp == s.tanks[0].s.hp and s.tanks[0].star, "the reward")
	s.tanks[0].wins = 1
	_check(Twists.ahead(s.tanks, 0) == -1, "nobody is ahead in a tie")
	s.tanks[0].half = 1
	_check(Twists.ahead(s.roster().players, 0) == s.tanks[0].c, "a round won breaks it, and guests know")


func _first() -> void:
	var s := _round("first")
	var plain := _round("")
	for q in [s, plain]:
		q.tanks[0].cd = 0.0
		q.tanks[0].fire = true
		q.step(DT)
	_check(is_equal_approx(s.bolts[0].d, plain.bolts[0].d * 3.0), "three times as hard")
	_check(not s.tanks[0].star and s.tanks[1].star, "once each")


func _mode(id: String) -> int:
	return Modes.LIST.find_custom(func(m): return m.id == id)


## Those that belong to one mode, and Chaos, which has one all the time.
func _own() -> void:
	for id in ["teams", "hat", "ball"]:
		var fit := Twists.fitting(_mode(id), 4).map(func(i): return Twists.LIST[i].id)
		_check(fit.size() >= 5, "%s has enough of them: %s" % [id, fit])
		_check(id == "teams" or not fit.has("cold") and not fit.has("again") and not fit.has("table"), "none that make no sense in %s: %s" % [id, fit])
	_check(not Twists.fitting(0, 4).any(func(i): return Twists.LIST[i].has("only")), "none of them in a free-for-all")
	var c := _sim(4, _mode("chaos"))
	_check(c.twist == -1, "Chaos begins with a plain round")
	c.tanks[0].wins = c.target - 1
	for i in 20:
		c.tanks[i % 4].half = int(i > 10)
		c.start_round()
		_check(c.twist >= 0, "then every round has a twist")
	var t := _round("rescue", 4, _mode("teams"))
	var mate: Sim.Tank = t.tanks.filter(func(q): return t.mates(q, t.tanks[0]))[0]
	for i in 3:
		t._hurt(mate, 9999.0, null)
		mate.pos = t.tanks[0].pos + Vector2(40, 0)
		_run(t, 1.4)
		_check(mate.alive, "rescue number %d" % (i + 1))
	var h := _round("slip", 4, _mode("hat"))
	h.tanks[0].hat = true
	h.hat_at = Vector2.INF
	h._hurt(h.tanks[0], 6.0, h.tanks[1])
	_check(not h.tanks[0].hat and h.hat_at.distance_to(h.tanks[0].pos) > 100.0, "a hit knocks the hat away")
	h = _round("hurry", 4, _mode("hat"))
	h.tanks[0].worn = Twists.HOLD.hurry
	_check(Modes.result(h) == h.tanks[0].c, "eight seconds win")
	var b := _round("thin", 4, _mode("ball"))
	b._set_out_balls()
	b._spill(b.balls[0], b.tanks[1])
	_check(b.tanks[1].spills == Modes.BALL.spills and b.tanks[2].spills < Modes.BALL.spills, "one spill closes it")
	b = _round("all_in", 4, _mode("ball"))
	b._set_out_balls()
	_run(b, 4.0)
	_check(b.balls.size() == 3, "three balls from the start")
	var far := []
	for id in ["", "super"]:
		b = _round(id, 4, _mode("ball"))
		b._set_out_balls()
		b.balls[0].wait = 0.0
		b.balls[0].vel = Vector2(200, 0)
		b._roll(b.balls[0], 1.0, [])
		far.append(b.balls[0].vel.length())
	_check(far[1] > far[0] * 1.2, "a super ball keeps rolling: %s" % [far])


func _travels() -> void:
	for id in ["", "wanted", "first"]:
		var s := _round(id)
		_check(Codec.unpack_snapshot(Codec.pack_snapshot(s.snapshot())).twist == Twists.at(id), "a guest knows: " + id)
	var c := Custom.normal()
	c.twists = 0
	_check(Custom.unpack(Custom.pack(c)) == c, "so does the switch")


## Nobody starts next to the boss or the hat, and a beginner has room to look around.
func _first_maps() -> void:
	_check(Maps.fitting(4).any(Maps.tight), "there are maps that start in the middle")
	for id in ["boss", "hat"]:
		var s := _sim(4, range(Modes.LIST.size()).filter(func(i): return Modes.LIST[i].id == id)[0])
		for i in 60:
			s.start_round()
			_check(id == "boss" or Maps.even(s.map), "uneven for the hat: " + Maps.LIST[s.map].name)
			_check(not Maps.islands(s.map), "no way to them for %s: %s" % [id, Maps.LIST[s.map].name])
			_check(not Maps.tight(s.map), "too close for %s: %s" % [id, Maps.LIST[s.map].name])
	var calm := Maps.fitting(4).filter(Maps.calm)
	_check(calm.size() >= 2 and not calm.any(func(m): return Maps.tight(m)), "two quiet maps to begin with")
