class_name Beat
## The beat of the music, worked out from the game clock (Sim.t, in seconds), so that shooting to it needs nothing sent online.
## Beat number 0 is at t = 0. audio/game_audio.gd keeps the music in step with the same clock while a Tour Van is in the match.

## Beats a minute of each track that plays during a round.
const BPM := {"battle": 138.0, "romp": 138.0, "creep": 138.0, "showdown": 160.0, "boss": 96.0, "boss_quick": 176.0, "boss_haunt": 164.0, "boss_final": 144.0, "ball": 160.0}
## The music of each boss, by its position in Bosses.LIST.
const BOSS := ["boss", "boss_haunt", "boss", "boss", "boss_quick", "boss_quick", "boss_haunt", "boss_final"]
## How long a step may be, in beats. All of them lie on the sixteenth notes that the drums play.
const STEPS := [0.25, 0.5, 0.75, 1.0, 1.5, 2.0]


## Which track this round plays. "battle" stands for any of the ordinary tunes, which are all as fast: game_audio.gd picks one. `players` are tanks or the roster's players: anything with c and wins.
static func track(mode: int, boss: int, boss_kind: int, target: int, players: Array) -> String:
	if boss >= 0:
		return BOSS[boss_kind] if boss_kind >= 0 and boss_kind < BOSS.size() else "boss"
	if Modes.LIST[clampi(mode, 0, Modes.LIST.size() - 1)].id == "ball":
		return "ball"
	return "showdown" if contenders(mode, target, players) > 0 else "battle"


## How many sides need one more point to win the match.
static func contenders(mode: int, target: int, players: Array) -> int:
	var sides := {}
	for p in players:
		if target > 1 and p.wins >= target - 1:
			var side := Modes.side(mode, p.c)
			sides[side if side >= 0 else 10 + p.c] = true
	return sides.size()


## Seconds from one shot to the next for a tank that would like to cast every `rate` seconds: the nearest step that fits the music.
## Divide by `rate` to know how much stronger each shot has to be for the tank to lose or gain nothing.
static func step(music: String, rate: float) -> float:
	var beat: float = 60.0 / BPM[music]
	var best := beat
	for s: float in STEPS:
		if absf(log(s * beat / rate)) < absf(log(best / rate)):
			best = s * beat
	return best


## How far `t` is from the nearest step, in seconds: negative before it, positive after.
static func off(t: float, seconds: float) -> float:
	return t - roundf(t / seconds) * seconds


## How far through the current step `t` is, 0 to 1. For the ring: it closes at 1.
static func through(t: float, seconds: float) -> float:
	return fposmod(t / seconds, 1.0)
