class_name ArenaView
extends Node3D
## Everything you see around the tanks: board, walls, desk, light, and how the house rules look.
## This file knows when things happen. How they look is the job of the current ArenaStyle.
## Walls, gaps and moving pieces come straight from Maps and lava from the snapshot, so what you see is what you hit. The floor's top is y = 0.
##
##   setup(map, rules, broken)   on a new round. Cheap to repeat with the same values. Also notices a new style.
##   pose(snapshot, dt, time, me, clock)   every frame. `me` is your own living tank's arena position, for Lights Out.
##       `clock` is the game time in seconds to draw moving pieces at. Without it they follow the snapshot's own time.
##   on_event(event)   each snapshot event once.
##   camera_pose(aspect)   a framing that shows the whole board, for CAMERA_FOV.

const HALF := ArenaStyle.HALF
static var SIM: Script = load("res://scripts/sim.gd")
const BLAST := 64.0 * Shapes.U  ## Meteor blast radius.
const CAMERA_FOV := 35.0
const CAMERA_TILT := 56.0

var style: ArenaStyle
var _key := []
var _broken := 0
var _root: Node3D
var _floor: ShaderMaterial
var _walls: Array[Node3D] = []
var _movers := false
var _squash := {}     # bumper -> how much it is still squashed
var _rocks := {}
var _scorch: Array[Vector4] = []
var _next_scorch := 0
var _night: ShaderMaterial
var _night_quad: MeshInstance3D
var _night_amount := 0.0
var _target_mat: ShaderMaterial
var _gusts: Array[Dictionary] = []
var _wind := 0.0
var _show: FloorShow


func has(rule: String) -> bool:
	return style.has(rule)


func setup(map: int, rules: Array, broken := 0) -> void:
	var now := ArenaStyle.current()
	if [map, rules, now] == _key:
		_set_broken(broken, false)
		return
	_key = [map, rules.duplicate(), now]
	style = now
	if _root:
		remove_child(_root)
		_root.queue_free()
	_root = Node3D.new()
	add_child(_root)
	_walls.clear(); _rocks.clear(); _gusts.clear(); _squash.clear()
	_broken = 0
	style.begin(_root, map, rules)
	style.light()
	_floor = style.floor_material()
	_scorch.clear()
	_scorch.resize(16)
	_scorch.fill(Vector4.ZERO)
	_floor.set_shader_parameter("scorch", _scorch)
	var plane := PlaneMesh.new()
	plane.size = HALF * 2.0
	Shapes.put(_root, plane, _floor, Vector3.ZERO, Vector3.ZERO, false)
	if has("hole") and not Maps.over_gap(map, Vector2(Sim.W, Sim.H) / 2.0):
		style.pit()
	style.rim()
	style.scenery()
	_map_floor(map)
	_movers = false
	for s in Maps.solids(map, 0, 0.0):
		_walls.append(_piece(map, s))
		_movers = _movers or s.moves
	var mouths := Maps.tubes(map)
	for i in mouths.size():
		style.tube(Shapes.at(mouths[i].at.x, mouths[i].at.y), mouths[i].out, i / 2)
	if has("wind"):
		for i in 26:
			var kind := int(i >= 20)
			var at := Vector2(style.rng.randf_range(-HALF.x, HALF.x), style.rng.randf_range(-HALF.y, HALF.y))
			_gusts.append({"node": style.gust(_root, kind), "at": at, "speed": style.rng.randf_range(13.0, 20.0) * (0.7 if kind else 1.0), "kind": kind, "off": i * 1.7})
	_show = FloorShow.new()
	_root.add_child(_show)
	_show.build(style.danger, has("spin"), has("quake"))
	_night = ArenaStyle.load_shader("res://arenas/lights_out.gdshader", {"dark": style.dark, "shine_from": style.shine_from, "shine_to": style.shine_to})
	_night.render_priority = 100
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_night_quad = Shapes.put(_root, q, _night, Vector3.ZERO, Vector3.ZERO, false)
	_night_quad.extra_cull_margin = 16384.0
	_night_quad.visible = false
	_night_amount = 0.0
	_target_mat = ArenaStyle.load_shader("res://arenas/target.gdshader", {"col": style.danger, "dashes": style.danger_dashes, "disc_col": style.danger_disc})
	_set_broken(broken, false)


## Takes everything away, light included, until the next setup().
func clear() -> void:
	if _root:
		remove_child(_root)
		_root.queue_free()
	_root = null
	_key = []


