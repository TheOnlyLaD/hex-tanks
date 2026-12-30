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
const DUST := Color("d9c29a")  ## Rings on the floor that only say someone moved. Nearly white ones are left to wards and shields.
const LOUD := 255          ## As the owner of a BOOM: always drawn at full size.
const FULL := 45.0         ## Square metres of blasts at once at which others' effects are at their smallest,
const LEAST := 0.5         ## and how small that is.
const SETTLE := 2.5        ## How fast that is forgotten.

static var detail := 1.0   ## How much flies about, from 0 to 1. Set by Options for the graphics level.
static var flashes := 1.0    ## 0 to 1, set by Options: how bright sudden flashes are
const NOD := 0.3             ## Seconds a flower takes to swing back after a cast, or to come up.
const GRASPED := 1.1           ## Seconds a kraken holds on, like "kraken" in cards.gd.
const WAVE := 30.0           ## a bolt this wide, in arena units, from someone with Power Chord is its wave
static var PLAIN: Dictionary = BoltLooks.of([])

## A small flying bit. The class is quicker to go through than the Dictionary it comes in, and there can be hundreds.
class Bit:
	var pos: Vector3
	var vel: Vector3
	var r: float
	var colour: Color
	var t: float
	var life: float


var _grabs := []               # arms of a kraken: node, seconds since it came up, size, which way it leans, turn
var _arm: Mesh
var _crowns := []              # water thrown up by a submarine: node, seconds, how far and how high it goes
var _wave: Mesh
var _bolts := MultiMeshInstance3D.new()
var _halos := MultiMeshInstance3D.new()
var _strips := MultiMeshInstance3D.new()   # cut-outs only: the uncoloured part of a bolt's tail
var _trails := MultiMeshInstance3D.new()
var _bits := MultiMeshInstance3D.new()
var _potions := MultiMeshInstance3D.new()
var _corks := MultiMeshInstance3D.new()
var _sparks: Array[Dictionary] = []   # new small flying bits, as they are thrown
var _flying_bits: Array[Bit] = []     # those that are on their way
var _axes := range(MAX_BITS).map(func(i): return Vector3(sin(i * 1.7), 0.6, cos(i * 2.3)).normalized())  # what each of them spins around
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
var flying := []                     # drawn in the air: colour, look ("" and "spikes" are castles' shields), place, and which way it points if that matters
var anchor := Vector3.INF             # where the tank with a wrecking ball is, for the chain
var _air := []                        # the same shields a frame ago: place, direction
var _wake_t := 0.0
var _lying := PackedInt32Array()      # what is on the floor
var _nods := {}                       # flowers that have just cast or come up, by place: seconds since, direction
var _bowls := {}            # where a bowl of soup lies -> since when
var me := -1                          # colour slot of the player at this computer, whose own effects stay big
var _struck: Array = []               # [place, seconds until another hit there is drawn in full again]
var _full := 0.0                      # square metres of blasts just now, see quiet()
var _calm := 1.0                      # how big to draw the effect at hand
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
	_flying_bits.clear()
	_smoke.clear()
	for s in _shows:
		s.node.queue_free()
	_shows.clear()
	for w in _grabs + _crowns:
		w.node.queue_free()
	_grabs.clear()
	_crowns.clear()
	_was.clear()
	_air.clear()
	_nods.clear()


## The cards of the wizard in this colour. They decide what the bolts look like.
func wear(slot: int, cards: Array) -> void:
	var look := BoltLooks.of(cards)
	_worn[slot] = PLAIN if look == PLAIN else look
	_cold[slot] = cards.has(Cards.at("snap"))
	_chords[slot] = cards.has(Cards.at("chord"))


## `bolts` is a list of [id, x, y, colour, radius] with smoothed positions.
func pose(bolts: Array, mines: PackedInt32Array, dt: float, time: float) -> void:
	var n := mini(bolts.size(), Sim.MAX_BOLTS)
	var now := {}
	var plain := 0
	var usual: float = Cards.BASE.bs * Shapes.U
	_shaped.begin()
	_wake(dt)
	_pose_water(dt)
	for f in flying:
		_shaped.add_flying(f[0], f[1], f[2], time, f[3] if f.size() > 3 else 0.0)
	for i in n:
		var b: Array = bolts[i]
		var at := Shapes.at(b[1], b[2], BOLT_HEIGHT)
		var was: Variant = _was.get(b[0])
		var dir := Vector3.ZERO
		var pace := -1.0  # evened out, because news of a bolt comes in jumps
		if was:
			var step: Vector3 = at - was[0]
			var far := step.length()
			pace = was[2]
			if far <= 3.0:  # else it jumped across the arena
				dir = step / far if far > 0.001 else was[1]
				if dt > 0.0:
					var fresh := far / dt / usual
					pace = fresh if pace < 0.0 else lerpf(pace, fresh, minf(1.0, dt * 8.0))
			was[0] = at
			was[1] = dir
			was[2] = pace
		else:
			was = [at, dir, pace]
		now[b[0]] = was
		if b[3] > 4:  # not a bolt at all, see Sim.Kind
			_shaped.add_kind(b[3] - 4, b[0], at, b[4] * Shapes.U, dir, time)
			if b[3] - 4 == Sim.Kind.BALL and anchor != Vector3.INF:
				_shaped.add_chain(anchor + Vector3(0, 1.6, 0), at)
			continue
		if b[4] >= WAVE and _chords.get(b[3], false) and dir != Vector3.ZERO:
			_shaped.add_wave(b[3], at, b[4] * Shapes.U, dir, time)
			continue
		var look: Dictionary = _worn.get(b[3], PLAIN)
		if not is_same(look, PLAIN):
			_shaped.add(look, b[0], b[3], at, b[4] * Shapes.U, dir, time, pace if pace >= 0.0 else 1.0)
			continue
		if _paper:
			_paper_bolt(plain, b, at, dir, time)
			plain += 1
			continue
		var r: float = maxf(0.3, b[4] * Shapes.U * 1.15)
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

	_lying = mines
	for key in _nods.keys():
		_nods[key].t += dt
		if _nods[key].t > NOD:
			_nods.erase(key)
	_pose_mines(mines, time)
	_animate(dt)


