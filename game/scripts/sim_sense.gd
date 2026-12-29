class_name SimSense
extends SimBots
## What bots know about the map they are on: where to knock somebody off, which bell to ring, what to shoot through.
##
## Everything is worked out from the pieces in maps.gd, so a new map needs nothing here. How much of it a bot uses is "sense" in
## SKILLS, and some rivals have habits of their own, see Rivals. As everywhere, a bot has to ask _sees() first.

const NUDGE := 26.0          ## How close to an edge a tank has to be for a hit or a push to matter.
const TRICK := 1.6           ## Seconds a bot sticks to what it made of the map before it looks again.


## What a bot can set out to do. Each changes its style for a while (see Rivals), and then it fights as it always does until it has
## another idea. That makes bots different, not better: a plan never changes how fast or how well they do things.
##   often   how likely, next to the others. Rivals have their own numbers in "plans"
##   for     seconds, from and to. gone: it is over once somebody has fizzled. hurt: or once it has lost this much of its health
##   near    or once a foe is this close with nothing in between
##   crowd   only with this many enemies
const PLANS := {
	"rush": {"often": 1.0, "for": [3.0, 5.0], "style": {"range": 110.0, "will": 2.0, "circle": 0.5, "leap": 3.0}},
	"wait": {"often": 1.0, "for": [4.0, 7.0], "hurt": 0.25, "near": 240.0, "style": {"hides": true, "waits": true, "still": 60.0, "quiet": 260.0}},
	"rounds": {"often": 1.0, "for": [4.0, 7.0], "hurt": 0.5, "style": {"roam": true, "rounds": 1.0, "circle": 0.0}},
	"late": {"often": 1.6, "for": [5.0, 9.0], "gone": true, "hurt": 0.35, "crowd": 2, "style": {"range": 480.0, "will": 1.6, "shy": true, "aims": "weak", "quiet": 300.0}},
	"hunt": {"often": 0.8, "for": [8.0, 14.0], "crowd": 2, "style": {"aims": "leader", "will": 1.5, "range": 200.0}},
	"hold": {"often": 1.0, "for": [6.0, 10.0], "hurt": 0.6, "style": {"middle": 0.9, "circle": 0.3, "still": 70.0}},
	"far": {"often": 0.8, "for": [5.0, 9.0], "style": {"range": 450.0, "will": 1.7, "still": 60.0, "circle": 0.4, "burst": [0.4, 0.5]}},
}


## Some rounds begin with everybody at each other's throat and some with everybody waiting for the others, so that rounds differ too.
const MOODS := [{}, {}, {"rush": 5.0, "hunt": 2.0, "wait": 0.2, "far": 0.2, "late": 0.3}, {"wait": 3.0, "far": 2.0, "hold": 2.0, "late": 2.0, "rush": 0.1}]


# --- plans ---

var _mood := {}
var _mood_of := -1            # the round it is for

func _make_plan(p: Tank, m: Mind) -> void:
	_drop_plan(p, m)
	if p.c == boss or Modes.hat_mode(mode) or Modes.ball_mode(mode):  # there is something else to do
		return
	var enemies := tanks.filter(func(q): return q != p and q.alive and not mates(p, q)).size()
	var likes: Dictionary = Rivals.LIST[p.rival].get("plans", {}) if p.rival >= 0 else {}
	if _mood_of != round_no:
		_mood_of = round_no
		_mood = MOODS.pick_random()
	var all := {}
	var sum := 0.0
	for id: String in PLANS:
		if enemies < PLANS[id].get("crowd", 1) or id == "wait" and Maps.LIST[map].get("solids", []).size() < 3:
			continue
		var often: float = likes.get(id, 0.0 if likes else PLANS[id].often)
		match id:  # some cards ask for it
			"rush": often *= 2.5 if p.s.shotgun or p.s.ram > 0.0 or p.s.stomp > 20.0 else 0.3 if p.s.grow or p.s.sniper else 1.0
			"wait", "hold": often *= 2.0 if p.s.gnome or p.s.shed or p.s.chair else 0.4 if p.s.ram > 0.0 else 1.0
			"far": often *= 2.5 if p.s.grow or p.s.sniper or p.s.homing > 0.0 else 0.3 if p.s.shotgun or p.s.ram > 0.0 else 1.0
			"hunt": often *= float(tanks.any(func(q): return q.wins > 0 and q != p))
		often *= _mood.get(id, 1.0)
		if twisted("cold"):  # nobody can cast yet: time to find a good spot
			often *= 4.0 if id in ["wait", "hold", "rounds"] else 0.3
		elif twisted("main") or p.c == wanted or _could_win(p):  # there is a lot to lose
			often *= 2.0 if id in ["wait", "far", "late"] else 0.5
		all[id] = often
		sum += often
	sum += likes.get("own", 0.0) * (0.3 if twisted("cold") else 1.0)  # or none: a rival's own way of fighting
	var left := randf() * sum
	for id: String in all:
		left -= all[id]
		if left < 0.0:
			_take_plan(p, m, id)
			return


