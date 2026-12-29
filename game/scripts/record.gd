class_name Record
extends Node
## Everything this player has done, kept in a file on this computer: counts, collections, friends (friends.gd) and achievements (feats.gd).
## It only watches the snapshots every computer already gets, so host and guests each keep their own and nothing is sent.
## main.gd calls reset() when a game opens or closes and follow() with every snapshot. ui/trophies.gd shows it.

signal earned(feat: int)      ## a position in Feats.LIST, once per achievement
signal rivalry(title: String, text: String)  ## something about a friend that is worth a notice

const FILE := "user://record.json"
const SPARE_FILE := ".old"    ## The save before the last one, in case the computer goes off in the middle of saving.
const CALLED := 3000          ## ms between a taunt and a fizzle that count as one boast
const CLOSE := 10.0           ## health
const LATE := 0.8             ## how much of the golden hat's time a rival has when three seconds are missing
const COUNTS: Array[String] = ["seconds", "matches", "wins", "matches_people", "wins_people", "rounds", "rounds_won", "streak", "best_streak",
	"kills", "deaths", "casts", "reflects", "hops", "taunts", "falls", "snacks", "sweeps", "comebacks", "triples", "nemeses", "gaps", "last_words",
	"called", "clean", "close", "spares", "bosses", "boss_rounds", "hat_seconds", "hat_rounds", "hat_kills", "hat_straight", "hat_late",
	"gnomes", "pans", "bubbles", "unseen", "double_fused", "trains",
	"quest_runs", "quest_battles", "quest_bosses", "quest_clean", "quest_won", "quest_hearts", "quest_hard", "quest_best",
	"quest_events", "quest_open", "quest_worst",
	"friend_evenings", "friend_matches", "friend_with", "streaks_ended",
	"saves", "deciders", "kegs", "bounties", "spills", "lids", "rescues", "bonks"]  # quest_open: how many steps of extra trouble can be picked
## Position in a list of the game -> how often. Those lists only ever grow at the end, so a position keeps its meaning.
const SETS: Array[String] = ["cards", "rules", "fusions", "maps", "modes", "foes", "quest_classes", "classes",
	"starters", "twists", "goals", "ways"]  # quest_classes: finished the adventure as. goals: maps won by their goal. ways: from Why

var file := FILE
var counts := {}
var sets := {}
var friends := Friends.new()
var mark := 0                 ## what other copies of the game know this one by, see friends.gd
var done := {}                ## achievement id -> when it was earned, in unix time

var _on := false              # has seen the game it is following
var _changed := false
var _unsaved := false
var _ms := 0.0                # play time not yet counted as whole seconds
var _hat_ms := 0.0            # the same for wearing the golden hat
var _t := 0
var _ph := -1
var _round := 0
var _seen := 0
# this match
var _whole := false           # there from the first round
var _behind := false
# this round
var _fought := false
var _hurt := false
var _dead := false
var _spared := false
var _got := {}                # colour slots I fizzled
var _others := false          # somebody else would have won the match with this round,
var _me_too := false          # and so would I
var _twist := -1
var _goal := false            # my side reached the goal of the map
var _taunt_t := -CALLED
var _vanish_t := -CALLED
var _wearer := -1             # colour slot under the golden hat
var _dropped := false         # I lost it at least once
var _why := {}                # colour slot -> what finished it off last
var _pick := -1               # the card taken in this draft
# this game
var _greeted := {}            # names of friends whose score was shown already


func _init(path := FILE) -> void:
	file = path
	_read()


func _exit_tree() -> void:
	reset()


# --- what the screens ask ---

func count(what: String) -> int:
	return counts.get(what, 0)


## How far along an achievement is, never more than its goal.
func progress(feat: Dictionary) -> int:
	var n := count(feat.stat)
	if feat.stat == "maps":
		n = Feats.maps(feat).filter(func(m): return sets.maps.has(m)).size()
	elif feat.has("foe"):
		n = int(sets.foes.has(Bosses.at(feat.foe)))
	elif SETS.has(feat.stat):
		n = sets[feat.stat].size()
	return mini(n, Feats.goal(feat))


