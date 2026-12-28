class_name SpellsView
extends Node3D
## Bolts, potions, explosions, sparks and flying hats.

const BOLT_HEIGHT := 1.35
const MAX_BITS := 420
const MAX_MINES := 64
const MAX_PUFFS := 90
const MAX_SHOWS := 48      ## With this many one-off meshes about, small ones are left out.
const STEPS := 14.0        ## Paper moves this many times a second, like stop motion.
const SMOKE := Color("efe2c6")

static var detail := 1.0   ## How much flies about, from 0 to 1. Set by Options for the graphics level.
static var flashes := 1.0    ## 0 to 1, set by Options: how bright sudden flashes are
const WAVE := 30.0           ## a bolt this wide, in arena units, from someone with Power Chord is its wave
static var PLAIN: Dictionary = BoltLooks.of([])

var _bolts := MultiMeshInstance3D.new()
var _halos := MultiMeshInstance3D.new()
var _strips := MultiMeshInstance3D.new()   # cut-outs only: the uncoloured part of a bolt's tail
var _trails := MultiMeshInstance3D.new()
var _bits := MultiMeshInstance3D.new()
var _potions := MultiMeshInstance3D.new()
var _corks := MultiMeshInstance3D.new()
var _sparks: Array[Dictionary] = []   # small flying bits
var _shows: Array[Dictionary] = []    # one-off meshes that grow and fade
var _lights: Array[OmniLight3D] = []
var _light_t: Array[float] = []
var _next_light := 0
var _paper := Style.is_a("cardboard") or Style.is_a("ink")   # flat cut-outs that move in steps, instead of light
var _things := {}                     # [kind, colour slot] -> MultiMeshInstance3D, for everything on the floor but potions
var looks := {}                       # colour slot -> what that tank wears, for the pieces it falls into
var _puffs := MultiMeshInstance3D.new()
var _smoke: Array[Dictionary] = []    # paper puffs of smoke and dust
var _shaped := BoltLooks.new()         # draws every bolt that isn't the plain one of the theme
var _chords := {}                     # who has Power Chord
var _cold := {}                       # colour slots whose ward chills everyone near
var _worn := {}                       # colour slot -> what that wizard's bolts look like, see BoltLooks.of()
var flying := []                     # castles' shields in the air: colour, whether it has spikes, place
var anchor := Vector3.INF             # where the tank with a wrecking ball is, for the chain
var _was := {}                        # bolt id -> last position, for the trail direction


func _ready() -> void:
	var bolt := ShaderMaterial.new()
	bolt.shader = preload("res://shaders/bolt.gdshader")
	bolt.set_shader_parameter("heat", Style.pick({"cartoon": 0.8, "night": 0.0, "sweet": 0.0}))
	bolt.set_shader_parameter("power", Style.pick({"cartoon": 1.6, "night": 0.9, "sweet": 0.95}))
	bolt.set_shader_parameter("shine", 1.0 if Style.is_a("sweet") else 0.0)
	var trail := ShaderMaterial.new()
	trail.shader = preload("res://shaders/trail.gdshader")
	var halo := StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.albedo_color = Color(Shapes.INK, 1.0)
	halo.cull_mode = BaseMaterial3D.CULL_FRONT
	var bits := StandardMaterial3D.new()
	bits.vertex_color_use_as_albedo = true
	bits.vertex_color_is_srgb = true
	bits.emission_enabled = true
	bits.emission = Color.WHITE * 0.0
	bits.next_pass = Shapes.outline(0.05)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.9
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 10
	cone.rings = 1
	cone.cap_top = false
	if Style.is_a("ink"):  # a comet: a round head, a flame in its colour and a gold one inside
		_setup(_bolts, Shapes.ball(0.56), Shapes.inked(Color.WHITE, 0.1), Sim.MAX_BOLTS, true)
		_setup(_trails, _flames([[-0.27, 1.5, 0.2], [0.27, 1.5, 0.2]]), Shapes.inked(Color.WHITE, 0.06), Sim.MAX_BOLTS, true)
		_setup(_strips, _flames([[0.0, 2.0, 0.24]]), Shapes.inked(Color("f0b92c"), 0.06), Sim.MAX_BOLTS, false)
		_setup(_bits, Shapes.box(Vector3(0.8, 0.5, 0.5), 0.2, false), Shapes.inked(Color.WHITE, 0.05), MAX_BITS, true)
	elif _paper:
		var card := Shapes.card(Color.WHITE, 0.06, 0.14)
		_setup(_bolts, Shapes.star(5, 0.66, 0.32, 0.12), card, Sim.MAX_BOLTS, true)
		_setup(_trails, Shapes.box(Vector3(1.5, 0.04, 0.16), 0.01, false), Shapes.card(Color.WHITE, 0.03, 0.08), Sim.MAX_BOLTS, true)
		_setup(_strips, _side_strips(), Shapes.card(Color.WHITE, 0.03, 0.08), Sim.MAX_BOLTS, false)
		_setup(_bits, Shapes.box(Vector3(1.0, 0.1, 0.62), 0.02, false), Shapes.card(Color.WHITE, 0.035, 0.1), MAX_BITS, true)
	else:
		_setup(_bolts, Shapes.ball(1.0), bolt, Sim.MAX_BOLTS, true)
		_setup(_halos, Shapes.ball(1.0), halo, Sim.MAX_BOLTS, false)
		_setup(_trails, cone, trail, Sim.MAX_BOLTS, true)
		_setup(_bits, Shapes.ball(0.5, 1.0, false), bits, MAX_BITS, true)
	add_child(_shaped)
	_setup(_potions, Shapes.lathe([Vector2(0.0, 0.0), Vector2(0.5, 0.05), Vector2(0.62, 0.4), Vector2(0.45, 0.75), Vector2(0.17, 0.9), Vector2(0.17, 1.2), Vector2(0.24, 1.25), Vector2(0.0, 1.25)]), Shapes.paint(Style.colour("potion"), 0.05, 0.9), MAX_MINES, false)
	_setup(_corks, Shapes.ball(0.26), _colour_material(), MAX_MINES, true)
	add_child(_strips if _halos.is_inside_tree() else _halos)  # the one this style doesn't use, so it is freed with the rest
	_setup(_puffs, Shapes.cutout(_puff_shape(), 0.1), Shapes.card(Color.WHITE, 0.05, 0.12) if _paper else _colour_material(), MAX_PUFFS, true)
	for i in 6:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.omni_range = 12.0
		l.visible = false
		add_child(l)
		_lights.append(l)
		_light_t.append(0.0)


func _puff_shape() -> Array:
	return range(20).map(func(i): return Vector2.from_angle(i * TAU / 20) * (0.72 + 0.28 * absf(sin(i * TAU / 20 * 2.5))))


func _side_strips() -> ArrayMesh:
	var st := SurfaceTool.new()
	for z in [-0.25, 0.25]:
		st.append_from(Shapes.box(Vector3(1.0, 0.04, 0.16), 0.01, false), 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, z)))
	return st.commit()


## Pointed tongues trailing toward -X. Each is [place across, length, thickness].
func _flames(list: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	for f in list:
		st.append_from(Shapes.rod(f[2], 0.0, f[1], 8), 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0.75 - f[1] / 2.0, 0, f[0])))
	return st.commit()


func _colour_material() -> Material:
	if Style.is_a("ink"):
		return Shapes.inked(Color.WHITE, 0.04)
	if _paper:
		return Shapes.card(Color.WHITE, 0.04)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.next_pass = Shapes.outline(0.04)
	return m


func _setup(node: MultiMeshInstance3D, mesh: Mesh, mat: Material, n: int, coloured: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = coloured
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 60, 120))
	add_child(node)


