class_name SimBolts
extends SimHarm
## Casting, and how bolts fly, bounce and strike.

const OOP := 1.5              ## How much harder a bolt hits that a teammate's ward has passed on.
const KIND := 0.6            ## How much of its damage a bolt heals under Friendlier Fire.
const RUBBER := 1.25          ## Rubber Walls: how much faster and harder each bounce makes a bolt.
const RUSH := 1800.0  ## A bolt that keeps speeding up stops at this.
const BURST := 0.075  ## Seconds between the bolts of one burst.
const MOST_STUCK := 4  ## Bolts on the pans of a Fridge Magnet.
const CHILL := 70.0   ## How close a Cold Front bolt has to pass.
const FAME_REACH := 420.0  ## How near a famous tank bolts notice it, and how fast they turn toward it, in radians a second.
const FAME_TURN := 1.5
const OWES := 3.0           ## Seconds a tank that owes a Loan Shark has to hit somebody.
const SUGAR := 0.55         ## How much shorter the wait between casts is with a Sugar Rush.
const DOORS: Array[float] = [1.0, 0.5, 0.35, 0.1]  ## How much of the back 1, 2 and 3 Oven Doors cover, as a cosine,
const DOORS_AGAIN := 0.6    ## and seconds until one pair takes another bolt.
const HOTTER := 1.3         ## How much harder a bolt hits that went through an oven.
const BATTED := 0.5         ## How much of its damage a bolt keeps that a frying pan bats away.
const SERVED := 1.2         ## The same for a full kitchen. A second pan on top, and it won 61 of 100 rounds with four tanks.
const CRAWL := 0.4          ## A Wrong Magnet: how fast enemy bolts still are near it, up to where, and how much further with each copy.
const CRAWL_OUT := 150.0
const CRAWL_MORE := 50.0
const POLICY := 5.0         ## Seconds until a Return Policy sends another bolt back.
const ARC := 0.9          ## Side Wands: how far to the side the bolts start, in radians, and how far ahead they meet.
const MEET := 360.0
const GUSTY := 1700.0       ## How hard a gust pulls at bolts.
const CROWD := 20           ## A tank with more bolts than this in the air loses the ones that have flown a while sooner.
const DICE: Array[float] = [0.25, 0.5, 0.8, 1.1, 1.5, 2.9]
const BLADE := 0.8          ## How wide a bulldozer's blade is: the cosine of the angle it still covers. A boss's is narrower.
const BOSS_BLADE := 0.85
const SHIELD_ARC := 0.5       ## How wide a castle's shield is, in the same way, and with a Big Umbrella.
const UMBRELLA_ARC := -0.4
const SOFT_BACK := 1.45     ## How much harder a bulldozer is hit from behind.
const FAKE := {"boom": 0.0, "sticky": 0, "ret": 0, "orbit": 0, "hungry": 0, "blower": 0, "chill": 0, "plough": 0}  ## What a fake bolt can't do.
const WEARY := 1.8           ## How much longer a ghost waits between casts.
const SQUARE := 32.0         ## For _near: the arena in squares.
const WIDE := 40
const TALL := 23
const MARGIN := 28.0         ## Bolts up to this size trust _near.
const RING := 340.0          ## Bolts further from a tank than this can't touch its ring within a step.

var _near := PackedByteArray()  # 1 where a wall is close


func _cast(p: Tank) -> void:
	wand_rests(p)
	p.casts += 1
	var k := _wound(p)
	p.idle = 0.0
	p.vanish = 0.0
	p.shown = SHOWN
	var heal: bool = p.s.bless and p.casts % 4 == 0
	var power := (3.0 if p.star else 1.0) * p.swell
	p.star = false
	if p.pay > 0.0:
		power *= p.s.payback * (0.8 if p.s.revenge else 1.0)
		if not p.s.revenge:
			p.pay = 0.0
	if p.s.trick > 1.0 and p.trick_t > 0.0:
		p.trick_t = 0.0
		power *= p.s.trick
	if p.s.stutter:
		power *= 0.46 if p.s.stutter < 5 else 0.31
		for i in p.s.stutter:
			echoes.append({"o": p, "live": true, "k": k, "t": 0.09 * (i + 1), "heal": heal, "casts": p.casts, "power": power})
	for i in p.s.volley:
		echoes.append({"o": p, "live": true, "k": k, "t": BURST * (i + 1), "heal": heal, "casts": p.casts, "power": power * (1.0 + 0.1 * (i + 1) if p.s.drums else 1.0)})
	var from := _casts_from(p)
	for c in from:
		_volley(p, c[0], c[1], k, power * c[2], heal, p.casts, c[3])
	if p.stuck_on:
		_fling(p)
	if p.s.rocks and (p.s.encore or p.casts % 3 == 0):
		var prey := _prey(p, p.pos, 900.0)
		if prey != Vector2.INF:
			if p.s.encore:  # and these know where you are going
				for q in tanks:
					if q.pos == prey:
						prey += q.vel * 0.5
			var at := prey + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 20.0 if p.s.encore else 45.0)
			meteors.append({"pos": at.clamp(Vector2(40, 40), Vector2(W - 40, H - 40)), "t": 0.8 if p.s.encore else 1.2, "o": p, "d": 36.0 if p.s.encore else 38.0})
	for i in p.s.echo:
		for c in from:
			echoes.append({"o": p, "pos": c[0], "aim": c[1], "k": k, "t": 0.6 * (i + 1) if p.s.echo < 3 else 0.28 * (i + 1), "heal": heal, "casts": p.casts, "power": 0.5 * p.swell * c[2], "flower": c[3]})
	if has("recoil"):
		recoil(p, has("ice"))


## How long the wand rests after a cast. A guest counts this for its own tank too, to know when a Big Recoil throws it back.
static func wand_rests(p: Tank) -> void:
	if p.s.rev:
		p.rev = minf(1.0, p.rev + 0.08) if p.idle < p.s.rate + 0.25 else 0.0
	p.cd = p.s.rate * (0.6 if panicking(p) else WEARY if p.haunt > 0.0 else 1.0) * (1.0 - 0.5 * p.rev) * (SUGAR if p.s.sugar and p.zoom > 0.0 or p.hurry > 0.0 else 1.0)