func has(id: String) -> bool:
	return done.has(id)


## The entry of a set that came up most often, or -1.
func favourite(what: String) -> int:
	var best := -1
	for k in sets[what]:
		if what == "rules" and not Cards.laws().has(k):
			continue
		if best < 0 or sets[what][k] > sets[what][best]:
			best = k
	return best


## "You lead Bob 5 to 3." over all matches, or "" when neither has won one yet.
func versus(friend: String) -> String:
	return Friends.score(friends.of({"name": friend}))


# --- the adventure ---

## What the snapshots can't tell. The adventure calls it, once for each: "start" for a new run, "battle" for a battle won with
## `boss` and `hurt` (health lost), "event" for a surprise, "won" for a finished run with `hearts_lost`, `seconds`, `level` (2 is Hard),
## `trouble` (steps of it) and `class` ("" without one).
func quest(what: String, about := {}) -> void:
	match what:
		"start":
			_add("quest_runs")
		"battle":
			_add("quest_battles")
			if about.get("boss", false):
				_add("quest_bosses")
				if about.get("hurt", 1.0) <= 0.0: _add("quest_clean")
		"event":
			_add("quest_events")
		"won":
			_add("quest_won")
			var step := int(about.get("trouble", 0))
			counts.quest_open = clampi(step + 1, count("quest_open"), Quest.TROUBLE.size())
			if step >= Quest.TROUBLE.size(): _add("quest_worst")
			var as_what: String = about.get("class", "")
			if as_what:
				var card := Cards.LIST.find_custom(func(c): return c.get("becomes", "") == as_what)
				sets.quest_classes[card] = sets.quest_classes.get(card, 0) + 1
			if about.get("hearts_lost", 1) == 0: _add("quest_hearts")
			if about.get("level", 0) == 2: _add("quest_hard")
			var took := int(about.get("seconds", 0))
			if took > 0 and (count("quest_best") == 0 or took < count("quest_best")):
				counts.quest_best = took
	_changed = false
	_check()
	save()


# --- watching a game ---

## A game opened or closed: what came before no longer belongs to what comes next.
func reset() -> void:
	_on = false
	_seen = 0
	_greeted.clear()
	_new_match(false)
	_new_round()
	save()


## Every snapshot of a game I am playing in, oldest first. `me` is my colour slot.
func follow(s: Dictionary, roster: Dictionary, me: int) -> void:
	var mine := _player(roster, me)
	if mine.is_empty():
		return
	if not roster.get("counts", true):  # a match with other numbers than usual is just for fun
		_on = false
		return
	if not _on:  # what is going on already isn't mine
		_on = true
		_t = s.t
		_ph = s.ph
		_round = s.round
		for e in s.events:
			_seen = e[0]
		return
	var step := clampf(s.t - _t, 0.0, 1000.0)
	_ms += step
	_t = s.t
	if _ms >= 1000.0:
		_add("seconds", int(_ms / 1000.0))
		_ms = fmod(_ms, 1000.0)
	if s.ph != Sim.Ph.LOBBY and (s.round != _round or (s.ph == Sim.Ph.COUNT and _ph != Sim.Ph.COUNT)):
		if _pick >= 0:
			_collect("rules" if Cards.LIST[_pick].kind == "rule" else "cards", _pick)
			if Cards.fusions(mine.cards).size() >= 2:
				_add("double_fused")
		if s.round == 1:
			_new_match(true)
			_greet(roster, me)
		elif roster.players.any(func(p): return p.wins >= mine.wins + 2):
			_behind = true
		_new_round()
		_round = s.round
	var tank := {}
	for p in s.tanks:
		if p.c == me:
			tank = p
	if s.ph == Sim.Ph.FIGHT and tank.get("hat", false):
		_hat_ms += step
		if _hat_ms >= 1000.0:
			_add("hat_seconds", int(_hat_ms / 1000.0))
			_hat_ms = fmod(_hat_ms, 1000.0)
	if s.ph == Sim.Ph.FIGHT and _ph != Sim.Ph.FIGHT:
		var could := Stakes.could_win(roster.players, roster.mode, roster.target, s.twist)
		_me_too = could.has(me)
		_others = could.any(func(c): return not Modes.won(roster.mode, c, me))
		_twist = s.twist
	if s.ph == Sim.Ph.FIGHT and not tank.is_empty():
		_fought = _fought or tank.alive
		_hurt = _hurt or tank.hp < floorf(tank.max)
	elif s.ph == Sim.Ph.DRAFT and mine.pick >= 0 and mine.pick < mine.offer.size():
		_pick = mine.offer[mine.pick] if not Sim.throws_out(mine, mine.pick) else -1  # only what somebody chose to play with counts
	for e in s.events:
		if e[0] > _seen:
			_seen = e[0]
			_event(e, s, roster, me)
	if s.ph != _ph:
		_ph = s.ph
		if roster.get("solo", false):  # wins against the adventure's foes are counted by quest()
			pass
		elif _ph == Sim.Ph.OVER and _fought:
			_round_over(s, roster, me, tank)
		elif _ph == Sim.Ph.WIN and _round > 0:
			_match_over(s, roster, me)
	if _changed:
		_changed = false
		_check()


