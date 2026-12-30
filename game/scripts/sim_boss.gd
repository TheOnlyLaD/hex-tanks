class_name SimBoss
extends SimBall
## The attacks bosses do by themselves. Which boss does what, and how often, is in bosses.gd.
## An attack goes: a pause, a wind-up that everyone can see, then the attack itself, which may last a while.

var _boss_rest := 0.0        # seconds until the next wind-up
var _boss_wind := 0.0        # seconds of wind-up left
var _boss_go := 0.0          # seconds of attack left
var _boss_beat := 0.0        # seconds until the next ring, rock or spray of a lasting attack
var _boss_trick := 0         # which attack, as a position in Bosses.LIST
var _boss_bag: Array = []    # attacks the Recycler hasn't used yet
var _boss_leaps := 0         # leaps still to come
var _boss_flies := false
var _boss_angry := false
var _boss_turn := 0.0        # direction of Madame Pinwheel's spray


## Who the boss is this round, as a colour slot, or -1.
func _next_boss() -> int:
	return Modes.next_boss(self)


## Which boss they are, as a position in Bosses.LIST. Never the same twice in a row.
func _next_kind() -> int:
	return range(Bosses.LIST.size()).filter(func(k): return k != boss_kind).pick_random()


func _ready_boss() -> void:
	boss_aims.clear()
	_boss_wind = 0.0; _boss_go = 0.0; _boss_leaps = 0; _boss_flies = false; _boss_angry = false; _boss_bag = []
	_boss_rest = Modes.HUNT.first if Modes.boss_mode(mode) else 2.4
	_ready_hunt()


func _boss_wait(seconds: float) -> void:
	_boss_rest = maxf(_boss_rest, 0.0) + seconds


## 0 between attacks, rising to 1 during the wind-up, and 1 while an attack goes on.
func boss_winding() -> float:
	if _boss_wind > 0.0:
		return clampf(1.0 - _boss_wind / Bosses.LIST[_boss_trick].wind, 0.01, 1.0)
	return 1.0 if _boss_go > 0.0 or _boss_flies else 0.0


func _tick_boss(dt: float) -> void:
	boss_aims.clear()
	_tick_hunt(dt)
	var p := by_colour(boss)
	if not p or not p.alive or boss_kind < 0:
		_boss_wind = 0.0; _boss_go = 0.0; _boss_flies = false
		return
	if _will_blast():
		boss_aims.append({"pos": p.pos, "r": Bosses.BLAST, "soon": _boss_wind <= 0.0 and _boss_go < 0.2})
	if not _boss_angry and p.hp < p.s.hp * Bosses.ANGRY:
		_boss_angry = true
		_event(Ev.BOSS, p.pos, p.c, 2, boss_kind)
	if _boss_flies:
		if p.air <= 0.0:
			_thud(p)
		else:
			boss_aims.append({"pos": p.pos + p.hop_vel * p.air, "r": Bosses.THUD, "soon": p.air < 0.2})
	elif _boss_go > 0.0:
		_go_on(p, dt)
	elif _boss_wind > 0.0:
		_boss_wind -= dt
		if _boss_wind <= 0.0:
			_start_trick(p)
	else:
		_boss_rest -= dt
		if _boss_rest <= 0.0 and p.air <= 0.0 and hunt.is_empty() and _gang.is_empty():
			_boss_rest = Bosses.LIST[boss_kind].every * (Bosses.HURRY if _boss_angry else 1.0) * (Modes.HUNT.sooner if Modes.boss_mode(mode) else 1.0)
			if _team_attack():
				return
			_boss_trick = boss_kind if boss_kind < Bosses.TRICKS else _borrow()
			_boss_wind = Bosses.LIST[_boss_trick].wind
			_event(Ev.BOSS, p.pos, p.c, 0, _boss_trick)


## Whether the attack that is coming or going on ends in a blast around the boss.
func _will_blast() -> bool:
	return (_boss_wind > 0.0 or _boss_go > 0.0) and Bosses.LIST[_boss_trick].id == "vacuum"


func _borrow() -> int:
	if _boss_bag.is_empty():
		_boss_bag = range(Bosses.TRICKS)
		_boss_bag.shuffle()
	return _boss_bag.pop_back()