## `mines` is x, y and colour + kind * 8. Kinds: 0 potion, 1 glue, 2 sandwich, 3 burning puddle, 4 cardboard twin, 5 gnome, 6 star, 7 the golden hat, 8 flower, 9 its stump, 10 a picnic, 11 a bowl of soup.
func _pose_mines(mines: PackedInt32Array, time: float) -> void:
	var used := {}
	var potions := 0
	var beat := floorf(time * 12.0) / 12.0
	var bowls := {}
	for i in mini(MAX_MINES, mines.size() / 3):
		var x := mines[i * 3]
		var y := mines[i * 3 + 1]
		var slot := mini(mines[i * 3 + 2] & 7, 4)
		var kind := mines[i * 3 + 2] >> 3
		if kind == Sim.Thing.PICNIC:  # in party_view.gd
			continue
		var turn := (x * 7 + y * 13) % 628 / 100.0  # from where it lies, so nothing spins when another one goes
		if kind == 0:
			var at := Shapes.at(x, y, 0.05 + absf(sin(time * 4.0 + turn)) * 0.12)
			var turned := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, sin(time * 5.0 + turn) * 0.15)
			_potions.multimesh.set_instance_transform(potions, Transform3D(turned, at))
			_corks.multimesh.set_instance_transform(potions, Transform3D(turned, at + turned.y * 1.3))
			_corks.multimesh.set_instance_color(potions, Shapes.COLOURS[slot])
			potions += 1
			continue
		var key := Vector2i(kind, slot if kind in [1, 4, 5, 8, 9, 11, Sim.Thing.BOMB] else 0)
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
				if _nods.has(Vector2i(x, y)):
					place.basis = _nod(_nods[Vector2i(x, y)]) * place.basis
			9:
				place.basis = place.basis * Basis.from_scale(Vector3(1.0, 0.9 + 0.12 * sin(beat * 6.0 + turn), 1.0))
			6:
				place = Transform3D(Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, sin(beat * 2.5 + turn) * 0.3) * Basis.from_scale(Vector3.ONE * (1.0 + 0.08 * sin(beat * 8.0 + turn))), Shapes.at(x, y, 1.15 + sin(time * 3.0 + turn) * 0.2))
			7:
				place = Transform3D(Basis(Vector3.UP, time * 1.2), Shapes.at(x, y, 0.75 + sin(time * 2.5) * 0.12))
			Sim.Thing.WHIRL:
				place.basis = Basis(Vector3.UP, time * 5.0)
			Sim.Thing.BOMB:  # swells with every tick
				place.basis = Basis(Vector3.BACK, sin(time * 40.0) * 0.08).scaled(Vector3.ONE * (0.85 + 0.25 * fposmod(time * 6.0, 1.0)))
			Sim.Thing.SOUP:  # pops up where it lands
				var spot := Vector2i(x, y)
				bowls[spot] = _bowls.get(spot, time)
				var pop := clampf((time - bowls[spot]) * 4.0, 0.0, 1.0)
				place.basis = Basis(Vector3.BACK, sin(beat * 3.0 + turn) * 0.07).scaled(Vector3.ONE * maxf(0.05, pop + 0.4 * sin(pop * PI)))
		_things[key].multimesh.set_instance_transform(n, place)
	_bowls = bowls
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
		Sim.Thing.WHIRL:
			pieces = SubLooks.whirl()
		Sim.Thing.BOMB:
			pieces = ClockLooks.bomb(c)
		Sim.Thing.SOUP:  # a bowl in its owner's colour, and a heart in the steam above it
			pieces.append([Shapes.lathe([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.62, 0.12), Vector2(1.12, 0.6), Vector2(1.18, 0.78), Vector2(1.0, 0.76), Vector2(0.0, 0.62)]), Transform3D.IDENTITY, c])
			pieces.append([Shapes.cutout(Shapes.circle(18, 1.02), 0.06), Transform3D(flat, Vector3(0, 0.7, 0)), Color("f8c545")])
			for i in 5:
				var a := i * 1.3 + 0.3
				pieces.append([Shapes.rod(0.17, 0.17, 0.1, 8), Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(cos(a) * 0.62, 0.78, sin(a) * 0.62)), Color("f07a2c") if i % 2 == 0 else Color("6fbf4a")])
			pieces.append([Shapes.box(Vector3(1.5, 0.1, 0.16), 0.04), Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.55), Vector3(0.95, 1.05, -0.45)), Color("dfe6ea")])
			var half := [Vector2(0, -0.62), Vector2(0.42, -0.24), Vector2(0.62, 0.1), Vector2(0.56, 0.38), Vector2(0.32, 0.5), Vector2(0.1, 0.42)]
			var heart := half + [Vector2(0, 0.24)]
			for i in range(half.size() - 1, 0, -1):
				heart.append(Vector2(-half[i].x, half[i].y))
			pieces.append([Shapes.cutout(heart, 0.2), Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0, 1.75, 0)), Color("ff5f86")])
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
	_full *= exp(-SETTLE * dt)
	for s in _struck:
		s[1] -= dt
	_struck = _struck.filter(func(s): return s[1] > 0.0)
	for s in _sparks:
		var b := Bit.new()
		b.pos = s.pos
		b.vel = s.vel
		b.r = s.r
		b.colour = s.colour.srgb_to_linear() if _paper else s.colour
		b.t = s.t
		b.life = s.life
		_flying_bits.append(b)
	_sparks.clear()
	var n := 0
	for b in _flying_bits:
		b.t += dt
		if b.t >= b.life:
			continue
		b.vel.y -= 26.0 * dt
		b.pos += b.vel * dt
		if b.pos.y < 0.15 and b.vel.y < 0.0:
			b.pos.y = 0.15
			b.vel *= Vector3(0.6, -0.4, 0.6)
		_flying_bits[n] = b  # closes the gaps
		n += 1
	_flying_bits.resize(n)
	if n > MAX_BITS:
		_flying_bits = _flying_bits.slice(-MAX_BITS)
	var mesh := _bits.multimesh
	for i in _flying_bits.size():
		var b := _flying_bits[i]
		var gone := b.t / b.life
		var size := b.r * (1.0 - gone * gone)
		var turn := Basis(_axes[i], b.t * 11.0 + i).scaled_local(Vector3.ONE * size) if _paper else Basis.from_scale(Vector3.ONE * size)
		mesh.set_instance_transform(i, Transform3D(turn, b.pos))
		mesh.set_instance_color(i, b.colour)
	mesh.visible_instance_count = _flying_bits.size()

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
		elif s.has("stand"):  # grows out of the floor in steps, stays a moment and sinks back
			var beat := floorf(s.t * STEPS) / STEPS
			s.node.scale = s.stand * Vector3(1.0, 1.25 if beat < 1.0 / STEPS else 1.0 if beat < s.life * 0.75 else 0.5, 1.0)
		elif s.has("topple"):  # a flat one that falls on its back
			var down := clampf((s.t - 0.1) / 0.28, 0.0, 1.0)
			s.node.rotation = Vector3(lerpf(-0.3, -PI / 2 + 0.05, down * down), s.topple * down, 0)
			s.node.position.y = lerpf(0.95, 0.15, down * down)
			s.node.scale = Vector3.ONE * minf(1.0, (1.0 - k) * 6.0)
		elif s.has("vel"):
			s.vel.y -= 22.0 * dt
			s.node.position += s.vel * dt
			s.node.rotation += s.spin * dt
			if s.node.position.y < 0.2 and s.vel.y < 0.0 and not s.get("sink", false):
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
	return maxi(1, roundi(n * detail * _calm))