func _new_match(whole: bool) -> void:
	_whole = whole
	_behind = false


func _new_round() -> void:
	_fought = false
	_hurt = false
	_dead = false
	_spared = false
	_got.clear()
	_others = false
	_me_too = false
	_twist = -1
	_goal = false
	_pick = -1
	_why.clear()
	_wearer = -1
	_dropped = false


func _event(e: Array, s: Dictionary, roster: Dictionary, me: int) -> void:
	var who: int = e[4]
	if s.ph == Sim.Ph.LOBBY and e[1] != Sim.Ev.TAUNT:  # just playing around
		return
	match e[1]:
		Sim.Ev.DIE:
			_fizzled(e, s, roster, me)
		Sim.Ev.WHY:
			_why[who] = e[5]
		Sim.Ev.BACK:  # no longer out of the round
			if who == me: _dead = false
		Sim.Ev.RESCUE:
			if who == me: _dead = false
			if e[5] == me: _add("rescues")
		Sim.Ev.BOUNTY:
			if who == me: _add("bounties")
		Sim.Ev.GOAL:
			if e[5] == SimGoal.Goal.WON: _goal = Modes.won(roster.mode, me, who)
		Sim.Ev.SPLASH:
			if e[5] == me and who != me and not _same_side(roster, me, who): _add("spills")
		Sim.Ev.BONK:
			if who == me: _add("bonks")
		Sim.Ev.FALL:
			if who == me: _add("falls")
		Sim.Ev.SPARE:
			if who == me: _spared = true
		Sim.Ev.TAUNT:
			if who == me:
				_taunt_t = s.t
				_add("taunts")
		Sim.Ev.FUSE:
			if who == me and e[5] < Cards.FUSIONS.size(): _collect("fusions", e[5])
		Sim.Ev.CAST:
			if who == me: _add("casts")
		Sim.Ev.REFLECT:
			if who == me: _add("reflects")
		Sim.Ev.HOP:
			if who == me: _add("hops")
		Sim.Ev.HAT:  # 0: put on, 1: dropped, 2: back where it started
			_wearer = who if e[5] == 0 else -1
			if e[5] == 1 and who == me: _dropped = true
		Sim.Ev.GNOME:  # 0: planted
			if who == me and e[5] == 0: _add("gnomes")
		Sim.Ev.CLANG:  # 1: a tank
			if who == me and e[5] != 1: _add("pans")
		Sim.Ev.BUBBLE:
			if who == me: _add("bubbles")
		Sim.Ev.VANISH:
			if who == me: _vanish_t = s.t
		Sim.Ev.SNACK:
			if who == me: _add("snacks")


