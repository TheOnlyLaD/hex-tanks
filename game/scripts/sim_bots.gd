class_name SimBots
extends SimGoal
## How bots think, and how good they are. To make a level easier or harder, edit SKILLS.
##
## Bots only press the buttons a player has: drive, aim, cast, ward, hop. They never aim faster than their level allows,
## notice a new bolt only after their reaction time, and under Lights Out know only what is close to them, at every level.
## Anything here that looks at tanks, bolts or things on the floor has to ask _sees() first.

## react: seconds before a bolt is noticed. turn: aiming speed. shake: how far off the aim wanders, in radians.
## lead: how well it aims ahead of a moving tank, 0 to 1. dodge, ward, hop: chance to answer a bolt that way.
## think: seconds between driving decisions. trigger: share of the time it holds the button down. bank: shoots around corners.
## fooled: seconds a cardboard twin works. wits: how carefully it picks cards, 0 to 1.
## sense: how much of the time it uses the map, see sim_sense.gd.
const SKILLS: Array[Dictionary] = [
	{"name": "Easy", "react": 0.55, "turn": 3.2, "shake": 0.26, "lead": 0.25, "dodge": 0.25, "ward": 0.12, "hop": 0.1, "think": 0.42,
		"trigger": 0.45, "bank": false, "fooled": 6.0, "wits": 0.0, "sense": 0.0},
	{"name": "Normal", "react": 0.36, "turn": 5.0, "shake": 0.15, "lead": 0.6, "dodge": 0.55, "ward": 0.32, "hop": 0.25, "think": 0.28,
		"trigger": 0.7, "bank": false, "fooled": 4.0, "wits": 0.4, "sense": 0.55},
	{"name": "Hard", "react": 0.2, "turn": 8.5, "shake": 0.07, "lead": 0.95, "dodge": 0.9, "ward": 0.7, "hop": 0.55, "think": 0.15,
		"trigger": 0.95, "bank": true, "fooled": 2.0, "wits": 0.9, "sense": 1.0},
]
const CELL := 40.0            ## Size of a square when finding a way around walls.
const DARK := 260.0           ## How far bots see under Lights Out. The same as for players: see main.gd, where tanks farther off are hidden.
const GOAL_SHOT := 480.0      ## From how far away they shoot at a glowing bell.
const BANKS := 24             ## Directions tried for a shot off a wall, a few in each step.


## What one bot remembers between steps.
class Mind:
	var foe: Tank:            # null while it can't see anyone
		get: return _foe.get_ref() if _foe else null
		set(to): _foe = weakref(to) if to else null
	var _foe: WeakRef         # two tanks after each other would otherwise never be freed
	var look := 0.0           # seconds until it looks around again
	var body: Tank:           # where it thinks the foe is: the foe, or one of its doubles
		get: return _body.get_ref() if _body else null
		set(to): _body = weakref(to) if to else null
	var _body: WeakRef
	var body_t := 0.0         # seconds until it thinks again
	var guard_t := 0.0        # seconds a castle keeps its shield up
	var tricky := false       # is it using the map just now, see sim_sense.gd, and for how long
	var trick_t := 0.0
	var meddles := false      # rings bells for no reason
	var brink: Array[Vector2] = []  # which way the foe would have to go to fall, be run over, or worse
	var shoves := false       # is it about to push the foe over
	var spot := Vector2.INF   # something of the map to shoot at
	var quarry: Maps.Solid    # a wall this bulldozer wants to drive into
	var clear := false        # nothing between them, and a bolt fits through
	var cast_n := 0           # for the way it casts, see _holds_fire(): bolts so far, since its last rest, and how long that lasts
	var cast_in := 0
	var rest_t := 0.0
	var wants := true         # does it play for the goal of the map just now, and until when it stays that way
	var goal_t := 0.0
	var keen_t := 0.0         # seconds it still has a reason to cast
	var side := 1.0           # which way it circles
	var side_t := 0.0
	var way := Vector2.INF    # next corner on the way to a foe behind a wall, or to `hunt`
	var hunt := Vector2.INF   # in the dark: where a foe was last seen, where a bolt came from, or just a place to look
	var felt := 0.0           # when a foe last hurt it
	var charge := Vector2.ZERO  # x: does it ward the tank that is driving at it, y: does it hop
	var charge_t := 0.0       # seconds since that began
	var sure := {}            # bolt id -> x: does it dodge this one, y: does it ward, z: does it hop
	var prize := Vector2.INF  # the golden hat, when it lies where this bot can see it
	var beat := randf() * 4.0 # seconds it has been at it, for everything a style does in turns
	var far := -1.0           # how far away it wants to be right now, if that keeps changing
	var far_i := 0
	var far_t := 0.0
	var roam := Vector2.INF   # where a wanderer is going, and the next corner on the way there
	var roam_way := Vector2.INF
	var roam_t := 0.0
	var help := Vector2.INF   # in a boss fight: a friend in a parcel, or a crate to catch
	var bank := 0.0           # direction of a shot off a wall
	var bank_t := 0.0         # seconds that shot stays good
	var bank_i := 0
	var ball: Ball            # the one it cares about in Cauldron Ball, and the cauldron it wants that to go into
	var goal := Vector2.INF
	var round_no := -1
	var k := {}               # its level's numbers, changed by its style
	var level := -2           # which level those are for
	var style := {}           # see Rivals. Its plan for this part of the round changes it, see sim_sense.gd
	var plan := ""
	var plan_t := 0.0         # seconds until it gives the plan up
	var plan_hp := 0.0
	var anchor := Vector2.INF # the place it wants to hold instead of the middle
	var lunch := Vector2.INF  # the picnic it has made up its mind about: whether to shoot anyone there
	var truce := false
	var lunch_hp := 0.0


var _paths := {}              # tank size -> AStarGrid2D
var _paths_of := Vector2i(-1, -1)   # the map and broken walls they were made for


func level(p: Tank) -> int:
	return p.skill if p.skill > -2 else skill


func _think(p: Tank, dt: float, walls: Array, armed: bool) -> void:
	if level(p) == CLASSIC:
		_think_classic(p, dt, walls, armed)
		return
	var m := p.mind as Mind
	if not m or m.round_no != round_no:
		m = Mind.new()
		m.style = Rivals.LIST[p.rival].style if p.rival >= 0 else {}
		m.round_no = round_no
		m.side = [-1.0, 1.0].pick_random()
		m.look = randf() * 0.1
		p.mind = m
		_make_plan(p, m)
	if m.level != level(p):  # it can change in the middle of a match
		m.level = level(p)
		m.k = _in_style(SKILLS[m.level], m.style)
	var k := m.k
	m.look -= dt
	if m.look <= 0.0 or (m.foe and not (m.foe.alive and _spots(p, m.foe))):
		m.look = 0.1
		_look(p, m, walls)
		_look_around(p, m, walls)
	m.beat += dt
	m.charge_t += dt
	m.rest_t -= dt
	m.keen_t -= dt
	if p.casts != m.cast_n:
		m.cast_in += 1
		m.cast_n = p.casts
	_change_mood(m, dt)
	m.side_t -= dt
	if m.side_t < 0.0:
		m.side_t = randf_range(0.7, 2.2) / m.style.get("turns", 1.0)
		m.side = -m.side
	p.fire = false
	m.body_t -= dt
	if m.foe and m.foe.alive:
		if not m.body or m.body != m.foe and not m.foe.doubles.has(m.body):  # that one was a fake
			_guess(m, k)
		_learn(p, m, k)
		if not balls or not _play_ball(p, m, k, dt, armed):
			_aim(p, m, k, dt, walls, armed)
	elif balls:
		_play_ball(p, m, k, dt, armed)
	p.move_t -= dt
	if p.move_t < 0.0:
		p.move_t = k.think * randf_range(0.7, 1.3)
		p.move = _choose_way(p, m, k, walls) * (-1.0 if p.s.flip else 1.0)
	if armed and p.air <= 0.0:
		_react(p, m, k)


## Some rivals don't always want to be equally far away: they go through a list, or pick from it with "whim".
static func _change_mood(m: Mind, dt: float) -> void:
	m.roam_t -= dt
	m.far_t -= dt
	if m.far_t > 0.0 or not m.style.has("ranges"):
		return
	var all: Array = m.style.ranges
	m.far_i = randi() % all.size() if m.style.get("whim", false) else (m.far_i + 1) % all.size()
	m.far = all[m.far_i][0]
	m.far_t = all[m.far_i][1] * randf_range(0.8, 1.2)


## Something done in turns: true during the first of the two times, in seconds.
static func _on_beat(m: Mind, what: String) -> bool:
	if not m.style.has(what):
		return true
	return fmod(m.beat, m.style[what][0] + m.style[what][1]) < m.style[what][0]


## What a level's numbers become for a rival. Seeing and reacting stay the same.
static func _in_style(skill_level: Dictionary, style: Dictionary) -> Dictionary:
	if style.is_empty():
		return skill_level
	var k := skill_level.duplicate()
	for what in ["dodge", "ward", "hop", "trigger"]:
		k[what] = clampf(k[what] * style.get(what, 1.0), 0.0, 1.0)
	k.shake *= style.get("shake", 1.0)
	k.lead = minf(1.0, k.lead * style.get("lead", 1.0))
	k.bank = k.bank or style.get("bank", false) and k.wits > 0.0
	return k


## Whether this bot can know about something at `at`. Walls don't hide things: players look down on the arena.
func _sees(p: Tank, at: Vector2) -> bool:
	return not has("fog") or p.pos.distance_squared_to(at) < DARK * DARK


## The same for a tank, which may be invisible.
func _spots(p: Tank, q: Tank) -> bool:
	return _sees(p, q.pos) and (mates(p, q) or not unseen(q, p.pos))


## Which of a foe and its doubles is real? Better bots are right a little more often than chance.
func _guess(m: Mind, k: Dictionary) -> void:
	var fakes := m.foe.doubles
	m.body = m.foe if fakes.is_empty() or randf() < 1.0 / (fakes.size() + 1) + k.wits * 0.1 else fakes.pick_random()
	m.body_t = randf_range(1.5, 3.0) if fakes else 0.5


## Doubles only cast fakes. Whoever is hit by a real bolt may look where it came from, and then knows better for a while.
func _learn(p: Tank, m: Mind, k: Dictionary) -> void:
	if p.shoved_t == m.felt or p.shover != m.foe:
		return
	m.felt = p.shoved_t
	if m.foe.doubles and randf() < 0.25 + 0.6 * k.wits:
		m.body = m.foe
		m.body_t = randf_range(1.5, 3.0)


## Who believed in one now believes in what stands there.
func _mixed_up(p: Tank, d: Tank) -> void:
	for q in tanks:
		var m := q.mind as Mind
		if m and m.body == p:
			m.body = d
		elif m and m.body == d:
			m.body = p


## The nearest wall that would give rubble.
func _find_quarry(p: Tank, walls: Array) -> Maps.Solid:
	var out: Maps.Solid = null
	var best := 420.0
	for w: Maps.Solid in walls:
		var far := w.middle().distance_to(p.pos)
		if far < best and breakable(w, broken) and not _gap_between(p.pos, w.middle()):
			best = far
			out = w
	return out


