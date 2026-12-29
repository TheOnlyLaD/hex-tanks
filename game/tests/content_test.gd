extends SceneTree
## Checks that each newer card, rule and fusion does what its text says.
## Run: godot --headless --path . -s tests/content_test.gd

const DT := 1.0 / 60.0
const FREE := ["bless", "vanish", "mirror", "spare", "dozer", "shed"]  ## Cards whose cost is what they do, or being rare.
var bad := 0


func _init() -> void:
	seed(1)  # or once in a while a sandwich lands right on a tank and is gone before the check
	_cards()
	_parts()
	_rules()
	_fusions()
	_packets()
	_copies()
	_third_cards()
	_third_rules()
	_third_fusions()
	_bolt_cards()
	_cast_cards()
	_ward_cards()
	print("content problems: ", bad)
	quit(1 if bad else 0)


func _ok(what: String, good: bool, detail: Variant = "") -> void:
	if not good:
		bad += 1
	print("%s %s %s" % ["ok  " if good else "FAIL", what, detail])


## An empty arena in mid-fight. Tank 0 is at (400, 360) facing right, the rest are lined up 200 apart to the right.
func _fight(hands: Array, rules := []) -> Sim:
	var s := Sim.new(99)
	s.custom.twists = 0
	s.custom.starters = 0  # the ordinary cards, see tests/starters_test.gd for the others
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
	var s: Sim
	var paces := []
	for cards in [[], ["magnet"]]:
		s = _fight([[], cards])
		var b := s._bolt(s.tanks[0], s.tanks[1].pos - Vector2(130, 0), 0.0, s._plain)
		s.bolts = [b]
		_run(s, 0.1)
		paces.append(b.pos.x - s.tanks[1].pos.x + 130.0)
	_ok("enemy bolts crawl near a magnet", paces[1] < paces[0] * 0.5 and paces[1] > 0.0, paces)
	s.tanks[0].pos.y = 600.0
	s.bolts = [s._bolt(s.tanks[1], s.tanks[1].pos - Vector2(130, 0), PI, s._plain)]
	_run(s, 0.1)
	_ok("your own don't", s.bolts[0].pos.x < s.tanks[1].pos.x - 165.0, s.bolts[0].pos)
	s = _fight([["side"], []])
	s.tanks[0].s.spread = 0.0
	s.tanks[1].pos = Vector2(400, 40)
	s.tanks[0].aim = 0.0
	s.tanks[0].want_aim = 0.0
	s._cast(s.tanks[0])
	var wide := 0.0
	var met := false
	for i in 90:
		_run(s, DT)
		if s.bolts.size() == 3:
			wide = maxf(wide, absf(s.bolts[1].pos.y - 360.0))
			met = met or s.bolts[1].pos.distance_to(s.bolts[2].pos) < 24.0 and s.bolts[1].pos.x > 660.0
	_ok("side wands swing out wide and meet again", wide > 60.0 and met, [wide, met])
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
	s = _fight([["mirror"], ["mirror"]])
	s.tanks[0].shots += 1
	_run(s, 0.1)
	var many := 0
	for i in 120:  # two mirrors side by side, both warding all the time
		s.tanks[1].pos = s.tanks[0].pos + Vector2(95, 0)
		for p in s.tanks:
			p.ward = 0.3
		s.step(1.0 / 60.0)
		many = maxi(many, s.bolts.size())
	_ok("two mirrors don't fill the arena with one bolt", many > 3 and many <= 9, many)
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
	_ok("a sandwich heals completely", s.tanks[0].hp == s.tanks[0].s.hp, s.tanks[0].hp)
	_run(s, 3.9)
	_ok("the next one takes a while", s.snacks.is_empty())
	s = _fight([[], []], ["blood"])
	_run(s, 2.0)
	_ok("blood drains", absf(s.tanks[0].s.hp - 6.0 - s.tanks[0].hp) < 0.5, s.tanks[0].hp)
	s = _fight([[], []], ["moon"])
	s.tanks[0].move = Vector2.RIGHT
	s.tanks[0].hops += 1
	_run(s, 0.6)
	_ok("on the moon a hop takes longer", s.tanks[0].air > 0.0 and s.snapshot().tanks[0].air < 0.5, s.tanks[0].air)
	s = _fight([[], []], ["wind"])
	s.tanks[1].pos = Vector2(1200, 100)
	s.t = Sim.GUST_EVERY * 2.0
	s.bolts = [s._bolt(s.tanks[0], Vector2(300, 200), 0.0, s._plain), s._bolt(s.tanks[1], Vector2(500, 500), PI, s._plain)]
	for b in s.bolts:
		b.bounces = 9
		b.life = 9.0
	var flew := s.bolts.map(func(b): return b.vel)
	_run(s, 0.3)
	_ok("no wind between gusts", s.bolts.size() == 2 and s.bolts[0].vel.distance_to(flew[0]) < 1.0, s.bolts.map(func(b): return b.vel))
	s.t = Sim.GUST_EVERY * 3.0 - Sim.GUST
	s.bolts[0].pos = Vector2(640, 200)
	s.bolts[1].pos = Vector2(640, 500)
	_run(s, 0.3)
	var pushed := range(s.bolts.size()).map(func(i): return s.bolts[i].vel - flew[i])
	_ok("a gust sweeps all bolts the same way", pushed.size() == 2 and pushed[0].length() > 90.0 and pushed[0].distance_to(pushed[1]) < 5.0 and pushed[0].normalized().dot(Vector2.from_angle(Sim.wind_angle(s.t))) > 0.99, pushed)
	s.t = Sim.GUST_EVERY * 4.0 - Sim.GUST
	var stood := s.tanks.map(func(p): return p.pos)
	_run(s, Sim.GUST)
	var moved := range(2).map(func(i): return s.tanks[i].pos - stood[i])
	_ok("and tanks", moved[0].length() > 50.0 and moved[0].distance_to(moved[1]) < 12.0, moved)
	var edge := Maps.LIST.find_custom(func(m): return not m.get("gaps", []).is_empty())
	var hits_gap := 0
	for i in 40:  # beside a gap it holds back
		var at := Vector2(40 + i * 30, 360)
		var push := Sim.gust_at(at, 20.0, edge, Sim.GUST_EVERY - Sim.GUST / 2.0)
		hits_gap += int(push != Vector2.ZERO and Maps.over_gap(edge, at + push.normalized() * 30.0))
	_ok("never into a gap", hits_gap == 0, hits_gap)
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
	s = _fight([[], []], ["hole"])
	s.tanks[0].pos = Vector2(600, 360)
	_run(s, 0.3)
	_ok("the hole swallows a tank and spits it out", s.tanks[0].air > 0.0 and s.tanks[0].hp < s.tanks[0].s.hp)
	s = _fight([[], []], ["rubber"])
	s.tanks[1].pos = Vector2(1200, 100)
	s.tanks[0].pos = Vector2(100, 360)
	s.tanks[0].want_aim = PI * 0.8
	s.tanks[0].shots += 1
	_run(s, 0.4)
	_ok("rubber walls make a bolt faster and harder", s.bolts and s.bolts[0].vel.length() > 600.0 and s.bolts[0].d > 30.0)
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
	for n: int in [2, 3]:  # two tanks pick fewer cards in a match, so they may fuse sooner
		var first := Cards.DUEL_FUSION_AT if n == 2 else Cards.FUSION_AT
		var early := _fusing(n, first - 2)
		var due := _fusing(n, first - 1)
		_ok("with %d tanks the first fusion comes with upgrade %d" % [n, first], early == 0 and due > 0, [early, due])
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
	var cost: float = Cards.LIST[Cards.at("tiny")].add.hp
	_ok("a second copy costs half", is_equal_approx(one.hp, 120.0 + cost + Cards.HP_PER_CARD) and is_equal_approx(two.hp, one.hp + cost / 2.0 + Cards.HP_PER_CARD), [one.hp, two.hp])
	_ok("and gives as much", is_equal_approx(two.r, 20.0 * 0.82 * 0.82) and is_equal_approx(two.spd, 215.0 * 1.05 * 1.05))
	var a := Cards.stats([Cards.at("owl"), Cards.at("owl")], [])
	var slower: float = Cards.LIST[Cards.at("owl")].mul.rate
	_ok("slower casting halves too", is_equal_approx(a.rate, 0.44 * slower * (1.0 + (slower - 1.0) / 2.0)), a.rate)
	a = Cards.stats([Cards.at("boom"), Cards.at("boom")], [])
	_ok("some cards do something else the second time", a.boom == 80.0 and is_equal_approx(a.dmg, 26.0 * 1.16) and is_equal_approx(a.rate, 0.44 * Cards.LIST[Cards.at("boom")].mul.rate), [a.boom, a.dmg, a.rate])
	for c in Cards.LIST.size():
		var id: String = Cards.LIST[c].id
		if Cards.LIST[c].kind == "rule":
			continue
		var first := StatSheet.card(c)
		_ok("%s says what it costs" % id, FREE.has(id) or first.any(func(l): return not l[0]) or Cards.LIST[c].get("add", {}).get("hp", 0.0) < 0.0, first)
	var own := StatSheet.card(Cards.at("plate"), [Cards.at("plate")])
	_ok("a card shows your own numbers", own.map(func(l): return l.slice(0, 4)) == [[true, "Health", "123", "128"], [false, "Drive speed", "94%", "91%"]], own)
	own = StatSheet.card(Cards.at("plate"), [], [Cards.at("glass")])
	_ok("with the house rules", own[0][2] == "72", own)
	own = StatSheet.card(Cards.at("plate"), [Cards.at("panic")])
	_ok("and the fusion it completes", own.any(func(l): return l[1] == "Panics at health" and l[3] == "always"), own)
	# Whatever a card or fusion touches has a row on the sheet, or is something only words can say.
	var everyone := Cards.BASE.duplicate()
	for c in Cards.LIST + Cards.FUSIONS:
		if c.get("kind", "") == "rule":
			continue
		var ids: Array = c.get("need", [c.get("id", "")])
		if c.get("only", false):  # it always comes with its class
			ids = [c["class"]] + ids
		var holder := Cards.stats(ids.map(func(id): return Cards.at(id)), [])
		for how in ["add", "mul", "set"]:
			for k in c.get(how, {}):
				if StatSheet.IN_WORDS.has(k):
					continue
				var other := holder.duplicate()
				other[k] = everyone[k] if other[k] != everyone[k] else other[k] * 1.5 + 1
				if StatSheet.of(holder) == StatSheet.of(other):
					_ok("%s of %s is on the card" % [k, c.name], false)