func _piece(map: int, s: Maps.Solid) -> Node3D:
	var e := Maps.spec(map, s.i)
	if s.is_round:
		var at := Shapes.at(e.at.x, e.at.y)
		return style.bumper(at, s.r * Shapes.U) if s.bumper else style.arm(at, float(e.arm) * Shapes.U, s.r * Shapes.U)
	if s.tunnel:  # style.tube() draws it
		var none := Node3D.new()
		_root.add_child(none)
		return none
	return style.sliding_wall(s.rect) if s.moves else style.soft_wall(s.rect) if s.soft else style.wall(s.rect)


## Gaps, patches and tracks: the floor and desk shaders need to know them, and gaps need sides.
func _map_floor(map: int) -> void:
	var gaps: Array[Vector4] = []
	for g: Rect2 in Maps.gaps(map):
		gaps.append(_corners(g))
	var patches: Array[Vector4] = []
	var kinds: Array[Vector3] = []
	for f: Dictionary in Maps.patches(map):
		patches.append(_corners(f.box))
		var push: Vector2 = f.get("push", Vector2.ZERO)
		kinds.append(Vector3(["belt", "glue", "slick"].find(f.kind), push.x, push.y))
	var tracks: Array[Vector4] = []
	for i in Maps.LIST[map].solids.size():
		var e := Maps.spec(map, i)
		if e.has("slide"):
			tracks.append(_corners(Rect2(e.box.position - e.slide.abs(), e.box.size + e.slide.abs() * 2.0)))
	for m: ShaderMaterial in [_floor, style.desk_mat]:
		if m:
			m.set_shader_parameter("gap_n", gaps.size())
			m.set_shader_parameter("gaps", _fill(gaps, 16, Vector4.ZERO))
	_floor.set_shader_parameter("patch_n", patches.size())
	_floor.set_shader_parameter("patches", _fill(patches, 8, Vector4.ZERO))
	_floor.set_shader_parameter("patch_kind", _fill(kinds, 8, Vector3.ZERO))
	_floor.set_shader_parameter("track_n", tracks.size())
	_floor.set_shader_parameter("tracks", _fill(tracks, 4, Vector4.ZERO))
	if gaps:
		_gap_sides(map)


func _corners(r: Rect2) -> Vector4:
	return Vector4(r.position.x, r.position.y, r.end.x, r.end.y)


func _fill(list: Array, n: int, with: Variant) -> Array:
	while list.size() < n:
		list.append(with)
	return list


## A side wherever a gap ends, also at the edge of the arena, and one dark bottom under everything.
func _gap_sides(map: int) -> void:
	var look := style.gap_look()
	var depth: float = look.get("depth", 3.5)
	look.depth = depth
	var xs := [0.0, Sim.W]
	var ys := [0.0, Sim.H]
	for g: Rect2 in Maps.gaps(map):
		xs += [g.position.x, g.end.x]
		ys += [g.position.y, g.end.y]
	xs.sort(); ys.sort()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in xs.size() - 1:
		for j in ys.size() - 1:
			var cell := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			var mid := cell.get_center()
			if not cell.has_area() or not Maps.over_gap(map, mid):
				continue
			for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var edge := mid + side * cell.size / 2.0
				var past := edge + side * 0.5
				if Rect2(0, 0, Sim.W, Sim.H).has_point(past) and Maps.over_gap(map, past):
					continue
				var along := side.orthogonal() * cell.size / 2.0
				_quad(st, Shapes.at(edge.x - along.x, edge.y - along.y), Shapes.at(edge.x + along.x, edge.y + along.y), Vector3(0, -depth, 0), Vector3(-side.x, 0, -side.y))
			var a := Shapes.at(cell.position.x, cell.position.y, -depth)
			_quad(st, a, a + Vector3(cell.size.x * Shapes.U, 0, 0), Vector3(0, 0, cell.size.y * Shapes.U), Vector3.UP)
	Shapes.put(_root, st.commit(), ArenaStyle.load_shader("res://arenas/cut.gdshader", look), Vector3.ZERO, Vector3.ZERO, false)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, down: Vector3, normal: Vector3) -> void:
	for v: Vector3 in [a, b, b + down, a, b + down, a + down]:
		st.set_normal(normal)
		st.add_vertex(v)


# --- every frame ---

