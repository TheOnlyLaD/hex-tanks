class_name SimBolts
extends SimHarm
## Casting, and how bolts fly, bounce and strike.


func _cast(p: Tank) -> void:
	p.cd = p.s.rate * (0.6 if panicking(p) else 1.0)
	p.casts += 1
	var k := _wound(p)
	p.idle = 0.0
	var heal: bool = p.s.bless and p.casts % 4 == 0
	_volley(p, p.pos, p.aim, k, 1.0, heal, p.casts)
	for i in p.s.echo:
		echoes.append({"o": p, "pos": p.pos, "aim": p.aim, "k": k, "t": 0.6 * (i + 1) if p.s.echo < 3 else 0.28 * (i + 1), "heal": heal, "casts": p.casts})
	if has("recoil"):
		p.vel -= Vector2.from_angle(p.aim) * (100.0 if has("ice") else 330.0)  # on ice nothing stops you


## Every bolt of one cast: `k` is how far it was wound up, `power` multiplies its damage.
func _volley(p: Tank, from: Vector2, aim: float, k: float, power: float, heal: bool, casts: int) -> void:
	var s := p.s
	var dirs := [0.0]
	if s.disco:  # one always goes where you aim
		for i in 8:
			dirs.append(i * PI / 4.0 + fmod(casts * 0.16, PI / 4.0))
	else:
		for i in s.rear:
			dirs.append(PI + i * 0.3)
		for i in s.side:
			dirs.append(PI / 2.0 - i * 0.4)
			dirs.append(-PI / 2.0 + i * 0.4)
	for d in dirs:
		for i in s.n:
			var a: float = aim + d + (i - (s.n - 1) / 2.0) * 0.17 + randf_range(-s.spread, s.spread)
			var b := _bolt(p, from + Vector2.from_angle(a) * (s.r + 4.0), a, s)
			b.heal = heal
			b.safe = d != 0.0
			b.d *= power
			if k > 0.0:
				b.d *= lerpf(1.0, s.charge, k)
				b.r *= lerpf(1.0, s.charge_r, k)
				b.vel *= lerpf(1.0, 1.35, k)
			if s.wiggle:
				b.vel = b.vel.rotated(s.wiggle * (1.0 if b.id % 2 else -1.0))
			bolts.append(b)
	while bolts.size() > MAX_BOLTS:
		bolts.pop_front()
	_event(Ev.CAST, from + Vector2.from_angle(aim) * s.r * 1.6, p.c)


## The nearest thing `o` would shoot at from `at`: an enemy tank, or a cardboard twin of one. Vector2.INF if nothing is in reach.
func _prey(o: Tank, at: Vector2, reach: float) -> Vector2:
	var best := reach
	var out := Vector2.INF
	for q in tanks:
		if q.alive and q != o and not mates(o, q) and q.pos.distance_to(at) < best:
			best = q.pos.distance_to(at)
			out = q.pos
	for d in twins:
		if d.o != o and not mates(o, d.o) and d.pos.distance_to(at) < best:
			best = d.pos.distance_to(at)
			out = d.pos
	return out


func _hoot(p: Tank) -> void:
	var prey := _prey(p, p.pos, 560.0)
	if prey == Vector2.INF:
		return
	var a := p.pos.angle_to_point(prey) + randf_range(-0.07, 0.07)
	var b := _bolt(p, p.pos + Vector2.from_angle(a) * (p.s.r + 4.0), a, _plain)
	b.d = 13.0
	b.r *= 0.75
	bolts.append(b)
	_event(Ev.OWL, p.pos, p.c)


## A fizzled wizard's rock, aimed roughly at whoever got them.
func _sulk(p: Tank) -> void:
	if t < p.sore_t or not (p.bot or p.fire or p.shots > p.used_shots):
		return
	p.used_shots = p.shots
	p.sore_t = t + 2.4
	var foe := p.killer
	if not foe or not foe.alive or not tanks.has(foe):
		var left := tanks.filter(func(q): return q.alive and not mates(p, q))
		if left.is_empty():
			return
		foe = left.pick_random()
	var at := foe.pos + foe.vel * randf_range(0.0, 0.8) + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 60.0)
	meteors.append({"pos": at.clamp(Vector2(40, 40), Vector2(W - 40, H - 40)), "t": 1.2, "o": p})