func _take_plan(p: Tank, m: Mind, id: String) -> void:
	var plan: Dictionary = PLANS[id]
	m.plan = id
	m.plan_t = randf_range(plan["for"][0], plan["for"][1])
	m.plan_hp = p.hp
	m.style = m.style.duplicate()
	for habit in ["ranges", "revs", "corner", "roam", "hides"]:
		m.style.erase(habit)
	m.style.merge(plan.style, true)
	m.roam = Vector2.INF
	m.roam_way = Vector2.INF
	m.far = -1.0
	if m.style.has("rounds"):
		m.style.rounds = [-1.0, 1.0].pick_random()
	if id == "hold":  # the closest of the places that are worth something here
		for at in Maps.goals(map):
			if m.anchor == Vector2.INF or at.distance_to(p.pos) < m.anchor.distance_to(p.pos):
				m.anchor = at


## Back to its own way of fighting.
func _drop_plan(p: Tank, m: Mind) -> void:
	m.plan = ""
	m.plan_t = randf_range(2.0, 5.0)
	m.style = Rivals.LIST[p.rival].style if p.rival >= 0 else {}
	m.anchor = Vector2.INF
	m.roam = Vector2.INF
	m.roam_way = Vector2.INF


func _keep_plan(p: Tank, m: Mind) -> void:
	if ph != Ph.FIGHT:
		return
	m.plan_t -= 0.1
	if m.plan == "":
		if m.plan_t <= 0.0 and p.rival < 0 and not _hungry(p, m):  # rivals have one plan at most, or nobody could tell them apart
			_make_plan(p, m)
		return
	var plan: Dictionary = PLANS[m.plan]
	if m.plan_t <= 0.0 or plan.has("hurt") and p.hp < m.plan_hp - p.s.hp * plan.hurt or p.hat or p == potato or p.haunt > 0.0 \
			or _hungry(p, m) or plan.has("gone") and tanks.any(func(q): return not q.alive) \
			or plan.has("near") and m.foe and m.clear and m.foe.pos.distance_to(p.pos) < plan.near:
		_drop_plan(p, m)


## Badly hurt, with a sandwich or a picnic to go to. No plan is worth more than that.
func _hungry(p: Tank, m: Mind) -> bool:
	return p.hp < p.s.hp * 0.5 and (snacks.any(func(at): return _sees(p, at)) or _lunch(p, m) != Vector2.INF)


# --- the map ---

var _room := {}               # how open each map is, see _elbow_room()

## Bots stay closer together on maps full of walls and farther apart on open ones. 1 is an ordinary map.
func _elbow_room(_m: Mind) -> float:
	if not _room.has(map):
		var walls := Maps.solids(map, 0, 0.0).filter(func(w): return not w.moves and not w.train)
		var open := 0
		var all := 0
		for x in 7:
			for y in 4:
				var at := Vector2(110 + x * 177, 100 + y * 173)
				for i in 8:
					var to := at + Vector2.from_angle(i * TAU / 8.0) * 330.0
					if to == to.clamp(Vector2(30, 30), Vector2(W - 30, H - 30)):
						all += 1
						open += int(_open(at, to, 6.0, walls))
		_room[map] = (1.2 if Maps.gaps(map) else 1.0) * remap(float(open) / maxi(1, all), 0.4, 0.95, 0.65, 1.4)
	return clampf(_room[map], 0.62, 1.45)