## Picks who to go for, and checks what is in between.
func _look(p: Tank, m: Mind, walls: Array) -> void:
	var best := INF
	var old := m.foe
	var k_wits: float = m.k.wits
	var team := _team(p)
	m.foe = null
	for q in tanks:
		if q == p or not q.alive or mates(p, q) or not _spots(p, q):
			continue
		var v := q.pos.distance_to(p.pos) + (q.hp * 1.2 if q.haunt <= 0.0 else -160.0 * k_wits) - (90.0 if q == old else 0.0) - (600.0 if q.hat else 0.0) - _tempting(p, q) - _goal_foe(p, q)
		match m.style.get("aims", ""):
			"weak": v += q.hp * 4.0
			"leader": v -= q.wins * 130.0
			"grudge": v -= 350.0 if q == p.shover and t - p.shoved_t < 6.0 else 0.0
		if _open(p.pos, q.pos, 2.0, walls):
			v -= 150.0
		for mate: Tank in team:  # two against one
			if _aims_at(mate, q):
				v -= 60.0 + 120.0 * k_wits
		if v < best:
			best = v
			m.foe = q
	m.clear = false
	for id in m.sure.keys().slice(0, maxi(0, m.sure.size() - 60)):
		m.sure.erase(id)
	m.prize = hat_at if hat_at != Vector2.INF and _sees(p, hat_at) else Vector2.INF
	if goal:
		_mind_the_goal(p, m)
	_go_and_help(p, m)
	if balls:
		_mind_the_ball(p, m)
	if m.foe:
		if m.foe != old or m.body_t <= 0.0 or not m.body:
			_guess(m, m.k)
		var at := m.body.pos
		m.hunt = at
		m.clear = _open(p.pos, at, p.s.br, walls)
		m.way = Vector2.INF if _open(p.pos, at, p.s.r, walls) and not _gap_between(p.pos, at, p) else _next_corner(p, at)
	elif m.prize == Vector2.INF and not p.hat:
		_search(p, m)
	if m.style.get("roam", false):
		if m.roam == Vector2.INF or m.roam_t < 0.0 or p.pos.distance_to(m.roam) < 80.0:
			var edge := lava + 90.0
			m.roam = Vector2(randf_range(edge, maxf(edge, W - edge)), randf_range(edge, maxf(edge, H - edge)))
			if m.style.get("rounds", false):  # along the edge, always the same way
				var way := (p.pos - Vector2(W, H) / 2.0) / Vector2(W, H)
				m.roam = Vector2(W, H) / 2.0 + Vector2.from_angle(way.angle() + 0.9 * m.style.rounds) * Vector2(W, H) * 0.44
				m.roam = m.roam.clamp(Vector2(edge, edge), Vector2(W - edge, H - edge))
			m.roam_t = 5.0
		m.roam_way = _next_corner(p, m.roam)
	elif m.style.get("hides", false) and m.foe:
		_find_cover(p, m, walls)
	m.quarry = null
	if p.haunt > 0.0:  # straight there, through everything
		m.way = Vector2.INF
		m.roam_way = Vector2.INF
		return
	if p.s.dozer and p.rubble < 2 and not p.hat and m.prize == Vector2.INF and not (m.foe and m.foe.pos.distance_to(p.pos) < 130.0):
		m.quarry = _find_quarry(p, walls)
		if m.quarry:
			m.way = m.quarry.middle()
	m.help = _where_to_help(p)
	if m.help != Vector2.INF:
		m.way = m.help if _open(p.pos, m.help, p.s.r, walls) and not _gap_between(p.pos, m.help) else _next_corner(p, m.help)
	if p.hat:  # nothing to fetch: stay out of trouble
		m.way = Vector2.INF
	elif m.prize != Vector2.INF:
		var straight := _open(p.pos, m.prize, p.s.r, walls) and not _gap_between(p.pos, m.prize)
		m.way = m.prize if straight else _next_corner(p, m.prize)


## A friend in a parcel this bot can cut open from here with a bolt, or null. It takes a moment to notice, and not every bot thinks of it.
func _parcel_to_open(p: Tank, k: Dictionary, walls: Array) -> Tank:
	if boss < 0 or p.haunt > 0.0 or p.parcel > 0.0 or k.wits < 0.3:
		return null
	for q in tanks:
		if q != p and q.alive and q.parcel > 0.0 and q.parcel < Modes.HUNT.wrapped - 0.3 - k.react and mates(p, q) and _sees(p, q.pos) \
				and _open(p.pos, q.pos, p.s.br, walls):
			return q
	return null


## The boss's giant snowball if this bot can shoot at it from here, or null.
func _snow_to_stop(p: Tank, k: Dictionary, walls: Array) -> Bolt:
	if boss < 0 or p.c == boss or p.haunt > 0.0 or p.parcel > 0.0 or k.wits < 0.3 or not Modes.boss_mode(mode):
		return null
	for b in bolts:
		if b.s.get("snow", 0) and not mates(p, b.o) and b.o != p and b.age > 0.2 + k.react and _sees(p, b.pos) and _open(p.pos, b.pos, p.s.br, walls):
			return b
	return null


## The gnomes the hunters have to break now, see sim_hunt.gd.
func _gang_left() -> Array:
	return []


## Where a hunter is needed most, or INF: at a friend in a parcel if nobody else is closer, or under a crate until two are there.
func _where_to_help(p: Tank) -> Vector2:
	if boss < 0 or p.c == boss or p.parcel > 0.0 or p.haunt > 0.0 or not Modes.boss_mode(mode):
		return Vector2.INF
	var spots := []
	if hunt and hunt.kind == Team.CRATE:
		spots.append([hunt.pos, 3])
	for q in tanks:
		if q.alive and q.parcel > 0.0 and q != p:
			spots.append([q.pos, 1])
	for g in _gang_left():  # everybody to another one
		spots.append([g.pos, 1])
	for spot in spots:
		var ahead := tanks.filter(func(q): return q != p and q.c != boss and q.alive and q.parcel <= 0.0 and q.pos.distance_squared_to(spot[0]) < p.pos.distance_squared_to(spot[0]))
		if ahead.size() < spot[1] and _sees(p, spot[0]):
			return spot[0]
	return Vector2.INF


## A fizzled teammate's hat is worth fetching like the golden one, unless an enemy is all but standing on it and this bot is weak.
func _go_and_help(p: Tank, m: Mind) -> void:
	if p.haunt > 0.0 or p.hat:
		return
	for q in tanks:
		if not q.down or not mates(p, q) or not _sees(p, q.pos):
			continue
		var guarded := tanks.any(func(o): return o.alive and not mates(p, o) and o != p and _spots(p, o) and o.pos.distance_to(q.pos) < 170.0)
		if not guarded or twisted("rescue") and m.k.wits > 0.0 or p.hp > p.s.hp * 0.6 or q.saved > 0.5:
			m.prize = q.pos


## Whether this bot plays for the goal of the map just now, or fights like anywhere else. It makes up its mind every few seconds, and some
## rivals care more than others, see "goals" in Rivals. Once somebody needs only one more step everybody cares.
func _wants_goal(p: Tank, m: Mind) -> bool:
	if goal_by == p and goal.kind == "trophy" or tanks.any(func(q): return q.alive and _nearly_there(q)):
		return true
	if t > m.goal_t:
		m.goal_t = t + randf_range(2.5, 4.5)
		var likes: Dictionary = Rivals.LIST[p.rival].get("goals", {}) if p.rival >= 0 else {}
		m.wants = randf() < lerpf(0.5, 0.95, m.k.wits) * (1.7 - m.k.wits if goal.kind == "bells" else 1.0) * float(likes.get(goal.kind, likes.get("any", 1.0)))
	return m.wants


## Whether one step more wins this tank the round.
func _nearly_there(q: Tank) -> bool:
	if goal.kind == "pinata":  # which counts health
		return goal_share(q) >= 0.7
	return goal_by == q if goal.kind == "trophy" else goal_share(q) >= 1.0 - 1.01 / float(goal.need)


## On a map with a goal of its own: where to drive for it, if that is worth it now. Bells are shot at, see _goal_spot().
func _mind_the_goal(p: Tank, m: Mind) -> void:
	if p.haunt > 0.0 or not _wants_goal(p, m):
		return
	match goal.kind:
		"trophy":
			if goal_by == p:
				m.prize = goal_home(p)
			elif goal_by and not mates(p, goal_by):  # between the carrier and its home, if this bot can still get there
				var home := goal_home(goal_by)
				var left := goal_by.pos.distance_to(home)
				if _spots(p, goal_by) and p.pos.distance_to(home) < left + 60.0:
					m.prize = home.move_toward(goal_by.pos, minf(left * 0.5, 190.0))
			elif goal_at != Vector2.INF and _sees(p, goal_at) and not (p == goal_shy and goal_t > GOAL_LOST - GOAL_SHY) and not tanks.any(func(q): return mates(p, q) and q.pos.distance_to(goal_at) < p.pos.distance_to(goal_at)):
				m.prize = goal_at
		"ring":
			if goal_by == p or mates(p, goal_by) or p.hp < p.s.hp * 0.3 and goal_by and not _nearly_there(goal_by):
				return
			var guard: Tank = null
			for q in tanks:
				if q != p and q.alive and not mates(p, q) and q.grounded() and _spots(p, q) and q.pos.distance_to(goal_at) < float(goal.r) + 10.0:
					guard = q
			# With an enemy in there it can't change hands. Going in as well only stops the clock, so it waits at the edge and shoots.
			if guard and m.k.wits > 0.0 and not (goal_by and _nearly_there(goal_by)):
				if p.pos.distance_to(goal_at) < float(goal.r) + 150.0:
					m.prize = goal_at + goal_at.direction_to(p.pos if p.pos != goal_at else p.pos + Vector2.UP).rotated(0.35 * m.side) * (float(goal.r) + 95.0)
				return
			m.prize = goal_at
		"gems":
			var close := tanks.any(func(q): return q.alive and _nearly_there(q))
			var far := p.pos.distance_to(goal_at) * (1.0 if close else 0.75)
			if _sees(p, goal_at) and not tanks.any(func(q): return q != p and q.alive and _spots(p, q) and q.pos.distance_to(goal_at) < far and (mates(p, q) or not close)):
				m.prize = goal_at
		"tour", "race":
			m.prize = _next_spot(p)
			if m.k.wits > 0.0 and not _nearly_there(p):  # in the way of whoever has only one left
				for q in tanks:
					if q != p and q.alive and not mates(p, q) and _nearly_there(q) and _spots(p, q):
						var last := _next_spot(q)
						var left := q.pos.distance_to(last)
						if p.pos.distance_to(last) < left + 60.0:
							m.prize = last.move_toward(q.pos, minf(left * 0.5, 150.0))
		"bells":
			var at := _lit_at()
			if p.pos.distance_to(at) > GOAL_SHOT or not _open(p.pos, at.move_toward(p.pos, 45.0), p.s.br, live_walls(map, broken, t)):
				m.prize = at + (at.direction_to(p.pos) if at != p.pos else Vector2.UP) * 90.0


## A place on a tour or the next gate, whichever is closest.
func _next_spot(p: Tank) -> Vector2:
	var best := Vector2.INF
	for i in goal.spots.size():
		if goal_left(p) >> i & 1 and (best == Vector2.INF or p.pos.distance_squared_to(goal_spot(i)) < p.pos.distance_squared_to(best)):
			best = goal_spot(i)
	return best


