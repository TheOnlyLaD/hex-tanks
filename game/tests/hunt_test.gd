extends SceneTree
## Boss fights: parcels, crates, and what each class does for its friends. See sim_hunt.gd.
## godot --headless --path . -s res://tests/hunt_test.gd

const DT := 1.0 / 60.0
var bad := 0


func check(what: String, good: bool) -> void:
	print("good   " if good else "WRONG  ", what)
	bad += 0 if good else 1


## A boss far away and hunters who only do as they are told. `cards` is one list of ids for each hunter.
func _fight(cards: Array) -> Sim:
	var sim := Sim.new(5)
	sim.custom.starters = 0
	for i in cards.size() + 1:
		sim.add("p%d" % i, "P%d" % i)
	sim.set_mode(Modes.LIST.find_custom(func(m): return m.id == "boss"))
	sim.winner = 0
	for i in cards.size():
		sim.tanks[i + 1].cards = cards[i].map(func(id): return Cards.at(id))
	sim.map_bag = [0]
	sim.start_round()
	while sim.ph == Sim.Ph.COUNT:
		sim.step(DT)
	sim.broken = 0xffff  # no walls
	sim.tanks[0].pos = Vector2(1180, 620)
	for i in cards.size():
		sim.tanks[i + 1].pos = Vector2(300 + i * 250, 200)
	sim._boss_rest = 99.0
	return sim


func _run(sim: Sim, seconds: float, until := func(): return false) -> void:
	var left := seconds
	while left > 0.0 and not until.call():
		sim.step(DT)
		left -= DT


func _mark(sim: Sim, kind: Sim.Team, on: Sim.Tank, time := 0.05) -> void:
	sim.hunt = {"kind": kind, "on": on, "pos": on.pos, "t": time, "all": time, "locked": false, "under": 0, "fooled": false}


func _happened(sim: Sim, what: int) -> bool:
	return sim.events.any(func(e): return e[1] == Sim.Ev.HUNT and e[5] == what)


func _wrapped(cards: Array) -> Sim:
	var sim := _fight(cards)
	_mark(sim, Sim.Team.PARCEL, sim.tanks[1])
	_run(sim, 0.1)
	return sim


func _crate(cards: Array, under: int) -> Sim:
	var sim := _fight(cards)
	for i in under:
		sim.tanks[i + 1].pos = Vector2(500 + i * 60, 360)
	_mark(sim, Sim.Team.CRATE, sim.tanks[1])
	if under == 0:
		sim.hunt.locked = true
		sim.hunt.pos = Vector2(700, 500)
	sim.hunt.t = 0.02
	_run(sim, 0.1)
	return sim


func _init() -> void:
	seed(4)
	_parcels()
	_crates()
	_jobs()
	_order()
	_bots_help()
	quit(mini(bad, 1))