func clear() -> void:
	_sparks.clear()
	_smoke.clear()
	for s in _shows:
		s.node.queue_free()
	_shows.clear()
	_was.clear()


## The cards of the wizard in this colour. They decide what the bolts look like.
func wear(slot: int, cards: Array) -> void:
	_worn[slot] = BoltLooks.of(cards)
	_cold[slot] = cards.has(Cards.at("snap"))
	_chords[slot] = cards.has(Cards.at("chord"))


## `bolts` is a list of [id, x, y, colour, radius] with smoothed positions.
func pose(bolts: Array, mines: PackedInt32Array, dt: float, time: float) -> void:
	var n := mini(bolts.size(), Sim.MAX_BOLTS)
	var now := {}
	var plain := 0
	_shaped.begin()
	for f in flying:
		_shaped.add_shield(f[0], f[1], f[2], time)
	for i in n:
		var b: Array = bolts[i]
		var at := Shapes.at(b[1], b[2], BOLT_HEIGHT)
		var r: float = maxf(0.3, b[4] * Shapes.U * 1.15)
		var was: Array = _was.get(b[0], [at, Vector3.ZERO, -1.0])
		var step: Vector3 = at - was[0]
		var dir: Vector3 = was[1]
		if step.length() > 3.0:
			dir = Vector3.ZERO  # it jumped across the arena
		elif step.length() > 0.001:
			dir = step.normalized()
		var pace: float = was[2]  # evened out, because news of a bolt comes in jumps
		if dt > 0.0 and step.length() <= 3.0 and _was.has(b[0]):
			var fresh := step.length() / dt / (Cards.BASE.bs * Shapes.U)
			pace = fresh if pace < 0.0 else lerpf(pace, fresh, minf(1.0, dt * 8.0))
		now[b[0]] = [at, dir, pace]
		if b[3] > 4:  # not a bolt at all, see Sim.Kind
			_shaped.add_kind(b[3] - 4, b[0], at, b[4] * Shapes.U, dir, time)
			if b[3] - 4 == Sim.Kind.BALL and anchor != Vector3.INF:
				_shaped.add_chain(anchor + Vector3(0, 1.6, 0), at)
			continue
		if b[4] >= WAVE and _chords.get(b[3], false) and dir != Vector3.ZERO:
			_shaped.add_wave(b[3], at, b[4] * Shapes.U, dir, time)
			continue
		var look: Dictionary = _worn.get(b[3], PLAIN)
		if look != PLAIN:
			_shaped.add(look, b[0], b[3], at, b[4] * Shapes.U, dir, time, pace if pace >= 0.0 else 1.0)
			continue
		if _paper:
			_paper_bolt(plain, b, at, dir, time)
			plain += 1
			continue
		var throb := 1.0 + 0.08 * sin(time * 30.0 + b[0])
		var body := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * r * throb), at)
		_bolts.multimesh.set_instance_transform(plain, body)
		_bolts.multimesh.set_instance_color(plain, Shapes.COLOURS[b[3]].srgb_to_linear())
		_halos.multimesh.set_instance_transform(plain, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (r + 0.07)), at))
		var tail := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), at)
		if dir != Vector3.ZERO:
			var long := 1.4 + r * 3.2
			tail = Transform3D(Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(r, long, r)), at - dir * long * 0.5)
		_trails.multimesh.set_instance_transform(plain, tail)
		_trails.multimesh.set_instance_color(plain, Shapes.COLOURS[b[3]].srgb_to_linear())
		plain += 1
	_was = now
	_shaped.finish()
	for m in [_bolts, _halos, _trails, _strips]:
		if m.multimesh:
			m.multimesh.visible_instance_count = plain

	_pose_mines(mines, time)
	_animate(dt)


## `mines` is x, y and colour + kind * 8. Kinds: 0 potion, 1 glue, 2 sandwich, 3 burning puddle, 4 cardboard twin, 5 gnome, 6 star, 7 the golden hat, 8 flower, 9 its stump.
func _pose_mines(mines: PackedInt32Array, time: float) -> void:
	var used := {}
	var potions := 0
	var beat := floorf(time * 12.0) / 12.0
	for i in mini(MAX_MINES, mines.size() / 3):
		var x := mines[i * 3]
		var y := mines[i * 3 + 1]
		var slot := mini(mines[i * 3 + 2] & 7, 4)
		var kind := mines[i * 3 + 2] >> 3
		var turn := (x * 7 + y * 13) % 628 / 100.0  # from where it lies, so nothing spins when another one goes
		if kind == 0:
			var at := Shapes.at(x, y, 0.05 + absf(sin(time * 4.0 + turn)) * 0.12)
			var turned := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, sin(time * 5.0 + turn) * 0.15)
			_potions.multimesh.set_instance_transform(potions, Transform3D(turned, at))
			_corks.multimesh.set_instance_transform(potions, Transform3D(turned, at + turned.y * 1.3))
			_corks.multimesh.set_instance_color(potions, Shapes.COLOURS[slot])
			potions += 1
			continue
		var key := Vector2i(kind, slot if kind in [1, 4, 5, 8, 9] else 0)
		if not _things.has(key):
			_things[key] = _new_thing(kind, slot)
		var n: int = used.get(key, 0)
		used[key] = n + 1
		var place := Transform3D(Basis(Vector3.UP, turn), Shapes.at(x, y, 0.02))
		match kind:
			2:  # bobs and turns, so it looks like something to pick up
				place = Transform3D(Basis(Vector3.UP, time * 1.5 + turn) * Basis(Vector3.RIGHT, 0.35), Shapes.at(x, y, 0.75 + sin(time * 3.0 + turn) * 0.2))
			3:
				place.basis = Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(1.0, 0.8 + 0.35 * absf(sin(beat * 9.0 + turn)), 1.0))
			4:
				place = Transform3D(Basis(Vector3.RIGHT, -0.3) * Basis(Vector3.BACK, sin(beat * 2.0 + turn) * 0.05), Shapes.at(x, y, 0.95))
			5:  # faces the camera, and hops a little on the spot
				place = Transform3D(Basis(Vector3.UP, sin(turn) * 0.6) * Basis(Vector3.BACK, sin(beat * 3.0 + turn) * 0.07), Shapes.at(x, y, 0.02 + maxf(0.0, sin(beat * 4.0 + turn)) * 0.1))
			8:  # sways, and always shows its face
				place = Transform3D(Basis(Vector3.UP, sin(turn) * 0.35) * Basis(Vector3.BACK, sin(beat * 2.6 + turn) * 0.1), Shapes.at(x, y, 0.0))
			9:
				place.basis = place.basis * Basis.from_scale(Vector3(1.0, 0.9 + 0.12 * sin(beat * 6.0 + turn), 1.0))
			6:
				place = Transform3D(Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, sin(beat * 2.5 + turn) * 0.3) * Basis.from_scale(Vector3.ONE * (1.0 + 0.08 * sin(beat * 8.0 + turn))), Shapes.at(x, y, 1.15 + sin(time * 3.0 + turn) * 0.2))
			7:
				place = Transform3D(Basis(Vector3.UP, time * 1.2), Shapes.at(x, y, 0.75 + sin(time * 2.5) * 0.12))
		_things[key].multimesh.set_instance_transform(n, place)
	_potions.multimesh.visible_instance_count = potions
	_corks.multimesh.visible_instance_count = potions
	for key in _things:
		_things[key].multimesh.visible_instance_count = used.get(key, 0)


