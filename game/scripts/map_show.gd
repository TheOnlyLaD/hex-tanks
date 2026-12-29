class_name MapShow
extends ClassShow
## The weight of the map: trains that shake the floor, doors that slam, walls that come down in dust, kegs and cannons. The pieces
## themselves are in arenas/. Whatever happens near nobody stays small: only what my own tank feels moves the camera much.

const NEAR := 9.0            ## Metres from my tank at which a door or a train can still be felt.
const DUST := Color("e8dcc0")
const RUSH := 0.09           ## Seconds between the puffs along a train.

var map := 0
var _broken := -1            # what was broken or down a frame ago
var _shut := {}              # timed doors and trapdoors -> whether they were shut a frame ago
var _coming := {}            # trains -> whether they were in the arena a frame ago
var _rush := 0.0
var _mine := Vector3.INF     # my own tank


func clear() -> void:
	super()
	_broken = -1
	_shut.clear()
	_coming.clear()


## Every frame. `clock` is the time the arena is drawn at, in seconds, `at` where my tank is, if anywhere.
func follow(which: int, broken: int, clock: float, at: Vector2, dt: float) -> void:
	pose(dt)
	_mine = Shapes.at(at.x, at.y) if at.x >= 0.0 else Vector3.INF
	if which != map:
		map = which
		clear()
	var solids: Array = Maps.LIST[map].solids
	if _broken >= 0 and broken != _broken:
		for i in solids.size():
			var e: Variant = solids[i]
			if not e is Dictionary or not (broken ^ _broken) >> i & 1:
				continue
			var gone := bool(broken >> i & 1)
			if e.has("sheet"):
				if gone:
					_drop_floor(e.box)
			elif e.has("keg"):
				if not gone:  # a new one
					spells.puffs(Shapes.at(e.at.x, e.at.y, 0.3), 4, 0.6, 5.0, 0.35)
			elif e.has("door") or e.has("goes") or e.has("comes"):
				_door(e.box, not gone)
	_broken = broken
	_rush -= dt
	var puff := _rush <= 0.0
	if puff:
		_rush = RUSH / maxf(0.3, SpellsView.detail)
	for i in solids.size():
		var e: Variant = solids[i]
		if e is Dictionary and e.has("gate"):
			_timed(i, e, clock, e.box)
		elif e is Dictionary and e.has("ride"):
			_train(i, e, clock, puff)
	var traps := Maps.traps(map)
	for i in traps.size():
		_timed(100 + i, traps[i], clock, traps[i].box)