static func recoil(p: Tank, ice: bool) -> void:
	p.vel -= Vector2.from_angle(p.aim) * (100.0 if ice else 330.0)  # on ice nothing stops you


## Where the `i`th bolt sticks to a tank's pans.
func _on_pan(p: Tank, i: int) -> Vector2:
	var at := pans(p.pos, p.s.r, p.c, p.s.pan, t)
	return at[i % at.size()] + Vector2.from_angle(i * 2.1) * 7.0


## Everything on the pans of a Fridge Magnet flies off to where the tank aims.
func _fling(p: Tank) -> void:
	for i in p.stuck_on.size():
		var from := _on_pan(p, i)
		var b := _bolt(p, from, from.angle_to_point(p.pos + Vector2.from_angle(p.aim) * 420.0), _plain)
		b.d = p.stuck_on[i]
		b.safe = true
		bolts.append(b)
	_event(Ev.FLING, p.pos, p.c, p.stuck_on.size())
	p.stuck_on.clear()


## Where a cast of `p` starts and which way it goes: [place, direction, share of the damage, whether it is a flower]. In sim_shed.gd.
func _casts_from(p: Tank) -> Array:
	return [[p.pos, p.aim, 1.0, 0]]


## In sim_rail.gd.
func _hits_wagon(_b: Bolt) -> bool:
	return false


## In sim_shed.gd.
func _wilt(_f: Dictionary) -> void:
	pass


## Every bolt of one cast: `k` is how far it was wound up, `power` multiplies its damage. `flower` is 1 if a flower casts it, 2 for a wagon, 3 for a clock's shade.
func _volley(p: Tank, from: Vector2, aim: float, k: float, power: float, heal: bool, casts: int, flower := 0) -> void:
	var s := p.s
	var rim: float = 14.0 if flower else s.r
	if s.double:
		if randf() < 0.5:
			_event(Ev.FIZZ, from + Vector2.from_angle(aim) * rim * 1.6, p.c)
			return
		power *= 2.7
	elif s.dice:
		power *= DICE.pick_random()
	var count: int = s.n
	var apart := 0.17
	if s.shotgun:
		count += 8 if s.sand else 4
		apart = 0.075 if s.sand else 0.12
		power *= 0.23 if s.sand else 0.31
	var dirs := [0.0]
	if s.disco:  # one always goes where you aim
		for i in 8:
			dirs.append(i * PI / 4.0 + fmod(casts * 0.16, PI / 4.0))
	else:
		for i in s.rear:
			dirs.append(PI + i * 0.3)
		for i in s.side:
			dirs.append(ARC + i * 0.35)
			dirs.append(-ARC - i * 0.35)
	for d in dirs:
		for i in count:
			var a: float = aim + d + (i - (count - 1) / 2.0) * apart + randf_range(-s.spread, s.spread)
			var b := _bolt(p, from + Vector2.from_angle(a) * (rim + 4.0), a, s)
			if p.puff and has("big"):
				b.r *= s.r / p.size
			b.heal = heal
			b.safe = d != 0.0
			b.d *= power
			if flower == 1:
				b.why = Why.FLOWER
			if s.dice or power >= 1.9:  # you can see how hard it will hit
				b.r *= clampf(sqrt(power), 0.5, 1.8)
			if s.shotgun:
				b.r *= 0.8
				b.life *= 0.34
			if s.sniper and p.sit > SIT:
				b.vel *= 2.0
				b.d *= 1.2
			if k > 0.0:
				b.d *= lerpf(1.0, s.charge, k)
				b.r *= lerpf(1.0, s.charge_r, k)
				b.vel *= lerpf(1.0, 1.35, k)
			if s.side and not s.disco and absf(d) < 2.0 and d != 0.0:  # round an arc that ends where you aim
				b.bend = -2.0 * b.vel.length() * sin(d) / MEET
				b.bend_t = absf(2.0 * d / b.bend)
			if s.wiggle:
				b.vel = b.vel.rotated(s.wiggle * (1.0 if b.id % 2 else -1.0))
			bolts.append(b)
			for q: Tank in p.doubles:
				bolts.append(_fake(p, b, q, from, aim))
	if bolts.size() > most_bolts:
		_thin_out()
	_event(Ev.CAST, from + Vector2.from_angle(aim) * rim * 1.6, p.c, flower)
	for q: Tank in p.doubles:
		_event(Ev.CAST, q.pos + Vector2.from_angle(q.aim) * s.r * 1.6, p.c)


## The same bolt, coming from a double instead. All show.
func _fake(p: Tank, b: Bolt, double: Tank, from: Vector2, aim: float) -> Bolt:
	if p.fake.is_empty():
		p.fake = p.s.duplicate()
		p.fake.merge(FAKE, true)
	var turn := double.aim - aim
	var c := b.copy()
	c.id = _next_bolt()
	c.fake = true
	c.d = 0.0
	c.s = p.fake
	c.pos = double.pos + (b.pos - from).rotated(turn)
	c.vel = b.vel.rotated(turn)
	return c


## Whether `p`'s Oven Doors are in the way of something at `gap` from it. Bosses leave them open.
func shut(p: Tank, gap: Vector2) -> bool:
	return t >= p.doors_t and p.c != boss and Vector2.from_angle(p.h).dot(gap.normalized()) < -DOORS[mini(p.s.doors, DOORS.size() - 1)]


## Whether `p`'s blade is in the way of something at `gap` from it.
func blocks(p: Tank, gap: Vector2) -> bool:
	return p.s.dozer > 0 and Vector2.from_angle(p.h).dot(gap.normalized()) > (BOSS_BLADE if p.c == boss else BLADE)


## The same for the shield a castle holds up.
func guards(p: Tank, gap: Vector2) -> bool:
	return p.guard and Vector2.from_angle(p.aim).dot(gap.normalized()) > (BOSS_BLADE if p.c == boss else UMBRELLA_ARC if p.s.umbrella else SHIELD_ARC)


## In sim_hunt.gd.
func _push_snow(_b: Bolt, _by: Bolt) -> void:
	pass


func _cuts(_b: Bolt, _p: Tank) -> bool:
	return false


## In sim_castle.gd.
func _catch(_b: Bolt, _p: Tank, _born: Array[Bolt]) -> bool:
	return false


