class_name QuestSim
extends Sim
## The solo adventure: one player against a run of battles, with the normal rules inside each battle. No screens and no files here,
## so a test can play a whole run: begin(), then step() while `at` is "battle" and pick() whenever it is anything else.
##
##   at          what is going on: "map", "battle", "cards", "treasure", "won" or "lost"
##   offer       what pick() chooses from: the kinds of stop in this column, card positions, or treasure ids
##   run         everything that lasts, plain data that can be saved as it is and given to begin() again
##   turn        goes up whenever `at` or the offer changes
##   news        signal: "start", "battle" (each one won), "lost_battle", "won", "lost"
##
## The player is `you`, colour slot 0. Everyone else is one side, see mates().

signal news(what: String, facts: Dictionary)

const VERSION := 1
const NEVER := 1.0e9         ## The countdown while a screen is up.
const INTRO := 2.4           ## Seconds of "Snippy and Paperclip" before a battle, and before a boss.
const BOSS_INTRO := 3.6

var run := {}
var at := "map"
var offer: Array = []
var turn := 0
var you: Tank
var line := ""               ## a sentence for the screen
var stop := ""               ## the kind of battle being fought
var _boss_kind := -1


## A new run, or a saved one. `level` is a position in Quest.LEVELS.
func begin(player_name: String, level := 1, saved := {}) -> void:
	mode = 0
	you = add("me", player_name)
	run = saved if saved else {
		"version": VERSION, "level": level, "chapter": 0, "path": Quest.path(), "taken": [],
		"hearts": Quest.LEVELS[level].hearts, "max_hearts": Quest.LEVELS[level].hearts,
		"cards": [], "finds": [], "rule": "", "maps": [], "tries": 0,
		"todo": ["treasure"], "offer": [], "swaps": 0,
		"battles": 0, "kills": 0, "hearts_lost": 0, "seconds": 0.0,
	}
	ph = Ph.COUNT
	tm = NEVER
	map = _some_map("fight")
	_dress()
	_place()
	if not saved:
		news.emit("start", {})
	if run.offer and run.todo:  # saved in the middle of a pick: the same cards again
		_show(run.todo[0], run.offer)
	else:
		_next()


## Whether begin() can go on from this. It may come from another version of the game.
static func fits(saved: Variant) -> bool:
	return saved is Dictionary and saved.get("version") == VERSION and saved.get("hearts", 0) > 0 \
		and saved.cards.all(func(id): return Cards.at(id) >= 0) and (saved.rule == "" or Cards.at(saved.rule) >= 0) \
		and saved.chapter < Quest.CHAPTERS.size() and (saved.offer.is_empty() or not saved.todo.is_empty())


# --- between battles ---

## Chooses from `offer`. Returns whether that was possible.
func pick(k: int) -> bool:
	if at == "battle" or k < 0 or k >= offer.size():
		return false
	match at:
		"map":
			run.taken.append(offer[k])
			run.tries = 0
			_enter(offer[k])
			return true
		"cards":
			var c: int = offer[k]
			if Cards.LIST[c].kind == "rule":
				run.rule = Cards.LIST[c].id
			else:
				var f := Cards.fusion_with(you.cards, c)
				run.cards.append(Cards.LIST[c].id)
				if run.cards.size() > Cards.MAX_UPGRADES:
					run.cards.pop_front()
				if f >= 0:
					_event(Ev.FUSE, Vector2.ZERO, you.c, f)
			_event(Ev.PICK, Vector2.ZERO, you.c)
		"treasure":
			var had := _total("lives")
			run.finds.append(offer[k])
			run.max_hearts += _total("lives") - had
			run.hearts += _total("lives") - had
		_:
			return false
	run.todo.pop_front()
	run.offer = []
	_dress()
	_next()
	return true


## Other cards or treasures instead of these.
func reroll() -> bool:
	if run.swaps <= 0 or not at in ["cards", "treasure"]:
		return false
	run.swaps -= 1
	_deal_for(run.todo[0])
	return true


## What a bot would choose. For tests.
func bot_choice() -> int:
	match at:
		"cards":
			you.offer = offer
			return _bot_pick(you)
		"map":
			if run.hearts < run.max_hearts and offer.has("rest"):
				return offer.find("rest")
	return randi() % maxi(1, offer.size())


## The player's own things, as they are now.
func _dress() -> void:
	you.cards = run.cards.map(func(id): return Cards.at(id))
	rules = [Cards.at(run.rule)] if run.rule else []


## The next thing to do: a pick that is still open, the map, or the end.
func _next() -> void:
	if run.todo:
		_deal_for(run.todo[0])
		return
	if run.hearts <= 0:
		_end("lost")
		return
	var chapter: Array = run.path[run.chapter]
	if run.taken.size() >= chapter.size():
		run.taken = []
		run.chapter += 1
		if run.chapter >= run.path.size():
			_end("won")
			return
		chapter = run.path[run.chapter]
	_show("map", chapter[run.taken.size()])


