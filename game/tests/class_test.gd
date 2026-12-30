extends SceneTree
## Checks the tank classes: what they do, who is offered them, and the setting that turns them off.
## Run: godot --headless --path . -s tests/class_test.gd

const DT := 1.0 / 60.0
var bad := 0


func _init() -> void:
	seed(1)
	_dozer()
	_show()
	_castle()
	_hearse()
	_shed()
	_truck()
	_van()
	_train()
	_sub()
	_clock()
	_offers()
	_off()
	_packets()
	print("class problems: ", bad)
	quit(1 if bad else 0)


func _ok(what: String, good: bool, detail: Variant = "") -> void:
	if not good:
		bad += 1
	print("%s %s %s" % ["ok  " if good else "FAIL", what, detail])


func _at(ids: Array) -> Array:
	return ids.map(func(id): return Cards.at(id))


## Tank 0 at (400, 360) facing right, the rest 200 apart to its right. Without walls unless `walls`.
func _fight(hands: Array, walls := false) -> Sim:
	var s := Sim.new(99)
	s.custom.twists = 0
	for i in hands.size():
		s.add("p%d" % i, "P%d" % i)
	s.start_match()
	for i in hands.size():
		s.tanks[i].cards = _at(hands[i])
	s.start_round()
	s.map = 0
	s.broken = 0 if walls else 0xffff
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