func _parcels() -> void:
	var sim := _wrapped([[], []])
	var p := sim.tanks[1]
	var friend := sim.tanks[2]
	check("a parcel closes around the hunter it is after", p.parcel > 0.0 and friend.parcel <= 0.0)
	var at := p.pos
	p.move = Vector2.RIGHT
	p.fire = true
	p.wards += 1
	_run(sim, 0.5)
	check("no driving, casting or warding in there", p.pos.distance_to(at) < 2.0 and p.casts == 0 and p.ward <= 0.0)
	var s := sim.snapshot()
	var got := Codec.unpack_snapshot(Codec.pack_snapshot(s))
	check("guests see it", got.tanks[1].parcel and not got.tanks[2].parcel and got.tanks[1].held)
	friend.pos = p.pos + Vector2(48, 0)
	_run(sim, 0.05)
	check("a friend's touch opens it", p.parcel <= 0.0 and p.alive and p.hp == p.s.hp and _happened(sim, 2) and friend.tally.rescues == 1)
	p.fire = false
	_run(sim, 0.3)
	check("and it drives on", p.pos.distance_to(at) > 5.0)

	sim = _wrapped([[], []])
	p = sim.tanks[1]
	friend = sim.tanks[2]
	friend.want_aim = friend.pos.angle_to_point(p.pos)
	friend.shots += 1
	_run(sim, 1.5, func(): return p.parcel <= 0.0)
	check("a friend's bolt opens it without hurting", _happened(sim, 2) and p.hp == p.s.hp)

	sim = _wrapped([[], []])
	p = sim.tanks[1]
	_run(sim, 6.0, func(): return p.parcel <= 0.0)
	check("left alone it bursts, and hurts", _happened(sim, 3) and p.hp < p.s.hp and p.alive)
	var slow := sim.clock
	sim = _wrapped([[], []])
	p = sim.tanks[1]
	while p.parcel > 0.0:
		if roundi(sim.clock * 60.0) % 12 == 0:
			p.hops += 1
		sim.step(DT)
	check("tapping gets out sooner", sim.clock < slow - 1.0)

	sim = _fight([[], []])
	sim.tanks[1].ward = 1.0
	_mark(sim, Sim.Team.PARCEL, sim.tanks[1])
	_run(sim, 0.1)
	check("a ward keeps it off", sim.tanks[1].parcel <= 0.0)
	sim = _fight([[], []])
	sim.tanks[1].move = Vector2.RIGHT
	_run(sim, 0.4)
	_mark(sim, Sim.Team.PARCEL, sim.tanks[1], 1.7)
	_run(sim, 1.2)
	check("it lands ahead of a tank that drives straight on", sim.hunt.locked and sim.hunt.pos.x > sim.tanks[1].pos.x)
	sim.tanks[1].move = Vector2.LEFT
	_run(sim, 1.0)
	check("which gets away by turning around", sim.tanks[1].parcel <= 0.0 and sim.hunt.is_empty())


func _crates() -> void:
	var sim := _crate([[], [], []], 2)
	var boss := sim.tanks[0]
	check("two under a crate throw it back", _happened(sim, 4) and boss.hp < boss.s.hp and sim.tanks[1].hp == sim.tanks[1].s.hp)
	sim = _crate([[], [], []], 1)
	check("one alone is hurt, and nobody else", _happened(sim, 5) and sim.tanks[1].hp < sim.tanks[1].s.hp and sim.tanks[3].hp == sim.tanks[3].s.hp and sim.tanks[0].hp == sim.tanks[0].s.hp)
	sim = _crate([[], [], []], 0)
	check("with nobody there everyone feels it", _happened(sim, 5) and sim.tanks.slice(1).all(func(p): return p.hp < p.s.hp))
	sim = _fight([[], []])
	sim.tanks[0].hp = 3.0
	sim.tanks[2].pos = sim.tanks[1].pos + Vector2(60, 0)
	_mark(sim, Sim.Team.CRATE, sim.tanks[1])
	_run(sim, 0.1)
	check("a crate never lands the final hit", sim.tanks[0].alive and sim.ph == Sim.Ph.FIGHT)
	_mark(sim, Sim.Team.CRATE, sim.tanks[2], 2.0)
	sim.step(DT)
	var got := Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot()))
	check("guests see the mark", got.hunt.size() == 7 and got.hunt[0] == Sim.Team.CRATE and got.hunt[1] == sim.tanks[2].c and got.hunt[3] == 2 and absf(got.hunt[6] - 1.0) < 0.05)
	sim.hunt = {}
	check("and when it is gone", Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot())).hunt.is_empty())