## The nearest thing `o` would shoot at from `at`: an enemy tank, or a cardboard twin of one. Vector2.INF if nothing is in reach.
func _prey(o: Tank, at: Vector2, reach: float) -> Vector2:
	var best := reach
	var out := Vector2.INF
	for q in tanks:
		if q.alive and q != o and not mates(o, q) and q.pos.distance_to(at) < best and not unseen(q, at):
			best = q.pos.distance_to(at)
			out = q.pos
		for d: Tank in q.doubles if q != o and not mates(o, q) and not hidden(q) else []:
			if d.pos.distance_to(at) < best:
				best = d.pos.distance_to(at)
				out = d.pos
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
	var armed := ph in [Ph.FIGHT, Ph.LOBBY]  # in the lobby they hit too, but see _hurt()
	_flags = {"wrap": has("wrap"), "hole": has("hole"), "return": has("return"), "wind": has("wind"), "sore": has("sore"), "spin": has("spin"), "rubber": has("rubber")}
	var magnets := tanks.filter(func(p): return p.alive and p.s.magnet > 0.0)
	_flags.magnets = magnets
	_flags.famous = tanks.filter(func(p): return p.alive and p.fame > 0.0)
	_flags.pans = tanks.filter(func(p): return p.alive and p.s.pan > 0)
	_flags.walls = live_walls(map, broken, t)
	_flags.wells = _flags.walls.filter(func(w): return w.pull > 0.0)
	_note_walls(_flags.walls)
	_flags.fans = Maps.patches(map).filter(func(f): return f.kind == "fan")
	_flags.tubes = not Maps.tubes(map).is_empty()
	_flags.rings = {}
	_flags.tired = _tired()
	_flags.loose = bolts.filter(func(b): return not b.orbiting) if bolts.any(func(b): return b.s.orbit or b.orbiting) else []
	for b in bolts:
		if _move_bolt(b, dt * _crawl(b) if magnets and armed else dt, armed, out):
			out.append(b)
			continue
		if b.o.s.scoop and armed:
			_splat(b)
		if b.kind == Kind.BOULDER and b.o.s.rouser and armed:
			_shatter(b)
	bolts = out
	bolts.append_array(_pending)
	_pending.clear()
	if armed and bolts.any(func(b): return b.s.hungry or b.s.blower):
		_eat()
	_clash(dt, armed)
	if bolts.size() > most_bolts:
		_thin_out()


## Time runs slower for enemy bolts near a Wrong Magnet.
func _crawl(b: Bolt) -> float:
	for p: Tank in _flags.magnets:
		var reach: float = CRAWL_OUT + CRAWL_MORE * (p.s.magnet - 1.0)
		if p != b.o and b.kind != Kind.BALL and b.pos.distance_squared_to(p.pos) < reach * reach and not mates(p, b.o):
			return CRAWL
	return 1.0


## How much faster the older bolts of tanks with a CROWD of them run out. Late in a match most bolts in the air are strays, and with
## fewer of those people can see the ones that matter. New bolts fly as ever.
func _tired() -> Dictionary:
	var out := {}
	if bolts.size() > CROWD:
		for b in bolts:
			if b.stuck != 1 and not b.orbiting:
				out[b.o] = out.get(b.o, 0) + 1
		for p in out.keys():
			if out[p] > CROWD:
				out[p] = minf(2.5, (out[p] - CROWD) / 20.0)
			else:
				out.erase(p)
	return out


## The places of `list` from left to right, so that whoever looks for neighbours only has to look at a few. With hundreds of
## bolts, comparing each with every other one takes longer than the whole frame.
static func _left_to_right(list: Array[Bolt]) -> PackedInt64Array:
	var out := PackedInt64Array()
	out.resize(list.size())
	for i in list.size():
		out[i] = roundi((list[i].pos.x + 5000.0) * 64.0) << 16 | i
	out.sort()
	for i in out.size():
		out[i] &= 0xffff
	return out


## Marks the squares of the arena that are near a wall, so that most bolts needn't ask every wall whether they touch it.
func _note_walls(walls: Array) -> void:
	_near.resize(WIDE * TALL)
	_near.fill(0)
	for w: Maps.Solid in walls:
		var box := Rect2(w.a, Vector2.ZERO).expand(w.b).grow(w.r) if w.is_round else w.rect
		box = box.grow(MARGIN)
		for y in range(maxi(0, floori(box.position.y / SQUARE)), mini(TALL, floori(box.end.y / SQUARE) + 1)):
			for x in range(maxi(0, floori(box.position.x / SQUARE)), mini(WIDE, floori(box.end.x / SQUARE) + 1)):
				_near[y * WIDE + x] = 1


func _near_wall(b: Bolt) -> bool:
	return b.r > MARGIN or _near[clampi(floori(b.pos.y / SQUARE), 0, TALL - 1) * WIDE + clampi(floori(b.pos.x / SQUARE), 0, WIDE - 1)] == 1


func _near_spot(x: float, y: float) -> bool:
	return _near[clampi(floori(y / SQUARE), 0, TALL - 1) * WIDE + clampi(floori(x / SQUARE), 0, WIDE - 1)] == 1


## `ms` is how long a step takes on this computer. A slow one gets fewer bolts at once, instead of a game that stutters for everyone.
func keep_up(ms: float) -> void:
	if ms > 9.0 and bolts.size() > 100:
		most_bolts = maxi(100, bolts.size() * 19 / 20)
	elif ms < 6.0:
		most_bolts = mini(MAX_BOLTS, most_bolts + 1)


## Too many bolts: whoever has the most loses their oldest ones, so that one tank's stream doesn't take away everybody else's.
func _thin_out() -> void:
	var have := {}
	for b in bolts:
		have[b.o] = have.get(b.o, 0) + 1
	var lose := {}
	for i in bolts.size() - most_bolts:
		var most: Tank = have.keys()[0]
		for o in have:
			if have[o] > have[most]:
				most = o
		have[most] -= 1
		lose[most] = lose.get(most, 0) + 1
	var out: Array[Bolt] = []
	for b in bolts:
		if lose.get(b.o, 0) > 0 and b.kind != Kind.BALL:  # its tank couldn't throw another
			lose[b.o] -= 1
		else:
			out.append(b)
	bolts = out