## How big to draw what other players do: 1 as long as there is room, LEAST where one blast follows another. Late in a match, when
## everyone has cards and house rules pile up, they would hide the tanks and bolts.
func quiet() -> float:
	return clampf(1.15 - _full / FULL * (1.15 - LEAST), LEAST, 1.0)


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
	r *= _calm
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
	r *= _calm
	for i in 3 if _shows.size() < MAX_SHOWS else 1:
		var node := Shapes.put(self, Shapes.star(11 - i, 1.0 - i * 0.28, 0.6 - i * 0.18, 0.05), Shapes.paint(Color(colours[i]), 0.08, 0.6), at + Vector3(0, 0.3 + i * 0.25, i * 0.22))
		node.rotation = Vector3(-0.95, 0, i * 0.4)
		node.scale = Vector3.ONE * r * 0.45
		_shows.append({"node": node, "t": 0.0, "life": life + i * 0.05, "to": r, "paper": i * 0.4})


func _show(mesh: Mesh, at: Vector3, colour: Color, from: float, to: float, life: float, alpha := 0.8, glow := 2.0, flat := Vector3.ONE) -> Node3D:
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
	return node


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
			ring(floor_at, reach, c, 0.4)  # whose it is, all the way out
			if _calm > 0.7:
				ring(floor_at, reach * 0.72, DUST, 0.32)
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
			ring(at, 2.6, DUST, 0.3)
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
			ring(floor_at, 2.6, DUST, 0.3)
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
			ring(floor_at, 2.2, DUST, 0.25)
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
			_show(Shapes.ring(0.965, 1.0), Vector3(0, 0.3, 0), Color("fffdf6"), 10.0, 34.0, 0.5, 0.45, 1.2)  # thin: it crosses everything every four seconds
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
			for k in 3:  # thin ones: at this size a normal ring would hide what is under it
				_show(Shapes.ring(0.965, 1.0), Vector3(at.x, 0.25, at.z), [Color("ff4f9a"), Color("ffc94a"), Color("35c0ea")][k], 5.0, 16.0 + k * 11.0, 0.45 + k * 0.1, 0.75, 1.4)
			for i in 18:
				sparks(Shapes.at(randf_range(0.0, Sim.W), randf_range(0.0, Sim.H), 0.2), 3, Color("d9c8a8"), 9.0, 0.5, 0.6)
			flash(at, Color("ff4f9a"), 3.0, 14.0)
		"LOAN":
			for tone in ["d6a570", "ee5f96", "38a9e0", "ffe36a"]:
				sparks(at + Vector3(0, 1.0, 0), 3, Color(tone), 8.0, 0.4, 0.7)
			ring(floor_at, 2.4, Color("d6a570"), 0.4)
		"SOUL":  # out of whoever was hit
			puffs(at, 3, 0.45, 4.0, 0.3)
			sparks(at, 5, GraveLooks.PALE, 6.0, 0.35, 0.6)
		"SEND":
			ring(floor_at, 2.4, GraveLooks.PALE, 0.3)
			puffs(at, 4, 0.6, 6.0, 0.35)
		"BITE":
			sparks(at, 3, Color("e0301e"), 5.0, 0.3, 0.4)
		"BOING":  # all its air at once
			puffs(floor_at, 10, 0.8, 10.0, 0.45)
			ring(floor_at, 3.4, c, 0.3)
		"KEG", "GUN", "CRACK", "BOUNTY", "WHY":  # drawn by map_show.gd and knock_show.gd
			pass
		"CLING":
			sparks(at, 4, Color("dfe6ea"), 6.0, 0.3, 0.3)
		"COUPLE":  # clunk, and steam
			puffs(floor_at, 4, 0.5, 4.0, 0.4)
			sparks(at, 6, TrainLooks.BRASS, 7.0, 0.3, 0.4)
		"DERAIL":  # planks, wheels and coal
			_burst(at, 1.7, [c, TrainLooks.CREAM, TrainLooks.BRASS], 0.28)
			sparks(at, 8, TrainLooks.COAL, 9.0, 0.45, 0.7)
			sparks(at, 5, c, 8.0, 0.4, 0.6)
			puffs(floor_at, 4, 0.7, 5.0, 0.45)
		"DIVE":
			ring(floor_at, 2.4, SubLooks.SEA, 0.35)
			splash(at, 2.0, 0.9)
			sparks(floor_at, 8, SubLooks.FOAM, 7.0, 0.4, 0.5)
		"SURFACE":  # as wide as it sweeps others away
			var wide := maxf(40.0, r) * Shapes.U + 1.0
			_show(Shapes.ring(0.94, 1.0), floor_at, SubLooks.SEA, wide * 0.3, wide, 0.4, 0.9, 1.6)
			splash(at, wide * 0.62, 2.1)
			_pop(at + Vector3(0, -0.8, -0.9), _glare(3.4), SubLooks.SEA, 0.2, 11, 0.5)  # behind it
			sparks(at, 16, SubLooks.FOAM, 14.0, 0.5, 0.8)
			sparks(at, 10, SubLooks.SEA, 11.0, 0.5, 0.8)
		"TORPEDO":
			sparks(floor_at, 5, SubLooks.FOAM, 6.0, 0.3, 0.35)
		"GRAB":
			_pop(at + Vector3(0, -0.8, -0.9), 2.6, SubLooks.INK, 0.22, 10, 0.5)
			splash(at, 1.9, 0.8)
			sparks(at, 8, SubLooks.INK, 8.0, 0.45, 0.6)
		"REWIND":  # 0 where it goes, 1 where it arrives
			ring(floor_at, 3.0 if r else 1.8, ClockLooks.BRASS, 0.35)
			ring(floor_at, 2.2 if r else 2.8, ClockLooks.PALE, 0.4)
			sparks(at, 12, ClockLooks.PALE, 9.0, 0.4, 0.6)
			if r:
				_burst(at, 1.9, [c, ClockLooks.FACE, ClockLooks.BRASS], 0.3)
		"CUCKOO":
			puffs(at + Vector3(0, 1.5, 0), 3, 0.5, 4.0, 0.35)
			sparks(at + Vector3(0, 1.5, 0), 5, c, 7.0, 0.35, 0.5)
		"RUNAWAY":
			puffs(floor_at, 6, 0.7, 7.0, 0.45)
			sparks(floor_at, 8, Color("ffc21f"), 9.0, 0.3, 0.4)
		"FLING":
			ring(at, 2.6, Color("dfe6ea"), 0.22)
			sparks(at, 6, c, 9.0, 0.35, 0.4)
		_:
			return false
	return true


