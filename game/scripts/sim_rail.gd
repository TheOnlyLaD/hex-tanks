class_name SimRail
extends SimBeat
## Little Train: wagons roll along behind it, exactly where it drove, see Track. Each casts along with the engine, at the spot it aims
## at. A bolt that hits one goes no further, and a wagon that has taken enough is lost. Every enemy the train hurts couples on another.
## Whoever drives into a wagon is hurt and thrown back. In the air and in a tunnel the wagons simply follow.

const WAGON_R := 15.0
const WAGON_HP := 20.0       ## A plain bolt breaks one. Small ones need a few.
const ENGINE := 0.74         ## How hard an engine casts, compared with a tank, and each of its wagons.
const FREIGHT := 0.18
const COUPLE_AGAIN := 1.0    ## Seconds until the next one can couple on.
const CROSSED := 6.0         ## What driving into a wagon costs, and how fast it throws a tank back.
const CROSS_THROW := 520.0
const POWDER := 85.0         ## Powder Wagon: how far one reaches when it blows up, and how hard.
const POWDERED := 24.0
const LOOSE_WAGON := {"dmg": 26.0, "bs": 430.0, "br": 14.0, "kb": 420.0, "homing": 1.6, "boom": 85.0, "bounce": 2, "life": 2.2, "plough": 1}


## After everyone has driven.
func _haul() -> void:
	for p in tanks:
		if not p.s.train or not p.alive:
			p.wagon_at = PackedVector3Array()
			continue
		if not p.track:
			p.track = Track.new()
			for i in p.s.train:
				p.wagons.append(WAGON_HP)
		p.track.follow(p.pos, p.h)
		p.wagon_at = p.track.wagons(p.wagons.size(), p.pos, p.s.r)
		if p.haunt > 0.0:
			continue
		for q in tanks:
			if q == p or not q.grounded() or q.ward > 0.0 or t < q.bonk_t or mates(p, q):
				continue
			for w in p.wagon_at:
				var at := Vector2(w.x, w.y)
				if at.distance_squared_to(q.pos) < (WAGON_R + q.s.r) * (WAGON_R + q.s.r):
					q.bonk_t = t + 0.7
					q.vel = at.direction_to(q.pos) * CROSS_THROW * (GIANT_TUG if q.c == boss else 1.0)
					_event(Ev.HIT, q.pos, p.c, 0, q.c)
					_hurt(q, CROSSED, p, Why.CROSSED)
					break


## Another wagon for an enemy it has hurt.
func _couple(p: Tank) -> void:
	if t < p.wagon_t or not p.alive or p.haunt > 0.0 or not p.track or p.wagons.size() >= p.s.wagons:
		return
	p.wagon_t = t + COUPLE_AGAIN
	p.wagons.append(WAGON_HP)
	p.wagon_at = p.track.wagons(p.wagons.size(), p.pos, p.s.r)
	var last := p.wagon_at[-1]
	if p.s.dining:
		p.hp = minf(p.s.hp, p.hp + p.s.dining)
		_event(Ev.HEAL, p.pos, p.c)
	_event(Ev.COUPLE, Vector2(last.x, last.y), p.c, p.wagons.size())


## Whether the bolt has hit a wagon. That is the end of it, whatever it can do otherwise.
func _hits_wagon(b: Bolt) -> bool:
	for p in tanks:
		if p.wagon_at.is_empty() or p == b.o or b.heal or mates(p, b.o):
			continue
		for i in p.wagon_at.size():
			var at := Vector2(p.wagon_at[i].x, p.wagon_at[i].y)
			if at.distance_squared_to(b.pos) > (WAGON_R + b.r) * (WAGON_R + b.r):
				continue
			if b.fake or p.ward > 0.0:
				_event(Ev.FIZZ, b.pos, b.o.c)
			else:
				_event(Ev.CLANG, b.pos, p.c)
				_dent(p, i, b.d)
			return true
	return false


func _dent(p: Tank, i: int, d: float) -> void:
	p.wagons[i] -= d
	if p.wagons[i] <= 0.0:
		_derail(p, i)


func _derail(p: Tank, i: int) -> void:
	var at := Vector2(p.wagon_at[i].x, p.wagon_at[i].y)
	p.wagons.remove_at(i)
	p.wagon_at.remove_at(i)
	_event(Ev.DERAIL, at, p.c, p.wagons.size())
	if p.s.powder:
		_explode(at, POWDER, POWDERED, p, 0, Why.WAGON)


## An explosion that reaches wagons.
func _shake_wagons(at: Vector2, r: float, d: float, by: Tank) -> void:
	for p in tanks:
		if p == by or p.ward > 0.0 or mates(p, by):
			continue
		for i in range(p.wagon_at.size() - 1, -1, -1):
			if i < p.wagon_at.size() and Vector2(p.wagon_at[i].x, p.wagon_at[i].y).distance_to(at) < r + WAGON_R:
				_dent(p, i, d)


## Runaway Wagon: the last one rolls off to where the engine aims.
func _let_roll(p: Tank) -> void:
	if p.wagon_at.is_empty():
		return
	var at := Vector2(p.wagon_at[-1].x, p.wagon_at[-1].y)
	p.wagons.remove_at(p.wagons.size() - 1)
	p.wagon_at.remove_at(p.wagon_at.size() - 1)
	var b := _bolt(p, at, at.angle_to_point(_spot(p)), _special("wagon", LOOSE_WAGON))
	b.kind = Kind.WAGON
	b.safe = true
	b.why = Why.WAGON
	_pending.append(b)
	_event(Ev.RUNAWAY, at, p.c, p.wagons.size())


## Every wagon casts too, unless it is inside a wall that the engine hopped over.
func _casts_from(p: Tank) -> Array:
	var out := super(p)
	if not p.s.train:
		return out
	out[0][2] *= ENGINE
	if p.wagon_at.is_empty():
		return out
	var spot := _spot(p)
	var walls := live_walls(map, broken, t)
	for w in p.wagon_at:
		var at := Vector2(w.x, w.y)
		if not walls.any(func(o): return o.touches(at, 4.0)):
			out.append([at, at.angle_to_point(spot) if at.distance_squared_to(spot) > 1600.0 else p.aim, FREIGHT, 2])
	return out
