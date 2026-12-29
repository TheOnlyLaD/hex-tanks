class_name SimDrive
extends SimSense
## Driving, hopping, ramming and falling.

const BONKED := 4.0       ## What a starter's frying pan does to a tank it hits, and how hard it throws it.
const BONK_THROW := 620.0
const BOING := 13.0  ## What a Bouncy Castle landing does for each size its target was puffed up.


func _drive(dt: float, armed: bool) -> void:
	var walls := live_walls(map, broken, t)
	_feel_ground()
	_tie_up()
	for p in tanks:
		if not p.alive:
			continue
		var on := armed and not (p.bot and ph == Ph.LOBBY)  # people try their tank out there, and bots just wander about
		if p.bot:
			_think(p, dt, walls, on)
		p.aim = p.want_aim
		p.slow = maxf(0.0, p.slow - dt)
		p.ice = maxf(0.0, p.ice - dt)
		p.held = maxf(0.0, p.held - dt)
		p.muddle = maxf(0.0, p.muddle - dt)
		p.zoom = maxf(0.0, p.zoom - dt)
		p.hop_cd -= dt
		if p.hops > p.used_hops:
			var double: Variant = stand_in(p.pos, _heading(p), p.doubles)
			var early := 0.0 if p.bot or p.id == "me" else HOP_EARLY
			var can := can_hop(p, early)
			var steer := p.move
			if can and p.hop_way != Vector2.INF:  # by now they may steer elsewhere, if packets got lost
				p.move = p.hop_way
			if can and double:
				p.hop_cd = p.s.hop_cd + maxf(0.0, p.hop_cd)
				p.tally.hops += 1
				if on:
					_take_off(p)
				_switch(p, double)
				if p.s.cannon or p.s.soup or p.s.finale:
					_land(p, on)
			elif can:
				start_hop(p)
				for d in p.doubles:
					d.move = p.move * d.mirror
					start_hop(d)
				p.hop_cd = p.s.hop_cd + maxf(0.0, p.hop_cd)
				p.tally.hops += 1
				_event(Ev.HOP, p.pos, p.c)
				if on:
					_take_off(p)
			p.move = steer
			p.hop_wait = p.hop_wait + dt if not can and p.hop_wait < early else 0.0
			if p.hop_wait == 0.0:
				p.used_hops = p.hops
				p.hop_way = Vector2.INF
		p.vel = p.vel.limit_length(MOST_THROWN)
		move_tank(p, dt, walls, rules, map)
		if p.bumped:
			p.bumped = false
			_event(Ev.BUMP, p.pos, p.c)
		if p.tubed:
			p.tubed = false
			_event(Ev.TUBE, p.pos, p.c)
		if p.sprung:
			p.sprung = false
			_event(Ev.SPRING, p.pos, p.c)
			if on:
				_take_off(p)
		if p.struck:
			p.struck = false
			if t - p.struck_t > 0.7:
				p.struck_t = t
				_event(Ev.TRAIN, p.pos, p.c)
				if p.ward <= 0.0:
					_hurt(p, Maps.TRAIN_HURT, _pusher(p), Why.TRAIN)
		if p.landed:
			_land(p, on)
		if p.grounded() and Maps.gaps(map):
			if _over_gap(p.pos, -4.0, t):
				_fall(p)
			elif not _over_gap(p.pos, p.s.r + 4.0) and p.alive:
				p.safe = p.pos
		if p.s.dozer and on:
			_dig(p, dt, walls)
		if p.s.show:
			_lead(p, dt, walls, on)
	if armed:
		_swing_pans()
	for i in tanks.size():
		for j in range(i + 1, tanks.size()):
			var a := tanks[i]
			var b := tanks[j]
			if not a.alive or not b.alive or a.air > 0.0 or b.air > 0.0 or a.haunt > 0.0 or b.haunt > 0.0:
				continue
			var gap := b.pos - a.pos
			var over: float = a.s.r + b.s.r - gap.length()
			if over <= 0.0:
				continue
			var n := gap.normalized() if gap != Vector2.ZERO else Vector2.RIGHT
			var av := a.vel.dot(n)
			var bv := -b.vel.dot(n)
			a.pos -= n * over / 2.0
			b.pos += n * over / 2.0
			if armed:
				_ram(a, b, av + (maxf(0.0, bv) if a.s.scorpion else 0.0), n)
				_ram(b, a, bv + (maxf(0.0, av) if b.s.scorpion else 0.0), -n)
				if potato == a:
					_pass_potato(b, a)
				elif potato == b:
					_pass_potato(a, b)


## Into a gap: it hurts, and you climb out where you last stood.
func _fall(p: Tank) -> void:
	_event(Ev.FALL, p.pos, p.c)
	p.vel = Vector2.ZERO
	p.pos = _floor_near(p.safe, p.s.r)
	_hurt(p, FALL_HURT, _pusher(p), Why.GAP)