## How much more somebody is worth a shot because of the goal: whoever carries the trophy, holds the ring or is nearly there.
func _goal_foe(p: Tank, q: Tank) -> float:
	if not goal:
		return 0.0
	var keen: bool = (p.mind as Mind).wants
	if goal.kind == "trophy":
		return (600.0 if keen else 300.0) if q == goal_by else 0.0
	if goal.kind == "ring" and keen and goal_by != p and q.pos.distance_to(goal_at) < float(goal.r) + 10.0:
		return 250.0
	return 200.0 if keen and _nearly_there(q) else 0.0


func _lit_at() -> Vector2:
	return Maps.every_solid(map)[goal_lit].a


## The bell that glows, if this bot can hit it from here and has a moment, or INF.
func _goal_spot(p: Tank, m: Mind, walls: Array) -> Vector2:
	if goal and goal.kind in ["paint", "pinata"]:
		return _goal_shot(p, m, walls)
	if not goal or goal.kind != "bells" or p.haunt > 0.0 or not _wants_goal(p, m) or t < wall_hp.get(goal_lit, 0.0) - 0.2:
		return Vector2.INF
	var at := _lit_at()
	if p.pos.distance_to(at) > GOAL_SHOT or not _sees(p, at) or not _open(p.pos, at.move_toward(p.pos, 45.0), p.s.br, walls):
		return Vector2.INF
	if m.foe and m.clear and m.foe.pos.distance_to(p.pos) < 150.0 and m.k.wits < 0.5:
		return Vector2.INF
	return at


## A bumper that isn't in its colour yet, or the pinata.
func _goal_shot(p: Tank, m: Mind, walls: Array) -> Vector2:
	if p.haunt > 0.0 or not _wants_goal(p, m) or m.foe and m.clear and m.foe.pos.distance_to(p.pos) < 190.0:
		return Vector2.INF
	var best := Vector2.INF
	var least := INF
	for i: int in goal.bumpers if goal.kind == "paint" else [goal.piece]:
		var w: Maps.Solid = Maps.every_solid(map)[i]
		var whose: Tank = goal_paint.get(i)
		var at := w.middle()
		if whose and (whose == p or mates(p, whose)) or p.pos.distance_to(at) > GOAL_SHOT or not _sees(p, at):
			continue
		var far: float = p.pos.distance_to(at) - (400.0 * goal_share(whose) * m.k.wits if whose else 0.0)  # rather one of whoever has most of them
		if far < least and _open(p.pos, at, p.s.br, walls.filter(func(o): return o.i != i)):
			least = far
			best = at
	return best


## Cauldron Ball: between the ball and its own cauldron while that is in danger, otherwise behind the ball, on the side from which
## it can be sent into somebody else's.
func _mind_the_ball(p: Tank, m: Mind) -> void:
	var home := SimBall.corner(p.pot)
	var best := -INF
	m.ball = null
	for b in balls:
		if b.wait > 0.0 or not _sees(p, b.pos):
			continue
		var danger := 0.0 if p.spills >= Modes.BALL.spills else 700.0 - (b.pos + b.vel * 0.5).distance_to(home)
		if danger - b.pos.distance_to(p.pos) * 0.4 > best:
			best = danger - b.pos.distance_to(p.pos) * 0.4
			m.ball = b
	if not m.ball or p.haunt > 0.0:
		return
	var at := m.ball.pos
	m.goal = Vector2.INF
	var top := -INF
	for q in tanks:  # the cauldron it is easiest to hit from here, rather one that is nearly closed
		if q == p or mates(p, q) or q.spills >= Modes.BALL.spills:
			continue
		var pot := SimBall.corner(q.pot)
		var v := p.pos.direction_to(at).dot(at.direction_to(pot)) * 260.0 - at.distance_to(pot) * 0.5 + q.spills * 90.0
		if v > top:
			top = v
			m.goal = pot
	if p.spills < Modes.BALL.spills and (at + m.ball.vel * 0.6).distance_to(home) < 430.0:
		m.prize = home + (at - home).normalized() * maxf(SimBall.POT + 35.0, at.distance_to(home) - 110.0)
		if p.pos.distance_to(home) > at.distance_to(home) - 20.0:  # on the wrong side: around the ball, not into it
			var side := home.direction_to(at).orthogonal()
			m.prize = at + side * (95.0 if side.dot(p.pos - at) > 0.0 else -95.0) + at.direction_to(home) * 40.0
	elif m.goal != Vector2.INF:
		m.prize = at + m.goal.direction_to(at) * 120.0
	if m.prize != Vector2.INF:
		m.prize = m.prize.clamp(Vector2(45, 45), Vector2(W - 45, H - 45))


## What it is worth to this tank that a ball rolls off like that: above 0 if it gets into somebody else's cauldron, below 0 if it
## gets into its own or a teammate's.
func _good_kick(p: Tank, b: Ball, vel: Vector2) -> float:
	var way := vel.normalized()
	var rolls := vel.length() / SimBall.DRAG * 0.8
	for q in tanks:
		if q.pot < 0 or q.spills >= Modes.BALL.spills:
			continue
		var to := SimBall.corner(q.pot) - b.pos
		var ahead := to.dot(way)
		var own := q == p or mates(p, q)
		if ahead > 0.0 and ahead < rolls + SimBall.POT and absf(to.cross(way)) < SimBall.POT * (1.15 if own else 0.85):
			return -1.0 if own else 0.6 + 0.2 * q.spills
	return 0.0


## Whether a bolt cast now would send a ball that is in the way into its own cauldron.
func _own_goal(p: Tank) -> bool:
	var way := Vector2.from_angle(p.aim)
	for b in balls:
		var to := b.pos + b.vel * minf(1.0, b.pos.distance_to(p.pos) / maxf(80.0, p.s.bs)) - p.pos
		if b.wait <= 0.0 and to.dot(way) > 0.0 and absf(to.cross(way)) < SimBall.SIZE + p.s.br + 15.0 and _sees(p, b.pos) \
				and _good_kick(p, b, b.vel + way * p.s.dmg * SimBall.PUSH) < 0.0:
			return true
	return false


## Whether a ward now would throw a ball the right way (above 0) or into its own cauldron (below 0).
func _ward_kick(p: Tank) -> float:
	for b in balls:
		if b.wait <= 0.0 and b.pos.distance_to(p.pos) < p.s.r + SimBall.SIZE + 20.0 and _sees(p, b.pos):
			var kick := _good_kick(p, b, p.pos.direction_to(b.pos) * 460.0)
			return kick if kick != 0.0 else 0.5 if _good_kick(p, b, b.vel) < 0.0 else 0.0
	return 0.0


## What driving to `at` does to the balls close by: this tank pushes them ahead of it, or stops one that comes for its cauldron.
func _dribble(p: Tank, at: Vector2, k: Dictionary) -> float:
	var v := 0.0
	for b in balls:
		var there := b.pos + b.vel * 0.2
		var reach: float = p.s.r + SimBall.SIZE + 6.0
		if b.wait > 0.0 or not _sees(p, b.pos):
			continue
		var touch := 0.0 if there.distance_to(p.pos) < reach else Geometry2D.segment_intersects_circle(p.pos, at, there, reach)
		if touch < 0.0:
			continue
		var n := p.pos.lerp(at, touch).direction_to(there)
		var hard := maxf(0.0, (p.pos.direction_to(at) * p.s.spd - b.vel).dot(n)) * 1.45
		if hard > 0.0:
			v += (_good_kick(p, b, b.vel + n * hard) - _good_kick(p, b, b.vel)) * 60.0
			var home := SimBall.corner(p.pot)
			if p.spills < Modes.BALL.spills:
				v -= n.dot(there.direction_to(home)) * hard * clampf(1.3 - there.distance_to(home) / 700.0, 0.0, 1.0) * lerpf(0.5, 1.0, k.wits)
	return v


## Aims at the ball instead of a tank when a bolt would send it the right way. Returns whether it does.
func _play_ball(p: Tank, m: Mind, k: Dictionary, dt: float, armed: bool) -> bool:
	if not m.ball or m.ball.wait > 0.0 or p.haunt > 0.0 or not _sees(p, m.ball.pos):
		return false
	var far := p.pos.distance_to(m.ball.pos)
	var at: Vector2 = m.ball.pos + m.ball.vel * k.lead * minf(0.8, far / maxf(80.0, _pace(p.s, far)))
	var way := p.pos.direction_to(at)
	var home := SimBall.corner(p.pot)
	var mine := p.spills < Modes.BALL.spills and at.distance_to(home) < 430.0
	var good := way.dot(home.direction_to(at)) if mine else way.dot(at.direction_to(m.goal)) if m.goal != Vector2.INF else -1.0
	var kick := _good_kick(p, m.ball, m.ball.vel + way * p.s.dmg * SimBall.PUSH)
	if kick < 0.0 or kick == 0.0 and good < (0.25 if mine else 0.72) or far > 620.0 or m.foe and not mine and m.foe.pos.distance_to(p.pos) < 150.0:
		return false
	p.wobble = p.wobble * (1.0 - 1.5 * dt) + randfn(0.0, k.shake * 1.75) * sqrt(dt)
	var want := way.angle() + p.wobble
	p.far = far
	p.want_aim = rotate_toward(p.want_aim, want, k.turn * dt)
	p.fire = armed and absf(angle_difference(p.want_aim, want)) < maxf(0.08, SimBall.SIZE / maxf(far, 1.0)) and (k.trigger >= 1.0 or sin(t * 2.0 + p.c * 2.0) * 0.5 + 0.5 < k.trigger)
	return true


## The nearest of a few places that its foe can't shoot at. Kept while it stays good.
func _find_cover(p: Tank, m: Mind, walls: Array) -> void:
	var foe := m.foe.pos
	if m.roam == Vector2.INF or m.roam_t < 0.0 or _open(m.roam, foe, 2.0, walls):
		var g := _grid(p.s.r)
		var best := INF
		m.roam = Vector2.INF
		for i in 14:
			var at := _keep_in(p.pos + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 340.0), p.s.r + lava + 20.0, false)
			var far := at.distance_to(p.pos) + maxf(0.0, 220.0 - at.distance_to(foe)) * 2.0
			if far < best and not g.is_point_solid(_free_cell(g, at).max(Vector2i.ZERO)) and not walls.any(func(w): return w.touches(at, p.s.r)) and not _open(at, foe, 2.0, walls):
				best = far
				m.roam = at
		m.roam_t = 2.0
	m.roam_way = Vector2.INF if m.roam == Vector2.INF else _next_corner(p, m.roam)


## Nobody in sight: goes where it last knew of someone, then from place to place.
func _search(p: Tank, m: Mind) -> void:
	var edge := lava + 90.0
	var room := Rect2(edge, edge, maxf(1.0, W - 2.0 * edge), maxf(1.0, H - 2.0 * edge))
	if m.hunt == Vector2.INF or p.pos.distance_to(m.hunt) < 80.0 or randf() < 0.01:
		m.hunt = room.position + Vector2(randf(), randf()) * room.size
		if Modes.hat_mode(mode) and randf() < 0.5:  # a dropped hat goes back to where hats start on this map
			m.hunt = Maps.goals(map).pick_random()
	m.hunt = m.hunt.clamp(room.position, room.end)
	m.way = _next_corner(p, m.hunt)