func _start_trick(p: Tank) -> void:
	_event(Ev.BOSS, p.pos, p.c, 1, _boss_trick)
	_boss_go = Bosses.LIST[_boss_trick].go
	_boss_beat = 0.0
	match Bosses.LIST[_boss_trick].id:
		"frost": _throw_snow(p)
		"gnome": _call_gnomes(p)
		"bounce":
			_boss_leaps = 2 if _boss_angry else 1
			_leap_at(p)
		"pinwheel": _boss_turn = p.aim


## An attack that lasts.
func _go_on(p: Tank, dt: float) -> void:
	_boss_go -= dt
	_boss_beat -= dt
	var beat := _boss_beat <= 0.0
	match Bosses.LIST[_boss_trick].id:
		"king":
			if beat:
				_boss_beat = 0.35 if _boss_angry else 0.5
				_ring(p, 12, 13.0)
		"baron":
			if beat:
				_boss_beat = 0.4 if _boss_angry else 0.6
				_drop_rocks(p)
		"pinwheel":
			p.slow = maxf(p.slow, 0.1)
			_boss_turn += 2.3 * dt
			if beat:
				_boss_beat = 0.15
				var arms := 4 if _boss_angry else 3
				for i in arms:
					_loose(p, _boss_turn + i * TAU / arms, 13.0, 330.0, 7.0, _plain)
		"vacuum":
			p.slow = maxf(p.slow, 0.1)
			_suck(p, dt)
			if _boss_go <= 0.0:
				_event(Ev.BOSS, p.pos, p.c, 3, _boss_trick)
				_blast(p, Bosses.BLAST, 46.0, 520.0)


## Those a boss can go for. In the dark, or when they hide, it has to be close enough to make them out.
func _marks(p: Tank) -> Array:
	return tanks.filter(func(q): return q != p and q.alive and not mates(p, q) and _spots(p, q))


func _loose(p: Tank, a: float, dmg: float, speed: float, r: float, s: Dictionary) -> void:
	var b := _bolt(p, p.pos + Vector2.from_angle(a) * (p.s.r + r + 2.0), a, s)
	b.vel = Vector2.from_angle(a) * speed
	b.d = dmg
	b.r = r
	b.safe = true
	b.bounces = 0
	if s.freeze and Modes.boss_mode(mode) and (not Rect2(14, 14, W - 28, H - 28).has_point(b.pos) or live_walls(map, broken, t).any(func(w): return w.touches(b.pos, 14.0))):  # he stands right at a wall
		b.pos = p.pos
	_pending.append(b)


func _throw_snow(p: Tank) -> void:
	var s := _plain.duplicate()
	s.boom = 60.0
	s.freeze = 1
	s.life = 2.4
	var n := 7 if _boss_angry else 5
	var marks := _marks(p)
	marks.sort_custom(func(x, y): return x.pos.distance_squared_to(p.pos) < y.pos.distance_squared_to(p.pos))
	var a: float = p.pos.angle_to_point(marks[0].pos) if marks else p.aim
	if Modes.boss_mode(mode):
		a = _snow_way(p, marks, a)
	if Modes.boss_mode(mode):  # one giant in the middle that can be shot back
		_roll_snow(p, a)
	for i in n:
		if i != n / 2 or not Modes.boss_mode(mode):
			_loose(p, a + (i - (n - 1) / 2.0) * 0.3, 16.0, 300.0, 15.0, s)


## Only in Boss Fight. At the nearest enemy he can see past the walls. Otherwise wherever there is room and somebody is not too far off that way: right at a wall
## all his snowballs would burst in his face.
func _snow_way(p: Tank, marks: Array, to: float) -> float:
	var walls := live_walls(map, broken, t)
	for q in marks:
		if _open(p.pos, q.pos, 14.0, walls):
			return p.pos.angle_to_point(q.pos)
	var best := to
	var most := -INF
	for i in 16:
		var a := to + i * TAU / 16.0
		var room := 0.0
		while room < 320.0 and Rect2(20, 20, W - 40, H - 40).has_point(p.pos + Vector2.from_angle(a) * (room + 40.0)) and _open(p.pos, p.pos + Vector2.from_angle(a) * (room + 40.0), 14.0, walls):
			room += 40.0
		room -= 45.0 * absf(angle_difference(a, to))
		if room > most:
			most = room
			best = a
	return best


