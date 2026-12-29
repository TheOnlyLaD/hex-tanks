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
const STIRS := ["Bell", "Blades", "L", "R"]  ## Parts that move and are looked up by name.
const CAMERA_FOV := 35.0
const CAMERA_TILT := 56.0

var style: ArenaStyle
var _key := []
var _broken := 0
var _root: Node3D
var _floor: ShaderMaterial
var _walls: Array[Node3D] = []
var _movers := false
var _cars: Array[Dictionary] = []      # trains: their solid, and which patch of rails is theirs
var _doors := {}      # gate -> its entry in Maps
var _lifts := {}     # doors that bells move -> how far up they are, 0 to 1
var _peeks := {}     # doors and floor about to move -> how much longer they rattle, and whether they were up
var _drops := {}     # floor that drops out once -> how far it is open
var _burnt := Vector2.ZERO  # how far in the lava was lately, and how much of the scorched floor still shows
var _kegs := {}      # keg -> its spot on the floor, and how long it has been gone
var _guns := {}      # cannon -> its barrel, the light on its line, and how long until and since the shot
var _bells := {}     # bell -> how long ago it rang, and its node
var _fans: Array[Node3D] = []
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
var _ice := PackedByteArray()      # how frozen every square of a Rink is, 0 to 255
var _ice_was := PackedByteArray()
var _ice_new := []                # squares that are still freezing
var _ice_map: ImageTexture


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
	_walls.clear(); _rocks.clear(); _gusts.clear(); _squash.clear(); _cars.clear(); _doors.clear(); _lifts.clear(); _peeks.clear(); _drops.clear(); _kegs.clear(); _guns.clear(); _bells.clear(); _fans.clear()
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
	if has("hole") and not Maps.over_gap(map, Vector2(Sim.W, Sim.H) / 2.0, 0.0, 0.0):
		style.pit()
	style.rim()
	style.scenery()
	_movers = false
	for s in Maps.every_solid(map):
		_walls.append(_piece(map, s))
		_movers = _movers or s.moves
	_map_floor(map)
	_show_ice()
	for f: Dictionary in Maps.patches(map):
		if f.kind == "fan":  # one at the end it blows from
			var way: Vector2 = f.push.normalized()
			var half: Vector2 = f.box.size / 2.0
			var from: Vector2 = f.box.get_center() - way * absf(half.dot(way.abs()))
			_fans.append(style.fan(Shapes.at(from.x, from.y), way, absf(half.dot(way.orthogonal().abs())) * 2.0 * Shapes.U))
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
	_join()
	_set_broken(broken, false)


## Fewer things to draw: every wall, prop and moving part becomes one mesh or a few. See weld.gd.
func _join() -> void:
	var moving := Weld.held(style, Weld.held(self))
	for n in _root.get_children():
		if n.get_child_count():  # one by one, so what is out of sight is still left out
			moving[n] = true
	for c in _cars:
		for car in _walls[c.i].get_children():
			moving[car] = true
	for name in STIRS:
		for n in _root.find_children(name, "Node3D", true, false):
			moving[n] = true
	Weld.weld(_root, moving)


## How high what the arena stands on is.
func ground() -> float:
	var from: Script = style.get_script() if style else null
	while from:
		if from.get_script_constant_map().has("DROP"):
			return -from.get_script_constant_map().DROP
		from = from.get_base_script()
	return 0.0


## Takes everything away, light included, until the next setup().
func clear() -> void:
	if _root:
		remove_child(_root)
		_root.queue_free()
	_root = null
	_key = []


