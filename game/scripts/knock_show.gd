class_name KnockShow
extends ClassShow
## How a tank goes, by what finished it off: flat under a train, down a gap, in a cloud of ice, with a bow. The causes and their
## words are in why.gd. Nine looks share the pieces of spells_view.gd, and none is bigger than the usual one, so a crowded fight
## stays as readable. finish() adds the last word of a round.

const LATE := 700.0          ## Milliseconds after which a knockout is no longer the reason a round ended.
const GOLD := Color("ffd23f")
const PAPER := Color("fffdf6")
const PARTY: Array[String] = ["ff5a2c", "38a9e0", "ee5f96", "f8cf3a", "7bdc4a"]

var _whys := {}              # colour slot -> what finished it, from the event just before
var _told := {}              # colour slot -> the number of that event
var _gaps := {}              # colour slot -> where it fell in, because it climbs out before it is hurt
var _next: Array = []        # [seconds until, what to do]


func clear() -> void:
	super()
	_next.clear()


func pose(dt: float) -> void:
	super(dt)
	for n in _next.duplicate():
		n[0] -= dt
		if n[0] <= 0.0:
			_next.erase(n)
			n[1].call()


## What finished this tank off, see why.gd.
func why(slot: int) -> int:
	return _whys.get(slot, Why.BOLT)


func happen(e: Array, tanks: Dictionary, me: int) -> void:
	var slot: int = e[4]
	match e[1]:
		Sim.Ev.WHY:
			_whys[slot] = e[5] + Why.FEW * e[6]
			_told[slot] = e[0]
		Sim.Ev.FALL:
			_gaps[slot] = Shapes.at(e[2], e[3], SpellsView.BOLT_HEIGHT)
		Sim.Ev.DIE:
			if _told.get(slot, -9) != e[0] - 1:  # the cause was lost on the way: say less, not something wrong
				_whys.erase(slot)
			var at := Shapes.at(e[2], e[3], SpellsView.BOLT_HEIGHT)
			var by: TankView = tanks.get(e[5])
			var way := spells.way_of(at)
			if Why.cause(why(slot)) == Why.SHIELD:
				way = spells.shield_way(at)
			elif way == Vector3.ZERO or Why.look(why(slot)) != Why.Look.PING:
				way = _flat(at - by.position) if by and e[5] != slot else Vector3.ZERO
			_go(at, mini(slot, 4), way, _room(2.5, slot == me or e[5] == me))
			if slot == me or e[5] == me:
				camera.kick(way, 0.5)