func _deal_for(what: String) -> void:
	winner = -1
	var got := []
	match what:
		"treasure":
			got = _treasures()
			if got.is_empty():  # they have them all
				run.todo[0] = "cards"
				_deal_for("cards")
				return
		"rule":
			got = _draw(["rule", "rule", "rule"], rules + _unfit())
		_:
			got = _deal(you)
			for i in _total("choices"):
				got.append_array(_draw([["spell", "part"].pick_random()], got + _full(), you.cards))
	run.offer = got
	_show(what, got)


## Cards the player can't have again.
func _full() -> Array:
	return you.cards.filter(func(c): return you.cards.count(c) >= Cards.MAX_COPIES or Cards.LIST[c].get("once", false))


func _show(what: String, from: Array) -> void:
	at = "cards" if what == "rule" else what
	offer = from
	if what == "rule":
		line = "You won, so you make a rule for the next chapter. It counts for you too."
	elif what != "map" and at != "cards":
		line = "Something for the road." if run.battles == 0 else ""
	ph = Ph.COUNT
	tm = NEVER
	round_no += 1
	turn += 1
	line = line if what != "map" else (line if run.tries else "")


func _end(how: String) -> void:
	at = how
	offer = []
	line = ""
	ph = Ph.COUNT
	tm = NEVER
	turn += 1
	news.emit(how, {"hearts_lost": run.hearts_lost, "seconds": roundi(run.seconds), "battles": run.battles, "cards": run.cards.size()})


func _enter(kind: String) -> void:
	line = ""
	match kind:
		"rest":
			if run.hearts < run.max_hearts:
				run.hearts += 1
			else:
				run.todo.append("cards")
			_next()
		"treasure":
			run.todo.append("treasure")
			_next()
		_:
			_fight_at(kind)


# --- battles ---

func _fight_at(kind: String) -> void:
	stop = kind
	at = "battle"
	offer = []
	turn += 1
	_boss_kind = -1
	_feud = {}
	tanks.assign([you])
	_new_tally(you)
	_dress()
	var chapter: Dictionary = Quest.CHAPTERS[run.chapter]
	var plan: Dictionary = Quest.STAGES[run.chapter][kind]
	var who: Array = chapter.foes.duplicate()
	who.shuffle()
	var many := 1
	if kind == "fight" and not (run.battles == 0 and run.hearts_lost == 0):  # the very first one is a duel
		many = Quest.crowd(run.chapter)
	elif kind == "boss":
		_boss_kind = Bosses.at(chapter.boss)
		var giant := _foe(Bosses.LIST[_boss_kind].name, _some_cards(plan.cards), plan.skill)
		giant.set_meta("tough", [plan.hp, plan.dmg])
		many = plan.helpers
	for i in many:
		var cards: Array = who[i].cards.slice(0, plan.cards).map(func(id): return Cards.at(id))
		if many == 3:  # small ones, so there is room to get away
			cards = [Cards.at("tiny")] + cards.slice(0, 3)
		var foe := _foe(who[i].name, cards, plan.skill)
		var weak: Dictionary = Quest.HELPER if kind == "boss" else {"hp": plan.hp * Quest.GROUPS[many].hp, "dmg": plan.dmg * Quest.GROUPS[many].dmg}
		foe.set_meta("tough", [weak.hp, weak.dmg])
	ph = Ph.COUNT
	start_round()


func _foe(foe_name: String, cards: Array, level: int) -> Tank:
	var p := add("foe%d" % tanks.size(), foe_name, true)
	p.name = foe_name  # a boss's name is longer than a player's may be
	p.cards = cards
	p.skill = level
	return p


func _some_cards(many: int) -> Array:
	return _draw(["spell", "part", "spell", "part"].slice(0, many), [])


## A map of this chapter it hasn't used yet, if there is one.
func _some_map(kind: String) -> int:
	var place: String = Quest.CHAPTERS[run.chapter].place
	var made := Maps.solo(place, "boss" if kind == "boss" else "fight")
	if kind != "boss":  # the ones made for it first, then the usual ones from the same place
		var fresh := made.filter(func(m): return not run.maps.has(m))
		if fresh:
			return fresh.pick_random()
	var all := made if kind == "boss" and made else Maps.fitting(2).filter(func(m): return Maps.LIST[m].get("place", "craft") == place)
	var left := all.filter(func(m): return not run.maps.has(m))
	return (left if left else all).pick_random()


func _next_map() -> int:
	var m := _some_map(stop)
	run.maps.append(m)
	return m


func _next_boss() -> int:
	return tanks[1].c if stop == "boss" else -1


func _seat() -> void:
	var spots := Maps.seats(map)
	for i in tanks.size():
		tanks[i].pos = spots[i]
	for p in tanks:
		p.h = p.pos.angle_to_point(tanks[1].pos if p == you else you.pos)
		p.aim = p.h


