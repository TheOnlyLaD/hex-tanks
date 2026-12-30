class_name Modes
## The ways to play. The host picks one in the lobby. sim.gd asks here who is on whose side and who gets which cards.
##
## Online play sends positions in LIST, so add new modes at the end and don't reorder.
## "cards" is how many random upgrades everyone starts the match with. "tab" is the short name on the lobby button.
## "need" is how many round wins make a point. Cards are only picked after a point. Ask need().
## "twists" gives every round after the first a twist, see twists.gd.
## "rules" is how many house rules count at once, if not Cards.MAX_RULES.
## "rescue" lets anyone bring back a fizzled tank of their own side, see sim_team.gd: "time" is the seconds it takes next to its hat,
## "health" how much of its health it comes back with, and "times" how often each tank can be rescued in a round.

const LIST: Array[Dictionary] = [
	{"id": "solo", "tab": "Free for all", "name": "Free for all", "text": "Every wizard for themselves.", "teams": false, "cards": 0, "need": 2},
	{"id": "teams", "tab": "2v2", "name": "2v2 teams", "text": "Share the score. Stay by a fizzled teammate's hat to bring them back.", "teams": true, "cards": 0, "need": 2,
		"rescue": {"time": 2.0, "health": 0.4, "times": 1}},
	{"id": "chaos", "tab": "Chaos", "name": "Chaos", "text": "Three random upgrades to start with, and a twist in every round after the first.", "teams": false, "cards": 3, "need": 2, "twists": true, "rules": 1},
	{"id": "boss", "tab": "Boss", "name": "Boss fight", "text": "One giant boss against the rest. Land the final hit and you're next.", "teams": false, "cards": 0, "need": 2,
		"rescue": {"time": 2.0, "health": 0.5, "times": 2}},
	{"id": "hat", "tab": "Hat", "name": "Golden Hat", "text": "Wear the golden hat for 15 seconds to win a round.", "teams": false, "cards": 0, "need": 1},
	{"id": "ball", "tab": "Ball", "name": "Cauldron Ball", "text": "Knock the big ball into other wizards' cauldrons. Guard your own.", "teams": false, "cards": 0, "need": 1},
]

## Teams follow the colour slot: orange and yellow against blue and pink. Style.side() has their colours.
const TEAMS: Array[Dictionary] = [
	{"name": "Team Sun"},
	{"name": "Team Storm"},
]
const SIDES: Array[int] = [0, 1, 1, 0]

## What being the boss does to a tank's stats. Health is "hp" for each enemy, on top of "hp_base", times the usual.
const BOSS := {"r": 1.7, "max_r": 40.0, "spd": 0.9, "dmg": 1.35, "br": 1.7, "hp_base": -0.2, "hp": 1.4}


## Only in the mode Boss Fight, not in the adventure. "hp" and "dmg" are what the boss's health and damage are multiplied with there,
## with "hp_more" for a third hunter. "load_hp" and "load_dmg" are how much of both it keeps with each upgrade after the first, see weight().
## The rest is for sim_hunt.gd, in seconds, arena units and health. A parcel: "mark" until it closes, of which it stays put for the
## last "lock", "wrapped" until it bursts by itself for "burst", "tap" less for every button pressed, "touch" how close a friend has
## to come. "hearse": how much faster a Hearse brings a
## fizzled friend back. A crate: "drop" until it lands, "drop_lock" of which it stays put, "back" the share of a boss's health it costs, "alone"
## and "nobody" what it does to hunters. Attacks: "first" is when the first one comes, "sooner" how much shorter the pauses are than
## elsewhere. "last_one": how much faster the last hunter rescues. Snow: "snow_from" its size at first, which no other bolt has,
## "snow_r" how big it gets, "snow_grow" how fast, "snow_v" its speed, "snow_push" how much speed it loses for
## each point of damage that hits it, "snow_back" the share of a boss's health it costs him. Gang: "gang" how many gnomes for each hunter,
## "gang_r" how far out they stand, "gang_t" seconds to break them all for "gang_back" of the boss's health, "gang_rest" how long he sulks. Jobs: "shears" until a flower opens a parcel, "scoop" health a second on a truck's ice,
## "song" how much sooner a wand is ready near a van with a "streak", "shelter" how far behind a shield or blade is safe.
const HUNT := {"hp": 1.35, "hp_more": 0.15, "dmg": 0.62, "load_hp": 0.95, "load_dmg": 0.98, "mark": 1.7, "lock": 0.6, "parcel_r": 66.0, "wrapped": 4.5, "burst": 28.0, "tap": 0.12, "touch": 12.0, "hearse": 2.0,
	"drop": 3.7, "drop_lock": 2.6, "crate_r": 120.0, "back": 0.1, "alone": 30.0, "nobody": 18.0,
	"first": 1.7, "sooner": 0.85, "last_one": 1.6,
	"snow_from": 28.0, "snow_r": 40.0, "snow_grow": 20.0, "snow_v": 130.0, "snow_push": 1.6, "snow_back": 0.09, "gang": 1, "gang_r": 210.0, "gang_t": 7.0, "gang_back": 0.07, "gang_rest": 2.0,
	"shears": 0.7, "shears_r": 170.0, "scoop": 4.0, "song": 0.3, "song_r": 280.0, "streak": 3, "shelter": 150.0}


