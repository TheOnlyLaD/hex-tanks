class_name Maps
## Every map, and how its pieces behave. Distances are in arena units, like sim.gd: 1280 x 720, a normal tank has radius 20.
##
## Nothing here is remembered between frames. Moving pieces are worked out from the game clock (Sim.t, in seconds), so every
## computer agrees about them without sending anything. Online play sends a position in LIST: add new maps at the end.
##
## A map is a Dictionary. Only "name" is required.
##   solids   what tanks and bolts hit, at most 16 ("broken" online is 16 bits). One of:
##              {box}                       a wall. A plain Rect2 means the same.
##              {box, soft}                 breaks after that many hits, in any round
##              {box, slide, every, phase}  slides `slide` to either side of its place and back, once in `every` seconds
##              {box, tunnel}               the solid back of a tunnel mouth. Never breaks.
##              {at, bumper}                a round bumper of that radius: throws tanks and speeds bolts up
##              {at, arm, thick, spin}      a bar turning around its middle, `arm` long each way, `spin` radians a second
##   gaps     holes in the floor. Hop over them. Tanks fall in, bolts fly across.
##   floor    patches: {box, kind, push}. "belt" carries tanks along at `push`, "glue" slows them, "slick" makes them slide.
##   tubes    pairs of tunnel mouths: {at, out}, ... Whatever goes into one comes out of its partner, heading `out`.
##   corner   where the first of four starting spots is. The others mirror it. Default (130, 130).
##   lesson   true: only for the practice round, never in a match.
##   trio     three spots for a three-player game, [] if the map doesn't suit three. Turned upside down half the time.
## Maps must stay fair when mirrored left to right and top to bottom, because starting spots are. tests/maps_test.gd checks.

const TRIO := [Vector2(640, 60), Vector2(290, 650), Vector2(990, 650)]
const MAX_SOLIDS := 16
const SOFT := 3            ## Hits a wall takes under Cheap Walls.
const TUBE := 26.0         ## Reach of a tunnel mouth.
const BUMP := 620.0        ## Speed a bumper gives a tank.