func event(e: Array) -> void:
	if e[1] == Sim.Ev.BOOM:
		_full += pow(e[4] * Shapes.U, 2.0)
		_calm = 1.0 if e[6] == LOUD else maxf(quiet(), 0.8) if e[6] == me + 1 else quiet()
	elif e[4] != me and not e[1] in Sim.VITAL:
		_calm = quiet()
	_event(e)
	_calm = 1.0


func _event(e: Array) -> void:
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
			if e[5] == 0 and _struck.any(func(s): return s[0].distance_to(at) < 2.2):  # the rest of a handful, or of a burst: one flash is enough
				_spray(at, way, 3, c, 16.0, 0.4, 0.4)
				return
			if e[5] == 0:
				_struck.append([at, 0.09])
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
			if _calm > 0.8:
				puffs(at, 1, 0.45, 1.0, 0.25)
		Sim.Ev.BOOM:
			var r: float = e[4] * Shapes.U
			var icy: bool = e[5] == 1
			var hot := Color("9fe8ff") if icy else Color("ff7a2c")
			if _paper:
				_burst(at, r, Style.value("frost" if icy else "blast"), 0.32 * _calm)
				if _calm > 0.7:
					_pop(at + Vector3(0, 1.1, 0.8), r * 0.75, Color.WHITE, 0.1, 9)
			else:
				_show(Shapes.ball(1.0), at, hot, r * 0.3 * _calm, r * _calm, 0.32 * _calm, 0.75, 1.6)
				_show(Shapes.ball(1.0), at, Color("ffffff") if icy else Color("ffe04a"), r * 0.2 * _calm, r * 0.6 * _calm, 0.22 * _calm, 0.9, 2.2)
			if _calm > 0.7:
				ring(at + Vector3(0, -1.1, 0), r * 1.05, hot, 0.45)
			else:  # as wide as ever, because it shows how far the blast reached, but thin
				_show(Shapes.ring(0.93, 1.0), at + Vector3(0, -1.1, 0), hot, r * 0.3, r * 1.05, 0.35, 0.9, 1.8)
			sparks(at, 14, hot, 17.0, 0.7, 0.8)
			sparks(at, 6, Color("d6a570"), 20.0, 0.75, 0.9)
			puffs(at + Vector3(0, -0.7, 0), 6, clampf(r * 0.3, 0.7, 1.5) * _calm, r * 2.6, 0.6, Color("e4f6fc") if icy else SMOKE)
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
		Sim.Ev.BOWL:
			ring(at + Vector3(0, -1.1, 0), 3.6, Color.WHITE, 0.4)
			puffs(at + Vector3(0, -1.0, 0), 5, 0.7, 8.0, 0.35)
		Sim.Ev.THUMP:
			ring(at, 1.6 + e[4] / 40.0, Color.WHITE, 0.22)
			if e[4] > 40:
				sparks(at, e[4] / 10, Color("fff1c4"), 9.0, 0.35, 0.35)
		Sim.Ev.SPLASH:
			for i in 2:
				ring(at + Vector3(0, -1.1, 0), 5.0 + i * 3.0, [Color("8fe04a"), c][i], 0.5 + i * 0.15)
			sparks(at, 34, Color("8fe04a"), 19.0, 0.8, 1.0)
			sparks(at, 14, c, 15.0, 0.6, 0.9)
			puffs(at, 8, 1.2, 10.0, 0.7)
		Sim.Ev.OOP:
			ring(at, 2.2, Color("ffd23f"), 0.3)
			sparks(at, 10, Color("ffd23f"), 12.0, 0.35, 0.4)
		Sim.Ev.ZAP:
			sparks(at, 12, Color("ffe14a"), 13.0, 0.35, 0.35)
		Sim.Ev.FIVE:
			ring(at, 3.0, Color("ffe36a"), 0.4)
			sparks(at, 16, Color.WHITE, 11.0, 0.35, 0.5)
		Sim.Ev.HOP:
			if e[4] == me:
				ring(at + Vector3(0, -1.2, 0), 1.8, DUST, 0.25)
			puffs(at + Vector3(0, -1.0, 0), 3, 0.5, 4.0, 0.3)
		Sim.Ev.LAND:
			ring(at + Vector3(0, -1.2, 0), 2.7 if e[4] == me else 2.0, DUST, 0.35 if e[4] == me else 0.25)
			sparks(at + Vector3(0, -1.0, 0), 8, Color("d9c8a8"), 8.0, 0.4, 0.4)
			puffs(at + Vector3(0, -1.0, 0), 5, 0.65, 8.0, 0.35)


## The usual way to go. The others are in knock_show.gd.
func fizzle(at: Vector3, slot: int) -> void:
	var c: Color = Shapes.COLOURS[slot]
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
	_wreck(at, c, _paint_of(slot))
	lose_hat(at, slot)


func lose_hat(at: Vector3, slot: int) -> void:
	_flying_hat(at, Shapes.COLOURS[slot], Looks.entry(Looks.clean(looks.get(slot, [])), Looks.Part.HAT).id)


## Flat as a card, with its tracks, until it folds away.
func pancake(at: Vector3, c: Color, way: Vector3) -> void:
	var h := Node3D.new()
	add_child(h)
	h.position = Vector3(at.x, 0.2, at.z)
	h.rotation.y = atan2(-way.z, way.x)
	Shapes.put(h, Shapes.rod(1.35, 1.35, 0.1, 18), Shapes.paint(c, 0.06), Vector3.ZERO, Vector3.ZERO, false)
	for side in [-1.0, 1.0]:
		Shapes.put(h, Shapes.box(Vector3(2.6, 0.08, 0.5), 0.03), Shapes.paint(Color("47525a"), 0.04), Vector3(0, -0.02, side * 1.15), Vector3.ZERO, false)
	_shows.append({"node": h, "t": 0.0, "life": 0.9, "stand": Vector3.ONE})


