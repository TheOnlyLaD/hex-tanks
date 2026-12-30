class_name SimHunt
extends SimTeam
## What makes a boss fight something to win together. Every other attack of a boss with two or more hunters left is one of these:
##   parcel  Marks one hunter and wraps them up. Another hunter tears the parcel open by touching or hitting it. Tapping helps too.
##   crate   Drops a crate. Two hunters under it throw it back at the boss, one alone is hurt, and with nobody there it shakes everyone.
## Two bosses have an attack of their own that is for everyone, too:
##   snow    Professor Frostbite rolls a giant snowball. Every bolt that hits it slows it down, and in the end it rolls back at him.
##   gang    The Gnomefather's gnomes spread out. Break them all in time and he sulks.
## Each class also has a job in a boss fight, see _jobs(). None of this happens in the adventure. Numbers: Modes.HUNT.

var _hunt_turn := 0          # attacks so far this round
var _hunt_last := Team.CRATE
var _gang: Array = []        # the gnomes that have to go
var _gang_t := 0.0
var _gang_by: Array = []     # who has been near one as it broke


func _ready_hunt() -> void:
	hunt = {}
	_gang = []; _gang_by = []; _gang_t = 0.0
	_hunt_turn = randi() % 2
	_hunt_last = [Team.PARCEL, Team.CRATE].pick_random()


## Those still in the fight who can help each other.
func _hunters() -> Array:
	return tanks.filter(func(p): return p.c != boss and p.alive and p.haunt <= 0.0)


## The next attack: true if it is one of these and not the boss's own.
func _team_attack() -> bool:
	if not Modes.boss_mode(mode):
		return false
	_hunt_turn += 1
	var free := _hunters().filter(func(p): return p.parcel <= 0.0)
	if _hunt_turn % 2 or free.size() < 2:
		return false
	_hunt_last = Team.CRATE if _hunt_last == Team.PARCEL else Team.PARCEL
	var on: Tank = free.pick_random()
	if _hunt_last == Team.PARCEL:  # whoever hurts the boss most is the one it wants out of the way
		for p in free:
			if boss_harm.get(p.c, 0.0) > boss_harm.get(on.c, 0.0):
				on = p
	var time: float = Modes.HUNT.mark if _hunt_last == Team.PARCEL else Modes.HUNT.drop
	hunt = {"kind": _hunt_last, "on": on, "pos": on.pos, "t": time, "all": time, "locked": false, "under": 0,
		"fooled": on.bot and randf() > SKILLS[clampi(level(on), 0, SKILLS.size() - 1)].dodge * 0.7}
	_event(Ev.HUNT, on.pos, on.c, 0, _hunt_last)
	return true


func hunt_reach() -> float:
	return Modes.HUNT.parcel_r if hunt.kind == Team.PARCEL else Modes.HUNT.crate_r


func _tick_hunt(dt: float) -> void:
	_mind_parcels(dt)
	_jobs(dt)
	_mind_gang(dt)
	if boss >= 0 and Modes.boss_mode(mode):
		for b in bolts:
			if b.s.get("snow", 0):  # it grows as it rolls
				b.r = minf(Modes.HUNT.snow_r, b.r + Modes.HUNT.snow_grow * dt)
	if hunt.is_empty():
		return
	hunt.t -= dt
	var on: Tank = hunt.on
	if not hunt.locked:
		if on.alive and on.air <= 0.0:
			hunt.pos = _keep_in(on.pos, 40.0, false)
		var last: float = Modes.HUNT.lock if hunt.kind == Team.PARCEL else Modes.HUNT.drop_lock
		hunt.locked = hunt.t <= last or not on.alive
		if hunt.locked and hunt.kind == Team.PARCEL and on.alive and on.air <= 0.0:  # where it is going: driving straight on isn't enough
			hunt.pos = _keep_in(on.pos + on.vel * last * 0.75, 40.0, false)
	if hunt.kind == Team.PARCEL and not hunt.fooled:  # bots keep out of these, but not every time
		boss_aims.append({"pos": hunt.pos, "r": Modes.HUNT.parcel_r, "soon": hunt.t < 0.2})
	hunt.under = 0
	for p in _catchers():
		hunt.under += _hands(p)
	if hunt.t > 0.0:
		return
	if hunt.kind == Team.PARCEL:
		_wrap(hunt.pos)
	else:
		_crate_lands(hunt.pos)
	hunt = {}


# --- the parcel ---