func _dozer() -> void:
	var s := _fight([["dozer"], []])
	var p := s.tanks[0]
	var q := s.tanks[1]
	_ok("it starts with a boulder", p.rubble == 1)
	p.wards += 1
	_run(s, 0.8)
	_ok("a ward throws it", p.rubble == 0 and q.hp < q.s.hp - Sim.BOULDER.dmg * 0.9 and p.ward <= 0.0, q.hp)
	p.wards += 1
	_run(s, 0.3)
	_ok("nothing to throw, nothing happens", s.bolts.is_empty() and p.ward <= 0.0)
	_run(s, Sim.SCRAPE + 0.1)
	_ok("an empty one scrapes something up", p.rubble == 1)
	s = _fight([["dozer"], []])
	p = s.tanks[0]
	s.tanks[1].shots += 1
	_run(s, 0.8)
	_ok("the blade stops bolts", p.hp == p.s.hp, p.hp)
	p.h = PI
	s.tanks[1].shots += 1
	_run(s, 0.8)
	_ok("the back is soft", absf(p.s.hp - p.hp - 26.0 * SimBolts.SOFT_BACK) < 1.0, p.s.hp - p.hp)
	s = _fight([["dozer"], []], true)
	p = s.tanks[0]
	var wall: Maps.Solid = Sim.live_walls(0, 0, 0.0).filter(func(w): return not w.is_round and not w.moves)[0]
	p.pos = Vector2(wall.rect.position.x - 24.0, wall.rect.get_center().y)
	p.move = Vector2.RIGHT
	_run(s, 0.6)
	_ok("pushing breaks a wall", s.broken & 1 << wall.i and p.rubble == 2, [s.broken, p.rubble])
	s = _fight([[], []], true)
	p = s.tanks[0]
	p.pos = Vector2(wall.rect.position.x - 24.0, wall.rect.get_center().y)
	p.move = Vector2.RIGHT
	_run(s, 1.0)
	_ok("but not for anyone else", s.broken == 0)
	s = _fight([["dozer", "bump"], []])
	s.tanks[0].move = Vector2.RIGHT
	_run(s, 1.0)
	q = s.tanks[1]
	_ok("a speed bump flattens", q.hp < q.s.hp - 15.0 and q.slow > 0.0 and q.hop_cd > 0.0, [q.hp, q.slow, q.hop_cd])
	s = _fight([["dozer", "rouser"], []])
	s.tanks[0].wards += 1
	var most := [0]
	_run(s, 0.8, func(): most[0] = maxi(most[0], s.bolts.size()))
	_ok("a boulder bursts into stones", most[0] == 6, most[0])
	s = _fight([["dozer", "wrecking"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	q.pos = Vector2(400, 440)
	p.hold = true
	p.wards += 1
	_run(s, 1.2)
	_ok("a wrecking ball swings", p.swing != null and q.hp < q.s.hp and q.pos.y > 460.0, [q.hp, q.pos])
	q.pos = Vector2(700, 360)
	q.vel = Vector2.ZERO
	var had := q.hp
	p.hold = false
	_run(s, 1.0)
	_ok("and is thrown when let go", p.swing == null and q.hp < had - Sim.BOULDER.dmg * 1.5, had - q.hp)
	s = _fight([["dozer", "wrecking"], []])
	p = s.tanks[0]
	p.hold = true
	p.wards += 1
	_run(s, 0.3)
	p.hp = 1.0
	s._hurt(p, 50.0, s.tanks[1])
	s.ph = Sim.Ph.FIGHT
	_run(s, 0.1)
	_ok("a fizzled tank's ball is gone", s.bolts.is_empty() and p.swing == null)
	s = _fight([["dozer", "wrecking"], ["hungry"]])
	p = s.tanks[0]
	p.hold = true
	p.wards += 1
	_run(s, 0.1)
	var eater := s._bolt(s.tanks[1], p.swing.pos, 0.0, s.tanks[1].s)
	s.bolts.append(eater)
	s._eat()
	_ok("hungry bolts can't eat a ball off its chain", s.bolts.has(p.swing) and s.bolts.has(eater))
	s.most_bolts = 1
	s._thin_out()
	_ok("nor is it lost when there are too many bolts", s.bolts.has(p.swing))


func _show() -> void:
	var s := _fight([["show"], []])
	var p := s.tanks[0]
	var q := s.tanks[1]
	q.pos = Vector2(1200, 100)
	p.move = Vector2.RIGHT
	_run(s, 0.6)
	var d: Sim.Tank = p.doubles[0]
	_ok("a double drives like a mirror", p.doubles.size() == 1 and absf(d.pos.x + p.pos.x - 800.0) < 6.0 and d.pos.x < 300.0, [p.pos, d.pos])
	var was := [p.pos, d.pos]
	p.hops += 1
	_run(s, DT)
	_ok("a hop swaps places", p.pos.distance_to(was[1]) < 12.0 and d.pos.distance_to(was[0]) < 12.0 and p.air <= 0.0)
	_ok("and only its player hears of it", s.events.all(func(e): return e[1] != Sim.Ev.SWAP and e[1] != Sim.Ev.HOP))
	s = _fight([["show"], []])
	p = s.tanks[0]
	_run(s, 0.1)
	p.hops += 1
	_run(s, DT)
	_ok("with the double too close it is a normal hop", p.air > 0.0 and p.doubles[0].air > 0.0)
	s = _fight([["show"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	_run(s, 0.1)
	d = p.doubles[0]
	d.pos = Vector2(400, 500)
	p.pos = Vector2(400, 100)
	q.pos = Vector2(600, 500)
	p.want_aim = p.pos.angle_to_point(q.pos)
	_run(s, 0.4)
	p.shots += 1
	_run(s, DT)
	for told in [[1, 170.0, false], [2, 130.0, true], [0, 130.0, false]]:  # another computer has decided, the host does the same
		var u := _fight([["show"], []])
		var far: Sim.Tank = u.tanks[0]
		u.tanks[1].pos = Vector2(1200, 100)
		_run(u, 0.6)
		far.id = "far"
		far.bot = false
		far.trade = told[0]
		far.doubles[0].pos = far.pos + Vector2(told[1], 0)
		far.hop_way = Vector2.RIGHT
		far.hops += 1
		_run(u, DT)
		_ok("a guest's word %d on swapping, from %d away" % [told[0], told[1]], (far.air <= 0.0) == told[2], far.air)
	var c := {"k": 1, "move": Vector2.ZERO, "aim": 0.0, "fire": true, "shots": 0, "wards": 0, "hops": 1, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": 0, "name": "A", "lean": 5, "trade": 2}
	var came := Codec.unpack_controls(Codec.pack_controls(c))
	_ok("and it arrives", came.trade == 2 and came.lean == 5 and came.fire and not came.up)
	_ok("every bolt has a fake one", s.bolts.size() == 2 and s.bolts.filter(func(b): return b.fake).size() == 1, s.bolts.size())
	var snap := s.snapshot()
	_ok("which look the same", snap.bolts[3] == snap.bolts[8] and snap.bolts[4] == snap.bolts[9], snap.bolts)
	_ok("the double aims at the same tank", absf(angle_difference(d.aim, d.pos.angle_to_point(q.pos))) < 0.05, d.aim)
	s.bolts = s.bolts.filter(func(b): return b.fake)
	_run(s, 0.6)
	_ok("and a fake one does nothing", q.hp == q.s.hp and s.bolts.is_empty(), q.hp)
	q.want_aim = PI
	q.shots += 1
	_run(s, 0.5)
	_ok("one hit pops a double", p.doubles.is_empty() and p.hp == p.s.hp)
	_run(s, 5.2)
	_ok("and it comes back", p.doubles.size() == 1)
	s = _fight([["show", "rabbit"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	_run(s, 0.1)
	p.doubles[0].pos = Vector2(480, 600)
	p.pos = Vector2(100, 100)
	q.pos = Vector2(700, 600)
	q.shots += 1
	_run(s, 0.5)
	_ok("a rabbit jumps out", s.bolts.any(func(b): return b.kind == Sim.Kind.RABBIT))
	_run(s, 2.0)
	_ok("and finds whoever did it", q.hp < q.s.hp, q.hp)
	s = _fight([["show", "misdirect", "house"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	_run(s, 0.1)
	_ok("a full house has three doubles", p.doubles.size() == 3 and p.doubles.map(func(x): return x.mirror) == Sim.MIRRORS)
	q.pos = Vector2(400, 700)
	p.pos = Vector2(100, 100)
	p.doubles[0].pos = Vector2(1000, 100)
	p.hops += 1
	_run(s, DT)
	p.shots += 1
	_run(s, DT)
	var hardest: float = s.bolts.map(func(b): return b.d).max()
	_ok("misdirection hits harder", absf(hardest - 26.0 * 1.9) < 0.5, hardest)


func _castle() -> void:
	var s := _fight([["castle"], []])
	var p := s.tanks[0]
	var q := s.tanks[1]
	p.hold = true
	_run(s, DT)
	_ok("holding ward raises the shield", p.guard and p.shields == 1 and p.ward <= 0.0)
	q.shots += 1
	_run(s, 0.5)
	_ok("it catches a bolt", p.caught == 1 and p.hp == p.s.hp and s.bolts.is_empty(), [p.caught, p.hp])
	p.shots += 1
	_run(s, DT)
	_ok("a cast throws it", p.shields == 0 and s.shields.size() == 1 and s.bolts.is_empty() and not p.guard)
	_run(s, 0.4)
	_ok("harder for what it caught", absf(q.s.hp - q.hp - p.s.bash - Sim.PER_CATCH) < 0.1, q.s.hp - q.hp)
	_run(s, 1.0)
	_ok("and it flies home", p.shields == 1 and s.shields.is_empty())
	p.pos = Vector2(400, 360)
	q.pos = Vector2(400, 460)
	q.vel = Vector2.ZERO
	q.want_aim = -PI / 2.0
	q.cd = 0.0
	q.shots += 1
	_run(s, 0.4)
	_ok("nothing from the side", p.hp < p.s.hp, p.hp)
	p.vel = Vector2.ZERO
	p.move = Vector2.RIGHT
	_run(s, 0.6)
	_ok("slow behind it", absf(p.vel.length() - p.s.spd * Sim.GUARD_PACE) < 3.0, p.vel.length())
	p.hold = false
	_run(s, 0.6)
	_ok("and fast again", absf(p.vel.length() - p.s.spd) < 3.0, p.vel.length())
	s = _fight([["castle"], [], []])
	p = s.tanks[0]
	p.hold = true
	_run(s, DT)
	p.shots += 1
	_run(s, 0.9)
	_ok("it bounces to the next tank", s.tanks[1].hp < s.tanks[1].s.hp and s.tanks[2].hp < s.tanks[2].s.hp, [s.tanks[1].hp, s.tanks[2].hp])
	s = _fight([["castle", "umbrella", "change", "mirror"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	p.hold = true
	p.hp = 50.0
	q.pos = Vector2(430, 560)
	q.want_aim = q.pos.angle_to_point(p.pos)
	q.shots += 1
	_run(s, 0.35)
	_ok("and what it catches heals", p.hp > 50.0 and p.hp < 60.0, p.hp)
	_ok("an umbrella covers the sides, and mirrors send three back", p.caught == 1 and s.bolts.size() == 3 and s.bolts.all(func(b): return b.o == p), [p.caught, s.bolts.size()])
	p.want_aim = p.pos.angle_to_point(q.pos)
	s.bolts.clear()
	_run(s, DT)
	p.shots += 1
	var most := [0]
	_run(s, 0.4, func(): most[0] = maxi(most[0], s.bolts.size()))
	_ok("loose change pours out", most[0] >= 3, most[0])
	s = _fight([["castle", "table", "dog"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	q.pos = Vector2(600, 100)
	p.hold = true
	_run(s, DT)
	p.shots += 1
	_run(s, 0.5)
	_ok("one more to hide behind", p.shields == 1 and p.guard and s.shields.size() == 2, [p.shields, s.shields.size()])
	q.pos = p.pos.lerp(s.shields[0].pos, 0.5)
	p.wards += 1
	_run(s, 0.6)
	_ok("a good dog runs home through a tank", q.hp < q.s.hp and p.shields == 3, [q.hp, p.shields])
func _truck() -> void:
	var s := _fight([["truck"], [], []])
	var p := s.tanks[0]
	var q := s.tanks[1]
	q.pos = Vector2(900, 600)
	s.tanks[2].pos = Vector2(1100, 600)
	p.pos = Vector2(200, 360)
	p.move = Vector2.RIGHT
	_run(s, 0.6)
	var slow := p.vel.length()
	_ok("it is slow on bare floor", p.ground == Rink.BARE and absf(slow - p.s.spd) < 3.0 and slow < 205.0, slow)
	_run(s, 1.4)
	_ok("its trail is ice", s.rink.has(Vector2(300, 360)) and not s.rink.has(Vector2(300, 440)) and not s.rink.has(p.pos))
	p.move = Vector2.LEFT
	_run(s, 1.2)
	_ok("it skates on it", p.ground == Rink.SKATES and p.vel.length() > slow * 1.6, p.vel.length())
	q.pos = Vector2(400, 360)
	q.vel = Vector2(200, 0)
	p.pos = Vector2(200, 100)
	p.move = Vector2.ZERO
	_run(s, 0.3)
	_ok("others slide", q.ground == Rink.SLIPS and q.vel.length() > 120.0 and not q.stuck, q.vel)
	_run(s, 25.0, func(): s.tanks[1].hp = 99.0; s.tanks[2].hp = 99.0)
	_ok("and it never melts", s.rink.has(Vector2(300, 360)))
	s.start_round()
	_ok("until the next round", s.rink.bits.is_empty() and p.ground == Rink.BARE)
	s = _fight([["truck"], [], []])
	s.rink.bits.resize(Rink.BYTES)
	s.rink.bits.fill(255)
	s.kick("p0")
	_run(s, DT)
	_ok("its ice stays after its player was removed", s.tanks.size() == 2 and s.tanks[0].ground == Rink.SLIPS)
	for hard in [false, true]:
		s = _fight([["truck", "scoops", "axel"] + (["hard"] if hard else []), []])
		p = s.tanks[0]
		q = s.tanks[1]
		s.rink.bits.resize(Rink.BYTES)
		s.rink.bits.fill(255)
		_run(s, 0.5)
		_ok("stopping on a hard freeze sticks: %s" % hard, q.stuck == hard)
		q.move = Vector2.DOWN
		_run(s, 0.4)
		_ok("so driving gets nowhere", q.pos.is_equal_approx(Vector2(600, 360)) == hard, q.pos)
		q.hops += 1
		_run(s, 0.2)
		_ok("a hop breaks free", not q.stuck and q.air > 0.0)
	_run(s, 0.6)
	q.hp = 100.0
	s._hurt(q, 10.0, p)
	_ok("two scoops hurt more on ice", absf(q.hp - (100.0 - 10.0 * (1.0 + p.s.scoop))) < 0.1 and q.hp < 89.0, q.hp)
	s = _fight([["truck", "scoops"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	p.want_aim = p.pos.angle_to_point(q.pos)
	p.shots += 1
	_run(s, 0.7)
	_ok("and leave ice where they end", s.rink.has(q.pos) or s.rink.has(Vector2(600, 360)), q.pos)
	s = _fight([["truck", "hard"], []])
	p = s.tanks[0]
	p.wards += 1
	_run(s, DT)
	_ok("a hard freeze's ward freezes the floor", s.rink.has(p.pos + Vector2(150, 0)) and not s.rink.has(p.pos + Vector2(260, 0)))
	s = _fight([["truck", "axel"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	s.rink.bits.resize(Rink.BYTES)
	s.rink.bits.fill(255)
	q.pos = p.pos + Vector2(60, 0)
	_run(s, DT)
	p.hops += 1
	_run(s, 0.1)
	_ok("a triple axel flings whoever is near", q.hp < q.s.hp and q.vel.x > 300.0, [q.hp, q.vel])
	s = _fight([["truck", "axel"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	s.rink.bits.resize(Rink.BYTES)
	s.rink.bits.fill(255)
	q.pos = Vector2(720, 360)
	_run(s, DT)
	p.hops += 1
	q.shots += 1
	_run(s, 0.3)
	_ok("a triple axel bats a bolt away", s.bolts.size() == 1 and s.bolts[0].o == p and p.hp == p.s.hp)


## Presses `p`'s cast button this many seconds after each beat, `n` times.
func _play(s: Sim, p: Sim.Tank, n: int, off := 0.0, each := Callable()) -> void:
	var beat := s._beat(p)
	var next := (floorf(s.t / beat) + 1.0) * beat + off
	while n > 0:
		if s.t + DT > next:
			p.shots += 1
			next += beat
			n -= 1
		s.step(DT)
		if each.is_valid():
			each.call()


func _van() -> void:
	var s := _fight([["van"], []])
	var p := s.tanks[0]
	var q := s.tanks[1]
	q.pos = Vector2(600, 650)
	var beat := s._beat(p)
	_ok("its beat is the music's", absf(beat - 60.0 / 138.0) < 0.001, beat)
	p.fire = true
	_run(s, 2.0)
	_ok("holding does nothing", s.bolts.is_empty() and p.casts == 0)
	p.fire = false
	_play(s, p, 4)
	_ok("a cast on every beat", p.casts == 4 and p.streak == 4, [p.casts, p.streak])
	_ok("each one harder", s.bolts.size() > 1 and s.bolts[-1].d > s.bolts[0].d, s.bolts.map(func(b): return b.d))
	_play(s, p, 1, beat / 2.0)
	_ok("off the beat it only squeaks", p.casts == 4 and p.streak == 0 and s.events.any(func(e): return e[1] == Sim.Ev.SQUEAK))
	_run(s, 0.5)
	var c := {"k": 1, "move": Vector2.ZERO, "aim": 0.0, "fire": false, "shots": p.shots + 1, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": 0}
	while absf(Beat.off(s.t, beat)) < beat * 0.4:
		s.step(DT)
	c.press = roundi((s.t - beat / 2.0 + 0.01) * 1000.0) & 0xffff  # it was on the beat where they are
	s.controls(p.id, c)
	s.step(DT)
	_ok("a slow connection doesn't matter", p.casts == 5 and p.streak == 1, [p.casts, p.streak])
	s = _fight([["van", "chord"], []])
	p = s.tanks[0]
	s.tanks[1].pos = Vector2(600, 650)
	var waves := []
	_play(s, p, 8, 0.0, func(): waves.append_array(s.bolts.filter(func(b): return b.s.wave and not waves.has(b))))
	_ok("two waves in eight casts", waves.size() == 2, waves.size())
	s = _fight([["van", "bass", "feedback"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	q.pos = Vector2(600, 650)
	_play(s, p, 4)
	_ok("nobody has flown yet", q.air <= 0.0 and p.streak == 4, p.streak)
	var hp := q.hp
	_play(s, p, 1)
	_ok("then the bass drops", q.air > 0.0 and q.hp < hp and p.streak == 1, [q.air, p.streak])
	q.pos = p.pos + Vector2(120, 0)
	_run(s, 1.0)
	s.bolts.clear()
	s.bolts.append(s._bolt(q, p.pos + Vector2(0, 100), 0.0, q.s))
	while absf(Beat.off(s.t, beat)) > 0.02:
		s.step(DT)
	s.bolts[0].pos = p.pos + Vector2(0, 100)
	p.ward_cd = 0.0
	p.wards += 1
	s.step(DT)
	_ok("feedback stops bolts", s.bolts.is_empty())
	_ok("and throws whoever is near back", q.vel.x > 300.0, q.vel)
	var casts := 0
	for k in 3:  # sometimes a wall is between them for most of the time
		s = _fight([["van"], [], []])
		s.skill = 2
		p = s.tanks[0]
		p.bot = true
		for i in [1, 2]:
			s.tanks[i].s.hp = 9999.0
			s.tanks[i].hp = 9999.0
		_run(s, 12.0)
		casts += p.casts
	_ok("bots keep the beat", casts > 24, casts)


func _hearse() -> void:
	var s := _fight([["hearse"], [], []])
	var p := s.tanks[0]
	var q := s.tanks[1]
	_ok("a hearse has less health", p.s.hp < s.tanks[1].s.hp * 0.8, p.s.hp)
	s._hurt(p, 500.0, q)
	_ok("fizzling makes a ghost", p.alive and p.haunt == p.s.hearse and s.ph == Sim.Ph.FIGHT)
	s._hurt(p, 30.0, q)
	_ok("which the same volley can't end", p.alive)
	_run(s, 0.7)
	s._hurt(p, 30.0, null)
	s._hurt(p, 30.0, p)
	_ok("nor the floor, nor itself", p.alive and p.haunt > p.s.hearse - 1.0, p.haunt)
	p.wards += 1
	_run(s, DT)
	_ok("a ghost can't ward", p.ward <= 0.0)
	p.shots += 1
	_run(s, 0.7)
	_ok("a hit brings it back", p.haunt <= 0.0 and p.alive and absf(p.hp - p.s.grave) < 0.1 and p.risen == 1 and q.hp < q.s.hp, [p.hp, p.haunt])
	_run(s, 1.0)
	s._hurt(p, 500.0, q)
	_ok("with a second less the next time", is_equal_approx(p.haunt, p.s.hearse - 1.0), p.haunt)
	_run(s, 0.7)
	s._hurt(p, 5.0, q)
	_ok("one hit ends a ghost", not p.alive and p.killer == q)
	s = _fight([["hearse"], []])
	p = s.tanks[0]
	s.tanks[1].pos = Vector2(1200, 100)
	s._hurt(p, 500.0, s.tanks[1])
	_run(s, p.s.hearse - 0.2)
	_ok("the round goes on meanwhile", s.ph == Sim.Ph.FIGHT and p.alive)
	_run(s, 0.4)
	_ok("time runs out", not p.alive and s.ph == Sim.Ph.OVER and s.winner == s.tanks[1].c and s.tanks[1].tally.kills == 1.0)
	s = _fight([["hearse"], [], []], true)
	p = s.tanks[0]
	var wall: Maps.Solid = Sim.live_walls(0, 0, 0.0).filter(func(w): return not w.is_round and not w.moves)[0]
	s.tanks[1].pos = Vector2(1200, 100)
	s.tanks[2].pos = Vector2(1200, 600)
	p.pos = Vector2(wall.rect.position.x - 24.0, wall.rect.get_center().y)
	s._hurt(p, 500.0, s.tanks[1])
	p.move = Vector2.RIGHT
	_run(s, 1.0)
	_ok("ghosts float through walls", p.pos.x > wall.rect.position.x + 60.0, [p.pos, wall.rect])
	p.pos = wall.rect.get_center()
	s._hurt(s.tanks[1], 10.0, p)
	_ok("and come back on free ground", p.haunt <= 0.0 and not wall.touches(p.pos, p.s.r), p.pos)
	s = _fight([["hearse", "haunting", "bearers"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	p.hp = 30.0
	p.souls = 1
	p.want_aim = p.pos.angle_to_point(q.pos)
	p.wards += 1
	var held := [0.0]
	_run(s, 1.5, func(): held[0] = maxf(held[0], q.held))
	_ok("a little ghost holds on, and brings the health home", q.hp < q.s.hp and p.hp > 30.0 and held[0] > 0.3, [q.hp, p.hp, held[0]])
	s = _fight([["hearse", "haunting", "bearers", "rites"], [], []])
	p = s.tanks[0]
	q = s.tanks[1]
	s._hurt(p, 500.0, s.tanks[2])
	_ok("pallbearers let it stay longer", p.haunt == p.s.hearse and p.haunt > 6.0)
	p.pos = q.pos
	_run(s, DT * 2.0)
	_ok("haunting counts as a hit, and last rites take the rest", p.haunt <= 0.0 and absf(p.hp - p.s.grave - 16.0) < 0.5 and absf(q.s.hp - q.hp - p.s.grave - 16.0) < 0.5, [p.hp, q.hp])
	s = _fight([["hearse"], [], []])
	p = s.tanks[0]
	q = s.tanks[1]
	s.tanks[2].pos = Vector2(1200, 660)
	for i in 3:
		p.shots += 1
		_run(s, 0.7)
	_ok("hits pull little ghosts out of tanks", p.souls == 3, p.souls)
	var ghosts: Dictionary = Codec.unpack_snapshot(Codec.pack_snapshot(s.snapshot()))
	_ok("everyone sees them ride along", ghosts.tanks[0].rubble == 3)
	q.vel = Vector2.ZERO
	q.pos = Vector2(700, 360)
	q.hp = q.s.hp
	p.wards += 1
	_run(s, 0.1)
	var out := s.snapshot()
	ghosts = Codec.unpack_snapshot(Codec.pack_snapshot(out))
	_ok("a ward sends them off", p.souls == 0 and p.ward > 0.0 and ghosts.shields == out.shields and out.shields.size() == 3 and out.shields[0][0] == p.c + Sim.Flying.SOUL * 8 and out.bolts.is_empty(), out.shields)
	_run(s, 1.8)
	_ok("they find someone, and pull out no more ghosts", q.hp < q.s.hp and p.souls == 0, [q.hp, p.souls])
	p.souls = 2
	p.pos = q.pos - Vector2(150, 0)
	q.vel = Vector2.ZERO
	s._hurt(p, 500.0, q)
	_ok("they leave a fizzled hearse too", p.haunt > 0.0 and p.souls == 0)
	_run(s, 1.0)
	_ok("and bring it back", p.haunt <= 0.0 and p.risen == 1, [p.haunt, p.risen])
	s = _fight([["hearse"], ["hearse"]])  # can't happen in a match, but mustn't break anything
	s._hurt(s.tanks[0], 500.0, s.tanks[1])
	s._hurt(s.tanks[1], 500.0, s.tanks[0])
	_ok("a ghost that makes a ghost is back", s.tanks[0].haunt <= 0.0 and s.tanks[1].haunt > 0.0)


func _shed() -> void:
	var s := _fight([["shed"], []])
	var p := s.tanks[0]
	var q := s.tanks[1]
	var from := p.pos
	p.shots += 1
	_run(s, DT)
	_ok("without flowers the wand works", s.bolts.size() == 1)
	_run(s, 1.0)
	q.hp = q.s.hp
	p.move = Vector2.DOWN
	p.hops += 1
	_run(s, 0.6)
	_ok("a hop plants a flower where it began", s.flowers.size() == 1 and s.flowers[0].pos.distance_to(from) < 3.0, s.flowers.size())
	p.move = Vector2.ZERO
	p.want_aim = p.pos.angle_to_point(q.pos)
	p.far = p.pos.distance_to(q.pos)
	p.shots += 1
	_run(s, DT)
	_ok("which then casts at the same spot", s.bolts.size() == 1 and s.bolts[0].pos.distance_to(from) < 40.0 and absf(angle_difference(s.bolts[0].vel.angle(), from.angle_to_point(q.pos))) < 0.06)
	_run(s, 0.6)
	_ok("and hits it", q.hp < q.s.hp)
	p.far = 0.0
	_ok("a controller finds the tank it points at", s._spot(p).distance_to(q.pos) < 20.0, s._spot(p))
	for i in 5:
		p.hop_cd = 0.0
		p.move = Vector2.from_angle(i * TAU / 5.0)
		p.hops += 1
		_run(s, 0.55)
	_ok("four at most", s.flowers.size() == 4, s.flowers.size())
	s = _fight([["shed", "compost", "trap"], []])
	p = s.tanks[0]
	q = s.tanks[1]
	p.pos = Vector2(200, 600)
	s.flowers.append({"pos": Vector2(500, 360), "o": p, "up": true, "t": 0.0})
	q.shots += 1
	var most := [0]  # the seeds fly any way, and one may hit something before the end
	_run(s, 0.4, func(): most[0] = maxi(most[0], s.bolts.size()))
	_ok("a bolt destroys a flower, and compost bursts", s.flowers.is_empty() and most[0] >= 3, [s.flowers.size(), most[0]])
	s.bolts.clear()
	s.flowers.append({"pos": Vector2(500, 360), "o": p, "up": true, "t": 0.0})
	q.move = Vector2.LEFT
	_run(s, 0.7)
	_ok("a trap holds whoever drives over it", s.flowers.is_empty() and q.held > 0.0 and q.vel.length() < 40.0, [q.held, q.vel])
	q.hops += 1
	_run(s, DT)
	_ok("and a held tank can't hop", q.air <= 0.0)
	s = _fight([["shed", "overgrown", "compost", "trap"], []])
	p = s.tanks[0]
	_ok("overgrown starts with six flowers", p.s.shed == 6 and s.flowers.size() == 6, s.flowers.size())
	s.flowers.clear()
	p.pos = Vector2(200, 600)
	s.flowers.append({"pos": Vector2(500, 360), "o": p, "up": true, "t": 0.0})
	s._wilt(s.flowers[0])
	_ok("and its flowers leave a root", s.flowers.size() == 1 and not s.flowers[0].up)
	_run(s, 5.2)
	_ok("that grows back", s.flowers[0].up)


## A match with this many wizards in which everybody picks at random. Looks at every hand.
func _match(people: int, custom: Dictionary, look: Callable) -> void:
	var s := Sim.new(99)
	s.set_custom(custom)
	s.custom.twists = 0
	for i in people:
		s.add("p%d" % i, "P%d" % i)
	s.start_match()
	for draft in 12:
		s.winner = -1
		s._start_draft()
		look.call(s, draft)
		for p in s.tanks:
			s.choose(p, randi() % maxi(1, p.offer.size()))


func _sub() -> void:
	var s := _fight([["sub"], []])
	var p := s.tanks[0]
	var q := s.tanks[1]
	p.wards += 1
	p.hold = true
	_run(s, 0.1)
	_ok("a ward dives", p.deep > 0.0 and p.ward <= 0.0, p.deep)
	s.bolts.append(s._bolt(q, p.pos + Vector2(80, 0), PI, q.s))
	var hp := p.hp
	_run(s, 0.4)
	_ok("bolts pass over it", p.hp == hp and p.deep > 0.0, [p.hp, hp])
	var shots := s.bolts.size()
	p.shots += 1
	_run(s, 0.1)
	_ok("it can't cast from below", s.bolts.size() <= shots)
	p.pos = q.pos - Vector2(30, 0)
	_run(s, 0.05)
	_ok("it passes under others", absf(p.pos.x - q.pos.x + 30.0) < 3.0, p.pos - q.pos)
	hp = q.hp
	p.hold = false
	_run(s, 0.1)
	_ok("coming up below somebody hurts and throws", p.deep == 0.0 and q.hp <= hp - 20.0 and q.air > 0.0, [p.deep, q.hp, q.air])
	_ok("and then it has to wait", p.ward_cd > 0.5, p.ward_cd)
	s = _fight([["sub"], []])
	p = s.tanks[0]
	p.wards += 1
	p.hold = true
	_run(s, 2.2)
	_ok("nobody stays down for ever", p.deep == 0.0)
	s = _fight([["sub", "tube"], []])
	p = s.tanks[0]
	p.wards += 1
	p.hold = true
	_run(s, 0.3)
	p.shots += 1
	_run(s, 0.1)
	_ok("a Torpedo Tube fires from below", s._flying().filter(func(f): return f[0] >> 3 == Sim.Flying.TORPEDO).size() == 2, s._flying())
	s = _fight([["sub", "whirl"], []])
	s.tanks[0].wards += 1
	s.tanks[1].pos = s.tanks[0].pos + Vector2(120, 0)
	_run(s, 0.5)
	_ok("a Whirlpool pulls others in", s.tanks[1].pos.distance_to(Vector2(400, 360)) < 105.0, s.tanks[1].pos)
	s = _fight([["sub", "kraken"], []])
	p = s.tanks[0]
	s.tanks[1].pos = p.pos + Vector2(190, 0)
	p.wards += 1
	_run(s, 0.6)
	_ok("the Kraken holds on", s.tanks[1].held > 0.5, s.tanks[1].held)


func _clock() -> void:
	var s := _fight([["clock"], []])
	var p := s.tanks[0]
	s.tanks[1].pos = Vector2(900, 600)
	p.move = Vector2.RIGHT
	_run(s, 1.0)
	var there := p.pos
	p.hp -= 30.0
	p.itch = 2.0
	p.itch_by = s.tanks[1]
	_run(s, 0.3)
	_ok("everyone sees where it would go", s._flying().any(func(f): return f[0] >> 3 == Sim.Flying.PAST))
	p.wards += 1
	_run(s, 0.05)
	_ok("a ward goes back in time", p.pos.distance_to(Vector2(400, 360)) < 20.0 and there.x > 480.0, [p.pos, there])
	_ok("wounds and curses are gone", p.hp == p.s.hp and p.itch <= 0.0, p.hp)
	p.move = Vector2.ZERO
	p.hp = 40.0
	_run(s, 8.0)
	p.wards += 1
	_run(s, 0.05)
	_ok("wounds older than three seconds stay", p.hp < 50.0, p.hp)
	s = _fight([["clock", "bomb"], []])
	p = s.tanks[0]
	_run(s, 0.2)
	p.pos = s.tanks[1].pos - Vector2(60, 0)
	p.wards += 1
	_run(s, 0.05)
	_ok("it leaves a Time Bomb", s.bombs.size() == 1 and p.pos.x < 450.0)
	_run(s, 0.8)
	_ok("which goes off", s.tanks[1].hp < s.tanks[1].s.hp and p.hp == p.s.hp and s.bombs.is_empty(), s.tanks[1].hp)
	s = _fight([["clock", "cuckoo"], []])
	_run(s, 0.1)
	s.tanks[0].wards += 1
	_run(s, 0.1)
	_ok("Cuckoo! sends two birds", s._flying().filter(func(f): return f[0] >> 3 == Sim.Flying.CUCKOO).size() == 2, s._flying())
	_run(s, 1.5)
	_ok("that find somebody", s.tanks[1].hp < s.tanks[1].s.hp)
	s = _fight([["clock", "wind2"], []])
	_run(s, 0.1)
	s.tanks[0].wards += 1
	_run(s, 0.1)
	_ok("a Second Wind hurries it", s.tanks[0].hurry > 0.5 and s.tanks[0].zoom > 0.5)
	s = _fight([["clock", "twice"], []])
	p = s.tanks[0]
	s.tanks[1].pos = Vector2(1000, 600)
	_run(s, 0.3)
	p.shots += 1
	_run(s, 0.7)
	s.bolts.clear()
	p.wards += 1
	_run(s, 0.1)
	_ok("Twice Upon a Time shows what it did", s._flying().any(func(f): return f[0] >> 3 == Sim.Flying.SHADE), s._flying())
	_run(s, 0.5)
	_ok("and casts it again", not s.bolts.is_empty())


func _train() -> void:
	var s := _fight([["train"], []])
	var p := s.tanks[0]
	_run(s, DT)
	_ok("a train starts with two wagons, in line behind it", p.wagon_at.size() == 2 and absf(p.wagon_at[0].x - 355.0) < 2.0 and absf(p.wagon_at[1].x - 317.0) < 2.0, p.wagon_at)
	p.shots += 1
	_run(s, DT)
	_ok("the wagons cast too", s.bolts.filter(func(b): return b.o == p).size() == 3, s.bolts.size())
	_run(s, 1.0)
	_ok("a hit adds a wagon, and one cast only one", p.wagons.size() == 3, p.wagons)
	for i in 5:
		s._hurt(s.tanks[1], 5.0, p)
		s.t += 2.0
	_ok("four is the most", p.wagons.size() == 4, p.wagons)
	s.tanks[1].pos = Vector2(1000, 600)
	p.move = Vector2.DOWN
	_run(s, 0.5)
	p.move = Vector2.RIGHT
	_run(s, 0.25)
	_ok("they follow round the corner", absf(p.wagon_at[1].x - 400.0) < 4.0 and p.pos.x > 430.0, [p.wagon_at, p.pos])
	p.move = Vector2.ZERO
	_run(s, 0.2)
	var hp := p.hp
	s.bolts.clear()
	var b := s._bolt(s.tanks[1], Vector2(p.wagon_at[1].x + 60.0, p.wagon_at[1].y), PI, s.tanks[1].s)
	s.bolts.append(b)
	_run(s, 0.2)
	_ok("a bolt that hits a wagon breaks it, not the engine", p.wagons.size() == 3 and p.hp == hp and s.bolts.is_empty(), [p.wagons, s.bolts.size()])
	var q := s.tanks[1]
	q.pos = Vector2(p.wagon_at[2].x - 30.0, p.wagon_at[2].y)
	hp = q.hp
	_run(s, 0.05)
	_ok("driving into one hurts and throws back", q.hp < hp and q.vel.length() > 200.0 and p.wagons.size() == 4, [q.hp, q.vel])
	s = _fight([["train", "powder"], []])
	_run(s, DT)
	s.tanks[1].pos = Vector2(s.tanks[0].wagon_at[1].x, 300)
	s._dent(s.tanks[0], 1, 99.0)
	_ok("a powder wagon blows up, and not its own train", s.tanks[1].hp < s.tanks[1].s.hp and s.tanks[0].hp == s.tanks[0].s.hp)
	s = _fight([["train", "runaway"], []])
	_run(s, DT)
	s.tanks[0].wards += 1
	_run(s, 2 * DT)
	_ok("a ward lets the last wagon go", s.tanks[0].wagons.size() == 1 and s._flying().size() == 1)
	_run(s, 1.2)
	_ok("which blows up at whoever it finds", s.tanks[1].hp < s.tanks[1].s.hp)
	s = _fight([["train", "grand", "dining"], []])
	_run(s, DT)
	s.tanks[0].hp = 50.0
	s._hurt(s.tanks[1], 5.0, s.tanks[0])
	_ok("a grand express has five, and dinner heals", s.tanks[0].wagons.size() == 6 and s.tanks[0].hp == 60.0)
	var to := Codec.unpack_snapshot(Codec.pack_snapshot(s.snapshot()))
	_ok("everyone hears how many", to.tanks[0].streak == 6)


func _offers() -> void:
	var sum := {"first": 0, "wrong": 0, "none": 0, "shared": 0, "master": 0, "hands": 0, "same": 0, "earned": 0, "late": 0}
	for g in 60:
		_match(3, {}, func(s: Sim, draft: int):
			var offered := []
			for p in s.tanks:
				var mine := Cards.class_of(p.cards)
				var classes := p.offer.filter(func(c): return Cards.LIST[c].has("becomes"))
				var locked := p.offer.filter(func(c): return Cards.LIST[c].has("class"))
				offered.append_array(classes)
				sum.first += int(draft == 0 and not classes.is_empty())
				sum.wrong += int(locked.any(func(c): return Cards.LIST[c]["class"] != mine) or mine and classes)
				sum.same += int(p.offer.any(func(c): return p.offer.count(c) > 1))
				if mine:
					var left := range(Cards.LIST.size()).filter(func(c): return Cards.LIST[c].get("class", "") == mine and not p.cards.has(c) and s._fits(c, p.cards) and Cards.fusion_with(p.cards, c) < 0)  # a fusion may have to wait
					sum.none += int(locked.is_empty() and not left.is_empty())
					sum.hands += 1
					var others := p.cards.filter(func(i): return Cards.LIST[i].has("class"))
					if others.size() >= Cards.EARNED and not others.any(func(i): return Cards.LIST[i].get("master", false)):
						sum.earned += 1
						sum.late += int(not p.offer.any(func(c): return Cards.LIST[c].get("master", false)))
				for c in locked:
					sum.master += int(Cards.LIST[c].get("master", false) and p.cards.filter(func(i): return Cards.LIST[i].has("class")).size() < Cards.EARNED)
				sum.shared += int(s.tanks.any(func(q): return q != p and mine and Cards.class_of(q.cards) == mine))
			sum.shared += int(offered.size() > offered.reduce(func(have, c): return have if have.has(c) else have + [c], []).size()))
	var many := Cards.CLASSES.size()
	_ok("first hands hold a class, as long as there are any", sum.first == 60 * mini(3, many), sum.first)
	_ok("nobody is offered another class's cards, or a second class", sum.wrong == 0, sum.wrong)
	_ok("a tank with a class always finds one of its cards", sum.none == 0 and sum.hands > 100, [sum.none, sum.hands])
	_ok("no two tanks share a class", sum.shared == 0, sum.shared)
	_ok("masterpieces have to be earned", sum.master == 0, sum.master)
	_ok("and then they are in every hand until they are taken", sum.late == 0 and sum.earned > 100, [sum.late, sum.earned])
	_ok("no card twice in a hand", sum.same == 0, sum.same)
	var twice := 0
	for g in 60:  # Ann leaves with a class, cards are dealt, and she comes back
		var s := Sim.new(99)
		s.custom.twists = 0
		for i in 4:
			s.add("p%d" % i, ["Ann", "Bob", "Cat", "Dan"][i])
		s.start_match()
		s.tanks[0].cards = _at(["truck"])
		s.remove("p0")
		s.winner = -1
		s._start_draft()
		twice += int(s.tanks.any(func(q): return q.offer.has(Cards.at("truck"))))
	_ok("the class of someone who left is kept for them", twice == 0, twice)
	var full := _at(["dozer"]) + range(Cards.MAX_UPGRADES)
	Cards.trim(full)
	_ok("a tank never loses its class", Cards.class_of(full) == "dozer" and full.size() == Cards.MAX_UPGRADES)
	for i in Cards.LIST.size():
		var c := Cards.LIST[i]
		if c.has("becomes") and not (Cards.CLASSES.has(c.becomes) and c.id == c.becomes) or c.has("class") and not Cards.CLASSES.has(c["class"]):
			_ok("%s belongs to a class that exists" % c.id, false)


func _off() -> void:
	var seen := {}
	_match(3, {"classes": 0}, func(_s, _d): pass)
	for g in 40:
		_match(4, {"classes": 0}, func(s: Sim, _draft):
			for p in s.tanks:
				for c in p.offer:
					seen[Cards.LIST[c].id] = true)
	_ok("without classes there are none", seen.keys().all(func(id): return not Cards.LIST[Cards.at(id)].has("becomes") and not Cards.LIST[Cards.at(id)].get("only", false)))
	_ok("and their older cards are for everyone", ["ram", "hook", "cannon", "decoy", "trade", "frost", "snap", "muddle", "echo", "stutter", "rocks"].all(func(id): return seen.has(id)), seen.size())
	var c := Custom.unpack(Custom.pack(Custom.clean({"classes": 0})))
	_ok("the setting travels", c.classes == 0 and Custom.clean({}).classes == 1)
	_ok("and leaves a match counting", Custom.counts(c) and not Custom.is_normal(c), Custom.changes(c))
	c = Custom.clean({"off": [Cards.at("dozer")]})
	_ok("leaving one class out opens its cards", not Custom.locked(c, Cards.at("ram")) and Custom.locked(c, Cards.at("decoy")))


func _packets() -> void:
	var s := _fight([["dozer", "wrecking"], ["show", "misdirect", "rabbit", "house"], [], []])
	s.tanks[1].move = Vector2(1, 1)
	s.tanks[0].hold = true
	s.tanks[0].wards += 1
	_run(s, 0.3)
	var from := s.snapshot()
	var to := Codec.unpack_snapshot(Codec.pack_snapshot(from))
	_ok("rubble and doubles arrive", to.tanks[0].rubble == s.tanks[0].rubble and to.doubles.size() == 3 and absf(to.doubles[2].x - from.doubles[2].x) < 0.1 and to.doubles[2].mirror == 2)
	s.tanks[2].stuck = true
	s.tanks[3].streak = 8
	for k in Rink.BYTES:
		s.rink.add(0, PackedByteArray([1]) if k == 0 else PackedByteArray())
	s.rink.bits[200] = 7
	var ice := Rink.new()
	var sizes := []
	for k in 12:
		var data := Codec.pack_snapshot(s.snapshot())
		sizes.append(data.size())
		to = Codec.unpack_snapshot(data)
		ice.add(to.rink_row, to.rink)
	_ok("ice arrives in twelve pieces", ice.bits == s.rink.bits)
	_ok("and who is stuck, and the streak", to.tanks[2].stuck and not to.tanks[3].stuck and to.tanks[3].streak == 8)
	_ok("packets stay small", sizes.max() <= Codec.MTU, sizes.max())
	_ok("so does what a bolt is", to.bolts[3] == 4 + Sim.Kind.BALL, to.bolts)
	s = _fight([["castle", "table"], []])
	s.tanks[0].hold = true
	_run(s, DT)
	s.tanks[0].shots += 1
	_run(s, 0.1)
	from = s.snapshot()
	to = Codec.unpack_snapshot(Codec.pack_snapshot(from))
	_ok("a flying shield arrives, and how many are left", to.shields == from.shields and to.shields.size() == 2 and to.tanks[0].rubble == 1, [to.shields, from.shields])
	s = _fight([["hearse"], ["shed"], [], []])
	s._hurt(s.tanks[0], 500.0, s.tanks[1])
	s.tanks[2].held = 1.0
	s.flowers.append({"pos": Vector2(500, 360), "o": s.tanks[1], "up": true, "t": 0.0})
	s.flowers.append({"pos": Vector2(500, 460), "o": s.tanks[1], "up": false, "t": 2.0})
	to = Codec.unpack_snapshot(Codec.pack_snapshot(s.snapshot()))
	_ok("ghosts, flowers and held tanks arrive", to.tanks.map(func(p): return p.ghost) == [true, false, false, false] and to.tanks[2].held and not to.tanks[0].held and to.mines.slice(2, 3)[0] == 1 + Sim.Thing.FLOWER * 8 and to.mines[5] == 1 + Sim.Thing.ROOT * 8)
	var c := {"k": 5, "far": 400.0, "move": Vector2.ZERO, "aim": 1.0, "fire": false, "hold": true, "shots": 0, "wards": 1, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": 0, "name": "A"}
	var got := Codec.unpack_controls(Codec.pack_controls(c))
	_ok("and a held ward", got.hold and not got.fire and absf(got.far - 400.0) < 6.0)
	_ok("and a held ward", got.hold and not got.fire)
	c.press = 40000
	_ok("and when it was pressed", Codec.unpack_controls(Codec.pack_controls(c)).press == 40000)
