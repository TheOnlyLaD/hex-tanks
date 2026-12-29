class_name LessonSim
extends Sim
## The practice round: the real rules, one idea at a time, against cardboard dummies. You can't lose or get stuck.
## coach.gd draws the prompts. To add a part, add it to Part, _enter() and _teach().

enum Part { DRIVE, CAST, WARD, HOP, PICK, TRY, DONE }

const ROOM := 18                                 ## Which map: an open middle with a wall above and below.
const RINGS: Array[Vector2] = [Vector2(620, 280), Vector2(700, 440)]
const RING_REACH := 46.0
const OFFER := ["split", "boom", "wheels"]       ## Upgrades you notice at once.
const REST := 0.7                                ## Seconds to enjoy a success before the next part.

var part := Part.DRIVE
var you: Tank
var dummies: Array[Tank] = []
var goal := Vector2.INF      ## Where the ring lies, or INF.
var rest := -1.0             ## Seconds left of a success, or -1.
var frozen := false          ## Time all but stops while a bolt is about to hit you, until you ward.
var spent := 0.0             ## Real seconds in this part.
var _rings := 0
var _shot_t := 0.0
var _hopped_from := Vector2.INF
var _landings := 0
var _heard := 0              # newest event already handled


## Nobody has anything here until they pick it.
func _init(first_to := 5) -> void:
	super(first_to)
	custom = Custom.plain()


func begin(player_name: String) -> void:
	you = add("me", player_name)
	for n in ["Dummy", "Dummy Jr"]:
		dummies.append(add(n, n))
	round_no = 1
	map = ROOM
	ph = Ph.FIGHT
	_place()
	you.pos = Vector2(410, 360)
	you.h = 0.0
	for d in dummies:
		d.alive = false
	_enter(Part.DRIVE)


func step(dt: float) -> void:
	spent += dt
	if part == Part.PICK:  # no clock: read the cards as long as you like
		t += dt
		events = events.filter(func(e): return t - e[7] < 0.6)
		if you.pick >= 0 and rest < 0.0:
			rest = 1.6
	else:
		clock = 0.0        # keeps the lava away
		you.hp = you.s.hp
		you.ward_cd = minf(you.ward_cd, 0.9)
		you.hop_cd = minf(you.hop_cd, 0.9)
		frozen = part == Part.WARD and rest < 0.0 and you.ward <= 0.0 and _incoming()
		if frozen:
			you.ward_cd = 0.0
		super(dt * (0.03 if frozen else 1.0))
		if ph != Ph.FIGHT:  # with every dummy down the rules think the round is over
			ph = Ph.FIGHT
			winner = -1
			for p in tanks:
				p.wins = 0
			events = events.filter(func(e): return e[1] != Ev.OVER)
		you.hp = maxf(you.hp, 1.0)
		if rest < 0.0:
			_teach(dt)
	if rest >= 0.0:
		rest -= dt
		if rest < 0.0:
			_enter(part + 1)


## You always survive a lesson, even your own fireballs.
func _hurt(p: Tank, d: float, by: Tank, why: int = Why.BOLT) -> void:
	super(p, minf(d, p.hp - 1.0) if p == you else d, by, why)


func _enter(next: int) -> void:
	part = next as Part
	rest = -1.0
	spent = 0.0
	goal = Vector2.INF
	_feud = {}             # so nobody is fizzled "again"
	_heard = _ev_id
	bolts.clear()
	match part:
		Part.DRIVE:
			goal = RINGS[0]
		Part.CAST:
			_stand(0, _facing(0.5), 45.0)
		Part.WARD:
			_stand(0, _facing(0.5), 45.0)
			dummies[0].s.merge({"bs": 230.0, "life": 7.0, "dmg": 10.0, "ghost": 1, "spread": 0.0}, true)
			_shot_t = 0.8
		Part.HOP:
			_landings = 0
			_hopped_from = Vector2.INF
		Part.PICK:
			ph = Ph.DRAFT
			tm = 0.0
			you.pick = -1
			you.offer = OFFER.map(func(c): return Cards.at(c))
			_event(Ev.OVER, Vector2.ZERO)
		Part.TRY:
			ph = Ph.FIGHT
			you.offer = []
			you.pick = -1
			you.s = Cards.stats(you.cards, rules)
			you.used_shots = you.shots
			you.used_wards = you.wards
			you.used_hops = you.hops
			for i in 2:
				_stand(i, _facing(i), 26.0)