func _piece(map: int, s: Maps.Solid) -> Node3D:
	var e := Maps.spec(map, s.i)
	if s.train:
		return _train(map, s, e)
	if e.has("door"):
		_lifts[s.i] = 1.0
		return style.tall_door(s.rect) if s.tall else style.door(s.rect)
	if s.bell:
		var n := style.bell(Shapes.at(s.a.x, s.a.y), s.r * Shapes.U)
		_bells[s.i] = {"node": n.get_node("Bell"), "ago": 9.0, "rest": Sim.GUN_REST if Maps.guns(map, s.i) else 0.0}
		return n
	if s.keg:
		return _keg(s)
	if s.pinata:
		return GoalView.pinata(_root, Shapes.at(s.middle().x, s.middle().y), s.rect.size * Shapes.U)
	if s.sheet:
		var none := Node3D.new()
		_root.add_child(none)
		return none
	if s.gun:
		return _gun(map, s)
	if s.gate:
		_doors[s.i] = e
		return style.tall_door(s.rect) if s.tall else style.door(s.rect)
	if s.is_round and e.has("planet"):
		return style.planet(Shapes.at(s.a.x, s.a.y), s.r * Shapes.U, s.i)
	if s.is_round:
		var at := Shapes.at(e.at.x, e.at.y)
		return style.bumper(at, s.r * Shapes.U) if s.bumper else style.arm(at, float(e.arm) * Shapes.U, s.r * Shapes.U)
	if s.tunnel:  # style.tube() draws it
		var none := Node3D.new()
		_root.add_child(none)
		return none
	if s.tall:
		return style.tall_wall(s.rect)
	return style.sliding_wall(s.rect) if s.moves else style.soft_wall(s.rect) if s.soft else style.wall(s.rect)


## A keg, and the dashes around it that show how far it reaches. While it is gone, a disc grows where the next one will stand.
func _keg(s: Maps.Solid) -> Node3D:
	var at := Shapes.at(s.a.x, s.a.y)
	var red := Shapes.glass(style.danger, 0.5)
	var marks := Node3D.new()
	marks.position = at
	_root.add_child(marks)
	for i in 20:
		var a := i * TAU / 20.0
		Shapes.put(marks, Shapes.box(Vector3(0.12, 0.02, 0.8), 0.0), red, Vector3(cos(a), 0.0, sin(a)) * Maps.KEG_REACH * Shapes.U + Vector3(0, 0.05, 0), Vector3(0, -a, 0), false)
	var disc := Shapes.put(_root, Shapes.rod(s.r * Shapes.U, s.r * Shapes.U, 0.03, 20), red, at + Vector3(0, 0.05, 0), Vector3.ZERO, false)
	disc.visible = false
	_kegs[s.i] = {"disc": disc, "gone": 0.0, "up": 1.0}
	return style.keg(at, s.r * Shapes.U)


## A cannon and the line it fires along, which lights up when its bell has rung.
func _gun(map: int, s: Maps.Solid) -> Node3D:
	var n := style.gun(s.rect, s.gun)
	var line := Maps.gun_line(map, s.i)
	var from := Shapes.at(line[0].x, line[0].y, 0.05)
	var to := Shapes.at(line[1].x, line[1].y, 0.05)
	var long := from.distance_to(to)
	var marks := Node3D.new()
	marks.position = from
	marks.rotation.y = -s.gun.angle()
	_root.add_child(marks)
	var wide := Maps.GUN_BALL * Shapes.U
	var red := Shapes.glass(style.danger, 0.5)
	for k in int(long / 1.6):
		for z in [-wide, wide]:
			Shapes.put(marks, Shapes.box(Vector3(0.8, 0.02, 0.1), 0.0), red, Vector3(k * 1.6 + 0.8, 0, z), Vector3.ZERO, false)
	var light := Shapes.put(_root, Shapes.box(Vector3(long, 0.03, wide * 2.0), 0.0), Shapes.glass(style.danger, 0.45, 0.6), (from + to) / 2.0, Vector3(0, -s.gun.angle(), 0), false)
	light.visible = false
	_guns[s.i] = {"barrel": n.find_child("Barrel", true, false), "light": light, "wait": 0.0, "ago": 9.0}
	return n


