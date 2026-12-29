class_name SimFloor
extends SimShed
## Ice Cream Truck: wherever it drives turns to ice and stays that way, see Rink. The truck skates on it and is slow anywhere else.
## Its teammates drive on it as on any floor. Enemies slide, and with a Hard Freeze they are stuck once they come to a stop.
## How the ice feels is in move_tank(), and what Two Scoops adds to hits is in _hurt().

const STOPS := 0.18          ## Seconds an enemy has to have stopped until it is frozen to the ice.
const SLOW := 45.0           ## Any slower than this counts as stopped.
const LOOSE := 1.0           ## Seconds before someone who broke free can be stuck again.
const SCOOP := 64.0          ## Radius of the ice a bolt leaves with Two Scoops.
const FROST := 210.0         ## How far around a ward freezes the floor with a Hard Freeze.
const SWEEP := 20.0          ## How far outside the tank a Triple Axel hits others, how hard, and how fast they leave.
const SWEPT := 10.0
const FLUNG := 750.0
const AXEL := 38.0           ## How far outside the tank a Triple Axel bats bolts away.


func _truck() -> Tank:
	for p in tanks:
		if p.s.get("truck", 0):
			return p
	return null


## Before everyone drives: what each tank is standing on.
func _feel_ground() -> void:
	var icy := not rink.bits.is_empty()  # also after the truck's player has left
	var truck := _truck() if icy else null
	for p in tanks:
		p.ground = _ground(p, truck, p.pos) if icy and p.grounded() else Rink.BARE
		if p.ground != Rink.SLIPS:
			p.stuck = false
		for d: Tank in p.doubles:
			d.ground = _ground(p, truck, d.pos) if icy and d.air <= 0.0 else Rink.BARE


func _ground(p: Tank, truck: Tank, at: Vector2) -> int:
	if not rink.has(at) or truck and p != truck and mates(p, truck):
		return Rink.BARE
	return Rink.SKATES if p == truck else Rink.SLIPS


## After everyone has driven.
func _freeze(dt: float) -> void:
	var truck := _truck()
	if not truck:
		return
	if truck.alive and truck.air <= 0.0:
		rink.follow(truck.pos, map)
	if truck.twirl:
		_twirl(truck)
	for p in tanks if truck.s.hard and truck.alive else []:
		if not p.grounded() or p.ground != Rink.SLIPS or p.stuck or p.ward > 0.0:
			p.still_t = minf(p.still_t, 0.0)
			continue
		p.still_t = p.still_t + dt if p.still_t < 0.0 or p.vel.length_squared() < SLOW * SLOW else 0.0
		if p.still_t > STOPS:
			p.still_t = -LOOSE
			p.stuck = true
			_event(Ev.STUCK, p.pos, p.c, truck.c)


## A hop that starts on its own ice.
func _spin_up(p: Tank) -> void:
	p.twirl = true
	_event(Ev.AXEL, p.pos, p.c)


## Two Scoops: ice where a bolt of the truck came to its end.
func _splat(b: Bolt) -> void:
	if b.o.s.scoop and b.o.s.truck and b.o.alive and not b.fake:
		rink.paint(b.pos, map, SCOOP)


func _twirl(p: Tank) -> void:
	if p.air <= 0.0 or not p.alive:
		p.twirl = false
		return
	for b in bolts:
		if b.o != p and not mates(b.o, p) and not b.orbiting and b.pos.distance_to(p.pos) < p.s.r + AXEL + b.r:
			_take_over(b, p, p.pos.direction_to(b.pos))
	for q in tanks:
		if q == p or t < q.bonk_t or not q.grounded() or q.haunt > 0.0 or q.ward > 0.0 or mates(p, q) or q.pos.distance_to(p.pos) > p.s.r + q.s.r + SWEEP:
			continue
		q.bonk_t = t + HOP_TIME
		q.vel += p.pos.direction_to(q.pos) * FLUNG
		_event(Ev.HIT, q.pos, p.c, 0, q.c)
		_hurt(q, SWEPT, p, Why.STOMP)
