class_name FloorShow
extends Node3D
## House rules that move the whole floor: Spin Cycle's slow swirl, and the warning before Noisy Neighbours makes the floor jump.

const KNOCKS := 0.5    ## seconds between the three knocks before a jump
const TEETH := 1.7     ## metres between the warning triangles around the edge

var _swirl: Array[Node3D] = []
var _teeth: MultiMeshInstance3D
var _spots: Array[Transform3D] = []
var _wave: MeshInstance3D
var _left := 0.0


func build(danger: Color, spin: bool, quake: bool) -> void:
	if spin:
		var chalk := Shapes.glass(Style.colour("mark"), Style.pick({"cardboard": 0.26, "night": 0.09}))
		chalk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for i in 4:
			var turn := Node3D.new()
			add_child(turn)
			_swirl.append(turn)
			for k in 3:
				var a := Shapes.put(turn, Shapes.cutout(_arrow(4.2 + i * 4.1, 0.34 + i * 0.07), 0.02), chalk, Vector3(0, 0.05, 0), Vector3(PI / 2, 0, 0), false)
				a.rotation = Vector3(-PI / 2, k * TAU / 3 + i * 0.7, 0)
	if quake:
		var half := ArenaStyle.HALF
		for side in 4:
			var along := half.x if side % 2 == 0 else half.y
			var out := half.y if side % 2 == 0 else half.x
			var n := int(along * 2.0 / TEETH)
			for k in n:
				var at := Vector3((k + 0.5) * along * 2.0 / n - along, 0.07, out)
				_spots.append(Transform3D(Basis(Vector3.UP, side * PI / 2) * Basis(Vector3.RIGHT, -PI / 2), Basis(Vector3.UP, side * PI / 2) * at))
		_teeth = MultiMeshInstance3D.new()
		_teeth.multimesh = MultiMesh.new()
		_teeth.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_teeth.multimesh.mesh = Shapes.cutout([Vector2(-TEETH * 0.42, 0), Vector2(TEETH * 0.42, 0), Vector2(0, 1.6)], 0.06)
		_teeth.multimesh.instance_count = _spots.size()
		_teeth.material_override = Shapes.paint(danger, 0.05, 1.5)
		_teeth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_teeth)
		var film := Shapes.glass(danger, 0.8, 1.5)
		film.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_wave = Shapes.put(self, Shapes.ring(0.95, 1.0), film, Vector3(0, 0.12, 0), Vector3.ZERO, false)


## An arc with a head, clockwise as seen from above.
func _arrow(r: float, wide: float) -> Array:
	var span := 1.1
	var out := []
	for i in 15:
		out.append(Vector2.from_angle(-i * span / 14) * (r + wide))
	var tip := Vector2.from_angle(-span)
	out.append(tip * (r + wide * 2.6))
	out.append(Vector2.from_angle(-span - wide * 4.5 / r) * r)
	out.append(tip * (r - wide * 1.6))
	for i in range(14, -1, -1):
		out.append(Vector2.from_angle(-i * span / 14) * (r - wide * i / 14.0))
	return out


## `told` is the time until the floor jumps, 0 when it won't.
func pose(told: float, dt: float, time: float) -> void:
	_left = maxf(0.0, _left - dt)  # runs on smoothly between network updates
	if absf(_left - told) > 0.15:
		_left = told
	var left := _left if told > 0.0 else 0.0
	for i in _swirl.size():
		_swirl[i].rotation.y = -time * (0.6 - i * 0.05)
	if not _teeth:
		return
	var warn := left > 0.0 and left < KNOCKS * 3.0
	_teeth.visible = warn
	_wave.visible = warn
	if not warn:
		return
	var knock := fmod(left, KNOCKS) / KNOCKS  # 1 at the knock, 0 just before the next
	var near := 1.0 - left / (KNOCKS * 3.0)
	var tall := (0.7 + 1.3 * near) * (0.75 + 0.6 * knock * knock)
	for i in _spots.size():
		_teeth.multimesh.set_instance_transform(i, _spots[i] * Transform3D(Basis.from_scale(Vector3(1, tall, 1)), Vector3.ZERO))
	_wave.scale = Vector3.ONE * lerpf(17.5, 1.0, knock)
