class_name GoalShow
extends ClassShow
## The weight of a map's own goal, see sim_goal.gd: taking the trophy, a gem, a bell, a gate, and the moment that wins the round. It goes
## by Ev.GOAL, so every computer shows the same. goal_view.gd draws the things themselves. Every kind of goal gets the common look for
## Goal.SCORED, TAKEN and DROPPED; _score() and finish() have what is special about one. Each point is bigger than the one before.

const GOLD := Color("ffd23f")
const PAPER := Color("fffdf6")
const GEM: Array[String] = ["2fb8ff", "9fe4ff", "fffdf6"]
const SWEETS: Array[String] = ["ff5a8a", "ffd23f", "38c7e0", "8fdc4a", "ff8a2c", "fffdf6"]
const GLINT := 0.09          ## Seconds between the bits of gold that fall from a trophy on its way.

var _next: Array = []        # [seconds until, what to do]
var _painted := {}           # bumper -> whose colour it has
var _glint_t := 0.0


func clear() -> void:
	super()
	_next.clear()
	_painted.clear()


func pose(dt: float) -> void:
	super(dt)
	for n in _next.duplicate():
		n[0] -= dt
		if n[0] <= 0.0:
			_next.erase(n)
			n[1].call()


## Every frame: gold falls from the trophy while `view` carries it, so that everybody can see where it goes. Null if nobody does.
func trail(view: TankView, dt: float) -> void:
	_glint_t -= dt
	if view and view.visible and _glint_t <= 0.0:
		_glint_t = GLINT
		spells.sparks(view.position + Vector3(0, 2.8, 0), 1, GOLD, 3.5, 0.42, 0.7)


## `goal` is the map's "win", `need` how many points win.
func goal_event(e: Array, tanks: Dictionary, me: int, goal: Dictionary, need: int) -> void:
	if not goal:
		return
	var slot := mini(e[4], 4)
	var mine: bool = e[4] == me
	var at := Shapes.at(e[2], e[3], SpellsView.BOLT_HEIGHT)
	var low := Vector3(at.x, 0.3, at.z)
	var c: Color = Shapes.COLOURS[slot]
	var view: TankView = tanks.get(e[4])
	match e[5]:
		SimGoal.Goal.TAKEN:
			_bounce(view, 1.0)
			if goal.kind == "ring":  # it runs out from the ring's own edge, in the colour of whoever has it now
				var r: float = goal.r * Shapes.U
				var mid := Shapes.at(goal.at.x, goal.at.y, 0.3)
				spells._show(Shapes.ring(0.94, 1.0), mid, c, r, r * 1.7, 0.45, 0.9, 1.6)
				spells._spikes(mid, 12, r, 1.7, [c, GOLD], 0.35, 0.4)
				_feel(0.3, mine)
			else:
				spells._pop(at + Vector3(0, -0.5, -0.7), spells._glare(4.6), GOLD, 0.26, 13, 0.3)
				spells.ring(low, 4.4, GOLD, 0.45)
				spells.sparks(at, 22, GOLD, 15.0, 0.5, 0.9)
				spells.sparks(at, 10, c, 13.0, 0.45, 0.8)
				_feel(0.4, mine, Vector3.DOWN * 0.4)
		SimGoal.Goal.DROPPED:  # it hits the floor
			spells._burst(at, 2.2, [GOLD, PAPER, c], 0.28)
			spells.sparks(low, 16, GOLD, 16.0, 0.5, 0.8)
			spells.puffs(low, 7, 0.9, 11.0, 0.45)
			_feel(0.35, mine)
			if view:
				view.rock(Vector3.BACK, 0.8)
		SimGoal.Goal.BACK:
			spells.puffs(low, 6, 0.8, 6.0, 0.5)
			spells.sparks(at, 10, GOLD, 9.0, 0.4, 0.7)
		SimGoal.Goal.NEXT:  # it lands when it has come down
			_soon(SimGoal.GEM_WAIT, func():
				spells.puffs(low, 5, 0.7, 8.0, 0.35)
				spells.sparks(low, 6, Color(GEM[0]), 8.0, 0.35, 0.5))
		SimGoal.Goal.TICK:
			_tick(goal, at, slot, e[6], need, mine)
		SimGoal.Goal.SCORED:
			_score(goal, Vector2i(e[2], e[3]), at, slot, clampf(e[6] / float(maxi(1, need)), 0.0, 1.0), e[6] == need - 1, mine)
			_bounce(view, 0.9)


## A second in the ring, which beats harder towards the end, or a hit on a pinata.
func _tick(goal: Dictionary, at: Vector3, slot: int, n: int, need: int, mine: bool) -> void:
	var c: Color = Shapes.COLOURS[slot]
	if goal.kind != "ring":
		if _room(0.3, mine) > 0.0:
			spells._pop(at + Vector3(0, 0.2, 0.3), 1.6 + n * 0.12, PAPER, 0.12, 8)
			for i in 2 + n / 3:
				spells.sparks(at, 2, Color(SWEETS[(n + i) % SWEETS.size()]), 9.0 + n, 0.45, 0.8)
		_feel(0.06 + n * 0.02, mine)
		return
	var close := need - n <= 2
	var r: float = goal.r * Shapes.U
	spells._show(Shapes.ring(0.95, 1.0), Shapes.at(goal.at.x, goal.at.y, 0.3), c, r, r * (1.5 if close else 1.18), 0.4, 0.85, 1.5)
	if close:
		camera.shake(0.25)