# --- third set ---

func _hits(s: Sim, n: int, gap := 0.5) -> void:
	for i in n:
		s.tanks[0].shots += 1
		_run(s, gap)


func _third_cards() -> void:
	var s := _fight([["stutter"], []])
	_ok("stutter casts three times", _saw_after_shot(s, 0.3, Sim.Ev.CAST) == 3)
	s = _fight([["second"], []])
	s.tanks[1].pos = Vector2(700, 560)
	s.tanks[0].shots += 1
	_run(s, 0.5)
	_ok("second thoughts hang", s.bolts.size() == 1 and s.bolts[0].hang > 0.0 and s.bolts[0].vel == Vector2.ZERO)
	_run(s, 0.9)
	_ok("then find someone out of line", s.tanks[1].hp < s.tanks[1].s.hp)
	s = _fight([["muddle"], []])
	_hits(s, 1)
	s.tanks[1].move = Vector2.RIGHT
	var x := s.tanks[1].pos.x
	_run(s, 0.4)
	_ok("muddle turns steering around", s.tanks[1].pos.x < x and s.snapshot().tanks[1].muddle)
	_run(s, 1.5)
	_ok("and wears off", s.tanks[1].muddle <= 0.0 and s.tanks[1].vel.x > 0.0)
	var off := 0.0  # a guest works out what a gust does to a bolt over a quarter of a second
	var none := 0.0
	for k in 24:
		var at := k * 0.1
		var fast := Vector2(500, 0)
		var pos := Vector2.ZERO
		var early := Vector2.ZERO
		var since := Vector2.ZERO
		for i in 18:
			fast += Vector2.from_angle(Sim.wind_angle(at + i / 60.0)) * Sim.GUSTY * Sim.gust(at + i / 60.0) / 60.0
			pos += fast / 60.0
			if i == 0: early = pos
			if i == 2: since = pos
		var way := (since - early) * 30.0
		none = maxf(none, pos.distance_to(since + way * 0.25))
		off = maxf(off, pos.distance_to(since + (way + Sim.blown(at + 0.05, 1.0 / 30.0, 0.25)) * 0.25))
	_ok("a guest knows where a gust takes a bolt (off by %.1f, without it %.1f)" % [off, none], off < 12.0 and none > 25.0)
	s = _fight([["fumble"], []])
	_hits(s, 1)
	s.tanks[1].id = "me"  # elsewhere a hop may have been on its way already, see Sim.ban_hops()
	s.tanks[1].wards += 1
	s.tanks[1].hops += 1
	_run(s, 0.1)
	_ok("fumble stops ward and hop", s.tanks[1].ward <= 0.0 and s.tanks[1].air <= 0.0)
	_run(s, 1.8)
	s.tanks[1].wards += 1
	_run(s, 0.1)
	_ok("for two seconds", s.tanks[1].ward > 0.0)
	s = _fight([["puff"], []])
	_hits(s, 2)
	_ok("puff makes it bigger", s.tanks[1].puff == 2 and is_equal_approx(s.tanks[1].s.r, 20.0 * 1.32), s.tanks[1].s.r)
	_run(s, 4.2)
	_ok("and lets the air out", s.tanks[1].puff == 0 and is_equal_approx(s.tanks[1].s.r, 20.0))
	s = _fight([["kick"], []])
	_hits(s, 1)
	_ok("a hit pins a sign", is_equal_approx(s.tanks[1].s.hp - s.tanks[1].hp, 26.0) and s.tanks[1].sign > 0.0)
	s._hurt(s.tanks[1], 10.0, s.tanks[0])
	_ok("the next hit takes it off and hurts more", is_equal_approx(s.tanks[1].s.hp - s.tanks[1].hp, 40.0) and s.tanks[1].sign == 0.0, s.tanks[1].s.hp - s.tanks[1].hp)
	_ok("and kicks it away", s.tanks[1].vel.x > 600.0, s.tanks[1].vel)
	s = _fight([["dice"], []])
	var rolls := {}
	for i in 60:
		s._volley(s.tanks[0], Vector2(100, 100), 0.0, 0.0, 1.0, false, 1)
		rolls[roundi(s.bolts[-1].d)] = s.bolts[-1].r
	_ok("dice roll six ways, and big ones look big", rolls.size() == 6 and rolls[75] > rolls[7] * 2.5, rolls)
	s = _fight([["shotgun"], []])
	s.tanks[1].pos.x = 480
	s.tanks[0].shots += 1
	_run(s, 0.05)
	_ok("a handful is five", s.bolts.size() == 5, s.bolts.size())
	_run(s, 0.6)
	_ok("which hurt up close and don't get far", s.bolts.is_empty() and s.tanks[1].s.hp - s.tanks[1].hp > 20.0, s.tanks[1].s.hp - s.tanks[1].hp)
	s = _fight([["rocks"], []])
	s.tanks[1].pos = Vector2(800, 600)
	_hits(s, 3)
	_ok("a rock every third cast", s.meteors.size() == 1 and s.meteors[0].pos.distance_to(s.tanks[1].pos) < 46.0)
	_run(s, 1.0)
	_ok("rocks hurt", s.tanks[1].hp < s.tanks[1].s.hp)
	s = _fight([["pan"], []])
	var stopped := 0
	for i in 40:
		s.t += 0.1
		s.tanks[1].cd = 0.0
		s.tanks[1].aim = PI
		s._cast(s.tanks[1])
		stopped += _saw(s, 0.45, Sim.Ev.CLANG)
		s.tanks[0].hp = 100.0
		s.tanks[0].pos = Vector2(400, 360)
	_ok("a pan swats some bolts, not most", stopped >= 3 and stopped <= 18, stopped)
	for full in [false, true]:  # a bolt right in front of a pan
		s = _fight([["pan", "plate"] if full else ["pan"], []])
		var at := Sim.pans(s.tanks[0].pos, s.tanks[0].s.r, s.tanks[0].c, s.tanks[0].s.pan, s.t)[0]
		var b := s._bolt(s.tanks[1], at + s.tanks[0].pos.direction_to(at) * 14.0, s.tanks[0].pos.angle_to_point(at) + PI, s._plain)
		b.vel *= 0.1
		var hard := b.d
		s.bolts = [b]
		_run(s, DT)
		if full:
			_ok("a full kitchen sends it back to its caster", b.o == s.tanks[0] and b.d > hard * 0.8 and b.vel.normalized().dot(b.pos.direction_to(s.tanks[1].pos)) > 0.98, [b.o.c, b.d, b.vel])
		else:
			_ok("a pan bats a bolt away as yours, weaker", s.bolts.size() == 1 and b.o == s.tanks[0] and b.d < hard * 0.6 and b.vel.dot(at - s.tanks[0].pos) > 0.0, [b.o.c, b.d, b.vel])
	s = _fight([[], ["jumpy"]])
	s.tanks[1].hop_cd = 2.0
	s._hurt(s.tanks[1], 10.0, s.tanks[0])
	_ok("springs throw it into the air when hit", s.tanks[1].air > 0.3 and s.tanks[1].hop_cd == 2.0)
	_run(s, 0.6)
	s._hurt(s.tanks[1], 10.0, s.tanks[0])
	_ok("but not again within a second", s.tanks[1].air <= 0.0)
	s = _fight([[], ["jumpy", "popper"]])
	s._hurt(s.tanks[1], 10.0, s.tanks[0])
	_ok("and that counts as a hop", s.bolts.size() + s._pending.size() == 6, s.bolts.size())
	for face in [PI, 0.0]:  # away from a bolt that comes from the right, and toward it
		s = _fight([["plate"], []])
		s.tanks[0].h = face
		s.tanks[0].aim = PI / 2.0
		s.tanks[0].want_aim = PI / 2.0
		s.tanks[0].hp = 100.0
		s.bolts = [s._bolt(s.tanks[1], s.tanks[0].pos + Vector2(60, 0), PI, s._plain)]
		var clangs := _saw(s, 0.12, Sim.Ev.CLANG)
		if face == PI:
			_ok("a bolt in the back comes out of the wand, hotter", clangs == 1 and s.tanks[0].hp == 100.0 and s.bolts.size() == 1 and s.bolts[0].o == s.tanks[0] and s.bolts[0].vel.y > 300.0 and absf(s.bolts[0].vel.x) < 1.0 and s.bolts[0].d > s._plain.dmg * 1.2, [clangs, s.tanks[0].hp])
		else:
			_ok("but not off the front", clangs == 0 and s.tanks[0].hp < 100.0, [clangs, s.tanks[0].hp])
	s = _fight([["hat", "hat"], []])
	for i in 3:
		s.bolts = [s._bolt(s.tanks[1], s.tanks[0].pos + Vector2(60, 0), PI, s._plain)]
		s.tanks[0].wards += 1
		_run(s, 0.2)
		_ok("two hats, two wards ready at once" if i < 2 else "and the third is the last", (s.tanks[0].ward_cd <= 0.0) == (i < 2) and s.tanks[0].hats == maxi(0, 1 - i), [i, s.tanks[0].ward_cd, s.tanks[0].hats])
	_run(s, 3.0)
	_ok("the hats come back", s.tanks[0].hats == 2)
	s = _fight([["gnome"], []])
	_run(s, 1.7)
	_ok("a gnome is planted", s.gnomes.size() == 1 and _floor(s, Sim.Thing.GNOME) == 1)
	_run(s, 2.5)
	_ok("and casts", s.tanks[1].hp < s.tanks[1].s.hp)
	s.tanks[1].pos = s.gnomes[0].pos + Vector2(20, 0)
	_run(s, 0.05)
	_ok("driving over it breaks it", s.gnomes.is_empty())
	s = _fight([[], ["bubble"]])
	_hits(s, 1)
	_ok("a bubble takes one hit", s.tanks[1].hp == s.tanks[1].s.hp and not s.tanks[1].bubble)
	_hits(s, 1)
	_ok("but not two", s.tanks[1].hp < s.tanks[1].s.hp)
	_run(s, 7.0)
	_ok("and grows back", s.tanks[1].bubble and s.snapshot().tanks[1].bubble)
	s = _fight([["lap"], []])
	_hits(s, 1)
	s.tanks[0].move = Vector2.DOWN
	_run(s, 0.4)
	_ok("a hit makes you fast", s.tanks[0].vel.length() > 215.0 * 1.3, s.tanks[0].vel.length())
	s = _fight([["chair"], []])
	s.tanks[1].pos = Vector2(1200, 100)
	_run(s, 1.0)
	s.tanks[0].fire = true
	var sat := _saw(s, 4.0, Sim.Ev.CAST)
	s = _fight([["chair"], []])
	s.tanks[1].pos = Vector2(1200, 100)
	s.tanks[0].fire = true
	s.tanks[0].move = Vector2.LEFT
	_ok("sitting casts faster", sat >= 1.3 * _saw(s, 4.0, Sim.Ev.CAST), sat)
	s = _fight([["vanish"], [], []])
	s.tanks[0].wards += 1
	_run(s, 0.1)
	_ok("a ward hides you", s.hidden(s.tanks[0]) and s.snapshot().tanks[0].hidden and s.unseen(s.tanks[0], s.tanks[1].pos))
	_ok("owls and gnomes can't find you", s._prey(s.tanks[1], Vector2(700, 360), 900.0) == s.tanks[2].pos)
	s.tanks[0].shots += 1
	_run(s, 0.4)
	_ok("casting gives you away", not s.hidden(s.tanks[0]))