## Hungry bolts swallow enemy bolts they touch. Between two hungry ones, the stronger eats. A Leaf Blower only blows them away.
func _eat() -> void:
	var gone := {}
	var order := _left_to_right(bolts)
	var xs := PackedFloat32Array()
	var big := 0.0
	for i in order:
		xs.append(bolts[i].pos.x)
		big = maxf(big, bolts[i].r)
	for b in bolts:
		if b.meals >= 1 or not (b.s.hungry or b.s.blower) or gone.has(b):
			continue
		var reach := b.r + big + 1.0
		for j in range(xs.bsearch(b.pos.x - reach), order.size()):
			if xs[j] > b.pos.x + reach:
				break
			var q := bolts[order[j]]
			if q.o == b.o or q.kind == Kind.BALL or b.pos.distance_squared_to(q.pos) > (b.r + q.r) * (b.r + q.r) or gone.has(q) or mates(b.o, q.o) or (q.s.hungry and q.d > b.d):
				continue
			b.meals += 1
			gone[q] = true
			if not b.s.hungry:
				_event(Ev.FIZZ, q.pos, q.o.c)
				break
			b.d = minf(120.0, b.d + q.d * 0.2)
			b.r = minf(maxf(b.r, 22.0), b.r + 2.0)
			b.life += 0.3
			if b.s.buffet and b.o.alive:
				b.o.hp = minf(b.o.s.hp, b.o.hp + 3.0)
			_event(Ev.EAT, b.pos, b.o.c)
			break
	if gone:
		bolts = bolts.filter(func(b): return not gone.has(b))


## Bolts of enemies knock each other out of the air. The stronger one flies on, weaker, if it was CLASH times as strong or more.
## Both damage and size count. One with `plough` is never stopped or weakened by one without.
## Ghosts pass through, and rings do their own blocking in _orbit_bolt.
func _clash(dt: float, armed: bool) -> void:
	var list: Array[Bolt] = []
	var sides := {}  # tank -> a number it shares with its teammates
	for b in bolts:
		if b.s.ghost or b.orbiting:
			continue
		list.append(b)
		if not sides.has(b.o):
			sides[b.o] = sides.size()
			for o in sides:
				if mates(o, b.o):
					sides[b.o] = sides[o]
	if sides.size() < 2:
		return
	var order := _left_to_right(list)
	var n := order.size()
	var at := PackedVector2Array()
	var side := PackedInt32Array()
	var big := 0.0
	var fast := Vector2.ZERO
	for i in order:
		var b := list[i]
		at.append(b.pos)
		side.append(sides[b.o])
		big = maxf(big, b.r)
		fast = fast.max(b.vel.abs())
	var gone := {}
	for i in n:
		var b := list[order[i]]
		if gone.has(b):
			continue
		var reach := (b.vel.abs() + fast) * dt + Vector2.ONE * (b.r + big)
		var from := at[i]
		var ours := side[i]
		for j in range(i + 1, n):
			var gap := at[j] - from
			if gap.x > reach.x:
				break
			if side[j] == ours or absf(gap.y) > reach.y:
				continue
			var q := list[order[j]]
			if gone.has(q):
				continue
			var step := (q.vel - b.vel) * dt  # fast ones would jump past each other: look at the closest they came in this step
			var back := clampf(gap.dot(step) / maxf(step.length_squared(), 0.001), 0.0, 1.0)
			if (gap - step * back).length_squared() > (b.r + q.r) * (b.r + q.r):
				continue
			if b.s.get("snow", 0) != q.s.get("snow", 0):  # a giant snowball swallows whatever hits it, see sim_hunt.gd
				var small := q if b.s.get("snow", 0) else b
				gone[small] = true
				_push_snow(b if small == q else q, small)
				if gone.has(b):
					break
				continue
			var ploughs: bool = b.s.get("plough", 0) != q.s.get("plough", 0)
			var weak := q if q.d * q.r <= b.d * b.r else b
			if ploughs:
				weak = q if b.s.get("plough", 0) else b
			var strong := b if weak == q else q
			var both := not ploughs and strong.d * strong.r < weak.d * weak.r * CLASH
			_event(Ev.FIZZ, (b.pos + q.pos) / 2.0, weak.o.c, 1, strong.o.c)
			gone[weak] = true
			_burst_early(weak, armed)
			if both:
				gone[strong] = true
				_burst_early(strong, armed)
			elif not ploughs:
				var left := 1.0 - weak.d * weak.r / maxf(strong.d * strong.r, 0.001)
				strong.d *= left
				strong.r = maxf(minf(strong.r, 4.0), strong.r * sqrt(left))
			if gone.has(b):
				break
	if gone:
		bolts = bolts.filter(func(b): return not gone.has(b))


## Exploding bolts also go off when another bolt stops them.
func _burst_early(b: Bolt, armed: bool) -> void:
	if armed and b.s.boom > 0.0:
		_explode(b.pos, b.s.boom, b.d * (0.6 + b.s.boom / 300.0), b.o, b.s.freeze)


## Rubble Rouser: a boulder falls apart into stones.
func _shatter(b: Bolt) -> void:
	var turn := randf() * TAU
	for i in b.o.s.rouser:
		var a: float = turn + i * TAU / b.o.s.rouser
		var c := _bolt(b.o, b.pos, a, _plain)
		c.vel *= 0.8
		c.d = 13.0
		c.life = 0.7
		c.safe = true
		c.why = Why.BOULDER
		_pending.append(c)


