class_name BossLooks
extends RefCounted
## What each boss wears and is built from, for one TankView. The number of a boss is its place in KINDS.
## A boss keeps its player's colour on the hull, the hat and the wand, and comes undressed again.
## Everything that doesn't move by itself is glued into a few meshes, so a boss costs little to draw.

const KINDS := ["king", "frost", "baron", "gnome", "bounce", "pinwheel", "vacuum", "recycler"]
const GOLD := Color("ffc21f")
const RED := Color("c4202f")
const WHITE := Color("fffdf6")
const INK := Color("2b1a14")
const IRON := Color("47525a")
const STEEL := Color("c3ced4")
const WOOD := Color("9a6538")
const ICE := Color("a8e2f7")
const PINK := Color("ee5f96")
const LEAF := Color("5fae45")
const FACING := Vector3(0, PI / 2, 0)      ## turns a cut-out to face forward
const FLAT := Vector3(-PI / 2, 0, 0)       ## lays it down

var kind := -1             ## what it is dressed as, -1 for no boss
var bits: Array[Node3D] = []
var _tank: TankView
var _head: Node3D          # sways like a hat
var _moving := {}          # name -> node
var _spin := 0.0
var _wind := 0.0


func undress() -> void:
	for n in bits:
		n.get_parent().remove_child(n)
		n.queue_free()
	bits.clear()
	_moving.clear()
	_head = null
	if kind > 0 and _tank.hats:
		_tank.hats[0].visible = true
	kind = -1


func dress(tank: TankView, which: int) -> void:
	_tank = tank
	undress()
	kind = clampi(which, 0, KINDS.size() - 1)
	var c: Color = Shapes.COLOURS[tank.colour]
	var lift := tank.count("wheels") * 0.22
	if kind == 0:  # the crown stands on the brim, around the player's own hat
		_head = _spot(tank.hats[0], Vector3(0, 0.1, 0))
	else:
		tank.hats[0].visible = false
		_head = _spot(tank.hats[0].get_parent(), tank.hats[0].position)
	_glue(_head, headgear(kind, c), 0.06)
	match KINDS[kind]:
		"king": _king(lift)
		"frost": _frost(c, lift)
		"baron": _baron(lift)
		"gnome": _gnome(c, lift)
		"bounce": _bounce(c, lift)
		"pinwheel": _pinwheel(c, lift)
		"vacuum": _vacuum(c, lift)
		"recycler": _recycler(c, lift)