func _wrap(at: Vector2) -> void:
	var best: Tank = null
	for p: Tank in _hunters():
		if p.parcel <= 0.0 and not p.out_of_reach() and p.ward <= 0.0 and not p.guard and p.pos.distance_to(at) < Modes.HUNT.parcel_r + p.s.r * 0.5:
			if not best or p.pos.distance_to(at) < best.pos.distance_to(at):
				best = p
	_event(Ev.HUNT, at, best.c if best else 255, 1, Team.PARCEL)
	if best:
		best.parcel = Modes.HUNT.wrapped
		best.parcel_t = Modes.HUNT.shears
		best.taps = best.hops + best.shots + best.wards
		best.vel = Vector2.ZERO
		best.guard = false


## Tapping any button loosens it a little, a friend opens it at once, and in the end it bursts.
func _mind_parcels(dt: float) -> void:
	for p in tanks:
		if p.parcel <= 0.0:
			continue
		if not p.alive:
			p.parcel = 0.0
			continue
		var taps := p.hops + p.shots + p.wards
		p.parcel -= dt + maxi(0, mini(taps - p.taps, 3)) * float(Modes.HUNT.tap)
		p.taps = taps
		p.used_hops = p.hops; p.used_shots = p.shots; p.used_wards = p.wards  # or they would all happen once it is open
		p.held = 0.2
		p.cd = maxf(p.cd, 0.1)
		p.parcel_t -= dt
		var by: Tank = null
		for q in tanks:
			if mates(p, q) and q.alive and q.parcel <= 0.0 and q.haunt <= 0.0:
				if q.pos.distance_to(p.pos) < q.s.r + p.s.r + Modes.HUNT.touch:
					by = q
				elif p.parcel_t <= 0.0 and flowers.any(func(f): return f.o == q and f.up and f.pos.distance_to(p.pos) < Modes.HUNT.shears_r):  # a Garden Shed's job
					by = q
		if by:
			_unwrap(p, by)
		elif p.parcel <= 0.0:
			_unwrap(p, null)


## `by` is the friend who did it, or null if it burst.
func _unwrap(p: Tank, by: Tank) -> void:
	p.parcel = 0.0
	p.held = 0.0
	_event(Ev.HUNT, p.pos, p.c, 2 if by else 3, by.c if by else 255)
	if by:
		by.tally.rescues += 1
		p.ward = maxf(p.ward, 0.6)
		p.hop_cd = 0.0
		by.hop_cd = 0.0
	else:
		_hurt(p, Modes.HUNT.burst, by_colour(boss), Why.PARCEL)


## A bolt hit someone. True if all it did was open a parcel.
func _cuts(b: Bolt, p: Tank) -> bool:
	if p.parcel <= 0.0 or not mates(b.o, p):
		return false
	_unwrap(p, b.o)
	return true


# --- the crate ---

func _catchers() -> Array:
	return _hunters().filter(func(p): return p.parcel <= 0.0 and _under(p, p.pos) or p.doubles.any(func(d): return _under(p, d.pos)))


func _under(p: Tank, at: Vector2) -> bool:
	return not hunt.is_empty() and hunt.kind == Team.CRATE and p.air <= 0.0 and at.distance_to(hunt.pos) < Modes.HUNT.crate_r


## How many of the two it takes this tank is worth. A Bulldozer is strong enough alone, and a Magic Show's double helps.
func _hands(p: Tank) -> int:
	if p.s.dozer:
		return 2
	return int(_under(p, p.pos)) + int(p.doubles.any(func(d): return _under(p, d.pos)))


func _crate_lands(at: Vector2) -> void:
	var giant := by_colour(boss)
	var under := _catchers()
	if hunt.under >= 2:
		_event(Ev.HUNT, at, under[0].c, 4, boss)
		for p in under:
			p.tally.rescues += 1
		if giant and giant.alive:
			_boss_loses(giant, Modes.HUNT.back, under)
		return
	_event(Ev.HUNT, at, under[0].c if under else 255, 5, boss)
	for p: Tank in under if under else _hunters():
		if not p.out_of_reach() and p.ward <= 0.0 and not p.guard:
			_hurt(p, Modes.HUNT.alone if under else Modes.HUNT.nobody, giant, Why.CRATE)


# --- the giant snowball ---

## A bolt from the other side has hit it. Once that has stopped it, it belongs to whoever shot last and rolls at the other side.
func _push_snow(b: Bolt, by: Bolt) -> void:
	_event(Ev.FIZZ, by.pos, by.o.c, 1, b.o.c)
	var giant := by_colour(boss)
	var way := b.vel.normalized()
	var speed := b.vel.length() - by.d * Modes.HUNT.snow_push
	if speed > 25.0:
		b.vel = way * speed
		return
	var to: Tank = giant if by.o != giant else b.o
	b.o = by.o
	b.age = 0.0
	b.sent = true
	b.vel = b.pos.direction_to(to.pos) * float(Modes.HUNT.snow_v) * 1.5
	b.d = to.s.hp * float(Modes.HUNT.snow_back) if to == giant else 26.0
	_event(Ev.HUNT, b.pos, by.o.c, 6, to.c)


