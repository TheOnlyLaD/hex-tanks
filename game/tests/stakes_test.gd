extends SceneTree
## How far a match has come: match points, deciding rounds, and what they change.
## godot --headless --path . -s tests/stakes_test.gd

const S := Stakes.Stage

var bad := 0


func _init() -> void:
	seed(3)
	_stages()
	_rounds()
	_rules()
	_crowd()
	_lengths()
	_host_gone()
	await _online()
	print("problems: ", bad)
	quit(1 if bad else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("WRONG: ", what)


## Players from [points, round wins] each.
func _all(scores: Array) -> Array:
	return range(scores.size()).map(func(i): return {"c": i, "wins": scores[i][0], "half": scores[i][1]})


func _is(want: int, scores: Array, what: String, mode := 0, target := 5, twist := -1) -> void:
	var got := Stakes.stage(_all(scores), mode, target, twist)
	_check(got == want, "%s: %s, not %s" % [what, S.keys()[got], S.keys()[want]])


func _stages() -> void:
	var main := Twists.at("main")
	var chaos := range(Modes.LIST.size()).filter(func(m): return Modes.need(m, 4) == 1 and not Modes.boss_mode(m))[0] as int
	_is(S.OPENING, [[0, 0], [0, 0]], "the first round")
	_is(S.RISING, [[2, 0], [0, 0]], "two points of five")
	_is(S.LATE, [[4, 0], [1, 0]], "one point short, but three round wins away")
	_is(S.POINT, [[4, 2], [4, 1]], "only one of them can end it")
	_is(S.POINT, [[4, 1], [4, 0], [0, 0]], "or of three")
	_is(S.DECIDER, [[4, 2], [4, 2]], "both can")
	_is(S.DECIDER, [[4, 1], [4, 1], [0, 0], [0, 0]], "two of four can")
	_is(S.LATE, [[4, 3], [4, 1]], "after a point, round wins count from nothing")
	_is(S.POINT, [[4, 1], [1, 0]], "a round worth two", 0, 5, main)
	_is(S.POINT, [[3, 0], [1, 0]], "worth two where a round is a point", chaos, 5, main)
	_is(S.RISING, [[3, 0], [1, 0]], "the same without it", chaos)
	_is(S.OPENING, [[2, 1], [1, 0]], "playing on moves the end away", 0, 10)
	_is(S.DECIDER, [[0, 0], [0, 0]], "a match to one point", chaos, 1)
	_is(S.OPENING, [], "nobody there")
	# 2v2: slots 0 and 3 against 1 and 2
	_is(S.POINT, [[4, 1], [2, 0], [2, 0], [4, 1]], "a team counts once", 1)
	_is(S.DECIDER, [[4, 1], [4, 1], [4, 1], [4, 1]], "both teams", 1)
	_check(Stakes.everyone(_all([[4, 2], [4, 2]]), 0, 5) and not Stakes.everyone(_all([[4, 1], [4, 1], [0, 0]]), 0, 5), "whether it ends whoever wins")
	_come_and_go()


## Two tanks need three round wins for a point, three need two. Whoever joins or leaves in between changes no score.
func _come_and_go() -> void:
	var s := Sim.new(5)
	s.add("a", "A")
	s.add("b", "B")
	s.start_match()
	s.tanks[0].half = 2
	_check(not s.scored(), "two round wins are not a point between two")
	s.add("c", "C")
	_check(not s.scored() and s.tanks[0].half == 1, "nor when a third comes")
	s.winner = s.tanks[0].c
	s.tanks[0].half = 2
	_check(s.scored(), "but they are among three")
	s._take_out(s.tanks[2])
	_check(s.scored(), "and stay one when somebody leaves right then")


func _sim(players: int, wins: Array, mode := 0) -> Sim:
	var s := Sim.new(9)
	for i in players:
		s.add("p%d" % i, "P%d" % i)
	s.set_mode(mode)
	s.target = 5
	s.start_match()
	s.round_no = 9
	for i in players:
		s.tanks[i].wins = wins[i][0]
		s.tanks[i].half = wins[i][1]
	return s


func _rounds() -> void:
	var late := 0
	for i in 60:
		var s := _sim(3, [[4, 1], [1, 0], [1, 0]])
		s.start_round()
		_check(s.stakes == S.POINT and s.twist == -1, "the first match point is plain")
		_check(s.tm >= Stakes.COUNT, "and has time for its banner")
		s.start_round()
		late += int(s.twist >= 0)
		_check(s.twist < 0 or s.stakes == S.POINT, "a twist doesn't change who can win")
		s = _sim(3, [[4, 1], [4, 1], [1, 0]])
		s.start_round()
		_check(s.stakes == S.DECIDER and s.twist == -1, "a deciding round is plain")
		s = _sim(2, [[4, 2], [4, 1]])
		s.pointed_at = 1
		for k in 6:
			s.start_round()
			_check(s.stakes == S.POINT, "a Main Event doesn't make a deciding round out of nothing")
	_check(late > 5, "later match points can have a twist (%d of 60)" % late)
	var end := _sim(2, [[4, 2], [4, 2]])
	end.start_round()
	_check(end.sudden_death() == Stakes.LAVA[S.DECIDER] and end.sudden_death() < _sim(2, [[0, 0], [0, 0]]).sudden_death(), "lava doesn't wait long at the end")
	for m in Maps.LIST.size():  # kept for the end, if there is one
		_check(not (Maps.LIST[m].has("finale") and Maps.fitting(4).has(m)), "the last stage doesn't come up before")


func _rules() -> void:
	var plain := Custom.normal()
	_check(Custom.most_rules(plain) == 2, "two house rules at once")
	var c := plain.duplicate(true)
	c.rules = 3
	_check(Custom.most_rules(c) == 3, "three if the host starts with three")
	c = plain.duplicate(true)
	c.stay = [Cards.at("ice"), Cards.at("moon")]
	_check(Custom.most_rules(c) == 3, "and one for the winners beside two that stay")
	var chaos := range(Modes.LIST.size()).filter(func(m): return Modes.LIST[m].id == "chaos")[0] as int
	_check(Custom.most_rules(plain, chaos) == 1 and Custom.most_rules(c, chaos) == 3, "one in Chaos, where every round has a twist, unless the host wants more")


func _crowd() -> void:
	var before := 0
	for stage in S.size():
		var crowd := Crowd.new()
		crowd.seat(stage, _all([[3, 0], [0, 0]]), 0.0)
		_check(crowd._seats.size() > before, "more come to watch at stage %d" % stage)
		before = crowd._seats.size()
		var fans := crowd._seats.filter(func(s): return s.c == 0).size()
		_check(fans >= before - fans, "whoever is ahead has the most fans")
		crowd.cheer(1.0, 0)
		crowd.pose(0.1, 0.3)
		crowd.free()
	var full := Crowd.new()
	full.seat(S.DECIDER, _all([[4, 1], [4, 1]]), 0.0)
	var many := full._seats.size()
	full.seat(S.LATE, _all([[4, 0], [4, 0], [1, 0]]), 0.0)
	_check(full._seats.size() == many, "nobody goes home before the end")
	full.clear()
	full.seat(S.OPENING, _all([[0, 0], [0, 0]]), 0.0)
	_check(full._seats.size() < many, "a new match starts with few")
	full.free()


## A guest hears of the scores and of the round separately, and in any order.
func _online() -> void:
	var ui: Ui = load("res://ui/ui.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	ui.set_session(0, false)
	var s := _sim(2, [[4, 2], [3, 0]])
	s.start_round()
	var count := s.snapshot()
	var old := s.roster()
	ui.refresh(count, old)
	_check(ui.stakes() == S.POINT and ui.can_win == [0] and ui.pointed_at == 10, "a guest sees the match point")
	var fight := count.duplicate()
	fight.ph = Sim.Ph.FIGHT
	ui.refresh(fight, old)
	for scores in [[[4, 2], [3, 1]], [[4, 0], [4, 3]], [[5, 3], [3, 0]]]:
		var new := old.duplicate(true)
		for i in 2:
			new.players[i].wins = scores[i][0]
			new.players[i].half = scores[i][1]
		ui.refresh(fight, new)
		_check(ui.stakes() == S.POINT and ui.can_win == [0], "scores that come before the round's end don't change what it was about: %s" % [scores])
		var over := fight.duplicate()
		over.ph = Sim.Ph.OVER
		ui.refresh(over, new)
		_check(ui.stakes() == S.POINT and ui.can_win == [0], "nor after it")
		if scores[0][0] == 5:  # the next match begins, and its scores are still under way
			var first := count.duplicate()
			first.round = 1
			ui.refresh(first, new)
			_check(ui.stakes() == S.OPENING and ui.can_win.is_empty(), "no match point left over from the match before")
			for p in new.players:
				p.wins = 0
				p.half = 0
			ui.refresh(first, new)
			_check(ui.stakes() == S.OPENING and ui.pointed_at == 0, "and the new one starts at the start")
	ui.free()
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.mode = "guest"
	for round_no in [1, 2]:
		game.roster = {"players": _all([[5, 1], [4, 0]])}
		game.snap = {"round": round_no, "ph": Sim.Ph.COUNT}
		game._from_zero()
		_check((game.roster.players[0].wins == 0 and game.roster.players[1].wins == 0) == (round_no == 1), "a guest knows that a match begins with no points, in round %d" % round_no)
	game.mode = "menu"
	game.snap = {}
	game.roster = {}
	game.free()


## Whoever goes on with the match knows whether there was a match point before.
func _host_gone() -> void:
	var main := Twists.at("main")
	var double := _sim(3, [[3, 0], [1, 0], [0, 0]])
	double.pointed_at = 2
	double.start_round()
	double._set_twist(main)
	for kept in [CarryOn.pack(double), CarryOn.pack_copy(double.snapshot(), double.roster(), 1, 2)]:
		for i in 5:
			var next := Sim.new(5)
			CarryOn.unpack(next, kept.duplicate(true))
			next.start_match()
			_check(next.twist == main and next.stakes == Stakes.stage(double.tanks, 0, 5, main), "a round that begins again keeps its twist")
			next.start_round()
			_check(next._twist_again == -1, "but only that round")
	for again in [false, true]:
		var s := _sim(2, [[4, 2], [3, 0]])
		s.start_round()
		if again:
			s.start_round()
		var kept := Sim.new(5)
		CarryOn.unpack(kept, CarryOn.pack(s))
		kept.start_match()
		_check(kept.round_no == s.round_no and kept.pointed_at == s.pointed_at, "the first match point is remembered")
		_check(again or kept.twist == -1 and kept.tm >= Stakes.COUNT, "and is special again if it has to begin again")
		var copy := Sim.new(5)
		CarryOn.unpack(copy, CarryOn.pack_copy(s.snapshot(), s.roster(), 1, s.pointed_at))
		copy.start_match()
		_check(copy.pointed_at == s.pointed_at and copy.stakes == S.POINT, "a guest who takes over knows it too")


func _lengths() -> void:
	var s := Sim.new()
	s.set_length(1)
	s.add("a", "A")
	s.add("b", "B")
	_check(s.target == 4, "two play to four, with a round win more for each")
	s.add("c", "C")
	_check(s.target == 4, "three to four")
	s.add("d", "D", true)
	_check(s.target == 3, "four to three, bots too")
	s.set_length(2)
	_check(s.target == 5, "a long one to five")
	s.remove("d")
	_check(s.target == 6 and s.length == 2, "what the host picked stays when somebody goes")
	s.add("d", "D")
	s.set_length(1)
	s.set_mode(1)
	_check(s.target == 5, "two teams play like two")
	s.set_mode(0)
	s.start_match()
	var goal := s.target
	s.set_length(0)
	s.remove("d")
	_check(s.target == goal and goal == 3, "a match keeps its points once it has begun")
	var other := Sim.new()
	other.set_length(1)
	CarryOn.unpack(other, CarryOn.pack(s))
	_check(other.target == goal and other.length == 1, "and when another computer goes on with it")
	s.length = 2
	var guest := Codec.unpack_roster(Codec.pack_roster(s.roster(), 1))
	for p in guest.players:
		p.look = []  # comes in a packet of its own
	var taken := Sim.new()
	taken.set_length(1)
	CarryOn.unpack(taken, CarryOn.pack_copy(Codec.unpack_snapshot(Codec.pack_snapshot(s.snapshot())), guest, 1))
	_check(taken.target == goal and taken.length == 2, "a guest who takes over knows how long the host's matches are")
	s.length = 1
	s.kick(s.tanks[-1].id)
	_check(s.tanks.size() == 3 and s.target == goal, "also when somebody is sent away")
	s.ph = Sim.Ph.WIN
	s.start_match()
	_check(s.target == 4, "the next match counts who is there now")
	s.kick(s.tanks[-1].id)
	s.to_lobby()
	_check(s.target == 4, "and so does the lobby")
	var fixed := Sim.new(9)
	fixed.add("a", "A")
	_check(fixed.target == 9, "a number of its own stays")
	for mode in Modes.LIST.size():
		for n in [2, 3, 4]:
			var took := range(3).map(func(l): return Stakes.minutes(mode, n, Stakes.goal(mode, n, l)))
			_check(took[0] < took[1] and took[1] < took[2] and took[1] > 4.0 and took[1] < 13.0, "%s with %d: %s minutes" % [Modes.LIST[mode].id, n, took])
			print("%-6s %d tanks: to %s, %s minutes" % [Modes.LIST[mode].id, n, range(3).map(func(l): return Stakes.goal(mode, n, l)), took.map(func(m): return roundi(m))])
