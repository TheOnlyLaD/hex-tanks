class_name SimParty
extends SimThings
## What tanks do to each other besides shooting: stolen upgrades, swapped health, debts, fame, shared pain, picnics and ropes.
## Secret Santa is in sim.gd, with the other card picks.

const ROPE := 250.0          ## How far apart two tied tanks can be before the rope pulls.
const ROPE_PULL := 1.5       ## Speed for each unit it is stretched, up to TUG. That is a little less than a plain tank drives.
const TUG := 205.0
const BLANKET := 84.0        ## Radius of the picnic blanket.
const PICNIC := {"heal": 16.0, "stays": 14.0, "away": 4.0}  ## Health a second, and seconds it is laid out and packed up.
const PAIN := 300.0          ## How near company has to be to feel it.
const CRUMBS := 15.0         ## Health a thief gets from a tank that has nothing to steal.
const BOSS_SHARE := 60.0     ## The most health a swap takes from a boss.
const COIN := 0.35           ## Seconds between two signs that somebody pays.

var _aching := false         # pain is being shared: what that does isn't shared again


# --- after a hit ---

## `p` has hit `q`, which is still there.
func _mischief(p: Tank, q: Tank) -> void:
	if ph != Ph.FIGHT:
		return
	if p.s.steal and (p.robbed.is_empty() if p.s.steal == 1 else p.robbed.get(q.c, 0) < p.s.steal):
		_steal(p, q)
	if p.s.deal and not p.dealt:
		_swap_health(p, q)


## Takes one of `q`'s upgrades until the round is over. Never its starter, its class, or something that only works with that class.
func _steal(p: Tank, q: Tank) -> void:
	p.robbed[q.c] = p.robbed.get(q.c, 0) + 1
	var mine := Cards.held(p.cards, p.loan, p.loot, p.lost)
	var kept: int = q.cards[0] if Custom.began(custom, q.cards) else -1
	var from := Cards.held(q.cards, -1, q.loot, q.lost).filter(func(c):
		var card := Cards.LIST[c]
		return c != kept and not card.has("becomes") and not card.has("only") and mine.count(c) < (1 if card.get("once", false) else Cards.MAX_COPIES))
	if from.is_empty():
		_hurt(q, CRUMBS, p, Why.CRUMBS)
		_pay(p, q, CRUMBS)
		return
	var card: int = from.pick_random()
	if q.loot.has(card):
		q.loot.erase(card)
	else:
		q.lost.append(card)
	if p.lost.has(card):  # its own, stolen back
		p.lost.erase(card)
	else:
		p.loot.append(card)
	p.tally.stolen += 1
	_event(Ev.STEAL, q.pos, p.c, card, q.c)
	_change(p)
	_change(q)


## Brings a tank's stats in line with the cards it has now, in the middle of a round.
func _change(p: Tank) -> void:
	var was := p.s
	_dress(p)
	p.hp = clampf(p.hp + maxf(0.0, p.s.hp - was.hp), 1.0, p.s.hp)
	p.lives = maxi(0, p.lives + p.s.lives - was.lives)
	p.bubble = p.s.bubble > 0 and (p.bubble or not was.bubble)
	p.fake = {}
	if not p.s.fridge:  # its pan or its magnet is gone, and with it what stuck there
		p.stuck_on = []
	for d: Tank in p.doubles:
		d.s = p.s


## What was stolen goes back at the start of a round.
func _give_back(p: Tank) -> void:
	p.loot = []
	p.lost = []
	p.robbed = {}
	p.dealt = false


func _swap_health(p: Tank, q: Tank) -> void:
	var more := q.hp - p.hp
	if more < CRUMBS or q.haunt > 0.0 or p.haunt > 0.0:
		return
	if q.c == boss:
		more = minf(more, BOSS_SHARE)
	p.dealt = true
	p.hp = minf(p.s.hp, p.hp + more)
	q.hp -= more
	_event(Ev.DEAL, q.pos, p.c, q.c)


# --- after damage, whatever it came from ---

func _after_hurt(p: Tank, d: float, by: Tank) -> void:
	d = maxf(0.0, d + minf(0.0, p.hp))  # nobody pays for, or feels, more than the health that was left
	if by and by != p:
		if by.owe > 0.0 and d > 4.0 and not mates(by, p):
			by.owe = 0.0  # nothing left to pay
		if p.fame > 0.0 and p.fame_by and p.fame_by.s.agent:
			_pay(p.fame_by, by, d * p.fame_by.s.agent)
		if picnic_on and d > 4.0 and not mates(by, p) and _at_picnic(p) and _at_picnic(by):
			by.tally.picnic += 1
	if not p.s.misery or d <= 4.0 or _aching:
		return
	var near := tanks.filter(func(q): return q != p and q.grounded() and q.ward <= 0.0 and not mates(p, q) and q.pos.distance_to(p.pos) < PAIN + q.s.r)
	if near.size() > 1 and not p.s.therapy:
		near.sort_custom(func(a, b): return a.pos.distance_squared_to(p.pos) < b.pos.distance_squared_to(p.pos))
		near.resize(1)
	_aching = true
	for q: Tank in near:
		_event(Ev.PAIN, q.pos, q.c, p.c)
		_hurt(q, d * p.s.misery, p, Why.with(Why.PAIN, "Group Therapy") if p.s.therapy else Why.PAIN)
	_aching = false