## A train, its rails and the tunnels at both ends.
func _train(_map: int, s: Maps.Solid, e: Dictionary) -> Node3D:
	var way: Vector2 = e.ride.normalized()
	var long := absf(e.box.size.dot(way.abs()))
	var wide := absf(e.box.size.dot(way.orthogonal().abs()))
	var n := style.train(Vector3(long, 0, wide) * Shapes.U, s.i)
	n.rotation.y = -way.angle()
	var mid: Vector2 = e.box.get_center()
	var band := Rect2(0, e.box.position.y, Sim.W, wide) if absf(way.x) > 0.5 else Rect2(e.box.position.x, 0, wide, Sim.H)
	_cars.append({"i": s.i, "e": e, "band": band, "long": long})
	for end in [0, 1]:
		var at := Vector2(end * Sim.W, mid.y) if absf(way.x) > 0.5 else Vector2(mid.x, end * Sim.H)
		var inward := Vector3(way.abs().x, 0, way.abs().y) * (1.0 if end == 0 else -1.0)
		style.portal(Shapes.at(at.x, at.y), inward, wide * Shapes.U)
	return n


## Gaps, patches and tracks: the floor and desk shaders need to know them, and gaps need sides.
func _map_floor(map: int) -> void:
	var gaps: Array[Vector4] = []
	for g: Rect2 in Maps.pits(map):
		gaps.append(_corners(g))
	var traps: Array[Vector4] = []
	for f: Dictionary in Maps.traps(map):
		traps.append(_corners(f.box))
	for i: int in Maps.sheets(map):
		traps.append(_corners(Maps.spec(map, i).box))
	var patches: Array[Vector4] = []
	var kinds: Array[Vector3] = []
	for f: Dictionary in Maps.patches(map):
		patches.append(_corners(f.box))
		var push: Vector2 = f.get("push", Vector2.ZERO)
		kinds.append(Vector3(["belt", "glue", "slick", "turn", "fan", "spring"].find(f.kind), f.get("spin", push.x), push.y))
	var tracks: Array[Vector4] = []
	for i in Maps.LIST[map].solids.size():
		var e := Maps.spec(map, i)
		if e.has("slide"):
			tracks.append(_corners(Rect2(e.box.position - e.slide.abs(), e.box.size + e.slide.abs() * 2.0)))
		elif e.has("gate") or e.has("door"):
			tracks.append(_corners(e.box))
	_floor.set_shader_parameter("trap_n", traps.size())
	_floor.set_shader_parameter("traps", _fill(traps.duplicate(), 8, Vector4.ZERO))
	var bands: Array[Vector4] = []
	for c in _cars:
		bands.append(_corners(c.band))
	_floor.set_shader_parameter("rail_n", bands.size())
	_floor.set_shader_parameter("rails", _fill(bands, 4, Vector4.ZERO))
	var cuts := gaps + traps
	_floor.set_shader_parameter("gap_n", gaps.size())
	_floor.set_shader_parameter("gaps", _fill(gaps, 16, Vector4.ZERO))
	if style.desk_mat:
		style.desk_mat.set_shader_parameter("gap_n", cuts.size())
		style.desk_mat.set_shader_parameter("gaps", _fill(cuts.duplicate(), 16, Vector4.ZERO))
	_floor.set_shader_parameter("patch_n", patches.size())
	_floor.set_shader_parameter("patches", _fill(patches, 8, Vector4.ZERO))
	_floor.set_shader_parameter("patch_kind", _fill(kinds, 8, Vector3.ZERO))
	_floor.set_shader_parameter("track_n", tracks.size())
	_floor.set_shader_parameter("tracks", _fill(tracks, 4, Vector4.ZERO))
	if cuts:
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
	if clock < 0.0:
		clock = s.get("t", 0) / 1000.0
	if _movers:
		_pose_movers(clock)
	_pose_timed(clock, dt)
	_pose_bells(dt)
	for f in _fans:
		f.get_node("Blades").rotation.x = time * 14.0
	for i in _squash.keys():
		_squash[i] = move_toward(_squash[i], 0.0, dt * 4.0)
		var wide: float = 1.0 + 0.22 * sin(_squash[i] * PI)
		_walls[i].scale = Vector3(wide, 2.0 - wide, wide)
		if _squash[i] == 0.0:
			_squash.erase(i)
	var win: Dictionary = Maps.LIST[_key[0]].get("win", {})
	if win.get("kind", "") == "pinata" and s.get("ph", -1) in [Sim.Ph.COUNT, Sim.Ph.FIGHT, Sim.Ph.OVER]:
		_walls[win.piece].visible = not GoalView.popped(s.get("goal", []))
	_floor.set_shader_parameter("lava", s.lava)
	if s.lava > _burnt.x or (s.lava == _burnt.x and _burnt.y > 0.0):
		_burnt = Vector2(s.lava, 1.0)
	else:  # it rolled back
		_burnt = Vector2(_burnt.x, _burnt.y - dt / 3.0) if _burnt.y > 0.0 else Vector2(s.lava, 0.0)
	_floor.set_shader_parameter("charred", _burnt)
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
		var lit := PackedVector2Array()  # nobody could play Cauldron Ball without seeing the ball
		for b in s.get("balls", []):
			if not b[2] and lit.size() < 4:
				lit.append(Vector2(Shapes.at(b[0], b[1]).x, Shapes.at(b[0], b[1]).z))
		_night.set_shader_parameter("lit", lit.size())
		if lit:
			_night.set_shader_parameter("balls", lit)