## What a boss has on its head, standing on y = 0, about 2 m wide. In coloured pieces for Shapes.merge(), so it can also fly off.
static func headgear(which: int, c: Color) -> Array:
	var out := []
	match KINDS[which]:
		"king":
			for k in 8:
				var a := k * TAU / 8
				var wide := 0.74 * TAU / 8 * 0.56
				var tall := 1.15 if k % 2 == 0 else 0.8
				var panel := Transform3D(Basis(Vector3.UP, PI / 2 - a) * Basis(Vector3.RIGHT, 0.2), Vector3(cos(a), 0, sin(a)) * 0.74)
				out.append([Shapes.cutout([Vector2(-wide, 0), Vector2(wide, 0), Vector2(wide, 0.38), Vector2(0, tall), Vector2(-wide, 0.38)], 0.08), panel, GOLD])
				out.append([Shapes.box(Vector3(0.18, 0.18, 0.08), 0.02), panel * _at(Vector3(0, 0.24, 0.05), Vector3(0, 0, PI / 4)), RED if k % 2 == 0 else c])
				if k % 2 == 0:
					out.append([Shapes.ball(0.11), panel * _at(Vector3(0, tall + 0.05, 0)), WHITE])
		"frost":  # a scholar's cap with an icicle fringe
			out.append([Shapes.rod(0.56, 0.52, 0.42, 10), _at(Vector3(0, 0.1, 0)), Color("27405f")])
			out.append([Shapes.box(Vector3(1.75, 0.13, 1.75), 0.03), _at(Vector3(0, 0.4, 0), Vector3(0, PI / 4, 0)), Color("34567f")])
			out.append([Shapes.box(Vector3(1.0, 0.16, 1.0), 0.06), _at(Vector3(-0.15, 0.5, 0.05), Vector3(0, 0.4, 0)), WHITE])
			out.append([Shapes.ball(0.14), _at(Vector3(0, 0.62, 0)), c])
			for k in 4:  # the tassel hangs over the front right corner
				out.append([Shapes.box(Vector3(0.3, 0.07, 0.09), 0.02), _at(Vector3(0.15 + k * 0.24, 0.6 - k * 0.01, 0.1 + k * 0.05), Vector3(0, -0.2, 0)), c])
			out.append([Shapes.rod(0.2, 0.07, 0.62, 7), _at(Vector3(1.05, 0.26, 0.3)), c])
			for k in 7:
				var a := k * TAU / 7
				out.append([Shapes.rod(0.02, 0.1, 0.42, 5), _at(Vector3(cos(a) * 0.92, 0.16, sin(a) * 0.92)), ICE])
		"baron":  # a round bomb for a hat; the fuse is added when it is worn
			out.append([Shapes.rod(0.95, 0.9, 0.12, 14), _at(Vector3(0, 0.02, 0)), Color("35393f")])
			out.append([Shapes.ball(0.72), _at(Vector3(0, 0.55, 0)), Color("35393f")])
			out.append([Shapes.rod(0.75, 0.75, 0.2, 14), _at(Vector3(0, 0.3, 0)), c])
			out.append([Shapes.rod(0.24, 0.24, 0.24, 8), _at(Vector3(0, 1.28, 0)), STEEL])
			out.append([Shapes.box(Vector3(0.12, 0.34, 0.16), 0.03), _at(Vector3(0.42, 0.86, -0.3), Vector3(0.3, 0, -0.7)), WHITE])
			out.append([Shapes.rod(0.06, 0.06, 0.5, 6), _at(Vector3(-0.1, 1.55, 0), Vector3(0, 0, 0.45)), Color("e8cf94")])
		"gnome":  # a very tall pointed cap with a brim like a gangster's
			out.append([Shapes.rod(1.12, 1.05, 0.12, 14), _at(Vector3(0, 0.02, 0), Vector3(0, 0, -0.08)), INK])
			out.append([Shapes.hat(0.72, 2.3, 0.75), _at(Vector3(0, 0.04, 0)), c])
			out.append([Shapes.rod(0.77, 0.67, 0.3, 14), _at(Vector3(0, 0.22, 0)), INK])
			out.append([Shapes.star(5, 0.24, 0.12, 0.1), _at(Vector3(0.45, 0.27, 0.6), Vector3(0, PI / 4, 0)), GOLD])
			out.append([Shapes.cutout([Vector2(0, 0), Vector2(0.18, 0.4), Vector2(0.05, 0.95), Vector2(-0.12, 0.45)], 0.06), _at(Vector3(0.05, 0.3, 0.74), Vector3(-0.15, 0, 0.35)), WHITE])
		"bounce":  # a knight's helmet
			out.append([Shapes.lathe([Vector2(0.72, -0.3), Vector2(0.76, 0.2), Vector2(0.62, 0.6), Vector2(0.3, 0.84), Vector2(0.0, 0.9)], 10), _at(Vector3.ZERO), STEEL])
			out.append([Shapes.rod(0.82, 0.82, 0.14, 10), _at(Vector3(0, 0.08, 0)), GOLD])
			out.append([Shapes.box(Vector3(1.35, 0.14, 0.14), 0.03), _at(Vector3(0, 0.76, 0)), GOLD])
			for k in 6:  # the plume runs over the top and down the back
				var a := 0.3 + k * 0.42
				out.append([Shapes.ball(0.36 - k * 0.025), _at(Vector3(cos(a) * 0.72 - 0.05, 0.42 + sin(a) * 0.82, 0)), c if k % 2 == 0 else c.lerp(Color.WHITE, 0.35)])
		"pinwheel":  # a wide sun hat; the big pinwheel on top is added when it is worn
			out.append([Shapes.cutout(Shapes.circle(24, 1.3, 1.14), 0.1), _at(Vector3(0, 0.05, 0), FLAT), WHITE])
			out.append([Shapes.cutout(Shapes.circle(16, 1.02), 0.08), _at(Vector3(0, 0.11, 0), FLAT), PINK])
			out.append([Shapes.rod(0.62, 0.52, 0.5, 12), _at(Vector3(0, 0.3, 0)), c])
			out.append([Shapes.rod(0.65, 0.62, 0.16, 12), _at(Vector3(0, 0.2, 0)), WHITE])
			out.append([Shapes.rod(0.06, 0.06, 0.6, 6), _at(Vector3(0, 0.8, 0)), WOOD])
		"vacuum":  # slicked black hair with a streak, down to a point on the forehead
			out.append([Shapes.lathe([Vector2(0.5, -0.35), Vector2(0.6, 0.0), Vector2(0.52, 0.28), Vector2(0.24, 0.46), Vector2(0.0, 0.5)], 10), _at(Vector3(-0.2, 0.02, 0), Vector3(0, 0, 0.15)), Color("33263d")])
			out.append([Shapes.cutout([Vector2(-0.3, 0.12), Vector2(0.3, 0.12), Vector2(0.0, -0.2)], 0.1), _at(Vector3(0.38, 0.08, 0), FACING) * _at(Vector3.ZERO, Vector3(-0.5, 0, 0)), Color("33263d")])
			for z in [-0.17, 0.17]:
				out.append([Shapes.box(Vector3(0.85, 0.09, 0.13), 0.03), _at(Vector3(-0.1, 0.45, z), Vector3(0, 0, 0.12)), c])
		"recycler":  # a dustbin lid with a cracked crown and a fish bone
			out.append([Shapes.lathe([Vector2(1.12, 0.0), Vector2(1.14, 0.1), Vector2(0.95, 0.16), Vector2(0.6, 0.36), Vector2(0.0, 0.44)], 14), _at(Vector3.ZERO), Color("93a1a8")])
			out.append([Shapes.rod(1.18, 1.18, 0.1, 14), _at(Vector3(0, 0.02, 0)), c])
			for k in 5:  # half of somebody's crown
				var a := -1.1 + k * 0.62
				out.append([Shapes.cutout([Vector2(-0.18, 0), Vector2(0.18, 0), Vector2(0.18, 0.25), Vector2(0, 0.62 - (k % 2) * 0.2), Vector2(-0.18, 0.25)], 0.07), _at(Vector3(cos(a) * 0.55, 0.32, sin(a) * 0.55), Vector3(0, PI / 2 - a, 0)), GOLD])
			var bone := _at(Vector3(-0.35, 0.62, 0), Vector3(0, 0.35, 0.3))
			out.append([Shapes.box(Vector3(0.08, 0.08, 1.3), 0.02), bone, WHITE])
			for k in 3:
				out.append([Shapes.box(Vector3(0.6 - k * 0.1, 0.07, 0.09), 0.02), bone * _at(Vector3(0, 0, -0.25 + k * 0.28)), WHITE])
			out.append([Shapes.cutout([Vector2(-0.24, 0.1), Vector2(0.0, 0.26), Vector2(0.24, 0.1), Vector2(0.12, -0.24), Vector2(-0.12, -0.24)], 0.08), bone * _at(Vector3(0, 0, -0.75), FLAT), WHITE])
	return out