# --- teammates ---

## The teammates it knows of, people and bots alike. Everyone who fights the same boss is one.
func _team(p: Tank) -> Array:
	return tanks.filter(func(q): return q.alive and q.haunt <= 0.0 and mates(p, q) and _sees(p, q.pos))


## Whether `mate` points its wand at `q`, as anybody can see.
static func _aims_at(mate: Tank, q: Tank) -> bool:
	return absf(angle_difference(mate.aim, mate.pos.angle_to_point(q.pos))) < 0.2


## How much standing at `at` bothers teammates: in front of their wands, or on the same side of the foe, where one dodge avoids
## both of them.
func _in_their_way(team: Array, at: Vector2, foe: Vector2) -> float:
	var out := 0.0
	for mate: Tank in team:
		var to := at - mate.pos
		var ahead := to.dot(Vector2.from_angle(mate.aim))
		if ahead > 0.0 and ahead < (420.0 if foe == Vector2.INF else mate.pos.distance_to(foe)):
			out += maxf(0.0, 50.0 - absf(to.cross(Vector2.from_angle(mate.aim)))) * 1.2
		if foe != Vector2.INF:
			out += maxf(0.0, foe.direction_to(at).dot(foe.direction_to(mate.pos))) * 45.0
	return out


## Whether a bolt cast now meets a teammate who keeps driving the same way, up to `far` from here.
func _would_hit(p: Tank, mate: Tank, speed: float, far: float) -> bool:
	var gap := mate.pos - p.pos
	var rel := Vector2.from_angle(p.aim) * speed - mate.vel
	var when := clampf(gap.dot(rel) / maxf(1.0, rel.length_squared()), 0.0, far / speed)
	return (gap - rel * when).length() < mate.s.r + p.s.br + 14.0


# --- aiming ---

func _aim(p: Tank, m: Mind, k: Dictionary, dt: float, walls: Array, armed: bool) -> void:
	var foe := m.foe
	var body := m.body
	var at := body.pos
	var vel := body.vel + _carried(m) if body.air <= 0.0 else body.hop_vel
	for d in twins:  # a cardboard twin that is closer fools it for a while
		if d.o != p and not mates(p, d.o) and _sees(p, d.pos) and 6.0 - d.t < k.fooled and d.pos.distance_to(p.pos) < at.distance_to(p.pos) + 40.0:
			at = d.pos
			vel = Vector2.ZERO
	var fd := p.pos.distance_to(at)
	p.wobble = p.wobble * (1.0 - 1.5 * dt) + randfn(0.0, k.shake * 1.75) * sqrt(dt)
	var speed := maxf(80.0, _pace(p.s, fd))
	var ahead: Vector2 = at + vel * k.lead * _flight(p.pos, at, vel, speed)
	var want := p.pos.angle_to_point(ahead)
	var shoot: bool = m.clear or p.s.ghost
	p.far = p.pos.distance_to(ahead)
	if p.s.shed:
		shoot = _flowers_reach(p, at, shoot, walls)
	var showing_off: bool = m.style.has("trick") and fmod(m.beat, 4.0) < float(m.style.trick)
	if (not shoot or showing_off) and k.bank and p.s.bounce > 0 and not has("wrap"):
		_find_bank(p, m, dt, at, walls)
		if m.bank_t > 0.0:
			want = m.bank
			shoot = true
	if m.spot != Vector2.INF:
		want = p.pos.angle_to_point(m.spot)
		fd = p.pos.distance_to(m.spot)
		p.far = fd
		shoot = true
	var sprays: bool = m.style.get("sprays", false) and _loops(p, m)
	if sprays:
		want = p.want_aim + 1.0
	var tied := _parcel_to_open(p, k, walls)
	var snow: Bolt = null if tied else _snow_to_stop(p, k, walls)
	var heals: bool = p.s.bless and not p.s.unholy and (p.casts + 1) % 4 == 0
	if tied:  # a bolt opens it at once
		want = p.pos.angle_to_point(tied.pos)
		fd = p.pos.distance_to(tied.pos)
		p.far = fd
		shoot = true
	elif snow:
		want = p.pos.angle_to_point(snow.pos)
		fd = p.pos.distance_to(snow.pos)
		p.far = fd
		shoot = true
	elif heals and k.wits > 0.5 and fd > 90.0:  # this one would heal: throw it away, or at a hurt teammate
		want += 2.2 * m.side
		for q in tanks:
			if q.alive and mates(p, q) and _sees(p, q.pos) and q.hp < q.s.hp * 0.8:
				want = p.pos.angle_to_point(q.pos)
		shoot = true
	want += p.wobble
	p.want_aim = rotate_toward(p.want_aim, want, k.turn * dt)
	var close_enough := maxf(0.06, ((tied if tied else foe).s.r + p.s.br) / maxf(fd, 1.0))
	p.fire = armed and (shoot or p.s.disco or p.s.orbit or p.s.sticky) and absf(angle_difference(p.want_aim, want)) < close_enough
	if _keeps_truce(p, m) or balls and _own_goal(p):
		p.fire = false
	if sprays and not p.s.boom and _team(p).is_empty():
		p.fire = armed
		return
	if not p.fire or tied:
		return
	if fd > m.style.get("quiet", INF) and not m.brink and p.hp > p.s.hp * 0.8:  # doesn't give itself away before it has to
		p.fire = false
	if p.star and twisted("first") and fd > 330.0 and k.wits > 0.3:  # saves the hard one for when it can't miss
		p.fire = false
	if not _on_beat(m, "burst") or _holds_fire(p, m, fd):
		p.fire = false
	if p.haunt > 0.0:  # no time to lose
		return
	if k.trigger < 1.0 and not m.style.has("burst") and not m.style.has("shots") and sin(t * 2.0 + p.c * 2.0) * 0.5 + 0.5 > k.trigger \
			and _over_the_edge(m, p.pos.direction_to(at)) < 0.5:  # no hesitating when that would knock it off something
		p.fire = false
	if p.s.charge and _wound(p) < 0.95 and fd > 150.0 and k.wits > 0.0:
		p.fire = false
	if p.s.boom > 0.0 and not p.s.orbit and fd < p.s.boom + p.s.r and k.wits > 0.0 and foe.hp > p.s.dmg:
		p.fire = false  # it would be standing in its own fire
	if foe.ward > 0.0 and k.wits > 0.8 or guards(foe, p.pos - foe.pos) and k.wits > 0.3:
		p.fire = false
	if p.s.boom > 0.0 and _team(p).any(func(q): return q.pos.distance_to(at) < p.s.boom + q.s.r):
		p.fire = false  # a teammate is standing where it would go off
	if not heals and _team(p).any(func(q): return _would_hit(p, q, speed, fd + 160.0)):
		p.fire = false


## Whether its way of fighting tells it to wait with the next cast. This is what people can learn about a rival and make use of.
func _holds_fire(p: Tank, m: Mind, far: float) -> bool:
	var style := m.style
	if p.s.daze and m.foe and m.foe.fumble > 0.0 and m.foe.slow > 0.0 and far < 260.0 and m.k.wits > 0.0:  # just pulled in: now or never
		return false
	if m.foe and m.foe.hat:  # whoever wears the golden hat gets no rest
		return far > maxf(300.0, style.get("reach", INF))
	if style.has("shots") and m.cast_in >= style.shots[0]:  # a few bolts, then a rest
		m.cast_in = 0
		m.rest_t = style.shots[1] * randf_range(0.85, 1.15)
	if style.has("answers") and (p.ward > 0.0 or t - p.shoved_t < 0.25):
		m.keen_t = style.answers
		m.rest_t = 0.0
	if style.has("lands") and p.air > 0.0:
		m.keen_t = style.lands
	if m.keen_t > 0.0:
		return false
	return m.rest_t > 0.0 or far > style.get("reach", INF) \
		or style.get("stands", false) and far > 170.0 and _on_beat(m, "steps")


## How fast a bolt goes on average over its first `far`. Only bolts that speed up differ from their first speed.
static func _pace(s: Dictionary, far: float) -> float:
	if not s.rush:
		return s.bs
	var more: float = s.bs * s.rush
	return minf(SimBolts.RUSH, far * more / maxf(1.0, sqrt(s.bs * s.bs + 2.0 * more * far) - s.bs))


## Seconds until a bolt cast now meets a tank that keeps going the same way.
func _flight(from: Vector2, at: Vector2, vel: Vector2, speed: float) -> float:
	var time := from.distance_to(at) / speed
	for i in 3:
		time = from.distance_to(at + vel * time) / speed
	return minf(time, 1.2)


## Tries a few directions in each step for a bolt that reaches `at` after hitting a wall.
func _find_bank(p: Tank, m: Mind, dt: float, at: Vector2, walls: Array) -> void:
	m.bank_t -= dt
	for i in 3:
		m.bank_i = (m.bank_i + 1) % BANKS
		var a := (m.bank_i + randf()) * TAU / BANKS
		if _bank_hits(p, a, at, walls):
			m.bank = a
			m.bank_t = 0.45
			return


func _bank_hits(p: Tank, a: float, at: Vector2, walls: Array) -> bool:
	var pos := p.pos
	var way := Vector2.from_angle(a)
	var left: float = minf(1100.0, p.s.bs * p.s.life)
	var r: float = p.s.br
	for leg in mini(3, p.s.bounce + 1):
		var stop := left
		var n := Vector2.ZERO
		for ax in 2:  # the edges of the arena
			if absf(way[ax]) > 0.001:
				var to: float = (((W if ax == 0 else H) - r if way[ax] > 0.0 else r) - pos[ax]) / way[ax]
				if to < stop:
					stop = maxf(0.0, to)
					n = Vector2(-signf(way.x), 0) if ax == 0 else Vector2(0, -signf(way.y))
		for w: Maps.Solid in walls:
			if w.is_round or w.moves:
				var on := Geometry2D.get_closest_points_between_segments(pos, pos + way * stop, w.a, w.b) if w.is_round else PackedVector2Array()
				if w.moves or on[0].distance_to(on[1]) < w.r + r:
					if w.is_round:
						return false  # too hard to predict
				if w.is_round:
					continue
			var box := w.rect.grow(r)
			var near := -INF
			var far := INF
			var face := 0
			for ax in 2:
				if absf(way[ax]) < 0.001:
					if pos[ax] < box.position[ax] or pos[ax] > box.end[ax]:
						far = -INF
					continue
				var one := (box.position[ax] - pos[ax]) / way[ax]
				var two := (box.end[ax] - pos[ax]) / way[ax]
				if minf(one, two) > near:
					near = minf(one, two)
					face = ax
				far = minf(far, maxf(one, two))
			if near < far and near >= 0.0 and near < stop:
				stop = near
				n = Vector2(-signf(way.x), 0) if face == 0 else Vector2(0, -signf(way.y))
		if leg > 0:
			var end := pos + way * stop
			if not p.s.ret and Geometry2D.get_closest_point_to_segment(p.pos, pos, end).distance_to(p.pos) < p.s.r + r + 6.0:
				return false  # it would come back and hit whoever cast it
			if Geometry2D.get_closest_point_to_segment(at, pos, end).distance_to(at) < 16.0:
				return true
		left -= stop
		if left <= 0.0 or n == Vector2.ZERO:
			return false
		pos += way * stop
		way = way.bounce(n)
	return false