func _new_thing(kind: int, slot: int) -> MultiMeshInstance3D:
	var c: Color = Shapes.COLOURS[slot]
	var flat := Basis(Vector3.RIGHT, -PI / 2)
	var pieces := []
	match kind:
		2:  # sandwich, about 1.7 m wide
			var bread := Color("e3b26f")
			for part in [[Vector3(1.6, 0.26, 1.5), bread, 0.0, 0.0], [Vector3(1.85, 0.12, 1.7), Color("6fc24f"), 0.2, 0.12], [Vector3(1.6, 0.14, 1.5), Color("e0301e"), 0.33, 0.0], [Vector3(1.75, 0.1, 1.65), Color("f8cf3a"), 0.45, 0.5], [Vector3(1.6, 0.36, 1.5), bread, 0.68, 0.0]]:
				pieces.append([Shapes.box(part[0], 0.06), Transform3D(Basis(Vector3.UP, part[3]), Vector3(0, part[2], 0)), part[1]])
			pieces.append([Shapes.rod(0.04, 0.04, 0.8, 5), Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)), Color("9a6538")])
			pieces.append([Shapes.ball(0.17), Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)), Color("ee5f96")])
		3:  # burning puddle
			pieces.append([Shapes.cutout(Shapes.circle(14, 1.25, 1.0), 0.06), Transform3D(flat, Vector3(0, 0.03, 0)), Color("4a1a12")])
			for i in 7:
				var a := i * 2.4
				var r := 0.32 * sqrt(i)
				var tall := 1.35 - r * 0.8
				for layer in 2:
					var k := 1.0 - layer * 0.45
					pieces.append([Shapes.rod(0.3 * k, 0.0, tall * k, 4), Transform3D(Basis.IDENTITY, Vector3(cos(a) * r, tall * k / 2.0, sin(a) * r + layer * 0.16)), Color("ff5a2c") if layer == 0 else Color("ffe36a")])
		4:  # a flat cardboard copy of the tank, painted in a hurry
			var hat := [Vector2(-0.95, 0.68), Vector2(1.05, 0.62), Vector2(0.62, 0.86), Vector2(0.35, 1.5), Vector2(0.55, 2.0), Vector2(0.05, 1.8), Vector2(-0.45, 0.88)]
			pieces.append([Shapes.cutout(TankView.TWIN, 0.14), Transform3D.IDENTITY, Color("d6a570")])
			pieces.append([Shapes.cutout(hat, 0.1), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.09)), c])
			pieces.append([Shapes.cutout([Vector2(-1.0, -0.5), Vector2(1.0, -0.5), Vector2(0.95, -0.2), Vector2(-0.95, -0.2)], 0.1), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.09)), c])
			pieces.append([Shapes.cutout([Vector2(-1.1, -0.85), Vector2(1.1, -0.85), Vector2(1.18, -0.62), Vector2(-1.18, -0.62)], 0.1), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.09)), Color("47525a")])
			pieces.append([Shapes.cutout([Vector2(-0.45, 0.2), Vector2(0.45, 0.2), Vector2(0.0, -0.4)], 0.1), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.12)), Color.WHITE])
			for x in [-0.2, 0.2]:
				pieces.append([Shapes.box(Vector3(0.14, 0.2, 0.08), 0.02), Transform3D(Basis.IDENTITY, Vector3(x, 0.4, 0.1)), Color("26170f")])
			pieces.append([Shapes.box(Vector3(0.16, 2.2, 0.08), 0.02), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.1, -0.6)), Color("b98350")])
		5:
			pieces = TankGear.gnome(c).map(func(q): return [q[0], Transform3D(Basis.from_scale(Vector3.ONE * 1.3)) * q[1], q[2]])
			pieces.append([Shapes.cutout(Shapes.circle(14, 0.85, 0.7), 0.05), Transform3D(flat, Vector3(0, 0.02, 0)), Color("5fae45")])
		6:  # a lucky star, with a four-leaf clover
			pieces.append([Shapes.star(5, 1.12, 0.55, 0.16), Transform3D(Basis(Vector3.BACK, PI / 10), Vector3(0, 0, -0.08)), Color("fffdf6")])
			pieces.append([Shapes.star(5, 0.95, 0.46, 0.3), Transform3D(Basis(Vector3.BACK, PI / 10), Vector3.ZERO), Color("ffd23a")])
			for k in 4:
				var out := Vector2.from_angle(PI / 4 + k * PI / 2) * 0.17
				pieces.append([Shapes.cutout(Shapes.circle(8, 0.17), 0.08), Transform3D(Basis.IDENTITY, Vector3(out.x, out.y + 0.04, 0.17)), Color("3f9e45")])
		7:  # the golden hat over a sunburst
			var lean := Transform3D(Basis(Vector3.BACK, 0.2), Vector3(0, 0.1, 0))
			pieces = TankView.golden_hat().map(func(p): return [p[0], lean * p[1], p[2]])
			pieces.append([Shapes.cutout(Shapes.circle(24, 2.3, 1.7), 0.04), Transform3D(flat, Vector3(0, -0.55, 0)), Color("ffd23f")])
			pieces.append([Shapes.cutout(Shapes.circle(24, 1.5), 0.04), Transform3D(flat, Vector3(0, -0.5, 0)), Color("fffdf6")])
		8:
			pieces = ShedLooks.flower(c)
		9:
			pieces = ShedLooks.stump(c)
		_:  # glue puddle, with a rim in its owner's colour
			var blob := range(18).map(func(i): return Vector2.from_angle(i * TAU / 18) * (1.05 + 0.16 * sin(i * 2.3) + 0.1 * sin(i * 4.1)))
			pieces.append([Shapes.cutout(blob, 0.04), Transform3D(flat, Vector3(0, 0.01, 0)), c])
			pieces.append([Shapes.cutout(blob.map(func(v): return v * 0.82), 0.04), Transform3D(flat, Vector3(0, 0.05, 0)), Color("fff4cf")])
			pieces.append([Shapes.cutout([Vector2(-0.5, 0.25), Vector2(-0.1, 0.42), Vector2(-0.15, 0.3), Vector2(-0.45, 0.15)], 0.04), Transform3D(flat, Vector3(0, 0.08, 0)), Color.WHITE])
	var node := MultiMeshInstance3D.new()
	_setup(node, Shapes.merge(pieces), Shapes.merged_paint(0.0 if kind == 1 else 0.05), MAX_MINES, false)
	if kind in [4, 5, 8]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return node


## A cut-out star tilted toward the camera, trailing three strips of paper.
func _paper_bolt(i: int, b: Array, at: Vector3, dir: Vector3, time: float) -> void:
	var hits: float = b[4] * Shapes.U
	var reach := BoltLooks.reach(hits)
	var size := reach / 0.66
	var low := smoothstep(0.5, 0.9, hits)  # big stars lie flat near the floor, so tanks stand out above them
	at.y = lerpf(at.y, 0.45, low)
	var colour: Color = Shapes.COLOURS[b[3]].srgb_to_linear()
	var facing := Basis(Vector3.RIGHT, lerpf(-0.8, -PI / 2, low)) * Basis(Vector3.BACK, time * lerpf(7.0, 2.5, low) + b[0])
	_bolts.multimesh.set_instance_transform(i, Transform3D(facing * Basis.from_scale(Vector3(size, size, minf(size, 1.4))), at))
	_bolts.multimesh.set_instance_color(i, colour)
	var tail := Transform3D(Basis.from_scale(Vector3.ZERO), at)
	if dir != Vector3.ZERO:
		var turned := Basis(dir, Vector3.UP, dir.cross(Vector3.UP).normalized())
		tail = Transform3D(turned * Basis.from_scale(Vector3.ONE * minf(size, 2.4)), at - dir * (reach + 0.75 * minf(size, 2.4)))
	_trails.multimesh.set_instance_transform(i, tail)
	_trails.multimesh.set_instance_color(i, colour)
	_strips.multimesh.set_instance_transform(i, tail)


