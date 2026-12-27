extends SceneTree
## Checks that each newer card, rule and fusion does what its text says.
## Run: godot --headless --path . -s tests/content_test.gd

const DT := 1.0 / 60.0
var bad := 0


func _init() -> void:
	seed(1)  # or once in a while a sandwich lands right on a tank and is gone before the check
	_cards()
	_parts()
	_rules()
	_fusions()
	_packets()
	_copies()
	print("content problems: ", bad)
	quit(1 if bad else 0)


func _ok(what: String, good: bool, detail: Variant = "") -> void:
	if not good:
		bad += 1
	print("%s %s %s" % ["ok  " if good else "FAIL", what, detail])


## An empty arena in mid-fight. Tank 0 is at (400, 360) facing right, the rest are lined up 200 apart to the right.
func _fight(hands: Array, rules := []) -> Sim:
	var s := Sim.new(99)
	for i in hands.size():
		s.add("p%d" % i, "P%d" % i)
	s.start_match()
	s.rules = rules.map(func(r): return Cards.at(r))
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
		p.trail_at = p.pos
		p.hop_cd = 0.0
		p.cd = 0.0
	return s


func _run(s: Sim, seconds: float, each := Callable()) -> void:
	for i in roundi(seconds / DT):
		s.step(DT)
		if each.is_valid():
			each.call()


func _saw(s: Sim, seconds: float, type: int) -> int:
	var ids := {}
	_run(s, seconds, func():
		for e in s.events:
			if e[1] == type:
				ids[e[0]] = true)
	return ids.size()


func _cards() -> void:
	var s := _fight([["hook"], []])
	s.tanks[0].shots += 1
	_run(s, 1.0)
	_ok("hook pulls", s.tanks[1].pos.x < 520 and s.tanks[1].pos.x > 430, s.tanks[1].pos.x)
	s = _fight([["echo"], []])
	s.tanks[0].shots += 1
	_ok("echo casts twice", _saw(s, 1.2, Sim.Ev.CAST) == 2, s.tanks[1].hp)
	s = _fight([["sticky"], []])
	s.tanks[1].pos = Vector2(900, 600)
	s.tanks[0].shots += 1
	_run(s, 1.8)
	_ok("sticky sticks", s.bolts.size() == 1 and s.bolts[0].stuck == 1, s.bolts.size())
	if s.bolts:
		s.tanks[1].pos = s.bolts[0].pos + Vector2(-100, 40)
	_run(s, 0.6)
	_ok("sticky leaps and hits", s.tanks[1].hp < s.tanks[1].s.hp, s.tanks[1].hp)
	s = _fight([["itch"], []])
	s.tanks[0].shots += 1
	_run(s, 4.0)
	var full: float = s.tanks[1].s.hp
	_ok("itch lasts 3 s", absf(full - 26.0 + 26 * 0.08 - 6 * 2.2 - s.tanks[1].hp) < 3.0, full - s.tanks[1].hp)
	s = _fight([["itch"], []])
	s.tanks[0].shots += 1
	_run(s, 0.6)
	s.tanks[1].hops += 1
	_run(s, 0.1)
	_ok("a hop cures itch", s.tanks[1].itch <= 0.0)
	s = _fight([["charge"], []])
	_run(s, 2.2)
	s.tanks[0].shots += 1
	_run(s, 0.6)
	_ok("charge hits 3.5 times as hard", absf(s.tanks[1].s.hp - s.tanks[1].hp - 26 * 3.5) < 2.0, s.tanks[1].s.hp - s.tanks[1].hp)
	s = _fight([["trade"], []])
	s.tanks[0].shots += 1
	_run(s, 0.6)
	_ok("trade swaps", s.tanks[0].pos.x > 550 and s.tanks[1].pos.x < 450, [s.tanks[0].pos.x, s.tanks[1].pos.x])
	s = _fight([["wiggle"], []])
	s.tanks[1].pos = Vector2(1200, 100)
	s.tanks[0].shots += 1
	var ys := []
	_run(s, 0.8, func(): if s.bolts: ys.append(s.bolts[0].pos.y))
	_ok("wiggle snakes both ways", ys.max() > 370 and ys.min() < 350 or ys.max() - ys.min() > 25, [ys.min(), ys.max()])
	s = _fight([["hungry"], []])
	s.tanks[0].shots += 1
	s.tanks[1].shots += 1
	_ok("hungry eats", _saw(s, 0.5, Sim.Ev.EAT) == 1, s.tanks[1].s.hp - s.tanks[1].hp)
	s = _fight([["steer"], []])
	s.tanks[1].pos = Vector2(400, 640)
	s.tanks[0].shots += 1
	_run(s, 0.1)
	s.tanks[0].want_aim = PI / 2
	_run(s, 0.6)
	_ok("steer turns bolts", s.bolts and s.bolts[0].vel.y > 300, s.bolts.map(func(b): return b.vel))