## The frying pan of a starter hits tanks, not just bolts.
func _swing_pans() -> void:
	for p in tanks:
		if not p.s.bonk or not p.grounded() or p.bot and ph == Ph.LOBBY:  # there it would only chase people around
			continue
		for at in pans(p.pos, p.s.r, p.c, p.s.pan, t):
			for q in tanks:
				if q == p or t < q.bonk_t or not q.grounded() or q.ward > 0.0 or mates(p, q) or at.distance_to(q.pos) > PAN + q.s.r:
					continue
				q.bonk_t = t + BONK
				q.vel += p.pos.direction_to(q.pos) * BONK_THROW * (GIANT_TUG if q.c == boss else 1.0)
				_event(Ev.CLANG, at, p.c, 1)
				_event(Ev.HIT, q.pos, p.c, 0, q.c)
				_hurt(q, BONKED, p, Why.BONK)


func _take_off(p: Tank) -> void:
	if not p.s.itch_deep and (not p.itch_by or not p.itch_by.s.itch_deep):
		p.itch = 0.0
	if p.s.popper:
		_event(Ev.POP, p.pos, p.c)
		_ring(p, 6 * p.s.popper, 16.0)
	if p.s.decoy:
		_leave_twin(p)
	if p.s.shed:
		_plant(p)
	if p.s.axel and p.ground == Rink.SKATES:
		_spin_up(p)


func _ram(a: Tank, b: Tank, v: float, n: Vector2) -> void:
	if a.s.ram <= 0.0 or a.ram_t > 0.0 or v < 90.0 or not a.alive or not b.alive:
		return
	a.ram_t = 0.7
	b.vel += n * (180.0 if a.s.bump else 900.0 if has("bumper") else 520.0)
	_event(Ev.HIT, b.pos, a.c, 1, b.c)
	if b.ward > 0.0:
		return
	if a.s.bump and not mates(a, b):
		b.slow = maxf(b.slow, a.s.bump)
		b.hop_cd = maxf(b.hop_cd, a.s.bump)
		_event(Ev.SQUASH, b.pos, b.c)
	_hurt(b, a.s.ram * _share(b, a), a, Why.with(Why.RAM, "Scorpion Tank") if a.s.scorpion else Why.with(Why.RAM, "Count Truckula") if a.s.drain else Why.RAM)
	if a.s.drain and a.alive and not mates(a, b):
		a.hp = minf(a.s.hp, a.hp + a.s.ram)


func _land(p: Tank, armed: bool) -> void:
	p.landed = false
	_event(Ev.LAND, p.pos, p.c)
	if not armed:
		return
	if p.s.truck:
		rink.paint(p.pos, map, Rink.SPLAT)
	if balls:
		_stomp_balls(p)
	for q in tanks:
		if q == p or not q.alive or q.air > 0.0 or q.ward > 0.0 or p.pos.distance_to(q.pos) > p.s.r + q.s.r + 22.0:
			continue
		q.vel += p.pos.direction_to(q.pos) * 420.0
		var bounce: int = q.puff if p.s.bouncy_castle and not mates(p, q) else 0
		if not mates(p, q):
			p.tally.stomps += 1
		_event(Ev.HIT, q.pos, p.c)
		_hurt(q, p.s.stomp * _share(q, p) + BOING * bounce, p, Why.with(Why.STOMP, "Bouncy Castle") if bounce else Why.with(Why.STOMP, "Angry Hornet") if p.s.hop_cd < 1.2 and p.s.stomp > 30.0 else Why.STOMP)
		if bounce:  # all the air comes out of it, and up you go
			_resize(q, 0)
			start_hop(p)
			_event(Ev.BOING, q.pos, p.c, bounce, q.c)
	if p.s.cannon:
		_event(Ev.SHOCK, p.pos, p.c, SHOCK)
		for q in tanks:
			if q != p and q.alive and q.air <= 0.0 and q.ward <= 0.0 and not mates(p, q) and p.pos.distance_to(q.pos) < SHOCK + q.s.r:
				q.vel += p.pos.direction_to(q.pos) * 900.0
		for b in bolts:
			if b.o != p and not mates(p, b.o) and b.pos.distance_to(p.pos) < SHOCK + b.r and not b.orbiting:
				_take_over(b, p, p.pos.direction_to(b.pos))
	if p.s.finale and t >= p.leap_t:  # not when Jumpy Springs threw it up, or every hit would answer with 18 bolts
		_ring(p, 12, 18.0)
	if p.s.soup:
		for i in 3:
			_drop_mine(p, _keep_in(p.pos + Vector2.from_angle(p.h + i * 2.1) * 55.0, 20.0, false), 0.35)
