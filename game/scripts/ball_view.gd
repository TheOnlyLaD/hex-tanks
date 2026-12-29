class_name BallView
extends Node3D
## Cauldron Ball: the balls, and a cauldron set into the floor in each player's corner. What they do is in sim_ball.gd.

const SOUP: Array[Color] = [Color("8fe04a"), Color("ffd23f"), Color("ff9a2c")]   ## Calm, simmering, about to boil over.
const DROP := 0.45           ## Seconds a new ball takes to come down.
const STEPS := 14
const BLOBS := 9             ## Drops of soup that fly when a ball lands in it.

var _pots := {}              # corner -> {node, c, spills, soup, lids, lamps, t}
var _balls: Array[Dictionary] = []


## `balls` is a list of [Vector2, whether it is still waiting], `pots` as in the snapshot.
func pose(balls: Array, pots: Array, dt: float, time: float) -> void:
	visible = not pots.is_empty()
	if not visible:
		return
	var open := {}
	for q in pots:
		open[q[1]] = q
	for i in 4:  # a corner that is nobody's has a lid on it from the start
		var q: Array = open.get(i, [-1, i, Modes.BALL.spills])
		if not _pots.has(i) or _pots[i].c != q[0]:
			if _pots.has(i):
				_pots[i].node.queue_free()
			_pots[i] = _new_pot(i, q[0])
			Weld.weld(_pots[i].node, Weld.held(self))
		_pose_pot(_pots[i], q[2], dt, time)
	while _balls.size() < balls.size():
		_balls.append(_new_ball())
	for i in _balls.size():
		var on: bool = i < balls.size() and not balls[i][1]
		var b := _balls[i]
		b.node.visible = on
		b.shade.visible = on
		if not on:
			b.at = Vector2.INF
			continue
		_pose_ball(b, balls[i][0], dt)


func _pose_ball(b: Dictionary, at: Vector2, dt: float) -> void:
	var r := SimBall.SIZE * Shapes.U
	if b.at == Vector2.INF or at.distance_to(b.at) > Sim.SWAP_FROM:
		b.drop = 1.0
	else:
		var way := Shapes.at(at.x, at.y) - Shapes.at(b.at.x, b.at.y)
		if way.length() > 0.0005:
			b.node.basis = (Basis(Vector3.UP.cross(way).normalized(), way.length() / r) * b.node.basis).orthonormalized()
	b.at = at
	b.drop = move_toward(b.drop, 0.0, dt / DROP)
	b.node.position = Shapes.at(at.x, at.y, r + b.drop * b.drop * 14.0)
	b.shade.position = Shapes.at(at.x, at.y, 0.04)
	b.shade.scale = Vector3.ONE * (1.0 - b.drop * 0.6)


func _new_ball() -> Dictionary:
	var r := SimBall.SIZE * Shapes.U
	var pieces := [[Shapes.ball(r), Transform3D.IDENTITY, Color("fffdf6")]]
	var c := [Color("ff5a2c"), Color("38a9e0"), Color("ffc21f")]
	for i in 3:  # three stripes around it, so that you can see it roll
		var turn := Basis(Vector3.FORWARD, i * PI / 3.0)
		pieces.append([Shapes.rod(r * 1.012, r * 1.012, r * 0.34, 28), Transform3D(turn, Vector3.ZERO), c[i]])
	for s in [-1.0, 1.0]:
		pieces.append([Shapes.star(5, r * 0.5, r * 0.24, 0.14), Transform3D(Basis(Vector3.UP, PI / 2.0 - s * PI / 2.0), Vector3(0, 0, s * r * 0.98)), Color("ee5f96")])
	var node := Shapes.put(self, Shapes.merge(pieces), Shapes.merged_paint(0.07))
	var shade := Shapes.put(self, Shapes.cutout(Shapes.circle(20, r * 1.25), 0.02), Shapes.glass(Color("26170f"), 0.3), Vector3.ZERO, Vector3(-PI / 2, 0, 0), false)
	return {"node": node, "shade": shade, "at": Vector2.INF, "drop": 0.0}