func pose(s: Dictionary, dt: float, time: float, me := Vector2(-1, -1), clock := -1.0) -> void:
	if not _root:
		return
	_set_broken(s.broken, true)
	if _movers:
		_pose_movers(clock if clock >= 0.0 else s.get("t", 0) / 1000.0)
	for i in _squash.keys():
		_squash[i] = move_toward(_squash[i], 0.0, dt * 4.0)
		var wide: float = 1.0 + 0.22 * sin(_squash[i] * PI)
		_walls[i].scale = Vector3(wide, 2.0 - wide, wide)
		if _squash[i] == 0.0:
			_squash.erase(i)
	_floor.set_shader_parameter("lava", s.lava)
	_floor.set_shader_parameter("swap", clampf(s.swap / 7.0, 0.0, 1.0) if has("swap") else -1.0)
	var faded := false
	for i in _scorch.size():
		if _scorch[i].w > 0.0:
			_scorch[i].w = maxf(0.0, _scorch[i].w - dt / 14.0)
			faded = true
	if faded:
		_floor.set_shader_parameter("scorch", _scorch)
	style.animate(time)
	if _gusts:
		_pose_gusts(s, dt, time)
	_pose_rocks(s.meteors, dt, time)
	_show.pose(s.get("quake", 0.0), dt, time)
	var dark: bool = has("fog") and s.ph == Sim.Ph.FIGHT and me.x >= 0.0
	_night_amount = move_toward(_night_amount, float(dark), dt * 2.5)
	_night_quad.visible = _night_amount > 0.0
	_night.set_shader_parameter("amount", _night_amount)
	if dark:
		var at := Shapes.at(me.x, me.y)
		_night.set_shader_parameter("centre", Vector2(at.x, at.z))


func _pose_movers(clock: float) -> void:
	for s in Maps.solids(_key[0], _broken, clock):
		if s.moves:
			var mid := s.middle()
			_walls[s.i].position = Shapes.at(mid.x, mid.y)
			if s.is_round:
				_walls[s.i].rotation.y = -(s.b - s.a).angle()


## Streaks and paper planes that show which way the wind pushes bolts. The direction comes from the simulation.
func _pose_gusts(s: Dictionary, dt: float, time: float) -> void:
	_wind = lerp_angle(_wind, SIM.call("wind_angle", s.get("t", 0) / 1000.0), 1.0 - exp(-4.0 * dt))
	var way := Vector2.from_angle(_wind)
	for g in _gusts:
		var span := HALF + Vector2(1.0, 1.0)
		g.at = (g.at + way * g.speed * dt + span).posmodv(span * 2.0) - span
		var edge: float = minf(HALF.x - absf(g.at.x), HALF.y - absf(g.at.y))  # shrinks away at the edges instead of popping
		var sway := sin(time * 3.0 + g.off)
		g.node.position = Vector3(g.at.x, (4.6 + sway * 0.4) if g.kind else 0.3, g.at.y)
		g.node.rotation = Vector3(sway * 0.35 if g.kind else 0.0, -_wind + sway * 0.12, 0)
		g.node.scale = Vector3.ONE * clampf(edge / 2.0, 0.01, 1.0)


func _pose_rocks(list: PackedInt32Array, dt: float, time: float) -> void:
	var seen := {}
	for i in range(0, list.size() - 2, 3):
		var id := Vector2i(list[i], list[i + 1])
		var left := list[i + 2] / 100.0
		seen[id] = true
		if not _rocks.has(id):
			_rocks[id] = _new_rock(id, left)
		var r: Dictionary = _rocks[id]
		r.k = maxf(0.0, r.k - dt / 1.2)  # keep falling smoothly between network updates
		if absf(r.k - left) > 0.12:
			r.k = left
		r.mark.set_instance_shader_parameter("fall", r.k)
		r.rock.position.y = 1.0 + r.k * 26.0
		r.rock.position.x = -r.k * 7.0
		r.ball.rotation = Vector3(time * 5.0, time * 3.0, 0)
	for id in _rocks.keys():
		if not seen.has(id):
			_rocks[id].node.queue_free()
			_rocks.erase(id)


func _new_rock(id: Vector2i, k: float) -> Dictionary:
	var n := Node3D.new()
	n.position = Shapes.at(id.x, id.y)
	_root.add_child(n)
	var plane := PlaneMesh.new()
	plane.size = Vector2(BLAST, BLAST) * 2.0
	var mark := Shapes.put(n, plane, _target_mat, Vector3(0, 0.04, 0), Vector3.ZERO, false)
	var model := style.rock_model(n)
	return {"node": n, "mark": mark, "rock": model[0], "ball": model[1], "k": k}


