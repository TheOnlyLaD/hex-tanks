class_name BoltLooks
extends Node3D
## What a bolt looks like, from the cards of the wizard who cast it. Every computer knows those cards, so nothing extra is sent.
##
## A look has up to four parts, and each card adds one of them, so cards combine:
##   body    the shape, always in the owner's colour and always as wide as the plain star would be
##   face    something on the front, like eyes or a mouth
##   crown   something on top, like a halo
##   trail   what it pulls along
## When two cards want the same part, the one picked last wins. A few pairs have a shape of their own, see PAIRS.
##
## To add a card: put its id in a list below and draw it in _draw(). See them all with tests/art.gd, scene "bolts".

const BODY := ["split", "bouncy", "boom", "vamp", "frost", "boomer", "ghost", "sticky", "shotgun", "dice", "rocks", "puff", "snail", "speck", "sugar", "scoops", "fingers"]
const FACE := ["homing", "hungry", "steer", "second", "muddle", "itch", "trade", "kick", "huge", "deal"]
const CROWN := ["bless", "charge", "fumble"]
const TRAIL := ["twin", "rapid", "grow", "shove", "hook", "echo", "wiggle", "stutter", "express", "snail", "late", "volley", "stream", "chord", "fame"]
const PAIRS := {"moon": ["ghost", "grow"], "wasp": ["split", "homing"], "drop": ["rapid", "twin"], "crate": ["dice", "twin"]}
const R := 0.66   ## how far every body reaches from its middle

## How a body moves: it spins, rocks from side to side, or points where it flies.
const OWN := ["torpedo", "cuckoo", "past", "shade"]  ## Large and in their owner's colour: too much light would wash it out.
const ROCKS := ["ghost", "vamp", "rocks", "puff", "moon", "sticky", "crate", "snail", "scoops", "fingers"]
const POINTS := ["wasp", "drop", "shotgun"]

## How far a bolt is drawn from its middle for the radius it hits at, both in metres. A normal bolt hits at 0.325.
## Small ones are drawn larger than they hit, so they can be found, but never as large as a normal one.
const REACH_PAPER := [[0.0, 0.3], [0.18, 0.42], [0.325, 0.734], [0.65, 1.17], [1.3, 1.92]]
const REACH_LIGHT := [[0.0, 0.24], [0.18, 0.32], [0.325, 0.62], [0.65, 1.1], [1.3, 1.9]]   ## where plain bolts are smaller balls of light

const INK := Color("26170f")
const WHITE := Color("fffdf6")
const GOLD := Color("ffc94a")
const SHADE := Color("b0b0b0")   ## on a body: the owner's colour, darker

## All of one kind of piece, and how many there are in this frame.
class Part:
	var mesh: MultiMesh
	var n := 0
	var painted := PackedColorArray()  # the colour each of them has, which seldom changes


## The pieces of one wizard's bolts, looked up once instead of for every bolt in every frame.
class Fit:
	var look: Dictionary
	var body: Part
	var left: Part       # the body when it flies to the left, if that is another one
	var mark: Part
	var mark_left: Part
	var face: Part
	var crown: Part
	var trail: Part
	var streak: Part
	var colour: Color
	var moves := ""      # "rocks", "points", "twice" or just spins
	var flaps := false
	var late := false
	var hits := -1.0     # the size that the rest is for. Most bolts of a wizard are equally big
	var out := 0.0
	var size := 1.0
	var low := 0.0
	var lean: Basis
	var grow: Basis


var _parts := {}      # "body star" and so on -> Part
var _fits := {}       # colour slot -> Fit
var _srgb := not (Style.is_a("cardboard") or Style.is_a("ink"))  # how the theme's material reads colours


## {"body": ..., "face": ..., "crown": ..., "trail": ...}, with "" for nothing.
static func of(cards: Array) -> Dictionary:
	var out := {"body": "star", "face": "", "crown": "", "trail": "plain"}
	var ids := cards.map(func(c): return Cards.LIST[c].id)
	for id: String in ids:
		for part in [["body", BODY], ["face", FACE], ["crown", CROWN], ["trail", TRAIL]]:
			if part[1].has(id):
				out[part[0]] = id
	for pair: String in PAIRS:
		if ids.has(PAIRS[pair][0]) and ids.has(PAIRS[pair][1]):
			out.body = pair
	if out.body == "wasp" and out.face == "homing":
		out.face = ""  # it has eyes of its own
	return out


static func reach(hits: float) -> float:
	var steps: Array = REACH_PAPER if Style.is_a("cardboard") or Style.is_a("ink") else REACH_LIGHT
	for i in range(1, steps.size()):
		if hits <= steps[i][0]:
			return remap(hits, steps[i - 1][0], steps[i][0], steps[i - 1][1], steps[i][1])
	return steps[-1][1] + (hits - steps[-1][0]) * 1.15


## Things that aren't spells, by Sim.Kind. Solid ones, seen from every side.
const KINDS := {Sim.Kind.BOULDER: "boulder", Sim.Kind.RABBIT: "rabbit", Sim.Kind.BALL: "ball"}


func add_kind(kind: int, id: int, at: Vector3, hits: float, dir: Vector3, time: float) -> void:
	var beat := floorf(time * 14.0) / 14.0
	var size := Basis.from_scale(Vector3.ONE * hits)
	if kind == Sim.Kind.RABBIT:  # hops along, upright
		var up := absf(sin(beat * 9.0 + id)) * 0.7
		_put("solid rabbit", Transform3D(Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, -signf(dir.x) * 0.25) * size * Basis.from_scale(Vector3.ONE * 1.35), at + Vector3(0, up - 0.3, 0)))
		return
	var over := dir.cross(Vector3.UP)
	var turned := Basis(over.normalized(), -beat * 11.0) if over.length() > 0.1 else Basis.IDENTITY  # tumbles the way it flies
	_put("solid " + KINDS.get(kind, "boulder"), Transform3D(turned * size, at))