## `k` is how big to draw it. A knockout is never left out.
func _go(at: Vector3, slot: int, way: Vector3, k: float) -> void:
	k = maxf(k, 0.6)
	var c: Color = Shapes.COLOURS[slot]
	var low := Vector3(at.x, 0.3, at.z)
	var behind := at + Vector3(0, -0.4, -0.4)
	var what := why(slot)
	match Why.look(what):
		Why.Look.PLAIN:
			spells.fizzle(at, slot)
			_fused(at, what, k)
			return
		Why.Look.PING:  # a bolt of yellow, and everything bounces
			spells._pop(behind, spells._glare(5.6 * k), GOLD, 0.2, 9, 0.25)
			spells._burst(at, 2.9 * k, [c, GOLD, Color.WHITE], 0.4)
			spells.zigzag(at, way, 5.2 * k, GOLD)
			spells._shards(at, way * 0.6, 6, [[Shapes.star(5, 0.5, 0.22, 0.1), GOLD]], 17.0, 1.1)
			spells._wreck(at, c, spells._paint_of(slot), 1.0, 0.75, way * 5.0)
			spells.ring(low, 4.6, GOLD, 0.4)
		Why.Look.FLAT:  # a pancake, with dust to both sides
			spells.pancake(at, c, way)
			spells._pop(behind, spells._glare(4.2 * k), PAPER, 0.18, 9, 0.45)
			spells.sweep(low, way, 5.0 * k, PAPER)
			spells._wreck(at, c, spells._paint_of(slot), 1.0, 0.6, way * 9.0, 0.7)
			spells.puffs(low, roundi(12 * k), 1.2, 17.0, 0.6)
			spells.ring(low, 5.6, Color("fff1c4"), 0.45)
		Why.Look.FALL:  # nothing but dust comes back up
			var hole: Vector3 = _gaps.get(slot, at) if Why.cause(what) == Why.GAP else at
			spells.puffs(Vector3(hole.x, 0.4, hole.z), 7, 1.1, 8.0, 0.6)
			spells.column(hole, SpellsView.SMOKE, 11.0)
			spells._wreck(hole + Vector3(0, 0.5, 0), c, spells._paint_of(slot), 0.9, 0.7, Vector3.ZERO, 0.5, true)
			spells.sparks(hole, 22, c, 13.0, 0.6, 0.9)
			spells.ring(Vector3(hole.x, 0.3, hole.z), 3.6, c, 0.5)
			if hole != at:  # it had just climbed out again
				spells.puffs(low, 5, 0.9, 7.0, 0.4)
		Why.Look.BURN:
			spells._spikes(at, 9, 1.1, 2.9 * k, [Color("ff5a2c"), Color("ffa62c"), Color("ffe36a")], 0.3, 0.55)
			spells._burst(at, 2.6 * k, [Color("ff5a2c"), Color("ffa62c"), Color("ffe36a")], 0.35)
			spells.column(at, Color("6b5a52"), 9.0)
			spells._wreck(at, c.lerp(Color("2b2320"), 0.7), 0, 0.9, 0.7)
			spells.sparks(at, 24, Color("ff8a2c"), 15.0, 0.45, 1.3)
			spells.flash(at, Color("ff7a2c"), 7.0, 18.0)
		Why.Look.BANG:  # everything goes up
			var wet: bool = Why.cause(what) in [Why.POTION, Why.POTATO, Why.KEG]
			var hot: Array = [Style.colour("potion"), GOLD, PAPER] if wet else Style.value("blast")
			spells._pop(behind, spells._glare(6.4 * k), hot[1], 0.22, 13, 0.3)
			spells._burst(at, 3.8 * k, hot, 0.42)
			spells._wreck(at, c, spells._paint_of(slot), 1.0, 1.0, Vector3.ZERO, 1.55)
			spells.sparks(at, 26, c, 23.0, 0.75, 1.2)
			spells.sparks(at, 12, hot[0], 19.0, 0.6, 1.0)
			spells.puffs(low, 9, 1.4, 14.0, 0.8)
			spells.ring(low, 6.2, hot[0], 0.5)
			spells.flash(at, hot[0], 9.0, 24.0)
		Why.Look.ICE:  # it shatters
			var ice := [Color("7fd0f5"), Color("eafaff"), Color("b5e6f8")]
			spells._spikes(at, 9, 1.2, 2.7 * k, ice, 0.45, 0.6)
			spells._burst(at, 2.8 * k, [ice[0], ice[2], PAPER], 0.35)
			spells._shards(at, Vector3.ZERO, 8, [[Shapes.box(Vector3(0.7, 0.9, 0.35), 0.05), ice[2]], [Shapes.box(Vector3(0.45, 0.5, 0.5), 0.05), c]], 15.0, 1.1)
			spells._wreck(at, c.lerp(ice[2], 0.4), 0, 0.9, 0.4)
			spells.sparks(at, 24, ice[1], 17.0, 0.6, 1.0)
			spells.ring(low, 5.4, ice[0], 0.5)
		Why.Look.GHOST:  # it goes up quietly
			spells._pop(behind, spells._glare(4.8 * k), GraveLooks.PALE, 0.28, 11, 0.35)
			spells.column(at, Color("dcf3f7"), 13.0)
			spells._wreck(at, c.lerp(GraveLooks.PALE, 0.35), 0, 0.9, 0.55, Vector3.ZERO, 0.8)
			spells.sparks(at, 20, GraveLooks.PALE, 12.0, 0.6, 1.2)
			spells.sparks(at, 12, c, 14.0, 0.6, 0.9)
			spells.ring(low, 4.8, GraveLooks.PALE, 0.6)
		Why.Look.STAGE:  # a class act
			var tones := _tones(Why.cause(what), c)
			spells._pop(behind, spells._glare(5.8 * k), tones[1], 0.24, 14, 0.4)
			spells._burst(at, 3.3 * k, tones, 0.42)
			spells._shards(at, way * 0.4, 6, [_prop(Why.cause(what), tones)], 15.0, 1.2)
			spells._wreck(at, c, spells._paint_of(slot), 1.0, 0.7, way * 3.0)
			for bit in PARTY:
				spells.sparks(at, 6, Color(bit), 19.0, 0.45, 1.3)
			spells.ring(low, 5.6, tones[0], 0.5)
	if Why.look(what) != Why.Look.FALL:  # the arena drops that hat in
		spells.lose_hat(at, slot)
		spells.sparks(at, 12, c, 18.0, 0.7, 1.0)
	spells.flash(at, c, 6.0, 20.0)
	_fused(at, what, k)


