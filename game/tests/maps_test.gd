extends SceneTree
## Checks every map: fair and clear starting spots, pieces that behave, and the same positions on every computer.
## godot --headless -s tests/maps_test.gd
## With "-- 12 1/3" bots play 12 rounds on each map of the second third of the maps, so that three copies can share the work.

var bad := 0


func _ok(what: String, good: bool, extra: Variant = "") -> void:
	if not good:
		bad += 1
		print("FAIL ", what, " ", extra)


func _init() -> void:
	for m in Maps.LIST.size():
		var name: String = Maps.LIST[m].name
		_ok(name + " has at most 16 solids", Maps.LIST[m].solids.size() <= Maps.MAX_SOLIDS)
		_ok(name + " has pairs of tubes", Maps.tubes(m).size() % 2 == 0)
		var solo := Maps.LIST[m].has("solo")
		var spots: Array = Maps.seats(m)
		if solo and Maps.LIST[m].solo == "boss":  # room for a big one
			for i in 300:
				_ok(name + " has room for the boss", not Maps.solids(m, 0, i * 0.1).any(func(w): return w.touches(spots[1], 58.0)), i)
		for v in ([] if solo else Maps.trio(m)):
			spots += [v, Maps.over(m, v)]
		for at: Vector2 in spots:
			_ok(name + " spot is on the floor", not Maps.over_gap(m, at, 24.0), at)
			_ok(name + " spot isn't on a patch or a tube", Maps.patch_at(m, at).get("kind", "turn") == "turn" and Maps.way_out(m, at).is_empty(), at)
			for i in 300:  # at any time: a huge tank must fit. A door that is still in the floor is no trouble, it pushes aside
				if Maps.solids(m, Maps.doors_down(m), i * 0.1).any(func(w): return w.touches(at, 34.0)):
					_ok(name + " spot is clear", false, [at, i])
					break
		# Every part of the floor can be reached by a normal tank, driving or hopping.
		var seen := {}
		var open: int = Maps.plan(m).filter(func(i): return Maps.spec(m, i).has("goes")).reduce(func(b, i): return b | 1 << i, Maps.doors_down(m))
		var todo := [Vector2i((spots[0] / 20.0).floor())]
		while todo:
			var c: Vector2i = todo.pop_back()
			var at := (Vector2(c) + Vector2(0.5, 0.5)) * 20.0
			if seen.has(c) or at.x < 20 or at.y < 20 or at.x > Sim.W - 20 or at.y > Sim.H - 20 or Maps.over_gap(m, at, 12.0):
				continue
			if Maps.solids(m, open, 0.0).any(func(w): return not w.moves and w.touches(at, 20.0)):
				continue
			seen[c] = true
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				todo.append(c + d)
				if Maps.islands(m):
					todo.append(c + d * 9)  # a hop
		for at: Vector2 in spots:
			_ok(name + " can be driven to", seen.has(Vector2i((at / 20.0).floor())), at)
		if solo:
			continue
		# Half a turn changes nothing, except for paper boxes and whatever moves.
		var half := Vector2(Sim.W, Sim.H)
		for x in range(0, 1280, 40):
			for y in range(0, 720, 40):
				var at := Vector2(x + 7, y + 7)
				var one := Maps.solids(m, 0, 0.0).any(func(w): return not w.moves and not w.gate and w.touches(at, 1.0))
				var back := Vector2(at.x, half.y - at.y) if Maps.LIST[m].has("lopsided") else half - at
				var two := Maps.solids(m, 0, 0.0).any(func(w): return not w.moves and not w.gate and w.touches(back, 1.0))
				_ok(name + " is the same after half a turn", one == two and Maps.over_gap(m, at) == Maps.over_gap(m, back), at)
		# Where a prize can lie.
		for at: Vector2 in Maps.goals(m):
			_ok(name + " goal is on the floor", not Maps.over_gap(m, at, 45.0) and seen.has(Vector2i((at / 20.0).floor())), at)
			for i in 200:
				if Maps.solids(m, 0, i * 0.1).any(func(w): return w.touches(at, 48.0)):
					_ok(name + " goal is clear", false, [at, i])
					break
		# Sliding boxes never crush: a tank fits between them and the edge or the next wall.
		for i in 300:
			var all := Maps.solids(m, 0, i * 0.1)
			for w in all:
				if w.moves and not w.is_round and not w.train:
					for side: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
						var room := Rect2(w.rect.get_center() + side * (w.rect.size / 2.0 + Vector2(21, 21)), Vector2.ZERO).grow(20.0)
						if absf(side.dot(w.drift)) < 1.0:
							continue
						_ok(name + " leaves room", Rect2(0, 0, Sim.W, Sim.H).encloses(room) and not all.any(func(q): return q != w and q.touches(room.get_center(), 20.0)), [i, side])
	_crowds()
	_litter()
	_landings()
	_pieces()
	_fairness()
	print("maps %d, problems %d" % [Maps.LIST.size(), bad])
	quit(1 if bad else 0)