func _saw_after_shot(s: Sim, seconds: float, type: int) -> int:
	s.tanks[0].shots += 1
	return _saw(s, seconds, type)


func _floor(s: Sim, kind: int) -> int:
	var list: PackedInt32Array = Codec.unpack_snapshot(Codec.pack_snapshot(s.snapshot())).mines
	return range(0, list.size(), 3).filter(func(i): return list[i + 2] >> 3 == kind).size()


func _third_rules() -> void:
	var s := _fight([[], []], ["espresso"])
	s.tanks[0].fire = true
	_ok("espresso doubles the casts", _saw(s, 2.0, Sim.Ev.CAST) >= 9)
	s = _fight([[], []], ["glass"])
	_ok("paper tanks have less health", is_equal_approx(s.tanks[0].hp, 72.0), s.tanks[0].hp)
	s = _fight([[], []], ["spin"])
	s.tanks[1].pos = Vector2(1000, 360)
	_run(s, 0.5)
	_ok("spin carries tanks clockwise", s.tanks[1].pos.y > 380.0 and s.tanks[0].pos.y < 345.0, [s.tanks[0].pos, s.tanks[1].pos])
	s = _fight([[], []], ["quake"])
	_run(s, Sim.QUAKE_EVERY - 0.3)
	_ok("the floor counts down", s.snapshot().quake > 0.0 and s.snapshot().quake < 0.5)
	s.tanks[1].hops += 1
	_run(s, 0.4)
	_ok("the floor hurts whoever stands on it", s.tanks[0].hp < s.tanks[0].s.hp and s.tanks[1].hp == s.tanks[1].s.hp)
	_ok("and throws them up", s.tanks[0].air > 0.0)
	s = _fight([[], []], ["hide"])
	_ok("nobody hides at the start", not s.hidden(s.tanks[0]))
	_run(s, 2.0)
	_ok("then everyone fades", s.hidden(s.tanks[0]) and s.hidden(s.tanks[1]))
	_hits(s, 1)
	_ok("casting and being hit show you", not s.hidden(s.tanks[0]) and not s.hidden(s.tanks[1]))
	s = _fight([[], []], ["star"])
	s.stars.append(Vector2(400, 360))
	_run(s, 0.05)
	_ok("a star is picked up", s.tanks[0].star and s.stars.is_empty() and s.snapshot().tanks[0].charged)
	s.stars.append(Vector2(800, 600))
	_ok("others stay on the floor", _floor(s, Sim.Thing.STAR) == 1)
	_hits(s, 1)
	_ok("and makes one cast three times as strong", s.tanks[1].s.hp - s.tanks[1].hp > 70.0 and not s.tanks[0].star, s.tanks[1].s.hp - s.tanks[1].hp)
	s = _fight([["hat"], []], ["grab"])
	var lent: Dictionary = Codec.unpack_roster(Codec.pack_roster(s.roster(), 0)).players[0]
	_ok("grab bag lends a card", s.tanks[0].loan >= 0 and lent.loan == s.tanks[0].loan and lent.cards == [Cards.at("hat")], lent.loan)
	_ok("which counts", is_equal_approx(s.tanks[0].s.hp, Cards.stats([Cards.at("hat"), lent.loan], s.rules).hp))
	s.rules.clear()
	s.start_round()
	_ok("for as long as the rule does", s.tanks[0].loan == -1)