func _parts() -> void:
	var s := _fight([[], ["magnet"]])
	s.tanks[0].pos.y = 344  # a grazing hit without the magnet
	s.tanks[0].s.spread = 0.0
	s.tanks[0].shots += 1
	_run(s, 0.8)
	_ok("magnet bends", s.tanks[1].hp == s.tanks[1].s.hp)
	s = _fight([[], []])
	s.tanks[0].pos.y = 344
	s.tanks[0].s.spread = 0.0
	s.tanks[0].shots += 1
	_run(s, 0.8)
	_ok("and the same shot hits without one", s.tanks[1].hp < s.tanks[1].s.hp)
	s = _fight([["owl"], []])
	_ok("owl shoots", _saw(s, 3.2, Sim.Ev.OWL) == 2 and s.tanks[1].hp < s.tanks[1].s.hp, s.tanks[1].hp)
	s = _fight([["glue"], []])
	s.tanks[0].move = Vector2.RIGHT
	s.tanks[1].pos = Vector2(400, 360 + 300)
	_run(s, 1.0)
	s.tanks[1].pos = Vector2(450, 360)
	_run(s, 0.05)
	_ok("glue slows", s.tanks[1].slow > 0.0 and s.tanks[0].slow <= 0.0, s.puddles.size())
	s = _fight([["cannon"], []])
	s.tanks[0].move = Vector2.RIGHT
	s.tanks[0].hops += 1
	_run(s, 0.1)
	s.tanks[1].pos = Vector2(700, 360)
	_ok("cannon shocks", _saw(s, 0.8, Sim.Ev.SHOCK) == 1 and s.tanks[1].pos.x > 740, s.tanks[1].pos.x)
	s = _fight([[], ["mirror"]])
	s.tanks[0].shots += 1
	_run(s, 0.18)
	s.tanks[1].wards += 1
	_run(s, 0.2)
	_ok("mirror triples", s.bolts.size() == 3, s.bolts.size())
	s = _fight([["panic"], []])
	s.tanks[0].hp = 20
	s.tanks[0].move = Vector2.UP
	_run(s, 1.0)
	_ok("panic speeds up", s.tanks[0].pos.y < 360 - 240, 360 - s.tanks[0].pos.y)
	s = _fight([["popper"], []])
	s.tanks[0].hops += 1
	_run(s, 0.05)
	_ok("popper fires six", s.bolts.size() == 6, s.bolts.size())
	s = _fight([["decoy"], ["homing"]])
	s.tanks[0].move = Vector2.UP
	s.tanks[0].hops += 1
	_run(s, 0.05)
	_ok("decoy stays behind", s.twins.size() == 1 and s.twins[0].pos.x == 400)
	_run(s, 0.6)
	s.tanks[1].shots += 1
	_run(s, 0.6)
	_ok("decoy soaks up a bolt", s.twins.is_empty() and s.tanks[0].hp == s.tanks[0].s.hp)


