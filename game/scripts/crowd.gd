class_name Crowd
extends Node3D
## Small wizards who come to watch, around the outside of the arena: a handful in the first round, a full house at match point.
## Their hats show whom they are for, and whoever has more points has more fans. main.gd feeds it. It is only for looks and nothing about it goes online.
##
## cheer() makes them jump. Fans of `c` jump highest.

const FULL: Array[int] = [12, 26, 46, 72, 96]  ## How many come, by Stakes.Stage.
const TALL := 1.7        ## Metres from foot to tip of the hat at size 1.
const BIG := 1.65        ## Their size, close to a tank's, so that they can be made out from up there.
const STEP := 0.9        ## Every row stands this much higher than the one in front.
const FAR_ROWS := 3      ## Behind the far edge.
const SIDE_ROWS := 2
const ROW := 2.1         ## From row to row...
const SEAT := 2.15       ## ...and from one to the next.
const EDGE := 2.2        ## From the edge of the floor to the first row.
const JUMP := 0.42       ## Seconds a jump takes.
const LONG := 1.6        ## Seconds of cheering for a knockout.

var _key := []
var _fans: Array[MultiMeshInstance3D] = []
var _seats: Array[Dictionary] = []   # node, no, at, turn, size, off, c
var _most := 0           # the latest stage of the match they have come for
var _joy := 0.0          # seconds of cheering left
var _joy_c := -1
var _up := 0.0           # how excited everyone is without a reason, 0 to 1


func clear() -> void:
	for n in _fans:
		n.queue_free()
	_fans.clear()
	_seats.clear()
	_key = []
	_joy = 0.0
	_most = 0


func cheer(seconds := LONG, c := -1) -> void:
	_joy = maxf(_joy, seconds)
	_joy_c = c


## Once a round, and cheap to repeat. Nobody goes home before the match is over, even if a rival catches up and the end is further away again.
## `bar`: a boss's health is on screen above the middle of the far edge, so nobody stands there. `players` are the roster's, `ground` is how high the first row stands.
func seat(stage: int, players: Array, ground: float, bar := false) -> void:
	stage = maxi(stage, _most)
	var share := players.map(func(p): return [p.c, p.wins])
	var now := [stage, share, ground, bar, Style.ACTIVE, Style.CLEAR]
	if now == _key:
		return
	var joy := _joy
	clear()
	_key = now
	_most = stage
	_joy = joy
	_up = [0.0, 0.1, 0.25, 0.6, 1.0][stage]
	if players.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # the same places all match long, so more join and nobody moves
	var places := _places(rng).filter(func(at): return not bar or at.y < STEP / 2.0 or absf(at.x) > 13.0)
	var many := mini(FULL[stage], places.size())
	var tickets := []
	for p in players:
		for i in 1 + p.wins * 2:
			tickets.append(int(p.c))
	var who := {}
	for i in many:
		var c: int = tickets[i % tickets.size()] if i >= players.size() else int(players[i].c)
		who.get_or_add(c, []).append(places[i])
	for c: int in who:
		var node := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _fan(c)
		mm.instance_count = who[c].size()
		node.multimesh = mm
		node.material_override = Shapes.merged_paint(0.05)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 30, 120))
		add_child(node)
		_fans.append(node)
		for i in who[c].size():
			var at: Vector3 = who[c][i] + Vector3(0, ground, 0)
			_seats.append({"mm": mm, "no": i, "at": at, "turn": atan2(-at.x, -at.z) + rng.randf_range(-0.2, 0.2), "size": BIG * rng.randf_range(0.88, 1.12), "off": rng.randf(), "c": c})
	pose(0.0, 0.0)


func pose(dt: float, time: float) -> void:
	if _seats.is_empty():
		return
	_joy = maxf(0.0, _joy - dt)
	var joy := minf(1.0, _joy * 2.5)
	for s in _seats:
		var glad := joy * (1.0 if _joy_c < 0 or s.c == _joy_c else 0.55)
		var beat: float = fposmod(time / JUMP + s.off * (0.6 if glad > 0.0 else 7.0), 1.0 if glad > 0.0 else 7.0 - 4.5 * _up)
		var hop := maxf(0.0, sin(minf(beat, 1.0) * PI)) * maxf(glad * 1.6, 0.45 * _up)
		var lean: float = sin(time * 1.6 + s.off * TAU) * (0.05 + 0.06 * _up)
		var body := Basis(Vector3.UP, s.turn) * Basis(Vector3.BACK, lean)
		s.mm.set_instance_transform(s.no, Transform3D(body.scaled_local(Vector3(1.0, 1.0 + 0.12 * hop, 1.0) * s.size), s.at + Vector3(0, hop, 0)))


## Where they stand, in the order they come: the front rows fill up first, and people spread out rather than bunch up.
static func _places(rng: RandomNumberGenerator) -> Array:
	var rows := []
	var half := ArenaStyle.HALF
	for row in FAR_ROWS:
		var out := []
		var z := -half.y - EDGE - row * ROW
		var n := int((half.x * 2.0 + row * 2.0) / SEAT)
		for i in n:
			out.append(Vector3((i + 0.5 * (row % 2) - (n - 1) / 2.0) * SEAT, row * STEP, z))
		rows.append(out)
	for row in SIDE_ROWS:
		var n := int(half.y * 1.5 / SEAT)
		for i in n:
			for side in [-1.0, 1.0]:
				rows[mini(row + 1, rows.size() - 1)].append(Vector3(side * (half.x + EDGE + row * ROW), row * STEP, -half.y + (i + 0.5 * (row % 2)) * SEAT))
	var all := []
	for row: Array in rows:
		for i in range(row.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var keep: Vector3 = row[i]
			row[i] = row[j]
			row[j] = keep
		all.append_array(row)
	return all.map(func(at: Vector3): return at + Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.2, 0.2)))


## Looks along +Z.
static func _fan(c: int) -> ArrayMesh:
	var colour: Color = Shapes.COLOURS[c % Shapes.COLOURS.size()]
	var skin := Color("f2cfa4")
	var up := func(y: float, z := 0.0, x := 0.0): return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	return Shapes.merge([
		[Shapes.rod(0.44, 0.24, 0.7, 8), up.call(0.35), colour.darkened(0.25)],
		[Shapes.ball(0.3, 1.0, false), up.call(0.85), skin],
		[Shapes.rod(0.055, 0.055, 0.11, 4), up.call(0.9, 0.28, -0.11), Color("2a2030")],
		[Shapes.rod(0.055, 0.055, 0.11, 4), up.call(0.9, 0.28, 0.11), Color("2a2030")],
		[Shapes.rod(0.46, 0.46, 0.06, 10), up.call(1.03), colour],
		[Shapes.rod(0.3, 0.02, TALL - 1.05, 8), up.call(1.05 + (TALL - 1.05) / 2.0), colour],
	])
