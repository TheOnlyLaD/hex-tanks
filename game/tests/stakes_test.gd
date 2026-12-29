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
	var chaos := range(Modes.LIST.size()).filter(func(m): return Modes.need(m) == 1 and not Modes.boss_mode(m))[0] as int
	_is(S.OPENING, [[0, 0], [0, 0]], "the first round")
	_is(S.RISING, [[2, 0], [0, 0]], "two points of five")
	_is(S.LATE, [[4, 0], [1, 0]], "one point short, but two round wins away")
	_is(S.POINT, [[4, 1], [4, 0]], "only one of them can end it")
	_is(S.DECIDER, [[4, 1], [4, 1]], "both can")
	_is(S.DECIDER, [[4, 1], [4, 1], [0, 0], [0, 0]], "two of four can")
	_is(S.LATE, [[4, 2], [4, 1]], "after a point, round wins count from nothing")
	_is(S.POINT, [[4, 0], [1, 0]], "a round worth two", 0, 5, main)
	_is(S.POINT, [[3, 0], [1, 0]], "worth two where a round is a point", chaos, 5, main)
	_is(S.RISING, [[3, 0], [1, 0]], "the same without it", chaos)
	_is(S.OPENING, [[2, 1], [1, 0]], "playing on moves the end away", 0, 10)
	_is(S.DECIDER, [[0, 0], [0, 0]], "a match to one point", chaos, 1)
	_is(S.OPENING, [], "nobody there")
	# 2v2: slots 0 and 3 against 1 and 2
	_is(S.POINT, [[4, 1], [2, 0], [2, 0], [4, 1]], "a team counts once", 1)
	_is(S.DECIDER, [[4, 1], [4, 1], [4, 1], [4, 1]], "both teams", 1)
	_check(Stakes.everyone(_all([[4, 1], [4, 1]]), 0, 5) and not Stakes.everyone(_all([[4, 1], [4, 1], [0, 0]]), 0, 5), "whether it ends whoever wins")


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
		s = _sim(2, [[4, 1], [4, 0]])
		s.pointed = true
		for k in 6:
			s.start_round()
			_check(s.stakes == S.POINT, "a Main Event doesn't make a deciding round out of nothing")
	_check(late > 5, "later match points can have a twist (%d of 60)" % late)
	var end := _sim(2, [[4, 1], [4, 1]])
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
