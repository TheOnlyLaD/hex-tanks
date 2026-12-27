class_name CameraRig
extends Camera3D
## The tilted camera above the arena. Frames the whole floor in any window shape, shakes on hits,
## and moves in on the last kill and its replay.

const TILT := 56.0  ## Degrees down from level.
const FOV := 35.0

static var strength := 1.0  ## 0 turns every shake and jolt off. Set by Options.

var _home := Vector3.ZERO
var _shape := 0.0
var _shake := 0.0
var _shake_t := 0.0
var _push := Vector3.ZERO   # a shove in one direction that springs back
var _push_vel := Vector3.ZERO
var _punch := 0.0           # degrees zoomed in for a moment
var _steady := Transform3D.IDENTITY  # where it would be without any shaking, for aiming
var _focus := Vector3.ZERO
var _close := 0.0        # 0: whole arena, 1: right on the focus
var _want_close := 0.0
var _swing := 0.0
var _centre := Vector3(0, 0, 0.6)
var _held := false       # someone else places it, for the title
var _place := Transform3D.IDENTITY


func _ready() -> void:
	fov = FOV
	near = 1.0
	far = 400.0
	make_current()


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount * strength)


## Knocks the view `amount` metres along `dir`. It springs back at once.
func kick(dir: Vector3, amount: float) -> void:
	_push_vel = (_push_vel + dir * amount * 40.0 * strength).limit_length(60.0)


## Jumps in by some degrees and eases back out.
func punch(degrees: float) -> void:
	_punch = maxf(_punch, degrees * strength)


func look_near(at: Vector3, close: float, swing := 0.0) -> void:
	_focus = at if _want_close == 0.0 else _focus.lerp(at, 0.15)
	_want_close = close
	_swing = swing


func look_wide(instantly := false) -> void:
	_want_close = 0.0
	_swing = 0.0
	if instantly:
		_close = 0.0


## Puts the camera somewhere else, until let_go(). It still shakes.
func hold(at: Transform3D) -> void:
	_held = true
	_place = at


func let_go() -> void:
	_held = false


func _process(dt: float) -> void:
	var size := get_viewport().get_visible_rect().size
	var shape := size.x / maxf(1.0, size.y)
	if absf(shape - _shape) > 0.001:
		_shape = shape
		_frame_arena()
	_close = lerpf(_close, _want_close, 1.0 - exp(-5.0 * dt))
	_shake *= exp(-8.0 * dt)
	_shake_t += dt
	_punch *= exp(-9.0 * dt)
	fov = FOV - _punch
	var left := minf(dt, 0.1)
	while left > 0.0:  # small steps, so the spring behaves the same at any frame rate
		var h := minf(left, 1.0 / 120.0)
		_push_vel += (_push * -900.0 - _push_vel * 34.0) * h
		_push += _push_vel * h
		left -= h
	var back := Vector3(0, sin(deg_to_rad(TILT)), cos(deg_to_rad(TILT)))
	var near_spot := _focus + (back * 24.0).rotated(Vector3.UP, _swing) - Vector3(0, 5.0 * absf(_swing), 0)
	var jolt := Vector3(sin(_shake_t * 97.0), sin(_shake_t * 113.0 + 1.0), sin(_shake_t * 89.0 + 2.0)) * _shake + _push
	if _held:
		transform = _place.translated(jolt)
		return
	var from := _home.lerp(near_spot, _close)
	var to := _centre.lerp(_focus + Vector3(0, 1.0, 0), _close)
	_steady = Transform3D(Basis.looking_at(to - from, Vector3.UP), from)
	position = from + jolt
	look_at(to + jolt * 0.6, Vector3.UP)


## Backs away until every corner of the floor fits, leaving room for the score strip at the top.
func _frame_arena() -> void:
	var back := Vector3(0, sin(deg_to_rad(TILT)), cos(deg_to_rad(TILT)))
	var low := 20.0
	var high := 260.0
	for i in 24:
		var d := (low + high) / 2.0
		if _fits(_centre + back * d):
			high = d
		else:
			low = d
	_home = _centre + back * high


func _fits(from: Vector3) -> bool:
	var view := Transform3D(Basis.looking_at(_centre - from, Vector3.UP), from).affine_inverse()
	var t := tan(deg_to_rad(FOV / 2.0))
	for x in [-33.0, 33.0]:
		for z in [-19.0, 19.0]:
			var p: Vector3 = view * Vector3(x, 0.0, z)
			if absf(p.x / -p.z) > t * _shape * 0.985 or p.y / -p.z > t * 0.83 or p.y / -p.z < -t * 0.92:
				return false
	return true


## Where the mouse points on the arena, in arena units. Shaking doesn't move it, so a hit never spoils your aim.
func aim_point(mouse: Vector2) -> Vector2:
	var size := get_viewport().get_visible_rect().size
	var across := (mouse / size * 2.0 - Vector2.ONE) * tan(deg_to_rad(FOV / 2.0)) * Vector2(size.x / size.y, -1.0)
	var hit: Variant = Plane(Vector3.UP, 0.8).intersects_ray(_steady.origin, (_steady.basis * Vector3(across.x, across.y, -1.0)).normalized())
	if hit == null:
		return Vector2(Sim.W, Sim.H) / 2.0
	return Vector2(hit.x / Shapes.U + Sim.W / 2.0, hit.z / Shapes.U + Sim.H / 2.0)
