extends SceneTree
## Plays short rounds with one card at a time and writes down how they went, to find cards and rules that nobody would notice.
##   godot --headless -s tests/balance/feel.gd -- <cards|rules|pairs> <seconds to run> <output file> <seed>
## `cards`: one tank has the card and the other has nothing. Cards of a class are compared with the class alone.
## `rules`: three tanks with two random cards each, and one house rule. Read it with `feel.py`. ONLY="Hat,Fog" tests only those names.
## `pairs`: like `rules`, late in a match: five cards each, and one or two rules. Read it with `mess.py`. ONLY="ice+moon,fog+hide" plays just those.
## STARTER=1 gives the cards as starters are, with ONLY for those in Cards.STARTERS.
## BOTS=easy|normal|hard says how the bots play. Normal ones if not set.

const DT := 1.0 / 60.0
const Fighter := preload("fighter_sim.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[3]))
	var pairs := a[0] == "pairs"
	var rules := a[0] == "rules" or pairs
	var skill := OS.get_environment("BOTS") if OS.get_environment("BOTS") else "normal"
	var only := OS.get_environment("ONLY").split(",", false)
	var ups := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind != "rule" and not Cards.LIST[i].get("team", false))
	var pool := Cards.laws().filter(func(i): return not Cards.LIST[i].get("team", false)) if rules else ups
	if only and not pairs:
		pool = pool.filter(func(i): return Array(only).has(Cards.LIST[i].name))
	var sets := [["", []]]  # what it is compared with comes up as often as four cards
	for i in 3:
		sets.append(sets[0])
	for c in pool:
		var kind: String = Cards.LIST[c].get("class", "")
		sets.append([Cards.LIST[c].id, ([Cards.at(kind)] if kind else []) + [c]])
	if pairs:
		sets = []
		for i in pool.size():
			for j in i:
				sets.append(["%s+%s" % [Cards.LIST[pool[j]].id, Cards.LIST[pool[i]].id], [pool[j], pool[i]]])
			for k in 3:  # each rule by itself comes up more often than one pair
				sets.append([Cards.LIST[pool[i]].id, [pool[i]]])
		if only:
			sets = Array(only).map(func(w): return [w, Array(w.split("+")).map(func(id): return Cards.at(id))])
		seed(7)  # the same order for everyone, so that several copies with other seeds don't play the same pairs
		sets.shuffle()
		seed(int(a[3]))
	var out := FileAccess.open(a[2], FileAccess.WRITE)
	var until := Time.get_ticks_msec() + int(a[1]) * 1000
	var g := int(a[3]) * 31
	while Time.get_ticks_msec() < until:
		var pick: Array = sets[g % sets.size()]
		g += 1
		var sim := Fighter.new(5)
		sim.skill = Sim.SKILLS.find_custom(func(k): return k.name.to_lower() == skill)
		sim.custom.classes = 1
		for i in 3 if rules else 2:
			sim.add("b%d" % i, "B%d" % i, true)
		sim.set_mode(0)
		if rules:
			sim.rules = pick[1].duplicate()
			for p in sim.tanks:
				while p.cards.size() < (5 if pairs else 2):
					var c: int = ups.pick_random()
					if Cards.fits(c, p.cards, true) and (pairs or not Cards.LIST[c].has("becomes")) and p.cards.count(c) == 0:
						p.cards.append(c)
		else:
			sim.tanks[0].cards = pick[1].duplicate()
			sim.custom.starters = int(OS.get_environment("STARTER") == "1")
		sim.start_round()
		out.store_line(JSON.stringify({"card": pick[0], "class": "" if rules or not pick[1] else Cards.LIST[pick[1][0]].id, "x": _watch(sim, rules)}))
	quit()


