class_name BossView
extends Node3D
## Warnings on the floor for what a boss is about to do. The attacks are in sim_boss.gd, the numbers in bosses.gd.
## Everything is worked out from the snapshot, so it is right in replays too.

## One colour for each attack, in the order of Bosses.LIST.
const COLOURS: Array[Color] = [Color("ffc21f"), Color("2f7dff"), Color("ff5a2a"), Color("6fcf4a"), Color("ff3f9a"), Color("b98aff"), Color("8a5bd6")]
const WAVES := 3             ## Rings running inward during a pull.

const KRAFT := Color("d9a566")
const SNOW := 26             ## Bolts this big are giant snowballs, see _roll_snow() in sim_boss.gd.
const FLING := 0.4           ## Seconds a crate flies back at the boss.

var _mark: MeshInstance3D    # a parcel or a crate on its way, see sim_hunt.gd
var _closing: MeshInstance3D
var _crate: Node3D
var _spot := Vector2.ZERO
var _marked := 0             # what the mark was for in the last frame
var _fling_t := 0.0
var _fling_from := Vector3.ZERO
var _snow: Array[Node3D] = []
var _rim: MeshInstance3D     # how far the attack reaches, or where a leap comes down
var _rings: Array[MeshInstance3D] = []


## The mark of a parcel or a crate. `h` is "hunt" in the snapshot and `on` where the hunter it follows is drawn, so that it never
## trails behind a guest's own tank. `giant` is where the boss is.
func pose_hunt(h: Array, on: Vector2, giant: Vector2, dt: float, time: float) -> void:
	_fling_t -= dt
	if h and h[0] == Sim.Team.GANG:  # the gnomes are easy enough to see
		h = []
	if h.is_empty() and _fling_t <= 0.0:
		_marked = 0
		if _mark:
			_mark.hide(); _closing.hide(); _crate.hide()
		return
	if not _mark:
		_mark = Shapes.put(self, Shapes.ring(0.9, 1.0), null, Vector3.ZERO, Vector3.ZERO, false)
		_closing = Shapes.put(self, Shapes.ring(0.88, 1.0), null, Vector3.ZERO, Vector3.ZERO, false)
		_crate = _build_crate()
	_mark.visible = not h.is_empty()
	_closing.visible = _mark.visible
	_crate.visible = _fling_t > 0.0 or h and h[0] == Sim.Team.CRATE
	if h.is_empty():  # on its way back to the sender
		var k := 1.0 - _fling_t / FLING
		_crate.position = _fling_from.lerp(Shapes.at(giant.x, giant.y, 1.5), k) + Vector3.UP * sin(k * PI) * 5.0
		_crate.rotation = Vector3(k * 7.0, k * 5.0, 0)
		return
	var to := Vector2(h[4], h[5]) if h[2] else on
	_spot = to if _marked != h[0] or not h[2] else _spot.lerp(to, minf(1.0, dt * 14.0))
	_marked = h[0]
	var crate: bool = h[0] == Sim.Team.CRATE
	var reach: float = Modes.HUNT.crate_r if crate else Modes.HUNT.parcel_r
	var colour := (Color("6fcf4a") if h[3] >= 2 else Color("ffc21f")) if crate else Color("ff3f5f")
	var paint := Shapes.paint(colour, 0.0, 1.0)
	_lay(_mark, paint, _spot, reach * (1.0 + 0.03 * sin(time * 9.0)), 0.07)
	_lay(_closing, paint, _spot, reach * h[6] if crate else reach * (1.0 + 1.6 * h[6]), 0.08)
	if crate:
		_crate.position = Shapes.at(_spot.x, _spot.y, 1.5 + 22.0 * h[6] * h[6])
		_crate.rotation = Vector3(0, time * 0.7, 0.12 * sin(time * 5.0))


## Giant snowballs, on top of the bolts they are, so that points in their owner's colour stick out. Each is [id, x, y, colour, radius].
func pose_snow(list: Array, dt: float) -> void:
	while _snow.size() < list.size():
		_snow.append(_build_snow())
	for i in _snow.size():
		var ball := _snow[i]
		ball.visible = i < list.size()
		if not ball.visible:
			continue
		var r: float = list[i][4] * Shapes.U
		var to := Shapes.at(list[i][1], list[i][2], r)
		var step := to - ball.position
		if dt > 0.0 and step.length() > 0.001 and step.length() < 3.0:
			ball.basis = Basis(Vector3(step.z, 0, -step.x).normalized(), Vector2(step.x, step.z).length() / r) * ball.basis.orthonormalized()
		ball.basis = ball.basis.orthonormalized().scaled(Vector3.ONE * r)
		ball.position = to