# --- driving ---

## How far away from a foe this tank likes to be. Cards that only work up close or far away decide first, then its style.
func _likes(p: Tank, m: Mind) -> float:
	var style := m.style
	if p.haunt > 0.0:
		return 0.0 if p.s.steals else 140.0
	if p == potato or p.s.scorpion or p.s.ram > 20.0:
		return 0.0
	if p.s.castle and not p.s.boom:
		return 230.0
	if p.s.dozer:
		return 130.0 if p.swing else 170.0
	if p.s.truck:
		return 230.0
	if p.s.van:
		return 300.0
	if p.s.train:
		return 270.0
	if p.deep > 0.0:
		return 0.0
	if p.s.orbit:
		return 100.0
	if p.s.shed:
		return 340.0
	if p.s.disco or p.s.cooker:
		return 150.0
	if p.s.hook and p.s.ram > 0.0 or p.s.glue or p.s.stomp > 35.0:
		return 180.0
	if (p.s.shotgun or p.s.bonk) and not style.has("ranges"):  # those come and go anyway
		return minf(160.0 if p.s.shotgun else 120.0, style.get("range", 160.0))
	if has("bumper"):  # into each other
		return 60.0
	if p.s.grow or p.s.sniper:
		return 400.0
	if p.s.side:  # where the outer two bolts meet again
		return 340.0
	var far: float = (m.far if m.far > 0.0 else style.get("range", 270.0)) + (style.get("flee", 0.0) if p.hp < p.s.hp * 0.5 else 0.0)
	return maxf(far * _elbow_room(m), p.s.boom + 130.0)  # out of reach of its own explosions


## Where this tank is after `time` seconds of driving `dir`, and how sliding carries it on.
func _ends_up(p: Tank, dir: Vector2, time: float, grip: float, speed: float) -> Vector2:
	var v := dir * speed
	return p.pos + v * time + (p.vel - v) * (1.0 - exp(-grip * time)) / grip


## Whether it is driving in little circles just now, for no reason at all.
func _loops(p: Tank, m: Mind) -> bool:
	return fmod(m.beat, 4.0) < m.style.get("loops", 0.0) and p.air <= 0.0 and p.haunt <= 0.0 and not _over_gap(p.pos, 90.0)


func _choose_way(p: Tank, m: Mind, k: Dictionary, walls: Array) -> Vector2:
	if _loops(p, m):
		p.move_t = 0.08
		return Vector2.from_angle(m.beat * 7.0 * m.style.loops)
	if p.deep > 0.0 and m.foe and m.body:  # below everything, so straight there
		p.move_t = 0.05
		return p.pos.direction_to(m.body.pos + m.body.vel * k.lead * minf(0.5, p.pos.distance_to(m.body.pos) / 400.0))
	var into := _shove(p, m)
	if into != Vector2.ZERO:
		return into
	if p.haunt > 0.0:
		walls = []
	var patch: String = Maps.patch_at(map, p.pos).get("kind", "")
	var push: Vector2 = Maps.patch_at(map, p.pos).get("push", Vector2.ZERO)
	var grip := grip_of(p, has("ice") or patch == "slick", has("bumper"))
	var speed: float = p.s.spd * (0.4 if p.slow > 0.0 else 1.0) * (1.35 if panicking(p) else 1.0) * (1.4 if p.zoom > 0.0 else 1.0) * (0.5 if patch == "glue" else 1.0) * (p.s.skate if p.ground == Rink.SKATES else 1.0)
	var middle := Vector2(W, H) / 2.0
	var hole := has("hole")
	if hole:
		push += hole_at(p.pos)
	if has("spin"):
		push += spin_at(p.pos)
	push += p.tug
	var lunch := _lunch(p, m)
	var edge: float = (maxf(lava, minf(tide(clock + 0.9), Modes.HAT.lava if Modes.hat_mode(mode) else TIDE)) if has("lava") else lava) + p.s.r + (28.0 if lava > 0.0 or has("lava") or clock > sudden_death() - 3.0 else 2.0)
	var floor_ok := Rect2(edge, edge, W - 2.0 * edge, maxf(0.0, H - 2.0 * edge))
	var likes := _likes(p, m)
	var circle: float = 34.0 * m.style.get("circle", 1.0)
	var will: float = 0.45 * m.style.get("will", 1.0)
	var hold: float = m.style.get("middle", m.style.get("corner", 0.0))
	var shy: bool = m.style.get("shy", false)
	var foe := m.foe
	var seen_at := m.body.pos if foe and m.body else Vector2.ZERO
	if foe:
		if foe.s.dozer and foe.c != boss:  # around the blade
			circle *= 1.6
		if foe.s.ram > 20.0 and likes > 0.0 or foe == potato or foe.haunt > 0.0 and p.haunt <= 0.0:  # a ghost comes back to life by hitting someone
			likes = 420.0
		elif foe.s.orbit and likes > 100.0:
			likes = maxf(likes, 240.0)
		elif foe.s.bonk and not p.s.bonk and likes > 100.0 and k.wits > 0.0:  # out of reach of its frying pans
			likes = maxf(likes, 200.0)
		if p.hat:
			likes = 480.0
		elif foe.hat:
			likes = minf(likes, 170.0)
	var still: float = m.style.get("still", 0.0)
	var revs: bool = m.style.get("revs", false) and m.far_i == m.style.ranges.size() - 1
	if not _on_beat(m, "steps") or revs:
		still = 300.0
	var team := _team(p) if p != potato and not p.hat else []
	var post := middle if m.anchor == Vector2.INF else m.anchor
	if foe and foe.hat or m.prize != Vector2.INF or m.help != Vector2.INF:  # no holding on to a place while the round is decided elsewhere
		hold = 0.0
	if p.hat or foe and foe.hat:
		will = maxf(will, 0.45)
		still = 0.0
	elif team and hold > 0.0:  # next to a teammate instead of in the middle, and not in the far corner while they do the work
		if m.style.has("corner"):
			hold *= 0.2
		else:
			post = team[0].pos.move_toward(seen_at if foe else middle, 110.0)
	var rooted: bool = revs or m.style.get("rooted", false) and hold > 0.0 and not p.hat and p.pos.distance_to(post) < 110.0
	if rooted and not revs:
		still = 200.0
	var roams := m.roam_way != Vector2.INF and m.help == Vector2.INF and m.prize == Vector2.INF and not p.hat and p != potato
	if m.style.get("hides", false):  # and pops out again
		roams = roams and foe and not foe.hat and (m.style.get("waits", false) or fmod(m.beat, 4.0) > (2.8 if p.s.shed or p.s.gnome else 1.5))  # not while others do the work
	var waits: bool = m.style.has("corner") and foe and not foe.hat and not team and clock < 12.0 and m.help == Vector2.INF and m.prize == Vector2.INF  # lets the others come
	var threats := _threats(p, m, k)
	if team and foe and foe.hp > 30.0 and likes > 100.0 and p.hp < p.s.hp * 0.35 and team.any(func(q): return q.hp > p.hp * 1.5):
		likes += 160.0 * k.wits  # lets whoever is in better shape go first
	if not rooted and (threats or foe and seen_at.distance_to(p.pos) < likes * 0.55):  # nobody else waits for a bolt, or to be driven into
		still = 0.0
	var rammer := _rammer(p, m, k)
	if rammer:
		still = 0.0
	var rocks := meteors.filter(func(r): return _sees(p, r.pos))
	var aims := boss_aims.filter(func(a): return p.c != boss and not mates(p, by_colour(boss)) and _sees(p, a.pos))
	var potions := mines.filter(func(r): return r.o != p and _sees(p, r.pos))
	var trails := puddles.filter(func(q): return q.o != p and not mates(p, q.o) and _sees(p, q.pos))
	var food := snacks.filter(func(at): return _sees(p, at))
	for b in bowls:
		if b.pos.distance_to(p.pos) < 300.0 and _sees(p, b.pos):
			food.append(b.pos)
	var dangers := Maps.dangers(map, broken, t)
	for i: int in Maps.plan(map):  # floor that is about to go. They look a little further ahead than the rattling
		var e := Maps.spec(map, i)
		if e.has("sheet") and clock > float(e.goes) - 2.2:
			dangers.append(e.box)
	for e: Dictionary in Maps.LIST[map].get("traps", []):  # standing on one: off it, the shortest way
		if p.grounded() and e.box.has_point(p.pos) and _no_floor(p, p.pos, 0.0):
			dangers.append(e.box)
	var pests := gnomes.filter(func(g): return not mates(p, g.o) and g.o != p and g.pos.distance_squared_to(p.pos) < 240.0 * 240.0 and _sees(p, g.pos))
	pests.append_array(flowers.filter(func(f): return f.up and f.o != p and not mates(p, f.o) and f.pos.distance_squared_to(p.pos) < 240.0 * 240.0 and _sees(p, f.pos)))
	var subs := tanks.filter(func(q): return q.deep > 0.0 and k.wits > 0.0 and p.grounded() and not mates(p, q) and q.pos.distance_to(p.pos) < 260.0 and _sees(p, q.pos))  # its periscope shows
	var wagons := []
	for q in tanks:
		if q != p and q.wagon_at and k.wits > 0.0 and p.grounded() and not mates(p, q):
			for w in q.wagon_at:
				if _sees(p, Vector2(w.x, w.y)) and p.pos.distance_squared_to(Vector2(w.x, w.y)) < 160.0 * 160.0:
					wagons.append(Vector2(w.x, w.y))
	var shiny := stars.filter(func(at): return not p.star and _sees(p, at))
	var truck := _truck()
	var best := -INF
	var out := Vector2.ZERO
	for i in 17:
		var dir := Vector2.from_angle(i * TAU / 16.0) if i < 16 else Vector2.ZERO
		var soon := _ends_up(p, dir, 0.18, grip, speed) + push * 0.18
		var at := _ends_up(p, dir, 0.42, grip, speed) + push * 0.42
		var v := randf() * lerpf(50.0, 6.0, k.dodge)
		if not floor_ok.has_point(at):
			var off := at.distance_to(at.clamp(floor_ok.position, floor_ok.end))
			v -= (120.0 + off * 4.0) if lava > 0.0 else minf(60.0, off * 2.0)
		for w: Maps.Solid in walls:
			if w == m.quarry:
				continue
			if w.touches(soon, p.s.r + 2.0):
				v -= 130.0
			elif w.touches(at, p.s.r + 2.0):
				v -= 70.0
			if w.moves and w.touches(at, p.s.r + 26.0):
				v -= 40.0
		for box in dangers:  # off the rails before the train comes, and not into a door as it shuts
			box = box.grow(p.s.r + 6.0)
			if box.has_point(at):
				v -= 160.0 + 3.0 * minf(minf(at.x - box.position.x, box.end.x - at.x), minf(at.y - box.position.y, box.end.y - at.y))
		if Maps.gaps(map) and p.grounded():
			if _no_floor(p, soon, 8.0):
				v -= 500.0
			elif _no_floor(p, at, 8.0):
				v -= 260.0
		if hole:
			v -= maxf(0.0, 170.0 - at.distance_to(middle)) * 2.0
		if hold > 0.0 and not m.shoves:
			v -= at.distance_to(post) * hold
		if p.hat:  # don't get cornered
			v -= at.distance_to(middle) * 0.1
		if dir == Vector2.ZERO and (m.clear or not foe or rooted):
			v += still
		if roams:
			v -= at.distance_to(m.roam_way) * 0.8
		elif m.way != Vector2.INF:  # around the wall, or simply that way
			v -= at.distance_to(m.way) * (0.25 if waits else 0.8) + (30.0 if dir == Vector2.ZERO else 0.0)
		if m.help != Vector2.INF:
			v -= maxf(0.0, at.distance_to(m.help) - 40.0) * 1.4
		if foe:
			var to := seen_at - p.pos
			if m.way == Vector2.INF and not roams and not m.shoves:
				v -= absf(seen_at.distance_to(at) - likes) * will
				if likes > 80.0:  # keep circling: a tank that drives sideways is hard to hit
					v += dir.dot(to.normalized().orthogonal()) * m.side * circle
		if team:
			v -= _in_their_way(team, at, seen_at if foe else Vector2.INF) * (0.3 + 0.7 * k.wits)
		for q in tanks:  # not into the arms of the others, and not on top of a teammate
			if q != p and (q != foe or shy) and q.alive and _spots(p, q):
				if shy and not mates(p, q):  # let them get on with it
					v -= maxf(0.0, 430.0 - q.pos.distance_to(at)) * 0.5
				v -= maxf(0.0, (320.0 if p.hat else 170.0) - q.pos.distance_to(at)) * (0.7 if mates(p, q) or p.hat else 0.35)
		if potato and potato != p and not mates(p, potato) and _spots(p, potato):
			v -= maxf(0.0, 300.0 - potato.pos.distance_to(at)) * 0.9
		if rammer:
			v -= _in_the_way(p, rammer, (at - p.pos) / 0.42) * k.dodge + at.distance_to(middle) * 0.12
		for b: Bolt in threats:
			v -= _danger(p, b, (at - p.pos) / 0.42)
			if p.s.dozer:  # blade first
				v += dir.dot(p.pos.direction_to(b.pos)) * 70.0 * k.dodge
		for r in rocks:
			var near: float = 64.0 + p.s.r + 8.0 - r.pos.distance_to(at)
			if near > 0.0:
				v -= 90.0 + near
		for a in aims:
			var inside: float = a.r + p.s.r + 12.0 - a.pos.distance_to(at)
			if inside > 0.0:
				v -= 60.0 + inside * 1.5
		for q in subs:
			v -= maxf(0.0, 260.0 - (q.pos + q.vel * 0.3).distance_to(at)) * 0.9 * k.dodge
		for w in wagons:
			if w.distance_to(at) < p.s.r + WAGON_R + 8.0:
				v -= 80.0
		for r in potions:
			if r.pos.distance_to(at) < p.s.r + 34.0:
				v -= 110.0
		for q in trails:
			if q.pos.distance_to(at) < p.s.r + 20.0:
				v -= 90.0 if q.o.s.burn else 35.0
		if p.hp < p.s.hp - 12.0 and not team.any(func(q): return q.hp < p.hp * 0.6):  # a teammate needs it more
			for snack in food:
				v += maxf(0.0, 420.0 - snack.distance_to(at)) * 0.55
		for star in shiny:
			v += maxf(0.0, 420.0 - star.distance_to(at)) * 0.55
		if lunch != Vector2.INF:
			v += maxf(0.0, 520.0 - lunch.distance_to(at)) * 0.95
		for g in pests:  # driving over a gnome or a flower breaks it
			v += maxf(0.0, 260.0 - g.pos.distance_to(at)) * 0.5
		if truck:
			v += _on_ice(p, truck, at, dir, k)
		v += _good_spot(p, m, at) - _bangs(p, m, at)
		if balls and p.haunt <= 0.0:
			v += _dribble(p, at, k)
		if p.s.chair and dir == Vector2.ZERO and threats.is_empty() and m.clear:
			v += 70.0
		if v > best:
			best = v
			out = dir
	return out