func _third_fusions() -> void:
	var s := _fight([["stutter", "rapid"], []])
	_ok("tongue twister casts six times", _saw_after_shot(s, 0.5, Sim.Ev.CAST) == 6)
	s = _fight([["second", "wiggle"], []])
	s.tanks[1].pos = Vector2(1200, 80)
	s.tanks[0].shots += 1
	_run(s, 1.8)
	_ok("overthinking stops again", s.bolts.any(func(b): return b.turns >= 2))
	s = _fight([["muddle", "frost"], []])
	_hits(s, 1)
	_ok("brain freeze freezes", s.tanks[1].ice > 0.0 and s.tanks[1].muddle > s.tanks[1].ice)
	s = _fight([["fumble", "hat"], []])
	s.tanks[0].ward_cd = 3.0
	s.tanks[0].hop_cd = 3.0
	_hits(s, 1)
	_ok("pickpocket readies yours", s.tanks[0].ward_cd <= 0.0 and s.tanks[0].hop_cd <= 0.0)
	s = _fight([["puff", "quill"], []])
	s.tanks[1].pos.x = 700
	s.tanks[0].shots += 1
	var popped := _saw(s, 0.45, Sim.Ev.BOOM)
	for i in 2:
		s.tanks[1].hp = 100.0
		s.tanks[0].shots += 1
		popped += _saw(s, 0.6, Sim.Ev.BOOM)
	_ok("pop quiz bursts on the third hit", popped == 1 and s.tanks[1].puff == 0 and s.tanks[1].hp < 60.0, [popped, s.tanks[1].hp])
	s = _fight([["kick", "ram"], []])
	_hits(s, 1)
	s.tanks[1].vel = Vector2.ZERO
	s._hurt(s.tanks[1], 10.0, s.tanks[0])
	_ok("swift kick launches", s.tanks[1].air > 0.3 and s.tanks[1].hop_vel.x > 500.0, s.tanks[1].hop_vel)
	s = _fight([["dice", "twin"], []])
	var none := 0
	for i in 100:
		s.bolts.clear()
		s._volley(s.tanks[0], Vector2(100, 100), 0.0, 0.0, 1.0, false, 1)
		none += int(s.bolts.is_empty())
	_ok("double or nothing", none > 30 and none < 70, none)
	s = _fight([["shotgun", "shove"], []])
	s.tanks[1].pos.x = 520
	s.tanks[0].shots += 1
	s.tanks[1].shots += 1
	_run(s, 0.3)
	_ok("leaf blower clears bolts", s.tanks[0].hp == s.tanks[0].s.hp and s.tanks[1].hp < s.tanks[1].s.hp)
	s = _fight([["rocks", "echo"], []])
	s.tanks[1].pos = Vector2(800, 600)
	_hits(s, 1, 0.6)
	_ok("encore drops one at once", s.meteors.size() == 1)
	s = _fight([["pan", "plate"], []])
	_ok("full kitchen has two pans", Sim.pans(Vector2.ZERO, 20.0, 0, s.tanks[0].s.pan, 1.0).size() == 2)
	s = _fight([["jumpy", "vanish"], []])
	s._hurt(s.tanks[0], 10.0, s.tanks[1])
	_ok("smoke bomb hides you when hit", s.hidden(s.tanks[0]))
	s = _fight([["gnome", "shrub"], []])
	s.tanks[1].pos = Vector2(1200, 100)
	_run(s, 14.5)
	_ok("garden party has room for two or more", s.gnomes.size() >= 2, s.gnomes.size())
	s = _fight([[], ["bubble", "popper"]])
	_hits(s, 1, 0.42)
	_ok("pop star bursts", s.bolts.size() >= 9, s.bolts.size())
	s = _fight([["lap", "wheels"], []])
	s.tanks[0].hop_cd = 2.0
	_hits(s, 1)
	_ok("getaway car readies the hop", s.tanks[0].hop_cd <= 0.0 and s.tanks[0].zoom > 1.5)
	s = _fight([["chair", "charge"], []])
	s.tanks[1].pos = Vector2(1200, 100)
	_run(s, 1.5)
	_ok("sunday sniper winds up fast", Sim.new()._wound(s.tanks[0]) >= 1.0)
	s.tanks[0].shots += 1
	_run(s, 0.05)
	_ok("and shoots fast", s.bolts[0].vel.length() > 1100.0, s.bolts[0].vel.length())
	s = _fight([["vanish", "decoy"], []])
	s.tanks[0].wards += 1
	_run(s, 0.05)
	_ok("now you see me leaves a twin", s.twins.size() == 1 and s.tanks[0].vanish > 2.5)