## Decides now and then whether to think of the map at all, and which way the foe could be knocked off something.
func _look_around(p: Tank, m: Mind, walls: Array) -> void:
	_keep_plan(p, m)
	if m.style.has("corner") and m.foe and (m.anchor == Vector2.INF or m.anchor.distance_to(m.foe.pos) < 260.0):
		var out := Vector2(130.0 + lava, 130.0 + lava)
		m.anchor = out
		for at: Vector2 in [Vector2(W - out.x, out.y), Vector2(out.x, H - out.y), Vector2(W - out.x, H - out.y)]:
			if at.distance_to(m.foe.pos) > m.anchor.distance_to(m.foe.pos):
				m.anchor = at
	m.trick_t -= 0.1
	if m.trick_t <= 0.0:
		m.trick_t = TRICK * randf_range(0.7, 1.3)
		m.tricky = randf() < m.k.sense
		m.meddles = randf() < m.style.get("rings", 0.0)
	m.brink.clear()
	var shoved := m.shoves
	m.shoves = false
	m.spot = _goal_spot(p, m, walls)
	if m.spot != Vector2.INF:
		return
	if not m.tricky and not m.meddles or p.haunt > 0.0:
		return
	if m.foe and m.body and m.tricky:
		_find_brink(p, m)
		if m.shoves:  # sees it through
			m.trick_t = maxf(m.trick_t, 0.3)
	if m.shoves or shoved:  # keeps its eyes on the edge
		p.move_t = 0.0
	m.spot = _worth_a_shot(p, m, walls)


## Directions in which it isn't far from the foe to something it shouldn't touch.
func _find_brink(p: Tank, m: Mind) -> void:
	var foe := m.body
	if foe.air > 0.0 or foe.ward > 0.0 or foe.haunt > 0.0:
		return
	var tracks := Maps.dangers(map, broken, t)
	if not Maps.gaps(map) and tracks.is_empty() and lava <= 0.0:
		return
	var far: float = NUDGE + p.s.kb / 12.0
	for i in 12:
		var way := Vector2.from_angle(i * TAU / 12.0)
		var at := foe.pos + way * far
		if _hurts_at(at, tracks) or _hurts_at(foe.pos + way * far * 0.5, tracks):
			m.brink.append(way)
	# with the plain bolts and an ordinary tank it would only end up in there itself
	if m.brink and (p.s.ram > 0.0 or p.s.kb > 250.0) and (Maps.gaps(map) or lava > 0.0) and foe.pos.distance_to(p.pos) < (330.0 if m.style.get("shoves", false) else 190.0):
		m.shoves = p.hp > p.s.hp * 0.35 and p.air <= 0.0 and not _gap_between(p.pos, foe.pos)


func _hurts_at(at: Vector2, tracks: Array) -> bool:
	return _over_gap(at, 0.0, t) or tracks.any(func(box): return box.has_point(at)) \
		or lava > 0.0 and not Rect2(lava, lava, W - 2.0 * lava, maxf(0.0, H - 2.0 * lava)).has_point(at)


## The way to push the foe that takes the least driving around it.
func _push_line(p: Tank, m: Mind) -> Vector2:
	var way := p.pos.direction_to(m.body.pos)
	var line: Vector2 = m.brink[0]
	for edge in m.brink:
		if edge.dot(way) > line.dot(way):
			line = edge
	return line


## Straight into the foe if this bot is right behind it, or ZERO. It keeps going while there is a tank between it and the edge.
func _shove(p: Tank, m: Mind) -> Vector2:
	if not m.shoves:
		return Vector2.ZERO
	var line := _push_line(p, m)
	var to: Vector2 = m.body.pos - p.pos
	if to.length() > 120.0 or line.dot(to.normalized()) < 0.72 or _over_gap(p.pos + to.normalized() * 36.0, 4.0):
		return Vector2.ZERO
	return to.normalized()


## How well a push that way would work, 0 to 1.
func _over_the_edge(m: Mind, way: Vector2) -> float:
	var best := 0.0
	for edge in m.brink:
		best = maxf(best, (edge.dot(way) - 0.75) * 4.0)
	return best


