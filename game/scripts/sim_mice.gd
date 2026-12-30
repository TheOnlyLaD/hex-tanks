class_name SimMice
extends SimGallery
## Mice: in an online match, whoever has fizzled drives on as a small wind-up mouse, races the other mice for cheese and tries not to
## be run over. A mouse stops no tank and no bolt, does nothing to them, and can't touch a map's goal. But one that has eaten enough
## is a tank again, once a round, with half its health. Being squashed costs a cheese, so those still fighting can do something about it.
##
## Each player's own game drives their mouse, see scripts/mouse_run.gd, and says here where it is and how often it was squashed. So
## it goes by what is on their screen, and a slow connection takes nothing from them. Here is decided who gets which cheese.
## There are mice wherever there is a peanut gallery, see gallery_open().

const MOUSE_R := 11.0          ## Radius. A tank has 20.
const FLAT := 1.0              ## Seconds it lies there after being squashed.
const NIBBLE := 26.0           ## How near the middle of a cheese it has to come.
const CHEESE_FAR := [110.0, 300.0]  ## How far from one of the mice a new cheese may lie.
const CHEESE_WAIT := 0.35      ## Seconds between two new ones.
const MOST_CHEESE := 5
const ENOUGH := 5              ## Cheeses that bring a tank back,
const HEALTH := 0.5            ## with this much of its health.
const DONE := 15               ## Instead of the number of cheeses: this one has been back already.
const SHARED := 0.3            ## So many seconds after a bite another mouse still gets the same cheese. News from a slow connection is late.

var mice := {}                 ## Colour slot -> {at, from, air, squashed (how often), flat (until this time)}
var cheeses: Array[Vector2] = []
var enough := ENOUGH         ## Only tests/balance/mice.gd tries other numbers.
var bites := {}                ## Colour slot -> cheeses eaten toward coming back, or DONE
var _bitten: Array[Dictionary] = []  # at, by, t
var _cheese_t := 0.0
var _dice := RandomNumberGenerator.new()  # its own, so that a mouse changes nothing about the fight's luck either


func _clear_mice() -> void:
	mice.clear()
	cheeses.clear()
	bites.clear()
	_bitten.clear()
	_cheese_t = 0.0


## What `p`'s game says about its mouse: where, whether it is in the air, how often it was squashed (0 to 31) and by which slot, 7 for
## anything else. `at` is INF without one.
func _hear_mouse(p: Tank, c: Dictionary) -> void:
	var at: Vector2 = c.get("mouse", Vector2.INF)
	if at == Vector2.INF or p.alive or p.bot or not gallery or ph != Ph.FIGHT or not gallery_open(mode, rules):
		mice.erase(p.c)
		return
	at = at.clamp(Vector2.ZERO, Vector2(W, H))
	var often: int = c.get("squashed", 0)
	var m: Dictionary = mice.get(p.c, {})
	if m.is_empty():
		m = {"at": at, "from": at, "air": false, "squashed": often, "flat": -9.0}
		mice[p.c] = m
	elif often != m.squashed:
		m.squashed = often
		m.flat = t + FLAT
		m.from = at
		if bites.get(p.c, 0) != DONE:
			bites[p.c] = maxi(0, bites.get(p.c, 0) - 1)
		_event(Ev.SQUISH, at, p.c, clampi(c.get("squasher", 7), 0, 7))
	m.at = at
	m.air = c.get("mouse_air", false)