# --- fourth set: faster, slower, bigger and smaller bolts ---

## The first bolt of a tank holding `cards`: how far it got in `seconds`, its size, damage, first and last speed.
func _flown(cards: Array, seconds := 0.5) -> Array:
	var s := _fight([cards, []])
	s.tanks[1].pos = Vector2(1200, 660)
	s.tanks[0].pos = Vector2(100, 100)
	s.tanks[0].shots += 1
	_run(s, DT * 1.5)
	var from := s.bolts[0].pos.x
	var first := s.bolts[0].vel.length()
	_run(s, seconds)
	return [s.bolts[0].pos.x - from, s.bolts[0].r, s.bolts[0].d, first, s.bolts[0].vel.length()]


func _bolt_cards() -> void:
	var plain := _flown([])
	var got := _flown(["express"])
	_ok("express delivery flies much farther in the same time", got[0] > plain[0] * 1.35, [plain[0], got[0]])
	got = _flown(["snail"])
	_ok("snail mail is slower, bigger and heavier", got[0] < plain[0] * 0.75 and got[1] > plain[1] * 1.3 and got[2] > plain[2] * 1.2, got)
	_ok("and stays in the air for longer", Cards.stats([Cards.at("snail")], []).life > 3.0)
	got = _flown(["huge"])
	_ok("oversized load is twice as wide", got[1] >= plain[1] * 2.0, got)
	var graze := func(cards):  # a shot that passes 30 beside the middle of a tank
		var s := _fight([cards, []])
		s.tanks[1].pos.y = 390.0
		s.tanks[0].s.spread = 0.0
		_hits(s, 1, 0.8)
		return s.tanks[1].hp < s.tanks[1].s.hp
	_ok("so it hits what a plain bolt misses", graze.call(["huge"]) and not graze.call([]))
	got = _flown(["speck"])
	_ok("fine print is tiny and hurts more", got[1] < plain[1] * 0.7 and got[2] > plain[2] * 1.15, got)
	got = _flown(["late"])
	_ok("running late starts slowly and speeds up", got[3] < plain[3] * 0.65 and got[4] > plain[4] * 1.2, got)
	_ok("but not for ever", _flown(["late", "express", "express", "ghost", "snail"], 1.6)[4] <= SimBolts.RUSH + 1.0)
	for id in ["express", "snail", "huge", "speck", "late"]:
		_ok("%s says so on the card" % id, StatSheet.card(Cards.at(id)).any(func(l): return l[1] in ["Bolt size", "Bolt speed"]), StatSheet.card(Cards.at(id)))
	var pile := Cards.stats([Cards.at("huge"), Cards.at("huge"), Cards.at("huge"), Cards.at("snail"), Cards.at("snail")], [Cards.at("fat")])
	_ok("a pile of big ones stays smaller than a tank and a half", pile.br <= 26.0, pile.br)
	pile = Cards.stats([Cards.at("speck"), Cards.at("speck"), Cards.at("speck")], [])
	_ok("a pile of tiny ones can still be seen", pile.br >= 3.0, pile.br)
	var hurt := func(cards):
		var s := _fight([cards, []])
		s.tanks[1].pos.x = 900.0
		_hits(s, 1, 1.0)
		return s.tanks[1].s.hp - s.tanks[1].hp
	var both := Cards.stats([Cards.at("express"), Cards.at("late")], [])
	_ok("speeding ticket hurts more at full speed", hurt.call(["express", "late"]) > both.dmg * 1.25, [both.dmg, hurt.call(["express", "late"])])
	var s := _fight([["snail", "frost"], []])
	s.tanks[1].pos = Vector2(620, 440)
	s.tanks[0].shots += 1
	_run(s, 0.7)
	_ok("cold front chills a tank it passes", s.tanks[1].slow > 0.0 and s.tanks[1].hp == s.tanks[1].s.hp and s.tanks[0].slow <= 0.0, [s.tanks[1].slow, s.tanks[1].hp])
	s = _fight([["speck", "shotgun"], []])
	s.tanks[0].shots += 1
	_run(s, 0.05)
	_ok("pocket sand is nine at once", s.bolts.size() == 9, s.bolts.size())
	for cards in [["huge", "shove"], ["huge"]]:
		s = _fight([cards, ["charge", "boom"]])
		s.tanks[1].want_aim = PI
		var big := s._bolt(s.tanks[0], Vector2(700, 200), 0.0, s.tanks[0].s)
		var heavy := s._bolt(s.tanks[1], Vector2(760, 200), PI, s.tanks[1].s)
		heavy.d *= 6.0
		s.bolts.append_array([big, heavy])
		_run(s, 0.1)
		_ok("steamroller rolls over a stronger bolt" if cards.size() > 1 else "and a big one alone is stopped by it", s.bolts.has(big) == (cards.size() > 1) and s.bolts.has(heavy) == (cards.size() == 1), s.bolts.size())