## The floor an Ice Cream Truck has frozen, as in Rink.bits. New ice spreads over a moment.
func set_ice(bits: PackedByteArray, dt: float) -> void:
	if not _root or bits == _ice_was and _ice_new.is_empty():
		return
	if bits != _ice_was:
		if bits.is_empty() or _ice.is_empty():
			_ice.resize(Rink.WIDE * Rink.TALL)
			_ice.fill(0)
			_ice_new.clear()
			_ice_was = PackedByteArray()
		for i in bits.size():
			var fresh := bits[i] & ~(_ice_was[i] if _ice_was else 0)
			for k in 8 if fresh else 0:
				if fresh >> k & 1:
					_ice_new.append(i * 8 + k)
		_ice_was = bits.duplicate()
	for i in _ice_new:
		_ice[i] = mini(255, _ice[i] + maxi(1, roundi(dt * 700.0)))
	_ice_new = _ice_new.filter(func(i): return _ice[i] < 255)
	_show_ice()


func _show_ice() -> void:
	_floor.set_shader_parameter("rink_on", not _ice_was.is_empty())
	if _ice_was.is_empty():
		return
	var image := Image.create_from_data(Rink.WIDE, Rink.TALL, false, Image.FORMAT_L8, _ice)
	if _ice_map:
		_ice_map.update(image)
	else:
		_ice_map = ImageTexture.create_from_image(image)
	_floor.set_shader_parameter("rink", _ice_map)


func _pose_movers(clock: float) -> void:
	for s in Maps.solids(_key[0], _broken, clock):
		if s.moves:
			var mid := s.middle()
			if s.pull > 0.0:  # rolls along its way round
				_walls[s.i].position = Shapes.at(mid.x, mid.y)
				_walls[s.i].rotation.y = -clock * 0.8
				continue
			_walls[s.i].position = Shapes.at(mid.x, mid.y)
			if s.is_round:
				_walls[s.i].rotation.y = -(s.b - s.a).angle()


