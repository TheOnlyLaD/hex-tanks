class_name QuestSim
extends TreasureSim
## The solo adventure: one player against a run of battles, with the normal rules inside each battle. No screens and no files here,
## so a test can play a whole run: begin(), then step() while `at` is "battle" and pick() whenever it is anything else.
##
##   at          what is going on: "map", "battle", "cards", "treasure", "event", "won" or "lost"
##   offer       what pick() chooses from: the kinds of stop in this column, card positions, treasure ids, or places in a surprise's "do"
##   run         everything that lasts, plain data that can be saved as it is and given to begin() again
##   turn        goes up whenever `at` or the offer changes
##   run.todo    picks still to come. "card", "rare", "class", "rule" and "treasure" give something, "scrap", "copy" and "toss" are about
##               what the player has, and "event" is a surprise. The first one is on the table.
##   news        signal: "start", "battle" (each one won), "lost_battle", "event", "won", "lost"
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
var _note := ""              # what the next screen says, from a surprise
var _long := 0.0            # seconds this battle has been fought
var _copied := false         # the last boss has helped itself to the player's upgrades


## A new run, or a saved one. `level` is a position in Quest.LEVELS, `extra` how many steps of Quest.TROUBLE there are on top, and
## `mixed` whether other bosses than the usual ones may turn up.
func begin(player_name: String, level := 1, saved := {}, extra := 0, mixed := false) -> void:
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
	run.todo = run.todo.map(func(what): return "card" if what == "cards" else what)
	run.merge({"trouble": extra, "bosses": Quest.bosses(mixed), "event": "", "seen": [], "next": 1.0, "beaten": {}, "mixed": mixed, "twist": ""})  # a run saved before 10.1 has none of these
	if not saved:
		if trouble(5):
			run.hearts -= 1
		if trouble(2):
			run.rule = Cards.LIST[_draw(["rule"], _unfit())[0]].id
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


## Whether this run has that step of extra trouble, counting from 1.
func trouble(step: int) -> bool:
	return run.trouble >= step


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
		"event":
			run.todo.pop_front()
			run.offer = []
			_do(Surprises.at(run.event).do[offer[k]])
			return true
		"cards":
			if run.todo[0] == "scrap":
				you.cards.erase(offer[k])
				run.cards = _ids(you.cards)
			elif run.todo[0] == "copy":
				you.cards.append(offer[k])
				Cards.trim(you.cards)
				run.cards = _ids(you.cards)
			elif Cards.LIST[offer[k]].kind == "rule":
				run.rule = Cards.LIST[offer[k]].id
				_event(Ev.PICK, Vector2.ZERO, you.c)
			else:
				ph = Ph.DRAFT
				you.offer = offer
				you.pick = -1
				choose(you, k)
				you.offer = []
				fused.clear()
				run.cards = _ids(you.cards)
		"treasure":
			var had := _total("lives")
			if run.todo[0] == "toss":
				run.finds.erase(offer[k])
			else:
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


func _ids(cards: Array) -> Array:
	return cards.map(func(c): return Cards.LIST[c].id)


## What a surprise's choice does.
func _do(what: Dictionary) -> void:
	var out := what
	if what.has("odds") and randf() < 0.5:
		out = what.odds
	_note = out.get("then", "")
	news.emit("event", {})
	for step in out.does:
		match step:
			"pay": run.hearts -= 1
			"heart": run.hearts = mini(run.max_hearts, run.hearts + 1)
			"big_heart":
				run.hearts += 1
				run.max_hearts += 1
			"weak": run.next = Quest.WEAK
			"strong": run.next = Quest.STRONG
			"lucky":
				var c: int = _deal(you).pick_random()
				you.cards.append(c)
				Cards.trim(you.cards)
				run.cards = _ids(you.cards)
				_note += " You get %s." % Cards.LIST[c].name
			"duel":
				_fight_at("tough", Rivals.find(what.rival))
				return
			_: run.todo.append(step)
	_next()


## Whether something in surprises.gd can be done now.
func _can(needs: String) -> bool:
	match needs:
		"heart": return run.hearts > 1
		"hurt": return run.hearts < run.max_hearts
		"cards": return _spare().size() >= 3
		"copy": return not _twice().is_empty()
		"finds": return not _tossable().is_empty()
		"plain": return Cards.class_of(you.cards) == ""
	return true


## Upgrades the player could give away: each once, and never what the class is made of.
func _spare() -> Array:
	var out := []
	for c in you.cards:
		if not out.has(c) and not Cards.LIST[c].has("becomes"):
			out.append(c)
	return out


func _twice() -> Array:
	var full := _full(you)
	return _spare().filter(func(c): return not full.has(c))


