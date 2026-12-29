extends SceneTree
## The peanut gallery: who may throw, what counts as a bonk, and that it changes nothing about the fight.
## godot --headless --path . -s res://tests/gallery_test.gd

var bad := 0
var k := 0


func _init() -> void:
	_throws()
	_harmless()
	_late()
	_hidden()
	_where()
	_back()
	print("problems: ", bad)
	quit(1 if bad else 0)


func _ok(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	bad += int(not ok)


## Three people in an open arena. The first has fizzled a while ago.
func _fight(mode := "solo", players := 3, rules := []) -> Sim:
	var s := Sim.new()
	s.gallery = true
	s.custom.twists = 0  # lava or other spots would get in the way
	for i in players:
		s.add("p%d" % i, "P%d" % i)
	for i in Modes.LIST.size():
		if Modes.LIST[i].id == mode:
			s.set_mode(i)
	s.custom.twists = 0
	s.start_match()
	s.map_bag = [0]
	s.rules = rules.map(func(r): return Cards.at(r))
	for p in s.tanks:
		p.cards = []
	s.boss = -1
	s.start_round()
	if Modes.boss_mode(s.mode):  # somebody other than the one who is out
		s.boss = s.tanks[1].c
	s.ph = Sim.Ph.FIGHT
	k = 0
	for i in players:
		s.tanks[i].pos = Vector2(200 + i * 300, 600)
	s.tanks[0].pos = Vector2(640, 100)
	s._fizzle(s.tanks[0], null)
	_run(s, 1.2)
	return s


func _run(s: Sim, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		s.step(1.0 / 60.0)


func _throw(s: Sim, at: Vector2, ago := 0.0) -> void:
	k += 1
	var p := s.tanks[0]
	s.controls("p0", {"k": k, "move": Vector2.ZERO, "aim": p.pos.angle_to_point(at), "far": p.pos.distance_to(at), "fire": false, "shots": p.shots + 1, "wards": 0,
		"hops": 0, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": 0, "press": roundi((s.t - ago) * 1000.0) & 0xffff, "name": "P0"})


func _count(s: Sim, what: Sim.Ev) -> int:
	return s.events.filter(func(e): return e[1] == what).size()


func _throws() -> void:
	var s := _fight()
	_throw(s, s.tanks[1].pos)
	_run(s, 0.1)
	_ok("a fizzled player throws", _count(s, Sim.Ev.THROW) == 1 and s.thrown.size() == 1)
	_throw(s, s.tanks[1].pos)
	_run(s, 0.1)
	_ok("but not twice at once", s.thrown.size() == 1)
	_run(s, 0.6)
	_ok("it bonks who it lands on", _count(s, Sim.Ev.BONK) == 1 and s.tanks[0].tally.bonks == 1.0 and s.thrown.is_empty())
	_run(s, 0.3)
	_throw(s, s.tanks[1].pos + Vector2(0, -90))
	_run(s, 0.9)
	_ok("and nobody if it misses", s.tanks[0].tally.bonks == 1.0)
	s = _fight()
	s.gallery = false
	_throw(s, s.tanks[1].pos)
	_run(s, 0.1)
	_ok("nobody throws in a game against bots", s.thrown.is_empty())


func _harmless() -> void:
	var s := _fight()
	var p := s.tanks[1]
	var was := [p.hp, p.pos, p.vel]
	for i in 5:
		_throw(s, p.pos)
		_run(s, 0.9)
	_ok("five bonks later the tank is as it was", s.tanks[0].tally.bonks == 5.0 and was == [p.hp, p.pos, p.vel])
	_ok("and no bolt was cast", s.bolts.is_empty() and p.tally.taken == 0.0)
	_ok("the award is there", Cards.AWARDS.any(func(a): return a.key == "bonks"))


## A guest sees the game a little late, and what counts is what was on their screen.
func _late() -> void:
	var s := _fight()
	var p := s.tanks[1]
	_run(s, 0.4)
	p.pos = Vector2(300, 300)
	_throw(s, p.pos, 0.4)
	_run(s, 0.36)
	p.pos = Vector2(700, 300)
	_run(s, 0.3)
	_ok("a throw from a slow connection lands when its thrower saw it land", s.tanks[0].tally.bonks == 1.0)
	s = _fight()
	_throw(s, s.tanks[1].pos, 5.0)
	_run(s, 0.1)
	_ok("a press from long ago counts as now", s.thrown.size() == 1 and s.thrown[0].land > s.t)


func _hidden() -> void:
	var s := _fight("solo", 3, ["hide"])
	s.tanks[1].shown = 0.0
	_throw(s, s.tanks[1].pos)
	_run(s, 0.9)
	_ok("a bonk doesn't give a hidden tank away", s.tanks[0].tally.bonks == 0.0)
	s = _fight()
	s.tanks[1].haunt = 5.0
	s.tanks[1].haunt_all = 5.0
	_throw(s, s.tanks[1].pos)
	_run(s, 0.9)
	_ok("things fly through a ghost", s.tanks[0].tally.bonks == 0.0)
	s = _fight()
	s.tanks[1].cards = [Cards.at("show")]
	s._fresh(s.tanks[1], Vector2(400, 300))
	_run(s, 0.5)
	if s.tanks[1].doubles:
		_throw(s, s.tanks[1].doubles[0].pos)
		_run(s, 0.9)
	_ok("a double is bonked like the real one", s.tanks[0].tally.bonks == 1.0)


func _where() -> void:
	for mode in Modes.LIST:
		var s := _fight(mode.id, 4)
		var back := Modes.back(s.mode)
		if not s.tanks[0].alive:
			_throw(s, s.tanks[1].pos)
			_run(s, 0.1)
		_ok("%s: %s" % [mode.name, "throwing" if back == 0.0 else "back in a moment instead"], s.thrown.size() == int(back == 0.0))
	var s := _fight("solo", 3, ["sore"])
	_throw(s, s.tanks[1].pos)
	_run(s, 0.1)
	_ok("sore losers drop rocks instead", s.thrown.is_empty() and s.meteors.size() == 1)


## A mode may bring a tank back in the middle of a round.
func _back() -> void:
	var s := _fight()
	_throw(s, s.tanks[1].pos)
	_run(s, 0.1)
	_throw(s, s.tanks[1].pos)
	_run(s, 0.1)
	s.tanks[0].alive = true
	s.tanks[0].hp = 50.0
	_run(s, 1.0)
	_ok("a tank that is back doesn't cast what it threw", s.bolts.is_empty() and s.tanks[0].casts == 0)
	s.start_round()
	_ok("nothing flies on into the next round", s.thrown.is_empty())