## p.wind rises from 0 to 1 while a boss gets ready, and stays 1 while its attack goes on.
func pose(p: Dictionary, dt: float, time: float) -> void:
	if kind < 0:
		return
	var beat := floorf(time * 12.0) / 12.0  # paper moves in visible steps
	_wind = lerpf(_wind, clampf(p.get("wind", 0.0), 0.0, 1.0), minf(1.0, dt * 12.0))
	var w := _wind
	var shake := sin(beat * 50.0) * w
	_spin += dt * (1.5 + w * 16.0)
	var turn := floorf(_spin * 6.0) / 6.0
	if kind > 0:
		_head.position = _tank.hats[0].position
		_head.rotation = _tank.hats[0].rotation
	match KINDS[kind]:
		"king":  # the crown lifts and turns, the jaw drops
			_head.position.y = 0.1 + 0.5 * w
			_head.rotation.y = turn * w * 0.7
			_moving.jaw.position.y = _moving.jaw.get_meta("home") - 0.32 * w
		"frost":  # the ice on its back grows
			_moving.ice.scale = Vector3.ONE * (1.0 + 0.45 * w)
			_moving.ice.rotation.x = shake * 0.05
		"baron":  # the catapult pulls back, then throws
			var let_go: bool = p.get("wind", 0.0) >= 1.0
			_moving.arm.rotation.z = -1.25 if let_go else 0.55 * w + shake * 0.03
			_moving.stone.visible = not let_go
			_moving.spark.scale = Vector3.ONE * (0.8 + 0.25 * sin(beat * 30.0) + 0.9 * w)
			_moving.spark.rotation.z = beat * 5.0
		"gnome":  # his two men jump up and down
			for i in 2:
				_moving["man%d" % i].position.y = _moving["man%d" % i].get_meta("home") + absf(sin(beat * (5.0 + 9.0 * w) + i * 1.6)) * (0.06 + 0.5 * w)
		"bounce":  # crouches on its springs, and stretches them in the air
			var stretch := 1.0 - 0.6 * w + 0.7 * sin(clampf(p.get("air", 0.0), 0.0, 1.0) * PI) + 0.05 * sin(beat * 6.0)
			_moving.springs.scale.y = stretch
			_tank.hull.position.y = 0.75 * stretch
			_tank.turret.position.y = _tank.count("wheels") * 0.22 + 0.75 * stretch
		"pinwheel":  # everything turns faster
			_moving.wheel.rotation.y = -turn * 1.6
			_moving.skirt.rotation.y = turn * 0.7
			for i in 2:
				_moving["hand%d" % i].rotation.x = turn * 2.0
		"vacuum":  # the bag fills up, the nozzle rattles
			var full := 1.0 + 0.5 * w + 0.04 * sin(beat * 8.0)
			_moving.bag.scale = Vector3(full, full, full)
			_moving.nozzle.rotation.x = shake * 0.12
			_moving.nozzle.scale = Vector3.ONE * (1.0 + 0.2 * w)
			_moving.swirl.rotation.x = turn * 2.0
		"recycler":  # the lid hops, the whole heap rattles
			_head.position.y += absf(sin(beat * 16.0)) * 0.5 * w
			_head.rotation.x += shake * 0.2
			_moving.heap.rotation = Vector3(shake * 0.06, 0, sin(beat * 37.0) * 0.05 * w)
			_moving.wheel.rotation.x = turn * 2.0
	if _moving.has("mark"):
		_moving.mark.rotation.y = floorf(time * 4.0) / 4.0 * _moving.mark.get_meta("turn", 0.0)


func _king(lift: float) -> void:
	var cape := []
	var back := _at(Vector3(-0.5, 1.95, 0), Vector3(0, -PI / 2, 0)) * _at(Vector3.ZERO, Vector3(-0.5, 0, 0))
	cape.append([Shapes.cutout([Vector2(-0.45, 0), Vector2(0.45, 0), Vector2(1.0, -1.55), Vector2(0.66, -1.3), Vector2(0.33, -1.6), Vector2(0, -1.3), Vector2(-0.33, -1.6), Vector2(-0.66, -1.3), Vector2(-1.0, -1.55)], 0.07), back, RED])
	for k in 7:  # a white fur collar with black flecks
		var a := PI * 0.5 + (k + 0.5) * PI / 7.0
		cape.append([Shapes.ball(0.24), _at(Vector3(cos(a) * 0.62, 1.62, sin(a) * 0.72)), WHITE])
		cape.append([Shapes.box(Vector3(0.07, 0.14, 0.07), 0.02), _at(Vector3(cos(a) * 0.8, 1.7, sin(a) * 0.9)), INK])
	_scowl(cape)
	_part(_tank.turret, cape)
	_teeth(lift)
	_mat(Shapes.circle(32, 1.48, 1.8), Color("6a3a8f"))


func _frost(c: Color, lift: float) -> void:
	var up := []
	for z in [-0.2, 0.2]:  # round spectacles
		for k in 8:
			var a := k * TAU / 8
			up.append([Shapes.box(Vector3(0.07, 0.17, 0.06), 0.02), _at(Vector3(0.62, 2.02 + sin(a) * 0.2, z * 1.1 + cos(a) * 0.2), Vector3(-a, 0, 0)), INK])
	for k in 5:  # a beard of icicles
		var z := (k - 2) * 0.17
		up.append([Shapes.rod(0.02, 0.13, 0.75 - absf(z) * 0.9, 5), _at(Vector3(0.52 - absf(z) * 0.3, 1.42 + absf(z) * 0.5, z), Vector3(0, 0, 0.2)), ICE])
	for k in 9:  # a scarf in its own colour
		var a := k * TAU / 9
		up.append([Shapes.box(Vector3(0.2, 0.26, 0.5), 0.06), _at(Vector3(cos(a) * 0.55, 1.5, sin(a) * 0.55), Vector3(0, -a, 0)), c if k % 2 else WHITE])
	_part(_tank.turret, up)
	var snow := []
	for s in [Vector3(0.7, 1.12, 0.5), Vector3(0.75, 1.1, -0.45), Vector3(-0.2, 1.15, 0.62), Vector3(-0.25, 1.15, -0.66), Vector3(0.3, 0.66, 0.92), Vector3(-0.5, 0.66, -0.95)]:
		snow.append([Shapes.ball(0.36, 0.5), _at(s + Vector3(0, lift, 0)), WHITE])
	for z in [-1.0, 1.0]:
		for k in 4:
			snow.append([Shapes.rod(0.01, 0.1, 0.36 + (k % 2) * 0.16, 5), _at(Vector3(-0.6 + k * 0.4, 0.62 + lift, z * 0.78)), ICE])
	_part(_tank.hull, snow)
	var ice := _spot(_tank.hull, Vector3(-0.8, 0.95 + lift, 0))
	bits.append(ice)
	_moving.ice = ice
	var far := Shapes.paint(Color("6fc4ea"), 0.06, 0.6)
	var near := Shapes.paint(Color("c4f0ff"), 0.05, 0.8)
	for k in 5:
		var a := (k - 2) * 0.5
		var tall := 2.1 - absf(a) * 0.75
		var dir := Vector3(-0.55, cos(a), sin(a) * 1.1).normalized()
		var s := Shapes.put(ice, Shapes.lathe([Vector2(0.14, 0), Vector2(0.3, tall * 0.62), Vector2(0.0, tall)], 5), far if k % 2 else near, dir * 0.1)
		s.quaternion = Quaternion(Vector3.UP, dir)
	_mat(_flake(), Color("bfeaf8"), 0.0)


