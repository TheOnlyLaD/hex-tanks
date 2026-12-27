class_name CameraRig
extends Camera3D
## The tilted camera above the arena. Frames the whole floor in any window shape, shakes on hits,
## and moves in on the last kill and its replay.

const TILT := 56.0  ## Degrees down from level.

var _home := Vector3.ZERO
var _shape := 0.0
var _shake := 0.0
var _focus := Vector3.ZERO
var _close := 0.0        # 0: whole arena, 1: right on the focus
var _want_close := 0.0
var _swing := 0.0
var _centre := Vector3(0, 0, 0.6)
var _held := false       # someone else places it, for the title
var _place := Transform3D.IDENTITY


func _ready() -> void:
	fov = 35.0
	near = 1.0
	far = 400.0
	make_current()


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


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
	var back := Vector3(0, sin(deg_to_rad(TILT)), cos(deg_to_rad(TILT)))
	var near_spot := _focus + (back * 24.0).rotated(Vector3.UP, _swing) - Vector3(0, 5.0 * absf(_swing), 0)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake
	if _held:
		transform = _place.translated(jolt)
		return
	position = _home.lerp(near_spot, _close) + jolt
	look_at(_centre.lerp(_focus + Vector3(0, 1.0, 0), _close) + jolt * 0.6, Vector3.UP)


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
	var t := tan(deg_to_rad(fov / 2.0))
	for x in [-33.0, 33.0]:
		for z in [-19.0, 19.0]:
			var p: Vector3 = view * Vector3(x, 0.0, z)
			if absf(p.x / -p.z) > t * _shape * 0.985 or p.y / -p.z > t * 0.83 or p.y / -p.z < -t * 0.92:
				return false
	return true


## Where the mouse points on the arena, in arena units.
func aim_point(mouse: Vector2) -> Vector2:
	var hit: Variant = Plane(Vector3.UP, 0.8).intersects_ray(project_ray_origin(mouse), project_ray_normal(mouse))
	if hit == null:
		return Vector2(Sim.W, Sim.H) / 2.0
	return Vector2(hit.x / Shapes.U + Sim.W / 2.0, hit.z / Shapes.U + Sim.H / 2.0)