func _pose_pot(p: Dictionary, spills: int, dt: float, time: float) -> void:
	if p.spills != spills:
		if p.spills >= 0 and spills > p.spills:
			p.t = 1.0
		p.spills = spills
		var shut: bool = spills >= Modes.BALL.spills
		p.lid.visible = shut
		p.soup.visible = not shut
		if not shut:
			p.soup.material_override = Shapes.paint(SOUP[mini(spills, 2)], 0.0, 0.5)
		for i in p.lamps.size():
			p.lamps[i].visible = not shut and i < Modes.BALL.spills - spills
	p.t = maxf(0.0, p.t - dt * 1.4)
	p.soup.position.y = 0.17 + 0.03 * sin(time * (2.0 + spills * 2.0)) + p.t * 0.4
	for i in p.rise.size():
		var k := fmod(time * (0.5 + spills * 0.35) + i * 0.37, 1.0)
		p.bubbles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(0.01, sin(k * PI)) * (0.8 + 0.2 * spills)), p.rise[i]))
	p.lid.position.y = 0.12 + p.t * p.t * 2.0
	var beat := floorf(time * 12.0) / 12.0
	p.swirl.rotation.y = sin(beat * (0.5 + 0.3 * spills)) * 0.22
	for i in p.toppings.size():
		var f: Node3D = p.toppings[i]
		f.position.y = 0.1 + 0.1 * sin(beat * 2.0 + i * 2.0)
		f.rotation = Vector3(0.15 * sin(beat * 1.6 + i), f.rotation.y, 0.2 * sin(beat * 1.9 + i * 1.7))
	var k2: float = 1.0 - p.t
	for i in p.blobs.size():
		var b: MeshInstance3D = p.blobs[i]
		b.visible = p.t > 0.02
		if b.visible:
			var a: float = 0.12 + (i + 0.5) * (PI / 2.0 - 0.24) / p.blobs.size()
			var far: float = SimBall.POT * Shapes.U * (0.45 + (0.55 + 0.35 * (i * 5 % 3)) * k2)
			b.position = Vector3(cos(a) * p.into.x * far, 0.3 + (9.0 + 5.0 * (i * 7 % 4)) * k2 * p.t, sin(a) * p.into.y * far)
			b.scale = Vector3.ONE * (0.4 + 0.9 * p.t)
			b.material_override = p.soup.material_override


## Everything is built around the corner itself, reaching into the arena.
func _new_pot(i: int, c: int) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	var at := SimBall.corner(i)
	node.position = Shapes.at(at.x, at.y)
	var into := Vector2(1 - 2 * (i & 1), 1 - 2 * (i >> 1))
	var r := SimBall.POT * Shapes.U
	var mine: Color = Shapes.COLOURS[c] if c >= 0 else Color("8f8a80")
	var iron := Color("3b3a40")
	_lay(node, into, 0.0, r * 1.15, Shapes.paint(iron, 0.06), 0.04, 0.16)
	_lay(node, into, r * 1.0, r * 1.12, Shapes.paint(mine, 0.05), 0.22, 0.3)
	_lay(node, into, r * 0.93, r * 1.0, Shapes.paint(iron.lightened(0.22), 0.04), 0.28, 0.42)  # the lip of the pot
	var rivets := []
	for k in 6:
		var a := 0.12 + k * (PI / 2.0 - 0.24) / 5.0
		rivets.append([Shapes.ball(0.15, 0.6, false), Transform3D(Basis.IDENTITY, Vector3(cos(a) * into.x, 0.0, sin(a) * into.y) * r * 0.965 + Vector3(0, 0.5, 0)), Color("93a0a6")])
	var soup := _lay(node, into, 0.0, r * 0.95, Shapes.paint(SOUP[0], 0.0, 0.5), 0.05, 0.06)
	# what follows lies in the soup, which is on its back: these stand upright again
	var top := Node3D.new()
	top.rotation.x = PI / 2
	soup.add_child(top)
	var swirl := Node3D.new()
	top.add_child(swirl)
	var st := SurfaceTool.new()
	for ring in [[0.26, 0.31, 0.5, 1.15], [0.46, 0.52, 0.3, 0.95], [0.6, 0.64, 0.75, 1.3], [0.75, 0.8, 0.32, 0.85]]:
		st.append_from(_slab(into, r * ring[0], r * ring[1], 0.03, ring[2], ring[3]), 0, Transform3D.IDENTITY)
	Shapes.put(swirl, st.commit(), Shapes.glass(Color("fffdf6"), 0.4), Vector3(0, 0.05, 0), Vector3(-PI / 2, 0, 0), false)
	var toppings := []
	for k in 3:
		var a: float = [0.42, 1.18, 0.8][k]
		var far: float = r * [0.72, 0.68, 0.4][k]
		var f := Shapes.put(top, Shapes.merge(_topping(k)), Shapes.merged_paint(0.05), Vector3(cos(a) * into.x * far, 0.1, sin(a) * into.y * far), Vector3(0, k * 1.3, 0), false)
		toppings.append(f)
	var blobs := []
	for k in BLOBS:
		blobs.append(Shapes.put(node, Shapes.ball(0.4), Shapes.paint(SOUP[0], 0.0, 0.5), Vector3.ZERO, Vector3.ZERO, false))
		blobs[k].hide()
	var lid := Node3D.new()
	node.add_child(lid)
	_lay(lid, into, 0.0, r * 0.97, Shapes.paint(Color("b98350"), 0.06), 0.1, 0.16)
	for k in 3:  # planks across it
		var a := (k + 0.5) * PI / 6.0
		var out := Vector2(cos(a) * into.x, sin(a) * into.y) * r * 0.5
		Shapes.put(lid, Shapes.box(Vector3(r * 0.86, 0.12, 0.3), 0.03), Shapes.paint(Color("8b5a34"), 0.05), Vector3(out.x, 0.3, out.y), Vector3(0, -out.angle(), 0), false)
	var knob := Vector3(cos(PI / 4) * into.x, 0.0, sin(PI / 4) * into.y) * r * 0.5
	Shapes.put(lid, Shapes.ball(0.5), Shapes.paint(mine, 0.06), knob + Vector3(0, 0.6, 0), Vector3.ZERO, false)
	var lamps := []
	for k in int(Modes.BALL.spills):
		var a := PI / 4.0 + (k - (Modes.BALL.spills - 1) / 2.0) * 0.34
		var spot := Vector3(cos(a) * into.x, 0.0, sin(a) * into.y) * r * 1.06
		rivets.append([Shapes.rod(0.42, 0.42, 0.12, 10), Transform3D(Basis.IDENTITY, spot + Vector3(0, 0.42, 0)), iron])  # stays when the light goes out
		lamps.append(Shapes.put(node, Shapes.ball(0.31), Shapes.paint(Color("fff3b0"), 0.05, 0.9), spot + Vector3(0, 0.55, 0)))
	Shapes.put(node, Shapes.merge(rivets), Shapes.merged_paint(0.03), Vector3.ZERO, Vector3.ZERO, false)
	var rise := []  # where bubbles come up
	for k in 5:
		var a := 0.25 + k * 0.26
		var far := r * (0.35 + 0.13 * (k * 2 % 5))
		rise.append(Vector3(cos(a) * into.x * far, 0.05, sin(a) * into.y * far))
	var bubbles := MultiMeshInstance3D.new()
	bubbles.multimesh = MultiMesh.new()
	bubbles.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	bubbles.multimesh.mesh = Shapes.ball(0.34, 0.7)
	bubbles.multimesh.instance_count = rise.size()
	bubbles.material_override = Shapes.paint(Color("fffdf6"), 0.0, 0.4)
	bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubbles.custom_aabb = AABB(Vector3(-r, -1, -r), Vector3(r * 2.0, 3, r * 2.0))
	top.add_child(bubbles)
	return {"node": node, "c": c, "spills": -1, "soup": soup, "lid": lid, "lamps": lamps, "bubbles": bubbles, "rise": rise, "t": 0.0,
		"into": into, "swirl": swirl, "toppings": toppings, "blobs": blobs}