## A jagged streak that came from where `way` points away from, and one going on at an angle.
func zigzag(at: Vector3, way: Vector3, long: float, colour: Color) -> void:
	if way == Vector3.ZERO:
		way = Vector3.RIGHT
	for turn: float in [PI, 0.9]:
		var out := way.rotated(Vector3.UP, turn)
		var node := _show(Shapes.cutout([Vector2(0, -0.09), Vector2(0.36, 0.05), Vector2(0.4, -0.1), Vector2(1, 0), Vector2(0.44, 0.13), Vector2(0.4, 0.0), Vector2(0, 0.09)], 0.04), Vector3(at.x, 0.35, at.z), colour, long * 0.5, long, 0.34, 0.95, 1.5)
		node.rotation = Vector3(-PI / 2, atan2(-out.z, out.x), 0)


## Smoke straight up.
func column(at: Vector3, colour: Color, speed: float) -> void:
	for i in _some(6):
		_smoke.append({"pos": at + Vector3(randf_range(-0.5, 0.5), i * 0.35, -0.4), "vel": Vector3(randf_range(-1, 1), speed + i * 2.0, 0), "r": 1.0 - i * 0.09, "turn": randf() * TAU, "colour": colour, "t": 0.0, "life": 0.7})


## Snow or confetti coming down on a spot.
func fall(at: Vector3, r: float, n: int, colours: Array) -> void:
	for i in _some(n):
		var off := Vector2.from_angle(randf() * TAU) * r * sqrt(randf())
		_sparks.append({"pos": at + Vector3(off.x, randf_range(6.0, 9.0), off.y), "vel": Vector3(randf_range(-2, 2), randf_range(0.0, 7.0), randf_range(-2, 2)), "r": randf_range(0.3, 0.55), "colour": colours[i % colours.size()], "t": 0.0, "life": randf_range(1.0, 1.5)})