func _baron(lift: float) -> void:
	_fuse(_head, Vector3(-0.22, 1.85, 0))
	var up := []
	for z in [-1.0, 1.0]:  # a moustache that curls up, and goggles
		for k in 5:
			up.append([Shapes.ball(0.17 - k * 0.022), _at(Vector3(0.6 - k * 0.07, 1.66 + k * k * 0.03, z * (0.1 + k * 0.17))), Color("4a2c17")])
		up.append([Shapes.rod(0.25, 0.25, 0.18, 10), _at(Vector3(0.5, 2.05, z * 0.23), Vector3(0, 0, PI / 2)), Color("d9a441")])
		up.append([Shapes.rod(0.17, 0.17, 0.2, 8), _at(Vector3(0.53, 2.05, z * 0.23), Vector3(0, 0, PI / 2)), Color("ffe9a0")])
		up.append([Shapes.box(Vector3(0.5, 0.14, 0.5), 0.05), _at(Vector3(0, 1.6, z * 0.62)), GOLD])  # epaulettes
		for k in 3:
			up.append([Shapes.box(Vector3(0.1, 0.2, 0.08), 0.02), _at(Vector3(-0.16 + k * 0.16, 1.46, z * 0.84)), GOLD])
	_part(_tank.turret, up)
	var low := []
	low.append([Shapes.box(Vector3(0.35, 0.5, 1.5), 0.05), _at(Vector3(-1.0, 0.95 + lift, 0)), WOOD])
	for z in [-0.55, 0.55]:
		low.append([Shapes.box(Vector3(0.24, 1.1, 0.16), 0.04), _at(Vector3(-1.0, 1.5 + lift, z)), WOOD])
	for z in [-1.0, 1.0]:  # spare stones and bombs along the sides
		for k in 3:
			low.append([Shapes.ball(0.27, 0.9, false), _at(Vector3(-0.5 + k * 0.52, 0.86 + lift, z * 0.98)), Color("8d9298") if k % 2 else Color("35393f")])
	_part(_tank.hull, low)
	var arm := _spot(_tank.hull, Vector3(-1.0, 1.9 + lift, 0))
	bits.append(arm)
	_moving.arm = arm
	_glue(arm, [
		[Shapes.rod(0.14, 0.14, 1.2, 8), _at(Vector3.ZERO, Vector3(PI / 2, 0, 0)), IRON],
		[Shapes.box(Vector3(1.4, 0.16, 0.22), 0.04), _at(Vector3(-0.45, 0.15, 0), Vector3(0, 0, -0.3)), WOOD],
		[Shapes.lathe([Vector2(0.2, 0), Vector2(0.52, 0.12), Vector2(0.62, 0.4), Vector2(0.52, 0.4), Vector2(0.0, 0.14)], 10), _at(Vector3(-1.2, 0.42, 0)), Color("6d4523")]], 0.05)
	_moving.stone = Shapes.put(arm, Shapes.ball(0.5, 0.92, false), Shapes.paint(Color("9aa0a6"), 0.05), Vector3(-1.2, 0.92, 0))
	_mat(Shapes.circle(18, 1.85, 1.3), Color("4d535b"))


