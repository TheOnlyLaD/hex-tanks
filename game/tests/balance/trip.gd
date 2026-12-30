extends SceneTree
## Plays the solo adventure from start to end, or random fights of one tank against a side. One line of JSON for each. See README.md.
## godot --headless -s tests/balance/trip.gd -- runs|fights <seconds to run> <output file> <seed>
## BOTS=easy|normal|hard says how good the player is, LEVEL=0|1|2 which line of Quest.LEVELS. A mix of all if not set.
## TROUBLE=1 to 5 adds that many steps of extra trouble, MIXED=1 has the bosses of a second run.
## CLASS=<id of a class card> takes that class as the first upgrade, CLASS=none never takes one.
## BARE=1 takes the upgrades of every other boss away, to see what they are worth to it.
## TRY=<file> multiplies the numbers in Quest.STAGES, to try others without editing them: see trip_tune.py.

const TripSim := preload("trip_sim.gd")
const DT := 1.0 / 60.0
const LONGEST := 120.0       ## Seconds until a fight counts as stuck, and as lost.
var _only := -1              # the one level of player to test, or -1 for all
var _try := {}               # {"fight": [[health, damage] for each chapter], "tough": ..., "boss": ...}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[3]))
	_only = Sim.SKILLS.find_custom(func(k): return k.name.to_lower() == OS.get_environment("BOTS"))
	var levels := range(Quest.LEVELS.size()) if not OS.get_environment("LEVEL") else [int(OS.get_environment("LEVEL"))]
	if OS.get_environment("TRY"):
		_try = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("TRY")))
	var out := FileAccess.open(a[2], FileAccess.WRITE)
	var until := Time.get_ticks_msec() + int(a[1]) * 1000
	var g := 0
	while Time.get_ticks_msec() < until:
		var player := _only if _only >= 0 else g % Sim.SKILLS.size()
		out.store_line(JSON.stringify(_run(player, levels[g / 3 % levels.size()]) if a[0] == "runs" else _any_fight()))
		g += 1
	quit()


## A random fight, to learn what makes one hard. Only ones that could go either way, because a sure win or loss teaches little.
func _any_fight() -> Dictionary:
	var foes: Array
	var level: int
	var cards: int
	var finds := Treasures.LIST.filter(func(f): return not f.has("run") and not f.id in ["carbon", "cauldron"]).map(func(f): return f.id)
	finds.shuffle()
	finds = finds.slice(0, randi_range(0, 5))
	while true:
		level = randi_range(0, 2) if _only < 0 else _only
		cards = randi_range(0, 10)
		foes = _any_foes()
		if absf(_edge(level, cards, foes) + 0.4 * finds.size()) < 1.4:
			break
	var big: bool = foes[0].get("big", false)
	var sim := _party(level, foes)
	for i in cards:
		_take(sim, sim.hero)
	sim.finds = finds
	if randf() < 0.6:
		sim.ground = Maps.solo("", "boss" if big else "fight").pick_random()
	var row := _fight(sim)
	row.merge({"level": level, "foes": foes, "cards": cards, "finds": finds})
	return row


func _any_foes() -> Array:
	var foes := []
	var big := randf() < 0.4
	var one := {"level": randi_range(0, 2), "cards": randi_range(0, 8), "hp": randf_range(0.5, 2.5), "dmg": randf_range(0.25, 0.9)}
	for i in randi_range(0, 2) if big else randi_range(1, 3):
		foes.append(one)
	if big:
		foes.push_front({"level": one.level, "cards": one.cards, "hp": randf_range(2.0, 8.0), "dmg": one.dmg, "big": true})
	return foes


## About how much better the hero is than the foes: 0 is an even fight. Worked out with trip_report.py.
func _edge(level: int, cards: int, foes: Array) -> float:
	var lead: Dictionary = foes[0]
	var small := foes.filter(func(f): return not f.get("big", false))
	var v: float = 0.13 + [0.0, 2.6, 3.9][level] - [0.0, 3.0, 3.95][lead.level] + 0.41 * (cards - lead.cards) - 1.2 * log(lead.dmg) / log(2.0)
	if small:
		v -= 1.3 * log(small[0].hp) / log(2.0)
	if small.size() < foes.size():
		return v - 0.3 - 1.15 * log(lead.hp) / log(2.0) - 0.9 * small.size()
	return v - 1.75 * (small.size() - 1)