func _map(name: String) -> int:
	for m in Maps.LIST.size():
		if Maps.LIST[m].name == name:
			return m
	return -1


func _game(name: String, at: Vector2, many := 2) -> Sim:
	var s := Sim.new()
	s.custom.starters = 0
	s.add("a", "A")
	s.add("b", "B")
	for i in many - 2:
		s.add("more%d" % i, "C")
	s.start_match()
	s.rules = []
	s.map = _map(name)
	s.ph = Sim.Ph.FIGHT
	s.broken = 0
	s.tanks[0].pos = at
	s.tanks[0].safe = at
	s.tanks[1].pos = Maps.corners(s.map)[1]
	return s


func _run(s: Sim, seconds: float) -> void:
	for i in int(seconds * 60):
		s.step(1.0 / 60.0)


## Maps made for many come up early, once each, and none is lost from the bag.
func _crowds() -> void:
	for n in [2, 3, 4]:
		for teams in ([false, true] if n == 4 else [false]):
			var s := Sim.new()
			for i in n:
				s.add("bot%d" % i, "B", true)
			if teams:
				s.set_mode(1)
			s.start_match()
			var made := Maps.crowd(n, teams)
			_ok("maps for %d, teams %s" % [n, teams], made.size() == (0 if n == 2 else (4 if teams else 3)), made)
			made = made.filter(func(m): return not Maps.spare(m))
			var turn := Custom.maps(Custom.normal(), n)
			_ok("enough maps in turn for %d" % n, turn.size() >= 16 and not turn.any(Maps.spare), turn.size())
			for k in 40:
				s.gentle = false
				s.map_bag = []
				var came := []
				for i in turn.size() - 1:
					came.append(s._next_map())
				_ok("no map twice", came.all(func(m): return came.count(m) == 1), came)
				if n > 2:
					_ok("two early", came.slice(0, 5).filter(func(m): return made.has(m)).size() >= mini(2, made.size()) - int(made.has(s.map)), [n, teams, came.slice(0, 5)])