## Bells swing out after they were rung, and their doors come up fast and go down a little slower.
func _pose_bells(dt: float) -> void:
	for i: int in _lifts:
		var up := not _broken >> i & 1
		var goal := float(up)
		if _peeks.has(i):  # rattles, and one that is down peeks out
			_peeks[i][0] -= dt
			if up != _peeks[i][1] or _peeks[i][0] <= 0.0:
				_peeks.erase(i)
			else:
				goal = (0.9 if up else 0.17) + 0.05 * sin(_peeks[i][0] * 50.0)
		_lifts[i] = move_toward(_lifts[i], goal, dt / (0.1 if up else 0.22))
		_walls[i].position.y = (_lifts[i] - 1.0) * _deep(i)
	for i: int in _bells:
		var b: Dictionary = _bells[i]
		b.ago += dt
		b.node.rotation.z = 0.5 * exp(-b.ago * 2.2) * sin(b.ago * 17.0)
		if b.rest:  # sinks onto its post, and is up again when it can be rung
			b.node.position.y = 2.1 - 0.75 * clampf(minf(b.ago / 0.15, (b.rest - b.ago) / 0.4), 0.0, 1.0)
	for i: int in _kegs:
		var k: Dictionary = _kegs[i]
		var gone := bool(_broken >> i & 1)
		k.gone = k.gone + dt if gone else 0.0
		k.up = 0.0 if gone else minf(1.0, k.up + dt * 5.0)
		k.disc.visible = gone
		k.disc.scale = Vector3.ONE * clampf(k.gone / Sim.KEG_BACK, 0.05, 1.0)
		_walls[i].visible = not gone
		_walls[i].scale = Vector3.ONE * maxf(0.05, k.up + 0.25 * sin(k.up * PI))
		if _peeks.has(i):  # fizzes and swells
			_peeks[i][0] -= dt
			_walls[i].scale *= 1.12 + 0.1 * sin(_peeks[i][0] * 60.0)
			if gone or _peeks[i][0] <= 0.0:
				_peeks.erase(i)
	for i: int in _guns:
		var g: Dictionary = _guns[i]
		g.wait = maxf(0.0, g.wait - dt)
		g.ago += dt
		g.light.visible = g.wait > 0.0 and fmod(g.wait, 0.15) > 0.05
		g.barrel.position.x = -0.9 * exp(-g.ago * 6.0) - 0.25 * float(g.wait > 0.0)


## How far a door sinks until nothing of it shows.
func _deep(i: int) -> float:
	return (ArenaStyle.WALL + 1.6) * ArenaStyle.Pieces.TALL if Maps.spec(_key[0], i).has("tall") else ArenaStyle.WALL + 0.3


## Doors, trapdoors, rails and planets. Each shows danger a moment early and safety a moment late, never the other way.
func _pose_timed(clock: float, dt: float) -> void:
	for i: int in _doors:
		var e: Dictionary = _doors[i]
		var part := Maps.part_of(e, clock)
		var to_shut: float = (float(e.open) - part) * float(e.gate)  # seconds, below 0 once shut
		var up := 1.0
		if to_shut > 0.0:
			up = clampf(1.0 - to_shut / 0.12, 0.0, 1.0)
			if part * float(e.gate) < 0.25:
				up = 1.0 - part * float(e.gate) / 0.25
			elif to_shut < 0.8:  # peeks out and rattles
				up = maxf(up, 0.16 + 0.04 * sin(clock * 50.0))
		_walls[i].position.y = (up - 1.0) * _deep(i)
	var traps := Maps.traps(_key[0])
	var sheets := Maps.sheets(_key[0])
	if traps or sheets:
		var state: Array[Vector2] = []
		for e: Dictionary in traps:
			var since := Maps.part_of(e, clock) * float(e.every)           # seconds since it began to be open
			var left := float(e.every) - since                             # until it is open again
			var shut := since - float(e.open) * float(e.every)             # since it shut, below 0 while open
			var open := 1.0 if shut < 0.0 else maxf(1.0 - shut / 0.2, 1.0 - left / 0.15)
			state.append(Vector2(clampf(open, 0.0, 1.0), float(shut > 0.0 and left < 1.0)))
		for i: int in sheets:
			_drops[i] = move_toward(_drops.get(i, 0.0), float(_broken >> i & 1), dt * 5.0)
			state.append(Vector2(_drops[i], float(_peeks.has(i) and not _broken >> i & 1)))
		_floor.set_shader_parameter("trap_state", _fill(state, 8, Vector2.ZERO))
	if _cars:
		var warn: Array[float] = []
		for c in _cars:
			var way: Vector2 = c.e.ride.normalized()
			var gone := Maps.part_of(c.e, clock) * float(c.e.ride.length())
			var speed: float = c.e.ride.length() / float(c.e.every)
			var room: float = absf(Vector2(Sim.W, Sim.H).dot(way.abs())) + c.long
			var until: float = (c.e.ride.length() - gone) / speed
			warn.append(float(gone < room or until < 1.5))
			for car: Node3D in _walls[c.i].get_children():  # nothing is seen beyond the tunnels
				var at: float = gone - c.long / 2.0 + car.position.x / Shapes.U
				car.visible = at > -40.0 and at < room - c.long + 40.0
		_floor.set_shader_parameter("rail_warn", _fill(warn, 4, 0.0))
	var wells: Array[Vector4] = []
	for s in Maps.solids(_key[0], _broken, clock):
		if s.pull > 0.0:
			wells.append(Vector4(s.a.x, s.a.y, s.reach, s.r))
	_floor.set_shader_parameter("well_n", wells.size())
	if wells:
		_floor.set_shader_parameter("wells", _fill(wells, 4, Vector4.ZERO))