func _animate(dt: float) -> void:
	var left: Array[Dictionary] = []
	for s in _sparks:
		s.t += dt
		if s.t >= s.life:
			continue
		s.vel.y -= 26.0 * dt
		s.pos += s.vel * dt
		if s.pos.y < 0.15 and s.vel.y < 0.0:
			s.pos.y = 0.15
			s.vel *= Vector3(0.6, -0.4, 0.6)
		left.append(s)
	_sparks = left.slice(-MAX_BITS)
	for i in _sparks.size():
		var s := _sparks[i]
		var size: float = s.r * (1.0 - pow(s.t / s.life, 2.0))
		var turn := Basis(Vector3(sin(i * 1.7), 0.6, cos(i * 2.3)).normalized(), s.t * 11.0 + i) if _paper else Basis.IDENTITY
		_bits.multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3.ONE * size), s.pos))
		_bits.multimesh.set_instance_color(i, s.colour.srgb_to_linear() if _paper else s.colour)
	_bits.multimesh.visible_instance_count = _sparks.size()

	_animate_smoke(dt)
	for s in _shows.duplicate():
		s.t += dt
		var k: float = s.t / s.life
		if k >= 1.0:
			s.node.queue_free()
			_shows.erase(s)
			continue
		if s.has("paper"):  # cut-outs move in visible steps, like stop motion, then fold away
			var beat := floorf(s.t * STEPS)
			var grow: float = [0.85, 1.1][int(beat)] if beat < 2.0 else 1.0  # out at once, a little too far, and back
			if beat >= 1.0 and beat / STEPS / s.life >= 0.7:
				grow = 0.55
			s.node.scale = Vector3.ONE * s.to * grow
			s.node.rotation.z = s.paper + beat * 0.17
		elif s.has("vel"):
			s.vel.y -= 22.0 * dt
			s.node.position += s.vel * dt
			s.node.rotation += s.spin * dt
			if s.node.position.y < 0.2 and s.vel.y < 0.0:
				s.node.position.y = 0.2
				s.vel *= Vector3(0.6, -0.45, 0.6)
				s.spin *= 0.5
			s.node.scale = Vector3.ONE * minf(1.0, (1.0 - k) * 4.0) * s.get("size", 1.0)
		else:
			s.node.scale = Vector3.ONE * lerpf(s.from, s.to, sqrt(k)) * s.get("flat", Vector3.ONE)
			s.mat.albedo_color.a = s.alpha * (1.0 - k * k)
			s.mat.emission_energy_multiplier = s.glow * (1.0 - k)
	for i in _lights.size():
		_light_t[i] = maxf(0.0, _light_t[i] - dt)
		_lights[i].light_energy = _lights[i].get_meta("power", 0.0) * pow(_light_t[i] / 0.35, 2.0)
		_lights[i].visible = _light_t[i] > 0.0


func flash(at: Vector3, colour: Color, power: float, reach := 12.0) -> void:
	var l := _lights[_next_light]
	_light_t[_next_light] = 0.35
	_next_light = (_next_light + 1) % _lights.size()
	l.position = at + Vector3(0, 1.0, 0)
	l.light_color = colour
	l.omni_range = reach
	l.set_meta("power", power * float(Style.value("flash")) * flashes)


## Moves the smoke.
func _animate_smoke(dt: float) -> void:
	for s in _smoke:
		s.t += dt
		s.pos += s.vel * dt
		s.vel *= exp(-5.0 * dt)
		s.vel.y += 3.0 * dt
	_smoke = _smoke.filter(func(s): return s.t < s.life).slice(-MAX_PUFFS)
	for i in _smoke.size():
		var s := _smoke[i]
		var beat := floorf(s.t * STEPS)
		var k: float = beat / STEPS / s.life
		var size: float = s.r * (0.6 + 0.4 * minf(1.0, k * 4.0)) * (1.0 if k < 0.5 else 1.0 - (k - 0.5) * 1.7)
		var turn := Basis(Vector3.RIGHT, -0.95) * Basis(Vector3.BACK, s.turn + beat * 0.2)
		_puffs.multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(size, size, 1.0)), s.pos))
		_puffs.multimesh.set_instance_color(i, s.colour.srgb_to_linear() if _paper else s.colour)
	_puffs.multimesh.visible_instance_count = _smoke.size()


## How many of `n` to draw on this graphics level: always at least one.
func _some(n: int) -> int:
	return maxi(1, roundi(n * detail))


## Paper puffs rolling outward from `at`.
func puffs(at: Vector3, n: int, size: float, speed: float, life := 0.5, colour := SMOKE) -> void:
	n = _some(n)
	var turn := randf() * TAU
	for i in n:
		var a := turn + i * TAU / n + randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), randf_range(0.1, 0.5), sin(a))
		_smoke.append({"pos": at + out * size * 0.4, "vel": out * speed * randf_range(0.7, 1.1), "r": size * randf_range(0.7, 1.1), "turn": a, "colour": colour, "t": 0.0, "life": life * randf_range(0.75, 1.1)})


## One cut-out star, there and gone.
func _pop(at: Vector3, r: float, colour: Color, life: float, points := 8, inner := 0.5) -> void:
	if colour == Color.WHITE and flashes < 1.0:  # the bright heart of a blast
		r *= flashes
	if _shows.size() >= MAX_SHOWS or r <= 0.0:
		return
	var node := Shapes.put(self, Shapes.star(points, 1.0, inner, 0.05), Shapes.paint(colour, 0.06, 0.6), at, Vector3(-0.95, 0, randf() * TAU), false)
	node.scale = Vector3.ONE * r * 0.85
	_shows.append({"node": node, "t": 0.0, "life": life, "to": r, "paper": node.rotation.z})


## Bits thrown mostly along `dir`, or all round if it is zero.
func _spray(at: Vector3, dir: Vector3, n: int, colour: Color, speed: float, size: float, life: float) -> void:
	if dir == Vector3.ZERO:
		sparks(at, n, colour, speed, size, life)
		return
	for i in _some(n):
		var way := (dir + Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 0.7), randf_range(-0.6, 0.6))).normalized()
		_sparks.append({"pos": at, "vel": way * randf_range(speed * 0.4, speed), "r": randf_range(size * 0.5, size), "colour": colour, "t": 0.0, "life": randf_range(life * 0.6, life)})


## Which way the bolt that just hit here was flying, or zero if it wasn't a bolt.
func _way_of_bolt(at: Vector3) -> Vector3:
	var best := 4.0
	var way := Vector3.ZERO
	for id in _was:
		var far: float = _was[id][0].distance_to(at)
		if far < best:
			best = far
			way = _was[id][1]
	return way


## Chips knocked off a tank that lost `lost` health, flying the way it was pushed.
func hurt(at: Vector3, slot: int, lost: float, way: Vector2) -> void:
	var c: Color = Shapes.COLOURS[mini(slot, 4)]
	var hard := clampf(lost / 40.0, 0.1, 1.0)
	var dir := Vector3(way.x, 0, way.y)
	_spray(at, dir, 2 + roundi(8.0 * hard), c, 9.0 + 9.0 * hard, 0.5 + 0.3 * hard, 0.7)
	if hard > 0.5:  # a heavy one
		_pop(at + Vector3(0, -0.7, -0.6), 1.8 + 1.4 * hard, Color("fffdf6"), 0.2, 9, 0.4)  # behind the tank, so it never hides who was hit
		_spray(at, dir, 5, Color("d6a570"), 14.0, 0.6, 0.8)
		puffs(at + Vector3(0, -0.8, 0), 3, 0.8, 6.0, 0.4)


