extends SceneTree
## Every way to go and every event of the map: nothing may be left behind, a crowd may not fill the screen, and the settings for
## shaking and flashes must be obeyed.
## Run: godot --headless --path . -s tests/knock_test.gd

const DT := 1.0 / 30.0
var bad := 0
var camera: CameraRig
var spells: SpellsView
var knocks: KnockShow
var pieces: MapShow
var tanks := {}


func _init() -> void:
	seed(4)
	camera = CameraRig.new()
	root.add_child(camera)
	spells = SpellsView.new()
	root.add_child(spells)
	knocks = KnockShow.new(camera, spells)
	pieces = MapShow.new(camera, spells)
	for c in 4:
		tanks[c] = TankView.new(c, [])
		root.add_child(tanks[c])
	await process_frame
	await process_frame
	_run(30)
	var nodes := spells.get_child_count()
	var seen := {}
	for why: int in Why.LIST:
		seen[Why.look(why)] = true
		_knock(why, 1, 0)
		_ok("cause %d can be seen" % why, spells._shows.size() > 3, spells._shows.size())
		knocks.finish(Vector3.UP, 1, tanks.values())
		_run(25)
	seen[Why.look(Why.with(Why.BOOM, "Snow Globe"))] = true
	_knock(Why.with(Why.BOOM, "Snow Globe"), 1, 0)
	_ok("all nine looks are used", seen.size() == Why.Look.size(), seen.keys())
	_knock(Why.GAP, 2, 0)
	knocks.happen([9, Sim.Ev.DIE, 400, 360, 2, 0, 1], tanks, 0)
	_ok("a cause that was lost isn't taken from an earlier knockout", knocks.why(2) == Why.BOLT, knocks.why(2))
	for map in Maps.LIST.size():
		_map(map)
	_run(120)
	await process_frame
	await process_frame
	spells.me = 0
	_ok("a single blast is drawn at full size", is_equal_approx(_blast(1), 3.0), "")
	for i in 12:
		_blast(1)
	_ok("one among many is smaller", _blast(1) < 1.8, _blast(1))
	_ok("but its reach is still marked", spells._shows.any(func(s): return s.has("mat") and is_equal_approx(s.to, 3.0 * 1.05)), "")
	_ok("my own stays big", _blast(0) >= 2.3, _blast(0))
	_ok("and a boss's bigger still", is_equal_approx(_blast(SpellsView.LOUD - 1), 3.0), "")
	_run(90)
	_ok("and all is as before once it is calm", is_equal_approx(_blast(1), 3.0), "")
	_run(90)
	knocks.champion(Vector3.UP, [tanks[0]], [Shapes.COLOURS[0]])
	_run(12)
	_ok("winning the match sends a wave over the floor", spells._shows.any(func(s): return s.to >= 40.0 if s.has("mat") else false), "")
	_run(150)
	await process_frame
	await process_frame
	_ok("nothing is left behind", spells.get_child_count() - nodes < 4, spells.get_child_count() - nodes)

	CameraRig.strength = 0.0
	_run(60)
	var was := camera.position
	var moved := 0.0
	for why: int in Why.LIST:
		_knock(why, 0, 0)
		knocks.finish(Vector3.UP, 0, [])
		for i in 12:
			_run(1)
			moved = maxf(moved, camera.position.distance_to(was))
	_ok("nothing moves with Screen shake off", moved < 0.0001, moved)
	CameraRig.strength = 1.0

	var big := _brightest()
	SpellsView.flashes = 0.0
	var soft := _brightest()
	SpellsView.flashes = 1.0
	_ok("bursts are smaller with flashes off", soft < big * 0.7, [big, soft])

	var most := 0
	for i in 60:
		_knock(i % Why.LIST.size(), i % 4, 0)
		pieces.happen([i, Sim.Ev.KEG, 300, 300, 0, 1, 0], tanks, 0)
		_run(1)
		most = maxi(most, spells._shows.size())
	_ok("sixty at once stay drawable", most < SpellsView.MAX_SHOWS * 5, most)
	print("knock: problems ", bad)
	quit(1 if bad else 0)


## Every event with every solid of the map, and its moving pieces for half a minute.
func _map(map: int) -> void:
	pieces.follow(map, Maps.doors_down(map), 0.0, Vector2(300, 300), DT)
	for i in Maps.LIST[map].solids.size():
		for kind in [Sim.Ev.WALL, Sim.Ev.BELL, Sim.Ev.GUN, Sim.Ev.KEG, Sim.Ev.CRACK]:
			var lit: bool = Maps.spec(map, i).has("keg")
			if kind == Sim.Ev.CRACK and not lit and not Maps.spec(map, i).has("box"):
				continue
			pieces.happen([1, kind, 500, 300, i, 2 if kind == Sim.Ev.CRACK and lit else 0, 0], tanks, 0)
	pieces.happen([1, Sim.Ev.CRACK, 640, 360, 255, 3, 0], tanks, 0)  # a quake to come
	for kind in [Sim.Ev.TRAIN, Sim.Ev.FALL, Sim.Ev.BUMP, Sim.Ev.TUBE, Sim.Ev.SPRING, Sim.Ev.QUAKE, Sim.Ev.BOUNTY]:
		for b in 2:
			pieces.happen([1, kind, 500, 300, 0, b, 0], tanks, 0)
	for i in 60:
		pieces.follow(map, 0 if i % 20 < 10 else 0xffff, i * 0.5, Vector2(300, 300), DT)
	spells._smoke.clear()
	_run(2)


func _knock(why: int, slot: int, me: int) -> void:
	for e in [[1, Sim.Ev.WHY, 400, 360, slot, Why.cause(why), Why.fusion(why) + 1], [2, Sim.Ev.DIE, 400, 360, slot, (slot + 1) % 4, 1]]:
		spells.event(e)
		knocks.happen(e, tanks, me)


func _brightest() -> float:
	var most := 0.0
	for why: int in Why.LIST:
		if Why.look(why) == Why.Look.PLAIN:
			continue
		spells.clear()
		knocks.clear()
		_knock(why, 0, 0)
		for s in spells._shows:
			if s.has("paper") and spells._shows.size():
				most = maxf(most, s.to)
	spells.clear()
	return most


## How big the paper of a blast is, or its ball: 3 metres is all of it.
func _blast(slot: int) -> float:
	spells._shows.map(func(s): s.node.queue_free())
	spells._shows.clear()
	spells.event([1, Sim.Ev.BOOM, 640, 360, 60, 0, slot + 1])
	return spells._shows[0].to


func _run(frames: int) -> void:
	for i in frames:
		for c in 4:
			tanks[c].pose({"x": 400 + c * 150, "y": 360, "h": 0.0, "q": 0.0, "air": 0.0, "ward": false, "ice": false, "slow": false}, 20.0, DT, 1.0)
		spells.pose([], PackedInt32Array(), DT, i * DT)
		knocks.pose(DT)
		camera._process(DT)


func _ok(what: String, fine: bool, got: Variant) -> void:
	if not fine:
		print("WRONG: ", what, " ", got)
		bad += 1
