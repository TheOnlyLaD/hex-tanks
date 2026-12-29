extends SceneTree
## The upgrade everyone picks in the lobby: who gets which, that it lasts, where there is none, and trying it out before the match.
##   godot --headless --path . -s res://tests/starters_test.gd

var bad := 0


func check(what: String, ok: bool, detail: Variant = "") -> void:
	print("%s %s %s" % ["ok   " if ok else "WRONG", what, "" if ok else detail])
	bad += int(not ok)


func _init() -> void:
	seed(16)
	_the_list()
	_picking()
	_custom()
	_a_match()
	_later()
	_no_starters()
	_trying()
	_sends()
	_coming_in()
	print("starter problems: ", bad)
	quit(1 if bad else 0)


func _card(k: int) -> int:
	return Cards.at(Cards.STARTERS[k])


func _lobby(people: int, bots: int) -> Sim:
	var s := Sim.new()
	for i in people:
		s.add("p%d" % i, "P%d" % i)
	for i in bots:
		s.add("bot%d" % i, Rivals.names()[i], true)
	return s


## What a player's computer sends, with the starter they want.
func _press(s: Sim, i: int, starter: int, more := {}) -> void:
	var p := s.tanks[i]
	var c := {"k": p.ack + 1, "move": Vector2.ZERO, "aim": 0.0, "fire": false, "shots": p.shots, "wards": p.wards, "hops": p.hops, "taunts": p.taunts, "taunt_kind": 0,
		"pick": -1, "pick_round": 0, "press": roundi(s.t * 1000.0) & 0xffff, "name": p.name, "starter": starter}
	c.merge(more, true)
	s.controls(p.id, Codec.unpack_controls(Codec.pack_controls(c)))


func _wait(s: Sim, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		s.step(1.0 / 60.0)


func _the_list() -> void:
	check("there are four to six", Cards.STARTERS.size() in [4, 5, 6])
	for id in Cards.STARTERS:
		var d: Dictionary = Cards.LIST[Cards.at(id)]
		check("%s is a plain upgrade" % id, Cards.at(id) >= 0 and d.kind != "rule" and not d.has("class") and not d.has("becomes") and not d.get("team", false) and d.tier != "rare")


func _picking() -> void:
	var differ := 0
	for i in 40:
		var s := _lobby(1, 3)
		var all := s.tanks.map(func(p): return p.cards[0])
		differ += int(s.tanks.all(func(p): return p.cards.size() == 1 and all.count(p.cards[0]) == 1))
	check("nobody asks: four tanks, four different starters", differ == 40, differ)
	var s := _lobby(2, 2)
	for k in Cards.STARTERS.size():
		_press(s, 0, k)
		check("a player gets what they ask for (%s)" % Cards.STARTERS[k], s.tanks[0].cards == [_card(k)] and s.tanks[0].s.hp == s.tanks[0].hp, s.tanks[0].cards)
		check("and the bots have something else", s.tanks.slice(2).all(func(p): return p.cards != s.tanks[0].cards))
	var at := Vector2(900, 300)
	s.tanks[0].pos = at
	_press(s, 1, 3)
	_press(s, 0, 3)
	check("two players can have the same", s.tanks[0].cards == [_card(3)] and s.tanks[1].cards == [_card(3)])
	check("a tank stays where it is", s.tanks[0].pos == at)
	_press(s, 0, -1)
	check("any will do: one nobody else has", s.tanks[0].cards.size() == 1 and not s.tanks.slice(1).any(func(p): return p.cards == s.tanks[0].cards))
	var had: Array = s.tanks[0].cards.duplicate()
	for i in 20:
		_press(s, 0, -1)
	check("and it doesn't change all the time", s.tanks[0].cards == had)
	for m in Modes.LIST.size():
		s.set_mode(m)
	check("nor with the mode", s.tanks[0].cards == had)


func _custom() -> void:
	var s := _lobby(2, 1)
	_press(s, 0, 2)
	var c := Custom.normal()
	c.off = [_card(2)]
	s.set_custom(c)
	check("a card the host switched off is no starter", s.tanks.all(func(p): return p.cards.size() == 1 and p.cards[0] != _card(2)))
	check("and Custom says so too", not Custom.starters(s.custom).has(2) and Custom.starters(s.custom).size() == Cards.STARTERS.size() - 1)
	s.set_custom(Custom.normal())
	check("switched on again, whoever asked has it back", s.tanks[0].starter == 2 and s.tanks[0].cards == [_card(2)], s.tanks[0].cards)
	check("and no bot has the same", s.tanks.all(func(p): return not p.bot or p.cards != [_card(2)]))
	c = Custom.normal()
	c.starters = 0
	s.set_custom(c)
	check("no starters, no upgrades", s.tanks.all(func(p): return p.cards.is_empty()))
	check("that still counts for achievements", Custom.counts(s.custom))
	_press(s, 0, 1)
	check("asking changes nothing then", s.tanks[0].cards.is_empty())
	s.start_match()
	check("and the match starts without", s.tanks.all(func(p): return p.cards.is_empty()) and s.ph == Sim.Ph.COUNT)
	c = Custom.normal()
	c.cards = 5
	s = _lobby(1, 3)
	s.set_custom(c)
	_press(s, 0, 4)
	s.start_match()
	check("starting upgrades come on top", s.tanks.all(func(p): return p.cards.size() == 6) and s.tanks[0].cards[0] == _card(4), s.tanks.map(func(p): return p.cards.size()))
	check("without a second copy of a card that only counts once", s.tanks.all(func(p): return p.cards.all(func(i): return not Cards.LIST[i].get("once", false) or p.cards.count(i) == 1)))
	for i in 20:  # rematches: the bots come first in the list, and everyone has cards from the match before
		s.ph = Sim.Ph.WIN
		s.tanks.reverse()
		s.tanks.filter(func(p): return not p.bot)[0].starter = i % Cards.STARTERS.size()
		s.start_match()
		var firsts := s.tanks.map(func(p): return p.cards[0])
		if firsts.any(func(f): return firsts.count(f) > 1):
			check("four tanks, four different starters in rematch %d" % (i + 1), false, firsts)
	s = _lobby(1, 3)
	c = Custom.normal()
	c.off = [_card(0), _card(1), _card(2)]  # three left for four tanks
	s.set_custom(c)
	s.remove(s.tanks[1].id)
	check("someone leaves, and the others needn't share any more", s.tanks[0].cards != s.tanks[1].cards and s.tanks[1].cards != s.tanks[2].cards and s.tanks[0].cards != s.tanks[2].cards)
	c = Custom.normal()
	c.off = range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind != "rule")
	s = _lobby(1, 1)
	s.set_custom(c)
	s.start_match()
	check("a match without upgrades has no starters", s.tanks.all(func(p): return p.cards.is_empty()))
	check("Custom keeps the switch in its packet", Custom.unpack(Custom.pack(Custom.clean({"starters": 0}))).starters == 0)