## How many bolts a tank holding `cards` casts in three seconds of holding the button, and the damage of the first and the last.
func _held(cards: Array) -> Array:
	var s := _fight([cards, []])
	s.tanks[1].pos = Vector2(1200, 660)
	s.tanks[0].fire = true
	var seen := {}
	var strong := []
	_run(s, 3.0, func():
		for b in s.bolts:
			if not seen.has(b.id):
				seen[b.id] = true
				strong.append(b.d))
	return [seen.size(), strong[0], strong[-1]]


func _cast_cards() -> void:
	var plain := _held([])
	var got := _held(["sugar"])
	_ok("sugar rush casts faster", got[0] > plain[0] and got[1] == plain[1], [plain, got])
	var sweet := _fight([["sugar"], []])
	_ok("and drives faster", sweet.snapshot().tanks[0].zoom and not sweet.snapshot().tanks[1].zoom)
	_run(sweet, 5.2)
	_ok("until it is over", not sweet.snapshot().tanks[0].zoom)
	got = _held(["stream"])
	_ok("runaway wand pours out weak bolts", got[0] >= plain[0] * 3 and got[1] < plain[1] * 0.5, got)
	var s := _fight([["volley"], []])
	s.tanks[1].pos = Vector2(1200, 660)
	s.tanks[0].fire = true
	_run(s, 0.3)
	_ok("three-round burp casts three", s.bolts.size() == 3, s.bolts.size())
	_run(s, 0.4)
	_ok("and then rests", s.bolts.size() == 3, s.bolts.size())
	s = _fight([["volley", "kick"], []])
	s.tanks[1].pos = Vector2(1200, 660)
	s.tanks[0].shots += 1
	_run(s, 0.5)
	_ok("drumroll casts five, each stronger", s.bolts.size() == 5 and s.bolts[4].d > s.bolts[0].d * 1.3 and s.bolts[1].d > s.bolts[0].d, s.bolts.map(func(b): return b.d))
	got = _held(["sugar", "stream"])
	var both := Cards.stats([Cards.at("sugar"), Cards.at("stream")], [])
	_ok("popcorn machine speeds up", got[0] > 3.0 / both.rate * 1.3, [got[0], 3.0 / both.rate])