## In sim_class.gd.
func _swing(_b: Bolt, _dt: float, _armed: bool) -> bool:
	return false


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
	if b.kind == Kind.BALL:
		return _swing(b, dt, armed)
	if s.orbit and b.age > 0.2 and b.home == 0:
		return _orbit_bolt(b, dt, armed)
	if _flags.tired and b.age > maxf(0.6, b.life * 0.4) and _flags.tired.has(b.o):
		b.life -= dt * _flags.tired[b.o]
	if s.second:
		_think_again(b, dt)
	if b.home > 0:
		_steer(b, b.o.pos, 7.0 * dt)
		if s.ret and b.o.alive and b.pos.distance_to(b.o.pos) < b.o.s.r + 8.0:  # caught, also if a house rule sent it back
			b.o.cd = minf(b.o.cd, 0.12 + 0.15 * b.o.s.volley)
			return false
	elif s.homing > 0.0:
		var prey := b.mark.pos if b.mark and b.mark.alive and b.o != b.mark else _prey(b.o, b.pos, 2000.0 if s.snake else 420.0)
		if prey != Vector2.INF:
			_steer(b, prey, s.homing * dt)
	if s.rush and b.hang <= 0.0 and b.home == 0:
		b.vel += b.vel.normalized() * minf(s.bs * s.rush * dt, maxf(0.0, RUSH - b.vel.length()))
	if s.chill and armed:
		for q in tanks:
			if q.alive and q != b.o and not mates(q, b.o) and q.pos.distance_to(b.pos) < CHILL + q.s.r + b.r:
				q.slow = maxf(q.slow, 0.3)
	if b.home == 0 and b.stuck == 0:
		if s.steer and b.o.alive:
			b.vel = Vector2.from_angle(rotate_toward(b.vel.angle(), b.o.aim, s.steer * dt)) * b.vel.length()
			if s.parcel and b.d < s.dmg * 2.2:
				b.d += s.dmg * s.parcel * dt
				b.r = minf(b.r + 3.0 * dt, 24.0)
		if s.wiggle:
			b.vel = b.vel.rotated(-s.wiggle * 11.0 * sin(b.age * 11.0) * dt * (1.0 if b.id % 2 else -1.0))
		if b.bend_t > 0.0:
			b.vel = b.vel.rotated(b.bend * minf(dt, b.bend_t))
			b.bend_t -= dt
		for q: Tank in _flags.famous:
			var gap := q.pos - b.pos
			if q != b.o and not mates(q, b.o) and gap.length_squared() < FAME_REACH * FAME_REACH and gap.dot(b.vel) > 0.0:
				_steer(b, q.pos, FAME_TURN * dt)
				break
	if _flags.wind:
		b.vel += Vector2.from_angle(wind_angle(t)) * GUSTY * gust(t) * dt
	if armed:
		for p: Tank in _flags.magnets:
			if not (p.s.fridge or p.s.policy) or p == b.o or b.home > 0 or mates(p, b.o) or b.pos.distance_to(p.pos) > 105.0 + p.s.r or (p.pos - b.pos).dot(b.vel) <= 0.0:
				continue
			if p.s.fridge:  # its magnet is on the pans
				var pan := p.pos
				for at in pans(p.pos, p.s.r, p.c, p.s.pan, t):
					if pan == p.pos or at.distance_squared_to(b.pos) < pan.distance_squared_to(b.pos):
						pan = at
				_steer(b, pan, p.s.magnet * 5.0 * dt)  # twice as fast as it looks: it crawls here
			elif t > p.policy_t:
				p.policy_t = t + POLICY
				_take_over(b, p, b.pos.direction_to(b.o.pos))
				return true
	if _flags.spin and b.hang <= 0.0:
		b.vel += spin_at(b.pos) * 2.0 * dt
	if _flags.hole:
		var in_there := Vector2(W, H) / 2.0 - b.pos
		b.vel += in_there.limit_length(60.0) / 60.0 * 420.0 * dt
		if in_there.length_squared() < 400.0 and b.home == 0 and b.kind != Kind.BALL:  # swallowed: it comes out somewhere, as after a bounce
			b.vel = Vector2.from_angle(randf() * TAU) * maxf(b.vel.length(), 420.0)
			b.pos += in_there + b.vel.normalized() * HOLE_R
			if _bounce(b):
				_event(Ev.FIZZ, b.pos, b.o.c)
				return false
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
	if s.ret and b.home == 0 and b.stuck == 0 and b.hang <= 0.0 and b.age > 0.8:
		b.home = 1
		b.met = []
		b.d *= 1.6
		b.life += 1.4
		b.vel = -b.vel

	var dead := false
	var ghost: bool = s.ghost or b.home > 0
	var girth := minf(b.r, 14.0) if s.get("snow", 0) else b.r  # a giant snowball squeezes past walls
	var to := b.pos
	to.x += b.vel.x * dt
	to.y += b.vel.y * dt
	var clear := to.x >= girth and to.x <= W - girth and to.y >= girth and to.y <= H - girth and (ghost or girth <= MARGIN and not _near_spot(to.x, b.pos.y) and not _near_spot(to.x, to.y))
	if clear:  # most of the time nothing is in the way
		b.pos = to
	for ax in 0 if clear else 2:
		var size := W if ax == 0 else H
		var bounced := false
		b.pos[ax] += b.vel[ax] * dt
		if b.pos[ax] < girth or b.pos[ax] > size - girth:
			if _flags.wrap:
				b.pos[ax] = fposmod(b.pos[ax], size)
			else:
				b.pos[ax] = clampf(b.pos[ax], girth, size - girth)
				b.vel[ax] = -b.vel[ax]
				bounced = true
		if not ghost and _near_wall(b):
			for w: Maps.Solid in _flags.walls:
				if w.is_round or w.moves or broken >> w.i & 1 or not w.touches(b.pos, girth):
					continue
				b.pos[ax] -= b.vel[ax] * dt
				b.vel[ax] = -b.vel[ax]
				bounced = true
				_chip(w, b.o, b.fake, b.d)
				break
		if bounced and b.home == 0 and _bounce(b):
			dead = true
	if not ghost and not clear and _near_wall(b):
		for w: Maps.Solid in _flags.walls:  # round and moving things push a bolt out along the shortest way
			if not (w.is_round or w.moves) or broken >> w.i & 1:
				continue
			var out := w.push(b.pos, girth)
			if out == Vector2.ZERO:
				continue
			b.pos = (b.pos + out).clamp(Vector2(girth, girth), Vector2(W - girth, H - girth))
			var n := out.normalized()
			if b.vel.dot(n) >= 0.0:
				continue
			b.vel = b.vel.bounce(n)
			if w.bumper:  # a free bounce, and a faster bolt
				b.vel = b.vel.limit_length(760.0) * 1.2
				b.hot = not b.safe and not s.pinball
				_event(Ev.BUMP, b.pos, b.o.c, 1)
				if goal and not b.fake:
					goal_rang.append([w.i, b.o, b.d])
			else:
				_chip(w, b.o, b.fake, b.d)
				if _bounce(b):
					dead = true
	if _flags.tubes and not ghost:
		var exit := Maps.way_out(map, b.pos)
		if exit:
			b.pos = exit.at + exit.out * (Maps.TUBE + girth + 4.0)
			b.vel = exit.out.rotated(randf_range(-0.12, 0.12)) * b.vel.length()
			b.hot = not b.safe and not s.pinball
			_event(Ev.TUBE, b.pos, b.o.c, 1)
	if b.age > b.life:
		dead = true

	if armed:
		for p: Tank in _flags.pans:
			var near: float = p.s.r + PAN_OUT + PAN + b.r
			if p == b.o or p.out_of_reach() or b.pos.distance_squared_to(p.pos) > near * near or mates(p, b.o):
				continue
			for at in pans(p.pos, p.s.r, p.c, p.s.pan, t):
				if at.distance_squared_to(b.pos) > (PAN + b.r) * (PAN + b.r):
					continue
				if p.s.fridge and p.stuck_on.size() < MOST_STUCK and not b.fake and not b.heal:
					p.stuck_on.append(clampf(b.d, 8.0, 24.0))
					_event(Ev.CLING, at, p.c, p.stuck_on.size())
					return false
				_event(Ev.CLANG, at, p.c)
				if b.fake or b.d < 3.0:
					return false
				var caster := b.o
				_take_over(b, p, p.pos.direction_to(b.pos))
				b.vel = b.vel.limit_length(RUSH / 2.0)
				if p.s.kitchen and caster.alive and not unseen(caster, p.pos):
					b.vel = b.pos.direction_to(caster.pos) * b.vel.length()
				b.d *= SERVED if p.s.kitchen else BATTED
				return true
		for p in tanks:
			if not p.alive or p.out_of_reach() or (p == b.o and b.spares_caster()):
				continue
			var gap := b.pos - p.pos
			var d := gap.length()
			if d > p.s.r + b.r + 40.0:
				continue  # further than any blade, shield or ward reaches
			if p.s.dozer and d < p.s.r + 9.0 + b.r and p != b.o and not mates(p, b.o) and not b.heal and not s.get("plough", 0) and blocks(p, gap):
				_event(Ev.CLANG, b.pos, p.c)
				_burst_early(b, armed)
				return false
			if p.s.doors and d < p.s.r + 7.0 + b.r and p.ward <= 0.0 and p != b.o and not mates(p, b.o) and not b.heal and not b.fake and not s.get("plough", 0) and gap.dot(b.vel) < 0.0 and shut(p, gap):
				p.doors_t = t + DOORS_AGAIN / p.s.doors
				_event(Ev.CLANG, b.pos, p.c)
				b.id = _next_bolt()  # it comes out elsewhere, and nobody should see it slide through the tank
				b.pos = p.pos + Vector2.from_angle(p.aim) * (p.s.r + b.r + 4.0)
				_take_over(b, p, Vector2.from_angle(p.aim))
				b.d *= HOTTER
				b.r *= 1.15
				return true
			if p.guard and d < p.s.r + (32.0 if p.s.umbrella else 14.0) + b.r and p != b.o and not mates(p, b.o) and not b.heal and not s.get("plough", 0) and gap.dot(b.vel) < 0.0 and guards(p, gap):
				return _catch(b, p, born)
			if p.ward > 0.0 and d < p.s.r + 20.0 + b.r:
				if b.o == p and b.home == 0:
					continue
				var n := gap / d if d > 0.0 else Vector2.RIGHT
				b.pos = p.pos + n * (p.s.r + 22.0 + b.r)
				if mates(p, b.o) and not b.fake and b.oops < 2:  # passed on by a teammate it hits harder
					b.oops += 1
					b.d *= OOP
					b.r *= 1.2
					_event(Ev.OOP, b.pos, p.c)
				_take_over(b, p, n)
				_tip_hat(p)
				if p.s.mend:
					_mend(p)
				if p.s.mirror and b.mirrored < 2:  # two mirrors side by side would fill the arena
					b.mirrored += 1
					for a in [-0.35, 0.35]:
						var c := b.copy()
						c.id = _next_bolt()
						c.vel = b.vel.rotated(a)
						c.stuck = b.stuck
						born.append(c)
				return true
			if d < p.s.r + b.r and (s.wave or s.through and not b.orbiting):
				if not b.met.has(p):
					b.met.append(p)
					_strike(b, p)
			elif d < p.s.r + b.r:
				_strike(b, p)
				return false
		if b.fake:
			return not dead
		if balls and _hits_ball(b):
			_burst_early(b, armed)
			return false
		for p in tanks:
			if not p.doubles or p == b.o or mates(p, b.o):
				continue
			for d: Tank in p.doubles:
				if d.air > 0.0 or d.pos.distance_to(b.pos) > d.s.r + b.r:
					continue
				if d.ward > 0.0:
					_event(Ev.FIZZ, b.pos, b.o.c)
				else:
					_pop_double(p, d, b.o)
					_burst_early(b, armed)
				return false
		if _hits_wagon(b):
			_burst_early(b, armed)
			return false
		for d in twins:
			if d.o != b.o and not mates(d.o, b.o) and d.pos.distance_to(b.pos) < 20.0 + b.r:
				_pop_twin(d)
				return false
		for g in gnomes:
			if g.o != b.o and not mates(g.o, b.o) and g.pos.distance_to(b.pos) < 14.0 + b.r:
				g.t = -1.0
				return false
		for f in flowers:
			if f.up and f.o != b.o and not mates(f.o, b.o) and f.pos.distance_to(b.pos) < 14.0 + b.r:
				_wilt(f)
				_burst_early(b, armed)
				return false
	if not dead:
		return true
	if s.sticky and b.stuck == 0 and b.home == 0 and armed:
		_stick(b)
		return true
	if armed:
		b.o.tally.miss += 1
	if s.boom > 0.0 and armed:
		_explode(b.pos, s.boom, b.d * (0.6 + s.boom / 300.0), b.o, s.freeze)
	else:
		_event(Ev.FIZZ, b.pos, b.o.c)
	if _flags["return"] and not b.safe and b.home == 0 and b.o.alive and armed:
		var speed := maxf(200.0, b.vel.length() * 0.7)
		b.home = 2
		b.hot = true
		b.age = 0.0
		b.life = 2.0
		b.d *= 0.5
		b.vel = b.pos.direction_to(b.o.pos) * speed
		return true
	return false