func sparks(at: Vector3, n: int, colour: Color, speed: float, size := 0.4, life := 0.5) -> void:
	for i in _some(n):
		var dir := Vector3(randf_range(-1, 1), randf_range(0.1, 1.3), randf_range(-1, 1)).normalized()
		_sparks.append({"pos": at, "vel": dir * randf_range(speed * 0.3, speed), "r": randf_range(size * 0.5, size), "colour": colour, "t": 0.0, "life": randf_range(life * 0.6, life)})


## Three stacked paper starbursts.
func _burst(at: Vector3, r: float, colours: Array, life := 0.4) -> void:
	for i in 3:
		var node := Shapes.put(self, Shapes.star(11 - i, 1.0 - i * 0.28, 0.6 - i * 0.18, 0.05), Shapes.paint(Color(colours[i]), 0.08, 0.6), at + Vector3(0, 0.3 + i * 0.25, i * 0.22))
		node.rotation = Vector3(-0.95, 0, i * 0.4)
		node.scale = Vector3.ONE * r * 0.45
		_shows.append({"node": node, "t": 0.0, "life": life + i * 0.05, "to": r, "paper": i * 0.4})


func _show(mesh: Mesh, at: Vector3, colour: Color, from: float, to: float, life: float, alpha := 0.8, glow := 2.0, flat := Vector3.ONE) -> void:
	if Style.is_a("ink"):  # drawn, not shining. White would be lost on the page
		glow = 1.0
		if colour.s < 0.3:
			colour = Style.colour("mark")
	glow = lerpf(minf(glow, 1.0), glow, flashes)
	alpha *= lerpf(0.5, 1.0, flashes)
	var m := Shapes.glass(colour, alpha, glow)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(colour * glow, alpha)
	var node := Shapes.put(self, mesh, m, at, Vector3.ZERO, false)
	node.scale = Vector3.ONE * from * flat
	_shows.append({"node": node, "mat": m, "t": 0.0, "life": life, "from": from, "to": to, "alpha": alpha, "glow": glow, "flat": flat})


func ring(at: Vector3, r: float, colour: Color, life := 0.35) -> void:
	_show(Shapes.ring(0.86, 1.0), at, colour, r * 0.3, r, life, 0.9, 1.8)


