class_name SimHat
extends SimDrive
## The Golden Hat mode: one hat on the floor, whoever drives over it wears it, and wearing it is what wins a round.
## Its numbers are in Modes.HAT. Who has won is decided in Modes.result().

const HAT_REACH := 20.0      ## Added to a tank's radius when it picks the hat up.


## A tank as it starts a round, standing at `at`.
func _fresh(p: Tank, at: Vector2) -> void:
	p.puff = 0
	_dress(p)
	p.pos = at
	p.vel = Vector2.ZERO
	p.h = p.pos.angle_to_point(Vector2(W, H) / 2.0)
	p.aim = p.h
	p.alive = true
	p.hp = p.s.hp
	p.cd = 0.3; p.ward = 0.0; p.ward_cd = 0.0; p.hop_cd = 0.4; p.hop_late = 0.0; p.hop_was = 0.0; p.slow = 0.0; p.ice = 0.0; p.air = 0.0; p.landed = false
	p.bumped = false; p.tubed = false; p.struck = false; p.sprung = false; p.shover = null; p.shoved_t = -9.0
	p.mine_t = 2.0; p.ram_t = 0.0; p.quill_t = 0.0; p.casts = 0
	p.idle = 0.0; p.itch = 0.0; p.itch_t = 0.0; p.puff_t = 0.0; p.big_t = 0.0; p.small_t = 0.0; p.sore_t = 0.0; p.itch_by = null; p.trade_t = 0.0; p.owl_t = 1.0; p.policy_t = 0.0; p.trail_at = p.pos; p.killer = null
	p.used_shots = p.shots; p.used_wards = p.wards; p.used_hops = p.hops; p.hop_wait = 0.0; p.used_taunts = p.taunts
	p.muddle = 0.0; p.muddle_t = 0.0; p.fumble = 0.0; p.puff = 0; p.sign = 0.0; p.bubble = p.s.bubble > 0; p.bubble_t = 0.0; p.zoom = p.s.sugar; p.sit = 0.0
	p.vanish = 0.0; p.smoke_t = 0.0; p.leap_t = 0.0; p.hop_late = 0.0; p.hop_was = 0.0; p.bonk_t = 0.0; p.doors_t = 0.0; p.hats = p.s.hats; p.hats_t = 0.0; p.shown = SHOWN; p.gnome_t = 1.5; p.star = false; p.pay = 0.0; p.rev = 0.0
	p.hat = false; p.gone = 0.0; p.parcel = 0.0; p.parcel_t = 0.0; p.taps = 0; p.down = false; p.saved = 0.0; p.saves = 0; p.zap_t = 0.0; p.five_t = 0.0
	p.rubble = p.s.dozer; p.dig_t = 0.0; p.scrape_t = SCRAPE; p.swing = null; p.doubles = []; p.show_t = 0.0; p.trick_t = 0.0; p.fake = {}
	p.shields = p.s.castle; p.guard = false; p.guard_t = 0.0; p.caught = 0
	p.haunt = 0.0; p.haunt_all = 0.0; p.haunt_t = 0.0; p.risen = 0; p.slain = null; p.fell = 0; p.souls = 0; p.soul_t = 0.0; p.stuck_on = []; p.held = 0.0; p.far = 0.0
	p.ground = 0; p.stuck = false; p.still_t = 0.0; p.twirl = false
	p.fame = 0.0; p.fame_by = null; p.owe = 0.0; p.owe_to = null; p.coin_t = 0.0; p.tug = Vector2.ZERO
	p.track = null; p.wagons = []; p.wagon_at = PackedVector3Array(); p.wagon_t = 0.0
	p.deep = 0.0; p.past = []; p.did = []; p.hurry = 0.0
	p.streak = 0; p.chord = 0; p.beat = -1; p.pressed = -9.0; p.swell = 1.0; p.tap_t = 0.0; p.keen_t = -9.0


## Works out a tank's stats from the cards it holds right now.
func _dress(p: Tank) -> void:
	p.s = Modes.stats(Cards.held(p.cards, p.loan, p.loot, p.lost), rules, custom, p.c == boss, tanks.size() - 1, boss_kind)
	if p.c == boss and Modes.boss_mode(mode):
		p.s.hp *= (Modes.HUNT.hp + Modes.HUNT.hp_more * (tanks.size() - 3)) * Bosses.who(boss_kind).get("hunt_hp", 1.0)
		p.s.dmg *= Modes.HUNT.dmg
		var heavy := Modes.weight(p.cards)
		p.s.hp *= pow(Modes.HUNT.load_hp, heavy)
		p.s.dmg *= pow(Modes.HUNT.load_dmg, heavy)
	if twisted("main"):
		p.s.hp *= Twists.HEALTH
	p.size = p.s.r
	p.s.r = puffed(p.size, p.puff)


