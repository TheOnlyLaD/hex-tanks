extends SceneTree
## Plays bot rounds or matches and writes one line of JSON for each. See README.md.
## godot --headless -s tests/balance/run.gd -- rounds|matches|dice|starters|ladder|hunts|focus|drafts <seconds to run> <output file> <seed> [2v2|chaos|boss|hat]
## BOTS=easy|normal|hard|classic|own says how the bots play. Hard ones if not set.
## CLASSES=off plays without tank classes, as in Match rules: their moved cards are for everyone.
## RULES=picnic,rope makes `rounds` play with just these house rules.
## PICK=class makes `drafts` take a class and its cards whenever they are on the table.
## SPARE=0 gives everyone in `focus` no random cards on top, as early in a match, instead of two.
## LEAD=2 puts the tank in `focus` that many points ahead, for the twist Wanted.
## RESCUE=off plays 2v2 without bringing back a fizzled teammate.

const Fighter := preload("fighter_sim.gd")
const DT := 1.0 / 60.0
var bots := "hard"
var classes := OS.get_environment("CLASSES") != "off"
var mode := 0
var ups := []
var rule_ids := []


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[3]))
	if OS.get_environment("BOTS"):
		bots = OS.get_environment("BOTS")
	if a.size() > 4:
		mode = Modes.LIST.find_custom(func(m): return str(m.name).to_lower().contains(a[4]))
		assert(mode > 0)
	var here := func(i: int) -> bool: return Modes.teams(mode) or not Cards.LIST[i].get("team", false)
	rule_ids = Cards.laws().filter(here)
	ups = range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind != "rule" and here.call(i) and (classes or Cards.fits(i, [], false)))
	var out := FileAccess.open(a[2], FileAccess.WRITE)
	var until := Time.get_ticks_msec() + int(a[1]) * 1000
	var g := 0
	while Time.get_ticks_msec() < until:
		var players := 4 if Modes.teams(mode) else (3 + g % 2 if Modes.boss_mode(mode) else 2 + g % 3)
		if a[0] in ["rounds", "matches", "dice", "starters", "hunts"] and OS.get_environment("PLAYERS"):  # only with this many tanks
			players = int(OS.get_environment("PLAYERS"))
		var row: Dictionary
		match a[0]:
			"rounds": row = _round(players)
			"ladder": row = _ladder(g)
			"hunts": row = _hunt(players)
			"focus": row = _focus(g + int(a[3]) * 17)
			"drafts": row = _drafts()
			"dice": row = _match(players, true)
			"starters": row = _starters(players)
			_: row = _match(players)
		out.store_line(JSON.stringify(row))
		g += 1
	quit()


func _sim() -> Fighter:
	var sim := Fighter.new(5)
	sim.own = bots == "own"
	sim.skill = Sim.CLASSIC if bots == "classic" else Sim.SKILLS.find_custom(func(k): return k.name.to_lower() == bots)
	assert(sim.own or sim.skill >= Sim.CLASSIC)
	sim.custom.classes = int(classes)
	return sim


func _deck(n: int) -> Array:
	var d := []
	if n >= Cards.FUSION_AT and randf() < 0.5:  # plenty of fusions, so each gets enough rounds
		d = _with_class(Cards.FUSIONS.pick_random().need.map(func(id): return Cards.at(id)))
	while d.size() < n:
		var c: int = ups.pick_random()
		var more := _with_class(d + [c])
		var fine := Cards.class_of(d) == "" if Cards.LIST[c].has("becomes") else Cards.fits(c, more.slice(0, -1), classes)
		if d.count(c) < _most(c) and more.size() <= n and fine:
			d = more
	return d


## A class card brings its class along.
func _with_class(cards: Array) -> Array:
	if classes and Cards.class_of(cards) == "":
		for c in cards:
			if Cards.LIST[c].has("class"):
				return [Cards.at(Cards.LIST[c]["class"])] + cards
	return cards


func _most(c: int) -> int:
	return 1 if Cards.LIST[c].get("once", false) else Cards.MAX_COPIES


## One round between random builds of about the same size, with up to as many rules as the game keeps.
func _round(players: int) -> Dictionary:
	var sim := _sim()
	for i in players:
		sim.add("bot%d" % i, "P%d" % i, true)
	sim.set_mode(mode)
	var pool := rule_ids.duplicate()
	pool = pool.filter(func(c): return Cards.LIST[c].get("min", 0) <= players)
	pool.shuffle()
	sim.rules = pool.slice(0, randi_range(0, Cards.MAX_RULES))
	if OS.get_environment("RULES"):
		sim.rules = Array(OS.get_environment("RULES").split(",")).map(func(id): return Cards.at(id))
	var size: int = randi_range(0, 7) + Modes.LIST[mode].cards
	for p in sim.tanks:
		p.cards = _deck(maxi(0, size + randi_range(-1, 1)))
	_only_maps(sim)
	sim.start_round()
	var row := _finish(sim)
	if Modes.teams(mode):
		row.sides = sim.tanks.map(func(p): return Modes.side(mode, p.c))
	return row