## A fight in which tank 0 has just warded. The other stands `far` to its right.
func _warded(cards: Array, far := 120.0) -> Sim:
	var s := _fight([cards, []])
	s.tanks[1].pos.x = 400.0 + far
	s.tanks[0].hp = 50.0
	s.tanks[0].wards += 1
	_run(s, DT * 2.0)
	return s


func _ward_cards() -> void:
	var s := _warded(["mend"])
	s.bolts.append(s._bolt(s.tanks[1], s.tanks[0].pos + Vector2(60, 0), PI, s.tanks[1].s))
	_run(s, 0.1)
	_ok("a ward throws out soup, and more for a caught bolt", s.bowls.size() == 2 and s.tanks[0].hp == 50.0, s.bowls.size())
	_ok("everyone sees the bowls", range(0, s.snapshot().mines.size(), 3).filter(func(i): return s.snapshot().mines[i + 2] == s.tanks[0].c + Sim.Thing.SOUP * 8).size() == 2, s.snapshot().mines)
	s.tanks[0].pos = s.bowls[0].pos
	s.tanks[1].pos = Vector2(1200, 100)
	s.bowls = [s.bowls[0]]
	_run(s, DT)
	_ok("driving over one heals", s.bowls.is_empty() and s.tanks[0].hp == 68.0, s.tanks[0].hp)
	s = _warded(["mend"])
	s.tanks[1].pos = s.bowls[0].pos
	_run(s, DT)
	_ok("nobody unhurt takes it", s.bowls.size() == 1)
	s.tanks[1].hp = 20.0
	_run(s, DT)
	_ok("but an enemy may", s.bowls.is_empty() and s.tanks[1].hp == 38.0, s.tanks[1].hp)
	s = _warded(["mend"])
	_run(s, Sim.BOWL)
	_ok("it gets cold", s.bowls.is_empty())
	s = _warded(["mend", "hat"])
	s.tanks[0].hats = 0
	s.tanks[0].hats_t = 99.0
	s.tanks[0].pos = s.bowls[0].pos
	_run(s, DT)
	_ok("second helping heals more, and the hat is back", s.tanks[0].hp == 86.0 and s.tanks[0].hats == 1, [s.tanks[0].hp, s.tanks[0].hats])
	s = _fight([[], []], ["big"])
	s.tanks[0].hp = 1000.0
	s.tanks[1].hp = 1000.0
	var sizes := []
	for i in 5:
		s._strike(s._bolt(s.tanks[int(i == 4)], s.tanks[int(i != 4)].pos, 0.0, s._plain), s.tanks[int(i != 4)])
		s.t += 1.0
		sizes.append([s.tanks[0].puff, s.tanks[1].puff])
	_ok("big head: hits blow you up, being hit lets air out", sizes == [[1, 0], [2, 0], [3, 0], [3, 0], [2, 1]] and s.tanks[0].s.r > s.tanks[1].s.r, sizes)
	_run(s, 5.0)
	_ok("and it stays", s.tanks[0].puff == 2)
	var left := []
	for many in [10, 60]:  # the same old and new bolt, with few and with many others around
		s = _fight([[], []])
		s.bolts.clear()
		for i in many:
			var b := s._bolt(s.tanks[0], Vector2(100 + i * 16, 60 if i % 2 else 660), 0.0, s._plain)
			b.vel *= 0.01
			b.life = 2.0
			b.age = 1.0 if i < many / 2 else 0.0
			s.bolts.append(b)
		_run(s, 0.55)
		left.append([s.bolts.filter(func(b): return b.age > 1.0).size() * 2.0 / many, s.bolts.filter(func(b): return b.age < 1.0).size() * 2.0 / many])
	_ok("in a full sky old bolts go sooner, and new ones don't", left == [[1.0, 1.0], [0.0, 1.0]], left)
	var tides := [0.0, 1.9, 2.5, 5.0, 8.1, 9.9, 13.0].map(func(at): return roundi(Sim.tide(at)))
	_ok("high tide comes in and goes out again", tides[0] == 0 and tides[1] == 0 and tides[2] == 40 and tides[3] == 215 and tides[4] == 0 and tides[5] == 0 and tides[6] == 215, tides)
	s = _warded(["space"])
	_ok("personal space shoves", s.tanks[1].vel.x > 700.0 and s.tanks[1].hp == s.tanks[1].s.hp, s.tanks[1].vel)
	_ok("but not from far away", _warded(["space"], 260.0).tanks[1].vel.x < 1.0)
	s = _warded(["space", "shove"])
	_ok("get lost hurts too", s.tanks[1].hp < s.tanks[1].s.hp)
	s = _warded([])
	var plain: float = s.tanks[0].s.dmg
	s = _warded(["payback"], 700.0)
	s.tanks[0].shots += 1
	_run(s, 0.05)
	s.tanks[0].cd = 0.0
	s.tanks[0].shots += 1
	_run(s, 0.05)
	_ok("payback makes one cast stronger", s.bolts.size() == 2 and s.bolts[0].d > plain * 1.9 and is_equal_approx(s.bolts[1].d, s.tanks[0].s.dmg), s.bolts.map(func(b): return b.d))
	s = _warded(["payback", "rapid"], 700.0)
	s.tanks[1].s.hp = 9999.0  # so that the fight goes on, however many hit
	s.tanks[1].hp = 9999.0
	s.tanks[0].fire = true
	_run(s, 1.0)
	_ok("revenge season makes them all stronger", s.bolts.size() > 2 and s.bolts.all(func(b): return b.d > s.tanks[0].s.dmg * 1.4), s.bolts.map(func(b): return b.d))
	_run(s, 1.5)
	_ok("for two seconds", s.bolts[-1].d <= s.tanks[0].s.dmg * 1.01, s.bolts[-1].d)
	s = _warded(["snap"])
	_ok("cold snap chills", s.tanks[1].slow > 1.0 and s.tanks[1].ice <= 0.0 and s.tanks[0].slow <= 0.0)
	_ok("walk-in freezer freezes", _warded(["snap", "plate"]).tanks[1].ice > 0.5)
	s = _warded(["blink"])
	_ok("stage exit zaps you ahead, past whoever is there", s.tanks[0].pos.x > 560.0, s.tanks[0].pos)
	_partners()
	_ok("parting gift leaves three potions", _warded(["blink", "mines"]).mines.size() == 3)
	for map in Maps.LIST.size():  # never into a wall, a gap or the edge
		for i in 12:
			s = _fight([["blink"], []])
			s.map = map
			s.broken = 0
			var p := s.tanks[0]
			p.pos = Vector2(randf_range(60, 1220), randf_range(60, 660))
			p.aim = randf() * TAU
			var walls := Sim.live_walls(map, 0, s.t)
			if Maps.over_gap(map, p.pos, 4.0, s.t) or walls.any(func(w): return w.touches(p.pos, p.s.r + 1.0)):
				continue
			s._blink(p)
			if Maps.over_gap(map, p.pos, 0.0, s.t) or walls.any(func(w): return w.touches(p.pos, p.s.r)) or not Rect2(20, 20, 1240, 680).has_point(p.pos):
				_ok("stage exit ends somewhere safe on %s" % Maps.LIST[map].name, false, p.pos)