func _jobs() -> void:
	check("a bulldozer catches a crate alone", _happened(_crate([["dozer"], []], 1), 4))
	var sim := _fight([["show"], []])
	_run(sim, 0.1)
	var p := sim.tanks[1]
	if p.doubles:
		p.doubles[0].pos = p.pos + Vector2(50, 0)
	_mark(sim, Sim.Team.CRATE, p)
	_run(sim, 0.1)
	check("so does a magic show with its double", _happened(sim, 4))
	sim = _wrapped([[], ["shed"]])
	sim.flowers.append({"pos": sim.tanks[1].pos + Vector2(100, 0), "o": sim.tanks[2], "up": true, "t": 0.0})
	_run(sim, 1.0)
	check("a flower cuts a parcel open", _happened(sim, 2) and sim.tanks[2].tally.rescues == 1)
	var times := []
	for id in ["plate", "hearse"]:
		sim = _fight([[], [id], []])
		sim._hurt(sim.tanks[1], 9999.0, sim.tanks[0])
		sim.tanks[2].pos = sim.tanks[1].pos + Vector2(40, 0)
		var from := sim.clock
		_run(sim, 5.0, func(): return sim.tanks[1].alive)
		times.append(sim.clock - from if sim.tanks[1].alive else INF)
	check("friends bring a fizzled hunter back, and a hearse is twice as fast", times[0] < 3.0 and absf(times[1] - times[0] / 2.0) < 0.1)
	sim = _fight([["truck"], []])
	sim.tanks[2].hp = 50.0
	sim.rink.paint(sim.tanks[2].pos, sim.map, 80.0)
	_run(sim, 1.0)
	check("a friend on an ice cream truck's ice mends", sim.tanks[2].hp > 52.0)
	sim = _fight([["van"], [], []])
	sim.tanks[1].streak = 5
	sim.tanks[2].cd = 2.0
	sim.tanks[3].cd = 2.0
	sim.tanks[3].pos = Vector2(300, 690)
	_run(sim, 0.5)
	check("a van in the groove hurries its friends' wands", sim.tanks[2].cd < sim.tanks[3].cd - 0.1)
	for id in ["castle", "dozer"]:
		sim = _fight([[id], []])
		var giant := sim.tanks[0]
		giant.pos = Vector2(700, 360)
		sim.tanks[1].pos = Vector2(600, 360)
		sim.tanks[2].pos = Vector2(550, 360)
		sim.tanks[1].h = 0.0
		sim.tanks[1].aim = 0.0
		sim.tanks[1].guard = id == "castle"
		sim._blast(giant, Bosses.BLAST, 46.0, 520.0)
		check("behind a %s nobody feels a blast" % id, sim.tanks[2].hp == sim.tanks[2].s.hp)


## The boss takes turns between its own attack and these, but only while two are left to help each other.
func _order() -> void:
	var sim := _fight([[], [], []])
	var kinds := []
	for i in 8:
		sim.hunt = {}
		kinds.append(sim.hunt.kind if sim._team_attack() else 0)
	check("every other attack takes teamwork, and they take turns", kinds.count(0) == 4 and kinds.count(1) == 2 and kinds.count(2) == 2)
	sim.tanks[1].alive = false
	sim.tanks[2].alive = false
	check("not against a hunter who is alone", range(4).all(func(_i): return not sim._team_attack()))
	var run := QuestSim.new(5)
	run.begin("Rosie")
	check("and never in the adventure", range(4).all(func(_i): return not run._team_attack()))


## Bots do both on purpose. Several tries, because they also dodge and miss.
func _bots_help() -> void:
	var opened := 0
	var afar := 0
	var thrown := 0
	for i in 12:
		var sim := _fight([[], [], []])
		for p in sim.tanks.slice(2):
			p.bot = true
		_mark(sim, Sim.Team.PARCEL, sim.tanks[1])
		_run(sim, 0.1)
		sim.tanks[2].pos = sim.tanks[1].pos + Vector2(560, 60)
		sim.tanks[3].pos = sim.tanks[1].pos + Vector2(120, 380)
		_run(sim, 6.0, func(): return sim.tanks[1].parcel <= 0.0)
		if _happened(sim, 2):
			opened += 1
			afar += int(sim.tanks.slice(2).all(func(p): return p.pos.distance_to(sim.tanks[1].pos) > 100.0))
		sim = _fight([[], [], []])
		for p in sim.tanks.slice(2):
			p.bot = true
		_mark(sim, Sim.Team.CRATE, sim.tanks[1], 3.7)
		_run(sim, 4.0, func(): return sim.hunt.is_empty())
		thrown += int(_happened(sim, 4))
	check("bots free a friend from a parcel (%d of 12)" % opened, opened >= 11)
	check("often with a bolt before they get there (%d)" % afar, afar >= 4)
	check("and come to catch a crate (%d of 12)" % thrown, thrown >= 10)
