extends SceneTree
## The rivals: proper looks, cards and lines, and that each fights in its own way without being far stronger than a plain bot.
## Run: godot --headless --path . -s res://tests/rivals_test.gd -- [rounds] [seed] [level]
## With arguments it prints how every rival fights. Without them it is a quick check.

const DT := 1.0 / 60.0
var bad := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[1]) if a.size() > 1 else 1)
	_lists()
	_seats()
	var rounds := int(a[0]) if a else 48  # with 24, one in ten rivals looked hopeless by chance
	var level := int(a[2]) if a.size() > 2 else 1
	var plain := _fight("Plain", rounds, level)
	var by := {}
	for r in Rivals.LIST:
		by[r.id] = _fight(r.name, rounds, level)
		if a:
			print("%-13s %s" % [r.name, by[r.id]])
	if a:
		print("%-13s %s" % ["Plain", plain])
	var nearer := by.values().filter(func(b): return b.far < by.merlinish.far).size()
	_check("Merlin-ish keeps far away, farther than most", by.merlinish.far > 310 and nearer >= by.size() - 3)
	_check("Brunhex stops to rev, and Hexy never does", by.brunhex.still > by.hexy.still + 5)
	_check("Abra hops the most", by.values().all(func(b): return b.hops <= by.abra.hops) and by.abra.hops > plain.hops * 1.2)
	_check("Gandolf hardly leaves the middle, and mostly stands", by.gandolf.middle < plain.middle - 60 and by.gandolf.still > plain.still + 15)
	_check("Mort keeps stopping", by.mort.still > plain.still + 8)
	var usual: float = by.values().reduce(func(sum, b): return sum + b.hidden, 0.0) / by.size()  # one plain bot alone varies a lot
	_check("Spellma hides", by.spellma.hidden > usual + 5)
	_check("Prestor casts the most", by.values().all(func(b): return b.casts <= by.prestor.casts))
	_check("Merlin-ish casts less than a plain bot", by.merlinish.casts < plain.casts - 1.0)
	_habits()
	_hats()
	for id in by:
		_check("%s is neither hopeless nor unbeatable against a plain bot: %d%%" % [id, by[id].won], by[id].won >= 10 and by[id].won <= 90)
	print("rival problems: ", bad)
	quit(1 if bad else 0)


func _check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
	print("%s  %s" % ["ok   " if ok else "WRONG", what])


func _lists() -> void:
	var seen := {}
	var fine := true
	for i in Rivals.LIST.size():
		var r := Rivals.LIST[i]
		for part in Looks.LISTS.size():
			var at: int = Looks.LISTS[part].find_custom(func(l): return l.id == r.look[part])
			fine = fine and at >= 0 and Looks.open(part, at)  # none that players have to earn
		fine = fine and r.cards.all(func(id): return Cards.at(id) >= 0 and Cards.LIST[Cards.at(id)].kind != "rule")
		fine = fine and r.say.size() == Rivals.LINES and r.say.all(func(s): return s.length() <= 24)
		fine = fine and Sim.clean_name(r.name) == r.name and Maps.LIST.any(func(m): return m.get("place", "craft") == r.place)
		fine = fine and not seen.has(r.id) and not seen.has(r.name) and not seen.has(str(r.look))
		for key in [r.id, r.name, str(r.look)]:
			seen[key] = true
		if not fine:
			_check("the entry of " + r.name, false)
			return
		_check("a deck for " + r.name, Rivals.deck(i, 9).size() == 9 and Rivals.deck(i, 2) == [Cards.at(r.cards[0]), Cards.at(r.cards[1])])
	_check("every line fits in the packet", Rivals.FIRST + Rivals.LIST.size() * Rivals.LINES <= 255)
	_check("lines come out as they went in", Rivals.words(Rivals.taunt(3, Rivals.Say.HELLO)) == Rivals.LIST[3].say[0] and Rivals.words(2) == Cards.TAUNTS[2] and Rivals.words(255) == Cards.TAUNTS[-1])