## Second Thoughts: a bolt stops in mid-air, then darts at whoever is near, or carries on if nobody is.
func _think_again(b: Bolt, dt: float) -> void:
	if b.home > 0 or b.stuck:
		return
	if b.hang > 0.0:
		b.hang -= dt
		b.vel = Vector2.ZERO
		if b.hang > 0.0:
			return
		var prey := _prey(b.o, b.pos, 640.0)
		b.vel = b.keep
		b.turn_t = b.age
		if prey != Vector2.INF:
			b.vel = b.pos.direction_to(prey) * maxf(480.0, b.keep.length() * 1.1)
			_event(Ev.LEAP, b.pos, b.o.c)
	elif b.turns < b.s.second and b.age - b.turn_t > 0.36:
		b.turns += 1
		b.hang = 0.35
		b.keep = b.vel
		b.life += 0.7


## A bolt hit something hard. Returns whether that was one time too many.
func _bounce(b: Bolt) -> bool:
	b.bend_t = 0.0
	b.hot = not b.safe and not b.s.pinball
	if b.s.pinball and b.d < 90.0:
		b.d *= 1.4
		b.vel *= 1.14
		b.r = minf(16.0, b.r * 1.14)
	elif _flags.rubber and b.d < 90.0:
		b.d *= RUBBER
		b.vel = (b.vel * RUBBER).limit_length(maxf(b.vel.length(), 1100.0))
		b.r = minf(maxf(b.r, 14.0), b.r * 1.12)
	b.bounces -= 1
	b.rico += 1
	if b.bounces < 0:
		return true
	_event(Ev.TICK, b.pos, b.o.c)
	return false