## A whole adventure. "over" is the number of the battle that ended it, or -1 if it was finished. It goes on with full hearts
## after that, so that late chapters are seen as often as early ones.
func _run(player: int, level: int) -> Dictionary:
	var sim := QuestSim.new()
	sim.begin("Tester", level, {}, int(OS.get_environment("TROUBLE")), OS.get_environment("MIXED") != "")
	sim.you.bot = true
	sim.you.skill = player
	var battles := []
	var over := -1
	var minutes := 0.0
	while sim.at != "won" and battles.size() < 80:
		if sim.at == "battle":
			battles.append(_battle(sim))
			if sim.run.hearts <= 0:
				if over < 0:
					over = battles.size() - 1
					minutes = sim.run.seconds / 60.0
				sim.run.hearts = sim.run.max_hearts
				sim.run.todo = ["cards"]
				sim._next()
		elif not sim.pick(_choice(sim)):
			break
	return {"class": Cards.class_of(sim.you.cards), "player": player, "level": level, "over": over if sim.at == "won" or over >= 0 else -2, "minutes": minutes if over >= 0 else sim.run.seconds / 60.0,
		"battles": battles, "cards": sim.run.cards, "finds": sim.run.finds, "lost": sim.run.hearts_lost}


func _choice(sim: QuestSim) -> int:
	var want := OS.get_environment("CLASS")
	if want and sim.at == "cards" and sim.run.todo[0] in ["card", "class"]:
		var classes := sim.offer.filter(func(c): return Cards.LIST[c].has("becomes"))
		if want == "none":
			sim.offer = sim.offer.filter(func(c): return not c in classes)
			if sim.offer.is_empty():
				sim.offer = sim._some(range(Cards.LIST.size()).filter(func(c): return Cards.LIST[c].get("tier", "") == "common" and not Cards.LIST[c].has("class")), 3)
		elif Cards.class_of(sim.you.cards) == "":
			sim.offer = [Cards.at(want)]
	return sim.bot_choice()


func _battle(sim: QuestSim) -> Dictionary:
	var you := sim.you
	var row := {"chapter": sim.run.chapter, "stop": sim.stop, "tries": sim.run.tries, "foes": sim.tanks.slice(1).map(func(p): return p.name), "map": sim.map, "twist": sim.run.twist,
		"cards": you.cards.size(), "finds": sim.finds.duplicate(), "hearts": sim.run.hearts, "rule": sim.run.rule}
	var more: Array = _try[sim.stop][sim.run.chapter] if _try.has(sim.stop) else [1.0, 1.0]
	row.more = more
	if sim.stop == "boss" and OS.get_environment("BARE") and randf() < 0.5:
		sim.tanks[1].cards = []
		sim._dress(sim.tanks[1])
		sim.tanks[1].hp = sim.tanks[1].s.hp
	row.has = sim.tanks[1].cards.map(func(c): return Cards.LIST[c].id)
	for p in sim.tanks.slice(1):
		p.s.hp *= more[0]
		p.s.dmg *= more[1]
		p.hp = p.s.hp
	var lost: int = sim.run.hearts_lost
	sim.tm = 0.0
	while sim.at == "battle":
		sim.step(DT)
		if sim.ph == Sim.Ph.FIGHT:
			row.len = sim.clock
			row.left = maxf(0.0, you.hp) / you.s.hp if you.alive else 0.0
			if sim.clock > LONGEST:
				row.stuck = true
				sim._hurt(you, 9999.0, null)
		elif sim.ph == Sim.Ph.OVER:
			row.goal = int(sim.goal_winner() >= 0)
			sim.tm = minf(sim.tm, 0.0)
	row.won = int(sim.run.hearts_lost == lost)
	return row


func _party(level: int, foes: Array) -> TripSim:
	var sim := TripSim.new(5)
	sim.hero = sim.add("bot0", "P0", true)
	sim.hero.skill = level
	sim.finder_c = sim.hero.c
	for i in foes.size():
		var p := sim.add("bot%d" % (i + 1), "P%d" % (i + 1), true)
		p.skill = int(foes[i].level)
		sim.boost[p] = foes[i]
		for k in int(foes[i].cards):
			p.cards.append_array(sim._draw([["spell", "part"].pick_random()], p.cards))
	return sim


## An upgrade from the game's own offer, chosen the way a bot chooses.
func _take(sim: TripSim, p: Sim.Tank) -> void:
	sim.winner = -1
	p.offer = sim._deal(p)
	p.cards.append(p.offer[sim._bot_pick(p)])
	Cards.trim(p.cards)


func _fight(sim: TripSim) -> Dictionary:
	sim.start_round()
	sim.tm = 0.0
	while sim.outcome() < 0 and sim.clock < LONGEST and sim.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT]:
		sim.step(DT)
	var h := sim.hero
	return {"won": int(sim.outcome() == 1), "left": maxf(0.0, h.hp) / h.s.hp if h.alive else 0.0, "len": sim.clock, "map": sim.map,
		"stuck": sim.outcome() < 0, "why": sim.why}