const LIST: Array[Dictionary] = [
	{"name": "The Cutting Mat", "solids": [Rect2(590, 120, 100, 140), Rect2(590, 460, 100, 140), Rect2(300, 310, 150, 100), Rect2(830, 310, 150, 100)]},
	{"name": "Conveyor Lanes",
		"solids": [Rect2(260, 220, 60, 280), Rect2(960, 220, 60, 280), Rect2(480, 140, 320, 50), Rect2(480, 530, 320, 50)],
		"floor": [{"box": Rect2(340, 210, 600, 70), "kind": "belt", "push": Vector2(130, 0)}, {"box": Rect2(340, 440, 600, 70), "kind": "belt", "push": Vector2(-130, 0)}]},
	{"name": "Crossroads", "solids": [Rect2(610, 0, 60, 190), Rect2(610, 530, 60, 190), Rect2(250, 330, 200, 60), Rect2(830, 330, 200, 60), Rect2(610, 330, 60, 60)],
		"trio": [Vector2(540, 60), Vector2(190, 650), Vector2(740, 650)]},
	{"name": "Bounce House",
		"solids": [Rect2(330, 190, 110, 110), Rect2(840, 190, 110, 110), Rect2(330, 420, 110, 110), Rect2(840, 420, 110, 110),
			{"at": Vector2(640, 360), "bumper": 46.0}, {"at": Vector2(640, 185), "bumper": 28.0}, {"at": Vector2(640, 535), "bumper": 28.0}]},
	{"name": "Paper Pinwheel",
		"solids": [{"box": Rect2(230, 250, 220, 50), "soft": 4}, {"box": Rect2(830, 420, 220, 50), "soft": 4}, {"box": Rect2(400, 470, 50, 170), "soft": 4}, {"box": Rect2(830, 80, 50, 170), "soft": 4}, Rect2(600, 280, 80, 160)]},
	{"name": "Storage Room", "solids": [Rect2(430, 110, 50, 200), Rect2(800, 410, 50, 200), Rect2(540, 335, 200, 50), Rect2(210, 400, 140, 50), Rect2(930, 270, 140, 50)]},
	{"name": "The Drawer",
		"solids": [Rect2(240, 200, 300, 46), Rect2(740, 200, 300, 46), Rect2(240, 474, 300, 46), Rect2(740, 474, 300, 46),
			{"box": Rect2(550, 330, 180, 60), "slide": Vector2(230, 0), "every": 9.0}],
		"trio": [Vector2(640, 60), Vector2(220, 600), Vector2(1060, 600)]},
	{"name": "Propeller",
		"solids": [Rect2(520, 130, 240, 44), Rect2(520, 546, 240, 44), Rect2(380, 210, 44, 110), Rect2(380, 400, 44, 110), Rect2(856, 210, 44, 110), Rect2(856, 400, 44, 110), Rect2(180, 338, 90, 44), Rect2(1010, 338, 90, 44),
			{"at": Vector2(640, 360), "arm": 105.0, "thick": 13.0, "spin": 1.3}]},
	{"name": "Mail Tubes",
		"solids": [Rect2(300, 180, 90, 90), Rect2(440, 310, 90, 90), Rect2(890, 450, 90, 90), Rect2(750, 320, 90, 90), Rect2(600, 90, 50, 170), Rect2(630, 460, 50, 170),
			{"box": Rect2(0, 330, 42, 60), "tunnel": true}, {"box": Rect2(1238, 330, 42, 60), "tunnel": true}],
		"tubes": [{"at": Vector2(62, 360), "out": Vector2.RIGHT}, {"at": Vector2(1218, 360), "out": Vector2.LEFT}],
		"trio": [Vector2(540, 60), Vector2(190, 650), Vector2(830, 650)]},
	{"name": "Two Bridges",
		"solids": [Rect2(300, 300, 80, 120), Rect2(900, 300, 80, 120), Rect2(420, 60, 50, 90), Rect2(420, 570, 50, 90), Rect2(810, 60, 50, 90), Rect2(810, 570, 50, 90)],
		"gaps": [Rect2(575, 0, 130, 120), Rect2(575, 230, 130, 260), Rect2(575, 600, 130, 120)], "trio": []},
	{"name": "The Record",
		"solids": [{"at": Vector2(640, 360), "bumper": 44.0}, {"at": Vector2(420, 360), "bumper": 26.0}, {"at": Vector2(860, 360), "bumper": 26.0}, Rect2(560, 175, 160, 40), Rect2(560, 505, 160, 40)],
		"gaps": [Rect2(0, 0, 1280, 60), Rect2(0, 660, 1280, 60), Rect2(0, 60, 110, 600), Rect2(1170, 60, 110, 600),
			Rect2(110, 60, 160, 60), Rect2(110, 120, 70, 90), Rect2(1010, 60, 160, 60), Rect2(1100, 120, 70, 90),
			Rect2(110, 600, 160, 60), Rect2(110, 510, 70, 90), Rect2(1010, 600, 160, 60), Rect2(1100, 510, 70, 90)],
		"corner": Vector2(280, 200), "trio": [Vector2(640, 118), Vector2(330, 560), Vector2(950, 560)]},
	{"name": "The Factory",
		"solids": [Rect2(470, 180, 340, 40), Rect2(470, 500, 340, 40), {"box": Rect2(480, 320, 80, 80), "soft": 4}, {"box": Rect2(720, 320, 80, 80), "soft": 4}, Rect2(200, 335, 50, 50), Rect2(1030, 335, 50, 50)],
		"floor": [{"box": Rect2(290, 0, 110, 720), "kind": "belt", "push": Vector2(0, -150)}, {"box": Rect2(880, 0, 110, 720), "kind": "belt", "push": Vector2(0, 150)}, {"box": Rect2(400, 235, 480, 60), "kind": "belt", "push": Vector2(110, 0)}, {"box": Rect2(400, 425, 480, 60), "kind": "belt", "push": Vector2(-110, 0)}],
		"trio": [Vector2(640, 60), Vector2(225, 650), Vector2(1055, 650)]},
	{"name": "Clockwork",
		"solids": [{"at": Vector2(640, 360), "arm": 215.0, "thick": 14.0, "spin": 0.8}, Rect2(290, 170, 90, 60), Rect2(900, 170, 90, 60), Rect2(290, 490, 90, 60), Rect2(900, 490, 90, 60)]},
	{"name": "Sliding Doors",
		"solids": [{"box": Rect2(375, 270, 50, 180), "slide": Vector2(0, 175), "every": 8.0}, {"box": Rect2(855, 270, 50, 180), "slide": Vector2(0, -175), "every": 8.0},
			{"box": Rect2(615, 285, 50, 150), "slide": Vector2(0, 120), "every": 5.5, "phase": 0.25}, Rect2(150, 335, 120, 50), Rect2(1010, 335, 120, 50)]},
	{"name": "Four Classrooms",
		"solids": [Rect2(615, 0, 50, 240), Rect2(615, 480, 50, 240), Rect2(0, 335, 400, 50), Rect2(880, 335, 400, 50), Rect2(330, 170, 70, 70), Rect2(880, 170, 70, 70), Rect2(330, 480, 70, 70), Rect2(880, 480, 70, 70),
			{"box": Rect2(576, 30, 39, 60), "tunnel": true}, {"box": Rect2(665, 630, 39, 60), "tunnel": true}, {"box": Rect2(665, 30, 39, 60), "tunnel": true}, {"box": Rect2(576, 630, 39, 60), "tunnel": true}],
		"tubes": [{"at": Vector2(556, 60), "out": Vector2.LEFT}, {"at": Vector2(724, 660), "out": Vector2.RIGHT}, {"at": Vector2(724, 60), "out": Vector2.RIGHT}, {"at": Vector2(556, 660), "out": Vector2.LEFT}], "trio": []},
	{"name": "Pinball",
		"solids": [{"at": Vector2(640, 190), "bumper": 36.0}, {"at": Vector2(640, 530), "bumper": 36.0}, {"at": Vector2(450, 360), "bumper": 36.0}, {"at": Vector2(830, 360), "bumper": 36.0},
			{"at": Vector2(290, 230), "bumper": 24.0}, {"at": Vector2(990, 230), "bumper": 24.0}, {"at": Vector2(290, 490), "bumper": 24.0}, {"at": Vector2(990, 490), "bumper": 24.0}],
		"floor": [{"box": Rect2(530, 270, 220, 180), "kind": "slick"}]},
	{"name": "Paper Town",
		"solids": [{"box": Rect2(270, 160, 110, 80), "soft": 2}, {"box": Rect2(480, 160, 110, 80), "soft": 2}, {"box": Rect2(690, 160, 110, 80), "soft": 2}, {"box": Rect2(900, 160, 110, 80), "soft": 2},
			{"box": Rect2(270, 320, 110, 80), "soft": 2}, {"box": Rect2(480, 320, 110, 80), "soft": 2}, {"box": Rect2(690, 320, 110, 80), "soft": 2}, {"box": Rect2(900, 320, 110, 80), "soft": 2},
			{"box": Rect2(270, 480, 110, 80), "soft": 2}, {"box": Rect2(480, 480, 110, 80), "soft": 2}, {"box": Rect2(690, 480, 110, 80), "soft": 2}, {"box": Rect2(900, 480, 110, 80), "soft": 2}]},
	{"name": "Twin Ponds",
		"solids": [Rect2(270, 120, 60, 130), Rect2(950, 120, 60, 130), Rect2(270, 470, 60, 130), Rect2(950, 470, 60, 130), Rect2(560, 130, 160, 44), Rect2(560, 546, 160, 44)],
		"gaps": [Rect2(420, 260, 160, 200), Rect2(700, 260, 160, 200)],
		"floor": [{"box": Rect2(150, 300, 180, 120), "kind": "glue"}, {"box": Rect2(950, 300, 180, 120), "kind": "glue"}],
		"trio": [Vector2(640, 60), Vector2(250, 650), Vector2(1030, 650)]},
	{"name": "Practice Room", "lesson": true, "solids": [Rect2(260, 220, 60, 280), Rect2(960, 220, 60, 280), Rect2(480, 140, 320, 50), Rect2(480, 530, 320, 50)]},
]