## Time is up for a tank that owes a Loan Shark. A ward keeps the shark out.
func _bite(p: Tank) -> void:
	var to := p.owe_to
	if to == null or not tanks.has(to) or not to.alive or p.ward > 0.0 or mates(p, to):
		return
	var had := p.hp
	_event(Ev.SHARK, p.pos, p.c, to.c)
	_hurt(p, to.s.shark, to, Why.SHARK)
	_pay(to, p, had - maxf(0.0, p.hp))


## Health for `to` because of what `from` did.
func _pay(to: Tank, from: Tank, much: float) -> void:
	if not to.alive or to.hp <= 0.0 or to.haunt > 0.0 or to.hp >= to.s.hp:
		return
	to.hp = minf(to.s.hp, to.hp + much)
	if t >= to.coin_t:
		to.coin_t = t + COIN
		_event(Ev.PAY, from.pos, to.c, from.c)


# --- Group Hug ---

func _ward_extras(p: Tank) -> void:
	if p.s.hug:
		_event(Ev.HUG, p.pos, p.c, roundi(p.s.hug))
		var grip := 1.3 if has("ice") else 12.0
		for q in tanks:
			var gap: float = q.pos.distance_to(p.pos) - p.s.r - q.s.r
			if q != p and q.grounded() and q.ward <= 0.0 and not mates(p, q) and gap < p.s.hug:
				q.vel += q.pos.direction_to(p.pos) * minf(1600.0, maxf(0.0, gap) * grip * 0.85) * (GIANT_TUG if q.c == boss else 1.0)
				if p.s.daze:
					q.slow = maxf(q.slow, p.s.daze)
					q.fumble = maxf(q.fumble, p.s.daze)
					q.ward_cd = maxf(q.ward_cd, p.s.daze)
					ban_hops(q, p.s.daze)
	super(p)


# --- Three-Legged Race ---

## Who is tied to whom: everyone to the next one, and the last to the first. `slots` are the colours of all tied tanks.
static func ropes(slots: Array) -> Array:
	var ring := slots.duplicate()
	ring.sort()
	var out := []
	for i in ring.size() if ring.size() > 2 else ring.size() - 1:
		out.append([ring[i], ring[(i + 1) % ring.size()]])
	return out


## The way from one tied tank to another. With No Edges that can be around the back.
static func along(from: Vector2, to: Vector2, wrap: bool) -> Vector2:
	var gap := to - from
	return Vector2(wrapf(gap.x, -W / 2.0, W / 2.0), wrapf(gap.y, -H / 2.0, H / 2.0)) if wrap else gap


## How its ropes pull at the tank of colour `c`. `spots` is where everyone who is tied stands, by colour. Guests work it out as well.
static func tug_at(c: int, spots: Dictionary, r: float, wrap: bool, map_no: int, giant := -1) -> Vector2:
	var out := Vector2.ZERO
	for pair in ropes(spots.keys()):
		if pair.has(c):
			var gap := along(spots[c], spots[pair[0] if pair[1] == c else pair[1]], wrap)
			out += gap.normalized() * clampf((gap.length() - ROPE) * ROPE_PULL, 0.0, TUG)
	out = out.limit_length(TUG)
	if out and Maps.gaps(map_no) and Maps.over_gap(map_no, spots[c] + out.normalized() * (r + 14.0)):
		return Vector2.ZERO  # never into a hole
	return out * (GIANT_TUG if c == giant else 1.0)


func _tie_up() -> void:
	var spots := {}
	if has("rope") and ph != Ph.LOBBY:
		for p in tanks:
			if p.alive and p.haunt <= 0.0:
				spots[p.c] = p.pos
	for p in tanks:
		p.tug = tug_at(p.c, spots, p.s.r, has("wrap"), map, boss) if spots.has(p.c) else Vector2.ZERO
		if has("wind") and ph == Ph.FIGHT and p.haunt <= 0.0 and p.c != boss:
			p.tug += gust_at(p.pos, p.s.r, map, t)


# --- Picnic Time ---

func _floor_things(dt: float) -> void:
	super(dt)
	if has("picnic"):
		_have_picnic(dt)


func _at_picnic(p: Tank) -> bool:
	return p.grounded() and p.pos.distance_to(picnic) < BLANKET + p.s.r * 0.5


func _have_picnic(dt: float) -> void:
	picnic_t -= dt
	picnic_on = false
	if picnic == Vector2.INF:
		if picnic_t <= 0.0:
			picnic = _clear_spot(BLANKET - 14.0)
			if picnic == Vector2.INF:
				picnic = _clear_spot()
			picnic_t = PICNIC.stays if picnic != Vector2.INF else 1.0
			if picnic != Vector2.INF:
				_event(Ev.PICNIC, picnic, 0)
		return
	if picnic_t <= 0.0 or lava > minf(minf(picnic.x, W - picnic.x), minf(picnic.y, H - picnic.y)):
		_event(Ev.PICNIC, picnic, 1)
		picnic = Vector2.INF
		picnic_t = PICNIC.away
		return
	var here := tanks.filter(_at_picnic)
	picnic_on = here.any(func(p): return here.any(func(q): return q != p and not mates(p, q)))
	if picnic_on:
		for p: Tank in here:
			p.hp = minf(p.s.hp, p.hp + PICNIC.heal * dt)


# --- Secret Santa ---

## Whoever gets the upgrade that this tank picks: the tank itself, except under Secret Santa.
func gets(p: Tank) -> Tank:
	var q := by_colour(p.gift) if p.gift >= 0 else null
	return q if q else p


# --- in sim_hat.gd ---

func _dress(_p: Tank) -> void:
	pass