## Something of the map to shoot at instead of the foe, or INF.
func _worth_a_shot(p: Tank, m: Mind, walls: Array) -> Vector2:
	var foe := m.body if m.foe else null
	for w: Maps.Solid in walls:
		if w.bell and t >= wall_hp.get(w.i, 0.0) and _sees(p, w.a) and _in_reach(p, w, walls) and (m.meddles or foe and _good_ring(p, m, w, walls)):
			return w.a
	if foe and m.tricky:
		if p.s.brew:
			var trap := _good_potion(p, m, walls)
			if trap != Vector2.INF:
				return trap
		for w: Maps.Solid in walls:
			if w.keg and _sees(p, w.a) and _good_keg(p, w, foe) and _in_reach(p, w, walls):
				return w.a
	if not foe or m.clear or not m.tricky:
		return Vector2.INF
	for mouth: Dictionary in Maps.tubes(map):
		if _sees(p, mouth.at) and _tube_hits(p, mouth, foe, walls):
			return mouth.at
	# paper in between: shoot through it, unless there is something harder as well
	var hard := walls.filter(func(w): return not w.soft)
	if hard.size() < walls.size() and p.s.dmg * p.s.rate > 0.0 and _open(p.pos, foe.pos, p.s.br, hard):
		return foe.pos
	return Vector2.INF


func _in_reach(p: Tank, w: Maps.Solid, walls: Array) -> bool:
	return _open(p.pos, w.a + w.a.direction_to(p.pos) * (w.r + p.s.br + 3.0), p.s.br, walls)


static func _beside_line(at: Vector2, line: Array[Vector2]) -> float:
	return Geometry2D.get_closest_point_to_segment(at, line[0], line[1]).distance_to(at)


## A keg close to its foe, and not to itself or a teammate.
func _good_keg(p: Tank, keg: Maps.Solid, foe: Tank) -> bool:
	return foe.pos.distance_to(keg.a) < Maps.KEG_REACH * 0.85 and foe.ward <= 0.0 and p.pos.distance_to(keg.a) > Maps.KEG_REACH + p.s.r \
		and not _team(p).any(func(q): return q.pos.distance_to(keg.a) < Maps.KEG_REACH + 20.0)


## One of its own potions to shoot, because it or those it sets off go off under the foe, or INF. The nearest to its wand is quickest to hit.
func _good_potion(p: Tank, m: Mind, walls: Array) -> Vector2:
	var own := mines.filter(func(n): return n.o == p and n.arm < 0.2 and not n.has("lit") and _sees(p, n.pos))
	var best := Vector2.INF
	var least := INF
	for n in own:
		var time: float = p.pos.distance_to(n.pos) / maxf(80.0, p.s.bs)
		var v: float = absf(angle_difference(p.want_aim, p.pos.angle_to_point(n.pos))) / float(m.k.turn) + time
		if v > 0.9 or v >= least or not _open(p.pos, n.pos, p.s.br, walls):
			continue
		var there: Vector2 = m.body.pos + m.body.vel * m.k.lead * v
		var chain := [n]  # what goes off, one after the other
		for one in chain:
			for more in own:
				if not chain.has(more) and more.pos.distance_to(one.pos) < BREW + 20.0:
					chain.append(more)
		if chain.any(func(one): return one.pos.distance_to(there) < BREW * 0.8) \
				and not _team(p).any(func(q): return chain.any(func(one): return one.pos.distance_to(q.pos) < BREW + 15.0)):
			best = n.pos
			least = v
	return best