## Effects of the newer cards, by event name. `r` is a radius in arena units, for SHOCK. Returns false for the older events.
func play(kind: String, at: Vector3, slot: int, r := 0) -> bool:
	var c: Color = Shapes.COLOURS[slot]
	var floor_at := at + Vector3(0, -1.15, 0)
	match kind:
		"STICK":  # chewing gum
			_burst(at, 1.5, [Color("ff8fb8"), Color("ffb3cf"), c], 0.3)
			sparks(at, 5, Color("ff8fb8"), 6.0, 0.35, 0.4)
		"LEAP":
			ring(at, 2.0, Color("ff8fb8"), 0.25)
			sparks(at, 8, Color("ff8fb8"), 10.0, 0.4, 0.35)
		"EAT":
			_burst(at, 1.7, [c, Color("fffdf6"), Color("4a0f1c")], 0.25)
			sparks(at, 8, Color("fffdf6"), 8.0, 0.3, 0.35)
		"OWL":  # feathers
			sparks(at + Vector3(0, 0.6, 0), 6, Color("8a5a36"), 6.0, 0.4, 0.6)
			sparks(at, 3, c, 6.0, 0.3, 0.3)
		"SNACK":  # crumbs, lettuce and a good mood
			for bit in ["e3b26f", "6fc24f", "e0301e", "f8cf3a", "ff9cc0"]:
				sparks(at, 5, Color(bit), 8.0, 0.42, 0.7)
			ring(floor_at, 2.4, Color("ff9cc0"), 0.4)
		"POTATO":
			_burst(at + Vector3(0, 1.0, 0), 2.6, [Style.colour("potion"), Color("ffe36a"), Color("fffdf6")], 0.35)
			sparks(at, 12, Style.colour("potion"), 10.0, 0.4, 0.5)
		"HUNT":  # r is what happened to a parcel or a crate, see sim_hunt.gd
			var kraft := Color("d9a566")
			match r:
				1, 3, 5:
					puffs(floor_at, 7, 1.0, 9.0, 0.5, kraft.lightened(0.4))
					sparks(at, 8 if r == 1 else 18, kraft, 14.0, 0.6, 0.7)
					if r == 5:
						ring(floor_at, Modes.HUNT.crate_r * Shapes.U, Color("ff5a2a"), 0.45)
				2:
					for bit in ["ee5f96", "38a9e0", "f8cf3a"]:
						sparks(at, 7, Color(bit), 14.0, 0.42, 0.8)
					sparks(at, 10, kraft, 16.0, 0.7, 0.8)
				4:
					ring(floor_at, Modes.HUNT.crate_r * Shapes.U, Color("7bdc4a"), 0.4)
					sparks(at, 12, Color("fffdf6"), 14.0, 0.5, 0.6)
		"POP":  # confetti
			for i in 5:
				sparks(at, 7, [Color("ff5a2c"), Color("38a9e0"), Color("ee5f96"), Color("f8cf3a"), Color("7bdc4a")][i], 15.0, 0.42, 0.9)
			ring(floor_at, 2.6, c, 0.3)
		"SHOCK":
			var reach := maxf(40.0, r) * Shapes.U
			ring(floor_at, reach, Color("fffdf6"), 0.4)
			ring(floor_at, reach * 0.72, c, 0.32)
			if _cold.get(slot, false):  # frost instead of dust
				ring(floor_at, reach * 0.48, Color("2f9fdc"), 0.45)
				sparks(floor_at, 22, Color("7fd0f5"), 13.0, 0.6, 0.8)
			else:
				sparks(floor_at, 16, Color("d9c8a8"), 14.0, 0.5, 0.6)
			flash(at, c, 3.0, 14.0)
		"MUDDLE":
			for tone in ["ffe36a", "ee5f96"]:
				sparks(at + Vector3(0, 1.4, 0), 5, Color(tone), 7.0, 0.4, 0.6)
			ring(at + Vector3(0, 1.4, 0), 1.7, Color("ee5f96"), 0.35)
		"FUMBLE":  # butter everywhere
			sparks(at, 12, Color("ffe06a"), 9.0, 0.45, 0.7)
			ring(floor_at, 2.2, Color("ffe06a"), 0.35)
		"PUFF":  # air
			ring(at, 2.6, Color("fffdf6"), 0.3)
			sparks(at, 6, Color("fffdf6"), 5.0, 0.55, 0.5)
		"SIGN":
			_burst(at + Vector3(0, 0.8, 0), 1.3, [Color("e0301e"), Color("fffdf6"), Color("e8cf94")], 0.25)
		"KICK":
			_burst(at, 3.0, [Color("e0301e"), Color("ffe36a"), Color("fffdf6")], 0.4)
			sparks(at, 14, Color("fffdf6"), 14.0, 0.55, 0.8)
			flash(at, Color("ffe36a"), 4.0, 12.0)
		"CLANG":
			_burst(at, 1.5, [Color("8b949a"), Color("ffe36a"), Color("fffdf6")], 0.22)
			sparks(at, 5, Color("ffe36a"), 12.0, 0.3, 0.3)
		"GNOME":
			if r == 0:  # planted: earth and grass
				sparks(floor_at, 7, Color("7a5236"), 7.0, 0.4, 0.5)
				sparks(floor_at, 5, Color("5fae45"), 7.0, 0.35, 0.5)
			elif r == 1:
				sparks(at, 4, Color("fff6c9"), 6.0, 0.25, 0.2)
			else:
				_burst(at, 1.8, [c, Color("f4c9a0"), Color("fffdf6")], 0.3)
				sparks(at, 12, Color("c9a58a"), 10.0, 0.5, 0.7)
		"BUBBLE":
			ring(at, 2.5, Color("bfe9f7"), 0.25)
			sparks(at, 14, Color("d8f3fb"), 9.0, 0.3, 0.5)
		"VANISH":  # a puff of smoke, big enough to hide the tank as it goes
			_burst(at, 3.0, [Color("b9aed3"), Color("ddd6ec"), Color("fffdf6")], 0.45)
			sparks(at, 12, Color("ddd6ec"), 7.0, 0.7, 0.8)
			sparks(at, 5, Color("ffe36a"), 9.0, 0.35, 0.7)
		"RUBBLE":  # another rock on board
			sparks(at, 6, ClassLooks.STONE, 7.0, 0.45, 0.5)
			puffs(floor_at, 2, 0.6, 4.0, 0.35)
		"BOULDER":
			puffs(at, 4, 0.8, 7.0, 0.4)
			sparks(at, 7, ClassLooks.STONE, 11.0, 0.45, 0.5)
		"SQUASH":  # flat as a card
			ring(floor_at, 2.6, Color("fffdf6"), 0.3)
			puffs(floor_at, 6, 0.7, 10.0, 0.4)
			sparks(at, 8, c, 9.0, 0.4, 0.5)
		"DOUBLE":  # nothing but smoke, cards and confetti
			_burst(at, 2.2, [c, Color("ffe36a"), Color("fffdf6")], 0.3)
			puffs(at, 7, 1.0, 7.0, 0.6, Color("ddd6ec"))
			sparks(at, 12, Color("fffdf6"), 13.0, 0.6, 0.9)
			sparks(at, 6, Color("c4202f"), 13.0, 0.5, 0.9)
		"GUARD":
			sparks(at, 4, CastleLooks.IRON, 6.0, 0.3, 0.4)
		"CATCH":  # a dent in the shield
			ring(at, 1.3, Color("ffe36a"), 0.2)
			sparks(at, 6, Color("fff3b0"), 8.0, 0.35, 0.5)
		"HURL":
			puffs(at, 4, 0.7, 6.0, 0.35)
			ring(floor_at, 2.2, Color("fffdf6"), 0.25)
		"HOME":
			sparks(at, 6, c, 7.0, 0.35, 0.5)
		"SPILL":  # coins and stars everywhere
			_burst(at, 1.8, [Color("ffa62c"), Color("ffc21f"), Color("fffdf6")], 0.25)
			sparks(at, 14, Color("ffc21f"), 13.0, 0.5, 0.8)
		"SWITCH":  # only for the wizard who did it
			ring(floor_at, 2.8, Color("ffe36a"), 0.35)
			sparks(at, 8, Color("ffe36a"), 8.0, 0.35, 0.5)
		"LAP":
			sparks(at, 5, Color("26170f"), 9.0, 0.35, 0.5)
			sparks(at, 5, Color("fffdf6"), 9.0, 0.35, 0.5)
		"QUAKE":  # dust jumps up all over the arena
			for i in 26:
				var spot := Shapes.at(randf_range(0.0, Sim.W), randf_range(0.0, Sim.H), 0.2)
				sparks(spot, 3, Color("d9c8a8"), 9.0, 0.55, 0.6)
			ring(Vector3(0, 0.3, 0), 34.0, Color("fffdf6"), 0.5)
		"GHOST":  # a sheet of white, straight up
			_burst(at + Vector3(0, 0.6, 0), 2.4, [GraveLooks.PALE, GraveLooks.WHITE, c], 0.4)
			puffs(at, 6, 0.9, 6.0, 0.6, Color("dcf3f7"))
			sparks(at, 10, GraveLooks.PALE, 9.0, 0.45, 0.8)
			ring(floor_at, 3.0, GraveLooks.PALE, 0.45)
		"RISE":  # out of the coffin again
			_burst(at, 3.0, [c, Color("ffe36a"), GraveLooks.WHITE], 0.4)
			sparks(at, 9, GraveLooks.OAK, 12.0, 0.55, 0.8)
			sparks(at, 9, Color("ffe36a"), 11.0, 0.4, 0.7)
			ring(floor_at, 3.4, Color("ffe36a"), 0.45)
			flash(at, Color("ffe36a"), 4.0, 14.0)
		"FADE":  # gone for good, with a bang if somebody popped it
			puffs(at + Vector3(0, 0.6, 0), 5, 0.8, 4.0, 0.7, Color("dcf3f7"))
			sparks(at, 8, GraveLooks.PALE, 6.0, 0.4, 0.8)
			if r > 0:
				_burst(at, 1.9, [GraveLooks.WHITE, GraveLooks.PALE, c], 0.28)
		"HAUNT":  # a chill
			_burst(at + Vector3(0, 0.5, 0), 1.7, [GraveLooks.PALE, Color("6fd6ea"), GraveLooks.WHITE], 0.3)
			sparks(at, 9, Color("6fd6ea"), 8.0, 0.35, 0.6)
		"PLANT":  # 1: grown back by itself
			sparks(floor_at, 6, ShedLooks.EARTH, 6.0, 0.35, 0.45)
			sparks(floor_at, 5, ShedLooks.LEAF, 7.0, 0.35, 0.5)
			if r == 1:
				ring(floor_at, 1.6, ShedLooks.LEAF, 0.3)
		"WILT":  # petals everywhere, and earth from the compost
			sparks(at, 9, c, 9.0, 0.42, 0.8)
			sparks(at, 5, ShedLooks.LEAF, 8.0, 0.35, 0.6)
			if r > 0:
				_burst(at, 1.8, [ShedLooks.EARTH, Color("a6d94a"), ShedLooks.YOLK], 0.3)
				sparks(floor_at, 8, ShedLooks.EARTH, 11.0, 0.45, 0.6)
		"CHOMP":
			_burst(at, 1.8, [ShedLooks.LEAF, Color("e8436a"), ShedLooks.WHITE], 0.28)
			sparks(at, 8, ShedLooks.LEAF, 9.0, 0.4, 0.5)
			ring(floor_at, 2.4, ShedLooks.LEAF, 0.3)
		"STAR":
			_burst(at, 2.0, [Color("ffc21f"), Color("ffe36a"), Color("fffdf6")], 0.35)
			sparks(at, 12, Color("ffe36a"), 11.0, 0.4, 0.7)
		"AXEL":  # shaved ice, thrown in a circle
			ring(floor_at, 2.6, Color("bfeaf8"), 0.35)
			sparks(at, 18, Color("eafaff"), 12.0, 0.45, 0.6)
		"STUCK":  # frozen to the floor
			_burst(floor_at + Vector3(0, 0.4, 0), 1.7, [Color("7fd0f5"), Color("eafaff"), Color("fffdf6")], 0.3)
			sparks(floor_at, 9, Color("bfeaf8"), 7.0, 0.4, 0.5)
		"BEAT":  # a cast on the beat, bigger with the streak
			ring(floor_at, 1.9 + 0.22 * mini(r, 8), Color("ffc94a") if r > 3 else Color("fffdf6"), 0.25)
			if r > 1:
				sparks(at + Vector3(0, 0.8, 0), mini(r, 8), [Color("ffc94a"), Color("ff4f9a"), Color("35c0ea")][r % 3], 8.0, 0.3, 0.45)
		"SQUEAK":  # and one that wasn't: a little grey nothing
			puffs(at + Vector3(0, 0.5, 0), 2, 0.4, 2.0, 0.3, Color("8d8a96"))
		"FEEDBACK":
			var reach := maxf(40.0, r) * Shapes.U
			for k in 3:
				ring(at, reach * (1.0 - k * 0.22), [Color("35c0ea"), Color("fffdf6"), Color("ff4f9a")][k], 0.3 + k * 0.07)
		"CHORD":
			_burst(at, 2.2, [c, Color("ffc94a"), Color("fffdf6")], 0.28)
			sparks(at, 10, Color("ffc94a"), 14.0, 0.4, 0.5)
		"BASS":  # the whole floor jumps
			for k in 4:
				ring(Vector3(at.x, 0.3, at.z), 14.0 + k * 9.0, [Color("ff4f9a"), Color("ffc94a"), Color("35c0ea"), Color("fffdf6")][k], 0.45 + k * 0.1)
			for i in 18:
				sparks(Shapes.at(randf_range(0.0, Sim.W), randf_range(0.0, Sim.H), 0.2), 3, Color("d9c8a8"), 9.0, 0.5, 0.6)
			flash(at, Color("ff4f9a"), 3.0, 14.0)
		"LOAN":
			for tone in ["d6a570", "ee5f96", "38a9e0", "ffe36a"]:
				sparks(at + Vector3(0, 1.0, 0), 3, Color(tone), 8.0, 0.4, 0.7)
			ring(floor_at, 2.4, Color("d6a570"), 0.4)
		_:
			return false
	return true


