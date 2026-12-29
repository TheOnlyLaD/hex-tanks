class_name SimGoal
extends SimOldBots
## Maps with a goal of their own: a second way to win a round there, besides being the last one standing. What it is stands in the
## map's "win", see maps.gd. Everything about it is in `goal` and the goal_ variables next to it in sim_state.gd, and how far each
## tank is in Tank.got. Modes.result() asks goal_winner(). Bots play it through _mind_the_goal() in sim_bots.gd.
##
##   trophy   lies at `at`. Whoever drives over it carries it, and wins by bringing it to where they started. A tank that fizzles
##            or loses GOAL_GRIP health lets go of it.
##   ring     a circle on the floor. Whoever drives into it owns it, and time counts for them wherever they go next, until an enemy
##            takes it. While two enemies are in it together it changes hands no more and no time counts.
##   gems     one at a time, on one of the `spots`. Driving over it takes it.
##   bells    one of the bells in the map glows. Ringing that one counts, and then another one glows.
##
## In 2v2 both tanks of a team count together. Nobody can be there first at the same moment: there is one trophy, one gem and one glowing
## bell, and the ring counts for one side at a time. What a fizzled tank has scored stays, but only a teammate can still win with it.
## There is no time limit: the lava ends a round here like anywhere else.

const GOAL_REACH := 14.0     ## Added to a tank's radius when it picks something up.
const GOAL_GRIP := 30.0      ## Losing this much health makes a tank drop the trophy,
const GOAL_SHY := 1.2        ## and for so many seconds it can't have it back.
const GOAL_LOST := 9.0       ## Seconds until a dropped trophy goes back to its place.
const GOAL_HOME := 52.0      ## Radius of the spot to bring it to.
const GOAL_FIRST := 3.2      ## Seconds before the first round with a goal in a match, and before later ones, to read what it is.
const GOAL_COUNT := 2.6
const GEM_WAIT := 1.1        ## Seconds from one gem to the next. It can be seen coming down.
enum Goal { TAKEN, DROPPED, BACK, SCORED, WON, NEXT, TICK }  ## What Ev.GOAL tells. TICK is a second in which someone had the ring.


## The goal of the next round, or {}: other modes have their own, and some rules would make it a joke.
func _goal_here() -> Dictionary:
	var out: Dictionary = Maps.LIST[map].get("win", {})
	if not out or boss >= 0 or Modes.boss_mode(mode) or Modes.back(mode) > 0.0 or Modes.LIST[mode].get("twists", false):  # which has a twist in every round instead
		return {}
	if has("hole") and out.kind == "ring" or has("wrap") and out.kind == "trophy":  # it would swallow the ring, or the way home is one step
		return {}
	out = out.duplicate()
	out.need = goal_need(map, mode)
	return out


## How many points, or seconds, win on this map.
static func goal_need(map_no: int, mode_no: int) -> int:
	var win: Dictionary = Maps.LIST[map_no].win
	return win.get("team", win.need) if Modes.teams(mode_no) else win.need


## Puts everything in its place, once the tanks are in theirs.
func _set_out_goal() -> void:
	goal_at = Vector2.INF
	goal_by = null
	goal_shy = null
	goal_fought = false
	goal_hp = 0.0
	goal_lit = 0
	goal_t = 0.0
	for p in tanks:
		p.got = 0.0
		p.home = p.pos
	if not goal:
		return
	match goal.kind:
		"trophy", "ring":
			goal_at = goal.at
		"gems":
			_next_gem()
		"bells":
			goal_lit = goal.bells.pick_random()


## How far this tank and its teammate are, 0 to 1.
func goal_share(p: Tank) -> float:
	if not goal:
		return 0.0
	var sum := p.got
	for q in tanks:
		if mates(p, q):
			sum += q.got
	return clampf(sum / float(goal.need), 0.0, 1.0)


## The slot of whoever has reached the goal, or -1.
func goal_winner() -> int:
	if goal:
		for p in tanks:
			if p.alive and goal_share(p) >= 0.9999:
				return p.c
	return -1


func _tick_goal(dt: float) -> void:
	if not goal:
		return
	goal_t = maxf(0.0, goal_t - dt)
	match goal.kind:
		"trophy": _tick_trophy()
		"ring": _tick_ring(dt)
		"gems": _tick_gems()
		"bells": _tick_bells()
	goal_rang.clear()


func _goal_point(p: Tank, at: Vector2, much := 1.0) -> void:
	p.got += much
	_event(Ev.GOAL, at, p.c, Goal.WON if goal_share(p) >= 0.9999 else Goal.SCORED, roundi(goal_share(p) * goal.need))


## Who is close enough to take what lies at `at`, the closest if there are more.
func _goal_reached(at: Vector2) -> Tank:
	var who: Tank = null
	var near := GOAL_REACH
	for p in tanks:
		var d: float = p.pos.distance_to(at) - p.s.r
		if p.grounded() and p.haunt <= 0.0 and d < near and not (p == goal_shy and goal_t > GOAL_LOST - GOAL_SHY):
			near = d
			who = p
	return who


