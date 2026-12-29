class_name CarryOn
## What this computer remembers about an unfinished online match, so a crash or a lost connection doesn't have to end it.
## A guest remembers how to get back in, and the scores and cards, so that it can host the rest if the host is gone for good. The host remembers the match itself, as it was when the last round or card pick began,
## and can open it again. Friends get their tanks back as they join.

const FILE := "user://unfinished.cfg"
const ROOM_KEEPS := 2.0 * 3600.0    ## Seconds a guest is offered the way back.
const MATCH_KEEPS := 72.0 * 3600.0  ## And the host its match, so friends can stop and go on tomorrow.
const AHEAD := 600.0                ## The clock of a match that is carried on starts this far ahead, so friends who are still waiting take its news as new.


## Everything needed to go on from the start of this round, or from these card picks.
static func pack(sim: Sim) -> Dictionary:
	var count := sim.ph == Sim.Ph.COUNT
	var draft := sim.ph == Sim.Ph.DRAFT or (sim.ph == Sim.Ph.OVER and sim.scored())
	return {
		"mode": sim.mode, "target": sim.target, "length": sim.length, "extra": sim.extra, "pointed_at": sim.pointed_at, "twist": sim.twist if count else -1, "custom": sim.custom.duplicate(true), "rules": sim.rules.duplicate(),
		"round": sim.round_no - 1 if count else sim.round_no, "draft": draft, "winner": sim.boss if count else sim.winner, "boss": sim.boss, "boss_kind": sim.boss_kind, "bag": sim.map_bag.duplicate(), "t": sim.t, "ev": sim._ev_id, "tonight": sim.tonight.duplicate(),
		"tanks": sim.tanks.map(func(p): return {"id": p.id, "asked": p.asked, "name": p.name, "c": p.c, "bot": p.bot and not p.away, "wins": p.wins, "half": p.half,
			"cards": p.cards.duplicate(), "look": Array(p.look), "mark": p.mark, "tally": p.tally.duplicate()}),
	}


## The same as a guest knows it, from the snapshot and roster at the start of a round or of the card picks. Player `me` will be
## the host, and friends find their tanks by name.
static func pack_copy(snap: Dictionary, roster: Dictionary, me: int, pointed_at := 0) -> Dictionary:
	var draft: bool = snap.ph == Sim.Ph.DRAFT
	var tanks := []
	var won := {}  # matches, by name
	for p in roster.players:
		won[p.name] = p.get("won", 0)
		var bot: bool = p.bot and not p.away
		tanks.append({"id": "me" if p.c == me else ("bot%d" if bot else "was%d") % p.c, "asked": p.name if bot else _asked(p.name, roster.players), "name": p.name, "c": p.c, "bot": bot,
			"wins": p.wins, "half": p.half, "cards": p.cards.duplicate(), "look": Array(p.look) if p.look else Looks.PLAIN.duplicate(), "mark": p.get("mark", 0), "tally": {}})
	tanks.sort_custom(func(a, b): return a.id == "me" and b.id != "me")  # the host comes first
	return {
		"mode": roster.mode, "target": roster.target, "length": roster.get("length", 1), "extra": 0, "pointed_at": pointed_at, "twist": -1 if draft else snap.get("twist", -1), "custom": roster.custom.duplicate(true), "rules": roster.rules.duplicate(),
		"round": snap.round if draft else snap.round - 1, "draft": draft, "winner": snap.winner if draft else roster.boss, "boss": roster.boss, "boss_kind": roster.boss_kind, "bag": [], "t": snap.t / 1000.0, "ev": 0,
		"tanks": tanks, "tonight": won,
	}


## What someone typed as their name, who is called "Sam 2" because another Sam was there first.
static func _asked(name: String, players: Array) -> String:
	var at := name.rfind(" ")
	var first := name.left(at)
	return first if at > 0 and name.substr(at + 1).is_valid_int() and players.any(func(p): return p.name.left(10).strip_edges() == first) else name


## Fills a new Sim with that match and waits in the lobby. start_match() goes on with it. Until friends are back, bots have their tanks.
static func unpack(sim: Sim, d: Dictionary) -> void:
	sim.mode = clampi(d.mode, 0, Modes.LIST.size() - 1)
	var length: int = d.get("length", sim.length)
	sim.length = -1  # or the points would follow the tanks as they come in
	sim.target = d.target
	sim.extra = d.extra
	sim.custom = Custom.clean(d.custom)
	for q in d.tanks:
		var p := sim.add(q.id, q.asked, true)
		p.c = q.c
		p.name = q.name
		p.bot = q.id != "me"
		p.away = not q.bot and p.bot
		p.wins = q.wins
		p.half = q.half
		p.cards = q.cards.duplicate()
		p.look = Looks.clean(q.look)
		p.mark = q.get("mark", 0)
		p.tally.merge(q.tally, true)
	sim.tonight = d.get("tonight", {}).duplicate()
	sim.carry = d
	sim.length = length  # for the match after this one
	sim.t = d.t + AHEAD
	sim._ev_id = d.ev + 100000
	sim._place()


static func save_match(sim: Sim, net: Net) -> void:
	_save("host", {"at": Time.get_unix_time_from_system(), "version": Net.VERSION, "key": net._my_key, "port": net._udp.get_local_port(), "match": pack(sim)})


## {key, port, match}, or nothing.
static func saved_match() -> Dictionary:
	var d := _load("host", MATCH_KEEPS)
	return d if d.get("version") == Net.VERSION and d.get("match") is Dictionary and d.match.get("tanks") is Array else {}


## Whether there is an unfinished match that only another version can go on with. True once for each, so that the player hears of it.
static func outdated() -> bool:
	var out := false
	for part in ["host", "copy"]:
		var d := _load(part, MATCH_KEEPS)
		if d.get("match") is Dictionary and d.get("version") != Net.VERSION and not d.has("told"):
			d.told = true
			_save(part, d)
			out = true
	return out


static func forget_match() -> void:
	_save("host", {})


static func save_copy(host: String, match_now: Dictionary) -> void:
	_save("copy", {"at": Time.get_unix_time_from_system(), "version": Net.VERSION, "host": host, "match": match_now})


## A friend's match that this computer could host: {host, match}, or nothing.
static func saved_copy() -> Dictionary:
	var d := _load("copy", MATCH_KEEPS)
	return d if d.get("version") == Net.VERSION and d.get("match") is Dictionary and d.match.get("tanks") is Array else {}


static func forget_copy() -> void:
	_save("copy", {})


## `room` is what the guest typed, with the host's address in it.
static func save_room(room: String, host: String) -> void:
	_save("guest", {"at": Time.get_unix_time_from_system(), "room": room, "host": host})


## {room, host}, or nothing.
static func saved_room() -> Dictionary:
	var d := _load("guest", ROOM_KEEPS)
	return d if Net.parse(d.get("room", "")) else {}  # older versions kept a code here


static func _save(part: String, d: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value(part, "saved", d)
	if cfg.save(FILE + ".new") == OK:  # a crash while writing must not cost the last good copy
		DirAccess.rename_absolute(FILE + ".new", FILE)


static func _load(part: String, keeps: float) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return {}
	var d: Variant = cfg.get_value(part, "saved", {})
	return d if d is Dictionary and absf(Time.get_unix_time_from_system() - float(d.get("at", 0.0))) < keeps else {}
