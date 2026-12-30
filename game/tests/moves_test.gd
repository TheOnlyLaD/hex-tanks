extends SceneTree
## Plays the signature move of every tank class many times over: nothing may be left behind, a crowd may not fill the screen, and
## the settings for shaking and flashes must be obeyed.
## Run: godot --headless --path . -s tests/moves_test.gd

const DT := 1.0 / 30.0
var bad := 0
var camera: CameraRig
var spells: SpellsView
var moves: ClassShow
var tanks := {}
## [event, two numbers that come with it]
var all := [[Sim.Ev.HIT, 1, 1], [Sim.Ev.HIT, 2, 1], [Sim.Ev.HIT, 3, 1], [Sim.Ev.RUBBLE, 0, 0], [Sim.Ev.BOULDER, 0, 0], [Sim.Ev.DOUBLE, 0, 0], [Sim.Ev.SWITCH, 0, 0],
	[Sim.Ev.GUARD, 0, 0], [Sim.Ev.CATCH, 8, 0], [Sim.Ev.HURL, 0, 0], [Sim.Ev.HURL, 1, 0], [Sim.Ev.HOME, 0, 0], [Sim.Ev.SPILL, 5, 0], [Sim.Ev.GHOST, 6, 0], [Sim.Ev.RISE, 1, 1],
	[Sim.Ev.HAUNT, 1, 0], [Sim.Ev.PLANT, 0, 0], [Sim.Ev.CAST, 1, 0], [Sim.Ev.CHOMP, 1, 0], [Sim.Ev.WILT, 1, 0], [Sim.Ev.LAND, 0, 0], [Sim.Ev.AXEL, 0, 0], [Sim.Ev.STUCK, 1, 0],
	[Sim.Ev.BEAT, 8, 0], [Sim.Ev.FEEDBACK, 150, 0], [Sim.Ev.CHORD, 0, 0], [Sim.Ev.BASS, 0, 0],
	[Sim.Ev.SOUL, 2, 1], [Sim.Ev.SEND, 3, 0], [Sim.Ev.BOING, 2, 1], [Sim.Ev.FLING, 4, 0],
	[Sim.Ev.COUPLE, 2, 0], [Sim.Ev.DERAIL, 1, 0], [Sim.Ev.RUNAWAY, 0, 0], [Sim.Ev.DIVE, 0, 0], [Sim.Ev.SURFACE, 95, 0], [Sim.Ev.TORPEDO, 0, 0], [Sim.Ev.GRAB, 1, 0], [Sim.Ev.REWIND, 0, 0], [Sim.Ev.REWIND, 1, 0], [Sim.Ev.CUCKOO, 0, 0]]


func _init() -> void:
	seed(3)
	camera = CameraRig.new()
	root.add_child(camera)
	spells = SpellsView.new()
	root.add_child(spells)
	moves = ClassShow.new(camera, spells)
	for c in 4:
		tanks[c] = TankView.new(c, [Cards.at("truck")] if c == 0 else [])
		root.add_child(tanks[c])
	await process_frame
	await process_frame
	for c in 4:
		_pose(c)
	_run(30)
	var nodes := spells.get_child_count()

	for e in all:
		_play(e, 0, 0)
		_run(1)
	var moved := _shaking(true)
	_ok("moves shake the picture", moved > 0.05, moved)
	_run(120)
	await process_frame
	await process_frame
	_ok("and leave nothing behind", spells.get_child_count() - nodes < 8, spells.get_child_count() - nodes)  # a few kinds of things on the floor stay ready

	CameraRig.strength = 0.0
	moved = _shaking(true)
	_ok("nothing moves with Screen shake off", moved < 0.0001, moved)
	CameraRig.strength = 1.0
	_run(60)

	var big := _brightest()
	SpellsView.flashes = 0.0
	var soft := _brightest()
	SpellsView.flashes = 1.0
	_ok("bursts are smaller with flashes off", soft < big * 0.7, [big, soft])

	var most := 0
	for i in 90:
		for c in 4:
			_play(all[randi() % all.size()], c, 0)
		_run(1)
		most = maxi(most, spells._shows.size())
	_ok("a crowd stays below a limit", most < SpellsView.MAX_SHOWS * 2, most)
	var others := 0.0
	for i in 40:
		others += moves._room(1.0, false)
	_ok("in a crowd, small moves of others are left out", others == 0.0, others)
	_ok("but never my own", moves._room(1.0, true) >= 0.75)

	_run(120)
	_play([Sim.Ev.GRAB, 1, 0], 0, 0)
	_play([Sim.Ev.SURFACE, 95, 0], 0, 0)
	_ok("a kraken's arms come up, and water with them", spells._grabs.size() == 6 and spells._crowns.size() == 2, [spells._grabs.size(), spells._crowns.size()])
	_run(50)
	_ok("they squeeze twice", moves._squeezes.is_empty())
	for i in 20:
		_play([Sim.Ev.GRAB, 1, 0], 0, 0)
	_ok("never more than for four tanks", spells._grabs.size() <= 30 and spells._crowns.size() <= 8, [spells._grabs.size(), spells._crowns.size()])
	spells.clear()
	moves.clear()
	_ok("a new round starts without them", spells._grabs.is_empty() and spells._crowns.is_empty())

	_run(60)
	tanks[1].rock(Vector3.RIGHT, 0.8)
	tanks[1].hurt(5.0, Vector2.RIGHT)
	_ok("a tank that rocks still flashes when it is hit", tanks[1]._white)
	print("move problems: ", bad)
	quit(1 if bad else 0)


func _ok(what: String, good: bool, detail: Variant = "") -> void:
	if not good:
		bad += 1
	print("%s %s %s" % ["ok  " if good else "FAIL", what, detail])


func _pose(c: int) -> void:
	tanks[c].pose({"x": 400 + c * 150, "y": 360, "h": 0.0, "q": 0.0, "air": 0.0, "ward": false, "ice": false, "slow": false}, 20.0, DT, 1.0)


func _play(e: Array, c: int, me: int) -> void:
	var out := [1, e[0], 400 + c * 150, 360, c, e[1], e[2]]
	spells.event(out)
	moves.happen(out, tanks, me)


func _run(frames: int) -> void:
	for i in frames:
		for c in 4:
			_pose(c)
		spells.pose([], PackedInt32Array([400, 360, Sim.Thing.FLOWER * 8]), DT, i * DT)
		moves.pose(DT)
		camera._process(DT)


## The furthest that any move takes the camera from where it was, in metres and degrees together.
func _shaking(mine: bool) -> float:
	var most := 0.0
	for e in all:
		_run(40)
		var was := camera.position
		var wide := camera.fov
		_play(e, 0, 0 if mine else 3)
		for i in 5:
			_run(1)
			most = maxf(most, camera.position.distance_to(was) + absf(camera.fov - wide))
	return most


func _brightest() -> float:
	var most := 0.0
	for e in all:
		spells.clear()
		moves.clear()
		_play(e, 0, 0)
		for s in spells._shows:
			if s.has("paper"):
				most = maxf(most, s.to)
	spells.clear()
	return most