func _steer(b: Bolt, to: Vector2, rate: float) -> void:
	b.vel = Vector2.from_angle(rotate_toward(b.vel.angle(), b.pos.angle_to_point(to), rate)) * b.vel.length()


func _move_bolts(dt: float) -> void:
	var out: Array[Bolt] = []
	var armed := ph == Ph.FIGHT
	_flags = {"wrap": has("wrap"), "hole": has("hole"), "crumble": has("crumble"), "return": has("return"), "wind": has("wind"), "sore": has("sore")}
	var magnets := tanks.filter(func(p): return p.alive and p.s.magnet > 0.0)
	_flags.magnets = magnets
	_flags.walls = live_walls(map, broken, t)
	_flags.wells = _flags.walls.filter(func(w): return w.pull > 0.0)
	_flags.fans = Maps.patches(map).filter(func(f): return f.kind == "fan")
	_flags.tubes = not Maps.tubes(map).is_empty()
	_flags.loose = bolts.filter(func(b): return not b.orbiting) if bolts.any(func(b): return b.s.orbit) else []
	for b in bolts:
		if _move_bolt(b, dt, armed, out):
			out.append(b)
	bolts = out
	bolts.append_array(_pending)
	_pending.clear()
	if armed and bolts.any(func(b): return b.s.hungry):
		_eat()
	if bolts.size() > MAX_BOLTS:
		bolts = bolts.slice(-MAX_BOLTS)


## Hungry bolts swallow enemy bolts they touch. Between two hungry ones, the stronger eats.
func _eat() -> void:
	var gone := {}
	for b in bolts:
		if b.meals >= 1 or not b.s.hungry or gone.has(b):
			continue
		for q in bolts:  # hundreds of pairs a step: the cheap checks come first
			if q.o == b.o or b.pos.distance_squared_to(q.pos) > (b.r + q.r) * (b.r + q.r) or gone.has(q) or mates(b.o, q.o) or (q.s.hungry and q.d > b.d):
				continue
			if b.meals >= 1:
				break
			b.meals += 1
			gone[q] = true
			b.d = minf(120.0, b.d + q.d * 0.2)
			b.r = minf(maxf(b.r, 22.0), b.r + 2.0)
			b.life += 0.3
			if b.s.buffet and b.o.alive:
				b.o.hp = minf(b.o.s.hp, b.o.hp + 3.0)
			_event(Ev.EAT, b.pos, b.o.c)
	if gone:
		bolts = bolts.filter(func(b): return not gone.has(b))


## A stuck bolt waits for an enemy. Returns whether it is still there.
func _wait_stuck(b: Bolt, armed: bool) -> bool:
	if armed:
		var prey := _prey(b.o, b.pos, 150.0)
		if prey != Vector2.INF:
			b.stuck = 2
			b.vel = b.pos.direction_to(prey) * maxf(420.0, b.s.bs)
			b.age = 0.0
			b.life = 0.55
			b.bounces = 0
			_event(Ev.LEAP, b.pos, b.o.c)
			return true
	if b.age < b.life:
		return true
	_event(Ev.FIZZ, b.pos, b.o.c)
	return false


func _stick(b: Bolt) -> void:
	b.stuck = 1
	b.vel = Vector2.ZERO
	b.age = 0.0
	b.life = b.s.stick_t
	_event(Ev.STICK, b.pos, b.o.c)
	var own := bolts.filter(func(q): return q.stuck == 1 and q.o == b.o)
	if own.size() > b.s.stick_n:
		own[0].age = 99.0