func _set_broken(mask: int, loud: bool) -> void:
	if mask == _broken:
		return
	for i in _walls.size():
		var gone := bool(mask >> i & 1)
		if gone == bool(_broken >> i & 1):
			continue
		_walls[i].visible = not gone
		var old := _root.get_node_or_null("Rubble%d" % i)
		if old:
			old.free()
		if gone:
			_rubble(i, loud)
	_broken = mask


## Flat bits you can clearly drive over, and flying ones when it breaks in front of you.
func _rubble(i: int, loud: bool) -> void:
	var e := Maps.spec(_key[0], i)
	var reach: float = e.get("bumper", e.get("arm", 0.0))  # round things leave a round-ish heap in the middle
	var rect: Rect2 = e.box if e.has("box") else Rect2(e.at, Vector2.ZERO).grow(minf(reach, 60.0))
	var n := Node3D.new()
	n.name = "Rubble%d" % i
	n.position = _walls[i].position
	_root.add_child(n)
	var size := rect.size * Shapes.U
	for k in int(size.x * size.y * 0.9) + 4:
		var at := Vector3(style.rng.randf_range(-0.5, 0.5) * size.x, 0.04, style.rng.randf_range(-0.5, 0.5) * size.y)
		if has("hole") and (n.position + at).length() < ArenaStyle.HOLE + 0.5:
			continue
		style.scrap(n, at)
	if loud:
		_burst(_walls[i].position + Vector3(0, 0.8, 0), Vector3(size.x, 1.0, size.y) / 2.0, 30, 8.0, "wall")


func _burst(at: Vector3, spread: Vector3, amount: int, speed: float, kind: String) -> void:
	var p := CPUParticles3D.new()
	var bits := style.debris(kind)
	p.mesh = bits[0]
	p.material_override = bits[1]
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = spread
	p.amount = amount
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -22, 0)
	p.angle_max = 360.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1)); shrink.add_point(Vector2(0.6, 0.9)); shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	p.position = at
	_root.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func on_event(e: Array) -> void:
	if not _root:
		return
	match int(e[1]):
		Sim.Ev.BOOM:
			_scorch[_next_scorch] = Vector4(e[2], e[3], maxf(20.0, e[4]), 1.0)
			_next_scorch = (_next_scorch + 1) % _scorch.size()
			_floor.set_shader_parameter("scorch", _scorch)
		Sim.Ev.FALL:
			_drop_hat(Shapes.at(e[2], e[3]), int(e[4]))
		Sim.Ev.BUMP:
			for w in Maps.solids(_key[0], _broken, 0.0):
				if w.bumper and w.touches(Vector2(e[2], e[3]), 40.0):
					_squash[w.i] = 1.0
		Sim.Ev.LAND:
			_burst(Shapes.at(e[2], e[3], 0.15), Vector3(0.9, 0.1, 0.9), 10, 4.5, "dust")


## Someone fell in: their hat goes down spinning and a puff comes up.
func _drop_hat(at: Vector3, who: int) -> void:
	_burst(at + Vector3(0, -0.6, 0), Vector3(0.8, 0.1, 0.8), 14, 7.0, "dust")
	var hat := Shapes.put(_root, Shapes.hat(1.1, 1.9, 0.5), Shapes.paint(Shapes.COLOURS[who % Shapes.COLOURS.size()]), at + Vector3(0, 0.6, 0))
	var fall := hat.create_tween().set_parallel()
	fall.tween_property(hat, "position:y", -3.0, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(hat, "rotation", Vector3(1.5, 9.0, 0.8), 0.7)
	fall.tween_property(hat, "scale", Vector3.ONE * 0.15, 0.7).set_ease(Tween.EASE_IN)
	fall.chain().tween_callback(hat.queue_free)


## The nearest camera position that keeps the whole board in view, with a margin for its rim.
func camera_pose(aspect := 16.0 / 9.0) -> Transform3D:
	var tilt := deg_to_rad(CAMERA_TILT)
	var turn := Basis(Vector3.RIGHT, -tilt)
	var tall := tan(deg_to_rad(CAMERA_FOV) / 2.0)
	var need := 0.0
	for x in [-HALF.x - 2.0, HALF.x + 2.0]:
		for z in [-HALF.y - 2.5, HALF.y + 2.0]:
			var v: Vector3 = Vector3(x, 0, z) * turn  # in camera space, before moving back
			need = maxf(need, v.z + maxf(absf(v.x) / (tall * aspect), absf(v.y) / tall))
	return Transform3D(turn, turn.z * need)