## The tank comes apart into the card it was made of. The pieces fold away before anyone could mistake them for something.
## `push` throws them all one way, `lift` is how high they go, and with `sink` they fall through the floor.
func _wreck(at: Vector3, c: Color, paint: int, size := 1.0, share := 1.0, push := Vector3.ZERO, lift := 1.0, sink := false) -> void:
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
	if _shows.size() >= MAX_SHOWS:  # a crowd: only enough to see whose it was
		n = mini(n, 1)
	var turn := randf() * TAU
	for i in n:
		var a := turn + i * TAU / n + randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0, sin(a))
		var node := Shapes.put(self, pieces[i][0], pieces[i][1], at + out * 0.6, pieces[i][2], false)
		node.scale = Vector3.ONE * size
		_shows.append({"node": node, "size": size, "t": 0.0, "life": randf_range(1.1, 1.5), "vel": out * randf_range(7.0, 12.0) * (0.25 if sink else 1.0) + push + Vector3(0, randf_range(9.0, 15.0) * lift, 0), "sink": sink,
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


# --- signature moves of the tank classes, see class_show.gd. `k` is how big to draw them, 0.5 to 1 ---

## How big a burst may be: smaller for whoever asked for softer flashes.
func _glare(r: float) -> float:
	return r * lerpf(0.55, 1.0, flashes)


## Which way the bolt that has just hit here was flying.
func way_of(at: Vector3) -> Vector3:
	return _way_of_bolt(at)


## The same for a castle's shield.
func shield_way(at: Vector3) -> Vector3:
	var best := 5.0
	var way := Vector3.ZERO
	for f in _air:
		var far := Vector2(f[0].x - at.x, f[0].z - at.z).length()
		if far < best:
			best = far
			way = f[1]
	return way


## Thrown shields leave little puffs behind.
func _wake(dt: float) -> void:
	_wake_t -= dt
	var puff := _wake_t <= 0.0
	if puff:
		_wake_t = 0.05
	var now := []
	var out := flying.filter(func(f): return f[1] in ["", "spikes"])  # not what circles or sticks to a tank
	for i in out.size():
		var at: Vector3 = out[i][2]
		var step := Vector3.ZERO
		if _air.size() == out.size():
			step = at - _air[i][0]
		var way: Vector3 = step.normalized() if step.length() > 0.01 and step.length() < 4.0 else _air[i][1] if _air.size() == out.size() else Vector3.ZERO
		now.append([at, way])
		if puff and way != Vector3.ZERO:
			_smoke.append({"pos": at - way * 0.9 + Vector3(0, -0.2, 0), "vel": -way * 2.0, "r": 0.4, "turn": randf() * TAU, "colour": SMOKE, "t": 0.0, "life": 0.28})
	_air = now


## A crescent on the floor, opening along `way`.
func sweep(at: Vector3, way: Vector3, r: float, colour: Color, life := 0.26) -> void:
	if way == Vector3.ZERO or _shows.size() >= MAX_SHOWS:
		return
	var node := _show(Shapes.cutout(_crescent(), 0.04), Vector3(at.x, 0.22, at.z), colour, r * 0.35, r, life, 0.9, 1.4)
	node.rotation = Vector3(-PI / 2, atan2(-way.z, way.x), 0)


func _crescent() -> Array:
	var out := []
	for i in 13:
		out.append(Vector2.from_angle(lerpf(-1.05, 1.05, i / 12.0)))
	for i in range(11, 0, -1):
		var a := lerpf(-1.05, 1.05, i / 12.0)
		out.append(Vector2.from_angle(a) * (1.0 - 0.3 * cos(a * PI / 2.1)))
	return out


## Pieces thrown mostly along `way`, tumbling. `shapes` are [mesh, colour], taken in turn.
func _shards(at: Vector3, way: Vector3, n: int, shapes: Array, speed: float, life := 0.8) -> void:
	var turn := randf() * TAU
	n = _some(n)
	for i in n:
		if _shows.size() >= MAX_SHOWS:
			return
		var a := turn + i * TAU / n
		var out := (Vector3(cos(a), 0, sin(a)) * (0.55 if way != Vector3.ZERO else 1.0) + way).normalized()
		var node := Shapes.put(self, shapes[i % shapes.size()][0], Shapes.paint(shapes[i % shapes.size()][1], 0.05), at + out * 0.5, Vector3(randf(), a, randf()), false)
		_shows.append({"node": node, "t": 0.0, "life": randf_range(life * 0.8, life * 1.1), "vel": out * randf_range(speed * 0.6, speed) + Vector3(0, randf_range(6.0, 11.0), 0),
			"spin": Vector3(randf_range(-10, 10), randf_range(-6, 6), randf_range(-10, 10))})


## Points standing around a spot, leaning outward by `lean`.
func _spikes(at: Vector3, n: int, r: float, tall: float, colours: Array, lean: float, life: float) -> void:
	for i in _some(n):
		if _shows.size() >= MAX_SHOWS:
			return
		var a := i * TAU / _some(n) + 0.3
		var high := tall * (1.0 if i % 2 else 0.7)
		var node := Shapes.put(self, Shapes.rod(0.24, 0.0, 1.0, 5), Shapes.paint(colours[i % colours.size()], 0.05), Vector3(at.x + cos(a) * r, high * 0.4, at.z + sin(a) * r), Vector3.ZERO, false)
		node.basis = Basis(Vector3(sin(a), 0, -cos(a)), lean)
		node.scale = Vector3(1, high, 1)
		_shows.append({"node": node, "t": 0.0, "life": life, "stand": Vector3(1, high, 1)})


## A bulldozer's blade, or its boulder, hits home: earth goes flying ahead and dust rolls out to both sides.
func ram(at: Vector3, way: Vector3, rock: bool, k: float) -> void:
	var low := Vector3(at.x, 0.3, at.z)
	_pop(at + Vector3(0, -0.8, -0.7), _glare(3.0 * k), ClassLooks.YELLOW, 0.2, 9, 0.45)
	sweep(at + way * 0.4, way, 4.4 * k, Color("fffdf6"))
	sweep(at, way, 3.0 * k, ClassLooks.YELLOW, 0.32)
	_spray(low, way, roundi(12 * k), Color("a9794a"), 17.0, 0.6, 0.7)
	_shards(at, way, roundi((6 if rock else 4) * k), [[Shapes.ball(0.34, 0.8, false), ClassLooks.STONE], [Shapes.box(Vector3(0.5, 0.4, 0.45), 0.08), ClassLooks.STONE.darkened(0.2)]], 13.0 if rock else 9.0)
	var side := way.cross(Vector3.UP)
	for i in _some(roundi(8 * k)):
		var out := side * (1.0 if i % 2 else -1.0)
		_smoke.append({"pos": low + out * 0.8, "vel": out * randf_range(5.0, 13.0) + way * randf_range(0.0, 6.0) + Vector3(0, randf(), 0), "r": randf_range(0.6, 1.0) * k, "turn": randf() * TAU, "colour": SMOKE, "t": 0.0, "life": randf_range(0.35, 0.6)})


## A thrown shield lands on somebody.
func bash(at: Vector3, way: Vector3, slot: int, k: float) -> void:
	_pop(at + Vector3(0, -0.7, -0.7), _glare(2.9 * k), CastleLooks.IRON, 0.2, 8, 0.4)
	_pop(at + Vector3(0, -0.6, -0.5), 1.9 * k, CastleLooks.GOLD, 0.16, 8, 0.4)
	sweep(at, way, 3.4 * k, Shapes.COLOURS[slot])
	_spray(at, way, roundi(10 * k), CastleLooks.GOLD, 18.0, 0.4, 0.5)
	_spray(at, way, roundi(6 * k), CastleLooks.IRON, 14.0, 0.45, 0.6)


## A bolt stops in the shield. `full` goes from 0 to 1, when it can't remember any more.
func caught(at: Vector3, full: float) -> void:
	_pop(at + Vector3(0, 0.1, 0.2), 0.8 + 0.7 * full, CastleLooks.GOLD if full > 0.5 else CastleLooks.IRON, 0.14, 6, 0.4)
	if full >= 1.0:
		ring(at, 1.9, CastleLooks.GOLD, 0.25)


## The shield leaves the castle, with more behind it for every bolt it caught.
func hurl(at: Vector3, way: Vector3, full: float) -> void:
	sweep(at, way, 2.6 + 1.6 * full, CastleLooks.GOLD if full > 0.3 else Color("fffdf6"))
	if full > 0.0:
		_spray(at, way, 3 + roundi(9 * full), CastleLooks.GOLD, 16.0, 0.4, 0.5)


## A double is hit, and was only cardboard: the picture falls flat on its back.
func unmask(at: Vector3, slot: int, k: float) -> void:
	var key := Vector2i(Sim.Thing.TWIN, slot)
	if not _things.has(key):
		_things[key] = _new_thing(key.x, slot)
	if _shows.size() < MAX_SHOWS:
		var node := Shapes.put(self, _things[key].multimesh.mesh, Shapes.merged_paint(0.05), Vector3(at.x, 0.95, at.z), Vector3(-0.3, 0, 0), false)
		_shows.append({"node": node, "t": 0.0, "life": 0.95, "topple": randf_range(-0.5, 0.5)})
	ring(Vector3(at.x, 0.2, at.z), 3.0 * k, Color("ffe36a"), 0.35)
	var card := Shapes.box(Vector3(0.52, 0.05, 0.74), 0.02, false)
	_shards(at + Vector3(0, 0.8, 0), Vector3.ZERO, roundi(6 * k), [[card, Color("fffdf6")], [card, Color("c4202f")], [card, Color("33303c")]], 9.0, 1.0)


## The first knockout of a hearse. As loud as any other, but what goes up is a ghost, and the lid of its coffin.
func pass_on(at: Vector3, slot: int, k: float) -> void:
	_pop(at + Vector3(0, -0.4, -0.5), _glare(5.0 * k), GraveLooks.PALE, 0.24, 11, 0.3)
	_wreck(at, Shapes.COLOURS[slot], _paint_of(slot), 0.8, 0.45 * k)
	_lid(at, 15.0)
	sparks(at, roundi(16 * k), Shapes.COLOURS[slot], 17.0, 0.6, 0.9)
	for i in _some(6):  # a column of pale smoke
		_smoke.append({"pos": at + Vector3(randf_range(-0.5, 0.5), i * 0.35, -0.4), "vel": Vector3(randf_range(-1, 1), 12.0 + i * 2.0, 0), "r": 1.0 - i * 0.09, "turn": randf() * TAU, "colour": Color("dcf3f7"), "t": 0.0, "life": 0.7})


## A coffin lid goes spinning.
func _lid(at: Vector3, up: float) -> void:
	if _shows.size() >= MAX_SHOWS:
		return
	var node := Shapes.put(self, Shapes.cutout(GraveLooks._outline(1.5), 0.16), Shapes.paint(GraveLooks.OAK, 0.06), at + Vector3(0, 0.6, 0), Vector3(-PI / 2, randf() * TAU, 0), false)
	_shows.append({"node": node, "t": 0.0, "life": 1.3, "vel": Vector3(randf_range(-6, 6), up, randf_range(-5, 1)), "spin": Vector3(randf_range(5, 9), randf_range(-3, 3), 4.0)})


## A ghost climbs back out: rays of light, earth, planks and the lid again.
func climb_out(at: Vector3, slot: int, k: float) -> void:
	_pop(at + Vector3(0, -0.6, -0.6), _glare(5.6 * k), Color("ffe36a"), 0.3, 12, 0.3)
	_lid(at, 17.0)
	_shards(at, Vector3.ZERO, roundi(4 * k), [[Shapes.box(Vector3(1.1, 0.12, 0.3), 0.03), GraveLooks.OAK]], 11.0, 1.0)
	sparks(Vector3(at.x, 0.3, at.z), roundi(12 * k), Color("5a3a24"), 14.0, 0.6, 0.8)
	sparks(at, roundi(10 * k), Shapes.COLOURS[slot], 13.0, 0.5, 0.8)
	puffs(Vector3(at.x, 0.5, at.z), roundi(8 * k), 1.0, 12.0, 0.55)


## Something drawn out of one tank and into another.
func stream(from: Vector3, to: Vector3, colour: Color) -> void:
	for i in _some(12):
		var life := 0.35 + i * 0.03
		var start := from + Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.6), randf_range(-0.6, 0.6))
		_sparks.append({"pos": start, "vel": (to - start) / life + Vector3(0, 13.0 * life, 0), "r": randf_range(0.45, 0.75), "colour": colour, "t": 0.0, "life": life * 1.15})