## A round in which everyone has another starter and as many random cards, none to four or SPARE. SET="hat,pan,hug" tries other cards as starters.
## PLAIN=1 has them as ordinary cards, without what only starters do. `decks` only holds the starters, so that `report.py starters` compares just those.
func _starters(players: int) -> Dictionary:
	var sim := _sim()
	for i in players:
		sim.add("bot%d" % i, "P%d" % i, true)
	sim.set_mode(mode)
	var own := Array((OS.get_environment("SET") if OS.get_environment("SET") else ",".join(Cards.STARTERS)).split(","))
	own.shuffle()
	var spare := int(OS.get_environment("SPARE")) if OS.get_environment("SPARE") else randi_range(0, 4)
	sim.custom.starters = int(OS.get_environment("PLAIN") == "")
	for i in players:
		var p := sim.tanks[i]
		p.cards = [Cards.at(own[i])]
		while p.cards.size() < 1 + spare:
			_take(sim, p)
	_only_maps(sim)
	sim.start_round()
	var row := _finish(sim)
	row.spare = spare
	row.all = row.decks  # for pairs.py
	row.decks = own.slice(0, players).map(func(id): return [id])
	row.fused = sim.tanks.map(func(_p): return [])
	if Modes.teams(mode):
		row.sides = sim.tanks.map(func(p): return Modes.side(mode, p.c))
	return row


## A finished fusion, or three copies of one card, or a class or class card, plus two random cards, against someone with as many random cards and no fusion.
## In 2v2 a teammate and two enemies have as many random cards. PLAYERS=3 or 4 puts more tanks with random cards against it.
func _focus(g: int) -> Dictionary:
	var sets := Cards.FUSIONS.map(func(f): return [f.name, _with_class(f.need.map(func(id): return Cards.at(id)))])
	for c in ups:
		if _most(c) >= 3:
			sets.append([Cards.LIST[c].name + " x3", _with_class([c, c, c])])
		if classes and (Cards.LIST[c].has("becomes") or Cards.LIST[c].has("class")):
			sets.append([Cards.LIST[c].name + " alone", _with_class([c])])
		if classes and Cards.LIST[c].get("master", false):  # as it is reached in a match, with others of its class
			var others := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].get("class", "") == Cards.LIST[c]["class"] and i != c)
			others.shuffle()
			sets.append([Cards.LIST[c].name + " earned", _with_class(others.slice(0, Cards.EARNED) + [c])])
		if Cards.LIST[c].get("team", false):
			sets.append([Cards.LIST[c].name + " alone", [c]])
	var only := OS.get_environment("FOCUS").split(",", false)  # parts of names, to look at a few again
	for c in ups:
		if Array(only).has(Cards.LIST[c].name + " alone") and not sets.any(func(x): return x[0] == Cards.LIST[c].name + " alone"):
			sets.append([Cards.LIST[c].name + " alone", [c]])
	for o in only:  # any cards together, such as "Bulldozer+Oven Doors"
		if o.contains("+"):
			sets.append([o, _with_class(Array(o.split("+")).map(func(x): return Cards.LIST.find_custom(func(c): return c.name == x)))])
	if only:
		sets = sets.filter(func(x): return Array(only).any(func(o): return str(x[0]).contains(o)))
	var pick: Array = sets[g % sets.size()]
	var sim := _sim()
	var players := 4 if Modes.teams(mode) else int(OS.get_environment("PLAYERS")) if OS.get_environment("PLAYERS") else 2
	for i in players:
		sim.add("bot%d" % i, "P%d" % i, true)
	sim.set_mode(mode)
	var spare := int(OS.get_environment("SPARE")) if OS.get_environment("SPARE") else 2
	for i in players:
		var p := sim.tanks[i]
		var had := 0
		if i == 0:
			p.cards = pick[1].duplicate()
			had = Cards.fusions(p.cards).size()
		while p.cards.size() < pick[1].size() + spare:
			var c: int = sim._draw([["spell", "part"].pick_random()], [], p.cards)[0]  # as common as in the game
			if p.cards.count(c) < _most(c) and Cards.fusions(p.cards + [c]).size() <= had:
				p.cards.append(c)
	_only_maps(sim)
	sim.tanks[0].wins = int(OS.get_environment("LEAD"))
	sim.start_round()
	var row := _finish(sim)
	row.focus = pick[0]
	if Modes.teams(mode):
		row.sides = sim.tanks.map(func(p): return Modes.side(mode, p.c))
		row.win = int(Modes.side(mode, sim.winner) != row.sides[0]) if sim.winner >= 0 else -1
	return row