func happen(e: Array, tanks: Dictionary, me: int) -> void:
	var slot: int = e[4]
	var at := Shapes.at(e[2], e[3], SpellsView.BOLT_HEIGHT)
	var low := Vector3(at.x, 0.3, at.z)
	match e[1]:
		Sim.Ev.TRAIN:
			var view: TankView = tanks.get(slot)
			var way := _rail(Vector2(e[2], e[3]))
			var k := maxf(0.6, _room(1.8, slot == me))
			spells._pop(at + Vector3(0, -0.6, -0.6), spells._glare(3.6 * k), Color("ffe36a"), 0.2, 9, 0.4)
			spells.sweep(low, way, 4.6 * k, Color("fffdf6"))
			spells._spray(low, way, roundi(12 * k), DUST, 19.0, 0.6, 0.7)
			spells.puffs(low, roundi(8 * k), 1.0, 13.0, 0.5)
			if view:
				view.rock(way, 1.0)
				_slides.append({"view": view, "t": SLIDE})
			_feel(0.7, slot == me, way * 0.8)
		Sim.Ev.FALL:
			var k := maxf(0.6, _room(1.0, slot == me))
			spells.puffs(low, roundi(7 * k), 1.0, 9.0, 0.5)
			spells.sparks(low, roundi(8 * k), Color("7a5236"), 9.0, 0.45, 0.6)
			_feel(0.35, slot == me, Vector3.DOWN * 0.9)
		Sim.Ev.WALL:
			_wall(slot, at, e[5] == 1)
		Sim.Ev.BELL:
			var k := maxf(0.6, _room(1.0, false))
			for i in 2:
				spells._show(Shapes.ring(0.95, 1.0), Vector3(at.x, 0.4 + i * 0.5, at.z), Color("ffd23f"), 1.4, (3.4 + i * 1.8) * k, 0.4 + i * 0.12, 0.8, 1.4)
			spells.sparks(at + Vector3(0, 0.8, 0), roundi(9 * k), Color("ffd23f"), 10.0, 0.35, 0.5)
		Sim.Ev.BUMP:
			if e[5] == 1:
				if _room(0.15, false) > 0.0:
					spells._pop(at, 0.9, Color("ffe36a"), 0.12, 7)
				return
			var post := _bumper(Vector2(e[2], e[3]))
			var way := _flat(at - post) if post != Vector3.INF else Vector3.ZERO
			var k := _room(0.8, slot == me)
			if k > 0.0:
				spells._pop(at - way * 0.9 + Vector3(0, -0.5, -0.4), 2.2 * k, Color("ffe36a"), 0.16, 9, 0.45)
				spells.ring(low, 2.8 * k, SpellsView.DUST, 0.25)
				spells._spray(low, way, roundi(6 * k), DUST, 12.0, 0.45, 0.45)
			if tanks.get(slot):
				tanks[slot].rock(way, 0.7)
			_feel(0.22, slot == me, way * 0.45)
		Sim.Ev.TUBE:
			if _room(0.4 if e[5] == 0 else 0.1, slot == me and e[5] == 0) > 0.0:
				spells.puffs(at, 4 if e[5] == 0 else 1, 0.7, 8.0, 0.35)
			if e[5] == 0:
				_bounce(tanks.get(slot), 0.8)
				_feel(0.12, slot == me)
		Sim.Ev.SPRING:
			_bounce(tanks.get(slot), 1.0)
			if _room(0.7, slot == me) > 0.0:
				spells.ring(low, 3.0, SpellsView.DUST, 0.28)
				spells.column(low, DUST, 5.0)
			_feel(0.2, slot == me, Vector3.DOWN * 0.5)
		Sim.Ev.QUAKE:
			for c in tanks:
				if tanks[c].visible:
					tanks[c].land()
					spells.puffs(Vector3(tanks[c].position.x, 0.3, tanks[c].position.z), 5, 0.9, 9.0, 0.5)
			camera.punch(1.2)
			camera.kick(Vector3.DOWN, 0.7)
		Sim.Ev.KEG:
			_keg(at)
		Sim.Ev.GUN:
			_gun(at, slot, e[5] == me)
		Sim.Ev.BOUNTY:  # not a piece of the map, but the gold has to come from somewhere
			var from: TankView = tanks.get(e[5])
			if from and from != tanks.get(slot):
				spells.stream(from.position + Vector3(0, 1.2, 0), at, Color("ffd23f"))
			spells.ring(low, 4.4, Color("ffd23f"), 0.5)
			spells.sparks(at, 20, Color("ffd23f"), 13.0, 0.45, 0.9)
			_bounce(tanks.get(slot), 1.0)
			_feel(0.25, slot == me)
		Sim.Ev.CRACK:
			if e[5] == 2:  # a keg fizzes, and blows up in a moment
				spells.sparks(at, 8, Color("ffd23f"), 7.0, 0.3, 0.3)
			elif e[5] < 2 and slot < Maps.LIST[map].solids.size():  # 3 is a quake, and shows by itself
				_edges(Maps.spec(map, slot).box, 2, 0.5, 3.5)
				_near(at, 0.12)