## Moves one bolt. Returns whether it is still flying. New bolts go in `born`.
func _move_bolt(b: Bolt, dt: float, armed: bool, born: Array[Bolt]) -> bool:
	var s := b.s
	b.age += dt
	if b.stuck == 1:
		return _wait_stuck(b, armed)
	if s.orbit and b.age > 0.2 and b.home == 0:
		return _orbit_bolt(b, dt, armed)
	if b.home > 0:
		_steer(b, b.o.pos, 7.0 * dt)
		if b.home == 1 and b.o.alive and b.pos.distance_to(b.o.pos) < b.o.s.r + 8.0:
			b.o.cd = minf(b.o.cd, 0.12)
			return false  # a caught boomerang is harmless
	elif s.homing > 0.0:
		var prey := _prey(b.o, b.pos, 2000.0 if s.snake else 420.0)
		if prey != Vector2.INF:
			_steer(b, prey, s.homing * dt)
	if b.home == 0 and b.stuck == 0:
		if s.steer and b.o.alive:
			b.vel = Vector2.from_angle(rotate_toward(b.vel.angle(), b.o.aim, s.steer * dt)) * b.vel.length()
		if s.wiggle:
			b.vel = b.vel.rotated(-s.wiggle * 11.0 * sin(b.age * 11.0) * dt * (1.0 if b.id % 2 else -1.0))
	if _flags.wind:
		b.vel += Vector2.from_angle(wind_angle(t)) * 300.0 * dt
	if armed:
		for p: Tank in _flags.magnets:
			if p == b.o or b.home > 0 or mates(p, b.o) or b.pos.distance_to(p.pos) > 105.0 + p.s.r or (p.pos - b.pos).dot(b.vel) <= 0.0:
				continue
			if p.s.policy and t > p.policy_t:
				p.policy_t = t + 2.2
				_take_over(b, p, b.pos.direction_to(b.o.pos))
				return true
			b.vel = Vector2.from_angle(rotate_toward(b.vel.angle(), p.pos.angle_to_point(b.pos), p.s.magnet * dt)) * b.vel.length()
	if _flags.hole:
		b.vel += (Vector2(W, H) / 2.0 - b.pos).limit_length(60.0) / 60.0 * 420.0 * dt
	for w: Maps.Solid in _flags.wells:  # planets bend bolts
		var to := w.a - b.pos
		var far := to.length()
		if far < w.reach and far > 1.0:
			b.vel = (b.vel + to / far * w.pull * (1.0 - 0.5 * far / w.reach) * dt).limit_length(maxf(b.vel.length(), 900.0))
	for f: Dictionary in _flags.fans:
		if f.box.has_point(b.pos):
			b.vel = (b.vel + f.push * Maps.FAN_BOLT * dt).limit_length(maxf(b.vel.length(), 900.0))
	if s.grow:
		b.r = maxf(b.r, minf(s.max_r, b.r + s.grow_rate * s.grow * dt))
		b.d += 15.0 * s.grow * dt
	if b.gen < s.split and b.age > 0.32 and b.home == 0 and b.stuck == 0:
		for i in s.fan:
			var c := b.copy()
			c.id = _next_bolt()
			c.gen += 1
			c.age = 0.0
			c.d *= 0.55
			c.r = maxf(4.0, c.r * 0.8)
			c.vel = b.vel.rotated((i - (s.fan - 1) / 2.0) * 0.32)
			born.append(c)
		return false
	if s.ret and b.home == 0 and b.stuck == 0 and b.age > 0.8:
		b.home = 1
		b.d *= 1.6
		b.life += 1.4
		b.vel = -b.vel

	var dead := false
	var ghost: bool = s.ghost or b.home > 0
	for ax in 2:
		var size := W if ax == 0 else H
		var bounced := false
		b.pos[ax] += b.vel[ax] * dt
		if b.pos[ax] < b.r or b.pos[ax] > size - b.r:
			if _flags.wrap:
				b.pos[ax] = fposmod(b.pos[ax], size)
			else:
				b.pos[ax] = clampf(b.pos[ax], b.r, size - b.r)
				b.vel[ax] = -b.vel[ax]
				bounced = true
		if not ghost:
			for w: Maps.Solid in _flags.walls:
				if w.is_round or w.moves or broken >> w.i & 1 or not w.touches(b.pos, b.r):
					continue
				b.pos[ax] -= b.vel[ax] * dt
				b.vel[ax] = -b.vel[ax]
				bounced = true
				_chip(w)
				break
		if bounced and b.home == 0 and _bounce(b):
			dead = true
	if not ghost:
		for w: Maps.Solid in _flags.walls:  # round and moving things push a bolt out along the shortest way
			if not (w.is_round or w.moves) or broken >> w.i & 1:
				continue
			var out := w.push(b.pos, b.r)
			if out == Vector2.ZERO:
				continue
			b.pos = (b.pos + out).clamp(Vector2(b.r, b.r), Vector2(W - b.r, H - b.r))
			var n := out.normalized()
			if b.vel.dot(n) >= 0.0:
				continue
			b.vel = b.vel.bounce(n)
			if w.bumper:  # a free bounce, and a faster bolt
				b.vel = b.vel.limit_length(760.0) * 1.2
				b.hot = not b.safe and not s.pinball
				_event(Ev.BUMP, b.pos, b.o.c, 1)
			else:
				_chip(w)
				if _bounce(b):
					dead = true
		if _flags.tubes:
			var exit := Maps.way_out(map, b.pos)
			if exit:
				b.pos = exit.at + exit.out * (Maps.TUBE + b.r + 4.0)
				b.vel = exit.out.rotated(randf_range(-0.12, 0.12)) * b.vel.length()
				b.hot = not b.safe and not s.pinball
				_event(Ev.TUBE, b.pos, b.o.c, 1)
	if b.age > b.life:
		dead = true

	if armed:
		for p in tanks:
			if not p.alive or p.air > 0.0 or (p == b.o and not b.hot):
				continue
			var gap := b.pos - p.pos
			var d := gap.length()
			if p.ward > 0.0 and d < p.s.r + 20.0 + b.r:
				if b.o == p and b.home == 0:
					continue
				var n := gap / d if d > 0.0 else Vector2.RIGHT
				b.pos = p.pos + n * (p.s.r + 22.0 + b.r)
				_take_over(b, p, n)
				if p.s.mirror:
					for a in [-0.35, 0.35]:
						var c := b.copy()
						c.id = _next_bolt()
						c.vel = b.vel.rotated(a)
						c.stuck = b.stuck
						born.append(c)
				return true
			if d < p.s.r + b.r:
				_strike(b, p)
				return false
		for d in twins:
			if d.o != b.o and not mates(d.o, b.o) and d.pos.distance_to(b.pos) < 20.0 + b.r:
				_pop_twin(d)
				return false
	if not dead:
		return true
	if s.sticky and b.stuck == 0 and b.home == 0 and armed:
		_stick(b)
		return true
	if armed:
		b.o.tally.miss += 1
	if s.boom > 0.0 and armed:
		_explode(b.pos, s.boom, b.d * 0.8, b.o, s.freeze)
	else:
		_event(Ev.FIZZ, b.pos, b.o.c)
	if _flags["return"] and not b.safe and b.home == 0 and b.o.alive and armed:
		var speed := b.vel.length() * 0.7
		b.home = 2
		b.hot = true
		b.age = 0.0
		b.life = 2.0
		b.d *= 0.5
		b.vel = b.pos.direction_to(b.o.pos) * speed
		return true
	return false


