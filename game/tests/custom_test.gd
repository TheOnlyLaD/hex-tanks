extends SceneTree
## Custom matches: what the host changed is what gets played, on every computer.
## Run: godot --headless --path . -s res://tests/custom_test.gd

var bad := 0


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func _game(players: int, changed := {}, mode := 0) -> Sim:
	var s := Sim.new(3)
	for i in players:
		s.add("bot%d" % i, "Bot %d" % i, true)
	s.set_mode(mode)
	var c := Custom.normal()
	c.merge(changed, true)
	s.set_custom(c)
	return s


func _kind(rules: bool) -> Array:
	return range(Cards.LIST.size()).filter(func(i): return (Cards.LIST[i].kind == "rule") == rules)


func _init() -> void:
	_numbers()
	_cards()
	_maps()
	_sending()
	_presets()
	_gone()
	_apart()
	_whole_matches()
	print("All good" if bad == 0 else "%d wrong" % bad)
	quit(bad)


func _numbers() -> void:
	var plain := _game(2)
	check("a new game is a normal match, and counts", Custom.is_normal(plain.custom) and plain.roster().counts and Custom.changes(plain.custom).is_empty())
	plain.custom.starters = 0  # tests/starters_test.gd is about those
	plain.start_match()
	var usual: Sim.Tank = plain.tanks[0]
	check("with the usual tanks", usual.s == Cards.stats([], []) and plain.rules.is_empty() and usual.cards.is_empty())
	var s := _game(2, {"health": 200, "damage": 200, "speed": 130, "starters": 0})
	check("other numbers are just for fun", not s.roster().counts)
	s.start_match()
	var p: Sim.Tank = s.tanks[0]
	check("health and speed follow", is_equal_approx(p.s.hp, usual.s.hp * 2.0) and p.hp == p.s.hp and is_equal_approx(p.s.spd, usual.s.spd * 1.3))
	plain.ph = Sim.Ph.FIGHT
	s.ph = Sim.Ph.FIGHT
	for g in [plain, s]:
		g._hurt(g.tanks[0], 10.0, g.tanks[1])
	check("damage follows", is_equal_approx(p.s.hp - p.hp, 2.0 * (usual.s.hp - usual.hp)))
	var before := p.hp
	s._hurt(p, 10.0, null)
	check("but not for lava and the like", is_equal_approx(before - p.hp, 10.0))
	s.set_custom(Custom.normal())
	check("nothing changes once a match has started", s.custom.health == 200)
	s.to_lobby()
	check("the next match keeps the host's rules", s.custom.health == 200)
	var chaos := _game(4, {"cards": 5, "rules": 3}, 2)
	chaos.start_match()
	check("starting upgrades come on top of the mode's own", chaos.tanks.all(func(q): return q.cards.size() == 9))
	check("starting house rules are on, and all different", chaos.rules.size() == 3 and chaos.rules.all(func(r): return chaos.rules.count(r) == 1 and Cards.LIST[r].kind == "rule"))


func _cards() -> void:
	var keep := [Cards.at("boom"), Cards.at("plate"), Cards.at("ice"), Cards.at("grab")]
	var s := _game(3, {"off": range(Cards.LIST.size()).filter(func(i): return not keep.has(i)), "cards": 1})
	s.start_match()
	var seen := {}
	for i in 40:
		s.winner = 0
		s.ph = Sim.Ph.OVER
		s._start_draft()
		if s.ph != Sim.Ph.DRAFT:
			break
		for p in s.tanks:
			for c in p.offer:
				seen[c] = true
			if p.offer:
				s.choose(p, 0)
		s.start_round()
		for p in s.tanks:
			if p.loan >= 0:
				seen[p.loan] = true
	check("only cards that are in come up %s" % [seen.keys().map(func(c): return Cards.LIST[c].id)], seen.keys().all(func(c): return keep.has(c)) and seen.size() == 4)
	check("a build stops growing at three copies", s.tanks[1].cards.size() == 2 * Cards.MAX_COPIES and s.rules.size() == 2)
	check("and with nothing left to pick the next round just starts", s.ph == Sim.Ph.COUNT)
	var no_rules := _game(2, {"off": _kind(true)})
	no_rules.start_match()
	no_rules.winner = 0
	no_rules._start_draft()
	check("without house rules only the losers pick", no_rules.ph == Sim.Ph.DRAFT and no_rules.tanks[0].offer.is_empty() and no_rules.tanks[1].offer.size() == 3)
	no_rules.choose(no_rules.tanks[1], 0)
	no_rules.step(0.01)
	check("and nobody waits for the winner", no_rules.reveal > 0.0)


