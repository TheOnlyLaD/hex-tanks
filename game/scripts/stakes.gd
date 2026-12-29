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

## Seconds before the lava comes in, by stage: later rounds don't let anybody wait.
const LAVA: Array[float] = [30.0, 26.0, 22.0, 18.0, 15.0]


## How many round wins this round is worth.
static func worth(twist: int) -> int:
	return 2 if twist >= 0 and Twists.LIST[twist].id == "main" else 1


## The colour slots of everyone who wins the match by winning this round. Teammates both count.
static func could_win(players: Array, mode: int, target: int, twist := -1) -> Array:
	var need := Modes.need(mode)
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
	var need := Modes.need(mode)
	var fresh := _scored(players, need)
	var best := 0.0
	for p in players:
		best = maxf(best, (p.wins * need + (0 if fresh else p.half)) / float(maxi(1, target * need)))
	return minf(best, 1.0)