## What a round was like, in numbers. With one card it is about the tank that has it and the other one, with a rule about everyone.
func _watch(sim: Fighter, all: bool) -> Dictionary:
	var x := {}
	var add := func(k: String, v: float) -> void: x[k] = x.get(k, 0.0) + v
	var n := 0
	var time := 0.0
	var seen := 0
	var was := {}
	var hits := 0
	while sim.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and time < 90.0:
		for p in sim.tanks:
			was[p] = [p.hp, p.pos, p.alive]
		sim.step(DT)
		for e in sim.events:
			if e[0] <= seen:
				continue
			seen = e[0]
			var who: String = "" if all or e.size() < 5 else "own " if e[4] == sim.tanks[0].c else "foe "
			match e[1]:
				Sim.Ev.WARD: add.call(who + "wards", 1.0)
				Sim.Ev.HOP: add.call(who + "hops", 1.0)
				Sim.Ev.REFLECT: add.call("bolts sent back", 1.0)
				Sim.Ev.BOOM: add.call("explosions", 1.0)
				Sim.Ev.HIT:
					add.call(who + "hits", 1.0)
					hits += 1
		if sim.ph != Sim.Ph.FIGHT:
			continue
		time += DT
		n += 1
		for p in sim.tanks:
			if not p.alive:
				continue
			var who := "" if all else "own " if p == sim.tanks[0] else "foe "
			var by := func(v: float) -> float: return v / (3.0 if all else 1.0)
			add.call(who + "speed", by.call(p.vel.length() if p.air <= 0.0 else p.hop_vel.length()))
			add.call(who + "in the air", by.call(float(p.air > 0.0)))
			add.call(who + "helpless", by.call(float(p.ice > 0.0 or p.slow > 0.0 or p.muddle > 0.0 or p.fumble > 0.0 or p.held > 0.0 or p.stuck)))
			add.call(who + "pushed", by.call(maxf(0.0, p.vel.length() - p.s.spd * 1.15)))
			if all:
				# How far from where it steers: 0 goes just there, 1 is as far off as it can drive itself.
				var went: Vector2 = (p.pos - was[p][1]) / DT
				var wish: Vector2 = p.hop_vel if p.air > 0.0 and p.hop_vel != Vector2.ZERO else p.move * p.s.spd * (-1.0 if p.s.flip else 1.0)
				add.call("off course", by.call(minf(2.0, went.distance_to(wish) / p.s.spd)))
				add.call("bolts near", by.call(float(sim.bolts.filter(func(b): return b.o != p and b.pos.distance_squared_to(p.pos) < 40000.0).size())))
			var lost: float = was[p][0] - p.hp
			if was[p][2]:
				add.call(who + ("healed" if lost < 0.0 else "hurt"), absf(lost))
		if n % 5 == 0:
			var live := sim.tanks.filter(func(p): return p.alive)
			var walls := sim.live_walls(sim.map, sim.broken, sim.t)
			for i in live.size():
				for j in i:
					var share := 5.0 / (live.size() * (live.size() - 1) / 2.0)
					add.call("distance", live[i].pos.distance_to(live[j].pos) * share)
					add.call("behind cover", float(not sim._open(live[i].pos, live[j].pos, 8.0, walls)) * share)
			add.call("things on the floor", 5.0 * (sim.mines.size() + sim.puddles.size() / 8.0 + sim.gnomes.size() + sim.twins.size() + sim.stars.size() + sim.snacks.size() + sim.flowers.size()))
		for b in sim.bolts:
			var who := "" if all else "own " if b.o == sim.tanks[0] else "foe "
			add.call(who + "bolts in the air", 1.0)
			add.call(who + "bolt speed", b.vel.length())
			add.call(who + "bolt size", b.r)
	for w in [""] if all else ["own ", "foe "]:
		var many: float = x.get(w + "bolts in the air", 0.0)
		for k in ["bolt speed", "bolt size"]:
			x[w + k] = x.get(w + k, 0.0) / many if many else -1.0
	for k in x:
		if not k.contains("bolt s") or k == "bolts sent back":
			x[k] /= maxf(1.0, float(n)) if not k.contains("hops") and not k.contains("wards") and not k.contains("hits") and not k.contains("sent") and not k.contains("explosions") and not k.contains("healed") and not k.contains("hurt") else maxf(0.5, time)
	for w in ["own ", "foe "] if not all else [""]:  # how much one hit takes
		x[w + "seconds"] = time
	if all:
		var casts: float = sim.tanks.reduce(func(n, p): return n + p.casts, 0.0)
		var hurt: float = sim.dealt.values().reduce(func(a, b): return a + b, 0.0) + sim.other
		x["casts that hit"] = hits / maxf(1.0, casts)
		x["hurt by nobody"] = sim.other / maxf(1.0, hurt)
		x["draw"] = float(sim.winner < 0)
	x["won"] = float(sim.winner == sim.tanks[0].c)
	return x