## Two rules that drag together don't come up beside each other.
func _apart() -> void:
	check("every pair is two rules of the game", Cards.APART.all(func(p): return p.size() == 2 and p.all(func(id): return Cards.laws().has(Cards.at(id)))))
	var s := _game(3)
	s.start_match()
	s.winner = 0
	var seen := func(rules: Array) -> Dictionary:
		var out := {}
		s.rules = rules.map(func(id): return Cards.at(id))
		for i in 600:
			for c in s._deal(s.tanks[0]):
				out[Cards.LIST[c].id] = true
		return out
	var one: Dictionary = seen.call(["slowmo"])
	check("nothing on ice while bolts are slow", not one.has("ice") and not one.has("hole") and one.has("moon") and one.has("opposite"))
	check("nor beside the rule that stays", not seen.call(["moon", "ice"]).has("slowmo"))
	check("but the one that makes way doesn't count", seen.call(["ice", "moon"]).has("slowmo"))
	var bad := 0
	for i in 400:
		var m := _game(2, {"rules": 3})
		m.start_match()
		bad += int(m.rules.any(func(c): return Cards.apart(m.rules).has(c)) or m.rules.size() != 3)
	check("nor at the start of a match with three rules", bad == 0)
	var few := ["slowmo", "ice", "hole", "moon", "fog"].map(func(id): return Cards.at(id))
	s = _game(3, {"off": Cards.laws().filter(func(c): return not few.has(c))})
	s.start_match()
	s.winner = 0
	s.rules = [Cards.at("moon"), Cards.at("slowmo")]
	check("with few rules left they do, so that there are three to choose from", range(100).all(func(_i): return s._deal(s.tanks[0]).size() == 3))


## A rule that was taken out of the game stays out, whoever still asks for it.
func _gone() -> void:
	var out := Cards.at("crumble")
	check("it keeps its place in the list, so that older copies of the game agree on the others", out == 32 and Cards.at("meteor") == 33 and not Cards.laws().has(out))
	var drawn := {}
	var bots := _game(4)
	for i in 3000:
		for c in bots._draw(["rule", "rule", "rule"], bots._unfit()):
			drawn[c] = true
	check("it is never on offer, and all the others are", not drawn.has(out) and drawn.size() == Cards.laws().filter(func(r): return not Cards.LIST[r].get("team", false)).size())
	check("no preset has it", Presets.LIST.all(func(p): return not "crumble" in p.get("rules", []) + p.get("stay", [])))
	check("and no surprise", range(400).all(func(_i): return not Presets.surprise().stay.has(out)))
	var asked := Custom.clean({"stay": [out, Cards.at("ice")], "off": [out, 0]})
	check("a friend's lobby or an old file can't switch it on or off", asked.stay == [Cards.at("ice")] and asked.off == [0])
	check("a match without house rules is still one", "no house rules" in Custom.changes(Custom.clean({"off": Cards.laws()})))
	var s := _game(2)
	s.start_match()
	s.rules = [out, Cards.at("ice")]
	var d := CarryOn.pack(s)
	var next := Sim.new(3)
	CarryOn.unpack(next, d)
	next.start_match()
	check("a match that is carried on goes on without it", next.rules == [Cards.at("ice")])
	next.rules = [out]
	next.broken = 0  # its map may have doors in the floor
	next._move_bolts(0.01)
	for i in 30:
		next._chip(Maps.solids(0, 0, 0.0)[0], null)
	check("and it would do nothing", next.broken == 0)