## Streaks and paper planes that show which way the wind pushes bolts. The direction comes from the simulation.
func _pose_gusts(s: Dictionary, dt: float, time: float) -> void:
	_wind = lerp_angle(_wind, SIM.call("wind_angle", s.get("t", 0) / 1000.0), 1.0 - exp(-4.0 * dt))
	var way: Vector2 = Vector2.from_angle(_wind) * (0.3 + 3.5 * SIM.call("gust", s.get("t", 0) / 1000.0))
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
		if Maps.spec(_key[0], i).has("sheet"):  # _pose_timed() opens it
			if not loud:
				_drops[i] = float(gone)
			continue
		if _kegs.has(i):  # _pose_bells() shows it
			if not loud and not gone:
				_kegs[i].up = 1.0
			continue
		if _lifts.has(i):
			if not loud:
				_lifts[i] = float(not gone)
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
	var reach: float = e.get("bumper", e.get("arm", e.get("planet", 0.0)))  # round things leave a round-ish heap in the middle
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
	Weld.weld(n, {})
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
		Sim.Ev.GOAL:
			if Maps.LIST[_key[0]].get("win", {}).get("kind", "") == "pinata":
				_squash[int(Maps.LIST[_key[0]].win.piece)] = 1.0
		Sim.Ev.BELL:
			if _bells.has(e[4]):
				_bells[e[4]].ago = 0.0
				for i: int in Maps.spec(_key[0], e[4]).get("doors", []):
					if _peeks.has(i):  # rung again before it moved
						_peeks.erase(i)
					else:
						_peeks[i] = [6.0, not _broken >> i & 1]  # until it moves. One that comes up waits while a tank stands on it
				for i: int in Maps.guns(_key[0], e[4]):
					_guns[i].wait = Sim.GUN_WARN + 0.2
		Sim.Ev.CRACK:
			if e[5] < 3:  # 3 is a quake
				_peeks[e[4]] = [6.0 if e[5] < 2 else 1.0, not _broken >> e[4] & 1]
		Sim.Ev.GUN:
			if _guns.has(e[4]):
				_guns[e[4]].wait = 0.0
				_guns[e[4]].ago = 0.0
		Sim.Ev.KEG:
			_scorch[_next_scorch] = Vector4(e[2], e[3], Maps.KEG_REACH, 1.0)
			_next_scorch = (_next_scorch + 1) % _scorch.size()
			_floor.set_shader_parameter("scorch", _scorch)
			_burst(Shapes.at(e[2], e[3], 1.0), Vector3(0.8, 0.8, 0.8), 30, 13.0, "wall")
		Sim.Ev.TRAIN:
			_burst(Shapes.at(e[2], e[3], 0.8), Vector3(0.6, 0.4, 0.6), 18, 9.0, "wall")
		Sim.Ev.SPRING:
			_burst(Shapes.at(e[2], e[3], 0.2), Vector3(1.2, 0.1, 1.2), 14, 6.0, "dust")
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
