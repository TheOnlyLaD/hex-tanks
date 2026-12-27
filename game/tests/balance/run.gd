extends SceneTree
## Plays bot rounds or matches and writes one line of JSON for each. See README.md.
## godot --headless -s tests/balance/run.gd -- rounds|matches|ladder <seconds to run> <output file> <seed> [basic|2v2|chaos|boss]

const Fighter := preload("fighter_sim.gd")
const DT := 1.0 / 60.0
var basic := false
var mode := 0
var ups := []
var rule_ids := []


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in Cards.LIST.size():
		(rule_ids if Cards.LIST[i].kind == "rule" else ups).append(i)
	seed(int(a[3]))
	basic = a.size() > 4 and a[4] == "basic"
	if a.size() > 4 and not basic:
		mode = Modes.LIST.find_custom(func(m): return str(m.name).to_lower().contains(a[4]))
		assert(mode > 0)
	var out := FileAccess.open(a[2], FileAccess.WRITE)
	var until := Time.get_ticks_msec() + int(a[1]) * 1000
	var g := 0
	while Time.get_ticks_msec() < until:
		var row: Dictionary = _round(2 + g % 3) if a[0] == "rounds" else _ladder(g) if a[0] == "ladder" else _match(4 if Modes.teams(mode) else (3 + g % 2 if Modes.boss_mode(mode) else 2 + g % 3))
		out.store_line(JSON.stringify(row))
		g += 1
	quit()


func _deck(n: int) -> Array:
	var d := []
	if n >= 2 and randf() < 0.45:  # plenty of fusions, so each gets enough rounds
		for id in Cards.FUSIONS.pick_random().need:
			d.append(Cards.at(id))
	while d.size() < n:
		var c: int = ups.pick_random()
		if d.count(c) < (1 if Cards.LIST[c].get("once", false) else 2):
			d.append(c)
	return d


func _round(players: int) -> Dictionary:
	var sim := Fighter.new(5)
	sim.basic = basic
	for i in players:
		sim.add("bot%d" % i, "P%d" % i, true)
	var pool := rule_ids.duplicate()
	pool = pool.filter(func(c): return Cards.LIST[c].get("min", 0) <= players)
	pool.shuffle()
	sim.rules = pool.slice(0, [0, 0, 1, 1, 2, 3, 4, 5].pick_random())
	var size := randi_range(0, 5)
	for p in sim.tanks:
		p.cards = _deck(clampi(size + randi_range(-1, 1), 0, 6))
	sim.start_round()
	return _finish(sim)


func _finish(sim: Fighter) -> Dictionary:
	sim.tm = 0.0
	var steps := 0
	while sim.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and steps < 60 * 150:
		sim.step(DT)
		steps += 1
	return {"map": sim.map, "boss": sim.boss, "rules": sim.rules.map(func(c): return Cards.LIST[c].id), "len": sim.clock, "win": sim.winner,
		"stuck": sim.ph == Sim.Ph.FIGHT, "why": sim.why.values(), "dealt": sim.dealt.values().reduce(func(a, b): return a + b, 0.0), "friendly": sim.friendly,
		"decks": sim.tanks.map(func(p): return p.cards.map(func(c): return Cards.LIST[c].id)),
		"fused": sim.tanks.map(func(p): return Cards.fusions(p.cards).map(func(f): return Cards.FUSIONS[f].name))}


## A full match through the real draft. Bots take a fusion when offered one, otherwise pick at random.
func _match(players: int) -> Dictionary:
	var sim := Fighter.new(5)
	sim.basic = basic
	for i in players:
		sim.add("bot%d" % i, "P%d" % i, true)
	sim.set_mode(mode)
	sim.start_match()
	var rounds := []
	while sim.ph != Sim.Ph.WIN and rounds.size() < 60:
		rounds.append(_finish(sim))
		if Modes.teams(mode):  # sides 0 and 1
			rounds[-1].win = Modes.side(mode, sim.winner)
		var champ := sim.by_colour(sim.winner)
		if champ and champ.wins >= sim.target:
			break
		if not sim.scored():
			sim.start_round()
			continue
		sim.bolts.clear()
		sim._start_draft()
		for p in sim.tanks:
			var k := randi() % 3
			for i in 3:
				if Cards.LIST[p.offer[i]].kind != "rule" and Cards.fusion_with(p.cards, p.offer[i]) >= 0:
					k = i
			if p.offer:
				sim.choose(p, k)
		sim.start_round()
	return {"mode": Modes.LIST[mode].name, "players": 2 if Modes.teams(mode) else players, "rounds": rounds}


## How strong a tank gets after k real drafts: against a tank with no cards, or against one just as far along.
func _ladder(g: int) -> Dictionary:
	var sim := Fighter.new(5)
	sim.basic = basic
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


## One upgrade through the game's own draft, taking a fusion when offered.
func _take(sim: Fighter, p: Sim.Tank) -> void:
	sim.winner = -1
	var offer: Array = sim._deal(p)
	var pick: int = offer.pick_random()
	for c in offer:
		if Cards.fusion_with(p.cards, c) >= 0:
			pick = c
	p.cards.append(pick)