## A golden rim for a fusion.
func _fused(at: Vector3, what: int, k: float) -> void:
	if Why.fusion(what) < 0:
		return
	spells.ring(at + Vector3(0, -0.9, 0), 6.6 * k, GOLD, 0.55)
	spells._shards(at, Vector3.ZERO, 5, [[Shapes.star(4, 0.55, 0.16, 0.1), GOLD]], 14.0, 1.0)


func _tones(cause: int, c: Color) -> Array:
	match cause:
		Why.FLOWER: return [ShedLooks.LEAF, Color("ff9cc0"), ShedLooks.YOLK]
		Why.BASS, Why.WAVE: return [Color("ff4f9a"), Color("ffc94a"), Color("35c0ea")]
		Why.RABBIT: return [Color("c4202f"), PAPER, GOLD]
		Why.ZAP: return [Color("35c0ea"), Color("ffe14a"), PAPER]
		Why.ITCH: return [Color("a35bd0"), Color("d79bf0"), PAPER]
	return [c, GOLD, PAPER]


## What is thrown around with it.
func _prop(cause: int, tones: Array) -> Array:
	match cause:
		Why.FLOWER: return [Shapes.ball(0.36, 0.35, false), tones[1]]
		Why.RABBIT: return [Shapes.box(Vector3(0.55, 0.06, 0.8), 0.02), PAPER]
		Why.ZAP: return [Shapes.star(4, 0.6, 0.14, 0.1), tones[1]]
	return [Shapes.star(5, 0.5, 0.24, 0.1), tones[1]]


## The round is over because of this one: one more beat that fits, over within half a second, before the replay begins.
## `others` are the tanks still standing.
func finish(at: Vector3, slot: int, others: Array) -> void:
	_next.clear()
	slot = mini(slot, 4)
	var c: Color = Shapes.COLOURS[slot]
	var low := Vector3(at.x, 0.3, at.z)
	var what := why(slot)
	match Why.look(what):
		Why.Look.PING:
			for i in 3:
				var spot := at + Vector3([-2.6, 2.2, -0.6][i], 0.4 + i * 0.7, [0.6, -0.9, -2.4][i])
				_soon(0.1 + i * 0.11, func():
					spells._pop(spot, spells._glare(1.7), GOLD, 0.2, 8, 0.3)
					spells.sparks(spot, 6, GOLD, 9.0, 0.35, 0.4)
					camera.shake(0.12))
		Why.Look.FLAT:
			_soon(0.28, func():
				spells._show(Shapes.ring(0.965, 1.0), low, Color("fff1c4"), 2.5, 9.0, 0.5, 0.8, 1.4)  # thin, or it hides the floor
				spells.puffs(low, 10, 1.0, 20.0, 0.6)
				camera.shake(0.45)
				camera.kick(Vector3.DOWN, 0.5)
				for t in others:
					if is_instance_valid(t):
						t.land())
		Why.Look.FALL:
			var hole: Vector3 = _gaps.get(slot, at) if Why.cause(what) == Why.GAP else at
			_soon(0.35, func():
				spells.puffs(Vector3(hole.x, 0.5, hole.z), 5, 0.8, 5.0, 0.5)
				spells.sparks(hole, 8, SpellsView.SMOKE, 9.0, 0.5, 0.6)
				spells.lose_hat(hole + Vector3(0, -1.5, 0), slot)
				camera.shake(0.2))
		Why.Look.BURN:
			for i in 2:
				_soon(0.18 + i * 0.2, func():
					spells.sparks(low, 10, Color("ff8a2c"), 13.0, 0.4, 1.2)
					spells.column(at, Color("6b5a52"), 6.0))
		Why.Look.BANG:
			for i in 2:
				var off := Vector3.RIGHT.rotated(Vector3.UP, i * 2.6 + at.x) * 2.1
				_soon(0.18 + i * 0.16, func():
					spells.blast(at + off, 1.5, slot, false)
					camera.shake(0.35))
		Why.Look.ICE:
			_soon(0.18, func(): spells.fall(at, 7.0, 26, [Color("eafaff"), Color("b5e6f8")]))
		Why.Look.GHOST:
			for i in 2:
				_soon(0.14 + i * 0.2, func():
					spells.column(at + Vector3(i * 1.6 - 0.8, 0, 0), Color("dcf3f7"), 10.0)
					spells.sparks(at, 8, GraveLooks.PALE, 8.0, 0.4, 0.9))
		Why.Look.STAGE:
			_soon(0.2, func(): spells.fall(at, 8.0, 40, PARTY.map(func(p): return Color(p))))
	if Why.fusion(what) >= 0:
		_soon(0.26, func():
			spells.ring(low, 7.5, GOLD, 0.5)
			spells.sparks(at, 16, GOLD, 14.0, 0.45, 0.9))


