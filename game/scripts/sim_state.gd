class_name SimState
extends RefCounted
## What a match is made of: tanks, bolts, everything on the floor, and the small helpers every other sim_*.gd uses.
## The rules are spread over these files, each building on the one before:
##   sim_state   tanks, bolts, moving, who is who
##   sim_harm    damage, explosions, what happens when someone is hit
##   sim_bolts   casting, and how bolts fly, bounce and strike
##   sim_things  potions, puddles, twins, sandwiches, the hot potion, lava and other hazards
##   sim_old_bots  the first, simple bots, kept for balance tests
##   sim_bots    how bots think, and how good they are
##   sim_drive   driving, hopping, ramming, falling
##   sim_hat     the golden hat: who wears it, and coming back after a fizzle
##   sim         players joining and leaving, rounds, card picks, snapshots. The rest of the game only uses this one.
## A file may only call functions from itself and the files above it in this list.

enum Ph { LOBBY, COUNT, FIGHT, OVER, DRAFT, WIN }
enum Ev { CAST, HIT, TICK, FIZZ, BOOM, WARD, REFLECT, HEAL, DIE, SPARE, WALL, GO, PICK, SWAP, WIN, OVER, FUSE, TAUNT, HOP, LAND,
	STICK, LEAP, EAT, OWL, SNACK, POTATO, POP, SHOCK, FALL, BUMP, TUBE, HAT, BACK }

const VITAL: Array[Ev] = [Ev.DIE, Ev.SPARE, Ev.FUSE, Ev.GO, Ev.OVER, Ev.WIN, Ev.PICK, Ev.SWAP, Ev.POTATO, Ev.TAUNT, Ev.WALL, Ev.HAT]
const W := 1280.0
const H := 720.0
const MAX_PLAYERS := 4
const CLASSIC := -1          ## A `skill` for tests: the first, simple bots.
const MAX_BOLTS := 100
const MAX_THINGS := 60       ## Things lying on the floor that a snapshot can carry.
enum Thing { POTION, GLUE, SANDWICH, FIRE, TWIN, HAT }  ## Snapshot "mines" holds x, y, colour + kind * 8.
const READY := 9             ## Sent as a pick once a player has read what everyone picked. 5.0 ignores it.
const DRAFT_MOST := 45.0     ## Snapshots can't carry more than 51 seconds.
const OVER_TIME := 3.9       ## One second of slow motion, then the replay.
const SUDDEN_DEATH := 30.0   ## Lava starts closing in after this many seconds.
const HAT_OVER := 2.6        ## The same after a Golden Hat round, which has no last kill to replay.
const QUICK_OVER := 1.7      ## The same when nobody scored: no replay, no cards, straight on.
const HOP_TIME := 0.46
const SHOCK := 130           ## Reach of a Cannonball landing.
const FUSE := 8.0            ## Seconds a hot potion ticks.
const LOBBY_SPAWNS: Array[Vector2] = [Vector2(1080, 130), Vector2(1080, 590), Vector2(740, 130), Vector2(740, 590)]
const FALL_HURT := 25.0      ## Falling into a gap.
const SHOVED := 2.0          ## A fall this soon after being hit counts for whoever hit you.


class Tank:
	var id := ""            # who controls it: a network id, "me" or "bot..."
	var name := ""          # nobody else in the game has the same one
	var asked := ""         # what they typed, which may be taken
	var c := 0              # colour slot, unique in a match
	var bot := false
	var wins := 0           # points
	var half := 0           # round wins toward the next point
	var cards: Array = []
	var look: Array = []    # hat, paint, face and wand tip, see looks.gd. For show only
	var s: Dictionary = {}  # stats from Cards.stats
	var alive := false
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var h := 0.0            # heading of the hull
	var aim := 0.0
	var hp := 0.0
	var lives := 0
	var cd := 0.0           # cooldowns and effects, in seconds
	var ward := 0.0
	var ward_cd := 0.0
	var hop_cd := 0.0
	var slow := 0.0
	var ice := 0.0
	var air := 0.0
	var hop_vel := Vector2.ZERO
	var landed := false
	var bumped := false     # hit a bumper, or came out of a tunnel, in this step
	var tubed := false
	var safe := Vector2.ZERO    # the last solid ground, for climbing out of a gap
	var shover: Tank        # who hit it last, and when
	var shoved_t := -9.0
	var mine_t := 0.0
	var ram_t := 0.0
	var quill_t := 0.0
	var taunt_t := 0.0
	var casts := 0
	var idle := 0.0         # seconds since the last cast
	var itch := 0.0         # seconds of curse left
	var itch_t := 0.0
	var itch_by: Tank
	var trade_t := 0.0
	var owl_t := 0.0
	var policy_t := 0.0
	var trail_at := Vector2.INF
	var killer: Tank
	var sore_t := 0.0
	var hat := false        # wearing the golden hat
	var worn := 0.0         # seconds it has worn it this round
	var gone := 0.0         # seconds since it fizzled, in a mode where tanks come back
	# latest controls, and how many presses have been used up
	var move := Vector2.ZERO
	var want_aim := 0.0
	var fire := false
	var shots := 0
	var wards := 0
	var hops := 0
	var taunts := 0
	var taunt_kind := 0
	var ack := 0
	var ack_t := 0.0        # seconds these controls have been in use
	var away := false      # lost its connection: a bot drives until its player is back
	var used_shots := 0
	var used_wards := 0
	var used_hops := 0
	var used_taunts := 0
	# card draft
	var offer: Array = []
	var pick := -1
	var bot_t := 0.0
	var ready := false     # has read the table after a draft
	# bot thinking
	var skill := -2        # -2: as good as Sim.skill says
	var mind: RefCounted   # a SimBots.Mind, made when it first thinks
	var move_t := 0.0
	var wobble := 0.0
	var tally := {}