func _teach(dt: float) -> void:
	var news := events.filter(func(e): return e[0] > _heard)
	_heard = _ev_id
	match part:
		Part.DRIVE:
			if you.pos.distance_to(goal) < RING_REACH:
				_rings += 1
				if _rings < RINGS.size():
					goal = RINGS[_rings]
				else:
					_well_done()
		Part.CAST, Part.TRY:
			if not dummies.any(func(d): return d.alive):
				_well_done()
		Part.WARD:
			if not dummies[0].alive:
				_well_done()
				return
			var back := bolts.filter(func(b): return b.o == you and b.s == dummies[0].s)
			for b in back:  # a warded shot always finds its way home
				b.vel = b.pos.direction_to(dummies[0].pos) * 700.0
				b.d = 999.0
			_shot_t -= 0.0 if frozen else dt
			if _shot_t <= 0.0 and back.is_empty():
				_shot_t = 2.6
				bolts = bolts.filter(func(b): return b.o != dummies[0])
				_volley(dummies[0], dummies[0].pos, dummies[0].want_aim, 0.0, 1.0, false, 1)
			dummies[0].want_aim = dummies[0].pos.angle_to_point(you.pos)
		Part.HOP:
			var wall: Rect2 = Maps.LIST[ROOM].solids[3]
			var middle := wall.get_center()
			goal = Vector2(middle.x, middle.y + (92.0 if you.pos.y < middle.y else -98.0)) if you.air <= 0.0 else goal
			for e in news:
				if e[1] == Ev.HOP and e[4] == you.c:
					_hopped_from = you.pos
				elif e[1] == Ev.LAND and e[4] == you.c:
					_landings += 1
					var over := (_hopped_from.y < middle.y) != (you.pos.y < middle.y) and absf(you.pos.x - middle.x) < wall.size.x / 2.0 + 30.0
					if over or _landings >= 4:  # four hops anywhere will do
						_well_done()
						return
		Part.DONE:  # the dummies keep coming back, for as long as you feel like it
			_shot_t -= dt
			if dummies.all(func(d): return d.alive):
				_shot_t = 1.5
			elif _shot_t <= 0.0:
				for i in 2:
					if not dummies[i].alive:
						_stand(i, _facing(i), 26.0)


func _well_done() -> void:
	rest = REST
	goal = Vector2.INF


func _incoming() -> bool:
	return bolts.any(func(b): return b.o != you and b.pos.distance_to(you.pos) < you.s.r + 58.0)


## A spot across from you on your side of the walls, so there is always a clear shot. `k` runs from 0, higher up, to 1.
func _facing(k: float) -> Vector2:
	var x := 860.0 if you.pos.x < W / 2.0 else 420.0
	if you.pos.y > 540.0:
		return Vector2(x, lerpf(605.0, 685.0, k))
	if you.pos.y < 180.0:
		return Vector2(x, lerpf(35.0, 115.0, k))
	return Vector2(x, lerpf(300.0, 420.0, k))


func _stand(i: int, at: Vector2, health: float) -> void:
	var d := dummies[i]
	d.s = Cards.stats([], [])
	d.s.hp = health
	d.hp = health
	d.alive = true
	d.pos = at
	d.vel = Vector2.ZERO
	d.h = at.angle_to_point(you.pos)
	d.aim = d.h
	d.want_aim = d.h
	_event(Ev.SWAP, at, d.c)