func _a_match() -> void:
	for m in Modes.LIST.size():
		var s := _lobby(2, 2)
		s.set_mode(m)
		_press(s, 0, 0)
		_press(s, 1, 1)
		s.start_match()
		var want: int = 1 + Modes.LIST[m].cards
		check("%s: round 1 starts at once, with starters" % Modes.LIST[m].name, s.ph == Sim.Ph.COUNT and s.round_no == 1 and s.tanks[0].cards[0] == _card(0) and s.tanks[1].cards[0] == _card(1)
			and s.tanks.all(func(p): return p.cards.size() == want))
		check("and they work", s.tanks[0].s.shotgun == 1 and s.tanks[1].s.ret == 1)
	var s := _lobby(1, 3)
	_press(s, 0, 5)
	s.start_match()
	_press(s, 0, 2)
	check("too late to change it once the match runs", s.tanks[0].cards == [_card(5)])
	s.winner = 1
	s._start_draft()
	check("the first hand still has a class in it", s.tanks.filter(func(p): return p.offer and p.c != 1).all(func(p): return p.offer.any(func(i): return Cards.LIST[i].has("becomes"))))
	check("and it stays after the picks", s.tanks[0].cards[0] == _card(5))
	s.to_lobby()
	check("a rematch gives what was asked for last", s.tanks[0].cards == [_card(2)] and s.tanks.all(func(p): return p.cards.size() == 1), s.tanks.map(func(p): return p.cards))