func event(e: Array) -> void:
	var kind: Variant = Sim.Ev.find_key(e[1])
	if kind != null and play(kind, Shapes.at(e[2], e[3], BOLT_HEIGHT), mini(e[4], 4), e[5]):
		return
	var at := Shapes.at(e[2], e[3], BOLT_HEIGHT)
	var c: Color = Shapes.COLOURS[mini(e[4], 4)]
	match e[1]:
		Sim.Ev.CAST:
			sparks(at, 3, Color("fff6c9"), 6.0, 0.25, 0.2)
			if detail > 0.5:
				_pop(at, 0.75, c.lerp(Color.WHITE, 0.5), 0.1, 6)
			flash(at, c, 1.6, 7.0)
		Sim.Ev.HIT:
			var way := _way_of_bolt(at)
			_pop(at + Vector3(0, 0.3, 0.2), 1.3, c, 0.22, 7)
			_pop(at + Vector3(0, 0.6, 0.4), 1.0, Color.WHITE, 0.1, 7)
			_spray(at, way, 7, c, 16.0, 0.42, 0.5)
			_spray(at, -way, 4, Color("fff6c9"), 9.0, 0.3, 0.35)
			flash(at, c, 2.5, 8.0)
		Sim.Ev.TICK, Sim.Ev.FIZZ:
			if e[1] == Sim.Ev.FIZZ and e[5] == 1:  # two bolts met: a flash with sparks of both colours
				var other: Color = Shapes.COLOURS[mini(e[6], 4)]
				_pop(at + Vector3(0, 0.3, 0.2), 0.9, Color.WHITE, 0.12, 7)
				sparks(at, 5, c, 12.0, 0.35, 0.4)
				sparks(at, 5, other, 12.0, 0.35, 0.4)
				return
			sparks(at, 4, c, 6.0, 0.25, 0.3)
			puffs(at, 1, 0.45, 1.0, 0.25)
		Sim.Ev.BOOM:
			var r: float = e[4] * Shapes.U
			var icy: bool = e[5] == 1
			var hot := Color("9fe8ff") if icy else Color("ff7a2c")
			if _paper:
				_burst(at, r * 1.0, Style.value("frost" if icy else "blast"), 0.32)
				_pop(at + Vector3(0, 1.1, 0.8), r * 0.75, Color.WHITE, 0.1, 9)
			else:
				_show(Shapes.ball(1.0), at, hot, r * 0.3, r, 0.32, 0.75, 1.6)
				_show(Shapes.ball(1.0), at, Color("ffffff") if icy else Color("ffe04a"), r * 0.2, r * 0.6, 0.22, 0.9, 2.2)
			ring(at + Vector3(0, -1.1, 0), r * 1.05, hot, 0.45)
			sparks(at, 14, hot, 17.0, 0.7, 0.8)
			sparks(at, 6, Color("d6a570"), 20.0, 0.75, 0.9)
			puffs(at + Vector3(0, -0.7, 0), 6, clampf(r * 0.3, 0.7, 1.5), r * 2.6, 0.6, Color("e4f6fc") if icy else SMOKE)
			flash(at, hot, 7.0, 20.0)
		Sim.Ev.WARD:
			ring(at, 2.4, Color("dff8ff"), 0.3)
		Sim.Ev.REFLECT:
			ring(at, 1.6, Color.WHITE, 0.25)
			sparks(at, 6, Color.WHITE, 10.0, 0.3, 0.3)
		Sim.Ev.HEAL:
			sparks(at, 14, Color("ff9cc0"), 7.0, 0.4, 0.7)
		Sim.Ev.SPARE:
			ring(at, 4.5, Color.WHITE, 0.5)
			sparks(at, 20, Color.WHITE, 12.0, 0.4, 0.7)
		Sim.Ev.SWAP:
			ring(at, 3.0, c, 0.4)
			sparks(at, 12, c, 9.0, 0.35, 0.5)
		Sim.Ev.HAT:
			ring(at, 4.0 if e[5] == 0 else 2.6, Color("ffd23f"), 0.5)
			sparks(at, 24 if e[5] == 0 else 10, Color("ffd23f"), 12.0, 0.4, 0.8)
		Sim.Ev.BACK:
			ring(at + Vector3(0, -1.1, 0), 3.4, c, 0.45)
			sparks(at, 10, Color.WHITE, 8.0, 0.35, 0.5)
		Sim.Ev.RESCUE:
			ring(at + Vector3(0, -1.1, 0), 4.4, c, 0.55)
			ring(at, 2.4, Color.WHITE, 0.35)
			sparks(at, 24, Color("ffe36a"), 12.0, 0.4, 0.8)
		Sim.Ev.OOP:
			ring(at, 2.2, Color("ffd23f"), 0.3)
			sparks(at, 10, Color("ffd23f"), 12.0, 0.35, 0.4)
		Sim.Ev.ZAP:
			sparks(at, 12, Color("ffe14a"), 13.0, 0.35, 0.35)
		Sim.Ev.FIVE:
			ring(at, 3.0, Color("ffe36a"), 0.4)
			sparks(at, 16, Color.WHITE, 11.0, 0.35, 0.5)
		Sim.Ev.HOP:
			ring(at + Vector3(0, -1.2, 0), 1.8, Color("ffffff"), 0.25)
			puffs(at + Vector3(0, -1.0, 0), 3, 0.5, 4.0, 0.3)
		Sim.Ev.LAND:
			ring(at + Vector3(0, -1.2, 0), 2.7, Color("fff1c4"), 0.35)
			sparks(at + Vector3(0, -1.0, 0), 8, Color("d9c8a8"), 8.0, 0.4, 0.4)
			puffs(at + Vector3(0, -1.0, 0), 5, 0.65, 8.0, 0.35)
		Sim.Ev.DIE:
			if _paper:
				_pop(at + Vector3(0, -0.4, 0), 6.0, Color("fffdf6"), 0.2, 11, 0.3)  # long rays behind the burst
				_burst(at, 4.0, [c, Color("ffe36a"), Color.WHITE], 0.45)
			else:
				_show(Shapes.ball(1.0), at, Color("ffe04a"), 0.8, 3.6, 0.35, 0.85, 2.5)
			ring(at + Vector3(0, -1.1, 0), 6.0, c, 0.55)
			sparks(at, 40, c, 21.0, 0.75, 1.1)
			sparks(at, 14, Color("47525a"), 16.0, 0.8, 1.1)
			flash(at, c, 9.0, 24.0)
			puffs(at + Vector3(0, -0.6, 0), 8, 1.3, 11.0, 0.75)
			var wears: Array[int] = Looks.clean(looks.get(mini(e[4], 4), []))
			_wreck(at, c, wears[Looks.Part.PAINT])
			_flying_hat(at, c, Looks.entry(wears, Looks.Part.HAT).id)