func _rules() -> void:
	var s := _fight([[], []], ["snack"])
	s.tanks[0].hp = 50
	_run(s, 3.0)
	_ok("a sandwich appears", s.snacks.size() == 1)
	if s.snacks:
		s.tanks[0].pos = s.snacks[0]
	_run(s, 0.05)
	_ok("a sandwich heals", s.tanks[0].hp == 85.0, s.tanks[0].hp)
	s = _fight([[], []], ["blood"])
	_run(s, 2.0)
	_ok("blood drains", absf(s.tanks[0].s.hp - 6.0 - s.tanks[0].hp) < 0.5, s.tanks[0].hp)
	s = _fight([[], []], ["moon"])
	_ok("moon hops", s.tanks[0].s.hop_cd < 1.0)
	s = _fight([[], []], ["wind"])
	s.tanks[1].pos = Vector2(1200, 100)
	s.tanks[0].shots += 1
	_run(s, 0.5)
	_ok("wind bends", s.bolts and s.bolts[0].vel.distance_to(Vector2(520, 0)) > 100.0, s.bolts.map(func(b): return b.vel))
	s = _fight([[], []], ["potato"])
	_run(s, 1.2)
	_ok("potion is handed out", s.potato != null)
	var from := s.potato
	var to := s.tanks[1] if from == s.tanks[0] else s.tanks[0]
	_run(s, 0.6)
	from.shots += 1
	_run(s, 0.6)
	_ok("a hit passes it on", s.potato == to)
	var before := to.hp
	_run(s, 8.0)
	_ok("it goes off", to.hp < before - 40.0, before - to.hp)
	s = _fight([[], [], []], ["sore"])
	s._hurt(s.tanks[2], 999, s.tanks[0])
	_run(s, 1.2)
	s.tanks[2].shots += 1
	_run(s, 0.1)
	_ok("sore losers drop rocks", s.meteors.size() == 1)
	_run(s, 1.5)
	_ok("rocks land", s.meteors.is_empty())
	s = _fight([[], []], ["bumper"])
	s.tanks[1].pos.x = 520
	s.tanks[0].move = Vector2.RIGHT
	_run(s, 0.8)
	_ok("bumpers hurt", s.tanks[1].hp < s.tanks[1].s.hp)
	s = _fight([[], []], ["opposite"])
	s.tanks[0].move = Vector2.UP
	_run(s, 0.5)
	_ok("opposite drives down", s.tanks[0].pos.y > 400, s.tanks[0].pos.y)
	s = _fight([["grow"], []], ["fat"])
	s.tanks[1].pos = Vector2(1200, 100)
	s.tanks[0].shots += 1
	_run(s, 0.6)
	_ok("fat bolts", s.bolts and s.bolts[0].r > 14.0)


func _fusions() -> void:
	for f in range(14, Cards.FUSIONS.size()):
		var need: Array = Cards.FUSIONS[f].need
		_ok("fusion " + Cards.FUSIONS[f].name, Cards.at(need[0]) >= 0 and Cards.at(need[1]) >= 0 and Cards.fusions(need.map(func(c): return Cards.at(c))) == [f])
	var s := _fight([["hook", "ram"], []])
	s.tanks[0].shots += 1
	_run(s, 1.2)
	_ok("scorpion rams what it reels in", s.tanks[1].s.hp - s.tanks[1].hp > 50.0, s.tanks[1].s.hp - s.tanks[1].hp)
	s = _fight([["echo", "twin"], []])
	s.tanks[0].shots += 1
	_ok("record repeats", _saw(s, 1.5, Sim.Ev.CAST) == 4)
	s = _fight([["itch", "frost"], []])
	s.tanks[0].shots += 1
	_run(s, 0.6)
	s.tanks[1].hops += 1
	_run(s, 0.1)
	_ok("freezer burn survives a hop", s.tanks[1].itch > 0.0)
	s = _fight([["charge", "grow"], []])
	s.tanks[1].pos = Vector2(1200, 100)
	_run(s, 2.2)
	s.tanks[0].shots += 1
	_run(s, 0.2)
	_ok("the big one is big", s.bolts and s.bolts[0].r > 20.0, s.bolts.map(func(b): return b.r))
	s = _fight([["trade", "mines"], []])
	s.tanks[0].mine_t = 99.0
	s.tanks[0].shots += 1
	_run(s, 1.2)
	_ok("bad trade blows up", s.tanks[1].s.hp - s.tanks[1].hp > 50.0 and s.tanks[0].hp > s.tanks[0].s.hp - 1.0, s.tanks[1].s.hp - s.tanks[1].hp)
	s = _fight([["hungry", "vamp"], []])
	s.tanks[0].hp = 50
	s.tanks[1].want_aim = PI
	s.tanks[0].shots += 1
	s.tanks[1].shots += 1
	_run(s, 0.25)
	_ok("buffet heals", s.tanks[0].hp >= 53.0, s.tanks[0].hp)
	s = _fight([[], ["magnet", "mirror"]])
	s.tanks[0].shots += 1
	_run(s, 1.0)
	_ok("policy returns", s.tanks[0].hp < s.tanks[0].s.hp and s.tanks[1].hp == s.tanks[1].s.hp)
	s = _fight([["glue", "wheels"], []])
	s.tanks[0].move = Vector2.RIGHT
	s.tanks[1].pos = Vector2(400, 660)
	_run(s, 1.0)
	s.tanks[1].pos = Vector2(450, 360)
	_run(s, 0.5)
	_ok("rubber burns", s.tanks[1].hp < s.tanks[1].s.hp - 4.0, s.tanks[1].hp)
	s = _fight([["cannon", "popper"], []])
	s.tanks[1].pos = Vector2(1200, 100)
	s.tanks[0].move = Vector2.RIGHT
	s.tanks[0].hops += 1
	_run(s, 0.55)
	_ok("finale fires on landing", s.bolts.size() >= 16, s.bolts.size())
	s = _fight([["panic", "plate"], []])
	_ok("wreck always panics", Sim.panicking(s.tanks[0]))
	s = _fight([["decoy", "mines"], []])
	s.tanks[0].mine_t = 99.0
	s.tanks[0].hops += 1
	_run(s, 0.7)
	s.tanks[1].pos = Vector2(400, 360)
	_run(s, 0.05)
	_ok("trojan explodes", s.tanks[1].hp < s.tanks[1].s.hp, s.tanks[1].hp)