## `share` is how much of the goal is done now, `next` whether one more wins.
func _score(goal: Dictionary, place: Vector2i, at: Vector3, slot: int, share: float, next: bool, mine: bool) -> void:
	var c: Color = Shapes.COLOURS[slot]
	var low := Vector3(at.x, 0.3, at.z)
	var k := 0.7 + 0.3 * share
	match goal.kind:
		"gems":
			spells._pop(at + Vector3(0, -0.4, -0.6), spells._glare(4.2 * k), Color(GEM[1]), 0.2, 9, 0.3)
			spells._shards(at, Vector3.ZERO, 6, GEM.map(func(g): return [Shapes.star(4, 0.45, 0.2, 0.1), Color(g)]), 12.0, 0.7)
		"paint":  # a splash, with drops of the colour that was there before
			var was: int = _painted.get(place, -1)
			_painted[place] = slot
			var stolen := was >= 0 and was != slot
			spells._burst(at + Vector3(0, 0.8, 0), (3.3 if stolen else 2.4) * k, [c, c.lightened(0.35), PAPER], 0.32)
			spells.sparks(at, 20 if stolen else 12, c, 15.0, 0.65, 0.8)
			if stolen:
				spells.sparks(at, 16, Shapes.COLOURS[was], 18.0, 0.6, 0.9)
				_feel(0.35, mine)
		"race":
			spells.sweep(at, Vector3.RIGHT, 4.0 * k, c)
			spells.sweep(at, Vector3.LEFT, 4.0 * k, c)
			spells.sparks(at, 14, PAPER, 15.0, 0.45, 0.7)
		_:
			spells._pop(at + Vector3(0, -0.4, -0.6), spells._glare(3.8 * k), GOLD, 0.2, 5, 0.42)
	spells.ring(low, 3.6 * k, GOLD, 0.4)
	spells.sparks(at, roundi(14 * k), GOLD, 13.0, 0.45, 0.8)
	_feel(0.2 + 0.15 * share, mine)
	if next:  # a warning to everybody
		_soon(0.12, func():
			spells._show(Shapes.ring(0.96, 1.0), low, c, 2.0, 8.0, 0.5, 0.9, 1.6)
			camera.shake(0.3))


## The goal is reached and the round is over. `winners` are the tanks that are glad about it.
func finish(kind: String, at: Vector3, winners: Array, c: Color) -> void:
	_next.clear()
	var low := Vector3(at.x, 0.3, at.z)
	spells._pop(at + Vector3(0, -0.5, -0.8), spells._glare(7.2), GOLD, 0.34, 13, 0.24)
	spells._pop(at + Vector3(0, -0.4, -0.6), spells._glare(4.6), PAPER, 0.24, 11, 0.32)
	spells.sparks(at, 30, GOLD, 22.0, 0.65, 1.1)
	spells.sparks(at, 20, c, 19.0, 0.6, 1.1)
	spells.flash(at, GOLD, 9.0, 26.0)
	camera.shake(0.7)
	camera.punch(1.4)
	camera.kick(Vector3.DOWN, 0.6)
	for i in 2:
		_soon(0.06 + i * 0.16, func(): spells._show(Shapes.ring(0.968, 1.0), low, c if i else GOLD, 2.0, 17.0 - i * 5.0, 0.7, 0.85, 1.5))
	match kind:
		"trophy":
			_soon(0.12, func(): spells.column(at, GOLD, 13.0))
		"gems":
			spells._shards(at, Vector3.ZERO, 12, GEM.map(func(g): return [Shapes.star(4, 0.6, 0.25, 0.12), Color(g)]), 17.0, 1.1)
		"bells", "ring", "paint":
			for i in 3:
				_soon(0.1 + i * 0.13, func():
					spells._show(Shapes.ring(0.93, 1.0), at + Vector3(0, 0.8 + i * 0.7, 0), c if i == 1 else GOLD, 1.0, 4.4 - i * 0.6, 0.4, 0.85, 1.5)
					camera.shake(0.2))
		"pinata":  # sweets everywhere
			for s in SWEETS:
				spells.sparks(at, 12, Color(s), 26.0, 0.8, 1.5)
			spells._shards(at, Vector3.ZERO, 14, SWEETS.map(func(s): return [Shapes.ball(0.42, 0.7, false), Color(s)]), 19.0, 1.4)
	_soon(0.24, func():
		for t in winners:
			if is_instance_valid(t):
				t.land()
				spells.ring(t.position + Vector3(0, 0.3, 0), 3.6, GOLD, 0.5)
				spells.fall(t.position, 6.0, 34, [c, GOLD, PAPER]))


func _soon(seconds: float, what: Callable) -> void:
	_next.append([seconds, what])
