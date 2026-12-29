class_name SimMice
extends SimGallery
## Mice: in an online match, whoever has fizzled drives on as a small wind-up mouse, races the other mice for cheese and tries not to
## be run over. It is only for fun: a mouse stops no tank and no bolt, does nothing to them, and can't touch a map's goal.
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

var mice := {}                 ## Colour slot -> {at, from, air, squashed (how often), flat (until this time)}
var cheeses: Array[Vector2] = []
var _cheese_t := 0.0
var _dice := RandomNumberGenerator.new()  # its own, so that a mouse changes nothing about the fight's luck either


func _clear_mice() -> void:
	mice.clear()
	cheeses.clear()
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
			for at in cheeses:
				if Geometry2D.get_closest_point_to_segment(at, from, m.at).distance_to(at) < NIBBLE:
					var p: Tank = tanks.filter(func(q): return q.c == slot)[0]
					p.tally.cheese = p.tally.get("cheese", 0.0) + 1.0
					_event(Ev.NIBBLE, at, slot, mini(255, roundi(p.tally.cheese)))
					cheeses.erase(at)
					break
		m.from = m.at
	_cheese_t -= dt
	if _cheese_t <= 0.0 and cheeses.size() < mini(MOST_CHEESE, mice.size() + 2):
		_cheese_t = CHEESE_WAIT if cheeses.size() > 1 else 0.05  # a wait may be short, so the first ones come at once
		_lay_cheese()


func _lay_cheese() -> void:
	var near: Dictionary = mice.values()[_dice.randi() % mice.size()]
	var walls := live_walls(map, broken, t)
	for i in 12:
		var at: Vector2 = near.at + Vector2.from_angle(_dice.randf() * TAU) * _dice.randf_range(CHEESE_FAR[0], CHEESE_FAR[1])
		if _hat_fits(at, walls) and not cheeses.any(func(o): return o.distance_to(at) < 90.0) and not mice.values().any(func(m): return m.at.distance_to(at) < 80.0):
			cheeses.append(at.round())
			return


## For the snapshot: [colour, x, y, whether it lies flat, whether it is in the air]
func _mice_news() -> Array:
	return mice.keys().map(func(c): return [c, roundi(mice[c].at.x), roundi(mice[c].at.y), int(t < mice[c].flat), int(mice[c].air)])