func _pieces() -> void:
	var s := _game("Two Bridges", Vector2(520, 360))
	s.tanks[0].move = Vector2.RIGHT
	_run(s, 0.6)
	_ok("driving into a gap hurts", s.tanks[0].hp < 120.0 and s.tanks[0].pos.x < 575.0, [s.tanks[0].hp, s.tanks[0].pos])
	s = _game("Two Bridges", Vector2(530, 360))
	s.tanks[0].hop_cd = 0.0
	s.tanks[0].move = Vector2.RIGHT
	s.tanks[0].hops += 1
	_run(s, 0.5)
	_ok("a hop crosses it", s.tanks[0].hp == 120.0 and s.tanks[0].pos.x > 705.0, s.tanks[0].pos)
	s = _game("Two Bridges", Vector2(530, 360))
	s.tanks[0].hp = 20.0
	s._hurt(s.tanks[0], 1.0, s.tanks[1])
	s.tanks[0].vel = Vector2(900, 0)
	_run(s, 0.5)
	_ok("a shove into a gap counts", not s.tanks[0].alive and s.tanks[1].tally.kills == 1.0, s.tanks[0].hp)
	s = _game("Two Bridges", Vector2(530, 360))
	s.tanks[0].want_aim = 0.0
	s.tanks[0].shots += 1
	_run(s, 0.8)  # the first shot waits 0.3 s
	_ok("bolts fly over gaps", s.bolts.any(func(b): return b.pos.x > 720.0))
	s = _game("The Factory", Vector2(345, 500))
	_run(s, 1.0)
	_ok("a belt carries you", s.tanks[0].pos.y < 380.0, s.tanks[0].pos)
	s = _game("Pinball", Vector2(560, 190))
	s.tanks[0].move = Vector2.RIGHT
	_run(s, 0.25)
	_ok("a bumper throws you back", s.tanks[0].vel.x < 0.0 or s.tanks[0].pos.x < 575.0, [s.tanks[0].pos, s.tanks[0].vel])
	s = _game("Mail Tubes", Vector2(130, 360))
	s.tanks[0].move = Vector2.LEFT
	_run(s, 0.35)
	_ok("a tube leads across", s.tanks[0].pos.x > 1000.0, s.tanks[0].pos)
	s = _game("Mail Tubes", Vector2(200, 360))
	s.tanks[0].want_aim = PI
	s.tanks[0].shots += 1
	_run(s, 0.5)
	_ok("bolts go through tubes", s.bolts.any(func(b): return b.pos.x > 900.0), s.bolts.map(func(b): return b.pos))
	s = _game("Paper Town", Vector2(200, 200))
	s.tanks[0].want_aim = 0.0
	for i in 2:
		s.tanks[0].cd = 0.0
		s.tanks[0].shots += 1
		_run(s, 0.3)
	_ok("paper breaks", s.broken == 1, s.broken)
	s = _game("Crossroads", Vector2(640, 440))
	s.broken = Maps.doors_down(s.map)
	var up := s.broken
	s.tanks[0].want_aim = -PI / 2.0
	s.tanks[0].shots += 1
	for i in 60:
		if s.rising.is_empty():
			_run(s, 0.017)
	_ok("a bell warns before its doors move", s.broken == up and s.rising.size() == 4, [up, s.broken, s.rising])
	_run(s, 0.35)
	_ok("a bell swaps the doors", s.broken == up ^ 0b11110 and s.rising.is_empty() and Maps.doors_down(s.map) == 0b00110, [up, s.broken])
	s = _game("Asteroid Belt", Vector2(640, 360))
	s.tanks[1].pos = Vector2(700, 300)
	s.tanks[0].want_aim = 0.0
	s.tanks[0].shots += 1
	_run(s, 0.8)
	_ok("a keg goes off, hurts and throws", s.fuses.is_empty() and s.broken != 0 and s.tanks[1].hp < s.tanks[1].s.hp - 15.0 and s.tanks[1].hop_vel.length() > 200.0 and s.map_harm > 15.0, [s.broken, s.tanks[1].hp, s.tanks[1].hop_vel, s.map_harm])
	s = _game("Two Garages", Vector2(160, 360))
	s.tanks[1].pos = Vector2(1000, 360)
	s.tanks[0].want_aim = PI
	s.tanks[0].shots += 1
	_run(s, 0.4)
	_ok("a bell lights a cannon", s.fuses.size() == 1, s.fuses)
	_run(s, 1.0)
	_ok("and its ball finds who stands there", s.tanks[1].hp < s.tanks[1].s.hp - 30.0 and s.map_harm > 30.0, [s.tanks[1].hp, s.map_harm])
	s = _game("Moonrise", Vector2(60, 200))
	s.clock = 0.0
	_run(s, 4.5)
	_ok("floor holds for a while", s.tanks[0].hp == s.tanks[0].s.hp and s.broken == 0, [s.tanks[0].hp, s.broken])
	_run(s, 1.0)
	_ok("then it drops out, once, and you climb out where there still is some", s.tanks[0].hp == s.tanks[0].s.hp - 25.0 and not s._over_gap(s.tanks[0].pos, 20.0), [s.tanks[0].hp, s.tanks[0].pos])
	s = _game("Sliding Doors", Vector2(560, 145))
	s.clock = 6.0
	_run(s, 1.3)
	_ok("a door opens by itself", s.broken == 3, s.broken)
	s = _game("Sliding Doors", Vector2(560, 145), 4)
	s._hurt(s.tanks[1], 9999.0, s.tanks[0])
	_run(s, 1.0)
	_ok("it rattles once someone is out", s.broken == 0 and s._rattled.size() == 2, [s.broken, s._rattled])
	_run(s, 0.5)
	_ok("and opens long before its time", s.broken == 3 and s.clock < 4.0, [s.broken, s.clock])
	var ends := []
	for step: float in [1.0 / 144.0, 1.0 / 60.0, 1.0 / 23.0]:
		var p := Sim.Tank.new()
		p.s = s.tanks[0].s
		p.pos = Vector2(300, 300)  # clear of the arena's edge
		p.move = Vector2.RIGHT
		Sim.start_hop(p)
		while p.air > 0.0:
			Sim.move_tank(p, step, [], [], 0)
		ends.append(p.pos.x)
	_ok("a hop is as long on every computer", absf(ends[0] - ends[1]) < 2.0 and absf(ends[2] - ends[1]) < 5.0, ends)
	var box := Maps.Solid.new()
	box.rect = Rect2(200, 200, 100, 60)
	_ok("out of a box by the nearest side", box.push(Vector2(230, 229), 20.0) == Vector2(0, -49) and box.push(Vector2(205, 230), 20.0) == Vector2(-25, 0))
	_ok("or by the side it chose, if that is about as near", box.push(Vector2(230, 229), 20.0, 4) == Vector2(0, 51) and box.push(Vector2(230, 229), 20.0, 2) == Vector2(0, -49))
	box.rect = Rect2(0, 300, 60, 100)
	_ok("never out through the arena's edge", box.push(Vector2(10, 350), 20.0) == Vector2(70, 0) and box.push(Vector2(10, 350), 20.0, 1) == Vector2(70, 0), box.push(Vector2(10, 350), 20.0))
	var told := {"k": 1, "move": Vector2.ZERO, "aim": 0.0, "fire": true, "hold": true, "up": false, "lean": 4, "shots": 0, "wards": 0, "hops": 1, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": 0, "name": "A"}
	var heard := Codec.unpack_controls(Codec.pack_controls(told))
	_ok("the chosen side reaches the host", heard.lean == 4 and heard.fire and heard.hold and not heard.up, heard)
	# The packets just after a hop get lost, and the next one to arrive already steers elsewhere: it still goes where it was meant to.
	for steer in [Vector2.UP, Vector2.ZERO]:
		var far := _game("The Cutting Mat", Vector2(300, 360))
		far.tanks[0].hop_cd = 0.0
		far.controls("a", Codec.unpack_controls(Codec.pack_controls(told.merged({"move": steer, "hop_way": Vector2.RIGHT, "lean": 0, "fire": false, "hold": false}, true))))
		_run(far, 0.3)
		_ok("a hop goes the way it was pressed", far.tanks[0].pos.x > 380.0 and absf(far.tanks[0].pos.y - 360.0) < 5.0 and far.tanks[0].hop_way == Vector2.INF, far.tanks[0].pos)
	var kick := Sim.new(3)
	kick.custom.starters = 0
	kick.add("a", "A")
	kick.add("b", "B")
	kick.start_match()
	kick.rules = [Cards.at("recoil")]
	kick.map = 10
	kick.ph = Sim.Ph.FIGHT
	kick.tanks[1].cd = 0.734
	kick.tanks[1].used_shots = 70001
	kick.tanks[1].safe = Vector2(321.25, 88.5)
	var arrived := Codec.unpack_snapshot(Codec.pack_snapshot(kick.snapshot()))
	_ok("a guest hears when its wand is ready, and where it climbs out of a hole", arrived.wands[1].slice(0, 2) == [734, 70001 & 0xffff] and arrived.safes[1] == [6425, 1770], [arrived.wands, arrived.safes])
	kick.rules = []
	kick.map = 0
	arrived = Codec.unpack_snapshot(Codec.pack_snapshot(kick.snapshot()))
	_ok("and nothing of that where it isn't needed", arrived.wands.is_empty() and arrived.safes.is_empty() and arrived.tanks.size() == 2)
	var post := Sim.live_walls(2, 0, 0.0)
	_ok("a hop against the edge leaves the box by the side the guest named", post[-2].push(Vector2(640, 17), 20, 1).x == -50.0, post[-2].push(Vector2(640, 17), 20, 1))
	_ok("a guest that lands just beside a box names that side, and on it the nearest", Sim.side_out(Vector2(609, 20), 20, post) == 1 and Sim.side_out(Vector2(611, 20), 20, post) == 1 and Sim.side_out(Vector2(640, 60), 20, post) == 4 and Sim.side_out(Vector2(640, 90), 20, post) == 0)
	s = _game("Conveyor Lanes", Vector2(300, 300))
	s.tanks[0].move = Vector2.DOWN
	Sim.start_hop(s.tanks[0])
	for i in 60:
		Sim.move_tank(s.tanks[0], 1.0 / 60.0, Sim.live_walls(s.map, 0), [], s.map)
	_ok("nobody hops over a tall wall", s.tanks[0].pos.y < 330.0, s.tanks[0].pos)
	# Whatever throws a tank, from anywhere, at any speed and any frame rate: not over it, and not into it.
	var walls := Sim.live_walls(s.map, 0).filter(func(w): return w.tall)
	var through := 0
	var inside := 0
	for i in 6000:
		var p := s.tanks[0]
		p.pos = Vector2(randf_range(30.0, 560.0), [67.0, 262.0, 458.0, 653.0].pick_random() + randf_range(-45.0, 45.0))
		var lane := int(p.pos.y / 180.0)
		p.vel = Vector2.ZERO
		p.move = Vector2.ZERO
		p.air = randf_range(0.2, 0.9)
		p.hop_vel = Vector2.from_angle(randf() * TAU) * randf_range(200.0, 1100.0)
		var step: float = [1.0 / 144.0, 1.0 / 60.0, 1.0 / 23.0].pick_random()
		while p.air > 0.0 and p.pos.x < 600.0:
			Sim.move_tank(p, step, Sim.live_walls(s.map, 0), [], s.map)
		if p.pos.x < 600.0:
			through += int(int(p.pos.y / 180.0) != lane)
			inside += int(walls.any(func(w): return w.touches(p.pos, p.s.r - 1.0)))
	_ok("nothing throws a tank over a tall wall or into it", through == 0 and inside == 0, [through, inside])
	s = _game("Clockwork", Vector2(740, 360))
	_run(s, 8.0)
	_ok("the arm pushes tanks", s.tanks[0].pos.distance_to(Vector2(740, 360)) > 40.0, s.tanks[0].pos)
	s = _game("Twin Ponds", Vector2(405, 360))
	s.tanks[0].move = Vector2.RIGHT
	_run(s, 0.6)
	_ok("glue is slow", s.tanks[0].pos.x < 480.0, s.tanks[0].pos)
	s = _game("Level Crossing", Vector2(640, 500))
	_run(s, 3.0)
	_ok("a train hurts and throws", s.tanks[0].hp == 90.0 and absf(s.tanks[0].pos.x - 640.0) > 50.0, [s.tanks[0].hp, s.tanks[0].pos])
	s = _game("Twin Planets", Vector2(430, 200))
	s.tanks[0].want_aim = 0.0
	s.tanks[0].shots += 1
	_run(s, 0.75)
	_ok("planets bend bolts", s.bolts.any(func(b): return b.pos.y > 215.0), s.bolts.map(func(b): return b.pos))
	s = _game("Trapdoor Hall", Vector2(395, 185))
	s.tanks[0].safe = Vector2(395, 40)
	s.t = 3.3  # shut
	_run(s, 1.0)
	_ok("a shut trapdoor holds", s.tanks[0].hp == 120.0, s.tanks[0].hp)
	_run(s, 3.4)
	_ok("an open one doesn't", s.tanks[0].hp == 95.0 and s.tanks[0].pos.y < 60.0, [s.tanks[0].hp, s.tanks[0].pos])
	s = _game("Slamming Doors", Vector2(300, 210))
	s.t = 0.5
	s.tanks[0].move = Vector2.RIGHT
	_run(s, 1.3)
	_ok("an open door lets you in", s.tanks[0].pos.x > 460.0, s.tanks[0].pos)
	s = _game("Slamming Doors", Vector2(300, 210))
	s.t = 4.5
	s.tanks[0].move = Vector2.RIGHT
	_run(s, 1.3)
	_ok("a shut one doesn't", s.tanks[0].pos.x < 380.0, s.tanks[0].pos)
	s = _game("Bouncy Castle", Vector2(640, 100))
	s.tanks[0].move = Vector2.DOWN
	_run(s, 0.9)
	_ok("a spring throws you over the wall", s.tanks[0].pos.y > 265.0 and s.tanks[0].pos.y < 460.0, s.tanks[0].pos)
	s = _game("Carousel", Vector2(640, 200))
	_run(s, 1.0)
	_ok("a spinning floor carries you", s.tanks[0].pos.distance_to(Vector2(640, 200)) > 60.0 and absf(s.tanks[0].pos.distance_to(Vector2(640, 360)) - 160.0) < 12.0, s.tanks[0].pos)
	s = _game("Wind Tunnel", Vector2(400, 60))
	s.tanks[0].want_aim = PI / 2.0
	s.tanks[0].shots += 1
	_run(s, 0.6)
	_ok("a fan bends bolts", s.bolts.any(func(b): return b.pos.x > 425.0), s.bolts.map(func(b): return b.pos))
	for m in Maps.LIST.size():  # on spring pads: the landing is on open floor
		for f in Maps.patches(m):
			if f.kind == "spring":
				for at: Vector2 in [f.box.position, f.box.end, f.box.get_center()]:
					var land: Vector2 = at + f.push * Sim.HOP_TIME
					_ok(Maps.LIST[m].name + " spring lands well", not Maps.over_gap(m, land, 14.0) and not Maps.solids(m, 0, 0.0).any(func(w): return not w.moves and w.touches(land, 20.0)), land)
	# The same clock gives the same place after a trip through a packet.
	for m in Maps.LIST.size():
		var a := Maps.solids(m, 0, 47.316)
		var b := Maps.solids(m, 0, roundi(47.316 * 1000.0) / 1000.0)
		for i in a.size():
			_ok("same place", a[i].middle().distance_to(b[i].middle()) < 0.01)


## Bots play every map: rounds end, and nothing goes wrong on the way.
## What lands on the floor stays within reach: no door or keg comes back on top of it, and that piece of floor doesn't drop out.
## Wherever a tank comes down, it isn't left inside something: blocks that touch must not push it into each other for ever.
func _landings() -> void:
	var p: Sim.Tank = Sim.new(5).add("a", "A")
	for m in Maps.LIST.size():
		var walls := Maps.solids(m, 0, 0.0)
		for x in range(20, 1261, 20):
			for y in range(20, 701, 20):
				p.pos = Vector2(x, y)
				if not walls.any(func(w): return w.touches(p.pos, 12.0)):
					continue
				p.vel = Vector2.ZERO
				p.air = 0.0
				for i in 30:  # bumpers take a moment
					Sim.move_tank(p, 1.0 / 60.0, walls, [], m)
				_ok(Maps.LIST[m].name + " lets go of a tank that lands on it", not walls.any(func(w): return w.touches(p.pos, 12.0)), Vector2(x, y))


func _litter() -> void:
	for m in Maps.LIST.size():
		var s := _game(Maps.LIST[m].name, Vector2(130, 130))
		s.broken = Maps.doors_down(m)
		for w in Maps.every_solid(m):
			if w.keg:
				s.broken |= 1 << w.i
		var later := Maps.every_solid(m).filter(func(w): return w.gate or w.keg)
		for i in 60:
			var at := s._clear_spot()
			if at != Vector2.INF and (Maps.over_gap(m, at, 0.0, -1.0, ~0) or later.any(func(w): return w.touches(at, 18.0))):
				_ok(Maps.LIST[m].name + " leaves things where they can be reached", false, at)
				break


func _fairness() -> void:
	var rounds := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args() else 12
	var ids := Cards.laws()
	var part := OS.get_cmdline_user_args()[1].split("/") if OS.get_cmdline_user_args().size() > 1 else PackedStringArray(["0", "1"])
	for m: int in Maps.fitting(4):
		if m % int(part[1]) != int(part[0]):
			continue
		var falls := 0
		var length := 0.0
		var kinds := {}
		var stuck := 0
		var worst := 0.0
		for g in rounds:
			var s := Sim.new()
			s.mode = [0, 0, 1, 3][g % 4]
			var n: int = 4 if s.mode == 1 else 2 + g % 3
			if s.mode == 3:
				n = 4
			if n == 3 and Maps.trio(m).is_empty():
				n = 4
			for i in n:
				s.add("bot%d" % i, "B", true)
			s.start_match()
			s.rules = [] if g % 2 == 0 else [ids[(g + m) % ids.size()], ids[(g * 7 + m) % ids.size()]]
			s.map_bag = [m]
			s.start_round()
			var last := 0
			while s.ph != Sim.Ph.OVER and s.clock < 90.0:
				var from := Time.get_ticks_usec()
				s.step(1.0 / 60.0)
				worst = maxf(worst, (Time.get_ticks_usec() - from) / 1000.0)
				for e in s.events:
					if e[0] > last:
						last = e[0]
						kinds[e[1]] = kinds.get(e[1], 0) + 1
						falls += int(e[1] == Sim.Ev.FALL)
				for p in s.tanks:
					if not p.pos.is_finite():
						_ok("finite", false)
			length += s.clock
			stuck += int(s.ph != Sim.Ph.OVER)
		_ok(Maps.LIST[m].name + " ends", stuck == 0, stuck)
		print("%-22s %4.1fs a round, falls %.1f, bumps %.1f, tubes %.1f, broken %.1f a round, slowest step %.1f ms" % [Maps.LIST[m].name, length / rounds, float(falls) / rounds, float(kinds.get(Sim.Ev.BUMP, 0)) / rounds, float(kinds.get(Sim.Ev.TUBE, 0)) / rounds, float(kinds.get(Sim.Ev.WALL, 0)) / rounds, worst])