## Chunks and dust out of the whole length of it.
func _wall(i: int, at: Vector3, pushed: bool) -> void:
	var size := Vector2(1.2, 1.2)
	if i < Maps.LIST[map].solids.size():
		var e := Maps.spec(map, i)
		if e.has("box"):
			size = e.box.size * Shapes.U
	var k := maxf(0.6, _room(1.4, false))
	var long := maxf(size.x, size.y)
	var along := Vector3.RIGHT if size.x >= size.y else Vector3.BACK
	var n := clampi(roundi(long / 1.6), 2, 5)
	for j in n:
		var spot := Vector3(at.x, 0.5, at.z) + along * long * ((j + 0.5) / n - 0.5)
		spells.puffs(spot, roundi(4 * k), 1.0, 9.0, 0.55)
	spells._shards(at, Vector3.ZERO, roundi(5 * k), [[Shapes.box(Vector3(0.7, 0.55, 0.5), 0.08), Color("d6a570")], [Shapes.box(Vector3(0.45, 0.4, 0.6), 0.08), Color("b98650")]], 11.0, 0.8)
	spells._pop(at + Vector3(0, -0.7, -0.6), spells._glare(2.6 * k), Color("fffdf6"), 0.16, 9, 0.5)
	_near(at, 0.3 if pushed else 0.2)


## A splash of potion as far as it really reaches. The ring is thin, and the splash itself low, so the tanks in it stay visible.
func _keg(at: Vector3) -> void:
	var k := maxf(0.6, _room(1.6, false))
	var reach := Maps.KEG_REACH * Shapes.U
	var wet: Color = Style.colour("potion")
	var low := Vector3(at.x, 0.3, at.z)
	spells._show(Shapes.ring(0.93, 1.0), low, wet, reach * 0.4, reach, 0.45, 0.95, 1.6)
	spells._pop(at + Vector3(0, -0.7, -0.6), spells._glare(reach * 0.8 * k), wet, 0.26, 10, 0.55)
	spells._pop(at + Vector3(0, 0.1, 0.2), spells._glare(2.1 * k), Color("fffdf6"), 0.14, 9, 0.45)
	spells._spikes(at, 9, reach * 0.3, 2.3 * k, [wet, wet.lightened(0.35)], 0.55, 0.34)  # a crown, like a drop makes
	spells.sparks(at, roundi(22 * k), wet, 18.0, 0.7, 0.9)
	spells._shards(at, Vector3.ZERO, roundi(5 * k), [[Shapes.box(Vector3(1.0, 0.14, 0.32), 0.04), Color("a8713f")]], 14.0, 0.9)  # its staves
	spells.flash(at, wet, 6.0, 18.0)
	_near(at, 0.6)


## A toy cannon goes off: `at` is its muzzle.
func _gun(at: Vector3, i: int, mine: bool) -> void:
	var way := Vector3.ZERO
	if i < Maps.LIST[map].solids.size():
		var aims: Vector2 = Maps.spec(map, i).get("gun", Vector2.ZERO)
		way = Vector3(aims.x, 0, aims.y)
	var k := maxf(0.6, _room(1.2, mine))
	spells._pop(at + way * 0.8, spells._glare(2.4 * k), Color("ffa62c"), 0.16, 9, 0.35)
	spells.sweep(at + way * 0.6, way, 3.6 * k, Color("fffdf6"))
	spells._spray(at, way, roundi(9 * k), Color("ffb52e"), 17.0, 0.4, 0.4)
	for j in 6:
		spells._smoke.append({"pos": at, "vel": way * (5.0 + j * 3.5) + Vector3(randf_range(-2, 2), randf_range(0.5, 3.0), randf_range(-2, 2)), "r": 1.1 - j * 0.09, "turn": randf() * TAU, "colour": DUST, "t": 0.0, "life": 0.55})
	spells.flash(at, Color("ffa62c"), 5.0, 14.0)
	_near(at, 0.4)


## A door has gone down, or come up again.
func _door(box: Rect2, up: bool) -> void:
	var mid := Shapes.at(box.get_center().x, box.get_center().y, 0.3)
	var half := box.size * Shapes.U / 2.0
	var along := Vector3(half.x, 0, 0) if half.x >= half.y else Vector3(0, 0, half.y)
	for j in [-0.7, 0.0, 0.7]:
		spells.puffs(mid + along * j, 3 if up else 2, 0.75 if up else 0.55, 7.0 if up else 4.0, 0.4)
	if up:
		spells.sparks(mid + Vector3(0, 0.8, 0), 6, DUST, 9.0, 0.4, 0.4)
		_near(mid, 0.18)