func _gnome(c: Color, lift: float) -> void:
	var up := []
	up.append([Shapes.cutout([Vector2(-0.55, 0.15), Vector2(0.55, 0.15), Vector2(0.5, -0.35), Vector2(0.28, -0.75), Vector2(0.0, -1.05), Vector2(-0.28, -0.75), Vector2(-0.5, -0.35)], 0.2), _at(Vector3(0.5, 1.68, 0), FACING) * _at(Vector3.ZERO, Vector3(-0.25, 0, 0)), WHITE])
	for z in [-1.0, 1.0]:
		up.append([Shapes.ball(0.2, 0.7), _at(Vector3(0.64, 1.72, z * 0.18)), WHITE])
		up.append([Shapes.box(Vector3(0.5, 0.16, 0.42), 0.05), _at(Vector3(0, 1.62, z * 0.6)), Color("3a3f4a")])  # a pinstriped jacket
		for k in 3:
			up.append([Shapes.box(Vector3(0.04, 0.17, 0.44), 0.01), _at(Vector3(-0.16 + k * 0.16, 1.625, z * 0.6)), WHITE])
	up.append([Shapes.star(6, 0.2, 0.12, 0.12), _at(Vector3(0.32, 1.72, 0.62), Vector3(-0.6, 0.6, 0)), PINK])  # a flower on his lapel
	_part(_tank.turret, up)
	var low := []
	for z in [-1.0, 1.0]:  # a picket fence down both sides
		for k in 5:
			low.append([Shapes.cutout([Vector2(-0.13, 0), Vector2(0.13, 0), Vector2(0.13, 0.6), Vector2(0, 0.78), Vector2(-0.13, 0.6)], 0.08), _at(Vector3(-0.72 + k * 0.36, 0.5 + lift, z * 1.16)), WHITE])
		low.append([Shapes.box(Vector3(1.75, 0.1, 0.07), 0.02), _at(Vector3(0, 0.82 + lift, z * 1.1)), WHITE])
	for s in [[Vector3(0.72, 1.12, 0.48), 0.8], [Vector3(0.8, 1.12, -0.5), 1.0]]:  # toadstools on the bonnet
		low.append([Shapes.rod(0.13 * s[1], 0.1 * s[1], 0.4, 7), _at(s[0] + Vector3(0, 0.12 + lift, 0)), WHITE])
		low.append([Shapes.ball(0.34 * s[1], 0.65), _at(s[0] + Vector3(0, 0.36 * s[1] + lift, 0)), Color("e0503a")])
		for k in 4:
			low.append([Shapes.ball(0.07), _at(s[0] + Vector3(cos(k * 1.7) * 0.2, 0.36 * s[1] + 0.17 + lift, sin(k * 1.7) * 0.2)), WHITE])
	_part(_tank.hull, low)
	for i in 2:  # his men, looking out over the back
		var man := _spot(_tank.hull, Vector3(-0.85, 1.1 + lift, [-0.55, 0.55][i]))
		man.rotation.y = PI / 2 + [0.5, -0.5][i]
		man.scale = Vector3.ONE * 0.75
		man.set_meta("home", man.position.y)
		_glue(man, TankGear.gnome(c), 0.05)
		bits.append(man)
		_moving["man%d" % i] = man
	_mat(Shapes.circle(28, 1.84, 1.58), Color("4f9a3f"))
	var flowers := []
	for k in 7:
		var a := k * TAU / 7 + 0.3
		flowers.append([Shapes.star(6, 0.2, 0.11, 0.05), _at(Vector3(cos(a) * 1.5, 0.1, sin(a) * 1.5), FLAT), [WHITE, PINK, Color("ffd23f")][k % 3]])
	_glue(_moving.mark, flowers, 0.0, false)


func _bounce(c: Color, lift: float) -> void:
	var up := []
	for k in 5:  # the visor's slits, with the eyes looking out between them
		up.append([Shapes.box(Vector3(0.12, 0.34, 0.09), 0.02), _at(Vector3(0.62, 1.68, (k - 2) * 0.17)), STEEL])
	up.append([Shapes.box(Vector3(0.14, 0.12, 0.95), 0.03), _at(Vector3(0.62, 1.86, 0)), GOLD])
	for z in [-1.0, 1.0]:
		up.append([Shapes.ball(0.36, 0.8), _at(Vector3(0, 1.55, z * 0.62)), STEEL])
	_part(_tank.turret, up)
	var low := []
	var shield := [Vector2(-0.62, 0.5), Vector2(0, 0.62), Vector2(0.62, 0.5), Vector2(0.55, -0.15), Vector2(0, -0.72), Vector2(-0.55, -0.15)]
	low.append([Shapes.cutout(shield, 0.12), _at(Vector3(1.12, 0.85 + lift, 0), FACING), GOLD])
	low.append([Shapes.cutout(shield, 0.12), _at(Vector3(1.18, 0.86 + lift, 0), FACING, 0.8), c])
	for k in 4:  # a spring for a coat of arms
		low.append([Shapes.box(Vector3(0.08, 0.1, 0.6 - absf(k - 1.5) * 0.12), 0.02), _at(Vector3(1.27, 0.62 + k * 0.16 + lift, 0), Vector3(0.25 if k % 2 else -0.25, 0, 0)), WHITE])
	for x in [-0.6, 0.0, 0.6]:  # riveted armour along the sides
		for z in [-1.0, 1.0]:
			low.append([Shapes.box(Vector3(0.55, 0.62, 0.1), 0.05), _at(Vector3(x, 0.75 + lift, z * 1.16)), STEEL])
			low.append([Shapes.ball(0.08), _at(Vector3(x, 0.88 + lift, z * 1.24)), GOLD])
	_part(_tank.hull, low)
	var springs := _spot(_tank.tilt, Vector3.ZERO)
	bits.append(springs)
	_moving.springs = springs
	var coils := []
	for x in [-0.72, 0.72]:
		for z in [-0.85, 0.85]:
			for k in 4:
				coils.append([Shapes.rod(0.34, 0.34, 0.1, 10), _at(Vector3(x, 0.1 + k * 0.2, z), Vector3(0.2 if k % 2 else -0.2, 0, 0)), STEEL if k % 2 else Color("ff9a3c")])
	_glue(springs, coils, 0.05)
	_mat(Shapes.circle(24, 1.75), Color("3a7cc0"))
	_glue(_moving.mark, [[Shapes.cutout(Shapes.circle(24, 1.4), 0.04), _at(Vector3(0, 0.05, 0), FLAT), Color("26313c")]], 0.0, false)


