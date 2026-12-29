extends SceneTree
## Checks what teammates can do for each other. Run: godot --headless --path . -s tests/team_test.gd

const DT := 1.0 / 60.0
var bad := 0


func check(what: String, ok: bool, more: Variant = "") -> void:
	print("ok    " if ok else "WRONG ", what, " ", more)
	if not ok:
		bad += 1


## 2v2 on an empty floor. 0 and 3 are together at (300, 200) and (500, 200), 1 and 2 far away at the bottom right.
func fight(hands := {}, rules := [], mode := 1) -> Sim:
	var s := Sim.new(3)
	s.custom.twists = 0
	for i in 4:
		s.add("p%d" % i, "P%d" % i)
	s.set_mode(mode)
	s.start_match()
	s.rules = rules.map(func(r): return Cards.at(r))
	for c in hands:
		s.by_colour(c).cards = hands[c].map(func(i): return Cards.at(i))
	s.start_round()
	s.map = 0
	s.broken = 255
	s.ph = Sim.Ph.FIGHT
	for p in s.tanks:
		p.pos = {0: Vector2(300, 200), 3: Vector2(500, 200), 1: Vector2(1000, 600), 2: Vector2(1150, 600)}[p.c]
		p.trail_at = p.pos
	return s


func run(s: Sim, seconds: float) -> Dictionary:
	var seen := {}
	for i in roundi(seconds / DT):
		s.step(DT)
		for e in s.events:
			seen[e[1]] = e
	return seen


func _init() -> void:
	seed(3)
	_rescue()
	_cards()
	print("team problems: ", bad)
	quit(bad)


func _rescue() -> void:
	var how := Modes.rescue(1)
	var s := fight()
	var a := s.by_colour(0)
	var b := s.by_colour(3)
	s._hurt(a, 999.0, s.by_colour(1))
	run(s, 0.5)
	check("a fizzled tank's hat lies there", a.down and not a.alive and s.ph == Sim.Ph.FIGHT)
	var seen := Codec.unpack_snapshot(Codec.pack_snapshot(s.snapshot()))
	check("guests see it, and where", seen.tanks[0].down and absf(seen.tanks[0].x - 300.0) < 1.0 and not seen.tanks[1].down)
	b.pos = a.pos + Vector2(40, 0)
	run(s, how.time * 0.5)
	seen = Codec.unpack_snapshot(Codec.pack_snapshot(s.snapshot()))
	check("and how far the rescue is", absf(seen.tanks[0].worn - 0.5) < 0.05, seen.tanks[0].worn)
	s.by_colour(1).pos = a.pos - Vector2(45, 0)
	var was := a.saved
	run(s, 0.5)
	check("an enemy next to it holds it up", is_equal_approx(a.saved, was))
	s.by_colour(1).pos = Vector2(1000, 600)
	b.pos = Vector2(500, 200)
	run(s, 0.5)
	check("walking off loses some of it", a.saved < was and a.saved > 0.0)
	b.pos = a.pos + Vector2(40, 0)
	var ev := run(s, how.time * 0.75)
	check("the teammate is back, with part of its health", a.alive and is_equal_approx(a.hp, a.s.hp * how.health) and ev.has(Sim.Ev.RESCUE) and b.tally.rescues == 1.0, a.hp)
	check("not harmed right away", a.ward > 0.0)
	a.ward = 0.0
	s._hurt(a, 999.0, s.by_colour(1))
	run(s, how.time + 1.0)
	check("only once a round", not a.alive and not a.down)
	s = fight()
	for c in [1, 2]:
		s._hurt(s.by_colour(c), 999.0, s.by_colour(0))
	run(s, 0.1)
	check("nobody left to rescue anyone: the round is over", s.ph == Sim.Ph.OVER and s.winner in [0, 3])
	s = fight({}, [], 0)
	s._hurt(s.by_colour(0), 999.0, s.by_colour(1))
	run(s, 0.2)
	check("no rescues in a free for all", not s.by_colour(0).down)
	s = fight({3: ["aid"]})
	a = s.by_colour(0)
	s._hurt(a, 999.0, s.by_colour(1))
	s.by_colour(3).pos = a.pos + Vector2(40, 0)
	run(s, how.time * 0.55)
	check("First Aid Kit: twice as fast, nearly full health", a.alive and a.hp > a.s.hp * 0.8, a.hp)


func _cards() -> void:
	var s := fight({0: ["cables"]})
	var foe := s.by_colour(1)
	foe.pos = Vector2(400, 200)
	var hp := foe.hp
	run(s, 1.0)
	check("Jumper Cables hurt whoever stands in the wire", foe.hp < hp - 20.0 and s.by_colour(3).hp == s.by_colour(3).s.hp, foe.hp - hp)
	s.by_colour(3).pos = Vector2(300, 690)
	s.by_colour(3).pos.x = 900.0
	hp = foe.hp
	run(s, 1.0)
	check("but not when the two are far apart", foe.hp >= hp)
	s = fight({3: ["body"]})
	var a := s.by_colour(0)
	var b := s.by_colour(3)
	s._hurt(a, 40.0, foe)
	check("Bodyguard takes half and feels half of that", is_equal_approx(a.hp, a.s.hp - 20.0) and is_equal_approx(b.hp, b.s.hp - 10.0), [a.hp, b.hp])
	s = fight({0: ["body"], 3: ["body"]})
	s._hurt(s.by_colour(0), 40.0, s.by_colour(1))
	check("two bodyguards don't pass it to and fro", is_equal_approx(s.by_colour(0).hp, s.by_colour(0).s.hp - 20.0))
	s = fight({0: ["five"]})
	b = s.by_colour(3)
	b.ward_cd = 3.0
	b.pos = s.by_colour(0).pos + Vector2(42, 0)
	var ev := run(s, 0.1)
	check("High Five speeds both up", ev.has(Sim.Ev.FIVE) and b.zoom > 2.0 and s.by_colour(0).zoom > 2.0 and b.ward_cd <= 0.0)
	for rule in ["", "kind"]:
		s = fight({}, [rule] if rule else [])
		a = s.by_colour(0)
		b = s.by_colour(3)
		b.hp = 50.0
		s._strike(s._bolt(a, b.pos, 0.0, a.s), b)
		check("a teammate's bolt " + ("heals under Friendlier Fire" if rule else "hurts"), b.hp > 50.0 if rule else b.hp < 50.0, b.hp)
	s = fight()
	b = s.by_colour(3)
	b.ward = 1.0
	var shot := s._bolt(s.by_colour(0), Vector2(450, 200), 0.0, s.by_colour(0).s)
	shot.d = 20.0
	s.bolts.append(shot)
	ev = run(s, 0.1)
	check("alley-oop: a teammate's ward makes a bolt stronger, and its own", ev.has(Sim.Ev.OOP) and is_equal_approx(shot.d, 30.0) and shot.o == b, shot.d)
	var team := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].get("team", false))
	var deals := {}
	for mode in 5:
		s = fight({}, [], mode)
		s.winner = 1
		for i in 300:
			for c in s._deal(s.by_colour(0)) + s._deal(s.by_colour(1)):
				if team.has(c):
					deals[mode] = deals.get(mode, 0) + 1
	check("cards for teammates only come up in 2v2", deals.keys() == [1] and deals[1] > 60, deals)