## How many of 400 hands offer a fusion to somebody with that many upgrades, one of them Split Shot, in a match of n tanks.
func _fusing(n: int, cards: int) -> int:
	var s := _fight(range(n).map(func(_i): return []))
	var p: Sim.Tank = s.tanks[1]
	p.cards.assign([Cards.at("split"), Cards.at("grow"), Cards.at("frost")].slice(0, cards))
	s.winner = s.tanks[0].c
	return range(400).filter(func(_i): return s._deal(p).any(func(c): return Cards.fusion_with(p.cards, c) >= 0)).size()


## The fifth set of fusions.
func _partners() -> void:
	var s := _fight([["vamp", "itch"], []])
	s.tanks[0].hp = 40.0
	s.tanks[1].itch = 3.0
	s.tanks[1].itch_t = 0.0
	s.tanks[1].itch_by = s.tanks[0]
	_run(s, 1.2)
	_ok("a mosquito drinks what the itch takes", s.tanks[0].hp > 42.0 and absf(s.tanks[0].hp - 40.0 - (s.tanks[1].s.hp - s.tanks[1].hp)) < 0.1, [s.tanks[0].hp, s.tanks[1].hp])
	s = _fight([["snail", "steer"], []])
	s.tanks[1].pos = Vector2(400, 660)
	s.tanks[0].shots += 1
	_run(s, 1.5)
	_ok("a parcel gets heavier", s.bolts and s.bolts[0].d > s.tanks[0].s.dmg * 1.5 and s.bolts[0].d <= s.tanks[0].s.dmg * 2.25, s.bolts.map(func(b): return b.d))
	s = _fight([["puff", "jumpy"], []])
	var p := s.tanks[0]
	var q := s.tanks[1]
	s._resize(q, 3)
	q.puff_t = 4.0
	p.pos = q.pos - Vector2(200, 0)
	p.move = Vector2.RIGHT
	p.hops += 1
	_run(s, Sim.HOP_TIME + 0.05)
	_ok("landing on a puffed-up tank bounces off", q.hp < q.s.hp - 45.0 and q.puff == 0 and p.air > 0.0, [q.hp, q.puff, p.air])
	_run(s, 1.2)
	_ok("once", p.air <= 0.0)
	s = _fight([["magnet", "pan"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	q.shots += 1
	_run(s, 0.9)
	for i in 8:  # whatever the pans were doing
		if p.stuck_on:
			break
		q.shots += 1
		_run(s, 0.9)
	_run(s, 1.5)  # until the last ones are gone, too
	_ok("bolts stick to the pans", p.stuck_on.size() >= 1 and s.bolts.is_empty(), [p.stuck_on, s.bolts.size()])
	var stuck := p.stuck_on.size()
	var seen: Dictionary = Codec.unpack_snapshot(Codec.pack_snapshot(s.snapshot()))
	_ok("where everyone can see them", seen.shields.size() == stuck and seen.shields[0][0] == p.c + Sim.Flying.STUCK * 8, seen.shields)
	p.shots += 1
	_run(s, DT)
	_ok("and fly off with a cast", p.stuck_on.is_empty() and s.bolts.size() == stuck + 1 and s.bolts.all(func(b): return b.o == p), s.bolts.size())