## Not the one that was a heart: it is in use.
func _tossable() -> Array:
	return run.finds.filter(func(id): return Treasures.LIST[Treasures.at(id)].get("run", {}).get("lives", 0) == 0)


func _some(from: Array, many := 3) -> Array:
	var out := from.duplicate()
	out.shuffle()
	return out.slice(0, many)


func _surprise() -> String:
	var fit := Surprises.LIST.map(func(s): return s.id).filter(func(id): return _can(Surprises.at(id).get("needs", "")))
	var fresh := fit.filter(func(id): return not run.seen.has(id))
	return (fresh if fresh else fit).pick_random()


## Other cards or treasures instead of these.
func reroll() -> bool:
	if run.swaps <= 0 or not run.todo or not run.todo[0] in ["card", "rare", "rule", "treasure"]:
		return false
	run.swaps -= 1
	_deal_for(run.todo[0])
	return true


## What a bot would choose. For tests.
func bot_choice() -> int:
	match at:
		"cards" when not run.todo[0] in ["scrap", "copy"]:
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
				run.todo[0] = "card"
				_deal_for("card")
				return
		"event":
			if run.event == "" or run.seen.back() != run.event:
				run.event = _surprise()
				run.seen.append(run.event)
			var all: Array = Surprises.at(run.event).do
			out = range(all.size()).filter(func(i): return _can(all[i].get("needs", "")))
		"scrap": out = _some(_spare())
		"copy": out = _some(_twice())
		"toss": out = _some(_tossable())
		"rare":
			for tier in ["rare", "uncommon"]:  # most rare ones belong to a class, so there may not be three
				var rest := range(Cards.LIST.size()).filter(func(c): return Cards.LIST[c].get("tier", "") != tier)
				out += _draw(["spell", "part", "spell"].slice(out.size()), rest + _full(you) + out, you.cards)
			if out.is_empty():
				out = _deal(you)
		"class":
			out = _some(range(Cards.LIST.size()).filter(func(c): return Cards.LIST[c].has("becomes") and not custom.off.has(c)))
		"rule":
			out = _draw(["rule", "rule", "rule"], rules + _unfit())
		_:
			out = _deal(you)
	run.offer = out
	_offer(what, out)


func _offer(what: String, from: Array) -> void:
	at = {"map": "map", "event": "event", "treasure": "treasure", "toss": "treasure"}.get(what, "cards")
	offer = from
	if what == "rule":
		line = "You won, so you make a rule for the next chapter. It counts for you too."
	elif what != "map" and at != "cards":
		line = "Something for the road." if run.battles == 0 else ""
	match what:
		"event": line = Surprises.at(run.event).text
		"scrap": line = "This one goes. Pick what you'll miss least."
		"toss": line = "Splash. Which one?"
		"copy": line = "You get a second one of these."
		"rare": line = "No common ones here."
		"class": line = "A class changes how your whole tank works."
	ph = Ph.COUNT
	tm = NEVER
	round_no += 1
	turn += 1
	line = line if what != "map" else (line if run.tries else "")
	if _note and what != "event":
		line = _note
		_note = ""


func _end(how: String) -> void:
	at = how
	offer = []
	line = ""
	ph = Ph.COUNT
	tm = NEVER
	turn += 1
	news.emit(how, {"hearts_lost": run.hearts_lost, "seconds": roundi(run.seconds), "battles": run.battles, "cards": run.cards.size(), "level": run.level,
		"trouble": run.trouble, "class": Cards.class_of(you.cards)})


func _enter(kind: String) -> void:
	line = ""
	match kind:
		"rest":
			if run.hearts < run.max_hearts:
				run.hearts += 1
			else:
				run.todo.append("card")
			_next()
		"event":
			run.event = ""
			run.todo.append("event")
			_next()
		"treasure":
			run.todo.append("treasure")
			_next()
		_:
			_fight_at(kind)


# --- battles ---