## What an Ice Cream Truck's floor is worth. The truck keeps to its ice but likes to make more of it, and its enemies don't
## stop there, which matters most once it has a Hard Freeze.
func _on_ice(p: Tank, truck: Tank, at: Vector2, dir: Vector2, k: Dictionary) -> float:
	var iced := _sees(p, at) and rink.has(at)
	if p == truck:
		return (22.0 if iced else 0.0) - (25.0 if dir == Vector2.ZERO else 0.0)
	if not iced or mates(p, truck):
		return 0.0
	return -14.0 * k.dodge - (90.0 * k.dodge if truck.s.hard and dir == Vector2.ZERO else 0.0)


## Enemy bolts close by that this bot has noticed and decided to do something about.
func _threats(p: Tank, m: Mind, k: Dictionary) -> Array:
	var out := []
	for b in bolts:
		if (b.o == p and b.spares_caster()) or b.heal and not b.s.unholy or b.pos.distance_squared_to(p.pos) > 360.0 * 360.0 or not _sees(p, b.pos):
			continue
		if not m.foe and b.o != p and not mates(p, b.o):
			m.hunt = p.pos - b.vel.normalized() * DARK  # someone must be over there
		if b.age >= k.react and _made_up_mind(p, m, b, k).x > 0.0:
			out.append(b)
			if out.size() >= 14:
				break
	return out


## The tank that is about to drive into this one and would hurt it, if this bot has noticed. What to do about it is decided once
## each time one comes.
func _rammer(p: Tank, m: Mind, k: Dictionary) -> Tank:
	var q := m.foe
	var closing := (q.vel - p.vel).dot(q.pos.direction_to(p.pos)) if q else 0.0
	if not q or not _hurts_to_touch(q) or q.air > 0.0 or p.s.ram > 20.0 or p == potato or q.pos.distance_to(p.pos) > 330.0 \
			or closing < (60.0 if m.charge_t < k.react else -60.0):
		m.charge_t = 0.0
		m.charge = Vector2(float(randf() < k.ward), float(randf() < k.hop * 1.3))
		return null
	return q if m.charge_t > k.react else null


static func _hurts_to_touch(q: Tank) -> bool:
	return q.s.ram > 0.0


## Whether a foe's blade or shield is in the way of a bolt from `at`.
func _covered(q: Tank, at: Vector2) -> bool:
	return blocks(q, at - q.pos) or guards(q, at - q.pos)


## How close driving at `vel` lets a ramming tank come. It steers after its prey, so only getting out of its way helps.
func _in_the_way(p: Tank, q: Tank, vel: Vector2) -> float:
	var gap := q.pos - p.pos
	var rel := q.vel - vel
	var when := clampf(-gap.dot(rel) / maxf(1.0, rel.length_squared()), 0.0, 0.7)
	var miss: float = (gap + rel * when).length() - p.s.r - q.s.r
	return clampf(60.0 - miss, 0.0, 80.0) * 3.0 * (1.0 - when * 0.8)


## Decided once for each bolt, so a chance of 50% means half the bolts and not half the steps.
func _made_up_mind(p: Tank, m: Mind, b: Bolt, k: Dictionary) -> Vector3:
	if not m.sure.has(b.id):
		# a ward is for bolts that hurt, and one that is ready again sooner is used more
		var worth := clampf(b.d / 26.0, 0.4, 2.0) * clampf(3.2 / p.s.ward_cd, 0.8, 1.8)
		m.sure[b.id] = Vector3(float(randf() < k.dodge), float(randf() < k.ward * worth), float(randf() < k.hop))
	return m.sure[b.id]


## How bad it is to drive at `vel` with this bolt around.
func _danger(p: Tank, b: Bolt, vel: Vector2) -> float:
	if b.orbiting or b.stuck == 1:
		return maxf(0.0, (150.0 if b.stuck == 1 else 60.0) + p.s.r - b.pos.distance_to(p.pos + vel * 0.3))
	var gap := b.pos - p.pos
	var rel := b.vel - vel
	var when := clampf(-gap.dot(rel) / maxf(1.0, rel.length_squared()), 0.0, 0.8)
	var miss: float = (gap + rel * when).length() - p.s.r - b.r - b.s.boom * 0.4
	if miss > 26.0:
		return 0.0
	return clampf(26.0 - miss, 0.0, 52.0) * 4.5 * (1.0 - when * 0.7) * clampf(b.d / 26.0, 0.5, 2.0)


# --- wards and hops ---

