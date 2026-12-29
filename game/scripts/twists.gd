class_name Twists
## Now and then a single round has a twist: another start, another end or something else at stake. It is on the banner before the
## round and gone after it, unlike a house rule. sim.gd draws one in _next_twist(), and does what it says wherever it has twisted("id").
##
## Online play sends positions in LIST with every snapshot, so add at the end. "least" is how many tanks it takes, "alone" keeps it out of 2v2,
## and "moves" off maps with starting spots of their own.
## "only" and "also" name modes by id: one that is just for these, and one that also fits a mode whose tanks come back. Modes with "twists" have
## one in every round but the first.
## Boss Fight and the solo adventure have none. Hosts can switch them off, see Custom.ROWS.
## To see one in every round after the first: TREADFUL_TWIST=table godot --path .

const LIST: Array[Dictionary] = [
	{"id": "back", "name": "Back to Back", "text": "Everyone starts in the middle.", "moves": true, "also": ["hat"]},
	{"id": "table", "name": "Tiny Table", "text": "The lava is already here, and soon there will be more.", "moves": true},
	{"id": "cold", "name": "Cold Wands", "text": "Nobody can cast for the first 4 seconds. Find a good spot."},
	{"id": "main", "name": "Main Event", "text": "Much more health, and the winner scores twice."},
	{"id": "again", "name": "One More Go", "text": "Everyone comes back once, with half their health."},
	{"id": "wanted", "name": "Wanted", "text": "%s is ahead. Whoever fizzles them gets full health and a triple-strength cast.", "least": 3, "alone": true, "also": ["hat", "ball"]},
	{"id": "first", "name": "Make It Count", "text": "Everyone's first cast hits three times as hard.", "also": ["hat", "ball"]},
	{"id": "rescue", "name": "Never Say Die", "text": "Rescue your teammate as often as you like, and twice as fast.", "only": ["teams"]},
	{"id": "slip", "name": "Slippery Hat", "text": "Any hit knocks the hat off, but nine seconds in it are enough to win.", "only": ["hat"]},
	{"id": "hurry", "name": "Hat in a Hurry", "text": "Eight seconds in the hat are enough to win.", "only": ["hat"]},
	{"id": "super", "name": "Super Ball", "text": "The balls bounce like mad and hardly slow down.", "only": ["ball"]},
	{"id": "thin", "name": "Thin Soup", "text": "A single spill closes a cauldron.", "only": ["ball"]},
	{"id": "all_in", "name": "Full Table", "text": "All three balls are here from the start.", "only": ["ball"]},
]
const CHANCE: Array[float] = [0.0, 0.1, 0.5, 0.8, 1.0]  ## How likely one is by the rounds since the last. Two in a row are rare, and about half of all rounds have one or a map with a goal of its own.
const LONG := 0.65          ## The same where tanks come back, whose matches have only about six long rounds.
const COUNT := 3.2          ## Seconds before such a round, to read what it is.
const COLD := 4.0
const EDGE := 120.0         ## How far in the lava is on a tiny table,
const EDGE_WAITS := 9.0     ## how many seconds it stays there,
const EDGE_SPEED := 14.0    ## and how fast it comes on after that.
const HEALTH := 1.5         ## For the main event.
const HOLD := {"hurry": 8.0, "slip": 9.0}  ## Seconds in the hat that win such a round.
const RESCUE := {"time": 1.0, "times": 99}  ## Instead of the mode's own numbers for Never Say Die.


static func at(id: String) -> int:
	for i in LIST.size():
		if LIST[i].id == id:
			return i
	return -1


## Those this match could have, whatever the map and the scores.
static func fitting(mode: int, players: int) -> Array:
	if Modes.boss_mode(mode):
		return []
	var id: String = Modes.LIST[mode].id
	return range(LIST.size()).filter(func(i): return (LIST[i].only.has(id) if LIST[i].has("only") else Modes.back(mode) == 0.0 or LIST[i].get("also", []).has(id)) and players >= LIST[i].get("least", 2) and not (Modes.teams(mode) and LIST[i].get("alone", false)))


## The colour slot of whoever is ahead of all others, or -1. `players` may be Tanks or those of a roster.
static func ahead(players: Array, mode: int) -> int:
	var best := 0
	var who := -1
	for p in players:
		var score: int = p.wins * Modes.need(mode, players.size()) + mini(p.half, Modes.need(mode, players.size()) - 1)
		if score > best:
			best = score
			who = p.c
		elif score == best:
			who = -1
	return who


## What it says on the banner.
static func text(twist: int, wanted := "") -> String:
	return LIST[twist].text % wanted if LIST[twist].id == "wanted" else LIST[twist].text