func _pinwheel(c: Color, lift: float) -> void:
	var wheel := _spot(_head, Vector3(0, 1.12, 0))
	_moving.wheel = wheel
	_glue(wheel, _sails(1.2, c), 0.05)
	var up := []
	for z in [-1.0, 1.0]:  # long lashes, pink cheeks and pearls
		for k in 3:
			up.append([Shapes.box(Vector3(0.05, 0.24, 0.05), 0.01), _at(Vector3(0.58, 2.2, z * (0.18 + (k - 1) * 0.12)), Vector3(z * (0.2 + k * 0.3), 0, -0.4)), INK])
		up.append([Shapes.ball(0.12, 0.8), _at(Vector3(0.46, 1.78, z * 0.32)), PINK])
	for k in 11:
		var a := k * TAU / 11
		up.append([Shapes.ball(0.13), _at(Vector3(cos(a) * 0.6, 1.48, sin(a) * 0.6)), WHITE])
	_part(_tank.turret, up)
	for i in 2:  # one held out at each side
		var z: float = [-1.0, 1.0][i]
		var hand := _spot(_tank.turret, Vector3(0.35, 1.75, z * 1.15))
		hand.rotation.y = -z * 0.35
		bits.append(hand)
		var face := _spot(hand, Vector3(0.12, 0, 0))
		_glue(face, _sails(0.6, c).map(func(s): return [s[0], _at(Vector3.ZERO, Vector3(0, 0, -PI / 2)) * s[1], s[2]]), 0.04)
		_moving["hand%d" % i] = face
		_glue(hand, [[Shapes.box(Vector3(0.09, 0.95, 0.09), 0.02), _at(Vector3(-0.05, -0.42, -z * 0.12), Vector3(z * 0.25, 0, 0)), WOOD]], 0.04)
	var skirt := _spot(_tank.hull, Vector3(0, 0.98 + lift, 0))  # a skirt of folded paper around the hull
	bits.append(skirt)
	_moving.skirt = skirt
	var folds := []
	for k in 12:
		var a := k * TAU / 12
		folds.append([Shapes.cutout([Vector2(-0.2, 0), Vector2(0.2, 0), Vector2(0.44, -0.62), Vector2(-0.3, -0.5)], 0.06), _at(Vector3(cos(a) * 1.05, 0, sin(a) * 1.05), Vector3(0, PI / 2 - a, 0)) * _at(Vector3.ZERO, Vector3(-0.65, 0, 0)), [PINK, WHITE, Color("ffd23f"), WHITE][k % 4]])
	_glue(skirt, folds, 0.05)
	_mat(Shapes.circle(16, 1.84, 1.5), Color("f5a7c5"), 0.5)


func _vacuum(c: Color, lift: float) -> void:
	var dark := Color("33263d")
	var up := []
	var collar := [Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(0.78, 0.3), Vector2(1.0, 1.15), Vector2(0.45, 0.8), Vector2(0, 0.95), Vector2(-0.45, 0.8), Vector2(-1.0, 1.15), Vector2(-0.78, 0.3)]
	var behind := _at(Vector3(-0.5, 1.75, 0), FACING) * _at(Vector3.ZERO, Vector3(-0.35, 0, 0))
	up.append([Shapes.cutout(collar, 0.08), behind * _at(Vector3(0, 0, -0.05)), dark])
	up.append([Shapes.cutout(collar, 0.06), behind * _at(Vector3(0, 0.02, 0.03), Vector3.ZERO, 0.84), RED])
	for z in [-1.0, 1.0]:  # the cape spreads like bat wings, sloping down so it shows from above, and two fangs
		var wing := [Vector2(0.2, 0.0), Vector2(0.9, 0.62), Vector2(1.45, 0.42), Vector2(1.3, 0.1), Vector2(1.35, -0.4), Vector2(0.95, -0.25), Vector2(0.75, -0.75), Vector2(0.45, -0.5), Vector2(0.1, -0.95)].map(func(v): return Vector2(v.x * z, v.y))
		up.append([Shapes.cutout(wing, 0.07), _at(Vector3(-0.35, 1.55, 0), FACING) * _at(Vector3.ZERO, Vector3(-1.0, 0, 0)), dark])
		up.append([Shapes.cutout([Vector2(-0.09, 0), Vector2(0.09, 0), Vector2(0, -0.32)], 0.08), _at(Vector3(0.6, 1.7, z * 0.15), FACING) * _at(Vector3.ZERO, Vector3(-0.3, 0, 0)), WHITE])
	_part(_tank.turret, up)
	var low := []
	for k in 7:  # the hose from the bag to the nozzle, along the side
		var t := k / 6.0
		low.append([Shapes.rod(0.2, 0.2, 0.24, 8), _at(Vector3(lerpf(-1.0, 0.95, t), 0.95 + sin(t * PI) * 0.35 + lift, 1.05 - pow(absf(t * 2.0 - 1.0), 3.0) * 0.35), Vector3(0, 0, PI / 2 + cos(t * PI) * 0.5)), IRON if k % 2 else STEEL])
	low.append([Shapes.box(Vector3(0.3, 0.7, 1.3), 0.1), _at(Vector3(-0.95, 0.95 + lift, 0)), dark])
	_part(_tank.hull, low)
	var bag := _spot(_tank.hull, Vector3(-1.05, 1.35 + lift, 0))
	bits.append(bag)
	_moving.bag = bag
	_glue(bag, [
		[Shapes.ball(0.72, 1.1), _at(Vector3(-0.1, 0.2, 0)), Color("7a4a9a")],
		[Shapes.box(Vector3(0.5, 0.09, 1.0), 0.03), _at(Vector3(-0.1, 0.62, 0), Vector3(0, 0.3, 0)), c],
		[Shapes.cutout([Vector2(0, 0.12), Vector2(0.12, 0.26), Vector2(0.55, 0.22), Vector2(0.42, -0.06), Vector2(0.2, -0.02), Vector2(0, -0.24), Vector2(-0.2, -0.02), Vector2(-0.42, -0.06), Vector2(-0.55, 0.22), Vector2(-0.12, 0.26)], 0.08), _at(Vector3(-0.72, 0.45, 0), Vector3(0, -PI / 2, 0)) * _at(Vector3.ZERO, Vector3(-0.5, 0, 0)), WHITE]], 0.06)
	var nozzle := _spot(_tank.hull, Vector3(1.05, 0.7 + lift, 0))
	bits.append(nozzle)
	_moving.nozzle = nozzle
	_glue(nozzle, [
		[Shapes.lathe([Vector2(0.3, -0.2), Vector2(0.34, 0.1), Vector2(0.68, 0.5), Vector2(0.58, 0.5), Vector2(0.0, 0.15)], 12), _at(Vector3.ZERO, Vector3(0, 0, -PI / 2)), IRON],
		[Shapes.rod(0.7, 0.7, 0.1, 12), _at(Vector3(0.44, 0, 0), Vector3(0, 0, -PI / 2)), c]], 0.05)
	var swirl := _spot(nozzle, Vector3(0.5, 0, 0))
	_moving.swirl = swirl
	_glue(swirl, [[Shapes.cutout(Shapes.circle(12, 0.56), 0.03), _at(Vector3.ZERO, FACING), INK],
		[Shapes.star(5, 0.5, 0.14, 0.05), _at(Vector3(0.03, 0, 0), FACING), Color("b78ad6")]], 0.0, false)
	_mat(_bat(), Color("4a2f63"))