## A bolt hit something hard. Returns whether that was one time too many.
func _bounce(b: Bolt) -> bool:
	b.hot = not b.safe and not b.s.pinball
	if b.s.pinball and b.d < 90.0:
		b.d *= 1.4
		b.vel *= 1.14
		b.r = minf(16.0, b.r * 1.14)
	b.bounces -= 1
	if b.bounces < 0:
		return true
	_event(Ev.TICK, b.pos, b.o.c)
	return false


## A bolt hit this wall. Soft ones break after a few hits, and all of them do under Cheap Walls.
func _chip(w: Maps.Solid) -> void:
	if w.bumper or w.tunnel or w.train or not (w.soft or _flags.crumble):
		return
	var full: int = mini(w.soft, Maps.SOFT) if w.soft and _flags.crumble else (w.soft if w.soft else Maps.SOFT)
	wall_hp[w.i] = wall_hp.get(w.i, full) - 1
	if wall_hp[w.i] <= 0:
		broken |= 1 << w.i
		_event(Ev.WALL, w.middle(), w.i)


func _orbit_bolt(b: Bolt, dt: float, armed: bool) -> bool:
	if not b.orbiting:
		b.orbiting = true
		b.orbit = b.o.pos.angle_to_point(b.pos)
		b.orbit_r = 92.0 + b.id % 3 * 17.0
		b.life = 4.0
		var own := bolts.filter(func(q): return q.orbiting and q.o == b.o)
		if own.size() > 9:
			own[0].age = 99.0
	if not b.o.alive or b.age > b.life:
		_event(Ev.FIZZ, b.pos, b.o.c)
		return false
	b.orbit += 4.4 * dt
	b.pos = b.o.pos + Vector2.from_angle(b.orbit) * (b.orbit_r + b.age * 20.0)
	for q: Bolt in _flags.loose:  # the ring eats other wizards' bolts
		if q.o != b.o and q.pos.distance_squared_to(b.pos) < (q.r + b.r + 6.0) * (q.r + b.r + 6.0) and not q.orbiting and q.age < q.life and not mates(q.o, b.o):
			q.age = 99.0
			_event(Ev.FIZZ, b.pos, b.o.c)
			return false
	b.vel = Vector2.from_angle(b.orbit + PI / 2.0) * 400.0
	if armed:
		for p in tanks:
			if p == b.o or mates(p, b.o) or not p.alive or p.air > 0.0 or p.pos.distance_to(b.pos) > p.s.r + b.r + (20.0 if p.ward > 0.0 else 0.0):
				continue
			if p.ward > 0.0:
				_event(Ev.FIZZ, b.pos, b.o.c)
			else:
				_strike(b, p)
			return false
	return true