class Solid:
	var i := 0                 # position in the map's list, and its bit in `broken`
	var rect := Rect2()        # for boxes
	var is_round := false      # a line from `a` to `b`, `r` thick, instead of a box
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var r := 0.0
	var bumper := false
	var tunnel := false
	var moves := false
	var soft := 0
	var drift := Vector2.ZERO  # how fast a sliding box moves right now

	func middle() -> Vector2:
		return (a + b) / 2.0 if is_round else rect.get_center()

	## How far, and which way, a circle must move to stop touching this. Zero if it doesn't touch.
	func push(p: Vector2, size: float) -> Vector2:
		if is_round:
			var on := Geometry2D.get_closest_point_to_segment(p, a, b) if a != b else a
			var off := p - on
			var d := off.length()
			if d >= size + r:
				return Vector2.ZERO
			if d == 0.0:
				off = (b - a).orthogonal() if a != b else Vector2.RIGHT
			return off.normalized() * (size + r - d)
		var near := p.clamp(rect.position, rect.end)
		var gap := p - near
		var dist := gap.length()
		if dist >= size:
			return Vector2.ZERO
		if dist > 0.0:
			return gap / dist * (size - dist)
		# the centre is inside the box: leave by the nearest side
		var out := Vector2(rect.position.x - p.x - size, 0)
		for way: Vector2 in [Vector2(rect.end.x - p.x + size, 0), Vector2(0, rect.position.y - p.y - size), Vector2(0, rect.end.y - p.y + size)]:
			if way.length_squared() < out.length_squared():
				out = way
		return out

	func touches(p: Vector2, size: float) -> bool:
		if is_round:
			var on := Geometry2D.get_closest_point_to_segment(p, a, b) if a != b else a
			return p.distance_squared_to(on) < (size + r) * (size + r)
		return p.distance_squared_to(p.clamp(rect.position, rect.end)) < size * size