func _react(p: Tank, m: Mind, k: Dictionary) -> void:
	var foe := m.foe
	var hit: Bolt = null
	var when := INF
	for b in bolts:
		if (b.o == p and b.spares_caster()) or b.heal and not b.s.unholy or b.age < k.react or b.stuck == 1 or b.pos.distance_squared_to(p.pos) > 260.0 * 260.0 or not _sees(p, b.pos):
			continue
		var gap := b.pos - p.pos
		var rel := b.vel - p.vel
		var speed := rel.length()
		if speed < 1.0 or gap.dot(rel) >= 0.0:
			continue
		var pass_t := -gap.dot(rel) / (speed * speed)
		if (gap + rel * pass_t).length() > p.s.r + b.r + 2.0:
			continue
		var touch := maxf(0.0, (gap.length() - p.s.r - b.r) / speed)
		if touch < when:
			when = touch
			hit = b
	if p.parcel > 0.0:  # taps like a person would
		p.hops += int(randf() < 0.03 + 0.03 * k.wits)
		return
	var rammed := _brace(p, m, k)
	if p.ward_cd <= 0.0 and p.ward <= 0.0 and p.grounded() and not p.s.dozer and not p.s.castle and not p.s.sub and not p.s.clock and randf() < k.ward * 0.06 \
			and tanks.any(func(q): return q.deep > 0.0 and not mates(p, q) and _sees(p, q.pos) and q.pos.distance_to(p.pos) < p.s.r + q.s.r + SURGE_OUT):  # it is right below
		p.wards += 1
		return
	if p.s.dozer:
		_react_with_rubble(p, m, k)
	elif p.s.castle:
		_react_with_shield(p, m, k, hit, when)
	elif p.s.sub and p.deep > 0.0:  # up again under a foe, or when the time is over
		var under: bool = foe and m.body and (m.body.pos + m.body.vel * 0.05).distance_to(p.pos) < p.s.r + foe.s.r + SURGE_OUT * (BIGGER if p.s.splash else 1.0) - 8.0
		p.hold = not (under and not m.body.out_of_reach() and (foe.ward <= 0.0 or k.wits <= 0.0))  # a ward would keep it off
		return
	elif balls and p.ward_cd <= 0.0 and p.ward <= 0.0 and p.haunt <= 0.0 and _ward_kick(p) != 0.0:
		if _ward_kick(p) > 0.0 and randf() < k.ward * 0.25:
			p.wards += 1
			return
	elif hit and when < 0.2 and p.ward_cd <= 0.0 and p.ward <= 0.0 and (not p.s.clock or p.hp <= hit.d * 1.4 or p.past and p.past[0][2] - p.hp > p.s.hp * 0.15):
		p.hold = p.s.sub > 0.0
		if _made_up_mind(p, m, hit, k).y > 0.0:
			p.wards += 1
			return
	elif p.ward_cd <= 0.0 and foe and k.wits > 0.0:
		var fd := foe.pos.distance_to(p.pos)
		if p.s.cooker and fd < 120.0 and randf() < 0.15 or rammed and m.charge.x > 0.0:
			p.wards += 1
			return
		if randf() < k.ward * 0.05 and _wards_for_more(p, m, fd - foe.s.r):
			p.wards += 1
			return
	if p.hop_cd > 0.0 or p.ice > 0.0 or p.haunt > 0.0:
		return
	if p.s.shed and _wants_flower(p, m, k):
		_hop(p, _heading(p) if p.move != Vector2.ZERO else Vector2.from_angle(p.h + PI / 2.0 * m.side), true)
		return
	if p.stuck:
		if randf() < 0.05 + 0.2 * k.hop:
			_hop(p, _heading(p) if p.move != Vector2.ZERO else Vector2.from_angle(p.h), true)
		return
	var past: bool = foe and foe.c != boss and foe.air <= 0.0 and foe.pos.distance_to(p.pos) < 190.0 and _covered(foe, p.pos) and randf() < 0.02 + 0.13 * k.wits
	if p.ward <= 0.0 and (past or rammed and m.charge.y > 0.0):  # to where it has no blade and no shield
		_hop(p, p.pos.direction_to(foe.pos).rotated(0.6 * m.side), true)
		return
	if p.s.axel and p.ground == Rink.SKATES and foe and foe.air <= 0.0 and foe.ward <= 0.0 and foe.pos.distance_to(p.pos) < 170.0 and randf() < 0.02 + 0.08 * k.wits:
		_hop(p, p.pos.direction_to(foe.pos), true)
		return
	if p.doubles and stand_in(p.pos, p.move, p.doubles) != null and (hit and when < 0.25 and _made_up_mind(p, m, hit, k).z > 0.0 or randf() < k.hop * 0.008):
		p.hops += 1
		return
	if p.c != boss and boss_aims.any(func(a): return a.soon and a.pos.distance_to(p.pos) < a.r + p.s.r and _sees(p, a.pos)) and not mates(p, by_colour(boss)):
		if randf() < k.hop * 0.12:  # nothing on the floor touches a tank in the air
			_hop(p, Vector2.from_angle(p.h), true)
	elif has("quake") and quake_t < 0.32 and randf() < k.hop * 0.15:
		_hop(p, _heading(p) if p.move != Vector2.ZERO else Vector2.from_angle(p.h), true)
	elif hit and when < 0.16 and p.ward <= 0.0 and _made_up_mind(p, m, hit, k).z > 0.0:
		_hop(p, hit.vel.normalized().orthogonal() * m.side, true)
	elif Maps.islands(map) and m.way != Vector2.INF and randf() < (0.006 if m.clear else 0.04) and _gap_between(p.pos, p.pos.move_toward(m.way, p.s.hop_v * p.s.hop_t)):
		_hop(p, p.pos.direction_to(m.way), false)  # the only way across
	elif lava > 0.0 and not Rect2(lava, lava, W - 2.0 * lava, maxf(0.0, H - 2.0 * lava)).has_point(p.pos):
		_hop(p, p.pos.direction_to(Vector2(W, H) / 2.0), true)
	elif has("hole") and p.pos.distance_to(Vector2(W, H) / 2.0) < 105.0:
		_hop(p, Vector2(W, H).direction_to(p.pos * 2.0), true)
	elif p.itch > 0.8 and not p.s.itch_deep and randf() < k.hop * 0.05:
		_hop(p, _heading(p), true)
	elif not foe and m.way != Vector2.INF and randf() < 0.01 * m.style.get("hop", 1.0):
		_hop(p, _heading(p), false)
	elif m.prize != Vector2.INF and p.pos.distance_to(m.prize) < float(p.s.hop_v * p.s.hop_t) + 30.0:
		return  # a hop would carry it past the hat
	elif foe and foe.air <= 0.0 and foe.ward <= 0.0:
		var reach: float = p.s.hop_v * p.s.hop_t
		var to: Vector2 = foe.pos + foe.vel * p.s.hop_t * k.lead
		var eager: float = 0.12 if p.s.stomp > 20.0 or p.s.cannon or p.s.soup or p.s.finale or p == potato or p.s.bouncy_castle and foe.puff > 0 else 0.012
		eager = minf(0.15, eager * m.style.get("leap", 1.0))
		if absf(p.pos.distance_to(to) - reach) < p.s.r + foe.s.r - 6.0 and randf() < eager * (0.4 + k.wits):
			_hop(p, p.pos.direction_to(to), false)
		elif m.way != Vector2.INF and randf() < (0.012 + 0.02 * k.wits) * m.style.get("hop", 1.0):
			_hop(p, _heading(p), false)
		elif (p.s.popper or p.s.decoy or m.style.get("hoppy", false)) and randf() < (0.15 if m.style.has("hoppy") else 0.02):
			_hop(p, _heading(p), true)


## Whether a ramming tank is about to arrive.
func _brace(p: Tank, m: Mind, k: Dictionary) -> bool:
	var q := _rammer(p, m, k)
	if not q:
		return false
	var closing := (q.vel - p.vel).dot(q.pos.direction_to(p.pos))
	return closing > 0.0 and (q.pos.distance_to(p.pos) - p.s.r - q.s.r) / closing < 0.2


## Throws a boulder at a foe it aims at. A wrecking ball goes around for a moment first.
func _react_with_rubble(p: Tank, m: Mind, k: Dictionary) -> void:
	var ready := false
	if m.foe and m.body:
		var fd := m.body.pos.distance_to(p.pos)
		var off := absf(angle_difference(p.aim, p.pos.angle_to_point(m.body.pos + m.body.vel * k.lead * fd / 500.0)))
		ready = m.clear and fd < 460.0 and off < (m.body.s.r + 16.0) / maxf(fd, 1.0) + 0.03
	if p.swing:
		p.hold = p.swing.age < 0.9 or p.swing.age < 3.5 and not ready
		return
	p.hold = false
	var keen: float = 0.1 + 0.25 * k.wits
	if p.rubble > 0 and p.ward_cd <= 0.0 and p.ward <= 0.0 and randf() < keen:
		if ready or p.s.wrecking and m.foe and m.body.pos.distance_to(p.pos) < 330.0:
			p.hold = p.s.wrecking > 0
			p.wards += 1


## Holds the shield up against bolts, and throws it at a foe it aims at: sooner when bolts are in it or the foe is close.
func _react_with_shield(p: Tank, m: Mind, k: Dictionary, hit: Bolt, when: float) -> void:
	m.guard_t -= 1.0 / 60.0
	var foe := m.foe if m.body else null
	var fd := m.body.pos.distance_to(p.pos) if foe else INF
	if hit and when < 0.5 and _made_up_mind(p, m, hit, k).y > 0.0:
		m.guard_t = maxf(m.guard_t, 0.45)
	elif foe and m.guard_t < -0.6 and fd < 420.0 and m.clear and randf() < 0.02 + 0.05 * k.wits:  # to throw it
		m.guard_t = 1.2
	if p.s.dog and foe and randf() < 0.1 + 0.2 * k.wits:
		for b in shields:
			if b.o == p and not b.dash and b.age > 0.25 and Geometry2D.get_closest_point_to_segment(m.body.pos, b.pos, p.pos).distance_to(m.body.pos) < 40.0:
				p.wards += 1
				break
	p.hold = m.guard_t > 0.0
	if not p.guard:
		return
	if hit and when < 0.3 and k.wits > 0.3 and not guards(p, hit.pos - p.pos):  # turns it toward the bolt
		p.want_aim = rotate_toward(p.want_aim, p.pos.angle_to_point(hit.pos), 0.12 + 0.1 * k.wits)
		p.fire = false
	elif p.fire and fd > 220.0 and p.caught < 3 and m.guard_t > 0.35:
		p.fire = false


## Whether a cast would get to `at`: from any of its flowers, or without them from the tank itself, which is `own`.
func _flowers_reach(p: Tank, at: Vector2, own: bool, walls: Array) -> bool:
	var up := flowers.filter(func(f): return f.o == p and f.up)
	if up.is_empty():
		return own
	return p.s.ghost or up.any(func(f): return _open(f.pos, at, p.s.br, walls))


## Whether a hop to plant something is worth it now: there is room, or everything planted so far is out of reach.
func _wants_flower(p: Tank, m: Mind, k: Dictionary) -> bool:
	var own := flowers.filter(func(f): return f.o == p)
	if own.size() >= p.s.shed and not (m.foe and own.all(func(f): return f.pos.distance_to(m.foe.pos) > (480.0 if p.s.regrow else 620.0))):
		return false
	return not own.any(func(f): return f.pos.distance_to(p.pos) < APART * 1.5) and randf() < 0.02 + 0.05 * k.wits


## Whether an enemy waits where a Grandfather Clock would take this tank.
func _waited_for(p: Tank, m: Mind) -> bool:
	return m.k.wits > 0.0 and tanks.any(func(q): return q != p and q.alive and not mates(p, q) and _spots(p, q) and q.pos.distance_to(p.past[0][1]) < 130.0)


## Whether a ward is worth it with no bolt coming, for what else it does. `far` is how far away the foe is.
func _wards_for_more(p: Tank, m: Mind, far: float) -> bool:
	if p.s.space or p.s.snap:
		return far < AROUND
	if p.s.mend and p.hp < p.s.hp * 0.55:  # for the soup
		return true
	if p.s.hug and far > 40.0 and far < p.s.hug * 0.9:
		return true
	if p.s.blink and (far < 60.0 and p.hp < p.s.hp * 0.5 or m.foe and _covered(m.foe, p.pos) and far < 160.0):  # away, or past the blade
		return true
	if p.s.hard and p.s.truck and m.foe and far < FROST and m.foe.ground != Rink.SLIPS or p.s.feedback and far < FEEDBACK * 0.7:
		return true
	if p.s.sub and far < 330.0:
		p.hold = true
		return true
	if p.s.clock and p.past:
		var back: float = p.past[0][2] - p.hp
		if _waited_for(p, m) and p.hp > p.s.hp * 0.2:  # somebody stands there
			return false
		return back > p.s.hp * 0.33 or p.s.twice and back >= 0.0 and p.did.size() > 4
	if p.s.runaway and p.wagon_at.size() > (0 if p.hp < p.s.hp * 0.3 else 1) and far < 420.0:
		return true
	if p.souls and far < 420.0 and (p.souls >= p.s.souls or p.hp < p.s.hp * 0.3):
		return true
	return p.s.mend and p.hp < p.s.hp - p.s.mend and far > 260.0 or p.s.payback > 1.0 and p.pay <= 0.0 and far < 420.0


# --- friends and enemies, see sim_party.gd ---

## What makes one foe a better target than another, as if it were that much closer.
func _tempting(p: Tank, q: Tank) -> float:
	var v := 200.0 if q.fame > 0.0 else 0.0
	if _is_after(p, q):  # or the match is over
		v += 420.0 * minf(1.0, 2.0 * (p.mind as Mind).k.wits)
	if q.c == wanted and (p.c + round_no) % 2:  # some are after the reward, the others leave its owner some air
		v += 260.0
	if p.s.deal and not p.dealt and p.hp < p.s.hp * 0.6 and q.haunt <= 0.0:  # the healthiest one to swap with
		v += (q.hp - p.hp) * 3.0
	return v