## A flower casts: it swings back, and loses a few petals the way the bolt went.
func bloom(at: Vector3, slot: int, petals: bool) -> void:
	var spot := _flower_at(at, slot, 60.0)
	if spot.x < 0:
		return
	var way := at - Shapes.at(spot.x, spot.y, at.y)
	way = way.normalized() if way.length() > 0.05 else Vector3.ZERO
	_nods[spot] = {"t": 0.0, "way": way, "up": false}
	if petals:
		_pop(at + Vector3(0, 0.1, -0.3), 1.35, ShedLooks.YOLK, 0.13, 8, 0.5)
		_spray(at, way, 4, ShedLooks.PETALS[randi() % ShedLooks.PETALS.size()], 11.0, 0.55, 0.5)
		_spray(at, way, 1, ShedLooks.LEAF, 7.0, 0.35, 0.5)


## A flower comes up.
func sprout(at: Vector3, _slot: int) -> void:
	_nods[Vector2i(roundi(at.x / Shapes.U + Sim.W / 2.0), roundi(at.z / Shapes.U + Sim.H / 2.0))] = {"t": 0.0, "way": Vector3.ZERO, "up": true}
	puffs(Vector3(at.x, 0.3, at.z), 3, 0.5, 5.0, 0.3)


func _flower_at(at: Vector3, slot: int, reach: float) -> Vector2i:
	var here := Vector2(at.x / Shapes.U + Sim.W / 2.0, at.z / Shapes.U + Sim.H / 2.0)
	var out := Vector2i(-1, -1)
	for i in range(0, _lying.size(), 3):
		if _lying[i + 2] == slot + Sim.Thing.FLOWER * 8:
			var far := here.distance_to(Vector2(_lying[i], _lying[i + 1]))
			if far < reach:
				reach = far
				out = Vector2i(_lying[i], _lying[i + 1])
	return out


## How a flower stands while it nods.
func _nod(n: Dictionary) -> Basis:
	var k: float = floorf(n.t * STEPS * 1.5) / (STEPS * 1.5) / NOD
	if n.up:
		var tall := [0.35, 0.8, 1.3, 1.15, 0.95, 1.0][mini(5, int(k * 6.0))] as float
		return Basis.from_scale(Vector3(2.0 - tall if tall > 1.0 else 1.0, tall, 1.0))
	var back := cos(k * PI * 1.5) * (1.0 - k)
	var out := Basis.from_scale(Vector3(1.0 + 0.2 * back, 1.0 - 0.18 * back, 1.0 + 0.2 * back))
	return Basis(Vector3.UP.cross(-n.way).normalized(), 0.55 * back) * out if n.way != Vector3.ZERO else out


## Green teeth close around a tank.
func snap(at: Vector3, k: float) -> void:
	_spikes(at, 9, 1.75, 1.7 * k, [ShedLooks.LEAF, ShedLooks.STEM], -0.55, 0.45)
	ring(Vector3(at.x, 0.2, at.z), 3.2 * k, Color("e8436a"), 0.3)
	_spray(Vector3(at.x, 0.4, at.z), Vector3.ZERO, roundi(9 * k), ShedLooks.EARTH, 11.0, 0.45, 0.6)


## Icicles shoot up around a tank. `size` is 1 for one that is frozen to the floor. Nothing at `k` 0.
func frost(at: Vector3, n: int, size: float, k: float) -> void:
	if k <= 0.0:
		return
	_spikes(at, n, 1.5 + 0.3 * size, 1.35 * size, [TruckLooks.ICE, Color("7fd0f5"), Color("eafaff")], 0.4, 0.3 + 0.25 * size)
	ring(Vector3(at.x, 0.2, at.z), (2.6 + size) * k, Color("7fd0f5"), 0.35)
	sparks(Vector3(at.x, 0.4, at.z), roundi(10 * k), Color("eafaff"), 12.0, 0.45, 0.6)


## Triple Axel: skate marks all the way round, and ice shavings flung out sideways.
func spin_out(at: Vector3, k: float) -> void:
	for i in 3:
		sweep(at, Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 3), 3.6 * k, [Color("7fd0f5"), Color("eafaff"), TruckLooks.PINK][i], 0.34)
	for i in _some(roundi(16 * k)):
		var a := i * TAU / 16.0
		var out := Vector3(cos(a), 0, sin(a))
		_sparks.append({"pos": Vector3(at.x, 0.5, at.z) + out, "vel": out * 9.0 + out.cross(Vector3.UP) * 11.0 + Vector3(0, 5.0, 0), "r": 0.5, "colour": Color("eafaff"), "t": 0.0, "life": 0.55})
	puffs(Vector3(at.x, 0.4, at.z), roundi(6 * k), 0.8, 11.0, 0.4, Color("e4f6fc"))