## `rival` is who waits at a tough fight, or -1 for one of those who live here.
func _fight_at(kind: String, rival := -1) -> void:
	stop = kind
	at = "battle"
	offer = []
	turn += 1
	_feud = {}
	tanks.assign([you])
	_new_tally(you)
	_load_out()
	var chapter: Dictionary = Quest.CHAPTERS[run.chapter]
	var plan: Dictionary = Quest.STAGES[run.chapter].get(kind, Quest.STAGES[run.chapter].fight)
	var hand: int = plan.cards + int(trouble(1))
	_copied = false
	var who: Array = chapter.foes.duplicate()
	who.shuffle()
	var many := 1
	if kind == "fight" and not (run.battles == 0 and run.hearts_lost == 0):  # the very first one is a duel
		many = Quest.crowd(run.chapter)
	elif kind == "contest":
		many = 2
		if run.rule in ["hole", "wrap"]:  # they would swallow the goal, or bring it home in one step
			rules = []
	elif kind == "boss":
		var giant := _foe(Bosses.who(_next_kind()).name, _some_cards(hand), plan.skill)
		var other: Dictionary = Quest.OTHERS.get(run.bosses[run.chapter], {"hp": 1.0, "dmg": 1.0})
		giant.set_meta("tough", [plan.hp * other.hp, plan.dmg * other.dmg])
		many = plan.helpers
	elif kind == "tough":
		if rival < 0:
			rival = Rivals.at_home(chapter.place).pick_random()
		var foe := add_rival(Rivals.LIST[rival].id)
		foe.cards = Rivals.deck(rival, hand)
		if run.chapter >= Quest.CLASSY and Cards.class_of(foe.cards) == "":
			for c in Rivals.LIST[rival].cards.map(func(id): return Cards.at(id)):
				if Cards.LIST[c].has("becomes"):  # instead of the least typical one
					foe.cards[-1] = c
		foe.skill = plan.skill
		var its: Dictionary = Quest.RIVALS.get(Rivals.LIST[rival].id, {"hp": 1.0, "dmg": 1.0})
		foe.set_meta("tough", [plan.hp * its.hp, plan.dmg * its.dmg])
		_rival = rival
		many = 0
	for i in many:
		var cards: Array = who[i].cards.slice(0, hand).map(func(id): return Cards.at(id))
		if many == 3:  # small ones, so there is room to get away
			cards = [Cards.at("tiny")] + cards.slice(0, 3)
		var foe := _foe(who[i].name, cards, plan.skill)
		var weak: Dictionary = Quest.HELPER if kind == "boss" else {"hp": plan.hp * Quest.CONTEST.hp[run.chapter], "dmg": plan.dmg * Quest.CONTEST.dmg[run.chapter]} if kind == "contest" else {"hp": plan.hp * Quest.GROUPS[many].hp, "dmg": plan.dmg * Quest.GROUPS[many].dmg}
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
	if kind == "contest":
		return range(Maps.LIST.size()).filter(func(m): return Maps.LIST[m].name == Quest.CONTESTS[run.chapter])[0]
	var place: String = Quest.CHAPTERS[run.chapter].place
	var made := Maps.solo(place, "boss" if kind == "boss" else "fight")
	if kind != "boss" and not (run.mixed and randf() < 0.5):  # the ones made for it first, then the usual ones from the same place, but not in every run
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


func _goal_here() -> Dictionary:
	if stop != "contest":
		return {}
	var out: Dictionary = Maps.LIST[map].win.duplicate()
	out.need = goal_need(map, mode)
	return out


func _goal_point(p: Tank, at: Vector2, much := 1.0) -> void:
	super(p, at, much * (Quest.BELLS if goal.kind == "bells" and p != you else 1.0))


## Some ordinary fights have one, but never the first chapter's, and not one twice in a row.
func _next_twist() -> int:
	var last: String = run.twist
	run.twist = ""
	if stop != "fight" or run.chapter == 0 or randf() >= Quest.TWISTY:
		return -1
	var fit := Quest.TWISTS.filter(func(id): return id != last and _can_twist(Twists.at(id)) and (id != "again" or tanks.size() == 2))
	if fit.is_empty():
		return -1
	run.twist = fit.pick_random()
	return Twists.at(run.twist)


func _next_boss() -> int:
	return tanks[1].c if stop == "boss" else -1


func _next_kind() -> int:
	return Bosses.at(run.bosses[run.chapter])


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
		p.half = Modes.need(mode, tanks.size()) - 1 if stop == "boss" else 0  # only a boss fight ends with a replay
		if p != you:
			p.skill = clampi(p.skill + level.skill, 0, SKILLS.size() - 1)
	_boss_angry = stop == "boss" and trouble(3)
	_long = 0.0
	tm = BOSS_INTRO if stop == "boss" else maxf(INTRO, Twists.COUNT) if goal or twist >= 0 else INTRO


## Also in the middle of a battle, when an upgrade is stolen.
func _dress(p: Tank) -> void:
	super(p)
	if p != you and p.has_meta("tough"):
		_toughen(p)


