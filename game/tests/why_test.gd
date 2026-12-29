extends SceneTree
## Every computer hears what finished a tank off, just before it hears that it did.
## Run: godot --headless --path . -s tests/why_test.gd

var bad := 0


func _init() -> void:
	for why: int in Why.LIST:
		var line: Array = Why.LIST[why]
		_ok("two names fit cause %d" % why, line.size() == 4 and (not line[2] or line[2].count("%s") == 2) and (not line[3] or line[3].count("%s") == 1), line)
		_ok("and it says something either way", Why.words(why, "Ann", "Bob").contains("Ann") and Why.words(why, "Ann", "").contains("Ann"), why)
	_ok("every cause has a line", Why.LIST.size() == Why.SHARK + 1, Why.LIST.size())
	_ok("causes fit below the fusions", Why.LIST.size() <= Why.FEW and Cards.FUSIONS.size() < 255, 0)
	var both := Why.with(Why.RAM, "Count Truckula")
	_ok("a cause keeps its fusion", Why.cause(both) == Why.RAM and Cards.FUSIONS[Why.fusion(both)].name == "Count Truckula" and Why.fusion(Why.RAM) == -1, both)
	_ok("and says so", Why.words(both, "Ann", "Bob") == "Bob got Ann with Count Truckula" and Why.stamp(both) == "Count Truckula!", Why.words(both, "Ann", "Bob"))
	_ok("nobody is called You's", Why.words(Why.FIRE, "Ann", "You") == "Your fire got Ann" and Why.words(Why.POPPED, "You", "Ann") == "Ann popped your ghost", Why.words(Why.FIRE, "Ann", "You"))
	for path in DirAccess.get_files_at("res://scripts"):  # a fusion with a wrong name would silently count as none
		if path.ends_with(".gd"):
			for m in RegEx.create_from_string("Why\\.with\\([^\"\\n]*\"([^\"]+)\"").search_all(FileAccess.get_file_as_string("res://scripts/" + path)):
				_ok("%s is a fusion" % m.get_string(1), Cards.FUSIONS.any(func(f): return f.name == m.get_string(1)), path)

	var s := _sim()
	var b := _shot(s, 0, 1)
	_ok("a plain bolt", _ends(s) == [1, Why.BOLT, 0], _ends(s))
	s = _sim()
	b = _shot(s, 0, 1)
	b.rico = 1
	_ok("one off a wall", _ends(s) == [1, Why.BOUNCE, 0], _ends(s))
	s = _sim()
	b = _shot(s, 0, 1)
	s._take_over(b, s.tanks[1], Vector2.LEFT)
	b.pos = s.tanks[0].pos
	b.d = 999.0
	_ok("one sent back", _ends(s) == [0, Why.BACK, 0], _ends(s))
	s = _sim()
	s._fall(s.tanks[1])
	s.tanks[1].hp = 1.0
	s._fall(s.tanks[1])
	_ok("a gap", _last(s) == [1, Why.GAP, 0], _last(s))
	s = _sim()
	s.tanks[1].hp = 1.0
	s.tanks[0].s.ram = 40.0
	s._ram(s.tanks[0], s.tanks[1], 300.0, Vector2.RIGHT)
	_ok("a ram", _last(s) == [1, Why.RAM, 0], _last(s))
	s = _sim()
	s.tanks[1].hp = 1.0
	s._explode(s.tanks[1].pos, 80.0, 60.0, s.tanks[0], 1)
	_ok("an icy blast is a Snow Globe", _last(s) == [1, Why.BOOM, Why.fusion(Why.with(0, "Snow Globe")) + 1], _last(s))
	var kinds := s.events.map(func(e): return e[1])
	_ok("the cause comes right before", kinds.find(Sim.Ev.WHY) == kinds.find(Sim.Ev.DIE) - 1 and Sim.VITAL.has(Sim.Ev.WHY), kinds)
	_packets()
	print("why: problems ", bad)
	quit(1 if bad else 0)


## Four knockouts at once in the fullest arena there can be.
func _packets() -> void:
	var s := Sim.new(5)
	for i in 4:
		s.add("p%d" % i, "P%d" % i)
	s.start_match()
	s.ph = Sim.Ph.FIGHT
	for i in Sim.MAX_BOLTS:
		s.bolts.append(s._bolt(s.tanks[i % 4], Vector2(40 + i % 30 * 40, 40 + i / 30 * 40), 0.0, s.tanks[i % 4].s))
	s.events.clear()
	for p in s.tanks:
		for i in 12:
			s._event(Sim.Ev.TICK, p.pos, p.c)
		s._fizzle(p, null, Why.TRAIN)
	var parts := Codec.pack_parts(s.snapshot())
	_ok("every packet fits", parts.all(func(x): return x.size() <= Codec.MTU), parts.map(func(x): return x.size()))
	var got: Array = Codec.unpack_snapshot(parts[0]).events
	var out := got.filter(func(e): return e[1] == Sim.Ev.DIE).size()
	var why := got.filter(func(e): return e[1] == Sim.Ev.WHY and e[5] == Why.TRAIN).size()
	_ok("all four knockouts and their causes arrive", out == 4 and why == 4, [out, why])
	print("sizes ", parts.map(func(x): return x.size()), ", events ", got.size())


func _sim() -> Sim:
	var s := Sim.new(99)
	for i in 2:
		s.add("p%d" % i, "P%d" % i)
	s.start_match()
	s.rules.clear()
	s.map = 0
	s.broken = 0b1111  # no walls
	s.ph = Sim.Ph.FIGHT
	s.tanks[0].pos = Vector2(150, 200)
	s.tanks[1].pos = Vector2(400, 200)
	for p in s.tanks:
		p.ward = 0.0
		p.air = 0.0
		p.safe = p.pos
	s.events.clear()
	return s


func _shot(s: Sim, from: int, to: int) -> Sim.Bolt:
	var b := s._bolt(s.tanks[from], s.tanks[to].pos - Vector2(30, 0), 0.0, s.tanks[from].s)
	b.d = 999.0
	s.bolts.append(b)
	return b


func _ends(s: Sim) -> Array:
	for i in 12:
		s.step(1.0 / 60.0)
	return _last(s)


func _last(s: Sim) -> Array:
	for i in range(s.events.size() - 1, -1, -1):
		if s.events[i][1] == Sim.Ev.WHY:
			return s.events[i].slice(4, 7)
	return []


func _ok(what: String, fine: bool, got: Variant) -> void:
	if not fine:
		print("WRONG: ", what, " ", got)
		bad += 1