## Big Head: a hit blows up whoever landed it, and lets some air out of whoever it hit.
func _swap_air(by: Tank, p: Tank) -> void:
	if by.alive and by.haunt <= 0.0 and by.puff < 3 and t >= by.big_t:
		by.big_t = t + 0.3  # a handful of bolts at once is one size
		_resize(by, by.puff + 1)
		_event(Ev.PUFF, by.pos, by.c, by.puff)
	if p.alive and p.puff > 0 and t >= p.small_t:
		p.small_t = t + 0.3
		_resize(p, p.puff - 1)


## A bolt hit this wall. Soft ones break after a few hits.
func _chip(w: Maps.Solid, by: Tank, fake := false, hard := 0.0) -> void:
	if goal and hard > 0.0 and not fake and not w.bell:
		goal_rang.append([w.i, by, hard])
	if w.keg:
		if not fake:
			_light(w.i, by)
		return
	if w.bell and t >= wall_hp.get(w.i, 0.0):  # it swings for a moment before it can be rung again
		var guns := Maps.guns(map, w.i)
		wall_hp[w.i] = t + (GUN_REST if guns else BELL_REST)
		for i: int in guns:
			fuses[i] = [t + GUN_WARN, by]
		for i: int in Maps.spec(map, w.i).get("doors", []):  # after a warning, which also lets guests hear of it in time
			if rising.has(i):
				rising.erase(i)
			else:
				rising[i] = t + DOOR_WARN
		_event(Ev.BELL, w.a, w.i, by.c)
		if goal and not fake:
			goal_rang.append([w.i, by, hard])
	if w.bumper or w.tunnel or w.train or not w.soft:
		return
	wall_hp[w.i] = wall_hp.get(w.i, w.soft) - 1
	if wall_hp[w.i] <= 0:
		broken |= 1 << w.i
		_event(Ev.WALL, w.middle(), w.i)


## Enemy bolts that this tank's ring could reach in this step, looked up once a step for the whole ring.
func _near_ring(p: Tank) -> Array[Bolt]:
	if not _flags.rings.has(p):
		var near: Array[Bolt] = []
		for q: Bolt in _flags.loose:
			var reach := RING + q.r
			if q.o != p and q.pos.distance_squared_to(p.pos) < reach * reach and not mates(q.o, p):
				near.append(q)
		_flags.rings[p] = near
	return _flags.rings[p]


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
	for q in _near_ring(b.o):  # the ring eats other wizards' bolts
		if q.pos.distance_squared_to(b.pos) < (q.r + b.r + 6.0) * (q.r + b.r + 6.0) and not q.orbiting and q.age < q.life:
			q.age = 99.0
			_event(Ev.FIZZ, b.pos, b.o.c)
			return false
	b.vel = Vector2.from_angle(b.orbit + PI / 2.0) * 400.0
	if armed and balls and not b.fake and _hits_ball(b):
		return false
	if armed:
		for p in tanks:
			if p == b.o or mates(p, b.o) or not p.alive or p.out_of_reach() or p.pos.distance_to(b.pos) > p.s.r + b.r + (20.0 if p.ward > 0.0 else 0.0):
				continue
			if p.ward > 0.0:
				_event(Ev.FIZZ, b.pos, b.o.c)
			else:
				_strike(b, p)
			return false
	return true


## What to say if this bolt finishes someone off.
func _cause(b: Bolt) -> int:
	if b.why:
		return b.why
	match b.kind:
		Kind.BOULDER: return Why.BOULDER
		Kind.BALL: return Why.SWING
		Kind.RABBIT: return Why.RABBIT
		Kind.SOUL: return Why.SOUL
	var s := b.s
	if s.wave:
		return Why.WAVE
	var why := Why.BACK if b.sent else Why.BOUNCE if b.rico else Why.BOLT
	if s.orbit and b.orbiting: return Why.with(why, "Ring of Ruin")
	if s.pinball and b.rico: return Why.with(why, "Pinball Wizard")
	if s.unholy and b.heal: return Why.with(why, "Unholy Water")
	if s.charge_r > 3.0 and b.r > s.br * 2.0: return Why.with(why, "The Big One")
	if s.grow_rate > 50.0 and b.r > 26.0: return Why.with(why, "Haunted Moon")
	if s.fan > 3 and b.gen: return Why.with(why, "Wasp Nest")
	if s.second > 2 and b.turns: return Why.with(why, "Overthinking")
	if s.ticket and b.vel.length() > 1000.0: return Why.with(why, "Speeding Ticket")
	if s.sand: return Why.with(why, "Pocket Sand")
	if s.snake: return Why.with(why, "Snake Charmer")
	if s.double: return Why.with(why, "Double or Nothing")
	return why