static var _still := {}   # map -> its solids. Those that move are None here and made fresh each time.


static func spec(map: int, i: int) -> Dictionary:
	var e: Variant = LIST[map].solids[i]
	return e if e is Dictionary else {"box": e}


static func _make(map: int, i: int, now: float) -> Solid:
	var e := spec(map, i)
	var s := Solid.new()
	s.i = i
	s.soft = e.get("soft", 0)
	s.tunnel = e.has("tunnel")
	if e.has("box"):
		s.rect = e.box
		if e.has("slide"):
			var turn: float = (now / float(e.every) + float(e.get("phase", 0.0))) * TAU
			s.moves = true
			s.rect.position += e.slide * sin(turn)
			s.drift = e.slide * cos(turn) * TAU / float(e.every)
	else:
		s.is_round = true
		s.a = e.at
		s.b = e.at
		s.r = e.get("bumper", e.get("thick", 0.0))
		s.bumper = e.has("bumper")
		if e.has("arm"):
			var way := Vector2.from_angle(fposmod(now * float(e.spin), TAU)) * float(e.arm)
			s.moves = true
			s.a = e.at - way
			s.b = e.at + way
	return s


## Everything solid at `now` seconds, without what is broken.
static func solids(map: int, broken: int, now: float) -> Array[Solid]:
	if not _still.has(map):
		var all: Array[Solid] = []
		for i in LIST[map].solids.size():
			all.append(_make(map, i, 0.0))
		_still[map] = all
	var out: Array[Solid] = []
	for s: Solid in _still[map]:
		if not (broken >> s.i & 1):
			out.append(_make(map, s.i, now) if s.moves else s)
	return out


static func gaps(map: int) -> Array:
	return LIST[map].get("gaps", [])


static func patches(map: int) -> Array:
	return LIST[map].get("floor", [])


static func tubes(map: int) -> Array:
	return LIST[map].get("tubes", [])


## Is this spot over a gap? A positive `margin` also counts spots that close to one.
static func over_gap(map: int, p: Vector2, margin := 0.0) -> bool:
	for g: Rect2 in LIST[map].get("gaps", []):
		if g.grow(margin).has_point(p):
			return true
	return false


## The patch of floor under a spot, or an empty Dictionary.
static func patch_at(map: int, p: Vector2) -> Dictionary:
	for f: Dictionary in LIST[map].get("floor", []):
		if f.box.has_point(p):
			return f
	return {}


## The tunnel mouth something at `p` comes out of, or an empty Dictionary if it isn't going into one.
static func way_out(map: int, p: Vector2) -> Dictionary:
	var all: Array = LIST[map].get("tubes", [])
	for i in all.size():
		if p.distance_squared_to(all[i].at) < TUBE * TUBE:
			return all[i ^ 1]
	return {}


## Starting spots: four mirrored corners, or the triangle for three players.
static func corners(map: int) -> Array[Vector2]:
	var c: Vector2 = LIST[map].get("corner", Vector2(130, 130))
	return [c, Vector2(Sim.W - c.x, Sim.H - c.y), Vector2(Sim.W - c.x, c.y), Vector2(c.x, Sim.H - c.y)]


static func trio(map: int) -> Array:
	return LIST[map].get("trio", TRIO)


## Where something everyone wants can lie: the middle, or two opposite spots that are only fair together. Pick one at random.
static func goals(map: int) -> Array:
	if not LIST[map].has("goal"):
		return [Vector2(Sim.W, Sim.H) / 2.0]
	return [LIST[map].goal, Vector2(Sim.W, Sim.H) - LIST[map].goal]


## The maps a game with this many tanks can use.
static func fitting(players: int) -> Array:
	return range(LIST.size()).filter(func(m): return not LIST[m].has("lesson") and (players != 3 or not trio(m).is_empty()))
