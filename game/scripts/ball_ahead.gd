class_name BallAhead
extends RefCounted
## Cauldron Ball for a guest: where a ball near its own tank is by now. Updates tell where the balls were a moment ago, but its own
## tank already shows where it will be when its controls reach the host. So they would meet somewhere else than it looks.
## The ball is rolled on from the newest update by the host's own rules, see SimBall._roll(), and what was wrong about that fades out.

const NEAR := [200.0, 480.0]  ## How near a ball has to be to show where it is by now: wholly, and at all.
const STEP := 1.0 / 30.0
const FADE := 10.0

var _table := Table.new()
var _seen := -1               # of which update the last frame was
var _last := []               # where each ball was then, as rolled on, and how fast
var _off := []                # what is left of a wrong guess


## `shown` is a list of [where the ball is drawn otherwise, whether it waits], `mine` my tank as it is now, `lead` in seconds.
func pose(shown: Array, snap: Dictionary, mine: Sim.Tank, rules: Array, walls: Array, lead: float, dt: float) -> Array:
	var fresh: bool = _seen != snap.t
	_seen = snap.t
	if _last.size() != shown.size():
		_last = shown.map(func(_b): return null)
		_off = shown.map(func(_b): return Vector2.ZERO)
	var out := []
	for i in shown.size():
		var told: Array = snap.balls[i] if i < snap.balls.size() else [0, 0, 1, 0, 0]
		var at := Vector2(told[0], told[1])
		if shown[i][1] or told[2] or at.distance_to(mine.pos) > NEAR[1] + 200.0 or at.distance_to(shown[i][0]) > 300.0:
			_last[i] = null
			_off[i] = Vector2.ZERO
			out.append(shown[i])
			continue
		var b := _table.roll(at, Vector2(told[3], told[4]), snap, mine, rules, walls, lead)
		if fresh and _last[i]:
			_off[i] = (_off[i] + _last[i][0] + _last[i][1] * dt - b.pos).limit_length(170.0)
		_off[i] *= exp(-FADE * dt)
		_last[i] = [b.pos, b.vel]
		var now: Vector2 = b.pos + _off[i]
		out.append([shown[i][0].lerp(now, 1.0 - smoothstep(NEAR[0], NEAR[1], now.distance_to(mine.pos))), false])
	return out


## The host's rules for balls, without what follows from them.
class Table extends Sim:
	func roll(at: Vector2, way: Vector2, snap: Dictionary, mine: Sim.Tank, on: Array, walls: Array, lead: float) -> Ball:
		map = snap.map
		broken = snap.broken
		rules = on
		t = snap.t / 1000.0
		tanks.clear()
		var me: Sim.Tank = null
		var from := mine.pos
		for q in snap.tanks:
			var p := Sim.Tank.new()
			p.c = q.c
			p.alive = q.alive
			p.pos = Vector2(q.x, q.y)
			p.vel = Vector2(q.vx, q.vy)
			p.air = q.air
			p.haunt = float(q.ghost)
			p.ward = float(q.ward)
			p.s = mine.s
			for pot in snap.pots:
				if pot[0] == q.c:
					p.pot = pot[1]
					p.spills = pot[2]
			if q.c == mine.c:
				me = p
				from = p.pos
				p.air = mine.air
				p.vel = mine.vel
			tanks.append(p)
		var b := Ball.new()
		b.pos = at
		b.vel = way
		var gone := 0.0
		while gone < lead and b.wait <= 0.0:
			var step := minf(STEP, lead - gone)
			gone += step
			t += step
			for p in tanks:
				p.pos = from.lerp(mine.pos, gone / lead) if p == me else p.pos + p.vel * step
			_roll(b, step, walls)
		return b

	func _spill(b: Ball, _p: Tank) -> void:
		b.wait = 1.0

	func _bring_in(b: Ball) -> void:
		b.wait = 1.0

	func _event(_type: int, _at: Vector2, _a := 0, _b := 0, _c := 0) -> void:
		pass