func _tick_trophy() -> void:
	var p := goal_by
	if p and not tanks.has(p):
		goal_by = null
		goal_at = goal.at
		_event(Ev.GOAL, goal_at, 0, Goal.BACK)
		return
	if p:
		goal_hp = maxf(goal_hp, p.hp)
		if not p.alive or p.haunt > 0.0 or p.hp < goal_hp - GOAL_GRIP:
			goal_by = null
			goal_shy = p
			goal_t = GOAL_LOST
			goal_at = p.pos if _goal_lies(p.pos) else goal.at
			_event(Ev.GOAL, goal_at, p.c, Goal.DROPPED)
		elif p.pos.distance_to(goal_home(p)) < GOAL_HOME or tanks.any(func(q): return mates(p, q) and p.pos.distance_to(goal_home(q)) < GOAL_HOME):
			_goal_point(p, p.pos, goal.need)
		return
	if goal_at != goal.at and (goal_t <= 0.0 or not _goal_lies(goal_at)):
		goal_at = goal.at
		_event(Ev.GOAL, goal_at, 0, Goal.BACK)
	p = _goal_reached(goal_at)
	if p:
		goal_by = p
		goal_hp = p.hp
		goal_at = Vector2.INF
		_event(Ev.GOAL, p.pos, p.c, Goal.TAKEN)


## Where this tank brings the trophy: where it started, or beside it once there is lava.
func goal_home(p: Tank) -> Vector2:
	return goal_dry(p.home, lava)


static func goal_dry(at: Vector2, hot: float) -> Vector2:
	var edge := minf(hot + 20.0, H / 2.0 - 1.0) if hot > 0.0 else 0.0
	return at.clamp(Vector2(edge, edge), Vector2(W - edge, H - edge))


func _goal_lies(at: Vector2) -> bool:
	return lava + 15.0 < H / 2.0 and Rect2(0, 0, W, H).grow(-lava - 15.0).has_point(at) and not _over_gap(at, 10.0) and not live_walls(map, broken, t).any(func(w): return not w.train and w.touches(at, 14.0))


func _tick_ring(dt: float) -> void:
	if goal_by and (not tanks.has(goal_by) or not goal_by.alive or goal_by.haunt > 0.0):
		goal_by = null
	var inside := tanks.filter(func(p): return p.grounded() and p.haunt <= 0.0 and p.pos.distance_to(goal_at) < float(goal.r))
	goal_fought = inside.any(func(p): return inside.any(func(q): return q != p and not mates(p, q)))
	if goal_fought:
		return
	if inside and inside[0] != goal_by and not mates(inside[0], goal_by):
		goal_by = inside[0]
		_event(Ev.GOAL, goal_by.pos, goal_by.c, Goal.TAKEN)
	if not goal_by:
		return
	var was := floori(goal_share(goal_by) * goal.need)
	goal_by.got += dt
	if goal_share(goal_by) >= 0.9999:
		_event(Ev.GOAL, goal_by.pos, goal_by.c, Goal.WON, goal.need)
	elif floori(goal_share(goal_by) * goal.need) > was:
		_event(Ev.GOAL, goal_by.pos, goal_by.c, Goal.TICK, was + 1)


func _tick_gems() -> void:
	if goal_t > 0.0:
		return
	if not _goal_lies(goal_at):  # the lava has it
		_next_gem()
		return
	var p := _goal_reached(goal_at)
	if p:
		var at := goal_at
		_goal_point(p, at)
		_next_gem()


## The next gem comes down where two enemies are about equally far from it, but not on top of anyone.
func _next_gem() -> void:
	var best := INF
	var last := goal_at
	goal_at = goal.spots[0]
	for at: Vector2 in goal.spots:
		if at == last or not _goal_lies(at):
			continue
		var far := tanks.filter(func(p): return p.alive).map(func(p): return p.pos.distance_to(at))
		far.sort()
		var v := randf() * 60.0
		if far.size() > 1:
			v += far[1] - far[0] + maxf(0.0, 200.0 - far[0]) * 3.0
		if v < best:
			best = v
			goal_at = at
	goal_t = GEM_WAIT
	goal_shy = null
	_event(Ev.GOAL, goal_at, 0, Goal.NEXT)


func _tick_bells() -> void:
	for r in goal_rang:
		if r[0] != goal_lit or not tanks.has(r[1]):
			continue
		var bells: Array = goal.bells
		var at: Vector2 = Maps.every_solid(map)[r[0]].a
		goal_lit = bells[(bells.find(goal_lit) + 1) % bells.size()]
		_goal_point(r[1], at)
		if goal_winner() >= 0:
			return


## For the snapshot: x, y, who carries or holds it plus 1, which bell glows, whether a gem is still coming down, whether two fight for
## the ring, and for each tank its colour, how far its side is in 200ths, and where its home is.
func _goal_news() -> Array:
	if not goal or not ph in [Ph.COUNT, Ph.FIGHT, Ph.OVER]:
		return []
	var at := goal_at if goal_at != Vector2.INF else goal_by.pos if goal_by else Vector2.ZERO
	return [roundi(at.x), roundi(at.y), goal_by.c + 1 if goal_by else 0, goal_lit, int(goal_t > 0.0 and goal.kind == "gems"), int(goal_fought),
		tanks.map(func(p): return [p.c, roundi(goal_share(p) * 200.0), Maps.start_at(map, p.home) if goal.kind == "trophy" else 0])]
