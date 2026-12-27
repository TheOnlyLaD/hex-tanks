extends SceneTree
## Checks that every treasure of the solo adventure does what its text says, and that none of them reaches a normal match.
## Run: godot --headless --path . -s tests/treasure_test.gd

const DT := 1.0 / 60.0
var bad := 0
var tested := {}


func _init() -> void:
	seed(1)
	_list()
	_run_finds()
	_battle_finds()
	_offers()
	for f in Treasures.LIST:
		_ok("there is a check for %s" % f.id, tested.has(f.id))
	print("treasure problems: ", bad)
	quit(1 if bad else 0)


func _ok(what: String, good: bool, detail: Variant = "") -> void:
	if not good:
		bad += 1
	print("%s %s %s" % ["ok  " if good else "FAIL", what, detail])


## Tank 0 has the treasures and stands at (400, 360), looking at the others, who are 200 apart to its right.
func _battle(finds: Array, hands := [[], []]) -> TreasureSim:
	for id in finds:
		tested[id] = true
	var s := TreasureSim.new(99)
	for i in hands.size():
		s.add("p%d" % i, "P%d" % i)
	s.start_match()
	s.rules = []
	s.finds = finds
	for i in hands.size():
		s.tanks[i].cards = hands[i].map(func(c): return Cards.at(c))
	s.start_round()
	s.map = 0
	s.broken = 255
	s.ph = Sim.Ph.FIGHT
	for i in hands.size():
		var p := s.tanks[i]
		p.pos = Vector2(400 + 200 * i, 360)
		p.h = 0.0
		p.aim = 0.0
		p.want_aim = 0.0 if i == 0 else PI
		p.safe = p.pos
		p.hop_cd = 0.0
		p.cd = 0.0
	return s


func _run(s: Sim, seconds: float) -> void:
	for i in roundi(seconds / DT):
		s.step(DT)


func _shoot(s: Sim, who := 0) -> void:
	s.tanks[who].shots += 1
	_run(s, 0.5)


func _lost(s: Sim, who: int) -> float:
	return s.tanks[who].s.hp - s.tanks[who].hp


func _list() -> void:
	var ids := Treasures.LIST.map(func(f): return f.id)
	_ok("every id is used once", ids.all(func(id): return ids.count(id) == 1), ids.size())
	_ok("every treasure has a picture", ids.all(func(id): return Treasures.picture(id) != null))
	var long := Treasures.LIST.filter(func(f): return f.text.length() > 90).map(func(f): return f.id)
	_ok("texts are short", long.is_empty(), long)
	_ok("only known ids survive a file", Treasures.clean(["coin", "nonsense", 7, "coin", "cat"]) == ["coin", "cat"] and Treasures.clean(null) == [])


func _run_finds() -> void:
	for id in ["coin", "cat"]:
		tested[id] = true
	var finds := ["glasses", "coin", "cat"]
	_ok("the run gets its extras", Treasures.total(finds, "choices") == 1.0 and Treasures.total(finds, "rerolls") == 1.0 and Treasures.total(finds, "lives") == 1.0)
	_ok("and none without them", Treasures.total(["jar"], "choices") == 0.0)
	var three := Treasures.offer(finds)
	_ok("an offer is three new ones", three.size() == 3 and not three.any(func(id): return finds.has(id)), three)
	_ok("until they run out", Treasures.offer(Treasures.LIST.map(func(f): return f.id)).is_empty())


