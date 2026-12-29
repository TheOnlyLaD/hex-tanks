class_name MiceView
extends Node3D
## How the wind-up mice of fizzled players look, and their cheese. main.gd says every frame where they are. The rules are in
## sim_mice.gd. A mouse is in its player's colour and much smaller than a tank. Only the fizzled see the cheese.

const SIZE := 1.35           ## Drawn this much bigger than it is, or it would be hard to see.
const TURN := 16.0
const JUMP := 1.7            ## Metres.
const LEAVE := 5.0           ## How fast one shrinks away, per second.
const PINK := Color("ff9fb0")
const BRASS := Color("e8b53a")
const CHEESE := Color("ffcf3a")
const HOLE := Color("d99a1e")

var _mice := {}              # slot -> {node, body, key, ring, at, h, up, flat, size, turn}
var _cheeses := {}           # where -> {node, size}


func clear() -> void:
	for o in _mice.values() + _cheeses.values():
		o.node.queue_free()
	_mice.clear()
	_cheeses.clear()


## `mice` are {c, at, flat, air, mine, dazed}, `cheeses` places.
func pose(mice: Array, cheeses: Array, dt: float, time: float) -> void:
	var here := {}
	for q in mice:
		here[q.c] = true
		if not _mice.has(q.c):
			_mice[q.c] = _new_mouse(q.c, q.at)
		_pose_mouse(_mice[q.c], q, dt, time)
	for c in _mice.keys():
		if not here.has(c):
			_mice[c].size -= dt * LEAVE
			_mice[c].node.scale = Vector3.ONE * SIZE * maxf(0.01, _mice[c].size)
			if _mice[c].size <= 0.0:
				_mice[c].node.queue_free()
				_mice.erase(c)
	for at in cheeses:
		if not _cheeses.has(at):
			var node := make_cheese()
			add_child(node)
			node.position = Shapes.at(at.x, at.y)
			_cheeses[at] = {"node": node, "size": 0.0}
	for at in _cheeses.keys():
		var o: Dictionary = _cheeses[at]
		o.size += dt * (LEAVE if cheeses.has(at) else -LEAVE * 2.0)
		if o.size <= 0.0:
			o.node.queue_free()
			_cheeses.erase(at)
			continue
		o.size = minf(o.size, 1.0)
		o.node.scale = Vector3.ONE * maxf(0.01, o.size) * (1.0 + 0.06 * sin(time * 5.0 + at.x))
		o.node.rotation.y = time * 1.2 + at.y


func _pose_mouse(m: Dictionary, q: Dictionary, dt: float, time: float) -> void:
	var way: Vector2 = q.at - m.at
	var pace := way.length() / maxf(dt, 0.001)
	if pace > 1500.0:  # back up somewhere else, or through a tunnel
		pace = 0.0
	elif pace > 25.0:
		m.h = lerp_angle(m.h, atan2(way.x, way.y), 1.0 - exp(-TURN * dt))
	m.at = q.at
	m.size = minf(1.0, m.size + dt * LEAVE)
	m.up = move_toward(m.up, float(q.air), dt * 7.0)
	m.flat = move_toward(m.flat, float(q.flat), dt * (14.0 if q.flat else 6.0))
	m.turn += dt * (1.0 + pace * 0.05) * (1.0 - m.flat)
	m.node.position = Shapes.at(q.at.x, q.at.y, sin(m.up * PI * 0.5) * JUMP)
	m.node.rotation.y = m.h
	m.node.scale = Vector3.ONE * SIZE * maxf(0.01, m.size)
	m.body.scale = Vector3(1.0 + m.flat * 0.5, maxf(0.12, 1.0 - m.flat * 0.88), 1.0 + m.flat * 0.4)
	m.body.position.y = absf(sin(time * 18.0)) * 0.1 * clampf(pace / 200.0, 0.0, 1.0) * (1.0 - m.flat)
	m.body.rotation.y = sin(time * 14.0) * 0.12 * clampf(pace / 200.0, 0.0, 1.0)
	m.key.rotation.z = m.turn * 3.0
	m.node.visible = not q.dazed or fmod(time, 0.2) < 0.14
	m.ring.visible = q.mine