## What flies or is carried around besides bolts, by `look`: "soul" a hearse's little ghost, "wagon ..." one of a train, "stuck" a bolt on a frying pan, otherwise
## a castle's shield on its way: flat, spinning, and with whatever spikes its owner's has.
func add_flying(colour: int, look: String, at: Vector3, time: float, way := 0.0) -> void:
	if look.begins_with("wagon"):  # it stands on the floor, and points along `way`
		_put("solid %s %d" % [look, colour], Transform3D(Basis(Vector3.UP, -way), Vector3(at.x, 0.03 * absf(sin(time * 9.0 + at.x * 2.0)), at.z)))
		return
	match look:
		"torpedo":
			_put("solid torpedo %d" % colour, Transform3D(Basis(Vector3.UP, -way) * Basis(Vector3.RIGHT, time * 9.0), Vector3(at.x, 0.45, at.z)))
			return
		"cuckoo":
			_put("solid cuckoo %d" % colour, Transform3D(Basis(Vector3.UP, -way) * Basis(Vector3.RIGHT, sin(time * 22.0) * 0.3), at + Vector3(0, 0.35 + 0.2 * sin(time * 14.0 + at.x), 0)))
			return
		"past":
			_put("solid past %d" % colour, Transform3D(Basis(Vector3.UP, floorf(time * 4.0) / 4.0 * 1.5), Vector3(at.x, 0.02, at.z)))
			return
		"shade":
			_put("solid shade %d" % colour, Transform3D(Basis(Vector3.RIGHT, -0.3) * Basis(Vector3.BACK, sin(floorf(time * 12.0) / 12.0 * 7.0) * 0.08), Vector3(at.x, 1.05, at.z)))
			return
	if look == "stuck":
		_put("solid stuck %d" % colour, Transform3D(Basis(Vector3.RIGHT, 0.6), at + Vector3(0, 0.55, 0)))
		return
	if look == "soul":
		var beat := floorf(time * 12.0) / 12.0
		_put("solid soul %d" % colour, Transform3D(Basis(Vector3.BACK, sin(beat * 8.0 + at.x) * 0.25), at + Vector3(0, 0.15 * sin(time * 9.0 + at.z), 0)))
		return
	var turn := Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.UP, floorf(time * 24.0) / 24.0 * 17.0)
	_put("solid shield %d %s" % [colour, look], Transform3D(turn * Basis.from_scale(Vector3.ONE * 0.85), at))


## The chain of a wrecking ball.
func add_chain(from: Vector3, to: Vector3) -> void:
	var way := to - from
	if way.length() < 0.5:
		return
	var n := clampi(roundi(way.length() / 0.55), 3, 12)
	var face := Basis(way.normalized(), Vector3.UP, way.normalized().cross(Vector3.UP).normalized())
	for i in n:
		_put("solid link", Transform3D(face * Basis(Vector3.RIGHT, PI / 2 * (i % 2)), from + way * (i + 0.5) / n))


## Power Chord's wave: as wide as it really hits.
func add_wave(slot: int, at: Vector3, hits: float, dir: Vector3, time: float) -> void:
	var beat := 1.0 + 0.06 * sin(floorf(time * 14.0) * 2.1)
	_put("solid wave", Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP).normalized()) * Basis.from_scale(Vector3(hits * beat, 1.6, hits)), Vector3(at.x, 0.55, at.z)), Shapes.COLOURS[slot])


func begin() -> void:
	for key in _parts:
		_parts[key].n = 0


func finish() -> void:
	for key in _parts:
		_parts[key].mesh.visible_instance_count = _parts[key].n


## One bolt. `hits` is the radius it really hits at, in metres. `dir` is the way it flies, or zero.
## `speed` is how fast it goes, with 1 for a normal bolt: fast ones pull a long trail, slow ones a short one.
func add(look: Dictionary, id: int, slot: int, at: Vector3, hits: float, dir: Vector3, time: float, speed := 1.0) -> void:
	var fit: Fit = _fits.get(slot)
	if not fit or not is_same(fit.look, look):
		fit = _fit(look, slot)
	if hits != fit.hits:
		_resize(fit, hits)
	at.y = lerpf(at.y, 0.45, fit.low)
	var beat := floorf(time * 14.0) / 14.0
	var turn := time * lerpf(7.0, 2.5, fit.low) + id
	if fit.moves == "rocks":
		turn = sin(beat * 7.0 + id) * 0.22
	elif fit.moves == "points":
		turn = atan2(-dir.z, dir.x)
	elif fit.moves == "twice":
		turn *= 2.0
	var place := Transform3D(fit.lean * Basis(Vector3.BACK, turn) * fit.grow, at)
	var left := fit.left != null and dir.x < 0.0
	_add(fit.left if left else fit.body, place, fit.colour)
	if fit.face:  # upright, so it can be read
		_add(fit.face, Transform3D(fit.lean * Basis(Vector3.BACK, sin(beat * 5.0 + id) * 0.15) * fit.grow, at), Color.WHITE)
	else:
		_add(fit.mark_left if left else fit.mark, place, Color.WHITE)
	if fit.crown:
		_add(fit.crown, Transform3D(fit.lean * Basis(Vector3.BACK, sin(beat * 6.0 + id) * 0.12) * fit.grow, at), Color.WHITE)
	if dir != Vector3.ZERO:
		var wide := clampf(fit.size, 0.8, 2.4)  # the trail of a tiny bolt is what gives it away
		var long := wide * (clampf(speed, 0.3, 2.6) if fit.late else clampf(speed, 0.6, 1.7))
		var side := dir.cross(Vector3.UP).normalized() * wide
		if fit.flaps and int(beat * 14.0) % 2:
			side = -side
		var tail := Transform3D(dir * long, Vector3.UP * wide, side, at - dir * (fit.out + 0.75 * long))
		_add(fit.trail, tail, fit.colour)
		_add(fit.streak, tail, Color.WHITE)