## Rolls it straight on. What happens when it is shot at: _push_snow() in sim_hunt.gd.
func _roll_snow(p: Tank, a: float) -> void:
	var s := _plain.duplicate()
	s.boom = 85.0
	s.freeze = 1
	s.life = 6.0
	s.snow = 1
	_loose(p, a, 26.0, Modes.HUNT.snow_v, Modes.HUNT.snow_from, s)


## One rock where each enemy is, one where it is heading, and for an angry baron one more nearby.
func _drop_rocks(p: Tank) -> void:
	var spots := []
	for q in _marks(p):
		spots.append(q.pos + q.vel * randf_range(0.0, 1.0))
		if _boss_angry:
			spots.append(q.pos + Vector2.from_angle(randf() * TAU) * randf_range(90.0, 170.0))
	if spots.is_empty():
		spots.append(Vector2(randf_range(80.0, W - 80.0), randf_range(80.0, H - 80.0)))
	for at in spots:
		meteors.append({"pos": _keep_in(at, 30.0, false), "t": 1.2, "d": 34.0, "o": p})


func _call_gnomes(p: Tank) -> void:
	if Modes.boss_mode(mode):
		_send_gang(p)
		return
	var n := 3 if _boss_angry else 2
	var turn := randf() * TAU
	for i in n:
		var at := _keep_in(p.pos + Vector2.from_angle(turn + i * TAU / n) * (p.s.r + 45.0), 20.0, false)
		if _over_gap(at, 0.0, t) or live_walls(map, broken, t).any(func(w): return w.touches(at, 12.0)):
			at = p.pos
		gnomes.append({"pos": at, "o": p, "t": 11.0, "cd": 1.0 + i * 0.3})
		_event(Ev.GNOME, at, p.c, 0)


## Leaps at the nearest enemy, a little ahead of it, or straight on if it sees nobody.
func _leap_at(p: Tank) -> void:
	_boss_leaps -= 1
	var to := p.pos + Vector2.from_angle(p.aim) * 260.0
	var near := INF
	for q in _marks(p):
		if q.pos.distance_to(p.pos) < near:
			near = q.pos.distance_to(p.pos)
			to = q.pos + q.vel * HOP_TIME * 0.6
	var way := (to - p.pos).limit_length(Bosses.REACH)
	for k in [1.0, 0.8, 0.6, 0.4, 0.0]:  # not into a gap
		if not _over_gap(_keep_in(p.pos + way * k, p.s.r, false), 10.0) or k == 0.0:
			way *= k
			break
	p.air = HOP_TIME
	p.hop_vel = way / HOP_TIME
	p.vel = p.hop_vel * 0.4  # a guest works out hop_vel from this
	_boss_flies = true
	_event(Ev.HOP, p.pos, p.c)


func _thud(p: Tank) -> void:
	_boss_flies = false
	_event(Ev.SHOCK, p.pos, p.c, roundi(Bosses.THUD))
	_blast(p, Bosses.THUD, 22.0, 640.0, false)
	if _boss_leaps > 0:
		_leap_at(p)


## Pulls everyone who isn't behind a wall.
func _suck(p: Tank, dt: float) -> void:
	var walls := live_walls(map, broken, t)
	for q in tanks:
		if q == p or not q.alive or q.out_of_reach() or q.ward > 0.0 or mates(p, q) or q.pos.distance_to(p.pos) > Bosses.PULL or not _open(p.pos, q.pos, 2.0, walls):
			continue
		q.vel += q.pos.direction_to(p.pos) * (185.0 if _boss_angry else 155.0) * (1.3 if has("ice") else 12.0) * dt


## Hurts and throws back everyone close by, but never the boss, and nobody behind a wall.
func _blast(p: Tank, reach: float, dmg: float, push: float, loud := true) -> void:
	if loud:
		_event(Ev.BOOM, p.pos, roundi(reach), 0, SpellsView.LOUD)
	var walls := live_walls(map, broken, t)
	for q in tanks:
		if q == p or not q.alive or q.out_of_reach() or q.ward > 0.0 or mates(p, q) or q.pos.distance_to(p.pos) > reach + q.s.r or not _open(p.pos, q.pos, 2.0, walls) or _sheltered(q, p.pos):
			continue
		q.vel += p.pos.direction_to(q.pos) * push
		_event(Ev.HIT, q.pos, p.c)
		_hurt(q, dmg, p, Why.SLAM)
