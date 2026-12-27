class_name QuestSim
extends TreasureSim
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
var _rival := 0              # who the last tough battle was against, a position in Rivals.LIST
var _won_by := -1            # who won the last battle


## A new run, or a saved one. `level` is a position in Quest.LEVELS.
func begin(player_name: String, level := 1, saved := {}) -> void:
	mode = 0
	you = add("me", player_name)
	finder_c = you.c
	run = saved if saved else {
		"version": VERSION, "level": level, "chapter": 0, "path": Quest.path(), "taken": [],
		"hearts": Quest.LEVELS[level].hearts, "max_hearts": Quest.LEVELS[level].hearts,
		"cards": [], "finds": [], "rule": "", "maps": [], "tries": 0,
		"todo": ["treasure"], "offer": [], "swaps": 0,
		"battles": 0, "kills": 0, "hearts_lost": 0, "seconds": 0.0,
	}
	if run.rule and not Cards.laws().has(Cards.at(run.rule)):  # saved before that rule was taken out of the game
		run.rule = ""
	if run.todo and run.todo[0] == "rule" and not run.offer.all(func(c): return Cards.laws().has(c)):
		run.offer = []
	ph = Ph.COUNT
	tm = NEVER
	map = _some_map("fight")
	_load_out()
	_place()
	if not saved:
		news.emit("start", {})
	if run.offer and run.todo:  # saved in the middle of a pick: the same cards again
		_offer(run.todo[0], run.offer)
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
			run.taken.append(k)  # the place in its column
			if offer[k] in ["rest", "treasure"]:
				run.tries = 0  # a lost battle passed by; one fought again has tired foes
			_enter(offer[k])
			return true
		"cards":
			if Cards.LIST[offer[k]].kind == "rule":
				run.rule = Cards.LIST[offer[k]].id
				_event(Ev.PICK, Vector2.ZERO, you.c)
			else:
				ph = Ph.DRAFT
				you.offer = offer
				you.pick = -1
				choose(you, k)
				you.offer = []
				fused.clear()
				run.cards = you.cards.map(func(c): return Cards.LIST[c].id)
		"treasure":
			var had := _total("lives")
			run.finds.append(offer[k])
			run.max_hearts += _total("lives") - had
			run.hearts += _total("lives") - had
		_:
			return false
	run.todo.pop_front()
	run.offer = []
	_load_out()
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
func _load_out() -> void:
	you.cards = run.cards.map(func(id): return Cards.at(id))
	rules = [Cards.at(run.rule)] if run.rule else []
	finds = run.finds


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
	_offer("map", chapter[run.taken.size()])


func _deal_for(what: String) -> void:
	winner = -1
	var out := []
	match what:
		"treasure":
			out = _treasures()
			if out.is_empty():  # they have them all
				run.todo[0] = "cards"
				_deal_for("cards")
				return
		"rule":
			out = _draw(["rule", "rule", "rule"], rules + _unfit())
		_:
			out = _deal(you)
	run.offer = out
	_offer(what, out)


func _offer(what: String, from: Array) -> void:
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
	news.emit(how, {"hearts_lost": run.hearts_lost, "seconds": roundi(run.seconds), "battles": run.battles, "cards": run.cards.size(), "level": run.level})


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
	_feud = {}
	tanks.assign([you])
	_new_tally(you)
	_load_out()
	var chapter: Dictionary = Quest.CHAPTERS[run.chapter]
	var plan: Dictionary = Quest.STAGES[run.chapter][kind]
	var who: Array = chapter.foes.duplicate()
	who.shuffle()
	var many := 1
	if kind == "fight" and not (run.battles == 0 and run.hearts_lost == 0):  # the very first one is a duel
		many = Quest.crowd(run.chapter)
	elif kind == "boss":
		var giant := _foe(Bosses.who(_next_kind()).name, _some_cards(plan.cards), plan.skill)
		giant.set_meta("tough", [plan.hp, plan.dmg])
		many = plan.helpers
	elif kind == "tough":  # one of the two rivals who live here
		var rival: int = Rivals.at_home(chapter.place).pick_random()
		var foe := add_rival(Rivals.LIST[rival].id)
		foe.cards = Rivals.deck(rival, plan.cards)
		foe.skill = plan.skill
		foe.set_meta("tough", [plan.hp, plan.dmg])
		_rival = rival
		many = 0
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
	var all := made if kind == "boss" and made else Maps.normal(place)
	var left := all.filter(func(m): return not run.maps.has(m))
	return (left if left else all).pick_random()