func _maps() -> void:
	var others := Custom.all_maps().filter(func(m): return m != 3 and m != 9)
	var s := _game(2, {"maps": others})
	s.start_match()
	var got := []
	for i in 6:
		got.append(s.map)
		s.start_round()
	check("only the chosen maps %s" % [got], got.all(func(m): return m == 3 or m == 9) and got.has(3) and got.has(9))
	var one := _game(2, {"maps": Custom.all_maps().filter(func(m): return m != 5)})
	one.start_match()
	one.start_round()
	one.start_round()
	check("one map can be played again and again", one.map == 5)
	check("two bridges don't suit three, so three players get the others", Custom.maps(_game(2, {"maps": Custom.all_maps().filter(func(m): return Maps.LIST[m].name != "Two Bridges")}).custom, 3) == Maps.fitting(3).filter(func(m): return not Maps.spare(m)))
	check("at least one map always stays in", Custom.clean({"maps": Custom.all_maps()}).maps == Maps.spares())
	check("the spare ones only come up if the host adds them", not Custom.maps(Custom.normal(), 4).any(Maps.spare) and Custom.maps(Custom.clean({"maps": []}), 4) == Maps.fitting(4))
	var old := ConfigFile.new()
	old.set_value("m", "maps", ["Pinball"])
	var was := Custom.read(old, "m")
	check("a match saved before there were spare ones keeps them out", Custom.changes(was) == PackedStringArray(["1 map off"]) and was.maps.size() == Maps.spares().size() + 1)
	var few := ConfigFile.new()
	few.set_value("m", "maps", Custom.all_maps().map(func(m): return Maps.LIST[m].name).filter(func(m): return m != "Bounce House" and m != "Pinball"))
	check("but whoever had picked just a few maps still has those", Custom.all_maps().filter(func(m): return not Custom.read(few, "m").maps.has(m)).size() == 2)
	Custom.write(old, "m", Custom.clean({"maps": [0]}))
	var all := _game(2, {"maps": []})
	check("all of them is a choice that guests see, and it still counts", Codec.unpack_roster(Codec.pack_roster(all.roster(), 1)).custom == all.custom and all.custom.maps.is_empty() and Custom.counts(all.custom) and not Custom.is_normal(all.custom))
	check("and the host's own choice is kept", Custom.read(old, "m").maps == [0])
	var spares := 0
	for i in 20:  # Cauldron Ball is played on maps of its own as well
		var ball := _game(4, {}, Modes.LIST.find_custom(func(m): return m.id == "ball"))
		ball.start_match()
		ball.to_lobby()
		ball.set_mode(0)
		ball.start_match()
		spares += int(Maps.spare(ball.map))
	check("none of them comes along from Cauldron Ball into the next match", spares == 0)


func _sending() -> void:
	var s := _game(2, {"health": 50, "cards": 2, "off": [0, 5, 6, Cards.LIST.size() - 1], "maps": [1, 4]})
	var there := Codec.unpack_roster(Codec.pack_roster(s.roster(), 1))
	check("guests get the same rules", there.custom == s.custom and there.counts == false)
	there = Codec.unpack_roster(Codec.pack_roster(_game(2).roster(), 1))
	check("and the normal ones", there.custom == Custom.normal() and there.counts)
	var tough := true
	for junk in [null, 7, "", "|", "||", "1,2,3|zz|-", "999,0,-5,1e9,9|ffffffffffffffffffffffffffffffffffffffffffff|ffffffffffff", "a".repeat(5000)]:
		var c := Custom.unpack(junk)
		tough = tough and Custom.clean(c) == c and c.maps.size() < Custom.all_maps().size()
	check("nonsense from another computer is harmless", tough)
	Custom.save(s.custom)
	check("the last custom match is remembered", Custom.load_last() == s.custom)
	check("in words: %s" % ", ".join(Custom.changes(s.custom)), Custom.changes(s.custom).size() == (5 if Cards.LIST[-1].kind != "rule" else 6))
	var full := _game(4, {"health": 300, "damage": 200, "speed": 160, "cards": 5, "rules": 3, "off": range(0, Cards.LIST.size(), 3), "maps": [0, 3, 5, 8, 13]})
	full.start_match()
	for p in full.tanks:
		p.name = "WWWWWWWWWW%d" % p.c
		p.cards = range(Cards.MAX_UPGRADES).map(func(_i): return randi() % Cards.LIST.size())
		p.offer = [70, 71, 72]
	var size := Codec.pack_roster(full.roster(), 0, 999999).size()
	check("the biggest one fits in a packet (%d bytes)" % size, size < Codec.MTU)