func start_round() -> void:
	super()
	var level: Dictionary = Quest.LEVELS[run.level]
	for p in tanks:
		p.wins = 0
		p.half = Modes.need(mode) - 1 if stop == "boss" else 0  # only a boss fight ends with a replay
		if p != you:
			var tough: Array = p.get_meta("tough")
			p.s.hp *= tough[0] * level.hp * pow(Quest.TIRED, run.tries)
			p.s.dmg *= tough[1] * level.dmg
			p.hp = p.s.hp
	tm = BOSS_INTRO if stop == "boss" else INTRO


func step(dt: float) -> void:
	if at == "battle":
		run.seconds += dt
	super(dt)


## Everyone else is on one side.
func mates(a: Tank, b: Tank) -> bool:
	return a != null and b != null and a != b and a != you and b != you


## Going down together with the last of them still counts as a win.
func _result() -> int:
	if not tanks.any(func(p): return p.alive and p != you):
		return you.c
	if you.alive:
		return -2
	return tanks.filter(func(p): return p.alive)[0].c


func _after_round() -> void:
	if tm > (0.0 if scored() else OVER_TIME - QUICK_OVER):
		return
	var won := winner == you.c
	var boss_won := won and stop == "boss"
	run.kills += roundi(you.tally.kills)
	run.swaps = _total("rerolls")
	if won:
		run.battles += 1
		run.tries = 0
		run.todo.append("cards")
		line = "You won! Bolt something on."
		if stop != "fight":
			run.todo.append("treasure")
		if boss_won:
			if run.chapter == Quest.CHAPTERS.size() - 1:
				run.todo = []
			else:
				run.hearts = mini(run.max_hearts, run.hearts + Quest.HEART_AFTER_BOSS)
				run.todo.append("rule")
	else:
		run.hearts -= 1
		run.hearts_lost += 1
		run.tries += 1
		run.taken.pop_back()
		if run.hearts > 0:
			run.todo.append("cards")
			line = "That cost you a heart. But losers get an upgrade, and %s getting tired." % ("they are" if tanks.size() > 2 else tanks[1].name + " is")
	tanks.assign([you])
	boss = -1
	bolts.clear()
	news.emit("battle" if won else "lost_battle", {"boss": boss_won, "hurt": roundi(you.tally.taken)})
	_next()


# --- treasures ---

func _treasures() -> Array:
	return Treasures.offer(run.finds, 3)


func _total(what: String) -> int:
	return int(Treasures.total(run.finds, what))


func _unfit() -> Array:
	return super() + Quest.NO_RULES.map(func(id): return Cards.at(id))


# --- for the screens ---

func roster() -> Dictionary:
	var r := super()
	r.solo = true
	r.quest = {"title": "Chapter %d: %s" % [run.chapter + 1, Quest.CHAPTERS[mini(run.chapter, Quest.CHAPTERS.size() - 1)].name], "hearts": run.hearts, "max_hearts": run.max_hearts}
	r.quest.merge(_words())
	return r


## What the banners say in a battle: a big and a small line before it, and one line after it.
func _words() -> Dictionary:
	if at != "battle" or tanks.size() < 2:
		return {"big": "", "small": "", "over": ""}
	var foes := tanks.filter(func(p): return p != you).map(func(p): return p.name)
	var small := ""
	if stop == "boss":
		small = Bosses.LIST[_boss_kind].text
	elif stop == "tough":
		small = "A tough one. There is a treasure in it."
	elif run.rule:
		small = "House rule: %s. %s" % [Cards.LIST[rules[0]].name, Cards.LIST[rules[0]].text]
	var over := "You win!" if winner == you.c else ("You lost a heart" if run.hearts > 1 else "That was your last heart")
	return {"big": foes[0] if stop == "boss" or foes.size() == 1 else " and ".join([", ".join(foes.slice(0, -1)), foes[-1]]), "small": small, "over": over}


## Everything the screen between battles shows, see ui/quest.gd. Empty during a battle.
func view() -> Dictionary:
	if at == "battle":
		return {}
	var chapter := mini(run.chapter, Quest.CHAPTERS.size() - 1)
	return {
		"at": at, "chapter": chapter, "stops": run.path[chapter], "taken": run.taken.duplicate(),
		"chapters": Quest.CHAPTERS.map(func(c): return {"name": c.name, "place": c.place, "boss": Bosses.LIST[Bosses.at(c.boss)].name}),
		"hearts": run.hearts, "max_hearts": run.max_hearts, "health": 1.0,
		"cards": you.cards.duplicate(), "finds": run.finds.duplicate(), "rules": rules.duplicate(),
		"offer": offer.duplicate() if at in ["cards", "treasure"] else [], "rerolls": run.swaps if at in ["cards", "treasure"] else 0,
		"stats": _stats(), "text": line,
	}


func _stats() -> Array:
	var s := roundi(run.seconds)
	return [["Battles won", str(run.battles)], ["Wizards fizzled", str(run.kills)], ["Upgrades", str(run.cards.size())], ["Treasures", str(run.finds.size())],
		["Hearts lost", str(run.hearts_lost)], ["Time fighting", "%d:%02d" % [s / 60, s % 60]]]
