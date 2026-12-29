class_name StarterShow
extends ClassShow
## The bolder starters, see Cards.BOLDER: what each does better than the ordinary card can be felt. It goes by events that are sent
## anyway, and only for tanks that began the match with one. In a crowd other players' moves shrink like those of the classes.

const TOGETHER := 0.09       ## Bolts of one handful that land on the same tank within so many seconds are one blow,
const BLOW := 3              ## if there are at least so many of them.
const HOME_AFTER := 0.22     ## A boomerang that hits the same tank again this much later was on its way home,
const HOME_BEFORE := 2.2     ## but not after this long.
const CHAIN := 0.5           ## Potions that go off within so many seconds of each other are a chain.
const GOLD := Color("ffe36a")
const PINK := Color("ff8fb8")

var of := {}                 # colour slot -> id of the starter, set by main.gd
var say := Callable()        # place, words, whose: for a few words over a spot
var _t := 0.0
var _blows := {}             # who, whom -> [when it began, bolts so far]
var _flew := {}              # who, whom -> when a boomerang last hit
var _chain := {}             # who -> [when the last potion went off, how many in a row]
var _next: Array = []        # [seconds until, what to do]


func clear() -> void:
	super()
	_blows.clear()
	_flew.clear()
	_chain.clear()
	_next.clear()


func pose(dt: float) -> void:
	super(dt)
	_t += dt
	for n in _next.duplicate():
		n[0] -= dt
		if n[0] <= 0.0:
			_next.erase(n)
			n[1].call()


func happen(e: Array, tanks: Dictionary, me: int) -> void:
	var slot: int = e[4]
	if e[1] == Sim.Ev.BOOM:
		slot = e[6] - 1
	var kind: String = of.get(slot, "")
	if kind == "":
		return
	var at := Shapes.at(e[2], e[3], SpellsView.BOLT_HEIGHT)
	var low := Vector3(at.x, 0.3, at.z)
	var view: TankView = tanks.get(slot)
	var mine := slot == me
	var c: Color = Shapes.COLOURS[mini(slot, 4)]
	match e[1]:
		Sim.Ev.CAST:
			if kind == "shotgun" and e[5] == 0:  # a double casts too, and nothing here may tell which of the two is real
				var k := _room(0.5, mine)
				if k > 0.0:
					spells.sparks(at, roundi(9 * k), GOLD, 16.0, 0.4, 0.28)
					spells.puffs(at, roundi(3 * k), 0.6, 6.0, 0.28)
				if view and _flat_far(view.position, at) < 5.0:
					_feel(0.12, mine, _flat(at - view.position) * -0.3)
		Sim.Ev.HIT:
			if e[5] != Hit.BOLT or not tanks.has(e[6]) or _flat_far(tanks[e[6]].position, at) > 5.0:  # some don't say who was hit
				return
			if kind == "shotgun":
				_blow(at, slot, e[6], tanks, me)
			elif kind == "boomer":
				_boomerang(at, slot, e[6], tanks, me)
		Sim.Ev.CLANG:
			if kind == "pan" and e[5] == 1:
				_bonk(at, view, tanks, mine, me)
		Sim.Ev.POP:
			if kind == "popper":
				_bounce(view, 1.0)
				var k := _room(0.7, mine)
				if k > 0.0:
					spells._pop(at + Vector3(0, -0.8, -0.5), spells._glare(2.8 * k), c.lightened(0.3), 0.16, 6, 0.35)
					for i in 6:  # one streamer for each bolt
						spells._spray(low, Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.0), 2, [c, GOLD, PINK][i % 3], 15.0, 0.5, 0.5)
				_feel(0.14, mine, Vector3.DOWN * 0.3)
		Sim.Ev.BOOM:
			if kind == "mines":
				_link(at, slot, e[4] * Shapes.U, mine)
		Sim.Ev.HUG:
			if kind == "hug":
				_hug(at, view, (e[5] + 26.0) * Shapes.U, tanks, slot, me)


## Most of a handful lands at once, and whoever stood there flies off.
func _blow(at: Vector3, slot: int, whom: int, tanks: Dictionary, me: int) -> void:
	var key := Vector2i(slot, whom)
	var b: Array = _blows.get(key, [-9.0, 0])
	if _t - b[0] > TOGETHER:
		b = [_t, 0]
	b[1] += 1
	_blows[key] = b
	if b[1] != BLOW:
		return
	var way := _way(at, slot, whom, tanks)
	var mine: bool = me in [slot, whom]
	var k := _room(1.5, mine)
	if k > 0.0:
		spells._pop(at + Vector3(0, -0.7, -0.7), spells._glare(3.4 * k), GOLD, 0.2, 11, 0.35)
		spells.sweep(at, way, 4.2 * k, Shapes.COLOURS[mini(slot, 4)])
		spells._spray(at, way, roundi(10 * k), GOLD, 20.0, 0.45, 0.5)
		_slides.append({"view": tanks[whom], "t": SLIDE})
	tanks[whom].rock(way, 1.0)
	_feel(0.45, mine, way * 0.7)