## A piece of the floor falls out for good.
func _drop_floor(box: Rect2) -> void:
	_edges(box, 3, 0.95, 7.0)
	var mid := box.get_center()
	spells._shards(Shapes.at(mid.x, mid.y, 0.4), Vector3.ZERO, 4, [[Shapes.box(Vector3(0.8, 0.12, 0.6), 0.03), DUST]], 7.0, 0.7)
	_near(Shapes.at(mid.x, mid.y), 0.4)


## Dust from the rim of a piece of floor, `n` puffs at each spot.
func _edges(box: Rect2, n: int, size: float, speed: float) -> void:
	var step := 95.0
	for side in 4:
		var a: Vector2 = [box.position, box.position + Vector2(box.size.x, 0), box.end, box.position + Vector2(0, box.size.y)][side]
		var b: Vector2 = [box.position + Vector2(box.size.x, 0), box.end, box.position + Vector2(0, box.size.y), box.position][side]
		for i in maxi(1, roundi(a.distance_to(b) / step)):
			var at := a.lerp(b, (i + 0.5) * step / maxf(step, a.distance_to(b)))
			if Rect2(0, 0, Sim.W, Sim.H).grow(-4.0).has_point(at):  # not along the wall of the arena
				spells.puffs(Shapes.at(at.x, at.y, 0.3), n, size, speed, 0.45)


## Doors and trapdoors that go by the clock.
func _timed(i: int, e: Dictionary, clock: float, box: Rect2) -> void:
	var shut := not Maps.is_open(e, clock)
	if _shut.has(i) and _shut[i] != shut:
		_door(box, shut)
	_shut[i] = shut


## Dust along the front of a train, and a thump when it comes in.
func _train(i: int, e: Dictionary, clock: float, puff: bool) -> void:
	var way: Vector2 = e.ride.normalized()
	var box: Rect2 = e.box
	box.position += e.ride * Maps.part_of(e, clock)
	var front := box.get_center() + way * absf(box.size.dot(way.abs())) / 2.0
	var here := Rect2(0, 0, Sim.W, Sim.H).has_point(front)
	if here and not _coming.get(i, true):
		_near(Shapes.at(clampf(front.x, 0, Sim.W), clampf(front.y, 0, Sim.H)), 0.25)
	_coming[i] = here
	if not here or not puff:
		return
	var side := way.orthogonal() * absf(box.size.dot(way.orthogonal().abs())) / 2.0
	for s: float in [-1.0, 1.0]:
		var at: Vector2 = front + side * s
		var out: Vector2 = way.orthogonal() * s * 4.0 - way * 3.0
		spells._smoke.append({"pos": Shapes.at(at.x, at.y, 0.3), "vel": Vector3(out.x, 0.6, out.y), "r": randf_range(0.45, 0.75), "turn": randf() * TAU, "colour": DUST, "t": 0.0, "life": 0.4})


## Which way the train goes that is closest to a spot.
func _rail(at: Vector2) -> Vector3:
	var best := INF
	var way := Vector3.ZERO
	for e in Maps.LIST[map].solids:
		if e is Dictionary and e.has("ride"):
			var off: float = absf((at - e.box.get_center()).dot(e.ride.normalized().orthogonal()))
			if off < best:
				best = off
				way = Vector3(e.ride.x, 0, e.ride.y).normalized()
	return way


func _bumper(at: Vector2) -> Vector3:
	var best := 90.0
	var out := Vector3.INF
	for e in Maps.LIST[map].solids:
		if e is Dictionary and e.has("bumper") and e.at.distance_to(at) - e.bumper < best:
			best = e.at.distance_to(at) - e.bumper
			out = Shapes.at(e.at.x, e.at.y, SpellsView.BOLT_HEIGHT)
	return out


## Shakes less the farther away it is from me.
func _near(at: Vector3, amount: float) -> void:
	var far := Vector2(at.x - _mine.x, at.z - _mine.z).length() if _mine != Vector3.INF else NEAR
	camera.shake(amount * lerpf(1.0, 0.35, clampf(far / NEAR, 0.0, 1.0)))
