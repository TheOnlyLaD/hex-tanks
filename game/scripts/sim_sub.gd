class_name SimSub
extends SimRail
## Submarine: its ward dives below the floor for as long as the button is held, and nothing up there can touch it. It is faster down
## there, and walls and gaps are no hurdle. Everyone sees its periscope. It can't cast until it is up again, and coming up hurts
## and throws whoever is above.
## A tank that is down has `deep` above 0. How it drives is in move_tank().

const DIP := 0.4             ## Seconds a dive takes at least.
const SURGE := 26.0          ## What coming up under a tank does to it, and how far around the submarine that reaches.
const SURGE_OUT := 26.0
const WASH := 95.0           ## How far around it others are swept away, and how fast.
const WASHED := 520.0
const BIGGER := 1.75         ## How much further both go with a Big Splash.
const SWIRL := 165.0         ## Whirlpool: how far it pulls, how hard, how long it stays.
const SWIRL_PULL := 1700.0
const SWIRL_STAYS := 2.4
const GRASP := 185.0         ## Release the Kraken: how far the tentacles get, what they do, and for how long they hold on.
const GRASPED := 8.0
const TORPEDO := {"dmg": 17.0, "bs": 430.0, "br": 9.0, "homing": 2.4, "ghost": 1, "bounce": 0, "life": 1.3, "kb": 260.0}
const TORPEDO_AGAIN := 0.42


## The buttons of a submarine, instead of a ward.
func _sail(p: Tank, dt: float) -> void:
	if p.deep > 0.0:
		p.used_wards = p.wards
		p.deep -= dt
		p.ward_cd = p.s.ward_cd
		if p.deep <= 0.0 or not p.hold and p.deep < p.s.sub - DIP:
			_come_up(p)
	elif p.wards > p.used_wards and p.air <= 0.0:
		p.used_wards = p.wards
		if p.ward_cd <= 0.0 and p.fumble <= 0.0 and p.haunt <= 0.0:
			p.deep = p.s.sub
			p.slow = 0.0; p.held = 0.0
			_event(Ev.DIVE, p.pos, p.c)
			if p.s.whirl:
				whirls.append({"pos": p.pos, "o": p, "t": SWIRL_STAYS})
			_ward_extras(p)


func _come_up(p: Tank) -> void:
	p.deep = 0.0
	p.cd = maxf(p.cd, 0.1)
	p.pos = _solid_ground(p)
	p.safe = p.pos
	p.shown = SHOWN
	var more := BIGGER if p.s.splash else 1.0
	_event(Ev.SURFACE, p.pos, p.c, roundi(WASH * more))
	for q in tanks:
		if q == p or not q.grounded() or q.ward > 0.0 or mates(p, q):
			continue
		var gap: float = q.pos.distance_to(p.pos) - p.s.r - q.s.r
		var way := p.pos.direction_to(q.pos) if q.pos != p.pos else Vector2.RIGHT
		if gap < SURGE_OUT * more:
			_event(Ev.HIT, q.pos, p.c, 0, q.c)
			if q.c != boss:
				_toss(q, way * 330.0)
			_hurt(q, SURGE, p, Why.SURGE)
		elif gap < WASH * more:
			q.vel += way * WASHED * (GIANT_TUG if q.c == boss else 1.0)
		if p.s.kraken and gap < GRASP and q.alive and q.c != boss:
			q.air = 0.0
			q.vel = Vector2.ZERO
			q.held = maxf(q.held, p.s.kraken)
			_event(Ev.GRAB, q.pos, p.c, q.c)
			_hurt(q, GRASPED, p, Why.KRAKEN)
	if p.s.splash:
		for b in bolts:
			if b.o != p and not mates(p, b.o) and not b.orbiting and b.pos.distance_to(p.pos) < WASH * more + p.s.r:
				_take_over(b, p, p.pos.direction_to(b.pos))


## Torpedo Tube: casts from below.
func _torpedo(p: Tank) -> void:
	p.used_shots = p.shots
	p.cd = TORPEDO_AGAIN
	for a in [-0.12, 0.12]:
		var b := _bolt(p, p.pos + Vector2.from_angle(p.aim + a) * p.s.r, p.aim + a, _special("torpedo", TORPEDO))
		b.kind = Kind.TORPEDO
		b.safe = true
		b.why = Why.TORPEDO
		bolts.append(b)
	_event(Ev.TORPEDO, p.pos + Vector2.from_angle(p.aim) * p.s.r, p.c)


func _mind_whirls(dt: float) -> void:
	for w in whirls:
		w.t -= dt
		for q in tanks:
			var far := q.pos.distance_to(w.pos)
			if q != w.o and q.grounded() and q.ward <= 0.0 and not mates(w.o, q) and far < SWIRL and far > 6.0:
				var way := q.pos.direction_to(w.pos)
				q.vel += (way * 0.9 + way.orthogonal() * 0.4) * SWIRL_PULL * dt * (GIANT_TUG if q.c == boss else 1.0)
	whirls = whirls.filter(func(w): return w.t > 0.0 and w.o.alive)