## What floats in the soup: an eyeball, a bone and a mushroom.
func _topping(k: int) -> Array:
	var flat := Basis(Vector3.RIGHT, PI / 2)
	match k:
		0:
			return [[Shapes.ball(0.62), Transform3D.IDENTITY, Color("fffdf6")], [Shapes.ball(0.34), Transform3D(Basis.IDENTITY, Vector3(0.1, 0.36, 0.12)), Color("38a9e0")], [Shapes.ball(0.18, 1.0, false), Transform3D(Basis.IDENTITY, Vector3(0.14, 0.58, 0.17)), Color("26170f")]]
		1:
			var bone := [[Shapes.rod(0.17, 0.17, 1.2, 8), Transform3D(flat, Vector3(0, 0.12, 0)), Color("fff3d6")]]
			for z in [-0.62, 0.62]:
				for x in [-0.17, 0.17]:
					bone.append([Shapes.ball(0.24, 1.0, false), Transform3D(Basis.IDENTITY, Vector3(x, 0.12, z)), Color("fff3d6")])
			return bone
	return [[Shapes.rod(0.2, 0.26, 0.6, 8), Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), Color("fff3d6")], [Shapes.ball(0.6, 0.65), Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)), Color("9a5fd0")], [Shapes.ball(0.15, 1.0, false), Transform3D(Basis.IDENTITY, Vector3(0.25, 0.8, 0.1)), Color("fffdf6")], [Shapes.ball(0.12, 1.0, false), Transform3D(Basis.IDENTITY, Vector3(-0.2, 0.82, 0.22)), Color("fffdf6")]]


## A flat quarter of a circle, or of a ring if `from` is above 0. A ring can also run from one angle to another.
func _lay(parent: Node3D, into: Vector2, from: float, to: float, paint: Material, height: float, depth: float) -> MeshInstance3D:
	return Shapes.put(parent, _slab(into, from, to, depth), paint, Vector3(0, height, 0), Vector3(-PI / 2, 0, 0), false)


func _slab(into: Vector2, from: float, to: float, depth: float, first := 0.0, last := PI / 2.0) -> Mesh:
	var points := []
	for i in STEPS + 1:
		points.append(Vector2.from_angle(lerpf(first, last, i / float(STEPS))) * to * into * Vector2(1, -1))
	if from > 0.0:
		for i in range(STEPS, -1, -1):
			points.append(Vector2.from_angle(lerpf(first, last, i / float(STEPS))) * from * into * Vector2(1, -1))
	else:
		points.append(Vector2.ZERO)
	if Geometry2D.is_polygon_clockwise(PackedVector2Array(points)):
		points.reverse()
	return Shapes.cutout(points, depth)