func _toughen(p: Tank) -> void:
	var tough: Array = p.get_meta("tough")
	var level: Dictionary = Quest.LEVELS[run.level]
	p.s.hp *= tough[0] * level.hp * pow(Quest.TIRED, run.tries) * run.next
	p.s.dmg *= tough[1] * level.dmg
	if stop != "boss":  # driving into someone hurts as much as the rest of what it does
		var soft := clampf(tough[1] * level.dmg, 0.5, 1.0)
		p.s.ram *= soft
		p.s.stomp *= soft


func step(dt: float) -> void:
	var before := ph
	var calm := not _boss_angry
	if at == "battle":
		run.seconds += dt
	super(dt)
	if ph == Ph.FIGHT:
		_long += dt
		if goal:
			_come_back(dt)
	if stop == "tough" and before == Ph.COUNT and ph == Ph.FIGHT:
		_say(tanks[1], Rivals.Say.HELLO, 1.0)
	if at != "battle" or stop != "boss":
		return
	if before == Ph.COUNT and ph == Ph.FIGHT:
		_boss_says(Bosses.Say.HELLO)
	elif before == Ph.FIGHT and ph == Ph.OVER and winner != you.c:
		_boss_says(Bosses.Say.WON)
	elif ph == Ph.FIGHT and calm and _boss_angry:
		_boss_says(Bosses.Say.ANGRY)
	if ph == Ph.FIGHT and run.chapter == Quest.CHAPTERS.size() - 1 and not _copied and tanks[1].alive and tanks[1].hp < tanks[1].s.hp * Bosses.ANGRY:
		_copied = true
		_recycle(tanks[1])


## In a contest nobody but the player stays fizzled, so only the goal wins it.
func _come_back(dt: float) -> void:
	for p in tanks:
		if p == you or p.alive:
			continue
		p.gone += dt
		if p.gone >= Quest.BACK:
			_return(p, _way_back(p))
			p.hp = p.s.hp * Quest.BACK_HP
			_event(Ev.BACK, p.pos, p.c)


func _boss_says(what: Bosses.Say) -> void:
	tanks[1].taunts += 1
	tanks[1].taunt_kind = Rivals.boss_taunt(boss_kind, what)


## The last boss helps itself to some of the player's upgrades. None that change its size, and none that need a class.
func _recycle(p: Tank) -> void:
	var from := _spare().filter(func(c): return not Cards.LIST[c].has("class") and not p.cards.has(c) \
		and not Cards.LIST[c].get("mul", {}).has("r") and not Cards.LIST[c].get("add", {}).has("r"))
	for c in _some(from, Quest.RECYCLED):
		p.cards.append(c)
		_event(Ev.LOAN, p.pos, p.c, c)
	var old := p.s
	p.s = Modes.stats(Cards.held(p.cards, p.loan, p.loot, p.lost), rules, custom, true, tanks.size() - 1, boss_kind)
	_toughen(p)
	p.s.hp = old.hp
	p.s.r = old.r


## Late in a run enemies have many times the health of a tank in a match. A castle's shield and a bulldozer's boulders do the same
## damage in every match, so here they get stronger along with the tank's bolts, or using them would be worse than just casting.
func _grown(p: Tank) -> float:
	return maxf(1.0, p.s.dmg * sqrt(p.s.n) / p.s.rate * Cards.BASE.rate / Cards.BASE.dmg)


func _hurl(p: Tank) -> void:
	super(p)
	shields[-1].d *= _grown(p) * (Quest.ALONE if p == you and tanks.filter(func(q): return q.alive and q != p).size() == 1 else 1.0)


func _let_go(p: Tank, b: Bolt, power: float) -> void:
	super(p, b, power)
	b.d *= _grown(p)


## A boss gets tired in a long fight. The hint "tired" says so.
func _hurt(p: Tank, d: float, by: Tank, why: int = Why.BOLT) -> void:
	if at == "battle" and stop == "boss" and p == tanks[1] and by == you:
		d *= 1.0 + Quest.WEARY * maxf(0.0, _long - Quest.LONG)
	super(p, d, by, why)


## A shield or a blade stops a boss's blast, like in Boss Fight. Neither class has a ward to stop it with.
func _sheltered(q: Tank, from: Vector2) -> bool:
	return guards(q, from - q.pos) or blocks(q, from - q.pos)


## Everyone else is on one side.
func mates(a: Tank, b: Tank) -> bool:
	return a != null and b != null and a != b and a != you and b != you