func _recycler(c: Color, lift: float) -> void:
	var up := []
	for z in [-1.0, 1.0]:  # button eyes that don't match, under a heavy scowl
		var r := 0.3 if z > 0 else 0.22
		up.append([Shapes.rod(r, r, 0.1, 10), _at(Vector3(0.6, 2.02, z * 0.25), Vector3(0, 0, PI / 2)), WHITE if z > 0 else Color("ffd23f")])
		up.append([Shapes.rod(r * 0.5, r * 0.5, 0.14, 8), _at(Vector3(0.62, 2.0, z * 0.25), Vector3(0, 0, PI / 2)), INK])
	for k in 3:  # a patched sack for a coat
		var a := PI * 0.6 + k * 0.6
		up.append([Shapes.box(Vector3(0.12, 0.62, 0.62), 0.04), _at(Vector3(cos(a) * 0.62, 1.5, sin(a) * 0.62), Vector3(0, -a, 0.2)), [Color("5fae45"), Color("d6a570"), Color("3a7cc0")][k]])
	_part(_tank.turret, up)
	_teeth(lift)
	var heap := _spot(_tank.hull, Vector3(-0.75, 1.0 + lift, 0))
	bits.append(heap)
	_moving.heap = heap
	var h := []
	h.append([Shapes.box(Vector3(1.0, 0.75, 1.0), 0.06), _at(Vector3(-0.2, 0.3, -0.35), Vector3(0, 0.3, 0)), Color("c8935c")])  # a box, taped
	h.append([Shapes.box(Vector3(1.02, 0.12, 0.2), 0.01), _at(Vector3(-0.2, 0.64, -0.35), Vector3(0, 0.3, 0)), Color("f0dca8")])
	h.append([Shapes.lathe([Vector2(0.28, -0.14), Vector2(0.52, -0.16), Vector2(0.56, 0.0), Vector2(0.52, 0.16), Vector2(0.28, 0.14), Vector2(0.26, 0), Vector2(0.28, -0.14)], 12), _at(Vector3(-0.25, 0.5, 0.65), Vector3(0.9, 0, 0.4)), Color("3b3f46")])  # a tyre
	h.append([Shapes.rod(0.24, 0.24, 0.6, 10), _at(Vector3(0.1, 1.0, -0.5), Vector3(0.2, 0, 0.3)), Color("d0463c")])  # tins
	h.append([Shapes.rod(0.25, 0.25, 0.26, 10), _at(Vector3(0.1, 1.0, -0.5), Vector3(0.2, 0, 0.3)), WHITE])
	h.append([Shapes.rod(0.2, 0.2, 0.42, 10), _at(Vector3(-0.35, 0.95, 0.05), Vector3(0.7, 0, 0.8)), STEEL])
	h.append([Shapes.lathe([Vector2(0.2, 0), Vector2(0.22, 0.5), Vector2(0.09, 0.75), Vector2(0.09, 0.98), Vector2(0, 0.98)], 9), _at(Vector3(-0.5, 0.75, 0.35), Vector3(0.3, 0, 0.5)), Color("66b77a")])  # a bottle
	h.append([Shapes.rod(0.34, 0.03, 1.2, 5), _at(Vector3(-0.62, 0.9, -0.65), Vector3(-0.5, 0, 0.5)), ICE])  # what is left of the others
	h.append([Shapes.ball(0.34), _at(Vector3(-0.7, 0.35, 0.1)), Color("35393f")])
	_glue(heap, h, 0.05)
	var wheel := _spot(heap, Vector3(-0.1, 1.45, 0.6))
	wheel.rotation.y = 0.5
	_moving.wheel = _spot(wheel, Vector3.ZERO)
	_glue(_moving.wheel, _sails(0.62, c).map(func(s): return [s[0], _at(Vector3.ZERO, Vector3(0, 0, -PI / 2 + 0.5)) * s[1], s[2]]), 0.04)
	_glue(heap, [[Shapes.box(Vector3(0.08, 1.0, 0.08), 0.02), _at(Vector3(-0.15, 0.95, 0.6)), WOOD]], 0.04)
	var low := []
	for z in [-1.0, 1.0]:  # odd plates nailed on
		low.append([Shapes.box(Vector3(0.8, 0.62, 0.1), 0.03), _at(Vector3(0.4, 0.8 + lift, z * 1.16), Vector3(0, 0, 0.12 * z)), Color("8d9aa1") if z > 0 else Color("5fae45")])
		low.append([Shapes.box(Vector3(0.7, 0.5, 0.1), 0.03), _at(Vector3(-0.35, 0.75 + lift, z * 1.2), Vector3(0, 0, -0.2 * z)), Color("c8935c") if z > 0 else Color("ff9a3c")])
	low.append([Shapes.lathe([Vector2(0.14, 0), Vector2(0.2, 0.5), Vector2(0.42, 0.75), Vector2(0.32, 0.75), Vector2(0, 0.5)], 10), _at(Vector3(0.55, 1.1 + lift, 0.5), Vector3(0.35, 0, -0.35)), IRON])  # a borrowed nozzle
	low.append([Shapes.rod(0.05, 0.05, 0.35, 5), _at(Vector3(0.62, 1.2 + lift, -0.5)), WHITE])
	low.append([Shapes.ball(0.26, 0.65), _at(Vector3(0.62, 1.4 + lift, -0.5)), Color("e0503a")])
	_part(_tank.hull, low)
	_mat(Shapes.circle(24, 1.6), Color("2f6b4a"), 0.35)
	var arrows := []
	for k in 3:  # three arrows chasing each other
		var arrow := []
		for i in 6:
			arrow.append(Vector2.from_angle(i * 0.27) * 1.86)
		arrow.append(Vector2.from_angle(1.35) * 2.0)
		arrow.append(Vector2.from_angle(1.85) * 1.58)
		arrow.append(Vector2.from_angle(1.35) * 1.16)
		for i in 6:
			arrow.append(Vector2.from_angle((5 - i) * 0.27) * 1.32)
		arrows.append([Shapes.cutout(arrow, 0.04), _at(Vector3(0, 0.05, 0), Vector3(-PI / 2, k * TAU / 3, 0)), Color("8fd17a")])
	_glue(_moving.mark, arrows, 0.0, false)