## When each of them casts, asked directly: that is what people can learn.
func _habits() -> void:
	var casts := func(who: String, far: float, set_up: Callable) -> bool:
		var s := Sim.new(5)
		var p := s.add_rival(who)
		var m := SimBots.Mind.new()
		m.style = Rivals.LIST[p.rival].style
		s.t = 100.0
		set_up.call(p, m)
		return not s._holds_fire(p, m, far)
	var just_cast := func(_p, m): m.cast_in = 1
	_check("Hexy and Brunhex only cast up close", ["hexy", "brunhex"].all(func(w): return casts.call(w, 120.0, func(_p, _m): pass) and not casts.call(w, 400.0, func(_p, _m): pass)))
	_check("Merlin-ish and Gandolf cast once and wait", ["merlinish", "gandolf"].all(func(w): return casts.call(w, 300.0, func(_p, _m): pass) and not casts.call(w, 300.0, just_cast)))
	_check("but Gandolf answers when hit", casts.call("gandolf", 300.0, func(p, m): m.cast_in = 1; p.shoved_t = 99.9))
	_check("Mort also casts right in front of someone", casts.call("mort", 120.0, func(_p, m): m.beat = 0.5))
	_check("Mort casts while standing and not while walking", casts.call("mort", 300.0, func(_p, m): m.beat = 1.5) and not casts.call("mort", 300.0, func(_p, m): m.beat = 0.5))
	var s := Sim.new(5)
	var twice := 0
	var liked := 0
	for i in 40:
		s = Sim.new(5)
		for who in ["abra", "gandolf", "spellma", "mort"]:
			s.add_rival(who)
		var got := s.tanks.map(func(p): return p.cards[0])
		twice += int(range(4).any(func(j): return got.count(got[j]) > 1))
		liked += range(4).filter(func(j): return got[j] == Cards.at(Rivals.LIST[s.tanks[j].rival].starters[0])).size()
	_check("rivals start with what suits them, no two with the same: %d of 160" % liked, twice == 0 and liked > 100)


## Whatever their habits, a golden hat that lies there is worth leaving a favourite spot for.
func _hats() -> void:
	for who in ["merlinish", "gandolf"]:
		var got := 0
		for i in 8:
			var s := Sim.new(5)
			var p := s.add_rival(who)
			s.add("b", "Plain", true)
			for q in s.tanks:
				q.cards = []
			s.set_mode(Modes.LIST.find_custom(func(l): return l.id == "hat"))
			s.map_bag = [0]
			s.start_round()
			while s.ph != Sim.Ph.FIGHT:
				s.step(1.0 / 60.0)
			var until := s.clock + 25.0
			while s.ph == Sim.Ph.FIGHT and s.clock < until and not p.hat:
				s.step(1.0 / 60.0)
			got += int(p.hat)
		_check("%s goes for the golden hat: %d of 8" % [who, got], got >= 2)  # their opponent wants it too; they used to get it 0 times


func _seats() -> void:
	var s := Sim.new(5)
	s.add("me", "Hexy")
	var p := s.add_rival("mort")
	_check("a rival has their name and look", p.name == "Mort" and p.bot and p.look == Rivals.look(Rivals.find("Mort")))
	_check("a person called Hexy is no rival", s.find("me").rival == -1 and s.find("me").look == Looks.PLAIN)
	s.add_rival("abra"); s.add_rival("hexy")
	s.start_match()
	_check("a person who takes the seat drops the style", s.add("new", "Sam").rival == -1)
	p.offer = [Cards.at("wheels"), Cards.at("vamp"), Cards.at("rapid")]
	_check("rivals mostly take cards they like", range(60).filter(func(_i): return s._bot_pick(p) == 1).size() > 40)


## Rounds against a plain bot of the same level, neither with any cards.
func _fight(who: String, rounds: int, level: int) -> Dictionary:
	var won := 0
	var far := 0.0
	var middle := 0.0
	var time := 0.0
	var steps := 0
	var still := 0
	var hidden := 0
	var close := 0
	var hops := 0
	var wards := 0
	var casts := 0
	var said := {}
	for g in rounds:
		var s := Sim.new(5)
		s.skill = level
		var p := s.add("bot1", who, true)
		var foe := s.add("bot2", "Plain", true)
		p.cards = []  # no starters either, they would blur what is their own
		foe.cards = []
		s.start_round()
		var before := [p.hops, p.wards]
		while s.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and s.clock < 60.0:
			s.step(DT)
			if s.ph == Sim.Ph.FIGHT and s.clock > 3.0:  # they have found each other
				steps += 1
				still += int(p.vel.length() < 40.0 and p.air <= 0.0)
				hidden += int(not (p.mind and p.mind.clear))
				close += int(p.pos.distance_to(foe.pos) < 110.0)
				far += p.pos.distance_to(foe.pos)
				middle += p.pos.distance_to(Vector2(640, 360))
			for e in s.events:
				if e[1] == Sim.Ev.TAUNT and e[4] == p.c:
					said[e[5]] = true
		time += s.clock
		hops += p.hops - before[0]
		wards += p.wards - before[1]
		casts += p.casts
		won += int(s.winner == p.c)
	return {"won": roundi(won * 100.0 / rounds), "far": roundi(far / maxi(1, steps)), "middle": roundi(middle / maxi(1, steps)), "hops": snappedf(hops * 10.0 / time, 0.1), "wards": snappedf(wards * 10.0 / time, 0.1), "casts": snappedf(casts * 10.0 / time, 0.1), "still": roundi(still * 100.0 / maxi(1, steps)), "close": roundi(close * 100.0 / maxi(1, steps)), "hidden": roundi(hidden * 100.0 / maxi(1, steps)), "lines": said.size()}
