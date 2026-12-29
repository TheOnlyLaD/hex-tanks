extends SceneTree
## Maps with a goal of their own, see scripts/sim_goal.gd: godot --headless -s tests/goal_test.gd

var bad := 0


func _init() -> void:
	for kind in ["trophy", "ring", "gems", "bells"]:
		_play(kind)
	_not_everywhere()
	_teams()
	_packets()
	print("goal: ", "ok" if not bad else "%d FAILED" % bad)
	quit(1 if bad else 0)


func ok(what: bool, words: String) -> void:
	if not what:
		bad += 1
		print("  FAILED: ", words)


static func map_of(kind: String) -> int:
	for i in Maps.LIST.size():
		if Maps.LIST[i].get("win", {}).get("kind", "") == kind:
			return i
	return -1


## A round on that map in which nobody does anything by themselves.
func start(kind: String, tanks := 2, mode := 0, rules := []) -> Sim:
	var s := Sim.new()
	for i in tanks:
		s.add("p%d" % i, "P%d" % i)
	s.set_mode(mode)
	s.start_match()
	s.rules.assign(rules)
	for p in s.tanks:
		p.cards = []
	s.map_bag = [map_of(kind)]
	s.start_round()
	while s.ph == Sim.Ph.COUNT:
		s.step(1.0 / 60.0)
	return s


func run(s: Sim, secs: float) -> void:
	for i in int(secs * 60.0):
		if s.ph != Sim.Ph.FIGHT:
			return
		s.step(1.0 / 60.0)


func put(p: Sim.Tank, at: Vector2) -> void:
	p.pos = at
	p.vel = Vector2.ZERO


func _play(kind: String) -> void:
	if map_of(kind) < 0:
		return
	var s := start(kind)
	var a := s.tanks[0]
	var b := s.tanks[1]
	ok(s.goal.get("kind", "") == kind and s.twist < 0, kind + ": the round has the goal and no twist")
	ok(not s.tanks.any(func(p): return s.goal_share(p) > 0.0), kind + ": nobody starts with anything")
	match kind:
		"trophy":
			put(a, s.goal_at)
			run(s, 0.1)
			ok(s.goal_by == a and s.goal_at == Vector2.INF, "driving over the trophy takes it")
			a.hp -= Sim.GOAL_GRIP + 1.0
			run(s, 0.05)
			ok(s.goal_by == null and s.goal_at.distance_to(a.pos) < 20.0, "a hard hit makes it drop")
			run(s, 0.5)
			ok(s.goal_by == null, "and the same tank can't take it right back")
			put(a, a.home)
			run(s, Sim.GOAL_LOST)
			ok(s.goal_at == s.goal.at, "a lost trophy goes back")
			put(b, s.goal_at)
			run(s, 0.1)
			ok(s.goal_by == b, "someone else takes it")
			put(b, a.home)
			run(s, 0.1)
			ok(s.ph == Sim.Ph.FIGHT, "somebody else's home doesn't count")
			put(b, b.home)
		"ring":
			put(a, s.goal_at)
			put(b, s.goal_at + Vector2(0, 60))
			run(s, 1.0)
			ok(s.goal_fought and a.got == 0.0 and b.got == 0.0, "nobody scores while two are in the ring")
			put(b, b.home)
			run(s, 0.05)
			ok(s.goal_by == a, "whoever is left in it owns it")
			put(a, a.home)
			run(s, 1.0)
			ok(a.got > 0.9, "and time counts for them wherever they go")
			var had := a.got
			put(b, s.goal_at)
			run(s, 0.1)
			put(b, b.home)
			run(s, 1.0)
			ok(s.goal_by == b and a.got < had + 0.1 and b.got > 0.9, "until somebody else takes it")
			run(s, float(s.goal.need))
			ok(s.winner == b.c, "long enough wins")
			return
		"gems":
			for i in int(s.goal.need):
				ok(s.ph == Sim.Ph.FIGHT, "not won yet")
				var at := s.goal_at
				run(s, Sim.GEM_WAIT + 0.1)
				while s.live_walls(s.map, s.broken, s.t).any(func(w): return w.train and w.touches(at, 120.0)):  # after you, train
					s.step(1.0 / 60.0)
				put(b, at)
				run(s, 0.05)
				ok(b.got == i + 1.0 and s.goal_at != at, "a gem taken, and the next one is elsewhere")
				put(b, b.home)
		"bells":
			for i in int(s.goal.need):
				var other: int = s.goal.bells.filter(func(n): return n != s.goal_lit)[0]
				s._chip(Maps.every_solid(s.map)[other], b)
				run(s, 0.05)
				ok(b.got == float(i), "the dark bell doesn't count")
				run(s, Sim.GUN_REST)
				var lit := s.goal_lit
				s._chip(Maps.every_solid(s.map)[lit], b)
				run(s, 0.05)
				ok(b.got == i + 1.0 and s.goal_lit != lit, "the glowing one does, and then the other glows")
				run(s, Sim.GUN_REST)
	run(s, 0.1)
	ok(s.ph == Sim.Ph.OVER and s.winner == b.c and b.half + b.wins == 1 and a.alive, kind + ": reaching the goal wins the round, with everyone still there")
	s = start(kind)
	s._fizzle(s.tanks[0], s.tanks[1])
	run(s, 0.2)
	ok(s.winner == s.tanks[1].c, kind + ": the last tank standing still wins")


func _not_everywhere() -> void:
	for m in Modes.LIST.size():
		var own: bool = Modes.LIST[m].id in ["boss", "hat", "ball", "chaos"]
		for kind in ["trophy", "ring", "gems", "bells"]:
			var s := Sim.new()
			for i in 4:
				s.add("p%d" % i, "P")
			s.set_mode(m)
			s.start_match()
			s.map = map_of(kind)
			s.rules = []
			if s.map >= 0:
				ok(s._goal_here().is_empty() == own, "%s in %s" % [kind, Modes.LIST[m].id])
	ok(start("ring", 2, 0, [Cards.at("hole")]).goal.is_empty(), "no ring where the floor is a hole")
	ok(start("trophy", 2, 0, [Cards.at("wrap")]).goal.is_empty(), "no trophy where home is one step away")


func _teams() -> void:
	var s := start("bells", 4, 1)
	var a := s.tanks[0]
	var mate: Sim.Tank = s.tanks.filter(func(p): return s.mates(a, p))[0]
	a.got = s.goal.need - 1.0
	ok(s.goal_share(mate) == s.goal_share(a), "teammates count together")
	mate.got = 1.0
	run(s, 0.1)
	ok(Modes.won(s.mode, a.c, s.winner) and Modes.won(s.mode, mate.c, s.winner), "and win together")


func _packets() -> void:
	for kind in ["trophy", "ring", "gems", "bells"]:
		var s := start(kind, 4)
		s.tanks[1].got = float(s.goal.need) / 2.0
		s.goal_by = s.tanks[2]
		var was := s.snapshot()
		var now := Codec.unpack_snapshot(Codec.pack_snapshot(was))
		ok(was.goal.size() == 7 and str(now.get("goal")) == str(was.goal), "%s comes through a packet: %s, %s" % [kind, was.goal, now.get("goal")])
	var plain := Sim.new()
	plain.add("a", "A")
	ok(Codec.unpack_snapshot(Codec.pack_snapshot(plain.snapshot())).goal == [], "nothing elsewhere")