## Four folded paper sails lying flat, for a pinwheel.
static func _sails(r: float, c: Color) -> Array:
	var out := []
	for k in 4:
		var turn := _at(Vector3.ZERO, Vector3(0, k * TAU / 4, 0))
		out.append([Shapes.cutout([Vector2(0, 0), Vector2(r, 0), Vector2(r * 0.72, r * 0.72), Vector2(r * 0.12, r * 0.12)], 0.08), turn * _at(Vector3.ZERO, Vector3(-PI / 2 - 0.12, 0, 0)), c if k % 2 else PINK])
		out.append([Shapes.cutout([Vector2(0, 0), Vector2(r * 0.72, r * 0.72), Vector2(r * 0.3, r * 0.62)], 0.08), turn * _at(Vector3(0, 0.05, 0), Vector3(-PI / 2 + 0.12, 0, 0)), WHITE])
	out.append([Shapes.ball(r * 0.15), _at(Vector3(0, 0.06, 0)), Color("ffd23f")])
	return out


static func _flake() -> Array:
	var out := []
	for k in 6:
		var a := k * TAU / 6
		for q in [[-0.3, 0.75], [-0.2, 1.25], [-0.27, 1.55], [-0.06, 1.55], [0.0, 1.95], [0.06, 1.55], [0.27, 1.55], [0.2, 1.25]]:
			out.append(Vector2.from_angle(a + q[0]) * q[1])
	return out


static func _bat() -> Array:
	var out := []
	for k in 10:
		for q in [[0.0, 1.9], [0.12, 1.62], [0.31, 1.5], [0.5, 1.62]]:
			out.append(Vector2.from_angle((k + q[0]) * TAU / 10) * q[1])
	return out


func _scowl(pieces: Array) -> void:
	for z in [-0.2, 0.2]:
		pieces.append([Shapes.box(Vector3(0.12, 0.13, 0.42), 0.02), _at(Vector3(0.58, 2.2, z), Vector3(signf(z) * -0.5, 0, 0)), INK])


## Teeth across the front of the hull. The lower row moves.
func _teeth(lift: float) -> void:
	var low := []
	var top := []
	top.append([Shapes.box(Vector3(1.4, 0.6, 0.1), 0.03), _at(Vector3(0, -0.26, 0)), INK])
	for k in 5:
		top.append([Shapes.cutout([Vector2(-0.13, 0), Vector2(0.13, 0), Vector2(0, -0.34)], 0.08), _at(Vector3((k - 2) * 0.27, 0.02, 0.08)), WHITE])
	low.append([Shapes.box(Vector3(1.4, 0.14, 0.12), 0.03), _at(Vector3(0, -0.56, 0.02)), INK])
	for k in 4:
		low.append([Shapes.cutout([Vector2(-0.12, 0), Vector2(0.12, 0), Vector2(0, 0.28)], 0.08), _at(Vector3((k - 1.5) * 0.27, -0.54, 0.08)), WHITE])
	var at := Vector3(1.0, 0.95 + lift, 0)
	_part(_tank.hull, top, at).rotation.y = PI / 2
	var jaw := _part(_tank.hull, low, at)
	jaw.rotation.y = PI / 2
	jaw.set_meta("home", at.y)
	_moving.jaw = jaw


func _fuse(parent: Node3D, at: Vector3) -> void:
	_moving.spark = Shapes.put(parent, Shapes.star(8, 0.3, 0.13, 0.1), Shapes.paint(Color("ffe36a"), 0.04, 2.0), at, Vector3(-0.5, PI / 4, 0), false)


## The mat under a boss. Never red: red on the floor means danger.
func _mat(shape: Array, c: Color, turn := 0.0) -> void:
	var mark := _spot(_tank._floor, Vector3(0, 0.03, 0))
	mark.set_meta("turn", turn)
	Shapes.put(mark, Shapes.cutout(shape, 0.04), Shapes.paint(Style.colour("mark"), 0.0, 0.6), Vector3.ZERO, FLAT, false).scale = Vector3(1.06, 1.06, 1)
	Shapes.put(mark, Shapes.cutout(shape, 0.04), Shapes.paint(c, 0.0, 0.4), Vector3(0, 0.025, 0), FLAT, false)
	bits.append(mark)
	_moving.mark = mark


static func _at(pos: Vector3, turn := Vector3.ZERO, size := 1.0) -> Transform3D:
	return Transform3D(Basis.from_euler(turn) * Basis.from_scale(Vector3.ONE * size), pos)


func _spot(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	if parent == _tank.hats[0] or parent == _tank.hats[0].get_parent():
		bits.append(n)
	return n


## Glues `pieces` onto a new spot that goes away with the boss.
func _part(parent: Node3D, pieces: Array, at := Vector3.ZERO) -> Node3D:
	var n := _spot(parent, at)
	_glue(n, pieces, 0.05)
	bits.append(n)
	return n


func _glue(parent: Node3D, pieces: Array, line: float, shadow := true) -> void:
	Shapes.put(parent, Shapes.merge(pieces), Shapes.merged_paint(line), Vector3.ZERO, Vector3.ZERO, shadow)