## MAPS=2,27 plays only on those.
func _only_maps(sim: Fighter) -> void:
	if OS.get_environment("MAPS"):
		sim.map_bag = [int(Array(OS.get_environment("MAPS").split(",")).pick_random())]


func _finish(sim: Fighter) -> Dictionary:
	sim.tm = 0.0
	var steps := 0
	var began := sim.tanks.map(func(p): return [roundi(p.pos.x), roundi(p.pos.y)])
	var first := -1  # who fizzled first
	var air := []  # bolts there are, four times a second, for bolts.py
	var own := sim.tanks.map(func(_p): return [0, 0])  # how many each tank has in the air while it lasts, and how often that was counted
	if OS.get_environment("RESCUE") == "off":
		for p in sim.tanks:
			p.saves = 99
	while sim.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and steps < 60 * 150:
		sim.step(DT)
		steps += 1
		if steps % 15 == 0 and sim.ph == Sim.Ph.FIGHT:
			air.append(sim.bolts.size())
			for i in sim.tanks.size():
				if sim.tanks[i].alive:
					own[i][1] += 1
			for b in sim.bolts:
				var i := sim.tanks.find(b.o)
				if i >= 0 and b.o.alive:
					own[i][0] += 1
		if first < 0:
			first = sim.tanks.find_custom(func(p): return not p.alive)
	return {"air": air, "own": own, "map": sim.map, "boss": sim.boss, "rules": sim.rules.map(func(c): return Cards.LIST[c].id), "len": sim.clock, "at": began, "win": sim.winner,
		"first": first, "saves": sim.tanks.map(func(p): return p.saves),
		"pots": sim.tanks.map(func(p): return p.pot), "spills": sim.tanks.map(func(p): return p.spills),
		"stuck": sim.ph == Sim.Ph.FIGHT, "why": sim.why.values(), "dealt": sim.dealt.values().reduce(func(a, b): return a + b, 0.0), "friendly": sim.friendly,
		"decks": sim.tanks.map(func(p): return Cards.held(p.cards, p.loan).map(func(c): return Cards.LIST[c].id)),
		"fused": sim.tanks.map(func(p): return Cards.fusions(Cards.held(p.cards, p.loan)).map(func(f): return Cards.FUSIONS[f].name))}


## A full match through the real draft. Bots pick like they do in the game.
## With `dice` nobody fights: chance says who wins each round, a little more often whoever is behind, as in real matches. That takes no time
## BETTER=hard makes the first one of them that good, to see how much chance leaves to skill; `comeback.py` says how often it wins.
## and answers what people hold after a match of any length. Matches have normal length, but GOAL=5 plays to 5 points.
func _match(players: int, dice := false) -> Dictionary:
	var sim := _sim()
	if OS.get_environment("GOAL"):
		sim.target = int(OS.get_environment("GOAL"))
	else:
		sim.length = Stakes.LENGTHS.find("Normal")
	sim.custom.starters = 1
	var names := Rivals.names()
	names.shuffle()
	for i in players:
		sim.add("bot%d" % i, names[i] if OS.get_environment("RIVALS") == "on" else "P%d" % i, true)
	if OS.get_environment("BETTER"):
		sim.tanks[0].skill = Sim.SKILLS.find_custom(func(k): return k.name.to_lower() == OS.get_environment("BETTER"))
	sim.set_mode(mode)
	sim.start_match()
	var rounds := []
	while sim.ph != Sim.Ph.WIN and rounds.size() < 60:
		if dice:
			var lot := sim.tanks.map(func(p): return exp(-0.28 * p.wins))
			var x: float = randf() * lot.reduce(func(a, b): return a + b, 0.0)
			var who := 0
			while x > lot[who] and who < lot.size() - 1:
				x -= lot[who]
				who += 1
			sim.ph = Sim.Ph.FIGHT
			for i in sim.tanks.size():
				sim.tanks[i].alive = i == who or sim.mates(sim.tanks[i], sim.tanks[who])
		rounds.append(_finish(sim))
		if Modes.teams(mode):  # sides 0 and 1
			rounds[-1].win = Modes.side(mode, sim.winner)
		var ends: Array = sim.tanks if not Modes.teams(mode) else [0, 1].map(func(k): return sim.tanks.filter(func(p): return Modes.side(mode, p.c) == k)[0])
		rounds[-1].score = ends.map(func(p): return [p.wins, p.half])
		var champ := sim.by_colour(sim.winner)
		if champ and champ.wins >= sim.target:
			break
		if not sim.scored():
			sim.start_round()
			continue
		sim.bolts.clear()
		sim._start_draft()
		for p in sim.tanks:
			if p.offer:
				sim.choose(p, sim._bot_pick(p))
		sim.start_round()
	return {"mode": Modes.LIST[mode].name, "players": 2 if Modes.teams(mode) else players, "need": Modes.need(mode, players), "target": sim.target, "better": OS.get_environment("BETTER") != "", "rounds": rounds}


