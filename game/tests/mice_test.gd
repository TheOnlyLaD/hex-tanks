extends SceneTree
## The mice of fizzled players: who has one, who gets the cheese, what squashes one, and that none of it touches the fight.
## godot --headless --path . -s res://tests/mice_test.gd

var bad := 0
var k := 0


func _init() -> void:
	seed(7)
	_cheese()
	_harmless()
	_where()
	_packets()
	_squashed()
	_drives()
	print("problems: ", bad)
	quit(1 if bad else 0)


func _ok(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	bad += int(not ok)


## The first tank has fizzled a while ago.
func _fight(mode := "solo", players := 4, rules := [], map := 0) -> Sim:
	var s := Sim.new()
	s.gallery = true
	for i in players:
		s.add("p%d" % i, "P%d" % i)
	for i in Modes.LIST.size():
		if Modes.LIST[i].id == mode:
			s.set_mode(i)
	s.custom.twists = 0
	s.start_match()
	s.map_bag = [map]
	s.rules = rules.map(func(r): return Cards.at(r))
	for p in s.tanks:
		p.cards = []
	s.boss = -1
	s.start_round()
	if Modes.boss_mode(s.mode):
		s.boss = s.tanks[1].c
	s.ph = Sim.Ph.FIGHT
	k = 0
	s._fizzle(s.tanks[0], null)
	return s


func _tell(s: Sim, at: Vector2, squashed := 0, who := 0) -> void:
	k += 1
	s.controls("p%d" % who, {"k": k, "move": Vector2.ZERO, "aim": 0.0, "far": 0.0, "fire": false, "shots": 0, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0,
		"pick": -1, "pick_round": 0, "press": 0, "name": "P", "mouse": at, "mouse_air": false, "squashed": squashed, "squasher": 2})


func _run(s: Sim, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		s.step(1.0 / 60.0)


func _count(s: Sim, what: Sim.Ev) -> int:
	return s.events.filter(func(e): return e[1] == what).size()


func _cheese() -> void:
	var s := _fight()
	_run(s, 0.5)
	_ok("no cheese without a mouse", s.cheeses.is_empty())
	_tell(s, Vector2(640, 360))
	_run(s, 2.0)
	_ok("one mouse, three cheeses", s.cheeses.size() == 3)
	_ok("none too near", s.cheeses.all(func(at): return at.distance_to(Vector2(640, 360)) > 79.0))
	var at := s.cheeses[0]
	_tell(s, at)
	s.mice[s.tanks[0].c].from = at
	_run(s, 0.05)
	_ok("it eats what it comes to", s.tanks[0].tally.cheese == 1.0 and _count(s, Sim.Ev.NIBBLE) == 1 and not s.cheeses.has(at))
	at = s.cheeses[0]
	_tell(s, at, 1)
	_run(s, 0.05)
	_ok("but not while it is flat", s.tanks[0].tally.cheese == 1.0 and _count(s, Sim.Ev.SQUISH) == 1)
	_run(s, 1.1)
	_ok("only afterwards", s.tanks[0].tally.cheese == 2.0)
	_ok("the award is there", Cards.AWARDS.any(func(a): return a.key == "cheese"))
	s.tanks[0].alive = true
	_run(s, 0.05)
	_ok("whoever is back has no mouse", s.mice.is_empty() and s.cheeses.is_empty())


func _harmless() -> void:
	var out := []
	for with in [false, true]:
		seed(3)
		var s := _fight()
		var p := s.tanks[1]
		if with:
			_tell(s, p.pos)
		_run(s, 1.0)
		out.append([p.hp, p.pos, p.vel, s.bolts.size(), s.tanks.map(func(q): return q.alive)])
	_ok("a tank with a mouse under it is as it was", out[0] == out[1])


func _where() -> void:
	for mode in Modes.LIST:
		var s := _fight(mode.id)
		if s.tanks[0].alive:
			continue
		_tell(s, Vector2(640, 360))
		_ok("%s: %s" % [mode.name, "a mouse" if s.mice else "none"], s.mice.size() == int(Modes.back(s.mode) == 0.0))
	var s := _fight()
	_tell(s, Vector2(640, 360), 0, 1)
	_ok("nobody who still fights has one", s.mice.is_empty())
	s.gallery = false
	_tell(s, Vector2(640, 360))
	_ok("nor in a game against bots", s.mice.is_empty())


func _packets() -> void:
	var s := _fight()
	_tell(s, Vector2(640, 360), 5)
	_run(s, 2.0)
	var was := s.snapshot()
	var now := Codec.unpack_snapshot(Codec.pack_snapshot(was))
	_ok("mice and cheese arrive", now.mice == was.mice and now.cheeses == Array(was.cheeses) and now.mice.size() == 1)
	var c := {"k": 1, "move": Vector2.ZERO, "aim": 0.0, "far": 0.0, "fire": false, "shots": 0, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": 0, "name": "Ünï",
		"mouse": Vector2(1269.5, 12.25), "mouse_air": true, "squashed": 31, "squasher": 3}
	var d := Codec.unpack_controls(Codec.pack_controls(c))
	_ok("so does what a guest says", d.mouse == c.mouse and d.mouse_air and d.squashed == 31 and d.squasher == 3 and d.name == "Ünï")
	c.mouse = Vector2.INF
	_ok("also without one", Codec.unpack_controls(Codec.pack_controls(c)).mouse == Vector2.INF)


func _world(more := {}) -> Dictionary:
	return {"map": 0, "broken": 0, "lava": 0.0, "rules": [], "tanks": [], "bolts": [], "cheeses": []}.merged(more, true)


func _drive(m: MouseRun, seconds: float, move: Vector2, world: Dictionary, from := 10.0) -> Array:
	var out := []
	for i in roundi(seconds * 60.0):
		out.append_array(m.run(1.0 / 60.0, from + i / 60.0, Vector2(640, 360), move, world))
	return out


func _squashed() -> void:
	var m := MouseRun.new()
	_ok("it pops out of the wreck", _drive(m, 1.0, Vector2.ZERO, _world()) == ["pop"])
	var tank := [[m.body.pos, 20.0, 2, 200.0]]
	_ok("nothing squashes it at first", _drive(m, 0.4, Vector2.ZERO, _world({"tanks": tank})).is_empty())
	_drive(m, 1.0, Vector2.ZERO, _world())
	_ok("a parked tank doesn't", _drive(m, 0.3, Vector2.ZERO, _world({"tanks": [[m.body.pos, 20.0, 2, 0.0]]})).is_empty())
	m.hop()
	_ok("nor one it hops over", _drive(m, 0.3, Vector2.ZERO, _world({"tanks": tank})).is_empty())
	_drive(m, 0.5, Vector2.ZERO, _world())
	tank[0][0] = m.body.pos
	_ok("a moving one does", _drive(m, 0.3, Vector2.ZERO, _world({"tanks": tank})) == ["squish"] and m.squasher == 2 and m.squashed == 1)
	_ok("and it gets up again", _drive(m, 1.2, Vector2.ZERO, _world()) == ["pop"])
	_drive(m, 1.2, Vector2.ZERO, _world())
	_ok("bolts squash it too", _drive(m, 0.1, Vector2.ZERO, _world({"bolts": [[m.body.pos, 6.0]]})) == ["squish"] and m.squasher == MouseRun.NOBODY)


## All over every map, at random: it never ends up in a wall, a gap or lava for good.
func _drives() -> void:
	var stuck := []
	var falls := 0
	for map in Maps.LIST.size():
		var m := MouseRun.new()
		var world := _world({"map": map, "lava": 60.0 if map % 2 else 0.0})
		var now := 5.0
		var gone := 0.0
		for i in 60:
			var way := Vector2.from_angle(randf() * TAU)
			for f in 30:
				var was := m.body.pos if m.body else Vector2.ZERO
				falls += m.run(1.0 / 60.0, now, Vector2(640, 360), way, world).count("squish")
				now += 1.0 / 60.0
				if m.body:
					gone += was.distance_to(m.body.pos)
					if not m.is_flat() and m.body.air <= 0.0 and not Rect2(0, 0, Sim.W, Sim.H).has_point(m.body.pos):
						stuck.append(Maps.LIST[map].name)
			if randf() < 0.3:
				m.hop()
		if gone < 1500.0:
			stuck.append("%s: only %d" % [Maps.LIST[map].name, gone])
		var walls := Sim.live_walls(map, 0, now)
		if not m.is_flat() and m.body.air <= 0.0 and walls.any(func(w): return w.tall and w.touches(m.body.pos, 2.0)):
			stuck.append("%s: in a wall" % Maps.LIST[map].name)
	_ok("it gets about on all %d maps, with %d falls %s" % [Maps.LIST.size(), falls, stuck], stuck.is_empty())