func _strike(b: Bolt, p: Tank) -> void:
	if b.fake:
		_event(Ev.FIZZ, b.pos, b.o.c)
		return
	if _cuts(b, p):
		return
	var s := b.s
	var foe := p != b.o and not mates(p, b.o)
	if b.heal and s.unholy and foe:
		_event(Ev.HIT, p.pos, b.o.c)
		_hurt(p, b.d * 1.3, b.o, _cause(b))
		b.o.hp = minf(b.o.s.hp, b.o.hp + b.d * 0.5)
		return
	if b.heal:
		if foe:
			b.o.tally.healed += 1
		p.hp = minf(p.s.hp, p.hp + b.d)
		_event(Ev.HEAL, p.pos, p.c)
		return
	if not foe and p != b.o and has("kind"):
		p.hp = minf(p.s.hp, p.hp + b.d * KIND)
		_event(Ev.HEAL, p.pos, p.c)
		return
	if s.hook and foe and b.o.alive:  # never so hard that the tank flies past you
		var grip := 1.3 if has("ice") else 12.0
		p.vel += p.pos.direction_to(b.o.pos) * minf(s.hook, p.pos.distance_to(b.o.pos) * grip * (1.7 if s.scorpion else 0.85))
		p.vel += b.vel.normalized() * maxf(0.0, s.kb - 110.0) * 0.3
	else:
		p.vel += b.vel.normalized() * float(s.kb) * (0.35 if s.shotgun else 1.0)
	if s.itch and foe:
		p.itch = 5.0 if s.itch_deep else 3.0
		p.itch_t = minf(p.itch_t, 0.5) if p.itch_t > 0.0 else 0.5
		p.itch_by = b.o
	p.slow = maxf(p.slow, s.slow)
	_event(Ev.HIT, b.pos, b.o.c, 3 if b.kind == Kind.BOULDER else 0, p.c)
	if s.boom > 0.0:
		_explode(b.pos, s.boom, b.d * (0.3 + s.boom / 300.0), b.o, s.freeze)
	var k := _share(p, b.o)
	if s.ticket:
		k *= clampf(b.vel.length() / 800.0, 1.0, 1.8)
	if p.s.ram > 20.0 and not p.s.dozer and p.vel.length() > 90.0 and p.vel.normalized().dot(b.vel.normalized()) < -0.5:
		k *= 0.5  # the battering ram shields the front while driving. A bulldozer has its blade for that
	if p.s.dozer and Vector2.from_angle(p.h).dot(p.pos.direction_to(b.pos)) < -0.4:
		k *= SOFT_BACK
	var living := b.o.haunt <= 0.0
	_hurt(p, b.d * k, b.o, _cause(b))
	if foe:
		if has("big"):
			_swap_air(b.o, p)
		_curse(p, b)
		if b.o.s.souls and living and not s.get("soul", 0):
			_pull_soul(b.o, p)
		elif s.get("soul", 0):
			_soul_hit(b.o, p, b.d * k)
	if foe and b.o.alive and p.alive:
		_mischief(b.o, p)
	if foe and b.o.alive:
		b.o.hp = minf(b.o.s.hp, b.o.hp + b.d * s.vamp)
		if b.o.s.lap:
			if b.o.zoom <= 0.0:
				_event(Ev.LAP, b.o.pos, b.o.c)
				if b.o.s.getaway:
					b.o.hop_cd = 0.0
			b.o.zoom = b.o.s.lap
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


func _mischief(_p: Tank, _q: Tank) -> void:
	pass  # in sim_party.gd


## What a hit leaves behind on whoever it hit.
func _curse(p: Tank, b: Bolt) -> void:
	var s := b.s
	if not p.alive:
		return
	if s.fame:
		if p.fame <= 0.0:
			_event(Ev.FAME, p.pos, p.c)
		p.fame = s.fame
		p.fame_by = b.o
	if b.o.s.shark:
		if p.owe <= 0.0:  # more hits don't give it more time
			_event(Ev.OWE, p.pos, p.c, b.o.c)
			p.owe = OWES
			p.owe_to = b.o
	if s.kick and p.sign <= 0.0:
		p.sign = s.kick
		_event(Ev.SIGN, p.pos, p.c)
	if s.muddle and t > p.muddle_t:
		p.muddle = s.muddle
		p.muddle_t = t + s.muddle + (1.8 if s.brain else 1.5)
		if s.brain:
			p.ice = maxf(p.ice, 1.1)
			p.muddle += 1.1
		_event(Ev.MUDDLE, p.pos, p.c)
	if s.fumble:
		if p.fumble <= 0.0:
			_event(Ev.FUMBLE, p.pos, p.c)
			if s.pocket:
				b.o.ward_cd = 0.0
				b.o.hop_cd = 0.0
		p.fumble = s.fumble
		p.ward_cd = maxf(p.ward_cd, s.fumble)
		ban_hops(p, s.fumble)
	if s.puff:
		p.puff_t = 4.0
		if p.puff < 3:
			_resize(p, mini(3, p.puff + s.puff))
			_event(Ev.PUFF, p.pos, p.c, p.puff)
			if p.puff == 3 and s.quiz:
				_resize(p, 0)
				_explode(p.pos, 80.0, 40.0, b.o, 0, Why.with(Why.BOOM, "Pop Quiz"))


## Windy Day: how much faster than between the last two updates a bolt will be on average over the next `lead` seconds. The updates
## were `since` seconds apart, the newest at `at`.
static func blown(at: float, since: float, lead: float) -> Vector2:
	var step := 1.0 / 60.0
	var fast := Vector2.ZERO
	var moved := Vector2.ZERO
	var when := at - since / 2.0
	while when < at + lead - 0.001:
		fast += Vector2.from_angle(wind_angle(when)) * GUSTY * gust(when) * step
		if when > at - 0.001:
			moved += fast * step
		when += step
	return moved / lead if lead > 0.0 else Vector2.ZERO
