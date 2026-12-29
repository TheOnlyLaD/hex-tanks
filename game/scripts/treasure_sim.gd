class_name TreasureSim
extends Sim
## A battle of the solo adventure, in which one tank has treasures. Normal matches use Sim, so none of this can touch them.
## Set `finds` before start_round(). They belong to the first tank a person drives, or to `finder_c`.

var finds: Array = []        # ids from Treasures.LIST
var finder_c := -1           # colour slot, for tests in which a bot has the treasures
var _used := {}              # treasures that work once in a battle, and have
var _cuckoo_t := 0.0
var _puppet_t := 0.0
var _wasp := {}              # stats of the wasps let out last
var _arena := false          # the harm about to be done is the arena's, even if someone gets the credit
var _returns := 0            # hits that still go back
var _stolen: Array = []      # cards borrowed from the enemies
var _cracked: Array = []     # enemies that have gone off once
var _crowned := false        # the next hit counts three times
var _safe := false           # an explosion that doesn't hurt the finder is going off


func _next_twist() -> int:
	return -1


func _init(first_to := 5) -> void:
	super(first_to)
	custom = Custom.plain()


func _goal_here() -> Dictionary:
	return {}


func finder() -> Tank:
	if finder_c >= 0:
		return by_colour(finder_c)
	for p in tanks:
		if not p.bot or p.away:
			return p
	return null


func got(id: String) -> bool:
	return finds.has(id)


func enemies() -> Array:
	var me := finder()
	return tanks.filter(func(p): return p != me and p.alive and not mates(p, me))


## True the first time in a battle, if the treasure is there.
func _once(id: String) -> bool:
	if not got(id) or _used.has(id):
		return false
	_used[id] = true
	return true


func _show(id: String) -> void:
	var me := finder()
	_event(Ev.FIND, me.pos, me.c, Treasures.at(id))


func start_round() -> void:
	_used.clear()
	_stolen.clear()
	_cracked.clear()
	_cuckoo_t = 5.0
	_puppet_t = 0.0
	super()


func _fresh(p: Tank, at: Vector2) -> void:
	super(p, at)
	if p != finder():
		return
	_crowned = got("crown")
	_returns = 2 if got("glue") else 0


## The finder's stats, from the cards it holds and its treasures.
func _dress(p: Tank) -> void:
	if p != finder():
		super(p)
		return
	p.s = Modes.stats(Cards.held(p.cards, p.loan, p.loot + _stolen, p.lost), rules, custom, p.c == boss, tanks.size() - 1)
	Treasures.improve(p.s, finds)
	p.size = p.s.r
	p.s.r = puffed(p.size, p.puff)


func _fight(dt: float) -> void:
	var me := finder()
	if not me or finds.is_empty():
		super(dt)
		return
	if clock == 0.0:
		_begin()
	if me.alive:
		if got("curtain") and clock < 7.0:
			me.vanish = 7.0 - clock
		if got("slippers"):
			me.hop_cd = me.s.hop_cd
		if got("clock"):
			_cuckoo_t -= dt
			if _cuckoo_t <= 0.0:
				_cuckoo_t = 5.0
				_show("clock")
				for p in enemies():
					_stop(p, 1.3)
		if got("puppet"):
			_puppet_t -= dt
			if _puppet_t <= 0.0:
				_puppet_t = 4.0
				_leave_twin(me)
	var ward := me.ward
	var wait := me.ward_cd
	super(dt)
	if got("wasps") and me.ward > ward and me.ward_cd > wait:  # a spare wizard's ward has no wait
		_let_out(me)
	if me.alive and me.hp < me.s.hp * 0.3 and ph == Ph.FIGHT and _once("loaf"):
		me.hp += me.s.hp / 3.0
		_show("loaf")


## The first moment of a battle.
func _begin() -> void:
	for p in enemies():
		if got("mat"):
			p.hp -= p.s.hp * 0.2
		if got("box"):
			_stop(p, 4.0)
		if got("compass"):
			p.muddle = 10.0
	for id in ["box", "compass", "curtain", "mat"]:
		if got(id):
			_show(id)
	if got("fingers"):
		_borrow_from(finder())


## Can't drive or cast for a while.
func _stop(p: Tank, seconds: float) -> void:
	p.ice = maxf(p.ice, seconds)
	p.cd = maxf(p.cd, seconds)


## Borrows a random card from every enemy for this battle. None that changes a tank's size, which the screen wouldn't know about.
func _borrow_from(me: Tank) -> void:
	for p in enemies():
		var from: Array = p.cards.filter(func(c): return not Cards.LIST[c].get("mul", {}).has("r") and not Cards.LIST[c].get("add", {}).has("r"))
		if from:
			_stolen.append(from.pick_random())
			_event(Ev.LOAN, p.pos, me.c, _stolen[-1])
	var missing: float = me.s.hp - me.hp
	_dress(me)
	me.hp = me.s.hp - missing