func _boomerang(at: Vector3, slot: int, whom: int, tanks: Dictionary, me: int) -> void:
	var key := Vector2i(slot, whom)
	var gap: float = _t - _flew.get(key, -9.0)
	if gap < HOME_AFTER:
		return
	var home := gap < HOME_BEFORE
	_flew[key] = -9.0 if home else _t
	var way := spells.way_of(at)
	var mine: bool = me in [slot, whom]
	var k := _room(1.0 if home else 0.5, mine)
	if k > 0.0:
		spells.sweep(at, way, (3.6 if home else 2.6) * k, Shapes.COLOURS[mini(slot, 4)])
		if home:
			spells._pop(at + Vector3(0, -0.7, -0.6), spells._glare(2.8 * k), GOLD, 0.18, 7, 0.3)
			spells._spray(at, way, roundi(8 * k), GOLD, 15.0, 0.4, 0.5)
	if home:
		tanks[whom].rock(way, 0.8)
		_feel(0.28, mine, way * 0.4)


## A frying pan on the head: it rings, and there are stars.
func _bonk(at: Vector3, view: TankView, tanks: Dictionary, mine: bool, me: int) -> void:
	var hit: TankView = null
	var near := 4.0
	var whom := -1
	for c in tanks:
		var far: float = _flat_far(tanks[c].position, at)
		if tanks[c] != view and tanks[c].visible and far < near:
			near = far
			hit = tanks[c]
			whom = c
	var way := _flat(at - view.position) if view else Vector3.ZERO
	mine = mine or whom == me
	var k := _room(1.2, mine)
	if k > 0.0:
		spells._pop(at + Vector3(0, -0.6, -0.6), spells._glare(2.9 * k), Color("fffdf6"), 0.18, 10, 0.4)
		spells._show(Shapes.ring(0.88, 1.0), at + Vector3(0, 0.6, 0), Color("c9d2d8"), 0.8, 3.0 * k, 0.28, 0.9, 1.4)
		spells._shards(at + Vector3(0, 0.8, 0), way * 0.5, roundi(5 * k), [[Shapes.star(5, 0.42, 0.19, 0.1), GOLD]], 9.0, 0.7)
	if hit:
		hit.rock(way, 1.0)
		_bounce(hit, 0.8)
		_slides.append({"view": hit, "t": SLIDE * 0.6})
	_feel(0.4, mine, way * 0.5)


## Potions set each other off, and each is a little heavier than the one before.
func _link(at: Vector3, slot: int, r: float, mine: bool) -> void:
	var was: Array = _chain.get(slot, [-9.0, 0])
	var n: int = was[1] + 1 if _t - was[0] < CHAIN else 1
	_chain[slot] = [_t, n]
	if n < 2:
		return
	var k := _room(0.8, mine) * minf(1.3, 0.8 + n * 0.12)
	var hue: Color = Style.colour("potion")
	if k > 0.0:
		spells._spikes(at, 7, r * 0.45, 2.4 * k, [hue, GOLD], 0.5, 0.35)
		spells.sparks(at, roundi(8 * k), hue, 19.0, 0.5, 0.8)
	_feel(minf(0.6, 0.15 + n * 0.1), mine)
	if n == 3 and say.is_valid():  # once a chain
		say.call(at, "Chain reaction!", slot)


## Everyone in reach is drawn in, and then squeezed.
func _hug(at: Vector3, view: TankView, reach: float, tanks: Dictionary, slot: int, me: int) -> void:
	var c: Color = Shapes.COLOURS[mini(slot, 4)]
	var caught := 0
	for s in tanks:
		var t: TankView = tanks[s]
		if s == slot or not t.visible or _flat_far(t.position, at) > reach:
			continue
		caught += 1
		spells.stream(t.position + Vector3(0, 0.6, 0), at, PINK)
		var way := _flat(at - t.position)
		t.rock(way, 0.9)
		_slides.append({"view": t, "t": SLIDE})
		if s == me:
			_feel(0.35, true, way * 0.6)
	if not caught:
		return
	var k := maxf(0.6, _room(1.2, slot == me))
	var tank := view.get_instance_id() if view else 0  # its player may be gone by then
	_next.append([0.2, func():
		_bounce(instance_from_id(tank) as TankView if tank else null, 1.0)
		spells._pop(at + Vector3(0, -0.8, -0.7), spells._glare(3.4 * k), PINK, 0.2, 8, 0.5)
		spells.ring(Vector3(at.x, 0.3, at.z), 3.0 * k, c, 0.3)
		spells.sparks(at, roundi(12 * k), PINK, 11.0, 0.5, 0.7)
		_feel(0.3, slot == me, Vector3.DOWN * 0.4)])


func _way(at: Vector3, slot: int, whom: int, tanks: Dictionary) -> Vector3:
	var way := spells.way_of(at)
	return way if way != Vector3.ZERO or not tanks.has(slot) else _flat(tanks[whom].position - tanks[slot].position)


func _flat_far(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