func _build_snow() -> Node3D:
	var out := Node3D.new()
	add_child(out)
	Shapes.put(out, Shapes.ball(1.0), Shapes.paint(Color("f4fbff"), 0.05))
	var shade := Shapes.paint(Color("b9dcf5"), 0.05)
	for at in [Vector3(1, 0.4, 0.2), Vector3(-0.7, 0.8, 0.5), Vector3(0.1, -0.6, 1), Vector3(-0.3, 0.5, -1), Vector3(-1, -0.5, -0.1), Vector3(0.4, -1, -0.5), Vector3(0.3, 1, 0.1)]:
		Shapes.put(out, Shapes.ball(0.3), shade, at.normalized() * 0.78)
	return out


func mark_at() -> Vector3:
	return Shapes.at(_spot.x, _spot.y, 0.0)


## Two hunters caught it: it flies from here to the boss.
func fling(at: Vector2) -> void:
	_fling_t = FLING
	_fling_from = Shapes.at(at.x, at.y, 1.5)


func _build_crate() -> Node3D:
	var out := Node3D.new()
	add_child(out)
	Shapes.put(out, Shapes.box(Vector3(3.0, 3.0, 3.0), 0.1), Shapes.card(KRAFT, 0.07, 0.0, true))
	var wood := Shapes.paint(Color("9a6538"), 0.04)
	for x in [-1.42, 1.42]:
		for y in [-1.42, 1.42]:
			Shapes.put(out, Shapes.box(Vector3(0.36, 0.36, 3.2), 0.05), wood, Vector3(x, y, 0))
			Shapes.put(out, Shapes.box(Vector3(3.2, 0.36, 0.36), 0.05), wood, Vector3(0, y, x))
	return out


## `q` is the boss as main.gd draws it, or empty if there is none in sight. `s` is the snapshot.
func pose(q: Dictionary, s: Dictionary, r: float, time: float) -> void:
	var wind: float = s.get("wind", 0.0)
	visible = true
	var on := wind > 0.0 and not q.is_empty()
	if _rim and not on:
		_rim.hide()
		for ring in _rings:
			ring.hide()
	if not on:
		return
	if not _rim:
		_rim = Shapes.put(self, Shapes.ring(0.94, 1.0), null, Vector3.ZERO, Vector3.ZERO, false)
		for i in WAVES:
			_rings.append(Shapes.put(self, Shapes.ring(0.91, 1.0), null, Vector3.ZERO, Vector3.ZERO, false))
	var trick: int = clampi(s.get("wind_kind", 0), 0, COLOURS.size() - 1)
	var paint := Shapes.paint(COLOURS[trick], 0.0, 1.0)
	var at := Vector2(q.x, q.y)
	var id: String = Bosses.LIST[trick].id
	var reach := 0.0
	var where := at
	if id == "vacuum":
		reach = Bosses.BLAST
	elif id == "bounce":
		reach = Bosses.THUD
		if q.air > 0.0:
			where += Vector2(q.vx, q.vy) / 0.4 * q.air * Sim.HOP_TIME
	_rim.visible = reach > 0.0
	_lay(_rim, paint, where, reach * (1.0 if wind >= 1.0 else ease(wind, 0.3)), 0.05)
	var pulls: bool = id == "vacuum" and wind >= 1.0
	for i in WAVES:
		var ring := _rings[i]
		var k := fposmod(time * 1.1 + float(i) / WAVES, 1.0) if pulls else wind
		ring.visible = pulls or i == 0 and wind < 1.0
		_lay(ring, paint, at, lerpf(Bosses.PULL * 0.8, r, k) if pulls else lerpf(r * 5.0, r * 2.0, k), 0.06)


func _lay(ring: MeshInstance3D, paint: Material, at: Vector2, reach: float, height: float) -> void:
	ring.material_override = paint
	ring.position = Shapes.at(at.x, at.y, height)
	var size := maxf(0.01, reach * Shapes.U)
	ring.scale = Vector3(size, minf(size, 1.0), size)