## How strong a tank gets after k real drafts: against a tank with no cards, or against one just as far along.
func _ladder(g: int) -> Dictionary:
	var sim := _sim()
	for i in 2:
		sim.add("bot%d" % i, "P%d" % i, true)
	var k: int = [0, 1, 2, 3, 4, 6, 8][(g >> 1) % 7]
	var even := g % 2 == 0
	for p in (sim.tanks if even else sim.tanks.slice(0, 1)):
		for i in k:
			_take(sim, p)
	sim.start_round()
	var s: Dictionary = sim.tanks[0].s
	var row := _finish(sim)
	row.merge({"k": k, "even": even, "hp": s.hp, "dps": s.dmg * s.n / s.rate})
	return row


## A round of Boss Fight in which the boss has 0 to 8 upgrades and the others up to two more or fewer, all with a starter and through real drafts.
## GAP=0 gives everybody the same number. `bosses.py` says how the boss's chances change with them, and which ones are too good on a boss.
func _hunt(players: int) -> Dictionary:
	var sim := _sim()
	for i in players:
		sim.add("bot%d" % i, "P%d" % i, true)
	sim.set_mode(mode)
	sim.custom.starters = 1
	var k := randi_range(0, 8)
	var gap := int(OS.get_environment("GAP")) if OS.get_environment("GAP") else 2
	var h := clampi(k + randi_range(-gap, gap), 0, 9)
	for p in sim.tanks:
		p.cards = [Cards.at(Cards.STARTERS.pick_random())]
		while p.cards.size() < 1 + (k if p == sim.tanks[0] else h):
			_take(sim, p)
	_only_maps(sim)
	sim.winner = sim.tanks[0].c  # so it is the boss
	sim.start_round()
	assert(sim.boss == sim.tanks[0].c)
	var s: Dictionary = sim.tanks[0].s
	var foe := sim.tanks.slice(1).map(func(p): return p.s)
	var row := _finish(sim)
	row.merge({"k": k, "h": h, "kind": Bosses.who(sim.boss_kind).id, "hp": s.hp, "dps": s.dmg * s.n / s.rate, "foe_hp": foe.map(func(x): return x.hp).max(), "foe_dps": foe.map(func(x): return x.dmg * x.n / x.rate).max()})
	return row


## One upgrade through the game's own draft, taking a fusion when offered.
func _take(sim: Fighter, p: Sim.Tank) -> void:
	sim.winner = -1
	var offer: Array = sim._deal(p)
	var pick: int = offer.pick_random()
	for c in offer:
		if Cards.fusion_with(p.cards, c) >= 0:
			pick = c
	p.cards.append(pick)


## No fighting, only ten picks in a row by a tank that is one point behind: what builds turn into.
func _drafts() -> Dictionary:
	var sim := _sim()
	var p := sim.add("bot0", "P0", true)
	sim.add("bot1", "P1", true).wins = 1
	var after := []
	var loyal := OS.get_environment("PICK") == "class"
	for i in 10:
		p.offer = sim._deal(p)
		var own: Array = p.offer.filter(func(c): return Cards.LIST[c].has("becomes") or Cards.LIST[c].has("class"))
		p.cards.append(own[0] if loyal and own else p.offer[sim._bot_pick(p)])
		var kinds := {}
		for c in p.cards:
			kinds[c] = true
		after.append([p.cards.size() - kinds.size(), Cards.fusions(p.cards).size(), p.cards.map(func(c): return p.cards.count(c)).max(),
			p.cards.filter(func(c): return Cards.LIST[c].has("class")).size(), int(p.cards.any(func(c): return Cards.LIST[c].get("master", false)))])
	return {"after": after}