## The tank comes apart into the card it was made of. The pieces fold away before anyone could mistake them for something.
func _wreck(at: Vector3, c: Color, paint: int, size := 1.0, share := 1.0) -> void:
	var dark := Shapes.paint(Color("47525a"))
	var pieces := [
		[Shapes.box(Vector3(1.7, 0.14, 1.1), 0.04), LooksView.hull(paint, c.darkened(0.12), Vector3.ZERO), Vector3.ZERO],
		[Shapes.rod(0.42, 0.42, 0.3, 10), dark, Vector3(PI / 2, 0, 0)],
		[Shapes.rod(0.11, 0.17, 1.4, 8), Shapes.paint(Color("8b5a34"), 0.045), Vector3(0, 0, PI / 2)],
		[Shapes.box(Vector3(1.3, 0.3, 0.9), 0.08), LooksView.hull(paint, c, Vector3.ZERO), Vector3.ZERO],
		[Shapes.rod(0.42, 0.42, 0.3, 10), dark, Vector3(0, 0, PI / 2)],
		[Shapes.box(Vector3(1.9, 0.4, 0.4), 0.12), dark, Vector3.ZERO],
		[Shapes.box(Vector3(0.9, 0.12, 1.3), 0.04), Shapes.paint(Color("d6a570")), Vector3.ZERO],
	]
	if share < 1.0:
		pieces.shuffle()
	var n := _some(roundi(pieces.size() * share))
	var turn := randf() * TAU
	for i in n:
		var a := turn + i * TAU / n + randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0, sin(a))
		var node := Shapes.put(self, pieces[i][0], pieces[i][1], at + out * 0.6, pieces[i][2], false)
		node.scale = Vector3.ONE * size
		_shows.append({"node": node, "size": size, "t": 0.0, "life": randf_range(1.1, 1.5), "vel": out * randf_range(7.0, 12.0) + Vector3(0, randf_range(9.0, 15.0), 0),
			"spin": Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9))})


func _paint_of(slot: int) -> int:
	return Looks.clean(looks.get(slot, []))[Looks.Part.PAINT]


# --- a boss, see boss_show.gd. `at` is the middle of its body, `size` how much bigger than a normal tank it is ---

## It lands.
func slam(at: Vector3, size: float, slot: int) -> void:
	var low := Vector3(at.x, 0.2, at.z)
	ring(low, 4.2 * size, Shapes.COLOURS[slot], 0.4)
	ring(low, 2.8 * size, Color("fff1c4"), 0.3)
	sparks(low, roundi(12 * size), Color("d9c8a8"), 9.0 + 6.0 * size, 0.5, 0.6)
	puffs(low + Vector3(0, 0.4, 0), 8, 0.9 * size, 13.0 * size, 0.55)


## Pieces break off.
func crack(at: Vector3, slot: int, size: float) -> void:
	_pop(at + Vector3(0, -0.8, -0.8), 3.0 * size, Color("fffdf6"), 0.22, 10, 0.4)
	_wreck(at, Shapes.COLOURS[slot], _paint_of(slot), size * 0.6, 0.6)
	sparks(at, 16, Shapes.COLOURS[slot], 17.0, 0.7, 0.9)
	sparks(at, 8, Color("d6a570"), 15.0, 0.7, 0.9)
	puffs(at, 5, 0.7 * size, 9.0, 0.6)


## It is furious: steam from both ears.
func steam(at: Vector3, size: float, slot: int) -> void:
	for side in [-1.0, 1.0]:
		for i in _some(7):
			_smoke.append({"pos": at + Vector3(side * size * 0.8, 2.0 * size, 0), "vel": Vector3(side * randf_range(9.0, 19.0), randf_range(1.0, 7.0), randf_range(-2.0, 2.0)),
				"r": size * randf_range(0.4, 0.75), "turn": randf() * TAU, "colour": Color("fffdf6"), "t": 0.0, "life": randf_range(0.5, 0.9)})
	ring(Vector3(at.x, 0.2, at.z), 4.5 * size, Shapes.COLOURS[slot], 0.45)
	sparks(at + Vector3(0, 2.0 * size, 0), 12, Color("ff5a2c"), 14.0, 0.5, 0.7)


## One puff of smoke going up.
func wisp(at: Vector3, size: float, colour: Color) -> void:
	_smoke.append({"pos": at, "vel": Vector3(randf_range(-0.8, 0.8), 5.0, randf_range(-0.8, 0.4)), "r": size * randf_range(0.8, 1.2), "turn": randf() * TAU, "colour": colour, "t": 0.0, "life": 0.7})


## A bolt of the boss's hits or leaves the wand: bigger than anyone else's.
func boss_shot(at: Vector3, slot: int, hit: bool) -> void:
	if hit:
		_pop(at + Vector3(0, -0.7, -0.6), 2.6, Shapes.COLOURS[slot].lerp(Color.WHITE, 0.35), 0.2, 10, 0.4)
		_spray(at, _way_of_bolt(at), 8, Color("d6a570"), 18.0, 0.6, 0.7)
		puffs(at + Vector3(0, -0.8, 0), 4, 0.8, 8.0, 0.4)
	elif detail > 0.5:
		_pop(at, 1.5, Shapes.COLOURS[slot].lerp(Color.WHITE, 0.4), 0.1, 8)


## The first moment of its defeat, on top of the usual knockout.
func topple(at: Vector3, slot: int, size: float) -> void:
	_pop(at + Vector3(0, -0.6, -0.4), 6.5 * size, Color("ffe36a"), 0.28, 13, 0.3)
	ring(at + Vector3(0, -1.1, 0), 7.5 * size, Color("fff1c4"), 0.7)
	_wreck(at, Shapes.COLOURS[slot], _paint_of(slot), size)
	puffs(at + Vector3(0, -0.6, 0), 10, 1.1 * size, 15.0, 0.9)


## One of the blasts that follow. The last one throws confetti.
func blast(at: Vector3, r: float, slot: int, last: bool) -> void:
	_burst(at, r, [Shapes.COLOURS[slot], Color("ffe36a"), Color("fffdf6")] if last else Style.value("blast"), 0.4 if last else 0.28)
	puffs(at, 7 if last else 4, 0.32 * r, r * 2.6, 0.6)
	sparks(at, 10, Color("d6a570"), 16.0, 0.6, 0.8)
	if last:
		ring(at + Vector3(0, -1.1, 0), r * 1.7, Shapes.COLOURS[slot], 0.5)
		for c in ["ffc21f", "ff5a2c", "38a9e0", "ee5f96", "7bdc4a"]:
			sparks(at, 9, Color(c), 23.0, 0.5, 1.5)


## Sends a piece of an outfit flying. `bit` holds its place and size in the world and isn't in the scene yet.
func throw(bit: Node3D) -> void:
	var h := Node3D.new()
	add_child(h)
	h.position = bit.position
	bit.position = Vector3.ZERO
	h.add_child(bit)
	_shows.append({"node": h, "t": 0.0, "life": 2.4, "vel": Vector3(randf_range(-7, 7), randf_range(15.0, 21.0), randf_range(-2, 6)), "spin": Vector3(randf_range(-5, 5), 4.0, randf_range(-6, 6))})


func _flying_hat(at: Vector3, c: Color, kind: String) -> void:
	var h := Node3D.new()
	add_child(h)
	h.position = at + Vector3(0, 1.5, 0)
	var spinners: Array[Node3D] = []
	LooksView.hat(h, kind, c, 1.0, spinners)
	_shows.append({"node": h, "t": 0.0, "life": 2.6, "vel": Vector3(randf_range(-5, 5), 17.0, randf_range(-3, 5)), "spin": Vector3(3.0, 5.0, 7.0)})
