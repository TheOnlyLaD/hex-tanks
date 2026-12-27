class_name BossView
extends Node3D
## Warnings on the floor for what a boss is about to do. The attacks are in sim_boss.gd, the numbers in bosses.gd.
## Everything is worked out from the snapshot, so it is right in replays too.

## One colour for each attack, in the order of Bosses.LIST.
const COLOURS: Array[Color] = [Color("ffc21f"), Color("2f7dff"), Color("ff5a2a"), Color("6fcf4a"), Color("ff3f9a"), Color("b98aff"), Color("8a5bd6")]
const WAVES := 3             ## Rings running inward during a pull.

var _rim: MeshInstance3D     # how far the attack reaches, or where a leap comes down
var _rings: Array[MeshInstance3D] = []


## `q` is the boss as main.gd draws it, or empty if there is none in sight. `s` is the snapshot.
func pose(q: Dictionary, s: Dictionary, r: float, time: float) -> void:
	var wind: float = s.get("wind", 0.0)
	visible = wind > 0.0 and not q.is_empty()
	if not visible:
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