## Going down together with the last of them still counts as a win.
func _result() -> int:
	var first := goal_winner()
	if first >= 0:
		return first
	if goal:  # the others come back
		return -2 if you.alive else tanks[1].c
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
	run.next = 1.0
	var boss_won := won and stop == "boss"
	run.kills += roundi(you.tally.kills)
	run.swaps = _total("rerolls")
	if won:
		run.battles += 1
		run.tries = 0
		line = "You won! Bolt something on."
		if not boss_won:  # a boss gives enough without an upgrade
			run.todo.append("rare" if stop == "contest" else "card")
		if stop in ["tough", "boss"]:
			run.todo.append("treasure")
		if boss_won:
			if run.chapter == Quest.CHAPTERS.size() - 1:
				run.todo = []
			else:
				if not trouble(4) or run.chapter % 2 == 1:
					run.hearts = mini(run.max_hearts, run.hearts + Quest.HEART_AFTER_BOSS)
				run.todo.append("rule")
	else:
		run.hearts -= 1
		run.hearts_lost += 1
		run.tries += 1
		run.taken.pop_back()
		run.beaten = _beaten()
		if run.hearts > 0:
			run.todo.append("card")
			line = "%s won the contest. Losers get an upgrade, and they are getting tired." % by_colour(winner).name if goal_winner() >= 0 else "%s %s. Losers get an upgrade, and %s getting tired." % [run.beaten.name, Quest.close_call(run.beaten.left), "they are" if tanks.size() > 2 else "your enemy is"]
	tanks.assign([you])
	_give_back(you)
	boss = -1
	boss_kind = -1
	bolts.clear()
	news.emit("battle" if won else "lost_battle", {"boss": boss_won, "hurt": roundi(you.tally.taken)})
	_next()


## Who has just won, and how much of their health they had left, from 0 to 1.
func _beaten() -> Dictionary:
	var foes := tanks.filter(func(p): return p != you)
	var most := 0.0
	var left := 0.0
	for p in foes:
		most += p.s.hp
		left += maxf(0.0, p.hp) if p.alive else 0.0
	return {"name": " and ".join(foes.filter(func(p): return p.alive).map(func(p): return p.name)), "left": left / maxf(1.0, most)}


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
	elif goal:
		small = _contest() + " They keep coming back."
	elif twist >= 0:
		small = "%s! %s" % [Twists.LIST[twist].name, Twists.text(twist)]
	elif run.rule:
		small = "House rule: %s. %s" % [Cards.LIST[rules[0]].name, Cards.LIST[rules[0]].text]
	var over := "You win!" if winner == you.c else ("You lost a heart" if run.hearts > 1 else "That was your last heart")
	return {"big": foes[0] if stop == "boss" or foes.size() == 1 else " and ".join([", ".join(foes.slice(0, -1)), foes[-1]]), "small": small, "over": over}


## How to win this one, for you against all of them.
func _contest() -> String:
	match goal.kind:
		"trophy": return "Carry the trophy back to your start before they take it to theirs."
		"ring": return "Drive into the ring and own it for %d seconds in total." % goal.need
		"gems": return "Pick up %d gems before they do." % goal.need
	return "Hit the glowing bell %d times. Theirs only count half." % goal.need


## Everything the screen between battles shows, see ui/quest.gd. Empty during a battle.
func view() -> Dictionary:
	if at == "battle":
		return {}
	var chapter := mini(run.chapter, Quest.CHAPTERS.size() - 1)
	var out := {
		"at": at, "chapter": chapter, "stops": run.path[chapter], "taken": run.taken.duplicate(),
		"chapters": Quest.CHAPTERS.map(func(c): return {"name": c.name, "place": c.place, "boss": ""}),
		"hearts": run.hearts, "max_hearts": run.max_hearts, "health": 1.0,
		"cards": you.cards.duplicate(), "finds": run.finds.duplicate(), "rules": rules.duplicate(),
		"offer": offer.duplicate() if at in ["cards", "treasure"] else [], "rerolls": run.swaps if at in ["cards", "treasure"] and not run.todo[0] in ["scrap", "copy", "toss", "class"] else 0,
		"pick": run.todo[0] if run.todo else "", "trouble": run.trouble, "class": Cards.class_of(you.cards),
		"beaten": run.beaten.duplicate(), "stats": _stats(), "text": line,
	}
	for i in out.chapters.size():
		out.chapters[i].boss = Bosses.who(Bosses.at(run.bosses[i])).name
	if at == "event":
		var what := Surprises.at(run.event)
		out.event = {"title": what.title, "id": what.id, "do": offer.map(func(i): return {"say": what.do[i].say, "gives": what.do[i].gives})}
	return out


func _stats() -> Array:
	var s := roundi(run.seconds)
	return [["Battles won", str(run.battles)], ["Wizards fizzled", str(run.kills)], ["Upgrades", str(run.cards.size())], ["Treasures", str(run.finds.size())],
		["Hearts lost", str(run.hearts_lost)], ["Time fighting", "%d:%02d" % [s / 60, s % 60]]]