func _new_mouse(slot: int, at: Vector2) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	var made := make_mouse(slot)
	node.add_child(made[0])
	var ring := Shapes.put(node, Shapes.ring(0.98, 1.16), Shapes.paint(Color.WHITE, 0.0, 0.8), Vector3(0, 0.08, 0), Vector3.ZERO, false)
	return {"node": node, "body": made[0], "key": made[1], "ring": ring, "at": at, "h": 0.0, "up": 0.0, "flat": 0.0, "size": 0.0, "turn": 0.0}


## [the mouse, its key]. It looks toward +z.
static func make_mouse(slot: int) -> Array:
	var out := Node3D.new()
	var c: Color = Shapes.COLOURS[slot % Shapes.COLOURS.size()]
	var dark := Color("2b2320")
	var pieces := [
		[Shapes.ball(0.62, 0.8), Transform3D(Basis.from_scale(Vector3(0.9, 1.0, 1.25)), Vector3(0, 0.5, -0.1)), c],
		[Shapes.ball(0.4), Transform3D(Basis.from_scale(Vector3(0.95, 0.9, 1.2)), Vector3(0, 0.52, 0.72)), c],
		[Shapes.ball(0.11), Transform3D(Basis.IDENTITY, Vector3(0, 0.52, 1.2)), PINK]]
	for x in [-1.0, 1.0]:
		var ear := Basis(Vector3.RIGHT, PI / 2.0 - 0.25)
		pieces.append([Shapes.rod(0.32, 0.32, 0.1, 16), Transform3D(ear, Vector3(x * 0.36, 0.98, 0.5)), c])
		pieces.append([Shapes.rod(0.2, 0.2, 0.13, 14), Transform3D(ear, Vector3(x * 0.36, 0.98, 0.51)), PINK])
		pieces.append([Shapes.ball(0.08), Transform3D(Basis.IDENTITY, Vector3(x * 0.19, 0.66, 1.02)), dark])
		pieces.append([Shapes.rod(0.22, 0.22, 0.14, 14), Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(x * 0.52, 0.22, -0.2)), dark])
	for i in 4:  # the tail, in a curl
		pieces.append([Shapes.box(Vector3(0.1, 0.1, 0.3), 0.04), Transform3D(Basis(Vector3.UP, 0.5 * i), Vector3(0.09 * i * i * 0.6, 0.35, -0.95 - 0.24 * i)), PINK])
	Shapes.put(out, Shapes.merge(pieces), Shapes.merged_paint(0.05))
	var key := Node3D.new()
	key.position = Vector3(0, 0.86, -0.45)
	key.rotation.x = -PI / 2.0 + 0.5
	out.add_child(key)
	var brass := []
	brass.append([Shapes.rod(0.06, 0.06, 0.5, 8), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.2)), BRASS])
	for x in [-1.0, 1.0]:
		brass.append([Shapes.ring(0.1, 0.26), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x * 0.2, 0, 0.5)), BRASS])
	Shapes.put(key, Shapes.merge(brass), Shapes.merged_paint(0.04))
	return [out, key]


static func make_cheese() -> Node3D:
	var node := Node3D.new()
	var wedge := Shapes.put(node, Shapes.cutout([Vector2(-0.75, -0.5), Vector2(0.75, -0.5), Vector2(0.0, 0.85)], 0.62), Shapes.paint(CHEESE, 0.07, 0.25), Vector3(0, 0.42, 0), Vector3(-PI / 2.0, 0, 0))
	for at in [Vector3(-0.25, -0.2, 0.32), Vector3(0.28, -0.05, 0.32), Vector3(0.0, 0.35, 0.32)]:
		Shapes.put(wedge, Shapes.ball(0.13, 0.5), Shapes.paint(HOLE, 0.0), at, Vector3(PI / 2.0, 0, 0), false)
	return node