func _battle_finds() -> void:
	var s := _battle(["glue"])
	_shoot(s, 1)
	_ok("the first hit goes back twice as hard", _lost(s, 0) == 0.0 and is_equal_approx(_lost(s, 1), 52.0))
	s.tanks[1].hp = 100.0
	_shoot(s, 1)
	_ok("and the second", _lost(s, 0) == 0.0)
	_shoot(s, 1)
	_ok("the third doesn't", _lost(s, 0) > 20.0)
	s = _battle(["teapot"], [[], [], []])
	s.tanks[0].hp = 50.0
	s._hurt(s.tanks[1], 999.0, s.tanks[0])
	_ok("a fizzle pours health", is_equal_approx(s.tanks[0].hp, 90.0))
	s = _battle(["loaf"])
	s.tanks[0].hp = 20.0
	_run(s, 0.1)
	_ok("the sandwich is eaten", s.tanks[0].hp > 58.0)
	s.tanks[0].hp = 20.0
	_run(s, 0.1)
	_ok("once", s.tanks[0].hp < 30.0)
	s.start_round()
	_ok("and there is a new one next time", s._used.is_empty())
	s = _battle(["clock"])
	_run(s, 4.9)
	var before := s.tanks[1].ice
	_run(s, 0.2)
	_ok("cuckoo", before <= 0.0 and s.tanks[1].ice > 0.5 and s.tanks[0].ice <= 0.0)
	s = _battle(["domino"], [[], [], []])
	s.tanks[0].pos.x = 540
	s.tanks[2].pos.x = 660
	s._hurt(s.tanks[1], 999.0, s.tanks[0])
	_ok("enemies go off", _lost(s, 2) > 15.0 and _lost(s, 0) == 0.0, _lost(s, 2))
	s = _battle(["domino"], [[], [], []])
	s.tanks[1].s.hp = 400.0
	s.tanks[1].hp = 400.0
	s._hurt(s.tanks[1], 201.0, s.tanks[0])
	_ok("and once before that", is_equal_approx(_lost(s, 1), 246.0) and _lost(s, 2) > 15.0 and _lost(s, 0) == 0.0, _lost(s, 1))
	s._hurt(s.tanks[1], 10.0, s.tanks[0])
	_ok("only once", is_equal_approx(_lost(s, 1), 256.0))
	s = _battle(["metronome"])
	s.tanks[1].s.hp = 900.0
	s.tanks[1].hp = 900.0
	for i in 4:
		_shoot(s)
	var four := _lost(s, 1)
	_shoot(s)
	_ok("the fifth cast counts four times", is_equal_approx(four, 104.0) and is_equal_approx(_lost(s, 1), 208.0), [four, _lost(s, 1)])
	s = _battle(["watch"])
	s.tanks[0].hops += 1
	_run(s, 0.1)
	_ok("a hop slows the others", s.tanks[1].slow > 1.0 and s.tanks[0].slow == 0.0)
	s = _battle(["board"])
	s._fall(s.tanks[1])
	s._fall(s.tanks[0])
	_ok("gaps hurt enemies more", is_equal_approx(_lost(s, 1), 100.0) and is_equal_approx(_lost(s, 0), 25.0), [_lost(s, 0), _lost(s, 1)])
	_shoot(s)
	s.tanks[1].hp = s.tanks[1].s.hp
	_shoot(s)
	_ok("spells don't", _lost(s, 1) < 27.0, _lost(s, 1))
	s = _battle(["wasps"])
	s.tanks[1].pos = Vector2(700, 500)
	s.tanks[0].wards += 1
	_run(s, 0.1)
	_ok("a ward lets wasps out", s.bolts.size() == 6)
	_run(s, 2.0)
	_ok("and they find people", _lost(s, 1) > 20.0, _lost(s, 1))
	s = _battle(["crown"], [[], [], []])
	_shoot(s)
	_ok("the first cast is a big one", _lost(s, 1) > 70.0)
	s._hurt(s.tanks[1], 999.0, s.tanks[0])
	_ok("and the first after a fizzle", not s.tanks[1].alive and s._crowned)
	s = _battle(["puppet"])
	_run(s, 0.1)
	_ok("a twin stands in", s.twins.size() == 1)
	_run(s, 7.2)
	_ok("and comes back", s.twins.size() == 1)
	s.tanks[1].pos = s.twins[0].pos + Vector2(20, 0)
	s.tanks[0].pos = Vector2(100, 100)
	_run(s, 0.1)
	s.tanks[0].hp = s.tanks[0].s.hp
	_ok("and explodes when touched", _lost(s, 1) > 30.0, _lost(s, 1))
	s._leave_twin(s.tanks[0])
	s.tanks[1].pos = s.tanks[0].pos + Vector2(45, 0)
	_run(s, DT)
	_ok("without hurting you", s.tanks[1].hp < s.tanks[1].s.hp and _lost(s, 0) == 0.0, _lost(s, 0))
	s = _battle(["candles"])
	s.tanks[0].hp = s.tanks[0].s.hp * 0.1
	_shoot(s)
	_ok("near the end you hit harder", _lost(s, 1) > 47.0 and _lost(s, 1) < 52.0, _lost(s, 1))
	s = _battle(["fingers"], [["hat"], ["plate"], ["wheels"]])
	var hp: float = s.tanks[0].s.hp
	var speed: float = s.tanks[0].s.spd
	_run(s, 0.1)
	_ok("a card from each", s.tanks[0].s.hp > hp and s.tanks[0].s.spd > speed * 0.95 and s.tanks[0].hp == s.tanks[0].s.hp and s._stolen.size() == 2, s._stolen)
	_ok("the hand stays as it was", s.tanks[0].cards == [Cards.at("hat")])
	s.start_round()
	_ok("only for the battle", s._stolen.is_empty() and s.tanks[0].s.hp == hp)
	s = _battle(["curtain"])
	_run(s, 0.1)
	_ok("the curtain hides you", s.unseen(s.tanks[0], s.tanks[1].pos))
	_shoot(s)
	_ok("even when you cast", s.hidden(s.tanks[0]))
	_run(s, 6.6)
	_ok("for seven seconds", not s.hidden(s.tanks[0]))
	s = _battle(["compass"])
	s.tanks[1].move = Vector2.RIGHT
	_run(s, 1.0)
	_ok("enemies drive backward", s.tanks[1].pos.x < 600.0)
	_run(s, 9.2)
	_ok("for ten seconds", s.tanks[1].muddle == 0.0)
	s = _battle(["box"])
	s.tanks[1].move = Vector2.DOWN
	s.tanks[1].fire = true
	_run(s, 3.8)
	_ok("enemies sleep in", s.tanks[1].pos.y < 362.0 and _lost(s, 0) == 0.0)
	_run(s, 0.6)
	_ok("and get up", s.tanks[1].pos.y > 380.0)
	s = _battle(["mat"])
	_run(s, DT)
	_ok("enemies arrive hurt", is_equal_approx(s.tanks[1].hp, s.tanks[1].s.hp * 0.8) and _lost(s, 0) == 0.0)
	s = _battle(["slippers"])
	s.tanks[0].hops += 1
	_run(s, 0.2)
	_ok("no hopping in concrete", s.tanks[0].air <= 0.0 and s.tanks[0].s.hp > s.tanks[1].s.hp * 1.5)
	s = _battle(["jar"])
	_shoot(s)
	_ok("glass hits hard", is_equal_approx(_lost(s, 1), 52.0) and s.tanks[0].s.hp < s.tanks[1].s.hp * 0.8)
	s = _battle([])
	_shoot(s)
	_shoot(s, 1)
	_ok("without treasures it is a normal battle", is_equal_approx(_lost(s, 1), 26.0) and is_equal_approx(_lost(s, 0), 26.0))


func _offers() -> void:
	for id in ["carbon", "cauldron"]:
		tested[id] = true
	var s := _battle(["glasses"], [["hat"], []])
	s.winner = 1
	_ok("four cards with the glasses", s._deal(s.tanks[0]).size() == 4 and s._deal(s.tanks[1]).size() < 4)
	s = _battle(["cauldron"], [["rapid"], []])
	s.winner = 1
	var fits := 0
	for i in 30:
		fits += int(s._deal(s.tanks[0]).any(func(c): return Cards.fusion_with(s.tanks[0].cards, c) >= 0))
	_ok("the cauldron always has the other half", fits == 30, fits)
	var twice := 0
	for i in 300:
		s = s if i else _battle(["carbon"])
		s.ph = Sim.Ph.DRAFT
		s.tanks[0].cards = []
		s.tanks[0].pick = -1
		s.tanks[0].offer = [Cards.at("hat")]
		s.choose(s.tanks[0], 0)
		twice += int(s.tanks[0].cards.size() == 2)
	_ok("one pick in three comes twice", twice > 75 and twice < 125, twice)