## The golden hat, in seconds. "hold": wearing it this long in total wins (the text above says it too). "back": until a fizzled
## tank returns. "lost": until a dropped hat goes home. "limit": then whoever wore it longest wins. "lava": the hot edge never gets
## wider than this, so there is always somewhere to come back to. "speed": how fast the wearer drives, compared with usual.
const HAT := {"hold": 15.0, "back": 3.0, "lost": 8.0, "limit": 90.0, "lava": 80.0, "speed": 0.85}


## Cauldron Ball. "spills": this many balls in your cauldron close it, and the last one open wins. "back": seconds until a
## fizzled tank returns. "second" and "third": when more balls come in. "limit": then the fewest spills win, and while those are
## level a single spill closes a cauldron. "end": nobody wins if that hasn't helped after this many more seconds.
const BALL := {"spills": 2, "back": 3.0, "second": 3.0, "third": 20.0, "limit": 65.0, "end": 35.0}

static var _shown := {}  # see shown_stats()


static func teams(mode: int) -> bool:
	return LIST[mode].teams


## 0 or 1 in a team mode, otherwise -1.
static func side(mode: int, slot: int) -> int:
	return SIDES[slot] if teams(mode) and slot >= 0 and slot < SIDES.size() else -1


## True for two different players on one side.
static func mates(mode: int, a: int, b: int) -> bool:
	return a != b and side(mode, a) >= 0 and side(mode, a) == side(mode, b)


## Did this slot win, alone or with a teammate? `winner` is the slot the simulation names.
static func won(mode: int, slot: int, winner: int) -> bool:
	return winner >= 0 and (slot == winner or mates(mode, slot, winner))


## How many tanks a match needs. The host fills the rest with bots.
static func seats(mode: int) -> int:
	return 4 if teams(mode) else (3 if boss_mode(mode) else 2)


## How rescuing works in this mode, or {} where nobody can be.
static func rescue(mode: int) -> Dictionary:
	return LIST[mode].get("rescue", {})


## Seconds of wearing the golden hat that win a round.
static func hold(twist := -1) -> float:
	return Twists.HOLD.get(Twists.LIST[twist].id, HAT.hold) if twist >= 0 else HAT.hold


## Between two tanks a round is short, so with "need" 2 half of a match would be picking cards. To have them play like everyone else,
## put 2 here: the points to win follow by themselves, see Stakes.goal().
const DUEL_NEED := 3


## How many round wins make a point with that many tanks in the match, bots too.
static func need(mode: int, players: int) -> int:
	return DUEL_NEED if players == 2 and LIST[mode].need == 2 else LIST[mode].need


static func boss_mode(mode: int) -> bool:
	return LIST[mode].id == "boss"


static func hat_mode(mode: int) -> bool:
	return LIST[mode].id == "hat"


static func ball_mode(mode: int) -> bool:
	return LIST[mode].id == "ball"


## Seconds until a fizzled tank is back in the round by itself, or 0 where it isn't.
static func back(mode: int) -> float:
	return HAT.back if hat_mode(mode) else BALL.back if ball_mode(mode) else 0.0


## How many upgrades weigh a boss down in Boss Fight: all but the first, and each fusion once more. It wins by them round after round,
## and the others only have theirs when it's their turn, so without this nobody gets a boss with a finished build down.
static func weight(cards: Array) -> int:
	return maxi(0, cards.size() - 1) + Cards.fusions(cards).size()


## A tank's full stats. `custom` is what the host changed, see Custom. Every computer works them out, but only the host's needs
## `foes`, which only changes health. `kind` is which boss it is, see Bosses.
static func stats(cards: Array, rules: Array, custom: Dictionary, is_boss := false, foes := 1, kind := 0) -> Dictionary:
	var s := Cards.stats(cards, rules, Custom.began(custom, cards))
	s.hp *= custom.health / 100.0
	s.spd *= custom.speed / 100.0
	if is_boss:
		if s.hearse > 0.0:  # a boss doesn't come back, so it keeps its health
			s.hp *= 1.5
		s.r = minf(s.r * BOSS.r, BOSS.max_r)
		s.hop_t = Cards.BASE.hop_t  # its leaps are timed
		s.spd *= BOSS.spd * Bosses.who(kind).spd
		s.dmg *= BOSS.dmg
		s.br *= BOSS.br
		s.hp *= (BOSS.hp_base + BOSS.hp * foes) * Bosses.who(kind).hp
	return s


