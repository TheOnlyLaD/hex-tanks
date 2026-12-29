class_name Stakes
## How far a match has come, from its first round to the one that decides it. Every computer works it out from the roster's scores and the
## round's twist, so somebody who joins late or takes over as host knows it too. Ask here instead of counting points again.
##
## `players` are Tanks or those of a roster: anything with c, wins and half. `target` is the roster's, which includes playing on.
## It tells about the round being played, and once that is over about the next one. sim.stakes and ui.stakes() keep the round's own to its end.

## OPENING, RISING and LATE are the thirds of the way for whoever is furthest. POINT: one side wins the match by winning this round.
## DECIDER: two sides or more do. With three or four tanks somebody else may still win the round and keep the match going, see everyone().
enum Stage { OPENING, RISING, LATE, POINT, DECIDER }

## Seconds of countdown for the first match point and for every deciding round. The music has a lead-in as long as this.
const COUNT := 3.2

## Points to win a short, a normal and a long match for two, three and four sides: about 10, 20 and 30 to 40 rounds, whoever plays.
## More tanks share the points among them, so to the same number four tanks would play twice as long as two.
## Two teams count as two sides. Chaos and Boss Fight have short rounds that each score, so they stay with the longer matches of two.
const GOALS := {2: [3, 5, 7], 3: [2, 4, 6], 4: [2, 3, 5]}
const DUELS := [2, 4, 5]   ## The same between two tanks if a point takes them a round win more, see Modes.DUEL_NEED.
const LENGTHS := ["Short", "Normal", "Long"]
## Seconds a round lasts with bots, by mode, or by the number of tanks in a free-for-all. People may take longer.
const ROUND := {"teams": 15.0, "chaos": 13.0, "boss": 21.0, "hat": 42.0, "ball": 47.0}
const DUEL := {2: 11.5, 3: 14.5, 4: 16.0}
const BETWEEN := 5.0      ## Seconds from the end of a round to the start of the next one.
const CARDS := 25.0       ## Seconds to pick cards and see everybody's.

## Seconds before the lava comes in, by stage: later rounds don't let anybody wait.
const LAVA: Array[float] = [30.0, 26.0, 22.0, 18.0, 15.0]


## Points to win a match of that length, 0 to 2 as in LENGTHS.
static func goal(mode: int, players: int, length: int) -> int:
	var quick: bool = Modes.LIST[mode].id == "chaos" or Modes.boss_mode(mode)
	if Modes.need(mode, maxi(players, Modes.seats(mode))) == 3:
		return DUELS[clampi(length, 0, LENGTHS.size() - 1)]
	return GOALS[2 if quick else _rivals(mode, players)][clampi(length, 0, LENGTHS.size() - 1)]


## About how many minutes such a match takes, between sides as good as each other.
static func minutes(mode: int, players: int, target: int) -> float:
	var sides := _rivals(mode, players)
	# points scored before one side has enough, from playing it out with dice, and rounds for each point
	var points: float = {2: 1.75 * target - 1.2, 3: 2.36 * target - 1.85, 4: 2.97 * target - 2.8}[sides]
	points = maxf(1.0, points)
	var rounds: float = points * [0.0, 1.0, {2: 2.5, 3: 2.9, 4: 3.2}[sides], 4.1][Modes.need(mode, maxi(players, Modes.seats(mode)))]
	var each: float = ROUND.get(Modes.LIST[mode].id, DUEL[clampi(players, 2, 4)])
	return (rounds * (each + BETWEEN) + (points - 1.0) * CARDS) / 60.0


static func _rivals(mode: int, players: int) -> int:
	return 2 if Modes.teams(mode) else clampi(maxi(players, Modes.seats(mode)), 2, 4)


## How many round wins this round is worth.
static func worth(twist: int) -> int:
	return 2 if twist >= 0 and Twists.LIST[twist].id == "main" else 1


## The colour slots of everyone who wins the match by winning this round. Teammates both count.
static func could_win(players: Array, mode: int, target: int, twist := -1) -> Array:
	var need := Modes.need(mode, players.size())
	var gain := worth(twist)
	var fresh := _scored(players, need)
	return players.filter(func(p): return (0 if fresh else p.half) + gain >= need and p.wins + (gain if need == 1 else 1) >= target).map(func(p): return int(p.c))


## The colour slots of everyone who needs a single point more, whether or not one round is enough for that. For between the rounds.
static func last_point(players: Array, target: int) -> Array:
	return players.filter(func(p): return p.wins == target - 1).map(func(p): return int(p.c))


## How many sides win the match by winning this round.
static func sides(players: Array, mode: int, target: int, twist := -1) -> int:
	return _sides(could_win(players, mode, target, twist), mode)


## Whether the match is over after this round whoever wins it.
static func everyone(players: Array, mode: int, target: int, twist := -1) -> bool:
	return not players.is_empty() and could_win(players, mode, target, twist).size() == players.size()


static func _sides(slots: Array, mode: int) -> int:
	var out := {}
	for c in slots:
		var side := Modes.side(mode, c)
		out[side if side >= 0 else 10 + c] = true
	return out.size()


## Somebody just made a point, so everyone's round wins count from 0 again.
static func _scored(players: Array, need: int) -> bool:
	return players.any(func(p): return p.half >= need)


static func stage(players: Array, mode: int, target: int, twist := -1) -> Stage:
	if players.is_empty() or target < 1:
		return Stage.OPENING
	match sides(players, mode, target, twist):
		0:
			return mini(int(progress(players, mode, target) * 3.0), Stage.LATE) as Stage
		1:
			return Stage.POINT
	return Stage.DECIDER


## 0 before the first round, 1 when the match is won, for whoever is furthest.
static func progress(players: Array, mode: int, target: int) -> float:
	var need := Modes.need(mode, players.size())
	var fresh := _scored(players, need)
	var best := 0.0
	for p in players:
		best = maxf(best, (p.wins * need + (0 if fresh else p.half)) / float(maxi(1, target * need)))
	return minf(best, 1.0)