## Whether ringing this bell helps now: it opens the way to the foe, or shuts a door in its face when this bot had better get away.
func _good_ring(p: Tank, m: Mind, bell: Maps.Solid, walls: Array) -> bool:
	var doors := Maps.rung(map, bell.i)
	var foe := m.body.pos
	for i: int in Maps.guns(map, bell.i):  # a cannon that will hit where the foe is by then
		var line := Maps.gun_line(map, i)
		var there: Vector2 = foe + m.body.vel * m.k.lead * (GUN_WARN + line[0].distance_to(foe) / float(GUN_SHOT.bs))
		if _beside_line(there, line) < 34.0 and _beside_line(p.pos, line) > 60.0 and not _team(p).any(func(q): return _beside_line(q.pos, line) < 50.0):
			return true
	var weak: bool = p.hp < p.s.hp * 0.45 and p.hp < m.foe.hp
	if not m.clear:
		return not weak and walls.any(func(d): return doors >> d.i & 1 and not _open(p.pos, foe, 2.0, [d]))
	if not weak:
		return false
	for i in Maps.MAX_SOLIDS:
		if doors >> i & 1 and broken >> i & 1 and not rising.has(i) and not _open(p.pos, foe, 2.0, [Maps.solid(map, i)]):
			return true
	return false


## Whether a bolt into this end of a tunnel comes out at the foe.
func _tube_hits(p: Tank, mouth: Dictionary, foe: Tank, walls: Array) -> bool:
	var exit := Maps.way_out(map, mouth.at)
	var from: Vector2 = exit.at + exit.out * (Maps.TUBE + p.s.br + 4.0)
	var gap := foe.pos + foe.vel * 0.3 - from
	var ahead := gap.dot(exit.out)
	return ahead > 0.0 and ahead < p.s.bs * p.s.life * 0.6 and absf(gap.cross(exit.out)) < foe.s.r + 14.0 + ahead * 0.06 \
		and _open(from, foe.pos, p.s.br, walls) and _open(p.pos, mouth.at, p.s.br, walls)


## What the floor under the foe does to it while a bolt is on its way.
func _carried(m: Mind) -> Vector2:
	if m.body.air > 0.0 or m.body.haunt > 0.0:
		return Vector2.ZERO
	var patch := Maps.patch_at(map, m.body.pos)
	match patch.get("kind", ""):
		"belt", "fan":
			return patch.push * m.k.sense
		"turn":
			return (m.body.pos - patch.box.get_center()).orthogonal() * -float(patch.spin) * m.k.sense
	return Vector2.ZERO


## Out of the way of a cannon or a keg that is about to go off. Everybody can see those, so every level minds them, some more than others.
func _bangs(p: Tank, m: Mind, at: Vector2) -> float:
	var v := 0.0
	for i: int in fuses:
		var e := Maps.spec(map, i)
		if not _sees(p, e.box.get_center() if e.has("box") else e.at):
			continue
		if e.has("gun"):
			v += maxf(0.0, 60.0 - _beside_line(at, Maps.gun_line(map, i))) * 4.0
		else:
			v += maxf(0.0, Maps.KEG_REACH + 25.0 - at.distance_to(e.at)) * 2.0
	if m.k.sense > 0.0 and m.foe and Maps.explosive(map):  # and no resting beside one that a foe can shoot at
		for w: Maps.Solid in Maps.kegs(map):
			if not broken >> w.i & 1 and _sees(p, w.a):
				v += maxf(0.0, Maps.KEG_REACH + 10.0 - at.distance_to(w.a)) * 0.35 * m.k.sense
	return v * (0.3 + 0.7 * m.k.dodge)


## How good a place is because of what the map has there.
func _good_spot(p: Tank, m: Mind, at: Vector2) -> float:
	if not m.foe or not m.body or not m.tricky or p.hat or p.haunt > 0.0:
		return 0.0
	var v := 0.0
	var foe := m.body.pos
	var gap := foe - at
	if m.brink:  # to the side from which a hit knocks the foe off
		v += _over_the_edge(m, gap.normalized()) * 70.0
		if m.shoves:  # or right behind it, and then into it
			var behind: Vector2 = foe - _push_line(p, m) * (p.s.r + m.body.s.r + 14.0)
			v -= at.distance_to(behind) * 1.6
	if m.style.get("moat", false) and _gap_between(at, foe):
		v += 45.0
	if p.hp < p.s.hp * 0.4 and gap.length() < 260.0:  # out through a tunnel
		for mouth: Dictionary in Maps.tubes(map):
			if _sees(p, mouth.at) and mouth.at.distance_to(p.pos) < 230.0 and Maps.way_out(map, mouth.at).at.distance_to(foe) > 420.0:
				v += maxf(0.0, 230.0 - mouth.at.distance_to(at)) * 0.7
	return v