func _fizzled(e: Array, s: Dictionary, roster: Dictionary, me: int) -> void:
	var who: int = e[4]
	var by: int = e[5]
	if who == roster.boss and who != me and roster.get("boss_kind", -1) >= 0:  # whoever of the hunters did it
		_collect("foes", roster.boss_kind)
	if who == me:
		_dead = true
		_add("deaths")
		if by != me:
			_met(roster, me, by, "deaths")
		return
	if by != me or _same_side(roster, me, who):
		return
	_add("kills")
	_met(roster, me, who, "kills")
	if not roster.get("solo", false):
		if not _got.has(who) and _got.size() == 2: _add("triples")
		if e[6] == 5: _add("nemeses")
	_got[who] = true
	if _why.has(who):
		_collect("ways", _why[who])
		match _why[who]:
			Why.GAP: _add("gaps")
			Why.TRAIN: _add("trains")
			Why.KEG, Why.GUN: _add("kegs")
	if _wearer == who: _add("hat_kills")
	if s.t - _vanish_t <= CALLED: _add("unseen")
	if _dead: _add("last_words")
	if s.t - _taunt_t <= CALLED: _add("called")
	if who == roster.boss: _add("bosses")


func _round_over(s: Dictionary, roster: Dictionary, me: int, tank: Dictionary) -> void:
	_add("rounds")
	if not Modes.won(roster.mode, me, s.winner):
		counts.streak = 0
		return
	_add("rounds_won")
	_add("streak")
	counts.best_streak = maxi(count("best_streak"), count("streak"))
	_collect("maps", s.map)
	if roster.boss == me: _add("boss_rounds")
	if _spared and _twist != Twists.at("again"): _add("spares")  # there everyone has one
	if _others and not _me_too: _add("saves")
	if _twist >= 0: _collect("twists", _twist)
	if _goal: _collect("goals", s.map)
	var cards: Array = _player(roster, me).cards
	if Custom.began(roster.custom, cards): _collect("starters", cards[0])
	for pot in s.get("pots", []):
		if pot[0] == me and pot[2] == 0: _add("lids")
	if Modes.hat_mode(roster.mode):
		_add("hat_rounds")
		if not _dropped: _add("hat_straight")
		if s.tanks.any(func(p): return not Modes.won(roster.mode, p.c, me) and p.worn >= LATE): _add("hat_late")
	if not tank.is_empty() and tank.alive:
		if not _hurt and tank.hp >= floorf(tank.max): _add("clean")
		if tank.hp <= CLOSE: _add("close")


func _match_over(s: Dictionary, roster: Dictionary, me: int) -> void:
	var won := Modes.won(roster.mode, me, s.winner)
	var foes: Array = roster.players.filter(func(p): return not Modes.won(roster.mode, p.c, me))
	var people := foes.filter(_person)
	_add("matches")
	if people: _add("matches_people")
	_collect_class(_player(roster, me))
	for p in roster.players:
		if p.c != me and _person(p):
			_played(p, roster, me, won, s.winner)
	if won:
		_add("wins")
		_collect("modes", roster.mode)
		if people: _add("wins_people")
		if _others and _me_too: _add("deciders")
		if _whole and foes and foes.all(func(p): return p.wins == 0): _add("sweeps")
		if _whole and _behind: _add("comebacks")
	_new_match(_whole)
	save()


# --- small helpers ---

func _player(roster: Dictionary, c: int) -> Dictionary:
	for p in roster.get("players", []):
		if p.c == c:
			return p
	return {}


## Someone whose connection dropped is still a person, although a bot is driving.
func _person(p: Dictionary) -> bool:
	return not p.bot or p.away


## Teammates, or two tanks hunting the same boss.
func _same_side(roster: Dictionary, a: int, b: int) -> bool:
	return (a != roster.boss and b != roster.boss) if roster.boss >= 0 else Modes.mates(roster.mode, a, b)


func _add(what: String, n := 1) -> void:
	counts[what] = count(what) + n
	_changed = true
	_unsaved = true


func _collect(what: String, which: int) -> void:
	sets[what][which] = sets[what].get(which, 0) + 1
	_changed = true
	_unsaved = true


func _met(roster: Dictionary, me: int, who: int, what: String) -> void:
	var p := _known(_player(roster, who), roster, me)
	if p and _person(p):
		friends.meet(p)[what] += 1


