class_name SimGallery
extends SimBoss
## The peanut gallery: in an online match, whoever has fizzled throws paper balls, ducks and buns at those still fighting.
## It is only for fun. A bonk does no damage, moves nobody, and never tells where a hidden tank is. All it earns is an award.
##
## A throw takes FLIGHT seconds, which hides the connection: a guest's own game shows it at once, and its landing is judged by the
## game clock the guest was looking at. So what hits on their screen hits here. How it looks: scripts/gallery.gd.

const FLIGHT := 0.75         ## Seconds in the air.
const THROW_EVERY := 0.8     ## Seconds between two throws of one player.
const SULK := 1.0            ## Seconds after a fizzle before the first.
const THROW_SLACK := 0.1     ## The host lets a throw through this much early, as clocks never quite agree.
const LATE := 0.6            ## A press older than this counts as just now. controls() has the same limit.
const BONK_REACH := 14.0     ## Added to a tank's radius.
const TOYS := 3              ## Kinds of things to throw: paper ball, duck, bun.

var gallery := false         ## Whether this match has one. main.gd turns it on for online games.
var thrown: Array[Dictionary] = []  # o, at, toy, land (the game clock)


## Not where the fizzled have something else to do, or are back in a moment.
static func gallery_open(in_mode: int, active: Array) -> bool:
	return not Modes.hat_mode(in_mode) and not active.has(Cards.at("sore"))


## What `p` throws next. Everyone's game works out the same for its own throws.
static func toy(slot: int, presses: int) -> int:
	return posmod(slot + presses, TOYS)


func _heckle(p: Tank) -> void:
	if p.shots <= p.used_shots:
		return
	p.used_shots = p.shots  # also when it is too early, so that no press is left over for when the tank is back
	if p.bot or not gallery_open(mode, rules):
		return
	var when := minf(p.pressed, t)
	if when < p.sore_t - THROW_SLACK:
		return
	p.sore_t = when + THROW_EVERY
	var at := (p.pos + Vector2.from_angle(p.want_aim) * p.far).clamp(Vector2.ZERO, Vector2(W, H))
	var what := toy(p.c, p.shots)
	thrown.append({"o": p, "at": at, "toy": what, "land": when + FLIGHT})
	_event(Ev.THROW, at, p.c, what, clampi(roundi((when + FLIGHT - t) * 100.0), 0, 255))


func _land_thrown() -> void:
	for o in thrown:
		if t < o.land:
			continue
		var near := INF
		var who: Tank = null
		var spot := Vector2.ZERO
		for p in tanks:
			if not p.alive or p.haunt > 0.0 or hidden(p):
				continue
			for q: Tank in [p] + p.doubles:  # a double takes it like the real one, or this would show which is which
				var d: float = q.pos.distance_to(o.at) - p.s.r
				if d < BONK_REACH and d < near:
					near = d
					who = p
					spot = q.pos
		if who:
			o.o.tally.bonks = o.o.tally.get("bonks", 0.0) + 1.0
			_event(Ev.BONK, spot, o.o.c, who.c, o.toy)
	thrown = thrown.filter(func(o): return t < o.land)