## A round won by reaching the goal of the map, not by a knockout.
func prize(at: Vector3, winners: Array, colour: Color) -> void:
	_next.clear()
	spells.sparks(at, 26, GOLD, 18.0, 0.55, 1.0)
	spells.sparks(at, 16, colour, 16.0, 0.5, 1.0)
	spells._show(Shapes.ring(0.965, 1.0), Vector3(at.x, 0.3, at.z), GOLD, 2.0, 11.0, 0.6, 0.8, 1.4)
	camera.shake(0.35)
	_soon(0.2, func():
		for t in winners:
			if is_instance_valid(t):
				t.land()
				spells.fall(t.position, 5.0, 24, [colour, GOLD, PAPER]))


## The knockout that wins the match, on top of finish(): rays of gold where the tank stood, a wave across the whole floor, and
## confetti in `colours` over the winners. The danger is over, so this is the one time that nothing has to stay clear.
func champion(at: Vector3, winners: Array, colours: Array) -> void:
	var low := Vector3(at.x, 0.3, at.z)
	var bits := colours.map(func(c): return Color(c)) + [GOLD, PAPER, GOLD]
	spells._pop(at + Vector3(0, -0.6, -0.8), spells._glare(11.0), GOLD, 0.45, 15, 0.22)
	spells._pop(at + Vector3(0, -0.5, -0.6), spells._glare(7.5), PAPER, 0.3, 11, 0.3)
	spells.sparks(at, 46, bits[0], 27.0, 0.85, 1.4)
	spells.sparks(at, 30, GOLD, 24.0, 0.7, 1.5)
	spells.flash(at, GOLD, 12.0, 34.0)
	camera.shake(1.0)
	camera.kick(Vector3.DOWN, 0.9)
	for i in 3:
		_soon(0.1 + i * 0.16, func():
			spells._show(Shapes.ring(0.975 - i * 0.004, 1.0), low, bits[0] if i == 1 else GOLD, 2.0, 40.0 - i * 9.0, 0.95, 0.9, 1.5)
			camera.shake(0.3))
	_soon(0.3, func():
		for t in winners:
			if is_instance_valid(t):
				t.land()
				spells.ring(t.position + Vector3(0, 0.3, 0), 4.2, GOLD, 0.6)
				spells.fall(t.position, 7.0, 44, bits))
	for i in 4:  # paper cannons in the corners
		var from := Vector3(-30.0 if i % 2 else 30.0, 0.8, -15.0 if i < 2 else 15.0)
		_soon(0.22 + i * 0.09, func():
			spells._spray(from, (Vector3(at.x, 14.0, at.z) - from).normalized(), 26, bits[i % bits.size()], 34.0, 0.7, 1.8)
			spells.puffs(from, 4, 1.2, 9.0, 0.6))


func _soon(seconds: float, what: Callable) -> void:
	_next.append([seconds, what])


## The colour of the big word.
func tint(slot: int) -> Color:
	if Why.fusion(why(slot)) >= 0:
		return GOLD
	match Why.look(why(slot)):
		Why.Look.ICE: return Color("a9e4ff")
		Why.Look.GHOST: return Color("c9f4fa")
		Why.Look.BURN, Why.Look.BANG: return Color("ffa62c")
		Why.Look.STAGE: return Color("ff9cc0")
		Why.Look.FALL: return Color("ffe9c4")
	return GOLD
