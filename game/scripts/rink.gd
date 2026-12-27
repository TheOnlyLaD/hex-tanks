class_name Rink
## The floor an Ice Cream Truck has turned to ice: one bit for every square of 20 by 20. The truck pulls a cone along behind it
## like a trailer, and whatever that drives over stays ice for the rest of the round. The host has the real one. Everyone else
## draws theirs behind the truck they see, and is sent the host's a few rows at a time (see Codec), so nothing goes missing for long.

const CELL := 20.0
const WIDE := 64
const TALL := 36
const BYTES := WIDE * TALL / 8
const REACH := 42.0          ## How far behind the middle of the truck the floor freezes. So on bare floor it is never on its own ice.
const BROAD := 34.0          ## Half the width of the trail.
const SPLAT := 62.0          ## Where the truck lands after a hop, it drops a whole scoop of this radius.
enum { BARE, SLIPS, SKATES }  ## What the floor is to a tank, in Tank.ground.

var bits := PackedByteArray()  # empty while there is no ice at all
var tail := Vector2.INF


func clear() -> void:
	bits = PackedByteArray()
	tail = Vector2.INF


func has(at: Vector2) -> bool:
	if bits.is_empty() or at.x < 0.0 or at.y < 0.0:
		return false
	var x := int(at.x / CELL)
	var y := int(at.y / CELL)
	return x < WIDE and y < TALL and bits[(y * WIDE + x) >> 3] >> (x & 7) & 1


func _to_string() -> String:  # tests/clean_test.gd compares these
	return str(tail, bits)


## The truck is at `at`, on the ground.
func follow(at: Vector2, map_no: int) -> void:
	if tail.distance_squared_to(at) > 130.0 * 130.0:  # it hopped, or went round the edge. Also true for INF
		tail = at
	elif tail.distance_squared_to(at) > REACH * REACH:
		tail = at + (tail - at).limit_length(REACH)
		paint(tail, map_no, BROAD)


## A round patch of ice.
func paint(at: Vector2, map_no: int, broad: float) -> void:
	if bits.is_empty():
		bits.resize(BYTES)
	for y in range(maxi(0, int((at.y - broad) / CELL)), mini(TALL, int((at.y + broad) / CELL) + 1)):
		for x in range(maxi(0, int((at.x - broad) / CELL)), mini(WIDE, int((at.x + broad) / CELL) + 1)):
			var i := (y * WIDE + x) >> 3
			var mid := Vector2(x + 0.5, y + 0.5) * CELL
			if not bits[i] >> (x & 7) & 1 and mid.distance_squared_to(at) < broad * broad and not Maps.over_gap(map_no, mid):
				bits[i] |= 1 << (x & 7)


## Adds ice from a snapshot: `more` starts at row `row`.
func add(row: int, more: PackedByteArray) -> void:
	if more.is_empty() or row * WIDE / 8 + more.size() > BYTES:
		return
	if bits.is_empty():
		bits.resize(BYTES)
	for i in more.size():
		bits[row * WIDE / 8 + i] |= more[i]