func _presets() -> void:
	var names := {}
	for p in Presets.LIST:
		var c := Presets.make(p)
		names[p.name] = true
		var known := true
		for id in p.get("stay", []) + p.get("rules", []) + p.get("cards", []):
			known = known and Cards.at(id) >= 0
		var there := Codec.unpack_roster(Codec.pack_roster(_game(2, c).roster(), 1))
		check("%s: real cards, rules that stay, the same for guests, and it knows its name" % p.name, known and c.stay.size() == p.get("stay", []).size() and there.custom == c and Presets.name_of(c) == p.name)
		check("and version 7.0 can tell it is just for fun", Custom.ROWS.any(func(r): return c[r.id] != r.normal))
		var s := _game(4, c)
		s.target = 1
		s.start_match()
		var stays := true
		var i := 0
		while s.ph != Sim.Ph.WIN and i < 60 * 600:
			s.step(1.0 / 60.0)
			i += 1
			if s.ph == Sim.Ph.DRAFT and s.reveal > 0.0:
				stays = stays and c.stay.all(func(r): return s.rules.has(r))
		check("and it finishes (%d s)" % (i / 60), s.ph == Sim.Ph.WIN and stays and c.stay.all(func(r): return s.rules.has(r)))
	check("every preset has its own name", names.size() == Presets.LIST.size())
	var full := _game(2, {"stay": [Cards.at("moon"), Cards.at("ice")], "rules": 3})
	full.start_match()
	check("rules that stay count toward the three", full.rules.size() == 3 and full.rules[0] == Cards.at("ice"))
	for i in 5:
		full.winner = 0
		full._start_draft()
		full.choose(full.tanks[0], 0)
	check("winners' rules push out each other, not those", full.rules.size() == 3 and full.has("moon") and full.has("ice"))
	check("a rule can't stay and be off", Custom.clean({"stay": [Cards.at("moon")], "off": [Cards.at("moon")]}).stay.is_empty())
	for i in 200:
		var c := Presets.surprise()
		if Custom.clean(c) != c or Custom.is_normal(c) or Custom.unpack(Custom.pack(c)) != c:
			check("a surprise holds together: %s" % c, false)
	Presets.keep(2, "  Moon golf with lava  ", Presets.make(Presets.LIST[0]))
	var own := Presets.own()
	check("your own keep their place and a short name", own.size() == Presets.OWN and own[2].name == "Moon golf wi" and own[2].custom == Presets.make(Presets.LIST[0]) and own[0].is_empty())
	Presets.drop(2)
	check("and can go", Presets.own()[2].is_empty())


## Bots play whole matches with everything turned up, down or off, in every mode.
func _whole_matches() -> void:
	seed(11)
	var wild := {"health": 50, "damage": 200, "speed": 160, "cards": 5, "rules": 3}
	var bare := {"health": 300, "damage": 200, "speed": 70, "off": range(Cards.LIST.size()), "maps": Custom.all_maps().slice(1)}
	for mode in Modes.LIST.size():
		for changed in [wild, bare]:
			var s := _game(4, changed, mode)
			s.target = 2
			s.start_match()
			var inside := true
			var i := 0
			while s.ph != Sim.Ph.WIN and i < 60 * 900:
				s.step(1.0 / 60.0)
				i += 1
				if i % 30 == 0:
					inside = inside and s.tanks.all(func(p): return Rect2(-60, -60, Sim.W + 120, Sim.H + 120).has_point(p.pos))
			check("%s, %s: over after %d s and %d rounds" % [Modes.LIST[mode].name, "wild" if changed == wild else "no cards", i / 60, s.round_no], s.ph == Sim.Ph.WIN and inside)