## The same for drawing, which asks for every tank in every frame. Everybody shares the answer, so don't change it.
static func shown_stats(cards: Array, rules: Array, custom: Dictionary, is_boss := false) -> Dictionary:
	var key := [cards, rules, custom, is_boss]
	if not _shown.has(key):
		if _shown.size() > 40:
			_shown.clear()
		_shown[key.duplicate(true)] = stats(cards, rules, custom, is_boss)
	return _shown[key]


## Who is the boss next round: whoever won, or anyone if there is no such tank.
static func next_boss(sim: Sim) -> int:
	if not boss_mode(sim.mode) or sim.tanks.is_empty():
		return -1
	return sim.winner if sim.by_colour(sim.winner) else sim.tanks.pick_random().c


## The round's winner like last_standing(), for any mode. The boss wins by outliving everyone, and loses to whoever landed the final hit.
static func result(sim: Sim) -> int:
	if hat_mode(sim.mode):
		return _best_dressed(sim)
	if ball_mode(sim.mode):
		return _last_open(sim)
	var alive := sim.tanks.filter(func(p): return p.alive)
	if not boss_mode(sim.mode):
		var first := sim.goal_winner()
		if first >= 0:
			return first
		return last_standing(sim.mode, alive)
	var boss := sim.by_colour(sim.boss)
	if boss and boss.alive:
		return -2 if alive.size() > 1 else boss.c
	if boss and boss.killer and sim.tanks.has(boss.killer):
		return boss.killer.c
	# Lava, their own bolt or a lost connection got the boss: it goes to whoever did the most damage.
	var best := -1
	for p in sim.tanks:
		if p != boss and (best < 0 or sim.boss_harm.get(p.c, 0.0) > sim.boss_harm.get(best, 0.0)):
			best = p.c
	return best


## Whoever has worn the golden hat long enough, or longest when time is up. Nobody ever put it on: a draw.
static func _best_dressed(sim: Sim) -> int:
	var best: Sim.Tank = null
	for p in sim.tanks:
		if p.worn > 0.0 and (not best or sim.worn(p) > sim.worn(best) or (sim.worn(p) == sim.worn(best) and p.worn > best.worn)):
			best = p
	if best and sim.worn(best) >= 1.0 or sim.clock >= HAT.limit:
		return best.c if best else -1
	return -2


## Whoever has the last open cauldron, or the fewest spills when time is up.
static func _last_open(sim: Sim) -> int:
	var open := sim.tanks.filter(func(p): return p.spills < BALL.spills)
	if open.size() < 2:
		return open[0].c if open else -1
	if sim.clock < BALL.limit:
		return -2
	var least: int = open.map(func(p): return p.spills).min()
	var best := open.filter(func(p): return p.spills == least)
	if best.size() == 1:
		return best[0].c
	return -1 if sim.clock > BALL.limit + BALL.end else -2


## The round's winning slot once only one side is left, -1 for a draw, or -2 while the fight goes on.
static func last_standing(mode: int, alive: Array) -> int:
	if alive.is_empty():
		return -1
	for p in alive:
		if not won(mode, p.c, alive[0].c):
			return -2
	return alive[0].c


## Gives the host a different teammate by moving everyone else around the colour slots.
static func mix(sim: Sim) -> void:
	if sim.ph != Sim.Ph.LOBBY or sim.tanks.is_empty():
		return
	var host: Sim.Tank = sim.tanks[0]
	var others := range(Sim.MAX_PLAYERS).filter(func(c): return c != host.c)
	var had := _mate_of(sim, host)
	for turn in others.size():
		for p in sim.tanks:
			if p != host:
				p.c = others[(others.find(p.c) + 1) % others.size()]
		if _mate_of(sim, host) != had:
			return


static func _mate_of(sim: Sim, p: Sim.Tank) -> Sim.Tank:
	for q in sim.tanks:
		if mates(sim.mode, p.c, q.c):
			return q
	return null


## Whose vote the winning side settled on, for a new rule or against an old one, or null while someone still has to vote. People outvote
## bots; a tie is a coin toss.
static func voted(sim: Sim) -> Sim.Tank:
	var voters := sim.tanks.filter(func(p): return won(sim.mode, p.c, sim.winner) and not p.offer.is_empty())
	if voters.is_empty() or voters.any(func(p): return p.pick < 0):
		return null
	var people := voters.filter(func(p): return not p.bot)
	return (people if people else voters).pick_random()


## A bot whose teammate is a person waits for their vote and copies it. Returns the place to pick, -1 to wait, or -2 for no opinion.
static func follow(sim: Sim, p: Sim.Tank) -> int:
	var mate := _mate_of(sim, p)
	if not p.bot or not mate or mate.bot or not won(sim.mode, p.c, sim.winner):
		return -2
	return mate.pick