## A player as friends.gd takes them. Two copies of the game on one computer have the same mark, which then tells nobody apart.
func _known(p: Dictionary, roster: Dictionary, me: int) -> Dictionary:
	var theirs: int = p.get("mark", 0)
	if theirs and (theirs == mark or roster.players.any(func(q): return q.c != p.c and q.c != me and q.get("mark", 0) == theirs)):
		return p.merged({"mark": 0}, true)
	return p


## A match with this person in it is over.
func _played(p: Dictionary, roster: Dictionary, me: int, won: bool, winner: int) -> void:
	var f := friends.meet(_known(p, roster, me))
	counts.friend_evenings = maxi(count("friend_evenings"), f.evenings)
	if Modes.mates(roster.mode, me, p.c):
		f["with"] += 1
		if won:
			f.with_won += 1
			_add("friend_with")
		return
	var run: int = f.run
	var news := friends.played(f, 1 if won else (-1 if Modes.won(roster.mode, p.c, winner) else 0), _class_card(p))
	counts.friend_matches = maxi(count("friend_matches"), f.matches)
	if won and run <= -Friends.RUN: _add("streaks_ended")
	if news: rivalry.emit(news[0], news[1])


## How things stand with the friends in this match, once in a game.
func _greet(roster: Dictionary, me: int) -> void:
	var lines := PackedStringArray()
	for p in roster.players:
		if p.c == me or not _person(p) or _greeted.has(p.name) or Modes.mates(roster.mode, me, p.c):
			continue
		_greeted[p.name] = true
		var line := Friends.score(friends.of(_known(p, roster, me)))
		if line:
			lines.append(line)
	if lines:
		rivalry.emit("Old scores", "\n".join(lines))


func _class_card(p: Dictionary) -> int:
	for c in p.cards:
		if Cards.LIST[c].has("becomes"):
			return c
	return -1


func _collect_class(p: Dictionary) -> void:
	if _class_card(p) >= 0:
		_collect("classes", _class_card(p))


func _check() -> void:
	for i in Feats.LIST.size():
		var f := Feats.LIST[i]
		if not f.has("retired") and not done.has(f.id) and progress(f) >= Feats.goal(f):
			done[f.id] = int(Time.get_unix_time_from_system())
			_unsaved = true
			earned.emit(i)
			save()


# --- the file ---

func save() -> void:
	if not _unsaved:
		return
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	if not f:
		return
	var ok := f.store_string(JSON.stringify({"counts": counts, "sets": sets, "friends": friends.pack(), "mark": mark, "done": done}))
	f.close()
	if not ok:
		return
	if FileAccess.file_exists(file):
		DirAccess.rename_absolute(file, file + SPARE_FILE)
	if DirAccess.rename_absolute(file + ".new", file) == OK:
		_unsaved = false


## Reads whatever still makes sense. Things only a newer copy of the game knows are kept as they are.
func _read() -> void:
	var data: Dictionary = {}
	for path in [file, file + SPARE_FILE]:
		var json := JSON.new()
		if FileAccess.file_exists(path) and json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
			data = json.data
			break
	for k in COUNTS:
		counts[k] = 0
	for k in SETS:
		sets[k] = {}
	_numbers(data.get("counts"), counts, false)
	_numbers(data.get("done"), done, false)
	if data.get("sets") is Dictionary:
		for k in data.sets:
			sets[k] = {}
			_numbers(data.sets[k], sets[k], true)
	friends.unpack(data.get("friends"), data.get("rivals"))
	if _fine(data.get("mark")) and data.mark < 4294967296.0:
		mark = int(data.mark)
	if mark == 0:
		mark = maxi(1, randi())
		_unsaved = true


static func _fine(n: Variant) -> bool:
	return n is float and n >= 0.0 and n < 1e15


static func _numbers(from: Variant, into: Dictionary, places: bool) -> void:
	if from is Dictionary:
		for k: String in from:
			if _fine(from[k]) and (not places or k.is_valid_int()):
				into[int(k) if places else k] = int(from[k])
