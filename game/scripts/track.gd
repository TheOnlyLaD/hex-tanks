class_name Track
## The way a Little Train has come, so that its wagons follow round every corner. The host has the real one. Everyone else keeps
## one for the train they see, so only the number of wagons has to be sent.

const GAP := 5.0             ## Units between two points.
const JUMP := 90.0           ## Whoever is further away than this from one moment to the next was moved, and didn't drive there.
const FIRST := 25.0          ## How far the first wagon's middle is behind the back of the engine, and from there to the next.
const NEXT := 38.0
const LONG := 420.0          ## Enough for the longest train there is.

var points := PackedVector2Array()  # the newest last
var steps := PackedFloat32Array()   # how far each is from the one before, 0 after a jump: a tunnel is no way at all


## All wagons stand in line behind an engine that points along `h`.
func begin(at: Vector2, h: float) -> void:
	points = [at - Vector2.from_angle(h) * LONG, at]
	steps = [0.0, LONG]


func follow(at: Vector2, h: float) -> void:
	if points.is_empty():
		begin(at, h)
		return
	var far := points[-1].distance_to(at)
	if far < GAP:
		return
	points.append(at)
	steps.append(far if far < JUMP else 0.0)
	if points.size() > 240:
		var sum := 0.0
		for i in range(points.size() - 1, 0, -1):
			sum += steps[i]
			if sum > LONG:
				points = points.slice(i - 1)
				steps = steps.slice(i - 1)
				break


## Where `count` wagons are behind an engine of radius `r` at `at`, and which way each one points: x, y and the angle.
func wagons(count: int, at: Vector2, r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if points.is_empty():
		return out
	var want := r + FIRST
	var gone := 0.0
	var last := at
	for i in range(points.size() - 1, -1, -1):
		var to := points[i]
		var step := last.distance_to(to) if i == points.size() - 1 else steps[i + 1]
		while out.size() < count and gone + step >= want:
			var spot := last.lerp(to, (want - gone) / step)
			out.append(Vector3(spot.x, spot.y, to.angle_to_point(last)))
			want += NEXT
		if out.size() >= count:
			break
		gone += step
		last = to
	while out.size() < count and points.size() > 1:  # it hasn't come that far yet
		var way := points[1].direction_to(points[0])
		var spot := points[0] + way * (want - gone)
		out.append(Vector3(spot.x, spot.y, (-way).angle()))
		want += NEXT
	return out