func _fit(look: Dictionary, slot: int) -> Fit:
	var f := Fit.new()
	f.look = look
	f.body = _part("body " + look.body)
	f.mark = _part("mark " + look.body)
	if look.body == "snail":
		f.left = _part("body snail left")
		f.mark_left = _part("mark snail left")
	if look.face:
		f.face = _part("face " + look.face)
	if look.crown:
		f.crown = _part("crown " + look.crown)
	f.trail = _part("trail " + look.trail)
	f.streak = _part("streak " + look.trail)
	f.colour = _tint(Shapes.COLOURS[slot])
	f.moves = "rocks" if ROCKS.has(look.body) else "points" if POINTS.has(look.body) else "twice" if look.body == "boomer" else ""
	f.flaps = look.trail in ["wiggle", "rapid"]
	f.late = look.trail == "late"
	_fits[slot] = f
	return f


func _resize(f: Fit, hits: float) -> void:
	f.hits = hits
	f.out = reach(hits)
	f.size = f.out / R
	f.low = smoothstep(0.5, 0.9, hits)  # big ones lie flat near the floor, so tanks stand out above them
	f.lean = Basis(Vector3.RIGHT, lerpf(-0.8, -PI / 2, f.low))
	f.grow = Basis.from_scale(Vector3(f.size, f.size, minf(f.size, 1.4)))


func _tint(colour: Color) -> Color:
	return colour if _srgb else colour.srgb_to_linear()


func _part(key: String) -> Part:
	if not _parts.has(key):
		var part := Part.new()
		part.mesh = _make(key).multimesh
		part.painted.resize(Sim.MAX_BOLTS)
		part.painted.fill(Color(0, 0, 0, 0))
		_parts[key] = part
	return _parts[key]


func _add(part: Part, at: Transform3D, colour: Color) -> void:
	if not part.mesh.mesh or part.n >= Sim.MAX_BOLTS:
		return
	part.mesh.set_instance_transform(part.n, at)
	if part.painted[part.n] != colour:
		part.painted[part.n] = colour
		part.mesh.set_instance_color(part.n, colour)
	part.n += 1


func _put(key: String, at: Transform3D, colour := Color.WHITE) -> void:
	_add(_part(key), at, _tint(colour))


func _make(key: String) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var pieces := _draw(key)
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	if pieces:
		node.multimesh.mesh = Shapes.merge(pieces)
		node.multimesh.instance_count = Sim.MAX_BOLTS
	var body := key.begins_with("body") or key.begins_with("solid")
	node.material_override = Shapes.merged_paint(0.05) if key.begins_with("solid wagon") else _paint(0.06 if body else 0.03, 0.78 if key.get_slice(" ", 1) in OWN else 1.15)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 60, 120))
	add_child(node)
	return node


func _paint(line: float, bright := 1.15) -> Material:
	if Style.is_a("cardboard"):
		return Shapes.card(Color.WHITE, line, 0.14)
	if not Style.is_a("night"):
		return Shapes.merged_paint(line)
	var glow := StandardMaterial3D.new()  # lit from inside, like the plain bolts of this theme
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	glow.albedo_color = Color(bright, bright, bright)
	glow.next_pass = Shapes.outline(line)
	return glow


# --- the drawings. Bodies, marks, faces and crowns face +Z; trails lie flat with the bolt at +X, 1.5 m long. ---

static func _at(x: float, y: float, z := 0.0, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, turn), Vector3(x, y, z))


static func _cut(points: Array, colour := Color.WHITE, at := Transform3D.IDENTITY, thick := 0.12) -> Array:
	return [Shapes.cutout(points, thick), at, colour]


static func _dot(x: float, y: float, r: float, colour: Color, z := 0.1, sides := 8) -> Array:
	return _cut(Shapes.circle(sides, r), colour, _at(x, y, z, PI / 8), 0.05)


static func _bar(a: Vector2, b: Vector2, wide: float, colour: Color, z := 0.1) -> Array:
	return [Shapes.box(Vector3(a.distance_to(b), wide, 0.05), 0.01), _at((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, z, (b - a).angle()), colour]


static func _eyes(y := 0.06, r := 0.17, apart := 0.19, z := 0.1) -> Array:
	var out := []
	for x in [-apart, apart]:
		out += [_dot(x, y, r, WHITE, z), _dot(x + r * 0.2, y - r * 0.15, r * 0.52, INK, z + 0.05)]
	return out


static func _strip(x: float, z: float, long: float, wide: float, colour := Color.WHITE, turn := 0.0) -> Array:
	return [Shapes.box(Vector3(long, 0.04, wide), 0.01), Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0, z)), colour]


## A shape lying flat in a trail.
static func _flat(points: Array, x: float, z: float, colour := Color.WHITE) -> Array:
	return [Shapes.cutout(points, 0.05), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(x, 0, z)), colour]


static func _starry(points: int, outer: float, inner: float) -> Array:
	return Shapes.circle(points * 2, outer, inner)