## A cast on the beat: sound waves out of the front, one more as the streak grows. `full` goes from 0 to 1.
func beat(at: Vector3, way: Vector3, full: float) -> void:
	for i in 1 + int(full * 2.0):
		sweep(at + way * (1.3 + i * 0.8), way, 2.3 + 1.0 * full + i * 0.4, [VanLooks.PINK, VanLooks.GOLD, VanLooks.BLUE][i], 0.22 + i * 0.04)
	if full >= 1.0:
		_pop(at + Vector3(0, -0.8, -0.7), _glare(2.6), VanLooks.GOLD, 0.16, 10, 0.5)


## Drop the Bass: confetti out of both speakers.
func drop(at: Vector3) -> void:
	_pop(at + Vector3(0, -0.7, -0.8), _glare(6.0), VanLooks.PINK, 0.3, 14, 0.4)
	_pop(at + Vector3(0, -0.6, -0.6), _glare(4.0), VanLooks.GOLD, 0.24, 12, 0.4)
	for c in [VanLooks.PINK, VanLooks.GOLD, VanLooks.BLUE, Color("fffdf6")]:
		sparks(at + Vector3(0, 0.6, 0), 8, c, 21.0, 0.5, 1.2)
	puffs(Vector3(at.x, 0.4, at.z), 10, 1.1, 17.0, 0.6)


## A hearse lets its little ghosts go: a cold gust in every direction, and wisps rising off the coffin.
func send_off(at: Vector3, n: int, k: float) -> void:
	_pop(at + Vector3(0, -0.6, -0.6), _glare(3.6 * k), GraveLooks.PALE, 0.22, 10, 0.4)
	for i in n:
		sweep(at, Vector3.RIGHT.rotated(Vector3.UP, i * TAU / maxi(1, n)), 3.4 * k, GraveLooks.PALE, 0.32)
	for i in _some(4):
		wisp(at + Vector3(randf_range(-0.7, 0.7), 0.6, 0), 0.7, Color("dcf3f7"))


## Someone comes down on a tank full of air, and goes straight up again.
func boing(at: Vector3, slot: int, k: float) -> void:
	var low := Vector3(at.x, 0.3, at.z)
	_pop(at + Vector3(0, -0.8, -0.7), _glare(3.8 * k), Color("fffdf6"), 0.22, 12, 0.6)
	ring(low, 5.0 * k, Color("fffdf6"), 0.4)
	for c in [Shapes.COLOURS[slot], Color("ee5f96"), Color("ffe36a"), Color("38a9e0")]:
		sparks(low, roundi(4 * k), c, 16.0, 0.5, 0.8)
	puffs(low, roundi(6 * k), 1.0, 15.0, 0.5)


## Water leaps up all round a spot and falls outward, `r` metres wide and `tall` high. Low in front, so it hides nobody.
func splash(at: Vector3, r: float, tall: float) -> void:
	if _crowns.size() >= 8:
		return
	if not _wave:
		var pieces := []
		for k in 14:
			var a := k * TAU / 14
			var high: float = (1.0 if k % 2 else 0.72) * (0.75 - 0.35 * sin(a))
			var leaf := [Vector2(-0.24, 0), Vector2(0.24, 0), Vector2(0.17, high * 0.6), Vector2(0.0, high), Vector2(-0.15, high * 0.55)]
			var turn := Basis(Vector3.UP, PI / 2 - a) * Basis(Vector3.RIGHT, 0.35)
			pieces.append([Shapes.cutout(leaf, 0.05), Transform3D(turn, Vector3(cos(a), 0, sin(a)) * 0.8), [SubLooks.SEA, SubLooks.GLASS, SubLooks.FOAM][k % 3]])
		_wave = Shapes.merge(pieces)
	var node := Shapes.put(self, _wave, Shapes.merged_paint(0.05), Vector3(at.x, 0.05, at.z), Vector3.ZERO, false)
	node.visible = false
	_crowns.append({"node": node, "t": 0.0, "r": r * _calm, "tall": tall * _calm})


## Release the Kraken: arms whip up through the floor around a tank, bend over it, squeeze twice and go down again.
func grab(at: Vector3, k := 1.0) -> void:
	if _grabs.size() >= 24:  # four tanks in it already
		return
	if not _arm:
		_arm = Shapes.merge(SubLooks.long_arm())
	for i in 6:
		var a := i * TAU / 6 + PI / 6
		var size := (1.15 - 0.4 * sin(a)) * k  # small in front
		var node := Shapes.put(self, _arm, Shapes.merged_paint(0.05), Vector3(at.x + cos(a) * 2.1, -4.0, at.z + sin(a) * 1.9), Vector3(0, PI - a, 0.3), false)
		_grabs.append({"node": node, "t": -0.025 * i, "size": size, "turn": PI - a})


## Both move in steps, like all paper here.
func _pose_water(dt: float) -> void:
	for g in _grabs:
		g.t += dt
		var beat := floorf(maxf(g.t, 0.0) * STEPS) / STEPS
		var up := ease(clampf(beat / 0.14, 0.0, 1.0), 0.4) - smoothstep(GRASPED - 0.14, GRASPED + 0.06, beat)
		var squeeze := maxf(sin(clampf((beat - 0.3) / 0.22, 0.0, 1.0) * PI), sin(clampf((beat - 0.68) / 0.22, 0.0, 1.0) * PI))
		var bent := smoothstep(0.1, 0.24, beat)
		g.node.position.y = lerpf(-4.0, 0.0, up)
		g.node.rotation = Vector3(0, g.turn, lerpf(0.45, 0.0, bent) - 0.32 * squeeze)
		g.node.scale = Vector3.ONE * g.size
		if g.t > GRASPED + 0.1:
			g.node.queue_free()
	_grabs = _grabs.filter(func(g): return g.t <= GRASPED + 0.1)
	for c in _crowns:
		c.t += dt
		var part: float = floorf(c.t * STEPS) / STEPS / 0.5
		var high: float = maxf(0.04, sin(minf(part * 1.05 + 0.18, 1.0) * PI))
		var wide: float = c.r * (0.45 + 0.55 * sqrt(minf(part, 1.0)))
		c.node.visible = true
		c.node.scale = Vector3(wide, c.tall * high * 1.25, wide)
		if c.t > 0.5:
			c.node.queue_free()
	_crowns = _crowns.filter(func(c): return c.t <= 0.5)
