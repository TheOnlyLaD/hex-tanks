extends SceneTree
## Plays the practice round with no graphics: as a quick learner, as someone who does nothing, and as a button masher.
## Run: godot --headless -s tests/lesson_test.gd

var bad := 0


func _init() -> void:
	var quick := _play(func(sim: LessonSim, c: Dictionary): _learner(sim, c), 90.0)
	check("a quick learner finishes, in %.0f s" % quick[1], quick[0].part == LessonSim.Part.DONE and quick[1] < 45.0)
	check("they keep the card they picked", quick[0].you.cards == [Cards.at("split")])
	var idle := _play(func(_s, _c): pass, 60.0)
	check("doing nothing waits at the first part", idle[0].part == LessonSim.Part.DRIVE and idle[0].you.alive)
	for part in [LessonSim.Part.CAST, LessonSim.Part.WARD, LessonSim.Part.HOP, LessonSim.Part.PICK, LessonSim.Part.TRY]:
		var s := _play(func(_s, _c): pass, 40.0, part)
		check("doing nothing is safe in part %d" % part, s[0].part == part and s[0].you.alive)
	var done := 0
	for i in 12:
		var m := _play(func(sim: LessonSim, c: Dictionary): _masher(sim, c), 240.0)
		done += int(m[0].part == LessonSim.Part.DONE)
		if not m[0].you.alive:
			bad += 1
	check("button mashers survive, and %d of 12 finish" % done, done > 0)
	print("problems %d" % bad)
	quit(1 if bad else 0)


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func _play(think: Callable, seconds: float, from := 0) -> Array:
	var sim := LessonSim.new()
	sim.begin("Tester")
	if from:
		sim._enter(from)
	var c := {"k": 0, "move": Vector2.ZERO, "aim": 0.0, "fire": false, "shots": 0, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": 0}
	var at := 0.0
	while at < seconds and sim.part != LessonSim.Part.DONE:
		c.k += 1
		think.call(sim, c)
		sim.controls("me", c)
		sim.step(1.0 / 60.0)
		at += 1.0 / 60.0
		if sim.ph != Sim.Ph.FIGHT and sim.ph != Sim.Ph.DRAFT:
			bad += 1
	return [sim, at]


## Takes about a second to understand each part, then does it.
func _learner(sim: LessonSim, c: Dictionary) -> void:
	c.move = Vector2.ZERO
	c.fire = false
	if sim.spent < 1.5:
		return
	match sim.part:
		LessonSim.Part.DRIVE:
			c.move = sim.you.pos.direction_to(sim.goal) if sim.goal != Vector2.INF else Vector2.ZERO
		LessonSim.Part.CAST, LessonSim.Part.TRY:
			for d in sim.dummies:
				if d.alive:
					c.aim = sim.you.pos.angle_to_point(d.pos)
					c.fire = true
		LessonSim.Part.WARD:
			if sim.frozen and c.k % 30 == 0:
				c.wards += 1
		LessonSim.Part.HOP:
			var to := Vector2(640, 470)
			if sim.you.pos.distance_to(to) > 30.0 and sim.you.air <= 0.0 and sim.you.pos.y < 500.0:
				c.move = sim.you.pos.direction_to(to)
			else:
				c.move = Vector2.DOWN
				if c.k % 20 == 0:
					c.hops += 1
		LessonSim.Part.PICK:
			c.pick = 0
			c.pick_round = 1


func _masher(sim: LessonSim, c: Dictionary) -> void:
	if c.k % 25 == 0:
		c.move = Vector2.from_angle(randf() * TAU)
		c.aim = randf() * TAU
		c.fire = randf() < 0.5
		c.wards += randi() % 2
		c.hops += randi() % 2
		if sim.part == LessonSim.Part.PICK:
			c.pick = randi() % 3
			c.pick_round = 1
