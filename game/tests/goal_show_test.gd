extends SceneTree
## What a map's goal and the starters look like: every kind of goal can be seen, the last point is the biggest, nothing is left behind,
## and a handful, a boomerang on its way home and a chain of potions are told apart from ordinary hits.
## Run: godot --headless --path . -s tests/goal_show_test.gd

const DT := 1.0 / 30.0
const NEW: Array[Dictionary] = [{"kind": "paint", "need": 5}, {"kind": "tour", "need": 4}, {"kind": "race", "need": 4}, {"kind": "pinata", "need": 10}]
var bad := 0
var camera: CameraRig
var spells: SpellsView
var goals: GoalShow
var firsts: StarterShow
var tanks := {}


func _init() -> void:
	seed(4)
	camera = CameraRig.new()
	root.add_child(camera)
	spells = SpellsView.new()
	root.add_child(spells)
	goals = GoalShow.new(camera, spells)
	firsts = StarterShow.new(camera, spells)
	for c in 4:
		tanks[c] = TankView.new(c, [])
		root.add_child(tanks[c])
	await process_frame
	await process_frame
	_run(30)
	var nodes := spells.get_child_count()
	for goal in Maps.LIST.filter(func(m): return m.has("win")).map(func(m): return m.win) + NEW:
		for what: int in SimGoal.Goal.values():
			var n: int = goal.need - 1
			goals.goal_event([1, Sim.Ev.GOAL, 640, 360, 1, what, n], tanks, 0, goal, goal.need)
			if what in [SimGoal.Goal.SCORED, SimGoal.Goal.TICK]:
				_ok("%s %s can be seen" % [goal.kind, SimGoal.Goal.find_key(what)], spells._shows.size() > 0, "")
			_run(4)
		_run(60)
		goals.goal_event([1, Sim.Ev.GOAL, 640, 360, 1, SimGoal.Goal.SCORED, 1], tanks, 0, goal, goal.need)
		var point := _biggest()
		_run(60)
		goals.finish(goal.kind, Vector3.UP, [tanks[1]], Color.RED)
		_run(4)
		_ok("reaching the goal is bigger than a point: " + goal.kind, _biggest() > point * 1.4, [point, _biggest()])
		_run(60)
	goals.goal_event([1, Sim.Ev.GOAL, 640, 360, 1, 0, 0], tanks, 0, {}, 1)
	_ok("a map without a goal shows nothing", spells._shows.is_empty(), "")

	firsts.of = {1: "shotgun"}
	_hits(2)
	var few := _biggest()
	_run(60)
	_hits(3)
	_ok("a whole handful lands as one blow", _biggest() > few * 1.5, [few, _biggest()])
	_run(60)
	firsts.of = {}
	_hits(3)
	_ok("but only from a starter", is_equal_approx(_biggest(), few), [few, _biggest()])
	_run(60)

	firsts.of = {1: "shotgun"}
	var seen := []
	for x in [550, 1000]:  # from the tank and from its double
		spells.clear()
		firsts.clear()
		tanks[1]._rocking = false  # from an earlier test
		firsts.happen([1, Sim.Ev.CAST, x, 360, 1, 0, 0], tanks, 0)
		seen.append([spells._sparks.size(), spells._smoke.size(), tanks[1]._rocking])
	_ok("a double throws a handful just like the real one", seen[0] == seen[1] and not seen[0][2], seen)
	_run(60)

	firsts.of = {1: "boomer"}
	spells._was = {}
	_hits(1)
	_ok("a boomerang waits for its way home", firsts._flew[Vector2i(1, 2)] > 0.0, "")
	_run(20)
	_hits(1)
	_ok("and hits harder there", firsts._flew[Vector2i(1, 2)] < 0.0, "")
	_run(60)

	var said := []
	firsts.say = func(_at, words, _whose): said.append(words)
	firsts.of = {1: "mines"}
	for i in 5:
		_send([1, Sim.Ev.BOOM, 500 + i * 60, 360, 100, 0, 2])
		_run(6)
	_ok("a chain is announced once", said.size() == 1, said)
	_run(60)
	for one in [["pan", [1, Sim.Ev.CLANG, 700, 360, 1, 1, 0]], ["popper", [1, Sim.Ev.POP, 640, 360, 1, 0, 0]], ["hug", [1, Sim.Ev.HUG, 550, 360, 1, 300, 0]]]:
		firsts.of = {1: one[0]}
		firsts.happen(one[1], tanks, 0)
		_run(8)
		_ok(one[0] + " can be seen", spells._shows.size() + spells._sparks.size() + spells._flying_bits.size() > 0, "")
		_run(60)

	_run(150)
	await process_frame
	await process_frame
	_ok("nothing is left behind", spells.get_child_count() - nodes < 4, spells.get_child_count() - nodes)
	CameraRig.strength = 0.0
	_run(60)
	var was := camera.position
	goals.finish("gems", Vector3.UP, [], Color.RED)
	var moved := 0.0
	for i in 20:
		_run(1)
		moved = maxf(moved, camera.position.distance_to(was))
	_ok("nothing moves with Screen shake off", moved < 0.0001, moved)
	CameraRig.strength = 1.0
	var arena := ArenaView.new()
	root.add_child(arena)
	arena.setup(4, [])
	var donkey: Node3D = arena._walls[Maps.LIST[4].win.piece]
	for turn: Array in [[Sim.Ph.FIGHT, 199, true], [Sim.Ph.OVER, 200, false], [Sim.Ph.DRAFT, -1, false], [Sim.Ph.COUNT, 0, true]]:
		var snap := {"broken": 0, "lava": 0.0, "swap": 0.0, "meteors": [], "map": 4, "ph": turn[0], "goal": [800, 450, 0, 0, 0, 0, [[0, turn[1], 0, 0]]] if turn[1] >= 0 else []}
		arena.pose(snap, DT, 0.0)
		_ok("the pinata is there until it pops, and again in the next round %s" % [turn], donkey.visible == turn[2], donkey.visible)
	print("All good" if bad == 0 else "%d wrong" % bad)
	quit(mini(bad, 1))


## `n` bolts of tank 1 land on tank 2 at once.
func _hits(n: int) -> void:
	for i in n:
		_send([1, Sim.Ev.HIT, 700, 360, 1, 0, 2])


func _send(e: Array) -> void:
	spells.event(e)
	firsts.happen(e, tanks, 0)


## The widest thing on screen that isn't a thin ring.
func _biggest() -> float:
	var most := 0.0
	for s in spells._shows:
		if s.has("paper"):
			most = maxf(most, s.to)
	return most


func _run(frames: int) -> void:
	for i in frames:
		for c in 4:
			tanks[c].pose({"x": 400 + c * 150, "y": 360, "h": 0.0, "q": 0.0, "air": 0.0, "ward": false, "ice": false, "slow": false}, 20.0, DT, 1.0)
		spells.pose([], PackedInt32Array(), DT, i * DT)
		goals.pose(DT)
		firsts.pose(DT)
		camera._process(DT)


func _ok(what: String, fine: bool, got: Variant) -> void:
	if not fine:
		print("WRONG: ", what, " ", got)
		bad += 1