## Joining, leaving and going on later.
func _later() -> void:
	var s := _lobby(2, 1)
	_press(s, 1, 4)
	s.start_match()
	var saved := CarryOn.pack(s)
	s.remove("p1")
	check("a bot takes over the tank with its starter", s.tanks[1].bot and s.tanks[1].cards == [_card(4)])
	s.add("again", "P1")
	check("and its player gets it back", s.find("again") and s.find("again").cards == [_card(4)])
	var next := Sim.new()
	CarryOn.unpack(next, saved)
	var had := next.tanks.map(func(p): return p.cards.duplicate())
	next.tanks[0].id = "p0"
	next.tanks[0].bot = false
	_press(next, 0, 3)
	check("a match that goes on keeps its upgrades in the lobby", next.tanks.map(func(p): return p.cards) == had and had[1] == [_card(4)])
	next.start_match()
	check("and after it", next.tanks.map(func(p): return p.cards) == had)
	s = _lobby(1, 1)
	s.start_match()
	s.add("late", "Late")
	check("someone who comes into a match has one too", s.find("late").cards.size() == 1)


func _no_starters() -> void:
	var q := QuestSim.new()
	q.begin("Me", 1, {}, 0, false)
	check("none in the adventure", q.you.cards.is_empty(), q.you.cards)
	var l := LessonSim.new()
	l.begin("Me")
	check("none in the practice round", l.tanks.all(func(p): return p.cards.is_empty()))


## In the lobby tanks cast, ward and hop, and nobody gets hurt.
func _trying() -> void:
	var s := _lobby(2, 0)
	var p := s.tanks[0]
	var q := s.tanks[1]
	for k in Cards.STARTERS.size():
		_press(s, 0, k)
		p.pos = Vector2(900, 60)
		q.pos = Vector2(1010, 60)
		q.vel = Vector2.ZERO
		_wait(s, 1.0)
		var before := s._ev_id
		for i in 4:
			_press(s, 0, k, {"aim": 0.0, "shots": p.shots + 1, "fire": true})
			_wait(s, 0.5)
			_press(s, 0, k, {"aim": 0.0, "hops": p.hops + 1})
			_wait(s, 0.7)
			_press(s, 0, k, {"aim": 0.0, "wards": p.wards + 1})
			_wait(s, 0.5)
		check("%s in the lobby: things happen and nobody is hurt" % Cards.STARTERS[k], s._ev_id > before + 8 and s.tanks.all(func(o): return o.alive and o.hp == o.s.hp) and s.ph == Sim.Ph.LOBBY, [s._ev_id - before, s.tanks.map(func(o): return o.hp)])
	_press(s, 0, Cards.STARTERS.find("mines"))
	_wait(s, 6.0)
	check("a cauldron leaks in the lobby", s.mines.size() > 0)
	_press(s, 0, 0)
	check("and its potions go when it is swapped", s.mines.is_empty())
	_press(s, 0, 0, {"shots": p.shots + 1})
	_wait(s, 0.05)
	s.start_match()
	check("nothing is left of it in the match", s.bolts.is_empty() and s.mines.is_empty() and s.wall_hp.is_empty() and p.tally.miss == 0.0 and p.tally.hops == 0.0)
	var b := _lobby(1, 3)
	_wait(b, 12.0)
	check("bots only wander about", not (b.bolts + b.mines).any(func(m): return m.o.bot))  # the player may have the Leaky Cauldron


func _sends() -> void:
	for k in [-1, 0, Cards.STARTERS.size() - 1]:
		var c := {"k": 1, "move": Vector2.ZERO, "aim": 0.0, "fire": false, "shots": 0, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": 0, "name": "A", "starter": k}
		check("starter %d arrives" % k, Codec.unpack_controls(Codec.pack_controls(c)).starter == k)
		c.starter = 99
		check("nonsense doesn't", Codec.unpack_controls(Codec.pack_controls(c)).starter == -1)
	var s := _lobby(1, 3)
	var r := Codec.unpack_roster(Codec.pack_roster(s.roster(), 0))
	check("everyone sees everyone's starter in the lobby", r.players.map(func(p): return p.cards) == s.tanks.map(func(p): return p.cards))


## Whoever comes in while others play around in the lobby gets a place of their own, and moves nobody.
func _coming_in() -> void:
	var s := _lobby(1, 0)
	for i in 3:
		_press(s, 0, i, {"move": Vector2(-1, -0.4 * i)})
		_wait(s, 0.5)
		var was := s.tanks.map(func(p): return p.pos)
		var p := s.add("late%d" % i, "Late %d" % i)
		check("newcomer %d moves nobody" % (i + 1), s.tanks.slice(0, -1).map(func(q): return q.pos) == was, was)
		check("and isn't on top of anyone", was.all(func(at): return at.distance_to(p.pos) > 100.0), [p.pos, was])
		check("and has a starter", p.cards.size() == 1, p.cards)