func _packets() -> void:
	var s := _fight([["itch", "glue", "decoy"], ["charge"], []], ["snack", "potato"])
	s.tanks[0].move = Vector2.DOWN
	_run(s, 2.4)
	s.tanks[0].hops += 1
	s.tanks[2].itch = 1.0
	s.tanks[2].itch_by = s.tanks[0]
	_run(s, 0.05)
	var a := s.snapshot()
	var b := Codec.unpack_snapshot(Codec.pack_snapshot(a))
	var same: bool = not b.is_empty() and b.mines == a.mines and absf(b.fuse - a.fuse) < 0.06
	for i in 3:
		for k in ["potato", "itch", "charged", "slow", "alive"]:
			same = same and a.tanks[i][k] == b.tanks[i][k]
	_ok("packets carry the new things", same and a.fuse > 0.0 and a.tanks[1].charged, a.mines)
	for i in 100:
		s.puddles.append({"pos": Vector2(100 + i, 100), "o": s.tanks[0], "t": 4.0})
	for i in 100:
		s.bolts.append(s._bolt(s.tanks[0], Vector2(i, i), 0.0, s.tanks[0].s))
	var big := Codec.pack_snapshot(s.snapshot())
	_ok("a crowded packet still fits", big.size() <= Codec.MTU and not Codec.unpack_snapshot(big).is_empty(), big.size())


func _copies() -> void:
	var one := Cards.stats([Cards.at("tiny")], [])
	var two := Cards.stats([Cards.at("tiny"), Cards.at("tiny")], [])
	_ok("a second copy costs half", is_equal_approx(one.hp, 120.0 - 14.0 + Cards.HP_PER_CARD) and is_equal_approx(two.hp, one.hp - 7.0 + Cards.HP_PER_CARD), [one.hp, two.hp])
	_ok("and gives as much", is_equal_approx(two.r, 20.0 * 0.82 * 0.82) and is_equal_approx(two.spd, 215.0 * 1.05 * 1.05))
	var a := Cards.stats([Cards.at("boom"), Cards.at("boom")], [])
	_ok("slower casting halves too", is_equal_approx(a.rate, 0.44 * 1.18 * 1.09), a.rate)
	_ok("the card says so", Cards.lines(Cards.at("boom")) == [[false, "18% slower casting"]] and Cards.lines(Cards.at("boom"), true) == [[false, "9% slower casting"]], Cards.lines(Cards.at("boom"), true))
	for c in Cards.LIST.size():
		if Cards.LIST[c].kind != "rule" and not Cards.LIST[c].get("once", false):
			var costs := func(owned): return Cards.lines(c, owned).filter(func(l): return not l[0])
			if costs.call(false).is_empty() or costs.call(false) == costs.call(true) and costs.call(false) != [[false, "Shakier aim"]]:
				_ok("a copy of %s costs less" % Cards.LIST[c].name, false, Cards.lines(c, true))