func _strike(b: Bolt, p: Tank) -> void:
	var s := b.s
	var foe := p != b.o and not mates(p, b.o)
	if b.heal and s.unholy and foe:
		_event(Ev.HIT, p.pos, b.o.c)
		_hurt(p, b.d * 1.5, b.o)
		b.o.hp = minf(b.o.s.hp, b.o.hp + b.d * 0.6)
		return
	if b.heal:
		if foe:
			b.o.tally.healed += 1
		p.hp = minf(p.s.hp, p.hp + b.d)
		_event(Ev.HEAL, p.pos, p.c)
		return
	if s.hook and foe and b.o.alive:  # never so hard that the tank flies past you
		var grip := 1.3 if has("ice") else 12.0
		p.vel += p.pos.direction_to(b.o.pos) * minf(s.hook, p.pos.distance_to(b.o.pos) * grip * (1.7 if s.scorpion else 0.85))
		p.vel += b.vel.normalized() * maxf(0.0, s.kb - 110.0) * 0.3
	else:
		p.vel += b.vel.normalized() * float(s.kb)
	if s.itch and foe:
		p.itch = 5.0 if s.itch_deep else 3.0
		p.itch_t = minf(p.itch_t, 0.5) if p.itch_t > 0.0 else 0.5
		p.itch_by = b.o
	p.slow = maxf(p.slow, s.slow)
	_event(Ev.HIT, b.pos, b.o.c)
	if s.boom > 0.0:
		_explode(b.pos, s.boom, b.d * 0.5, b.o, s.freeze)
	var k := _share(p, b.o)
	if p.s.ram > 20.0 and p.vel.length() > 90.0 and p.vel.normalized().dot(b.vel.normalized()) < -0.5:
		k *= 0.5  # the battering ram shields the front while driving
	_hurt(p, b.d * k, b.o)
	if foe and b.o.alive:
		b.o.hp = minf(b.o.s.hp, b.o.hp + b.d * s.vamp)
	if potato == b.o and foe:
		_pass_potato(p, b.o)
	if b.o.s.trade and foe and p.alive and b.o.alive and t > b.o.trade_t and ph == Ph.FIGHT:
		b.o.trade_t = t + 1.2
		var mine := b.o.pos
		b.o.pos = p.pos
		p.pos = mine
		for q: Tank in [p, b.o]:
			q.air = 0.0
			_event(Ev.SWAP, q.pos, q.c)
		if b.o.s.trade_bomb:
			_drop_mine(b.o, p.pos, 0.45)