func _draw(key: String) -> Array:
	if key.begins_with("solid soul"):
		return GraveLooks.little_ghost(Shapes.COLOURS[int(key.split(" ")[2])])
	for what in {"torpedo": SubLooks.torpedo, "cuckoo": ClockLooks.cuckoo, "past": ClockLooks.past, "shade": ClockLooks.shade}:
		if key.begins_with("solid %s" % what):
			return {"torpedo": SubLooks.torpedo, "cuckoo": ClockLooks.cuckoo, "past": ClockLooks.past, "shade": ClockLooks.shade}[what].call(Shapes.COLOURS[int(key.split(" ")[2])])
	if key.begins_with("solid wagon"):
		return TrainLooks.wagon(key.split(" ")[2], Shapes.COLOURS[int(key.split(" ")[3])])
	if key.begins_with("solid stuck"):
		return [[Shapes.star(5, 0.42, 0.2, 0.12), Transform3D.IDENTITY, Shapes.COLOURS[int(key.split(" ")[2])]]]
	if key.begins_with("solid shield"):
		return CastleLooks.shield(Shapes.COLOURS[int(key.split(" ")[2])], key.ends_with("spikes"))
	match key:
		"solid boulder":
			return ClassLooks.boulder(1.25)
		"solid ball":
			return [[Shapes.ball(1.05), Transform3D.IDENTITY, ClassLooks.DARK], [Shapes.ball(0.3), Transform3D(Basis.IDENTITY, Vector3(0.5, 0.75, 0.35)), ClassLooks.STEEL], [Shapes.rod(1.08, 1.08, 0.16, 16), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3.ZERO), ClassLooks.YELLOW]]
		"solid rabbit":
			return ClassLooks.rabbit()
		"solid wave":  # Power Chord, seen from above, 1 m to each side, flying towards +X
			var out := []
			for k in 3:
				var arc := []
				for i in 13:
					arc.append(Vector2.from_angle(lerpf(-1.25, 1.25, i / 12.0)) * (1.05 - k * 0.3) - Vector2(0.35, 0))
				for i in 13:  # thin at the ends
					var t := i / 12.0
					arc.append(Vector2.from_angle(lerpf(1.2, -1.2, t)) * (1.05 - k * 0.3 - 0.2 * sin(t * PI) - 0.03) - Vector2(0.35, 0))
				out.append([Shapes.cutout(arc, 0.12), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), [Color.WHITE, SHADE, Color.WHITE][k]])
			return out
		"solid link":
			return [[Shapes.box(Vector3(0.52, 0.12, 0.34), 0.05), Transform3D.IDENTITY, ClassLooks.STEEL.darkened(0.25)]]
		"body star":
			return [[Shapes.star(5, R, 0.32, 0.12), Transform3D.IDENTITY, Color.WHITE]] if Style.is_a("cardboard") else [_cut(Shapes.circle(18, R - 0.04))]  # plain bolts are round in the other themes
		"body scoops":  # a scoop of ice cream, running a little
			var ball := [_cut(Shapes.circle(16, R - 0.08), Color.WHITE, _at(0, 0.05))]
			for x in [-0.36, -0.12, 0.12, 0.36]:
				ball.append(_cut(Shapes.circle(8, 0.15), Color.WHITE, _at(x, -0.36 - 0.1 * cos(x * 3.0))))
			return ball
		"mark scoops":
			var bits := [_dot(0.05, 0.48, 0.15, Color("e0303e"))]
			for k in 6:
				var at := Vector2.from_angle(k * 2.4) * (0.18 + 0.055 * k)
				bits.append(_bar(at, at + Vector2.from_angle(k * 1.7) * 0.17, 0.08, [WHITE, GOLD, INK][k % 3]))
			return bits
		"body split":  # three small stars that will come apart
			return range(3).map(func(k):
				var a: float = k * TAU / 3
				return [Shapes.star(5, 0.4, 0.2, 0.12), _at(cos(a) * 0.29, sin(a) * 0.29, k * 0.04, a), Color.WHITE])
		"body bouncy":
			return [_cut(Shapes.circle(14, R))]
		"mark bouncy":  # a beach ball
			var out := [_dot(0, 0, 0.13, WHITE)]
			for k in 3:
				var a := k * TAU / 3
				out.append(_cut([Vector2.from_angle(a) * 0.1, Vector2.from_angle(a - 0.3) * 0.62, Vector2.from_angle(a) * 0.65, Vector2.from_angle(a + 0.3) * 0.62], WHITE, _at(0, 0, 0.08), 0.03))
			return out
		"body boom":
			return [_cut(_starry(9, R, 0.42))]
		"mark boom":
			return [_cut(_starry(8, 0.38, 0.22), GOLD, _at(0, 0, 0.09), 0.05), _dot(0, 0, 0.13, WHITE, 0.14)]
		"body vamp":
			var half := [Vector2(0, -0.64), Vector2(0.36, -0.3), Vector2(0.62, 0.06), Vector2(0.6, 0.34), Vector2(0.4, 0.52), Vector2(0.17, 0.48), Vector2(0, 0.28)]
			var other := [Vector2(-0.17, 0.48), Vector2(-0.4, 0.52), Vector2(-0.6, 0.34), Vector2(-0.62, 0.06), Vector2(-0.36, -0.3)]
			return [_cut(half + other)]
		"mark vamp":  # a grin with fangs
			return [_cut([Vector2(-0.36, 0.1), Vector2(0.36, 0.1), Vector2(0.24, -0.1), Vector2(-0.24, -0.1)], Color("4a0f1c"), _at(0, 0, 0.09), 0.05),
				_cut([Vector2(-0.27, 0.1), Vector2(-0.09, 0.1), Vector2(-0.18, -0.2)], WHITE, _at(0, 0, 0.12), 0.06), _cut([Vector2(0.27, 0.1), Vector2(0.09, 0.1), Vector2(0.18, -0.2)], WHITE, _at(0, 0, 0.12), 0.06)]
		"body frost":
			var out := [_cut(Shapes.circle(6, 0.3))]
			for k in 6:
				var a := k * TAU / 6
				out.append([Shapes.box(Vector3(0.62, 0.15, 0.12), 0.02), _at(cos(a) * 0.35, sin(a) * 0.35, 0, a), Color.WHITE])
				for s in [-0.8, 0.8]:
					out.append([Shapes.box(Vector3(0.27, 0.1, 0.12), 0.02), _at(cos(a) * 0.46 + cos(a + s) * 0.1, sin(a) * 0.46 + sin(a + s) * 0.1, 0, a + s), Color.WHITE])
			return out
		"mark frost":
			return [_cut(_starry(6, 0.24, 0.12), Color("dff6ff"), _at(0, 0, 0.09), 0.05)]
		"body boomer":
			return [_cut([Vector2(-0.6, -0.27), Vector2(-0.38, -0.44), Vector2(0, 0.05), Vector2(0.38, -0.44), Vector2(0.6, -0.27), Vector2(0.2, 0.4), Vector2(0, 0.5), Vector2(-0.2, 0.4)])]
		"mark boomer":
			return [_bar(Vector2(-0.5, -0.12), Vector2(-0.28, -0.29), 0.1, WHITE, 0.08), _bar(Vector2(0.5, -0.12), Vector2(0.28, -0.29), 0.1, WHITE, 0.08)]
		"body ghost":
			return [_cut([Vector2(-0.4, -0.58), Vector2(-0.5, 0.15), Vector2(-0.34, 0.52), Vector2(0, 0.65), Vector2(0.34, 0.52), Vector2(0.5, 0.15), Vector2(0.4, -0.58), Vector2(0.27, -0.42), Vector2(0.13, -0.62), Vector2(-0.02, -0.42), Vector2(-0.18, -0.62), Vector2(-0.3, -0.42)])]
		"mark ghost":
			return [_dot(-0.17, 0.2, 0.12, INK), _dot(0.17, 0.2, 0.12, INK), _dot(0, -0.08, 0.1, INK)]
		"body sticky":
			return [_cut(range(20).map(func(i): return Vector2.from_angle(i * TAU / 20) * (0.53 + 0.1 * sin(i * 1.9) + 0.03 * sin(i * 3.1))))]
		"mark sticky":
			return [_cut([Vector2(-0.34, 0.1), Vector2(-0.14, 0.34), Vector2(0.04, 0.36), Vector2(-0.16, 0.2)], WHITE, _at(0, 0, 0.09), 0.04), _dot(0.2, -0.2, 0.09, WHITE)]
		"body shotgun":
			return [_cut([Vector2(R, 0), Vector2(-0.05, 0.34), Vector2(-0.45, 0.2), Vector2(-0.3, 0), Vector2(-0.45, -0.2), Vector2(-0.05, -0.34)])]
		"body dice", "body crate":
			return [[Shapes.box(Vector3(0.94, 0.94, 0.3), 0.08), Transform3D.IDENTITY, Color.WHITE]] if key == "body dice" else [
				[Shapes.box(Vector3(0.66, 0.66, 0.3), 0.06), _at(-0.24, 0.16, 0, 0.2), Color.WHITE], [Shapes.box(Vector3(0.6, 0.6, 0.3), 0.06), _at(0.28, -0.2, 0.08, -0.25), Color("d8d8d8")]]
		"mark dice":
			var out := [_dot(0, 0, 0.1, WHITE, 0.17)]
			for x in [-0.27, 0.27]:
				out += [_dot(x, x, 0.1, WHITE, 0.17), _dot(x, -x, 0.1, WHITE, 0.17)]
			return out
		"mark crate":
			return [_dot(-0.36, 0.28, 0.09, WHITE, 0.17), _dot(-0.12, 0.04, 0.09, WHITE, 0.17), _dot(0.28, -0.2, 0.11, WHITE, 0.25)]
		"body rocks":
			return [_cut([Vector2(-0.6, -0.2), Vector2(-0.5, 0.35), Vector2(-0.1, 0.62), Vector2(0.4, 0.5), Vector2(0.65, 0.05), Vector2(0.45, -0.46), Vector2(-0.1, -0.62)]),
				_cut([Vector2(0.4, 0.5), Vector2(0.65, 0.05), Vector2(0.45, -0.46), Vector2(0.2, 0.0)], SHADE, _at(0, 0, 0.05), 0.06), _cut([Vector2(-0.6, -0.2), Vector2(-0.1, -0.62), Vector2(-0.12, -0.25)], SHADE, _at(0, 0, 0.05), 0.06)]
		"mark rocks":  # sunglasses
			return [_cut([Vector2(-0.48, 0.24), Vector2(0.48, 0.24), Vector2(0.42, -0.04), Vector2(0.12, -0.04), Vector2(0.04, 0.12), Vector2(-0.04, 0.12), Vector2(-0.12, -0.04), Vector2(-0.42, -0.04)], INK, _at(0, 0, 0.12), 0.05), _bar(Vector2(-0.34, 0.06), Vector2(-0.26, 0.17), 0.06, WHITE, 0.17)]
		"body puff":
			return [_cut(Shapes.circle(14, 0.56), Color.WHITE, _at(0, 0.1)), _cut([Vector2(0, -0.36), Vector2(0.19, -0.64), Vector2(-0.19, -0.64)])]
		"mark puff":
			return [_cut([Vector2(-0.36, 0.16), Vector2(-0.2, 0.44), Vector2(-0.06, 0.5), Vector2(-0.22, 0.2)], WHITE, _at(0, 0, 0.09), 0.04)]
		"body snail", "body snail left":  # a shell, with the head looking out in front
			var s := -1.0 if key.ends_with("left") else 1.0
			return [_cut(Shapes.circle(14, 0.52), Color.WHITE, _at(-0.1 * s, 0.02)), _cut([Vector2(0.1, -0.5), Vector2(0.42, -0.5), Vector2(0.6, -0.16), Vector2(0.52, 0.06), Vector2(0.34, 0.0), Vector2(0.24, -0.2)].map(func(v): return Vector2(v.x * s, v.y)), SHADE, _at(0, 0, -0.03))]
		"mark snail", "mark snail left":
			var s := -1.0 if key.ends_with("left") else 1.0
			var out := []
			for eye in [Vector2(0.4, 0.22), Vector2(0.6, 0.16)]:
				out += [_dot(eye.x * s, eye.y, 0.1, WHITE), _dot((eye.x + 0.02) * s, eye.y, 0.05, INK, 0.14)]
			var mid := Vector2(-0.1 * s, 0.02)
			for k in 12:
				out.append(_bar(Vector2.from_angle(k * 0.85) * k * 0.033 + mid, Vector2.from_angle((k + 1) * 0.85) * (k + 1) * 0.033 + mid, 0.09, WHITE, 0.1))
			return out
		"body sugar":  # a wrapped sweet
			var out := [_cut(Shapes.circle(14, 0.42))]
			for s in [-1.0, 1.0]:
				out.append(_cut([Vector2(0.34 * s, 0.05), Vector2(0.6 * s, 0.27), Vector2(0.56 * s, 0.08), Vector2(0.66 * s, 0.0), Vector2(0.56 * s, -0.08), Vector2(0.6 * s, -0.27), Vector2(0.34 * s, -0.05)], SHADE))
			return out
		"mark sugar":
			return range(5).map(func(k): return _bar(Vector2.from_angle(k * TAU / 5) * 0.06, Vector2.from_angle(k * TAU / 5 + 0.7) * 0.38, 0.1, WHITE, 0.09))
		"body fingers":  # a glove, wide open
			var out := [_cut([Vector2(-0.3, -0.48), Vector2(0.26, -0.48), Vector2(0.34, 0.06), Vector2(-0.36, 0.06)])]
			for k in 4:
				out.append(_cut([Vector2(-0.085, 0), Vector2(0.085, 0), Vector2(0.095, 0.5), Vector2(0, 0.6), Vector2(-0.095, 0.5)], Color.WHITE, _at(-0.26 + k * 0.175, 0.0, 0, 0.24 - k * 0.16)))
			out.append(_cut([Vector2(0.2, -0.34), Vector2(0.5, -0.12), Vector2(0.64, 0.12), Vector2(0.48, 0.16), Vector2(0.24, -0.08)]))
			return out
		"mark fingers":  # glue on it
			return [_cut([Vector2(-0.28, 0.0), Vector2(0.24, 0.02), Vector2(0.22, -0.2), Vector2(0.1, -0.12), Vector2(0.02, -0.38), Vector2(-0.08, -0.14), Vector2(-0.2, -0.24)], Color("9be36a"), _at(0, 0, 0.09), 0.05)]
		"body speck":
			return [_cut(_starry(4, R, 0.4))]
		"mark speck":  # bright in the middle and dark around it, so it stands out on any floor
			return [_cut(Shapes.circle(10, 0.36), INK, _at(0, 0, 0.07), 0.04), _cut(_starry(4, 0.33, 0.17), WHITE, _at(0, 0, 0.11), 0.05)]
		"body moon":
			return [_cut(Shapes.circle(18, R)), _dot(-0.34, 0.32, 0.15, SHADE, 0.05), _dot(0.4, -0.26, 0.17, SHADE, 0.05), _dot(-0.26, -0.42, 0.1, SHADE, 0.05), _dot(0.36, 0.36, 0.08, SHADE, 0.05)]
		"mark moon":
			return [_dot(-0.17, 0.08, 0.11, INK), _dot(0.17, 0.08, 0.11, INK), _dot(0, -0.2, 0.09, INK)]
		"body wasp":
			return [_cut(range(14).map(func(i): return Vector2(cos(i * TAU / 14) * 0.52, sin(i * TAU / 14) * 0.32))), _cut([Vector2(-0.44, 0.13), Vector2(-0.44, -0.13), Vector2(-R, 0)], SHADE)]
		"mark wasp":
			return [_bar(Vector2(-0.22, -0.27), Vector2(-0.22, 0.27), 0.12, INK, 0.08), _bar(Vector2(0.03, -0.3), Vector2(0.03, 0.3), 0.12, INK, 0.08), _dot(0.3, 0.12, 0.09, WHITE), _dot(0.3, -0.12, 0.09, WHITE),
				_cut([Vector2(0.05, 0.2), Vector2(-0.3, 0.64), Vector2(-0.06, 0.62)], WHITE, _at(0, 0, 0.1), 0.04), _cut([Vector2(0.05, -0.2), Vector2(-0.3, -0.64), Vector2(-0.06, -0.62)], WHITE, _at(0, 0, 0.1), 0.04)]
		"body drop":
			return [_cut([Vector2(-R, 0), Vector2(-0.1, 0.36), Vector2(0.2, 0.42), Vector2(0.46, 0.3), Vector2(0.58, 0), Vector2(0.46, -0.3), Vector2(0.2, -0.42), Vector2(-0.1, -0.36)])]
		"mark drop":
			return [_cut([Vector2(0.08, 0.28), Vector2(0.34, 0.24), Vector2(0.44, 0.06), Vector2(0.28, 0.14)], WHITE, _at(0, 0, 0.09), 0.04)]

		"face homing":  # it has seen you
			return _eyes() + [_bar(Vector2(-0.38, 0.3), Vector2(-0.08, 0.17), 0.08, INK, 0.18), _bar(Vector2(0.38, 0.3), Vector2(0.08, 0.17), 0.08, INK, 0.18)]
		"face hungry":
			var out := _eyes(0.24, 0.12, 0.15) + [_cut([Vector2(-0.4, 0.06), Vector2(0.4, 0.06), Vector2(0.28, -0.32), Vector2(0, -0.42), Vector2(-0.28, -0.32)], Color("4a0f1c"), _at(0, 0, 0.1), 0.05)]
			for x in [-0.26, 0.0, 0.26]:
				out.append(_cut([Vector2(x - 0.12, 0.07), Vector2(x + 0.12, 0.07), Vector2(x, -0.13)], WHITE, _at(0, 0, 0.14), 0.05))
			return out
		"face steer":  # a steering wheel
			var out := [_dot(0, 0, 0.12, GOLD, 0.16)]
			for k in 10:
				var a := k * TAU / 10
				out.append(_bar(Vector2.from_angle(a) * 0.35, Vector2.from_angle(a + TAU / 10) * 0.35, 0.12, INK, 0.12))
			for k in 3:
				out.append(_bar(Vector2.ZERO, Vector2.from_angle(PI / 2 + k * TAU / 3) * 0.33, 0.09, INK, 0.12))
			return out
		"face second":  # three dots, still thinking
			return [_cut(range(14).map(func(i): return Vector2(cos(i * TAU / 14) * 0.5, sin(i * TAU / 14) * 0.27)), WHITE, _at(0, 0, 0.1), 0.05), _dot(-0.25, 0, 0.085, INK, 0.15), _dot(0, 0, 0.085, INK, 0.15), _dot(0.25, 0, 0.085, INK, 0.15)]
		"face muddle":  # a spiral
			var out := [_dot(0, 0, 0.42, WHITE, 0.08, 12)]
			for k in 11:
				out.append(_bar(Vector2.from_angle(k * 0.95) * k * 0.034, Vector2.from_angle((k + 1) * 0.95) * (k + 1) * 0.034, 0.085, Color("8a3fb0"), 0.13))
			return out
		"face itch":
			var out := []
			for p in [Vector2(-0.24, 0.12), Vector2(0.2, 0.2), Vector2(0.06, -0.24)]:
				out += [_dot(p.x, p.y, 0.15, Color("7bdc4a"), 0.1), _dot(p.x + 0.1, p.y + 0.04, 0.08, Color("3f7a24"), 0.13)]
			return out
		"face trade":  # two arrows, changing places
			var out := []
			for s in [-1.0, 1.0]:
				out += [_bar(Vector2(-0.3 * s, 0.17 * s), Vector2(0.14 * s, 0.17 * s), 0.12, WHITE, 0.1), _cut([Vector2(0.12 * s, 0.35 * s), Vector2(0.42 * s, 0.17 * s), Vector2(0.12 * s, -0.01 * s)], WHITE, _at(0, 0, 0.1), 0.05)]
			return out
		"face kick":  # a small paper sign
			return [[Shapes.box(Vector3(0.74, 0.54, 0.05), 0.01), _at(0, 0, 0.1, 0.1), WHITE], _bar(Vector2(-0.18, -0.16), Vector2(0.18, 0.16), 0.11, Color("e0301e"), 0.15), _bar(Vector2(-0.18, 0.16), Vector2(0.18, -0.16), 0.11, Color("e0301e"), 0.15)]

		"face huge":  # the sign on a wide load
			var out := [[Shapes.box(Vector3(1.04, 0.32, 0.05), 0.01), _at(0, 0, 0.1), Color("f8cf3a")]]
			for k in 4:
				out.append(_cut([Vector2(-0.02, -0.15), Vector2(0.1, -0.15), Vector2(0.02, 0.15), Vector2(-0.1, 0.15)], INK, _at(-0.39 + k * 0.26, 0, 0.14), 0.04))
			return out

		"face deal":  # half a heart for you, half for me
			var half := [Vector2(0, 0.2), Vector2(0.12, 0.36), Vector2(0.3, 0.36), Vector2(0.42, 0.2), Vector2(0.36, -0.04), Vector2(0, -0.4), Vector2(0.09, -0.18), Vector2(-0.06, -0.02), Vector2(0.07, 0.1)]
			var other := [Vector2(0, 0.2), Vector2(0.07, 0.1), Vector2(-0.06, -0.02), Vector2(0.09, -0.18), Vector2(0, -0.4), Vector2(-0.36, -0.04), Vector2(-0.42, 0.2), Vector2(-0.3, 0.36), Vector2(-0.12, 0.36)]
			return [_cut(half, WHITE, _at(0.05, 0, 0.1), 0.05), _cut(other, Color("e0301e"), _at(-0.05, 0, 0.1), 0.05)]

		"crown bless":
			var out := []
			for k in 10:
				var a := k * TAU / 10
				var b := (k + 1) * TAU / 10
				out.append(_bar(Vector2(cos(a) * 0.42, sin(a) * 0.15 + 0.78), Vector2(cos(b) * 0.42, sin(b) * 0.15 + 0.78), 0.1, GOLD, 0.14))
			return out
		"crown charge":  # lightning
			var out := []
			for s in [-1.0, 1.0]:
				out.append(_cut([Vector2(0.5 * s, 0.86), Vector2(0.36 * s, 0.6), Vector2(0.5 * s, 0.62), Vector2(0.4 * s, 0.36), Vector2(0.74 * s, 0.7), Vector2(0.58 * s, 0.7), Vector2(0.72 * s, 0.9)], Color("ffe36a"), _at(0, 0, 0.12), 0.06))
			return out
		"crown fumble":  # melting butter
			return [_cut([Vector2(-0.44, 0.34), Vector2(-0.36, 0.7), Vector2(0.36, 0.7), Vector2(0.44, 0.34), Vector2(0.3, 0.1), Vector2(0.2, 0.36), Vector2(0.02, 0.2), Vector2(-0.12, 0.38), Vector2(-0.3, 0.24)], Color("ffe06a"), _at(0, 0, 0.12), 0.08)]

		"trail fame":  # a red carpet, with the owner's colour down the middle
			return [_strip(0, 0, 1.5, 0.14)]
		"streak fame":
			return [[Shapes.box(Vector3(1.4, 0.05, 0.62), 0.01), Transform3D(Basis.IDENTITY, Vector3(0, -0.06, 0)), Color("d0202c")], _strip(0, -0.31, 1.4, 0.08, GOLD), _strip(0, 0.31, 1.4, 0.08, GOLD)]
		"trail plain":
			return [_strip(0, 0, 1.5, 0.16)]
		"streak plain":
			return [_strip(0, -0.25, 1.0, 0.16, WHITE), _strip(0, 0.25, 1.0, 0.16, WHITE)]
		"trail twin":  # two, side by side
			return [_strip(0, -0.2, 1.5, 0.17), _strip(0, 0.2, 1.5, 0.17)]
		"streak twin":
			return [_strip(0.1, 0, 1.1, 0.1, WHITE)]
		"trail rapid":
			return [_flat([Vector2(0.75, 0.36), Vector2(0.1, 0.42), Vector2(-0.5, 0.3), Vector2(-0.1, 0.12), Vector2(-0.85, -0.04), Vector2(-0.1, -0.14), Vector2(-0.35, -0.38), Vector2(0.2, -0.36), Vector2(0.75, -0.36)], 0, 0)]
		"streak rapid":
			return [[Shapes.cutout([Vector2(0.75, 0.2), Vector2(0.05, 0.16), Vector2(-0.4, 0.0), Vector2(0.05, -0.16), Vector2(0.75, -0.2)], 0.05), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.05, 0)), Color("ffe36a")]]
		"trail grow":  # it was this small a moment ago
			return range(3).map(func(k): return _flat(_starry(5, 0.34 - k * 0.09, 0.17 - k * 0.045), 0.42 - k * 0.5, 0))
		"trail shove":
			return [_strip(0.3, 0, 0.8, 0.14)]
		"streak shove":  # gusts
			var out := []
			for s in [-1.0, 1.0]:
				for k in 5:
					out.append(_strip(0.6 - k * 0.27, s * (0.24 + 0.05 * k * k * 0.35), 0.3, 0.13, WHITE, s * k * 0.13))
			return out
		"trail hook":
			return range(4).map(func(k): return _flat(Shapes.circle(8, 0.17), 0.55 - k * 0.38, 0.0))
		"streak hook":  # a chain
			return range(4).map(func(k): return _strip(0.36 - k * 0.38, 0, 0.26, 0.09, Color("8b949a")))
		"trail echo":  # its own echo
			return range(2).map(func(k): return _flat(range(18).map(func(i): return Vector2.from_angle(lerpf(-1.1, 1.1, i / 8.0)) * (0.5 - k * 0.1) if i < 9 else Vector2.from_angle(lerpf(1.1, -1.1, (i - 9) / 8.0)) * (0.36 - k * 0.1)), 0.05 - k * 0.45, 0))
		"streak echo":
			return [_flat(range(18).map(func(i): return Vector2.from_angle(lerpf(-1.1, 1.1, i / 8.0)) * 0.44 if i < 9 else Vector2.from_angle(lerpf(1.1, -1.1, (i - 9) / 8.0)) * 0.32), -0.16, 0, WHITE)]
		"trail wiggle":  # a ribbon
			var top := range(13).map(func(i): return Vector2(0.75 - i * 0.14, sin(i * 0.95) * 0.24 * minf(1.0, i / 3.0) + 0.1))
			var under := range(12, -1, -1).map(func(i): return Vector2(0.75 - i * 0.14, sin(i * 0.95) * 0.24 * minf(1.0, i / 3.0) - 0.1))
			return [_flat(top + under, 0, 0)]
		"trail express":  # long, straight and thin
			return [_flat([Vector2(0.75, 0.2), Vector2(-2.3, 0.0), Vector2(0.75, -0.2)], 0, 0)]
		"streak express":
			return [_strip(-0.35, -0.38, 2.0, 0.09, WHITE), _strip(-0.35, 0.38, 2.0, 0.09, WHITE), _strip(0.1, 0.2, 0.7, 0.07, WHITE), _strip(0.1, -0.2, 0.7, 0.07, WHITE)]
		"trail snail":  # slime
			var top := range(9).map(func(i): return Vector2(0.95 - i * 0.24, 0.28 - i * 0.022 + 0.07 * sin(i * 2.1)))
			var under := range(8, -1, -1).map(func(i): return Vector2(0.95 - i * 0.24, -0.28 + i * 0.022 + 0.07 * sin(i * 1.7)))
			return [_flat(top + under, 0, 0)]
		"streak snail":  # wet spots
			return [_flat(Shapes.circle(8, 0.12), 0.45, 0.06, WHITE), _flat(Shapes.circle(8, 0.08), 0.0, -0.1, WHITE), _flat(Shapes.circle(8, 0.1), -0.45, 0.05, WHITE)].map(func(p): return [p[0], p[1].translated(Vector3(0, 0.05, 0)), p[2]])
		"trail late", "streak late":  # arrows that stretch as it hurries up
			return range(3).filter(func(k): return (k % 2 == 0) == (key == "trail late")).map(func(k):
				var h: float = 0.42 - k * 0.08
				return _flat([Vector2(-0.16, h), Vector2(0.08, h), Vector2(0.36, 0), Vector2(0.08, -h), Vector2(-0.16, -h), Vector2(0.12, 0)], 0.42 - k * 0.5, 0, Color.WHITE if k % 2 == 0 else WHITE))
		"trail volley":  # three, one after the other
			return range(3).map(func(k): return _flat(Shapes.circle(10, 0.27 - k * 0.05), 0.42 - k * 0.5, 0))
		"streak volley":
			return range(3).map(func(k): return _flat(Shapes.circle(8, 0.13 - k * 0.025), 0.42 - k * 0.5, 0, WHITE)).map(func(p): return [p[0], p[1].translated(Vector3(0, 0.05, 0)), p[2]])
		"trail stream":  # drops from a hose
			return [_strip(0.45, 0, 0.6, 0.24), _flat(Shapes.circle(8, 0.13), -0.05, 0.1), _flat(Shapes.circle(8, 0.1), -0.35, -0.08), _flat(Shapes.circle(8, 0.07), -0.62, 0.05)]
		"streak stream":
			return [[Shapes.box(Vector3(0.5, 0.04, 0.08), 0.01), Transform3D(Basis.IDENTITY, Vector3(0.45, 0.04, 0)), WHITE]]
		"trail chord":  # the strings, and what they hum
			return [_strip(0.05, 0.16, 1.3, 0.07), _strip(0.05, -0.16, 1.3, 0.07), _strip(0.0, 0, 1.4, 0.07)]
		"streak chord":
			return range(3).map(func(k): return _strip(0.4 - k * 0.42, 0, 0.09, 0.62 - k * 0.12, GOLD if k % 2 else WHITE))
		"trail stutter":
			return [_strip(0.5, 0, 0.3, 0.2), _strip(0.05, 0, 0.3, 0.2), _strip(-0.4, 0, 0.3, 0.2)]
		"streak stutter":
			return [_strip(0.28, 0, 0.09, 0.4, WHITE), _strip(-0.17, 0, 0.09, 0.4, WHITE), _strip(-0.62, 0, 0.09, 0.4, WHITE)]
	return []