func _next_map() -> int:
	var m := _some_map(stop)
	run.maps.append(m)
	return m


func _next_boss() -> int:
	return tanks[1].c if stop == "boss" else -1


func _next_kind() -> int:
	return Bosses.at(Quest.CHAPTERS[run.chapter].boss)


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
			p.skill = clampi(p.skill + level.skill, 0, SKILLS.size() - 1)
			p.hp = p.s.hp
	tm = BOSS_INTRO if stop == "boss" else INTRO


func step(dt: float) -> void:
	var before := ph
	if at == "battle":
		run.seconds += dt
	super(dt)
	if stop == "tough" and before == Ph.COUNT and ph == Ph.FIGHT:
		_say(tanks[1], Rivals.Say.HELLO, 1.0)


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
	_won_by = winner
	var boss_won := won and stop == "boss"
	run.kills += roundi(you.tally.kills)
	run.swaps = _total("rerolls")
	if won:
		run.battles += 1
		run.tries = 0
		line = "You won! Bolt something on."
		if not boss_won:  # a boss gives enough without an upgrade
			run.todo.append("cards")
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
	boss_kind = -1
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

## Between battles everything else sees the phase in which cards are picked, though the sim itself just waits.
func snapshot() -> Dictionary:
	var s := super()
	if at != "battle":
		s.ph = Ph.DRAFT
		s.tm = 0.0
		s.winner = _won_by
	return s


func roster() -> Dictionary:
	var r := super()
	r.solo = true
	r.quest = {"title": "Chapter %d: %s" % [run.chapter + 1, Quest.CHAPTERS[mini(run.chapter, Quest.CHAPTERS.size() - 1)].name], "hearts": run.hearts, "max_hearts": run.max_hearts, "finds": run.finds.duplicate()}
	r.quest.merge(_words())
	return r


## What the banners say in a battle: a big and a small line before it, and one line after it.
func _words() -> Dictionary:
	if at != "battle" or tanks.size() < 2:
		return {"big": "", "small": "", "over": ""}
	var foes := tanks.filter(func(p): return p != you).map(func(p): return p.name)
	var small := ""
	if stop == "boss":
		small = Bosses.who(boss_kind).text
	elif stop == "tough":
		foes = ["%s %s" % [foes[0], Rivals.LIST[_rival].title]]
		small = "A tough one. Win, and you get a treasure."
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
		"chapters": Quest.CHAPTERS.map(func(c): return {"name": c.name, "place": c.place, "boss": Bosses.who(Bosses.at(c.boss)).name}),
		"hearts": run.hearts, "max_hearts": run.max_hearts, "health": 1.0,
		"cards": you.cards.duplicate(), "finds": run.finds.duplicate(), "rules": rules.duplicate(),
		"offer": offer.duplicate() if at in ["cards", "treasure"] else [], "rerolls": run.swaps if at in ["cards", "treasure"] else 0,
		"stats": _stats(), "text": line,
	}


func _stats() -> Array:
	var s := roundi(run.seconds)
	return [["Battles won", str(run.battles)], ["Wizards fizzled", str(run.kills)], ["Upgrades", str(run.cards.size())], ["Treasures", str(run.finds.size())],
		["Hearts lost", str(run.hearts_lost)], ["Time fighting", "%d:%02d" % [s / 60, s % 60]]]