class Bolt:
	var id := 0
	var o: Tank
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var s: Dictionary
	var r := 6.0
	var d := 0.0
	var age := 0.0
	var life := 1.0
	var bounces := 0
	var gen := 0
	var heal := false
	var safe := false      # from back or side wands, or spikes: never hurts its own caster
	var hot := false       # can hurt its own caster
	var home := 0          # 1: boomerang, 2: came back because of the house rule
	var orbiting := false
	var orbit := 0.0
	var orbit_r := 0.0
	var meals := 0         # enemy bolts a hungry one has eaten
	var stuck := 0         # 1: waiting on a wall or the floor, 2: has leapt

	func copy() -> Bolt:
		var b := Bolt.new()
		b.o = o; b.pos = pos; b.vel = vel; b.s = s; b.r = r; b.d = d; b.age = age; b.life = life
		b.bounces = bounces; b.gen = gen; b.heal = heal; b.hot = hot; b.safe = safe; b.home = home; b.meals = meals
		return b


var tanks: Array[Tank] = []
var bolts: Array[Bolt] = []
var mines: Array[Dictionary] = []
var puddles: Array[Dictionary] = []   # glue and fire: pos, o, t
var snacks: Array[Vector2] = []
var twins: Array[Dictionary] = []     # cardboard twins: pos, o, t
var echoes: Array[Dictionary] = []    # casts about to repeat
var meteors: Array[Dictionary] = []
var rules: Array = []
var awards: Array = []
var events: Array = []
var ph := Ph.LOBBY
var tm := 0.0
var t := 0.0
var clock := 0.0
var round_no := 0
var target := 5
var extra := 0               # wins added to the target by playing on after a match
var mode := 0               # position in Modes.LIST
var skill := 1              # how good the bots are: a position in SimBots.SKILLS, or CLASSIC
var boss := -1              # colour slot of the giant tank in a boss fight
var boss_harm := {}         # colour slot -> damage done to the boss this round
var map := 0
var map_bag: Array = []     # maps still to come before any repeats
var broken := 0
var wall_hp := {}
var lava := 0.0
var winner := -1            # colour slot
var reveal := 0.0              # how long everyone's cards have been face up
var read_t := 0.0              # how long they stay up
var fused: Array[int] = []     # fusions made in this draft
var swap_t := 7.0
var meteor_t := 1.0
var snack_t := 2.0
var potato: Tank            # who holds the hot potion
var potato_by: Tank         # who passed it on, and gets the credit
var potato_t := 1.0         # seconds left, or until the next one appears
var potato_wait := 0.0
var hat_at := Vector2.INF    # where the golden hat lies, INF while someone wears it or in other modes
var hat_home := Vector2.ZERO # where it starts, and goes back to
var hat_t := 0.0             # seconds until a dropped one goes back
var _feud := {}
var _ev_id := 0
var _bolt_id := 0
var _pending: Array[Bolt] = []
var _flags := {}
var _plain := {}            # stats of a tank with no cards, for owls and bursts


# --- shared with each player's own prediction, so every computer agrees ---

# --- players ---

# --- match flow ---

# --- driving ---

# --- fighting ---

# --- echoes, trails, twins, sandwiches and the hot potion ---

# --- bots: good enough to practise against, not to be proud of ---

# --- what every computer needs to draw the game ---


func has(rule: String) -> bool:
	return rules.has(Cards.at(rule))


## Which way the wind blows, `seconds` into the game. The same on every computer.
static func wind_angle(seconds: float) -> float:
	return fposmod(floorf(seconds / 5.0) * 2.4, TAU)


static func panicking(p: Tank) -> bool:
	return p.hp < p.s.hp * p.s.panic


## True for two different tanks on the same team, or both hunting the boss. Always false when everyone plays alone.
func mates(a: Tank, b: Tank) -> bool:
	if a == null or b == null or a == b:
		return false
	return (a.c != boss and b.c != boss) if boss >= 0 else Modes.mates(mode, a.c, b.c)


