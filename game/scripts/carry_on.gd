class_name CarryOn
## What this computer remembers about an unfinished online match, so a crash or a lost connection doesn't have to end it.
## A guest remembers how to get back in. The host remembers the match itself, as it was when the last round or card pick began,
## and can open it again. Friends get their tanks back as they join.

const FILE := "user://unfinished.cfg"
const ROOM_KEEPS := 2.0 * 3600.0    ## Seconds a guest is offered the way back.
const MATCH_KEEPS := 72.0 * 3600.0  ## And the host its match, so friends can stop and go on tomorrow.
const AHEAD := 600.0                ## The clock of a match that is carried on starts this far ahead, so friends who are still waiting take its news as new.


## Everything needed to go on from the start of this round, or from these card picks.
static func pack(sim: Sim) -> Dictionary:
	var draft := sim.ph == Sim.Ph.DRAFT
	return {
		"mode": sim.mode, "target": sim.target, "extra": sim.extra, "custom": sim.custom.duplicate(true), "rules": sim.rules.duplicate(),
		"round": sim.round_no if draft else sim.round_no - 1, "draft": draft, "winner": sim.winner if draft else sim.boss, "boss": sim.boss, "boss_kind": sim.boss_kind, "bag": sim.map_bag.duplicate(), "t": sim.t, "ev": sim._ev_id, "tonight": sim.tonight.duplicate(),
		"tanks": sim.tanks.map(func(p): return {"id": p.id, "asked": p.asked, "name": p.name, "c": p.c, "bot": p.bot and not p.away, "wins": p.wins, "half": p.half,
			"cards": p.cards.duplicate(), "look": Array(p.look), "mark": p.mark, "tally": p.tally.duplicate()}),
	}


## Fills a new Sim with that match and waits in the lobby. start_match() goes on with it. Until friends are back, bots have their tanks.
static func unpack(sim: Sim, d: Dictionary) -> void:
	sim.mode = clampi(d.mode, 0, Modes.LIST.size() - 1)
	sim.target = d.target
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
	sim.t = d.t + AHEAD
	sim._ev_id = d.ev + 100000
	sim._place()


static func save_match(sim: Sim, net: Net) -> void:
	_save("host", {"at": Time.get_unix_time_from_system(), "version": Net.VERSION, "key": net._my_key, "match": pack(sim)})


## {key, match}, or nothing.
static func saved_match() -> Dictionary:
	var d := _load("host", MATCH_KEEPS)
	return d if d.get("version") == Net.VERSION and d.get("match") is Dictionary and d.match.get("tanks") is Array else {}


static func forget_match() -> void:
	_save("host", {})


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