## Whether this tank wins the match by winning the round.
func _could_win(p: Tank) -> bool:
	return stakes >= Stakes.Stage.POINT and Stakes.could_win(tanks, mode, target + extra, twist).has(p.c)


## Whether this bot is the one who goes for somebody about to win the match. Only rivals whose character it suits do ("hunts" in Rivals),
## and one in each round, taking turns: being hunted by everybody is no fun, and most matches would go down to their last possible round.
func _is_after(p: Tank, q: Tank) -> bool:
	if stakes < Stakes.Stage.POINT or not _could_win(q) or _could_win(p):
		return false
	var others := tanks.filter(func(o): return o.bot and o.rival >= 0 and Rivals.LIST[o.rival].get("hunts", false) and not mates(o, q) and not _could_win(o))
	return not others.is_empty() and others[round_no % others.size()] == p


## The picnic, if it is worth driving to: it is in sight, this tank could use some health and company is there or close by.
func _lunch(p: Tank, m: Mind) -> Vector2:
	if picnic == Vector2.INF or p.haunt > 0.0 or p.hat or p.hp > p.s.hp - 12.0 or not _sees(p, picnic):
		return Vector2.INF
	if m.lunch != picnic:
		m.lunch = picnic
		m.truce = randf() < 0.65
	elif p.hp < m.lunch_hp - 4.0:  # someone here has no manners
		m.truce = false
	m.lunch_hp = p.hp
	var near := 170.0 if p.hp > p.s.hp * 0.55 else 330.0
	var company := tanks.any(func(q): return q != p and q.grounded() and not mates(p, q) and _spots(p, q) and q.pos.distance_to(picnic) < near)
	return picnic if company else Vector2.INF


## Two enemies at a picnic can both get better, as long as neither of them shoots. Some do.
func _keeps_truce(p: Tank, m: Mind) -> bool:
	return picnic_on and m.truce and m.lunch == picnic and p.hp < p.s.hp * 0.9 and _at_picnic(p) and m.foe and _at_picnic(m.foe)


## Which way it is really driving. Under Opposite Day that isn't where it steers.
func _heading(p: Tank) -> Vector2:
	return -p.move if p.s.flip else p.move


## Hops along `dir`, or with `any` whichever nearby direction comes down somewhere safe.
func _hop(p: Tank, dir: Vector2, any: bool) -> void:
	if dir == Vector2.ZERO:
		return
	for turn in ([0.0, PI, 0.7, -0.7, PI - 0.7, PI + 0.7] if any else [0.0]):
		var way := dir.normalized().rotated(turn)
		var at := p.pos + way * float(p.s.hop_v * p.s.hop_t)
		if at.distance_to(_keep_in(at, p.s.r, false)) > 60.0 and not has("wrap"):
			continue
		at = _keep_in(at, p.s.r, false)
		if Maps.tall(map) and not _open(p.pos, at, p.s.r, live_walls(map, broken, t).filter(func(w): return w.tall)):
			continue
		if _over_gap(at, 14.0) or lava > 0.0 and not Rect2(lava, lava, W - 2.0 * lava, maxf(0.0, H - 2.0 * lava)).has_point(at) and any and turn == 0.0:
			continue
		p.move = -way if p.s.flip else way
		p.move_t = 0.1
		p.hops += 1
		return


# --- finding a way ---

## Nothing solid within `size` of the straight line.
func _open(a: Vector2, b: Vector2, size: float, walls: Array) -> bool:
	for w: Maps.Solid in walls:
		if w.is_round:
			var on := Geometry2D.get_closest_points_between_segments(a, b, w.a, w.b) if w.a != w.b else PackedVector2Array([Geometry2D.get_closest_point_to_segment(w.a, a, b), w.a])
			if on[0].distance_to(on[1]) < w.r + size:
				return false
			continue
		var box := w.rect.grow(size)
		var near := 0.0
		var far := 1.0
		for ax in 2:
			var d := b[ax] - a[ax]
			if absf(d) < 0.01:
				if a[ax] < box.position[ax] or a[ax] > box.end[ax]:
					far = -1.0
				continue
			var one := (box.position[ax] - a[ax]) / d
			var two := (box.end[ax] - a[ax]) / d
			near = maxf(near, minf(one, two))
			far = minf(far, maxf(one, two))
		if near < far:
			return false
	return true


## With `who`, trapdoors that are shut when that bot gets to them are no gap, if it dares.
func _gap_between(a: Vector2, b: Vector2, who: Tank = null) -> bool:
	if not Maps.gaps(map):
		return false
	var n := ceili(a.distance_to(b) / 30.0)
	for i in range(1, n):
		if _no_floor(who, a.lerp(b, float(i) / n), 12.0, 30.0 * i / float(who.s.spd) if who else 0.0):
			return true
	return false


## Whether there is a gap at `at` as far as this bot is concerned. Whoever uses the map drives over a trapdoor that stays shut long enough.
func _no_floor(p: Tank, at: Vector2, margin: float, when := 0.0) -> bool:
	if not _over_gap(at, margin):
		return false
	return not p or not _dares(p) or [0.0, 0.5, 1.0].any(func(more): return _over_gap(at, margin, t + when + more))


static func _dares(p: Tank) -> bool:
	var m := p.mind as Mind
	return m and m.tricky and p.s.spd > 0.0


## The floor as squares a tank this big can stand on. Made again when a wall breaks. Moving walls are dodged instead.
func _grid(r: float) -> AStarGrid2D:
	if _paths_of != Vector2i(map, broken):
		_paths.clear()
		_paths_of = Vector2i(map, broken)
	var size := ceili(r / 6.0)
	if _paths.has(size):
		return _paths[size]
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, int(W / CELL), int(H / CELL))
	g.cell_size = Vector2(CELL, CELL)
	g.offset = g.cell_size / 2.0
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for x in g.region.size.x:
		for y in g.region.size.y:
			var at := (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
			if _over_gap(at, 10.0):
				g.set_point_solid(Vector2i(x, y))
	for w: Maps.Solid in Maps.solids(map, broken, 0.0):
		if w.moves or w.timed:
			continue
		var box := (Rect2(w.a, Vector2.ZERO).grow(w.r) if w.is_round else w.rect).grow(r)
		for x in range(maxi(0, floori(box.position.x / CELL)), mini(g.region.size.x, ceili(box.end.x / CELL))):
			for y in range(maxi(0, floori(box.position.y / CELL)), mini(g.region.size.y, ceili(box.end.y / CELL))):
				if w.touches((Vector2(x, y) + Vector2(0.5, 0.5)) * CELL, r - 2.0):
					g.set_point_solid(Vector2i(x, y))
	_paths[size] = g
	return g


static func _free_cell(g: AStarGrid2D, at: Vector2) -> Vector2i:
	var c := Vector2i(at / CELL).clamp(Vector2i.ZERO, g.region.size - Vector2i.ONE)
	if not g.is_point_solid(c):
		return c
	var best := Vector2i(-1, -1)
	var near := INF
	for x in range(c.x - 2, c.x + 3):
		for y in range(c.y - 2, c.y + 3):
			var q := Vector2i(x, y)
			if g.is_in_boundsv(q) and not g.is_point_solid(q):
				var d := at.distance_squared_to((Vector2(q) + Vector2(0.5, 0.5)) * CELL)
				if d < near:
					near = d
					best = q
	return best


## The next place to head for on the way to `to`, or `to` itself if no way is known.
func _next_corner(p: Tank, to: Vector2) -> Vector2:
	var g := _grid(p.s.r)
	var a := _free_cell(g, p.pos)
	var b := _free_cell(g, to)
	if a.x < 0 or b.x < 0:
		return to
	var path := g.get_point_path(a, b)
	return path[mini(3, path.size() - 1)] if path.size() > 1 else to


# --- plans, and using the map: in sim_sense.gd ---

func _make_plan(_p: Tank, _m: Mind) -> void:
	pass


func _elbow_room(_m: Mind) -> float:
	return 1.0


func _look_around(_p: Tank, _m: Mind, _walls: Array) -> void:
	pass


func _over_the_edge(_m: Mind, _way: Vector2) -> float:
	return 0.0


func _bangs(_p: Tank, _m: Mind, _at: Vector2) -> float:
	return 0.0


func _shove(_p: Tank, _m: Mind) -> Vector2:
	return Vector2.ZERO


func _carried(_m: Mind) -> Vector2:
	return Vector2.ZERO


func _good_spot(_p: Tank, _m: Mind, _at: Vector2) -> float:
	return 0.0


# --- picking cards ---

const RULE_STAYS := 0.9  ## How much more a bot likes a new house rule than throwing out one that does it no harm.

## Which of the three cards on offer to take. Better bots build toward fusions and more of what they have.
func _bot_pick(p: Tank) -> int:
	var to := gets(p)  # somebody else under Secret Santa: the best for a teammate, the worst for anyone else
	var kind := 1.0 if to == p or mates(p, to) else -1.0
	var wits: float = 0.0 if level(p) == CLASSIC else SKILLS[level(p)].wits
	if p.rival >= 0:  # everyone knows what they like
		wits = maxf(wits, 0.8)
	if not p.bot or randf() >= wits:
		return randi() % (p.offer.size() - p.outs)
	var loves: Array = Rivals.LIST[to.rival].cards if to.rival >= 0 else []
	var best := 0
	var top := -INF
	for i in p.offer.size():
		var v := randf() * 1.5 + kind * (_fancies(to, p.offer[i]) + (3.0 if loves.has(Cards.LIST[p.offer[i]].id) else 0.0))
		if throws_out(p, i):  # now and then, and rather a rule that is bad for this tank
			v = randf() * 1.5 - RULE_STAYS - _fancies(to, p.offer[i])
		if v > top:
			top = v
			best = i
	return best


func _fancies(p: Tank, c: int) -> float:
	var card := Cards.LIST[c]
	if card.kind == "rule":  # a rule that helps this tank more than the others
		match card.id:
			"rubber": return 2.0 if p.s.bounce > 2 else 0.0
			"moon": return 2.0 if p.s.stomp > 20.0 or p.s.cannon or p.s.popper else 0.0
			"bumper", "hole": return 1.5 if p.s.ram > 20.0 else 0.0
			"quake": return 1.0 if p.s.hop_cd < 1.8 else 0.0
			"glass": return -1.0 if p.s.hp > 170.0 else 0.0
			"hide": return 1.5 if p.s.homing <= 0.0 else -1.0
			"blood": return 1.5 if p.s.vamp > 0.0 or p.s.rate < 0.35 else 0.0
			"slowmo": return 1.5 if p.s.homing > 0.0 or p.s.orbit else 0.0
			"rope": return 1.5 if p.s.ram > 20.0 or p.s.shotgun or p.s.hug else -1.0 if p.s.grow or p.s.sniper else 0.0
			"wrap", "return", "opposite": return -1.0
		return 0.0
	if Cards.fusion_with(p.cards, c) >= 0:
		return 4.0
	var v := 1.0 if p.cards.has(c) or card.get("becomes", "") != "" else 0.0
	for f in Cards.FUSIONS:  # half of a fusion it could finish later
		if f.need.has(card.id) and f.need.any(func(id): return p.cards.has(Cards.at(id))):
			v += 0.8
	return v