## How much of the time needed to win this tank and its teammate have worn the golden hat, 0 to 1.
func worn(p: Tank) -> float:
	var sum := p.worn
	for q in tanks:
		if mates(p, q):
			sum += q.worn
	return clampf(sum / float(Modes.HAT.hold), 0.0, 1.0)


## Everything solid in a map, `now` seconds into the game.
static func live_walls(map_no: int, broken_mask: int, now := 0.0) -> Array:
	return Maps.solids(map_no, broken_mask, now)


static func start_hop(p: Tank) -> void:
	var a: float = p.move.angle() + PI * p.s.flip if p.move != Vector2.ZERO else p.h
	p.air = HOP_TIME
	p.hop_vel = Vector2.from_angle(a) * float(p.s.hop_v)


## `walls` comes from live_walls for the same map.
static func move_tank(p: Tank, dt: float, walls: Array, active: Array, map_no: int) -> void:
	var r: float = p.s.r
	var wrap := active.has(Cards.at("wrap"))
	if p.air > 0.0:  # in the air nothing steers it, and walls pass underneath
		p.air -= dt
		p.pos += p.hop_vel * dt
		p.vel = p.hop_vel * 0.4
		p.h = rotate_toward(p.h, p.hop_vel.angle(), 11.0 * dt)
		p.pos = _keep_in(p.pos, r, wrap)
		if p.air > 0.0:
			return
		p.air = 0.0
		p.landed = true
	var dir := -p.move if p.s.flip else p.move
	if active.has(Cards.at("brakes")) and dir == Vector2.ZERO:
		dir = Vector2.from_angle(p.h)
	var patch := Maps.patch_at(map_no, p.pos)
	var kind: String = patch.get("kind", "")
	var speed: float = 0.0 if p.ice > 0.0 else float(p.s.spd) * (0.4 if p.slow > 0.0 else 1.0) * (1.35 if panicking(p) else 1.0) * (float(Modes.HAT.speed) if p.hat else 1.0) * (0.5 if kind == "glue" else 1.0)
	var k := 1.0 - exp(-(1.3 if active.has(Cards.at("ice")) or kind == "slick" else 12.0) * dt)
	p.vel += (dir.normalized() * speed - p.vel) * k
	if dir != Vector2.ZERO:
		p.h = rotate_toward(p.h, dir.angle(), 11.0 * dt)
	var pull := Vector2.ZERO
	if active.has(Cards.at("hole")):
		pull = p.pos.direction_to(Vector2(W, H) / 2.0) * 85.0
	if kind == "belt":
		pull += patch.push
	p.pos += (p.vel + pull) * dt
	for w: Maps.Solid in walls:
		var out := w.push(p.pos, r)
		if out == Vector2.ZERO:
			continue
		p.pos += out
		if w.bumper:
			p.vel = out.normalized() * Maps.BUMP
			p.bumped = true
	var exit := Maps.way_out(map_no, p.pos)
	if exit:
		p.pos = exit.at + exit.out * (Maps.TUBE + r + 4.0)
		p.vel = exit.out * maxf(p.vel.length(), 260.0)
		p.h = exit.out.angle()
		p.tubed = true
	p.pos = _keep_in(p.pos, r, wrap)


static func _keep_in(p: Vector2, r: float, wrap: bool) -> Vector2:
	if wrap:
		return p.posmodv(Vector2(W, H))
	return p.clamp(Vector2(r, r), Vector2(W - r, H - r))


static func clean_name(n: Variant) -> String:
	var out := str(n).strip_escapes().strip_edges().left(12)
	return out if out != "" else "Wizard"


func find(id: String) -> Tank:
	for p in tanks:
		if p.id == id:
			return p
	return null


func by_colour(c: int) -> Tank:
	for p in tanks:
		if p.c == c:
			return p
	return null


func _event(type: int, at: Vector2, a := 0, b := 0, c := 0) -> void:
	_ev_id += 1
	events.append([_ev_id, type, roundi(at.x), roundi(at.y), a, b, c, t])


## The newest `most` events, but a crowd of small ones never pushes out one that players must hear about.
static func newest(list: Array, most: int) -> Array:
	var extra := list.size() - most
	if extra <= 0:
		return list
	var out := []
	for e in list:
		if extra > 0 and not VITAL.has(e[1]):
			extra -= 1
		else:
			out.append(e)
	return out.slice(-most)


func _next_bolt() -> int:
	_bolt_id = (_bolt_id + 1) % 60000
	return _bolt_id


## How far a Wind-Up Spell is wound, 0 to 1.
func _wound(p: Tank) -> float:
	return clampf((p.idle - p.s.rate) / 1.6, 0.0, 1.0) if p.s.charge else 0.0