## The puppet's explosion spares whoever it is a puppet of.
func _pop_twin(d: Dictionary) -> void:
	var was := _safe
	_safe = was or got("puppet") and d.o == finder()
	super(d)
	_safe = was


## A wasp that is sent back flies straight on. It doesn't chase the one it came from.
func _take_over(b: Bolt, p: Tank, n: Vector2) -> void:
	if b.s == _wasp:
		b.s = _plain
	super(b, p, n)


func _let_out(me: Tank) -> void:
	_wasp = _plain.duplicate()
	_wasp.homing = 5.0
	_wasp.snake = 1  # from any distance
	_wasp.bs = 460.0
	_wasp.life = 2.4
	_wasp.bounce = 2
	for i in 6:
		var a := me.aim + (i - 2.5) * 0.6
		var b := _bolt(me, me.pos + Vector2.from_angle(a) * (me.s.r + 10.0), a, _wasp)
		b.d = 20.0
		b.r = 5.0
		b.safe = true
		bolts.append(b)


func _volley(p: Tank, from: Vector2, aim: float, k: float, power: float, heal: bool, casts: int, flower := 0) -> void:
	if p == finder():
		if got("metronome") and casts % 5 == 0:
			power *= 4.0
		if got("candles"):
			power *= 2.0 - clampf(p.hp / p.s.hp, 0.0, 1.0)
	super(p, from, aim, k, power, heal, casts, flower)


func _take_off(p: Tank) -> void:
	super(p)
	if p == finder() and got("watch"):
		_show("watch")
		for q in enemies():
			q.slow = maxf(q.slow, 2.2)
			q.cd = maxf(q.cd, 0.7)


func _pusher(p: Tank) -> Tank:
	_arena = true  # only asked when a gap or a train is about to hurt
	return super(p)


func _hurt(p: Tank, d: float, by: Tank, why: int = Why.BOLT) -> void:
	var arena := _arena or by == null
	_arena = false
	var me := finder()
	if not me or finds.is_empty() or not p.alive or ph != Ph.FIGHT:
		super(p, d, by, why)
		return
	if p == me:
		if _safe:
			return
		if by and not arena and by != me and by.alive and not mates(by, me) and d > 4.0 and _returns > 0:
			_returns -= 1
			_show("glue")
			_hurt(by, d * 2.0, me)
			return
		super(p, d, by, why)
		return
	if arena and got("board") and not mates(p, me):
		d *= 4.0
	if by == me and _crowned and d > 4.0 and not mates(p, me):
		_crowned = false
		d *= 3.0
		_event(Ev.FIND, p.pos, me.c, Treasures.at("crown"))
	super(p, d, by, why)
	if mates(p, me):
		return
	if not p.alive and me.alive:
		_fizzled(p, me)
	elif p.hp < p.s.hp / 2.0 and got("domino") and not _cracked.has(p):
		_cracked.append(p)
		_go_off(p, 45.0, me)


func _fizzled(p: Tank, me: Tank) -> void:
	if got("teapot"):
		me.hp = minf(me.s.hp, me.hp + 40.0)
		_event(Ev.HEAL, me.pos, me.c)
	if got("crown"):
		_crowned = true
	if got("domino"):
		_go_off(p, 90.0, me)


## An explosion that the finder doesn't feel.
func _go_off(p: Tank, d: float, me: Tank) -> void:
	var was := _safe  # one can set off the next
	_safe = true
	_explode(p.pos, 200.0, d, me)
	_safe = was


func _deal(p: Tank) -> Array:
	var out := super(p)
	if p != finder() or out.is_empty() or Cards.LIST[out[0]].kind == "rule":
		return out
	for i in int(Treasures.total(finds, "choices")):
		out.append_array(_draw([["spell", "part"].pick_random()], out + _full(p), p.cards))
	if got("cauldron") and not out.any(func(c): return Cards.fusion_with(p.cards, c) >= 0):
		var near := range(Cards.LIST.size()).filter(func(c): return Cards.LIST[c].kind != "rule" and not custom.off.has(c) and not _full(p).has(c) and _fits(c, p.cards) and Cards.fusion_with(p.cards, c) >= 0)
		if near:
			out[randi() % out.size()] = near.pick_random()
	return out


## Cards the tank can't take another copy of.
func _full(p: Tank) -> Array:
	return p.cards.filter(func(c): return p.cards.count(c) >= Cards.MAX_COPIES or Cards.LIST[c].get("once", false))


func choose(p: Tank, k: int) -> void:
	var before := p.pick
	super(p, k)
	if p != finder() or before >= 0 or p.pick < 0:
		return
	var c: int = p.offer[p.pick]
	if Cards.LIST[c].kind != "rule" and Treasures.copies(finds, p.cards, c):
		p.cards.append(c)
		Cards.trim(p.cards)
		_event(Ev.FIND, Vector2.ZERO, p.c, Treasures.at("carbon"))