## Puts the hat out for a new round. In other modes there is none.
func _set_out_hat() -> void:
	hat_at = Vector2.INF
	if not Modes.hat_mode(mode):
		return
	var middle := Vector2(W, H) / 2.0
	var spots := Maps.goals(map)
	spots.shuffle()
	if twisted("hurry") or spots.all(func(at): return _lonely(at) > 120.0):  # a few steps less could win this one, or one tank would always be there first
		var walls := live_walls(map, broken, 0.0)
		var off := Vector2(0, [150, -150].pick_random())
		spots.append_array([middle, middle + off, middle - off].filter(func(at): return _hat_fits(at, walls)))
	hat_home = spots[0]
	for at: Vector2 in spots:
		if _lonely(at) < _lonely(hat_home) - 5.0:
			hat_home = at
	if twisted("back"):  # everyone stands around it
		hat_home = middle
	if has("hole") and hat_home.distance_to(middle) < 130.0 or not _hat_fits(hat_home, live_walls(map, broken, 0.0)):
		hat_home = _beside(middle)
	hat_at = hat_home


## How unfair the hat would be there: how much nearer one tank is than all others, and a little for how much nearer some are than the rest.
func _lonely(at: Vector2) -> float:
	var far := tanks.map(func(p): return p.pos.distance_to(at))
	far.sort()
	return far[1] - far[0] + 0.3 * (far[-1] - far[0]) if far.size() > 1 else 0.0


## A clear spot just outside the middle, straight up or down where that is possible, which is as far from both sides.
func _beside(middle: Vector2) -> Vector2:
	var walls := live_walls(map, broken, 0.0)
	var flip := [1.0, -1.0].pick_random() as float
	for turn in [0.0, 0.5, -0.5, 1.0, -1.0, PI / 2]:
		for far in [150.0, 190.0, 230.0]:
			var at: Vector2 = middle + Vector2(0, far * flip).rotated(turn)
			if _hat_fits(at, walls):
				return at
	return middle + Vector2(0, 150.0 * flip)


func _hat_fits(at: Vector2, walls: Array) -> bool:
	var edge := lava + 30.0
	return Rect2(edge, edge, W - 2.0 * edge, maxf(0.0, H - 2.0 * edge)).has_point(at) and not _over_gap(at, 20.0) \
		and not Maps.way_out(map, at) and not walls.any(func(w): return w.touches(at, 24.0))


func _tick_hat(dt: float) -> void:
	if not Modes.hat_mode(mode):
		return
	tm = maxf(0.0, Modes.HAT.limit - clock)  # nothing else uses it during a fight, and it tells everyone how long is left
	for p in tanks:
		if p.hat and p.haunt > 0.0:
			_drop_hat(p)
		if p.alive:
			if p.hat:
				p.worn += dt
				p.tally.hat += dt
			continue
		if p.hat:
			_drop_hat(p)
		p.gone += dt
		if p.gone >= Modes.HAT.back:
			_return(p, _way_back(p))
			_event(Ev.BACK, p.pos, p.c)
	if hat_at == Vector2.INF:
		if not tanks.any(func(p): return p.hat):  # its wearer left the game
			_send_home()
		return
	if hat_at != hat_home:
		hat_t -= dt
		if hat_t <= 0.0 or lava > 0.0 and not Rect2(lava, lava, W - 2.0 * lava, H - 2.0 * lava).has_point(hat_at):
			_send_home()
	var near := INF
	var who: Tank = null
	for p in tanks:
		var d: float = p.pos.distance_to(hat_at) - p.s.r
		if p.grounded() and d < HAT_REACH and d < near:
			near = d
			who = p
	if who:
		who.hat = true
		hat_at = Vector2.INF
		_event(Ev.HAT, who.pos, who.c, 0)


## Back in the round at `at`, as good as new.
func _return(p: Tank, at: Vector2) -> void:
	var was := [p.lives, p.risen, p.saves, p.safe]  # a spare wizard helps once a round, as in every mode
	_fresh(p, at)
	p.lives = was[0]; p.risen = was[1]; p.saves = was[2]
	p.safe = was[3] if _over_gap(at, 0.0, t) else at
	p.ward = 1.0


func _drop_hat(p: Tank) -> void:
	p.hat = false
	hat_t = Modes.HAT.lost
	hat_at = p.pos if _hat_fits(p.pos, live_walls(map, broken, t)) else hat_home
	_event(Ev.HAT, hat_at, p.c, 1)


func _after_hurt(p: Tank, d: float, by: Tank) -> void:
	super(p, d, by)
	if d > 4.0:
		_knock_hat(p)


## The twist Slippery Hat: a hit sends it flying, far enough that nobody has it back at once.
func _knock_hat(p: Tank) -> void:
	if not p.hat or not twisted("slip"):
		return
	var walls := live_walls(map, broken, t)
	var way := randf() * TAU
	for i in 8:
		var at := p.pos + Vector2.from_angle(way + i * TAU / 8.0) * 150.0
		if _hat_fits(at, walls):
			p.hat = false
			hat_t = Modes.HAT.lost
			hat_at = at
			_event(Ev.HAT, hat_at, p.c, 1)
			return


func _send_home() -> void:
	hat_at = hat_home
	_event(Ev.HAT, hat_at, 0, 2)


## The corner farthest from everyone who would shoot at it.
func _way_back(p: Tank) -> Vector2:
	var best := Vector2.ZERO
	var top := -INF
	for corner in Maps.corners(map):
		var at := _floor_near(corner, p.s.r)
		var v := randf() * 60.0
		var near := 700.0
		for q in tanks:
			if q != p and q.alive and not mates(p, q):
				near = minf(near, q.pos.distance_to(at))
		v += near
		if v > top:
			top = v
			best = at
	return best
