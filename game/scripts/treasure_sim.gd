class_name TreasureSim
extends Sim
## A battle of the solo adventure, in which one tank has treasures. Normal matches use Sim, so none of this can touch them.
## Set `finds` before start_round(). They belong to the first tank a person drives, or to `finder_c`.

var finds: Array = []        # ids from Treasures.LIST
var finder_c := -1           # colour slot, for tests in which a bot has the treasures
var _used := {}              # treasures that work once in a battle, and have
var _cuckoo_t := 0.0
var _puppet_t := 0.0
var _arena := false          # the harm about to be done is the arena's, even if someone gets the credit
var _safe := false           # an explosion that doesn't hurt the finder is going off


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
	_cuckoo_t = 8.0
	_puppet_t = 0.0
	super()


func _fresh(p: Tank, at: Vector2) -> void:
	super(p, at)
	if p != finder():
		if got("mat") and not mates(p, finder()):
			p.hp *= 0.8
		return
	_dress(p)
	p.hp = p.s.hp
	p.star = got("crown")
	if got("curtain"):
		p.vanish = 60.0


## The finder's stats, from the cards it holds and its treasures.
func _dress(p: Tank) -> void:
	p.s = Modes.stats(Cards.held(p.cards, p.loan), rules, custom, p.c == boss, tanks.size() - 1)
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
		if got("slippers"):
			me.hop_cd = me.s.hop_cd
		if got("clock"):
			_cuckoo_t -= dt
			if _cuckoo_t <= 0.0:
				_cuckoo_t = 8.0
				_show("clock")
				for p in enemies():
					p.ice = maxf(p.ice, 1.1)
		if got("puppet"):
			_puppet_t -= dt
			if _puppet_t <= 0.0:
				_puppet_t = 7.0
				_leave_twin(me)
	var ward := me.ward
	var wait := me.ward_cd
	super(dt)
	if got("wasps") and me.ward > ward and me.ward_cd > wait:  # a spare wizard's ward has no wait
		_let_out(me)
	if me.alive and me.hp < me.s.hp * 0.3 and ph == Ph.FIGHT and _once("loaf"):
		me.hp += me.s.hp * 0.5
		_show("loaf")


## The first moment of a battle.
func _begin() -> void:
	for p in enemies():
		if got("box"):
			p.ice = 2.0
		if got("compass"):
			p.muddle = 6.0
	for id in ["box", "compass"]:
		if got(id):
			_show(id)


func _let_out(me: Tank) -> void:
	var s := _plain.duplicate()
	s.homing = 3.0
	s.bs = 330.0
	s.life = 2.4
	s.bounce = 2
	for i in 4:
		var a := me.aim + (i - 1.5) * 0.7
		var b := _bolt(me, me.pos + Vector2.from_angle(a) * (me.s.r + 10.0), a, s)
		b.d = 13.0
		b.r = 5.0
		b.safe = true
		bolts.append(b)


func _volley(p: Tank, from: Vector2, aim: float, k: float, power: float, heal: bool, casts: int) -> void:
	if p == finder():
		if got("metronome") and casts % 5 == 0:
			power *= 4.0
		if got("candles"):
			power *= 2.0 - clampf(p.hp / p.s.hp, 0.0, 1.0)
	super(p, from, aim, k, power, heal, casts)


func _take_off(p: Tank) -> void:
	super(p)
	if p == finder() and got("watch"):
		_show("watch")
		for q in enemies():
			q.slow = maxf(q.slow, 1.4)


func _pusher(p: Tank) -> Tank:
	_arena = true  # only asked when a gap or a train is about to hurt
	return super(p)


func _hurt(p: Tank, d: float, by: Tank) -> void:
	var arena := _arena or by == null
	_arena = false
	var me := finder()
	if not me or finds.is_empty() or not p.alive or ph != Ph.FIGHT:
		super(p, d, by)
		return
	if p == me:
		if _safe:
			return
		if by and not arena and by != me and by.alive and not mates(by, me) and d > 4.0 and _once("glue"):
			_show("glue")
			_hurt(by, d, me)
			return
		super(p, d, by)
		return
	if arena and got("board") and not mates(p, me):
		d *= 3.0
	super(p, d, by)
	if not p.alive and me.alive and not mates(p, me):
		_fizzled(p, by, me)


func _fizzled(p: Tank, by: Tank, me: Tank) -> void:
	if got("teapot"):
		me.hp = minf(me.s.hp, me.hp + 25.0)
		_event(Ev.HEAL, me.pos, me.c)
	if got("crown"):
		me.star = true
	if by == me and got("fingers") and p.cards:
		me.loan = p.cards.pick_random()
		_dress(me)
		me.hp = minf(me.hp, me.s.hp)
		_event(Ev.LOAN, me.pos, me.c, me.loan)
	if got("domino"):
		_safe = true
		_explode(p.pos, 150.0, 45.0, me)
		_safe = false


func _deal(p: Tank) -> Array:
	var out := super(p)
	if p != finder() or out.is_empty() or Cards.LIST[out[0]].kind == "rule":
		return out
	for i in int(Treasures.total(finds, "choices")):
		out.append_array(_draw([["spell", "part"].pick_random()], out + _full(p), p.cards))
	if got("cauldron") and not out.any(func(c): return Cards.fusion_with(p.cards, c) >= 0):
		var near := range(Cards.LIST.size()).filter(func(c): return Cards.LIST[c].kind != "rule" and not custom.off.has(c) and not _full(p).has(c) and Cards.fusion_with(p.cards, c) >= 0)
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
		_event(Ev.FIND, Vector2.ZERO, p.c, Treasures.at("carbon"))
