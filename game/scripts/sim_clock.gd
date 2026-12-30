class_name SimClock
extends SimSub
## Grandfather Clock: its ward turns back time for itself alone, to where it was three seconds ago and the health it had then. A pale
## shade shows everyone where that is. Wounds, curses and slowness are undone with it. What it did in the meantime stays done.

const AGO := 3.0             ## Seconds.
const NOTE := 0.05           ## How often it takes down where it is.
const ARRIVED := 0.35        ## Seconds of ward after going back, or people would wait for it there.
const CUCKOO := {"dmg": 13.0, "bs": 340.0, "br": 10.0, "homing": 5.0, "ghost": 1, "bounce": 0, "life": 2.6, "kb": 160.0}
const CUCKOOS := 2
const TICKING := 0.55        ## Time Bomb: seconds until it goes off, how far it reaches and how hard it hits.
const BLAST_OUT := 125.0
const BLASTED := 34.0
const MENDS := 14.0          ## In a boss fight: what friends near where it arrives get back, and how near.
const MENDS_OUT := 150.0
const AGAIN_POWER := 0.75    ## Twice Upon a Time: how hard the casts are the second time.


## Every step: where it is, and how healthy. The oldest note is where a ward would take it.
func _note_past(p: Tank) -> void:
	if p.past.is_empty() or t - p.past[-1][0] >= NOTE:
		p.past.append([t, p.pos, p.hp, p.aim])
		while p.past.size() > 2 and t - p.past[1][0] >= AGO:
			p.past.pop_front()


func _turn_back(p: Tank) -> void:
	if p.past.is_empty():
		return
	var then: Array = p.past[0]
	var was := p.pos
	_event(Ev.REWIND, was, p.c)
	if p.s.twice:
		repeats.append({"o": p, "path": p.past, "did": p.did.filter(func(d): return d[0] >= then[0]), "t": then[0], "end": t, "pos": then[1], "aim": then[3]})
	if p.s.bomb:
		bombs.append({"o": p, "pos": was, "t": TICKING})
	p.pos = then[1]
	p.pos = _solid_ground(p)
	p.safe = p.pos
	p.vel = Vector2.ZERO
	p.air = 0.0
	p.hp = maxf(p.hp, minf(then[2], p.s.hp))
	p.slow = 0.0; p.ice = 0.0; p.held = 0.0; p.itch = 0.0; p.muddle = 0.0; p.sign = 0.0
	p.stuck = false
	p.trail_at = p.pos
	p.past = []
	p.did = []
	p.ward = ARRIVED
	p.ward_cd = p.s.ward_cd
	_event(Ev.REWIND, p.pos, p.c, 1)
	if Modes.boss_mode(mode):  # its job against a boss
		for q in tanks:
			if mates(p, q) and q.alive and q.haunt <= 0.0 and q.pos.distance_to(p.pos) < MENDS_OUT:
				q.hp = minf(q.s.hp, q.hp + MENDS)
				_event(Ev.HEAL, q.pos, q.c)
	if p.s.second_wind:
		p.zoom = maxf(p.zoom, p.s.second_wind)
		p.hurry = p.s.second_wind
		p.cd = 0.0
	if p.s.cuckoo:
		var prey := _prey(p, p.pos, 2000.0)
		var way := p.pos.angle_to_point(prey) if prey != Vector2.INF else p.aim
		for i in CUCKOOS:
			var a := way + (i - (CUCKOOS - 1) / 2.0) * 1.1
			var b := _bolt(p, p.pos + Vector2.from_angle(a) * (p.s.r + 8.0), a, _special("cuckoo", CUCKOO))
			b.kind = Kind.CUCKOO
			b.safe = true
			b.why = Why.CUCKOO
			bolts.append(b)
		_event(Ev.CUCKOO, p.pos, p.c)
	_ward_extras(p)


func _mind_clocks(dt: float) -> void:
	for p in tanks:
		if p.s.clock and p.alive:
			p.hurry -= dt
			if p.haunt <= 0.0:
				_note_past(p)
	for b in bombs:
		b.t -= dt
		if b.t <= 0.0:
			_explode(b.pos, BLAST_OUT, BLASTED, b.o, 0, Why.TIME)
	bombs = bombs.filter(func(b): return b.t > 0.0)
	for r in repeats:
		r.t += dt
		while r.path.size() > 1 and r.path[1][0] <= r.t:
			r.path.pop_front()
		r.pos = r.path[0][1]
		r.aim = r.path[0][3]
		while r.did and r.did[0][0] <= r.t:
			var d: Array = r.did.pop_front()
			if r.o.alive:
				_volley(r.o, d[1], d[2], d[3], AGAIN_POWER, false, d[4], 3)
	repeats = repeats.filter(func(r): return r.t < r.end and r.o.alive)


## For Twice Upon a Time.
func _cast(p: Tank) -> void:
	if p.s.twice:
		p.did.append([t, p.pos, p.aim, _wound(p), p.casts])
		while t - p.did[0][0] > AGO + 0.2:
			p.did.pop_front()
	super(p)