func _tick_mice(dt: float) -> void:
	for p in tanks:
		if p.alive or p.bot:  # nobody drives the mouse of someone who has left or lost their connection
			mice.erase(p.c)
	for slot in mice.keys():
		if not tanks.any(func(p): return p.c == slot):
			mice.erase(slot)  # they left the game
	if mice.is_empty():
		cheeses.clear()
		return
	cheeses = cheeses.filter(func(at): return Rect2(lava, lava, W - 2.0 * lava, maxf(0.0, H - 2.0 * lava)).has_point(at) and not _over_gap(at, 4.0))
	for slot in mice:
		var m: Dictionary = mice[slot]
		if t >= m.flat:
			var from: Vector2 = m.from if m.from.distance_to(m.at) < 150.0 else m.at  # not across half the arena after a tunnel
			var p := by_colour(slot)
			for at in cheeses:
				if _comes_by(at, from, m.at):
					cheeses.erase(at)
					_bitten.append({"at": at, "by": [slot], "t": t})
					_nibble(p, at)
					break
			for o in _bitten:
				if not o.by.has(slot) and _comes_by(o.at, from, m.at):
					o.by.append(slot)
					_nibble(p, o.at)
		m.from = m.at
	_bitten = _bitten.filter(func(o): return t < o.t + SHARED)
	for slot in mice.keys():
		if bites.get(slot, 0) >= enough and bites[slot] != DONE:
			_cheese_back(by_colour(slot), mice[slot].at)
	_cheese_t -= dt
	if _cheese_t <= 0.0 and cheeses.size() < mini(MOST_CHEESE, mice.size() + 2):
		_cheese_t = CHEESE_WAIT if cheeses.size() > 1 else 0.05  # a wait may be short, so the first ones come at once
		_lay_cheese()


func _comes_by(cheese: Vector2, from: Vector2, to: Vector2) -> bool:
	return Geometry2D.get_closest_point_to_segment(cheese, from, to).distance_to(cheese) < NIBBLE


func _nibble(p: Tank, at: Vector2) -> void:
	p.tally.cheese = p.tally.get("cheese", 0.0) + 1.0
	if bites.get(p.c, 0) != DONE:
		bites[p.c] = bites.get(p.c, 0) + 1
	_event(Ev.NIBBLE, at, p.c, mini(255, roundi(p.tally.cheese)), bites[p.c])


## Where the mouse is, or as near as there is room. Without any it waits for some.
func _cheese_back(p: Tank, mouse: Vector2) -> void:
	var at := _mouse_room(mouse, p.s.r)
	if at == Vector2.INF:
		return
	bites[p.c] = DONE
	mice.erase(p.c)
	_return(p, at)
	p.hp = p.s.hp * HEALTH
	_event(Ev.BACK, at, p.c, 1)


func _mouse_room(mouse: Vector2, r: float) -> Vector2:
	var walls := live_walls(map, broken, t)
	var edge := lava + r + (12.0 if lava > 0.0 else 0.0)
	var space := Rect2(edge, edge, W - 2.0 * edge, maxf(0.0, H - 2.0 * edge))
	for ring in 16:
		for i in 1 if ring == 0 else 12:
			var at := mouse + Vector2.from_angle(TAU * i / 12.0) * ring * 16.0
			if space.has_point(at) and not _over_gap(at, r + 4.0) and not Maps.way_out(map, at) and not walls.any(func(w): return w.touches(at, r + 2.0)) \
					and not tanks.any(func(q): return q.alive and q.pos.distance_to(at) < q.s.r + r + 10.0):
				return at
	return Vector2.INF


func _lay_cheese() -> void:
	var near: Dictionary = mice.values()[_dice.randi() % mice.size()]
	var walls := live_walls(map, broken, t)
	for i in 12:
		var at: Vector2 = near.at + Vector2.from_angle(_dice.randf() * TAU) * _dice.randf_range(CHEESE_FAR[0], CHEESE_FAR[1])
		if _hat_fits(at, walls) and not cheeses.any(func(o): return o.distance_to(at) < 90.0) and not mice.values().any(func(m): return m.at.distance_to(at) < 80.0):
			cheeses.append(at.round())
			return


## For the snapshot: [colour, x, y, whether it lies flat, whether it is in the air, `bites`]
func _mice_news() -> Array:
	return mice.keys().map(func(c): return [c, roundi(mice[c].at.x), roundi(mice[c].at.y), int(t < mice[c].flat), int(mice[c].air), bites.get(c, 0)])