# --- the gang ---

## One gnome for every hunter and one more, all around him, so that nobody gets them all alone.
func _send_gang(p: Tank) -> void:
	var n: int = _hunters().size() * Modes.HUNT.gang + 1
	var turn := randf() * TAU
	var walls := live_walls(map, broken, t)
	_gang = []
	_gang_by = []
	_gang_t = Modes.HUNT.gang_t
	for i in n:
		var at := p.pos
		for k in [1.0, 0.8, 0.6, 0.4]:
			var spot := _keep_in(p.pos + Vector2.from_angle(turn + i * TAU / n) * Modes.HUNT.gang_r * k, 40.0, false)
			if not _over_gap(spot, 0.0, t) and not walls.any(func(w): return w.touches(spot, 16.0)):
				at = spot
				break
		var g := {"pos": at, "o": p, "t": 11.0, "cd": 1.0 + i * 0.3}
		gnomes.append(g)
		_gang.append(g)
		_event(Ev.GNOME, at, p.c, 0)


func _gang_left() -> Array:
	return _gang


func _mind_gang(dt: float) -> void:
	if _gang.is_empty():
		return
	_gang_t -= dt
	var broken_now := _gang.filter(func(g): return g.t < -0.5)
	_gang = _gang.filter(func(g): return g.t > 0.0)
	for g in broken_now:
		var near: Tank = null
		for p: Tank in _hunters():
			if not near or p.pos.distance_to(g.pos) < near.pos.distance_to(g.pos):
				near = p
		if near and not _gang_by.has(near):
			_gang_by.append(near)
	if _gang_t <= 0.0:
		_gang = []
		return
	var giant := by_colour(boss)
	if _gang or not giant or not giant.alive:
		return
	_event(Ev.HUNT, giant.pos, giant.c, 7)
	_boss_loses(giant, Modes.HUNT.gang_back, _gang_by)
	_boss_wait(Modes.HUNT.gang_rest)


## The gang for the snapshot: laid out like a parcel or a crate, but with how many gnomes are left, and where the boss is.
func _gang_news() -> Array:
	var giant := by_colour(boss)
	if _gang.is_empty() or not giant or ph != Ph.FIGHT:
		return []
	return [Team.GANG, giant.c, 1, mini(7, _gang.size()), roundi(giant.pos.x), roundi(giant.pos.y), clampf(_gang_t / Modes.HUNT.gang_t, 0.0, 1.0)]


## Something the hunters did together costs the boss a share of its health. It never lands the final hit: that is for a wand.
func _boss_loses(giant: Tank, share: float, by: Array) -> void:
	var harm := maxf(0.0, minf(giant.s.hp * share, giant.hp - 1.0))
	giant.hp -= harm
	giant.slow = maxf(giant.slow, 1.5)
	for p: Tank in by:
		boss_harm[p.c] = boss_harm.get(p.c, 0.0) + harm / by.size()


## See sim_boss.gd.
func _boss_wait(_seconds: float) -> void:
	pass


# --- a job for each class ---

## Garden Shed: _mind_parcels(). Hearse: _lie() in sim_team.gd. Bulldozer and Magic Show: _hands(). Rolling Castle and Bulldozer: _sheltered().
func _jobs(dt: float) -> void:
	for p: Tank in _hunters():
		if p.s.truck:  # free ice cream for everyone on its ice
			for q: Tank in _hunters():
				if q != p and q.hp < q.s.hp and q.air <= 0.0 and rink.has(q.pos):
					q.hp = minf(q.s.hp, q.hp + Modes.HUNT.scoop * dt)
		if p.s.van and p.streak >= Modes.HUNT.streak:  # a good song makes friends cast faster
			for q: Tank in _hunters():
				if q != p and q.pos.distance_to(p.pos) < Modes.HUNT.song_r:
					q.cd -= dt * Modes.HUNT.song


## Whether a friend stands in the way of a boss's blast: a raised shield, or a bulldozer's blade.
func _sheltered(q: Tank, from: Vector2) -> bool:
	if not Modes.boss_mode(mode):
		return false
	for p: Tank in _hunters():
		var way := from - p.pos
		if (guards(p, way) or blocks(p, way)) and (p == q or p.pos.distance_to(from) < q.pos.distance_to(from) and p.pos.distance_to(q.pos) < Modes.HUNT.shelter):
			return true
	return false
