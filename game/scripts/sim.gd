class_name Sim
extends RefCounted
## The whole game. Runs only on the host's computer. Nothing here draws or touches the network.
## Distances are in arena units: the floor is 1280 x 720 and a normal tank has radius 20.

enum Ph { LOBBY, COUNT, FIGHT, OVER, DRAFT, WIN }
enum Ev { CAST, HIT, TICK, FIZZ, BOOM, WARD, REFLECT, HEAL, DIE, SPARE, WALL, GO, PICK, SWAP, WIN, OVER, FUSE, TAUNT, HOP, LAND,
	STICK, LEAP, EAT, OWL, SNACK, POTATO, POP, SHOCK, FALL, BUMP, TUBE }

const W := 1280.0
const H := 720.0
const MAX_PLAYERS := 4
const MAX_BOLTS := 100
const MAX_THINGS := 60       ## Things lying on the floor that a snapshot can carry.
enum Thing { POTION, GLUE, SANDWICH, FIRE, TWIN }  ## Snapshot "mines" holds x, y, colour + kind * 8.
const READY := 9             ## Sent as a pick once a player has read what everyone picked. 5.0 ignores it.
const DRAFT_MOST := 45.0     ## Snapshots can't carry more than 51 seconds.
const OVER_TIME := 3.9       ## One second of slow motion, then the replay.
const SUDDEN_DEATH := 30.0   ## Lava starts closing in after this many seconds.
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
var _feud := {}
var _ev_id := 0
var _bolt_id := 0
var _pending: Array[Bolt] = []
var _flags := {}
var _plain := {}            # stats of a tank with no cards, for owls and bursts


func _init(first_to := 5) -> void:
	target = first_to
	to_lobby()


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


# --- shared with each player's own prediction, so every computer agrees ---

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
	var speed: float = 0.0 if p.ice > 0.0 else float(p.s.spd) * (0.4 if p.slow > 0.0 else 1.0) * (1.35 if panicking(p) else 1.0) * (0.5 if kind == "glue" else 1.0)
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


# --- players ---

## Two players called Sam become "Sam" and "Sam 2".
func _free_name(p: Tank) -> String:
	var out := p.asked
	var n := 2
	while tanks.any(func(q): return q != p and q.name == out):
		out = p.asked.left(10).strip_edges() + " %d" % n
		n += 1
	return out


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


func add(id: String, player_name: String, bot := false) -> Tank:
	if not bot and tanks.any(func(q): return q.away and q.asked == clean_name(player_name)):
		return _take_seat(id, player_name)  # they closed the game and joined again
	if tanks.size() >= MAX_PLAYERS:
		return null if bot else _take_seat(id, player_name)
	var p := Tank.new()
	p.id = id
	p.asked = clean_name(player_name)
	p.name = _free_name(p)
	p.bot = bot
	while by_colour(p.c):
		p.c += 1
	p.s = Cards.stats([], [])
	p.pos = Vector2(W, H) / 2.0
	_new_tally(p)
	tanks.append(p)
	if ph == Ph.LOBBY:
		_place()
	return p


## A full game still has room for a person if a bot is playing. Someone who dropped out gets their own tank back.
func _take_seat(id: String, player_name: String) -> Tank:
	var bots := tanks.filter(func(p): return p.bot and (not p.away or p.asked == clean_name(player_name)))
	if bots.is_empty():
		return null
	var p: Tank = bots[-1]
	for q in bots:
		if q.asked == clean_name(player_name):
			p = q
	p.id = id
	p.asked = clean_name(player_name)
	p.name = _free_name(p)
	p.bot = false
	p.away = false
	p.move = Vector2.ZERO
	p.fire = false
	p.ack = 0
	p.shots = 0; p.wards = 0; p.hops = 0; p.taunts = 0
	p.used_shots = 0; p.used_wards = 0; p.used_hops = 0; p.used_taunts = 0
	return p


func remove(id: String) -> void:
	var p := find(id)
	if not p:
		return
	if ph != Ph.LOBBY and (p.away or (Modes.teams(mode) and not p.bot)):  # a bot takes over, so nobody is left without a teammate
		p.bot = true
		p.away = false
		p.id = "bot%d" % randi()
		return
	if p.alive and ph == Ph.FIGHT:
		_event(Ev.BOOM, p.pos, 60)
	tanks.erase(p)
	if ph != Ph.LOBBY and tanks.size() < 2:
		to_lobby()


## The connection to this player went quiet. A bot looks after the tank until controls() brings them back.
func set_away(id: String) -> void:
	var p := find(id)
	if p and not p.bot:
		p.away = true
		p.bot = true
		p.fire = false


## Controls from a player. `c` may come from another computer; Codec has already checked the types.
func controls(id: String, c: Dictionary) -> void:
	var p := find(id)
	if not p or c.k < p.ack:
		return
	if p.away:
		p.away = false
		p.bot = false
		p.used_shots = c.shots; p.used_wards = c.wards; p.used_hops = c.hops; p.used_taunts = c.taunts  # what they pressed meanwhile doesn't count
	if c.k > p.ack:
		p.ack_t = 0.0
	p.ack = c.k
	p.move = c.move.limit_length(1.0)
	p.want_aim = c.aim
	p.fire = c.fire
	p.shots = c.shots
	p.wards = c.wards
	p.hops = c.hops
	p.taunts = c.taunts
	p.taunt_kind = clampi(c.taunt_kind, 0, Cards.TAUNTS.size() - 1)
	if c.pick >= 0 and c.pick_round == round_no:
		if c.pick == READY:
			p.ready = p.ready or (ph == Ph.DRAFT and reveal > 0.0)
		else:
			choose(p, c.pick)


func rename(id: String, player_name: String) -> void:
	var p := find(id)
	if p and ph == Ph.LOBBY:
		p.asked = clean_name(player_name)
		p.name = _free_name(p)


## Both only work in the lobby.
func set_mode(n: int) -> void:
	if ph == Ph.LOBBY:
		mode = clampi(n, 0, Modes.LIST.size() - 1)


# --- match flow ---

func to_lobby() -> void:
	ph = Ph.LOBBY
	map = 0
	_clear()
	rules = []
	round_no = 0
	extra = 0
	boss = -1
	for p in tanks:
		p.wins = 0
		p.half = 0
		p.cards = []
	_place()


func _clear() -> void:
	puddles.clear(); snacks.clear(); twins.clear(); echoes.clear()
	snack_t = 2.0; potato = null; potato_by = null; potato_t = 1.0
	bolts.clear(); mines.clear(); meteors.clear(); _pending.clear(); wall_hp.clear()
	broken = 0; lava = 0.0; tm = 0.0; clock = 0.0; swap_t = 7.0; meteor_t = 1.0; winner = -1


func _place() -> void:
	_plain = Cards.stats([], rules)
	for i in tanks.size():
		var p := tanks[i]
		p.s = Modes.stats(p.cards, rules, p.c == boss, tanks.size() - 1)
		p.pos = (LOBBY_SPAWNS if ph == Ph.LOBBY else Maps.corners(map))[p.c if ph != Ph.LOBBY and Modes.teams(mode) else i]  # teammates start on the same side
		p.vel = Vector2.ZERO
		p.h = p.pos.angle_to_point(Vector2(W, H) / 2.0)
		p.aim = p.h
		p.alive = true
		p.hp = p.s.hp
		p.lives = p.s.lives
		p.cd = 0.3; p.ward = 0.0; p.ward_cd = 0.0; p.hop_cd = 0.4; p.slow = 0.0; p.ice = 0.0; p.air = 0.0; p.landed = false
		p.bumped = false; p.tubed = false; p.shover = null; p.shoved_t = -9.0
		p.mine_t = 2.0; p.ram_t = 0.0; p.quill_t = 0.0; p.casts = 0
		p.idle = 0.0; p.itch = 0.0; p.itch_by = null; p.trade_t = 0.0; p.owl_t = 1.0; p.policy_t = 0.0; p.trail_at = p.pos; p.killer = null
		p.used_shots = p.shots; p.used_wards = p.wards; p.used_hops = p.hops; p.used_taunts = p.taunts
		p.offer = []; p.pick = -1


func _new_tally(p: Tank) -> void:
	p.tally = {}
	for a in Cards.AWARDS:
		p.tally[a.key] = 0.0


func start_match() -> void:
	_feud = {}
	awards = []
	rules = []
	round_no = 0
	extra = 0
	winner = -1
	for p in tanks:
		p.wins = 0
		p.half = 0
		p.cards = _draw(["spell", "part", "spell" if randf() < 0.5 else "part"].slice(0, Modes.LIST[mode].cards), [])
		_new_tally(p)
	start_round()


## After a match is won: same tanks, rules and scores, and the finish line moves on by as many wins again.
func keep_playing() -> void:
	if ph != Ph.WIN or tanks.size() < 2:
		return
	extra += target
	awards = []
	_start_draft()


func start_round() -> void:
	boss = Modes.next_boss(self)
	boss_harm = {}
	_clear()
	round_no += 1
	map = _next_map()
	tm = 2.6 if ph == Ph.DRAFT else 1.6  # a new rule is on the banner
	ph = Ph.COUNT
	_place()
	_seat()
	for p in tanks:
		p.safe = p.pos
	if has("hole"):  # the hole eats any wall in the middle
		for w in live_walls(map, 0):
			if w.touches(Vector2(W, H) / 2.0, 80.0) or w.moves and w.middle().distance_to(Vector2(W, H) / 2.0) < 260.0:
				broken |= 1 << w.i


## Every map comes up once, in a random order, before any comes back.
func _next_map() -> int:
	var fit := Maps.fitting(tanks.size())
	map_bag = map_bag.filter(func(m): return fit.has(m))
	if map_bag.is_empty():
		map_bag = fit.filter(func(m): return m != map)
		map_bag.shuffle()
	return map_bag.pop_back()


## Everyone gets a random starting spot each round.
func _seat() -> void:
	var spots := Maps.corners(map).slice(0, tanks.size())
	if Modes.teams(mode):  # partners share a side, but swap sides and corners
		var over := randf() < 0.5
		var turn := randf() < 0.5
		for p in tanks:
			p.pos = Maps.corners(map)[p.c]
			if over:
				p.pos.x = W - p.pos.x
			if turn:
				p.pos.y = H - p.pos.y
			p.h = p.pos.angle_to_point(Vector2(W, H) / 2.0)
			p.aim = p.h
		return
	if tanks.size() == 3:
		spots.assign(Maps.trio(map))
		var flip := randf() < 0.5
		for i in 3:
			if flip:
				spots[i].y = H - spots[i].y
	spots.shuffle()
	for i in tanks.size():
		var p := tanks[i]
		p.pos = spots[i]
		p.h = p.pos.angle_to_point(Vector2(W, H) / 2.0)
		p.aim = p.h


## Whether the round just won earned a point, which means cards are picked. The full marks stay up until the draft.
func scored() -> bool:
	return tanks.any(func(p): return p.half >= Modes.need(mode))


func _start_draft() -> void:
	for p in tanks:
		p.half = 0
	ph = Ph.DRAFT
	reveal = 0.0
	fused.clear()
	for p in tanks:
		p.pick = -1
		p.ready = false
		p.offer = _deal(p)
		p.bot_t = randf_range(1.0, 2.5)
	var voters := tanks.filter(func(p): return Modes.won(mode, p.c, winner))
	for p in voters:  # teammates vote on the same three rules
		p.offer = voters[0].offer.duplicate()
	tm = 0.0
	for p in tanks:
		tm = maxf(tm, minf(Reading.hand(p.offer), DRAFT_MOST))


## The round's winner picks a house rule for everyone. Everyone else picks an upgrade.
## Only a round that earned a point gets here, see scored(). In 2v2 the winning pair votes, see Modes.vote.
func _deal(p: Tank) -> Array:
	if Modes.won(mode, p.c, winner):
		return _draw(["rule", "rule", "rule"], rules + range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].get("min", 0) > tanks.size()))
	var no := []
	for c in p.cards:
		if p.cards.count(c) >= Cards.MAX_COPIES or Cards.LIST[c].get("once", false):
			no.append(c)
	if p.cards.size() + 1 < Cards.FUSION_AT * (Cards.fusions(p.cards).size() + 1):  # fusions are a payoff for a grown build
		no.append_array(range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind != "rule" and Cards.fusion_with(p.cards, i) >= 0))
	var out := _draw(["spell", "part", "spell" if randf() < 0.5 else "part"], no)
	# Later on, lean toward them a little, and more if you are behind.
	var near := []
	for i in Cards.LIST.size():
		if Cards.LIST[i].kind != "rule" and not no.has(i) and Cards.fusion_with(p.cards, i) >= 0:
			near.append(i)
	var lead := 0
	for q in tanks:
		lead = maxi(lead, q.wins)
	if near and randf() < 0.12 + 0.12 * (lead - p.wins) and not out.any(func(i): return near.has(i)):
		var c: int = near.pick_random()
		for i in 3:
			if Cards.LIST[out[i]].kind == Cards.LIST[c].kind:
				out[i] = c
				break
	return out


func _draw(kinds: Array, no: Array) -> Array:
	var out := []
	for kind in kinds:
		var from := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind == kind and not no.has(i) and not out.has(i))
		if from.is_empty():  # this kind has run out: anything of the same sort will do
			from = range(Cards.LIST.size()).filter(func(i): return (Cards.LIST[i].kind == "rule") == (kind == "rule") and not out.has(i))
		var total := 0.0
		for i in from:
			total += Cards.TIERS[Cards.tier(i)]
		var at := randf() * total
		var got: int = from[-1]
		for i in from:
			at -= Cards.TIERS[Cards.tier(i)]
			if at <= 0.0:
				got = i
				break
		out.append(got)
	return out


func choose(p: Tank, k: int) -> void:
	if ph != Ph.DRAFT or p.pick >= 0 or k < 0 or k >= p.offer.size():
		return
	var c: int = p.offer[k]
	p.pick = k
	if Cards.LIST[c].kind == "rule":
		c = Modes.vote(self)
		if c >= 0 and not rules.has(c):
			rules.append(c)
			if rules.size() > Cards.MAX_RULES:
				rules.pop_front()
	else:
		var f := Cards.fusion_with(p.cards, c)
		p.cards.append(c)
		if p.cards.size() > Cards.MAX_UPGRADES:
			p.cards.pop_front()
		if f >= 0:
			_event(Ev.FUSE, Vector2.ZERO, p.c, f)
			fused.append(f)
	_event(Ev.PICK, Vector2.ZERO, p.c)


func _event(type: int, at: Vector2, a := 0, b := 0, c := 0) -> void:
	_ev_id += 1
	events.append([_ev_id, type, roundi(at.x), roundi(at.y), a, b, c, t])


func step(dt: float) -> void:
	t += dt
	events = events.filter(func(e): return t - e[7] < 0.6).slice(-24)
	for p in tanks:
		p.ack_t += dt
		if p.taunts > p.used_taunts:
			if t > p.taunt_t and p.alive:
				p.taunt_t = t + 1.2
				p.tally.taunts += 1
				_event(Ev.TAUNT, p.pos, p.c, p.taunt_kind)
			p.used_taunts = p.taunts
	match ph:
		Ph.LOBBY:
			_drive(dt, false)
		Ph.COUNT:
			for p in tanks:
				if not p.bot:
					p.aim = p.want_aim
			tm -= dt
			if tm <= 0.0:
				ph = Ph.FIGHT
				_event(Ev.GO, Vector2.ZERO)
		Ph.FIGHT:
			_fight(dt)
		Ph.OVER:
			var slow := dt * 0.22 if tm > OVER_TIME - 1.0 else dt  # the last kill plays out in slow motion
			_move_bolts(slow)
			_drive(slow, false)
			tm -= dt
			if not scored() and tm <= OVER_TIME - QUICK_OVER:
				start_round()
			elif tm <= 0.0:
				var champ := by_colour(winner)
				if champ and champ.wins >= target + extra:
					ph = Ph.WIN
					tm = 0.0
					awards = _judge()
					_event(Ev.WIN, Vector2.ZERO)
				else:
					_start_draft()
		Ph.DRAFT:
			tm -= dt
			var all := true
			for p in tanks:
				if p.offer and p.pick < 0:
					p.bot_t -= dt
					var lead := Modes.follow(self, p)
					if tm < 0.0 or (p.bot and p.bot_t < 0.0 and lead != -1):
						choose(p, lead if lead >= 0 else randi() % 3)
					else:
						all = false
			if all:
				if reveal == 0.0:
					read_t = _reading_time()
				reveal += dt
				tm = read_t - reveal
				var people := tanks.filter(func(p): return not p.bot)
				if reveal > read_t or (people and reveal > 0.6 and people.all(func(p): return p.ready)):
					start_round()


## How long everyone's picks stay on the table. Ends early once every person is ready.
func _reading_time() -> float:
	if not tanks.any(func(p): return not p.bot):
		return 4.4 if fused else 2.4
	var time := Reading.table(tanks.filter(func(p): return p.pick >= 0 and p.pick < p.offer.size()).map(func(p): return p.offer[p.pick]))
	for f in fused:
		time += Reading.fusion(f)
	return minf(time, DRAFT_MOST)


## One award each, best fit first.
func _judge() -> Array:
	var out := []
	var left := tanks.duplicate()
	for i in Cards.AWARDS.size():
		var key: String = Cards.AWARDS[i].key
		var top: Tank = tanks[0]
		for p in tanks:
			if p.tally[key] > top.tally[key]:
				top = p
		if roundi(top.tally[key]) > 0 and left.has(top):
			left.erase(top)
			out.append([i, top.c, mini(roundi(top.tally[key]), 60000)])
	return out


# --- driving ---

func _drive(dt: float, armed: bool) -> void:
	var walls := live_walls(map, broken, t)
	for p in tanks:
		if not p.alive:
			continue
		if p.bot:
			_think(p, dt, walls, armed)
		p.aim = p.want_aim
		p.slow = maxf(0.0, p.slow - dt)
		p.ice = maxf(0.0, p.ice - dt)
		p.hop_cd -= dt
		if p.hops > p.used_hops:
			if p.hop_cd <= 0.0 and p.air <= 0.0 and p.ice <= 0.0:
				start_hop(p)
				p.hop_cd = p.s.hop_cd
				p.tally.hops += 1
				_event(Ev.HOP, p.pos, p.c)
				if armed:
					_take_off(p)
			p.used_hops = p.hops
		move_tank(p, dt, walls, rules, map)
		if p.bumped:
			p.bumped = false
			_event(Ev.BUMP, p.pos, p.c)
		if p.tubed:
			p.tubed = false
			_event(Ev.TUBE, p.pos, p.c)
		if p.landed:
			_land(p, armed)
		if p.air <= 0.0 and Maps.gaps(map):
			if Maps.over_gap(map, p.pos, -4.0):
				_fall(p)
			elif not Maps.over_gap(map, p.pos, p.s.r + 4.0) and p.alive:
				p.safe = p.pos
	for i in tanks.size():
		for j in range(i + 1, tanks.size()):
			var a := tanks[i]
			var b := tanks[j]
			if not a.alive or not b.alive or a.air > 0.0 or b.air > 0.0:
				continue
			var gap := b.pos - a.pos
			var over: float = a.s.r + b.s.r - gap.length()
			if over <= 0.0:
				continue
			var n := gap.normalized() if gap != Vector2.ZERO else Vector2.RIGHT
			var av := a.vel.dot(n)
			var bv := -b.vel.dot(n)
			a.pos -= n * over / 2.0
			b.pos += n * over / 2.0
			if armed:
				_ram(a, b, av + (maxf(0.0, bv) if a.s.scorpion else 0.0), n)
				_ram(b, a, bv + (maxf(0.0, av) if b.s.scorpion else 0.0), -n)
				if potato == a:
					_pass_potato(b, a)
				elif potato == b:
					_pass_potato(a, b)


## Into a gap: it hurts, and you climb out where you last stood.
func _fall(p: Tank) -> void:
	_event(Ev.FALL, p.pos, p.c)
	p.vel = Vector2.ZERO
	p.pos = p.safe
	_hurt(p, FALL_HURT, p.shover if t - p.shoved_t < SHOVED and tanks.has(p.shover) else null)


func _take_off(p: Tank) -> void:
	if not p.s.itch_deep and (not p.itch_by or not p.itch_by.s.itch_deep):
		p.itch = 0.0
	if p.s.popper:
		_event(Ev.POP, p.pos, p.c)
		_ring(p, 6 * p.s.popper, 12.0)
	if p.s.decoy:
		twins = twins.filter(func(d): return d.o != p)
		twins.append({"pos": p.pos, "o": p, "t": 6.0})


func _ram(a: Tank, b: Tank, v: float, n: Vector2) -> void:
	if a.s.ram <= 0.0 or a.ram_t > 0.0 or v < 90.0 or not a.alive or not b.alive:
		return
	a.ram_t = 0.7
	b.vel += n * 520.0
	_event(Ev.HIT, b.pos, a.c)
	if b.ward > 0.0:
		return
	_hurt(b, a.s.ram * _share(b, a), a)
	if a.s.drain and a.alive and not mates(a, b):
		a.hp = minf(a.s.hp, a.hp + a.s.ram)


func _land(p: Tank, armed: bool) -> void:
	p.landed = false
	_event(Ev.LAND, p.pos, p.c)
	if not armed:
		return
	for q in tanks:
		if q == p or not q.alive or q.air > 0.0 or q.ward > 0.0 or p.pos.distance_to(q.pos) > p.s.r + q.s.r + 22.0:
			continue
		q.vel += p.pos.direction_to(q.pos) * 420.0
		if not mates(p, q):
			p.tally.stomps += 1
		_event(Ev.HIT, q.pos, p.c)
		_hurt(q, p.s.stomp * _share(q, p), p)
	if p.s.cannon:
		_event(Ev.SHOCK, p.pos, p.c, SHOCK)
		for q in tanks:
			if q != p and q.alive and q.air <= 0.0 and q.ward <= 0.0 and not mates(p, q) and p.pos.distance_to(q.pos) < SHOCK + q.s.r:
				q.vel += p.pos.direction_to(q.pos) * 900.0
		for b in bolts:
			if b.o != p and not mates(p, b.o) and b.pos.distance_to(p.pos) < SHOCK + b.r and not b.orbiting:
				_take_over(b, p, p.pos.direction_to(b.pos))
	if p.s.finale:
		_ring(p, 12, 22.0)
	if p.s.soup:
		for i in 3:
			_drop_mine(p, _keep_in(p.pos + Vector2.from_angle(p.h + i * 2.1) * 55.0, 20.0, false), 0.35)


func _drop_mine(p: Tank, at: Vector2, arm: float) -> void:
	if Maps.over_gap(map, at):
		return
	mines.append({"pos": at, "o": p, "arm": arm})
	var own := mines.filter(func(m): return m.o == p)
	if own.size() > maxi(6 if p.s.soup else 3, 3 * p.s.mine):
		mines.erase(own[0])


# --- fighting ---

func _fight(dt: float) -> void:
	clock += dt
	_drive(dt, true)
	_floor_things(dt)
	for p in tanks:
		if not p.alive:
			if _flags.get("sore"):
				_sulk(p)
			continue
		p.idle += dt
		if p.itch > 0.0:
			p.itch -= dt
			p.itch_t -= dt
			if p.itch_t <= 0.0:
				p.itch_t = 0.5
				_hurt(p, p.itch_by.s.itch, p.itch_by)
				if not p.alive:
					continue
		if p.s.owl:
			p.owl_t -= dt
			if p.owl_t <= 0.0:
				p.owl_t = 1.5 / p.s.owl
				_hoot(p)
		p.cd -= dt; p.ward_cd -= dt; p.ward -= dt; p.ram_t -= dt
		p.hp = minf(p.s.hp, p.hp + p.s.regen * dt)
		if p.wards > p.used_wards:
			if p.ward_cd <= 0.0:
				p.ward = 0.42
				p.ward_cd = p.s.ward_cd
				_event(Ev.WARD, p.pos, p.c)
				if p.s.cooker:
					_explode(p.pos, 130.0, 50.0, p, p.s.freeze)
			p.used_wards = p.wards
		if (p.fire or p.shots > p.used_shots) and p.cd <= 0.0:
			p.used_shots = p.shots
			_cast(p)
		if p.s.mine:
			p.mine_t -= dt
			if p.mine_t < 0.0:
				p.mine_t = 2.8 / p.s.mine
				_drop_mine(p, p.pos, 0.9)
	_move_bolts(dt)
	_hazards(dt)
	var last := Modes.result(self)
	if last != -2:
		winner = last
		for p in tanks:
			if Modes.won(mode, p.c, winner):
				p.half += 1
				if p.half >= Modes.need(mode):
					p.wins += 1
		ph = Ph.OVER
		tm = OVER_TIME
		_event(Ev.OVER, Vector2.ZERO)


func _cast(p: Tank) -> void:
	p.cd = p.s.rate * (0.6 if panicking(p) else 1.0)
	p.casts += 1
	var k := _wound(p)
	p.idle = 0.0
	var heal: bool = p.s.bless and p.casts % 4 == 0
	_volley(p, p.pos, p.aim, k, 1.0, heal, p.casts)
	for i in p.s.echo:
		echoes.append({"o": p, "pos": p.pos, "aim": p.aim, "k": k, "t": 0.6 * (i + 1) if p.s.echo < 3 else 0.28 * (i + 1), "heal": heal, "casts": p.casts})
	if has("recoil"):
		p.vel -= Vector2.from_angle(p.aim) * (100.0 if has("ice") else 330.0)  # on ice nothing stops you


## How far a Wind-Up Spell is wound, 0 to 1.
func _wound(p: Tank) -> float:
	return clampf((p.idle - p.s.rate) / 1.6, 0.0, 1.0) if p.s.charge else 0.0


## Every bolt of one cast: `k` is how far it was wound up, `power` multiplies its damage.
func _volley(p: Tank, from: Vector2, aim: float, k: float, power: float, heal: bool, casts: int) -> void:
	var s := p.s
	var dirs := [0.0]
	if s.disco:  # one always goes where you aim
		for i in 8:
			dirs.append(i * PI / 4.0 + fmod(casts * 0.16, PI / 4.0))
	else:
		for i in s.rear:
			dirs.append(PI + i * 0.3)
		for i in s.side:
			dirs.append(PI / 2.0 - i * 0.4)
			dirs.append(-PI / 2.0 + i * 0.4)
	for d in dirs:
		for i in s.n:
			var a: float = aim + d + (i - (s.n - 1) / 2.0) * 0.17 + randf_range(-s.spread, s.spread)
			var b := _bolt(p, from + Vector2.from_angle(a) * (s.r + 4.0), a, s)
			b.heal = heal
			b.safe = d != 0.0
			b.d *= power
			if k > 0.0:
				b.d *= lerpf(1.0, s.charge, k)
				b.r *= lerpf(1.0, s.charge_r, k)
				b.vel *= lerpf(1.0, 1.35, k)
			if s.wiggle:
				b.vel = b.vel.rotated(s.wiggle * (1.0 if b.id % 2 else -1.0))
			bolts.append(b)
	while bolts.size() > MAX_BOLTS:
		bolts.pop_front()
	_event(Ev.CAST, from + Vector2.from_angle(aim) * s.r * 1.6, p.c)


## The nearest thing `o` would shoot at from `at`: an enemy tank, or a cardboard twin of one. Vector2.INF if nothing is in reach.
func _prey(o: Tank, at: Vector2, reach: float) -> Vector2:
	var best := reach
	var out := Vector2.INF
	for q in tanks:
		if q.alive and q != o and not mates(o, q) and q.pos.distance_to(at) < best:
			best = q.pos.distance_to(at)
			out = q.pos
	for d in twins:
		if d.o != o and not mates(o, d.o) and d.pos.distance_to(at) < best:
			best = d.pos.distance_to(at)
			out = d.pos
	return out


func _hoot(p: Tank) -> void:
	var prey := _prey(p, p.pos, 560.0)
	if prey == Vector2.INF:
		return
	var a := p.pos.angle_to_point(prey) + randf_range(-0.07, 0.07)
	var b := _bolt(p, p.pos + Vector2.from_angle(a) * (p.s.r + 4.0), a, _plain)
	b.d = 13.0
	b.r *= 0.75
	bolts.append(b)
	_event(Ev.OWL, p.pos, p.c)


## A fizzled wizard's rock, aimed roughly at whoever got them.
func _sulk(p: Tank) -> void:
	if t < p.sore_t or not (p.bot or p.fire or p.shots > p.used_shots):
		return
	p.used_shots = p.shots
	p.sore_t = t + 2.4
	var foe := p.killer
	if not foe or not foe.alive or not tanks.has(foe):
		var left := tanks.filter(func(q): return q.alive and not mates(p, q))
		if left.is_empty():
			return
		foe = left.pick_random()
	var at := foe.pos + foe.vel * randf_range(0.0, 0.8) + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 60.0)
	meteors.append({"pos": at.clamp(Vector2(40, 40), Vector2(W - 40, H - 40)), "t": 1.2, "o": p})


## Makes a bolt `p`'s own and sends it off along `n`.
func _take_over(b: Bolt, p: Tank, n: Vector2) -> void:
	b.vel = n * maxf(320.0, b.vel.length()) * 1.15
	b.o = p
	b.hot = false
	b.safe = false
	b.home = 0
	b.age = 0.1
	b.stuck = 2 if b.stuck else 0
	p.tally.reflect += 1
	_event(Ev.REFLECT, b.pos, p.c)


func _bolt(o: Tank, at: Vector2, a: float, s: Dictionary) -> Bolt:
	var b := Bolt.new()
	b.id = _next_bolt()
	b.o = o
	b.pos = at
	b.vel = Vector2.from_angle(a) * float(s.bs)
	b.s = s
	b.r = s.br
	b.d = s.dmg
	b.life = s.life
	b.bounces = s.bounce
	return b


func _next_bolt() -> int:
	_bolt_id = (_bolt_id + 1) % 60000
	return _bolt_id


func _steer(b: Bolt, to: Vector2, rate: float) -> void:
	b.vel = Vector2.from_angle(rotate_toward(b.vel.angle(), b.pos.angle_to_point(to), rate)) * b.vel.length()


func _move_bolts(dt: float) -> void:
	var out: Array[Bolt] = []
	var armed := ph == Ph.FIGHT
	_flags = {"wrap": has("wrap"), "hole": has("hole"), "crumble": has("crumble"), "return": has("return"), "wind": has("wind"), "sore": has("sore")}
	var magnets := tanks.filter(func(p): return p.alive and p.s.magnet > 0.0)
	_flags.magnets = magnets
	_flags.walls = live_walls(map, broken, t)
	_flags.tubes = not Maps.tubes(map).is_empty()
	for b in bolts:
		if _move_bolt(b, dt, armed, out):
			out.append(b)
	bolts = out
	bolts.append_array(_pending)
	_pending.clear()
	if armed and bolts.any(func(b): return b.s.hungry):
		_eat()
	if bolts.size() > MAX_BOLTS:
		bolts = bolts.slice(-MAX_BOLTS)


## Hungry bolts swallow enemy bolts they touch. Between two hungry ones, the stronger eats.
func _eat() -> void:
	var gone := {}
	for b in bolts:
		if not b.s.hungry or gone.has(b):
			continue
		for q in bolts:
			if q.o == b.o or gone.has(q) or mates(b.o, q.o) or b.pos.distance_to(q.pos) > b.r + q.r or (q.s.hungry and q.d > b.d):
				continue
			if b.meals >= 1:
				break
			b.meals += 1
			gone[q] = true
			b.d = minf(120.0, b.d + q.d * 0.2)
			b.r = minf(maxf(b.r, 22.0), b.r + 2.0)
			b.life += 0.3
			if b.s.buffet and b.o.alive:
				b.o.hp = minf(b.o.s.hp, b.o.hp + 3.0)
			_event(Ev.EAT, b.pos, b.o.c)
	if gone:
		bolts = bolts.filter(func(b): return not gone.has(b))


## A stuck bolt waits for an enemy. Returns whether it is still there.
func _wait_stuck(b: Bolt, armed: bool) -> bool:
	if armed:
		var prey := _prey(b.o, b.pos, 150.0)
		if prey != Vector2.INF:
			b.stuck = 2
			b.vel = b.pos.direction_to(prey) * maxf(420.0, b.s.bs)
			b.age = 0.0
			b.life = 0.55
			b.bounces = 0
			_event(Ev.LEAP, b.pos, b.o.c)
			return true
	if b.age < b.life:
		return true
	_event(Ev.FIZZ, b.pos, b.o.c)
	return false


func _stick(b: Bolt) -> void:
	b.stuck = 1
	b.vel = Vector2.ZERO
	b.age = 0.0
	b.life = b.s.stick_t
	_event(Ev.STICK, b.pos, b.o.c)
	var own := bolts.filter(func(q): return q.stuck == 1 and q.o == b.o)
	if own.size() > b.s.stick_n:
		own[0].age = 99.0


## Moves one bolt. Returns whether it is still flying. New bolts go in `born`.
func _move_bolt(b: Bolt, dt: float, armed: bool, born: Array[Bolt]) -> bool:
	var s := b.s
	b.age += dt
	if b.stuck == 1:
		return _wait_stuck(b, armed)
	if s.orbit and b.age > 0.2 and b.home == 0:
		return _orbit_bolt(b, dt, armed)
	if b.home > 0:
		_steer(b, b.o.pos, 7.0 * dt)
		if b.home == 1 and b.o.alive and b.pos.distance_to(b.o.pos) < b.o.s.r + 8.0:
			b.o.cd = minf(b.o.cd, 0.12)
			return false  # a caught boomerang is harmless
	elif s.homing > 0.0:
		var prey := _prey(b.o, b.pos, 2000.0 if s.snake else 420.0)
		if prey != Vector2.INF:
			_steer(b, prey, s.homing * dt)
	if b.home == 0 and b.stuck == 0:
		if s.steer and b.o.alive:
			b.vel = Vector2.from_angle(rotate_toward(b.vel.angle(), b.o.aim, s.steer * dt)) * b.vel.length()
		if s.wiggle:
			b.vel = b.vel.rotated(-s.wiggle * 11.0 * sin(b.age * 11.0) * dt * (1.0 if b.id % 2 else -1.0))
	if _flags.wind:
		b.vel += Vector2.from_angle(wind_angle(t)) * 300.0 * dt
	if armed:
		for p: Tank in _flags.magnets:
			if p == b.o or b.home > 0 or mates(p, b.o) or b.pos.distance_to(p.pos) > 105.0 + p.s.r or (p.pos - b.pos).dot(b.vel) <= 0.0:
				continue
			if p.s.policy and t > p.policy_t:
				p.policy_t = t + 2.2
				_take_over(b, p, b.pos.direction_to(b.o.pos))
				return true
			b.vel = Vector2.from_angle(rotate_toward(b.vel.angle(), p.pos.angle_to_point(b.pos), p.s.magnet * dt)) * b.vel.length()
	if _flags.hole:
		b.vel += (Vector2(W, H) / 2.0 - b.pos).limit_length(60.0) / 60.0 * 420.0 * dt
	if s.grow:
		b.r = maxf(b.r, minf(s.max_r, b.r + s.grow_rate * s.grow * dt))
		b.d += 15.0 * s.grow * dt
	if b.gen < s.split and b.age > 0.32 and b.home == 0 and b.stuck == 0:
		for i in s.fan:
			var c := b.copy()
			c.id = _next_bolt()
			c.gen += 1
			c.age = 0.0
			c.d *= 0.55
			c.r = maxf(4.0, c.r * 0.8)
			c.vel = b.vel.rotated((i - (s.fan - 1) / 2.0) * 0.32)
			born.append(c)
		return false
	if s.ret and b.home == 0 and b.stuck == 0 and b.age > 0.8:
		b.home = 1
		b.d *= 1.6
		b.life += 1.4
		b.vel = -b.vel

	var dead := false
	var ghost: bool = s.ghost or b.home > 0
	for ax in 2:
		var size := W if ax == 0 else H
		var bounced := false
		b.pos[ax] += b.vel[ax] * dt
		if b.pos[ax] < b.r or b.pos[ax] > size - b.r:
			if _flags.wrap:
				b.pos[ax] = fposmod(b.pos[ax], size)
			else:
				b.pos[ax] = clampf(b.pos[ax], b.r, size - b.r)
				b.vel[ax] = -b.vel[ax]
				bounced = true
		if not ghost:
			for w: Maps.Solid in _flags.walls:
				if w.is_round or w.moves or broken >> w.i & 1 or not w.touches(b.pos, b.r):
					continue
				b.pos[ax] -= b.vel[ax] * dt
				b.vel[ax] = -b.vel[ax]
				bounced = true
				_chip(w)
				break
		if bounced and b.home == 0 and _bounce(b):
			dead = true
	if not ghost:
		for w: Maps.Solid in _flags.walls:  # round and moving things push a bolt out along the shortest way
			if not (w.is_round or w.moves) or broken >> w.i & 1:
				continue
			var out := w.push(b.pos, b.r)
			if out == Vector2.ZERO:
				continue
			b.pos = (b.pos + out).clamp(Vector2(b.r, b.r), Vector2(W - b.r, H - b.r))
			var n := out.normalized()
			if b.vel.dot(n) >= 0.0:
				continue
			b.vel = b.vel.bounce(n)
			if w.bumper:  # a free bounce, and a faster bolt
				b.vel = b.vel.limit_length(760.0) * 1.2
				b.hot = not b.safe and not s.pinball
				_event(Ev.BUMP, b.pos, b.o.c, 1)
			else:
				_chip(w)
				if _bounce(b):
					dead = true
		if _flags.tubes:
			var exit := Maps.way_out(map, b.pos)
			if exit:
				b.pos = exit.at + exit.out * (Maps.TUBE + b.r + 4.0)
				b.vel = exit.out.rotated(randf_range(-0.12, 0.12)) * b.vel.length()
				b.hot = not b.safe and not s.pinball
				_event(Ev.TUBE, b.pos, b.o.c, 1)
	if b.age > b.life:
		dead = true

	if armed:
		for p in tanks:
			if not p.alive or p.air > 0.0 or (p == b.o and not b.hot):
				continue
			var gap := b.pos - p.pos
			var d := gap.length()
			if p.ward > 0.0 and d < p.s.r + 20.0 + b.r:
				if b.o == p and b.home == 0:
					continue
				var n := gap / d if d > 0.0 else Vector2.RIGHT
				b.pos = p.pos + n * (p.s.r + 22.0 + b.r)
				_take_over(b, p, n)
				if p.s.mirror:
					for a in [-0.35, 0.35]:
						var c := b.copy()
						c.id = _next_bolt()
						c.vel = b.vel.rotated(a)
						c.stuck = b.stuck
						born.append(c)
				return true
			if d < p.s.r + b.r:
				_strike(b, p)
				return false
		for d in twins:
			if d.o != b.o and not mates(d.o, b.o) and d.pos.distance_to(b.pos) < 20.0 + b.r:
				_pop_twin(d)
				return false
	if not dead:
		return true
	if s.sticky and b.stuck == 0 and b.home == 0 and armed:
		_stick(b)
		return true
	if armed:
		b.o.tally.miss += 1
	if s.boom > 0.0 and armed:
		_explode(b.pos, s.boom, b.d * 0.8, b.o, s.freeze)
	else:
		_event(Ev.FIZZ, b.pos, b.o.c)
	if _flags["return"] and not b.safe and b.home == 0 and b.o.alive and armed:
		var speed := b.vel.length() * 0.7
		b.home = 2
		b.hot = true
		b.age = 0.0
		b.life = 2.0
		b.d *= 0.5
		b.vel = b.pos.direction_to(b.o.pos) * speed
		return true
	return false


## A bolt hit something hard. Returns whether that was one time too many.
func _bounce(b: Bolt) -> bool:
	b.hot = not b.safe and not b.s.pinball
	if b.s.pinball and b.d < 90.0:
		b.d *= 1.4
		b.vel *= 1.14
		b.r = minf(16.0, b.r * 1.14)
	b.bounces -= 1
	if b.bounces < 0:
		return true
	_event(Ev.TICK, b.pos, b.o.c)
	return false


## A bolt hit this wall. Soft ones break after a few hits, and all of them do under Cheap Walls.
func _chip(w: Maps.Solid) -> void:
	if w.bumper or w.tunnel or not (w.soft or _flags.crumble):
		return
	var full: int = mini(w.soft, Maps.SOFT) if w.soft and _flags.crumble else (w.soft if w.soft else Maps.SOFT)
	wall_hp[w.i] = wall_hp.get(w.i, full) - 1
	if wall_hp[w.i] <= 0:
		broken |= 1 << w.i
		_event(Ev.WALL, w.middle(), w.i)


func _orbit_bolt(b: Bolt, dt: float, armed: bool) -> bool:
	if not b.orbiting:
		b.orbiting = true
		b.orbit = b.o.pos.angle_to_point(b.pos)
		b.orbit_r = 92.0 + b.id % 3 * 17.0
		b.life = 4.0
		var own := bolts.filter(func(q): return q.orbiting and q.o == b.o)
		if own.size() > 9:
			own[0].age = 99.0
	if not b.o.alive or b.age > b.life:
		_event(Ev.FIZZ, b.pos, b.o.c)
		return false
	b.orbit += 4.4 * dt
	b.pos = b.o.pos + Vector2.from_angle(b.orbit) * (b.orbit_r + b.age * 20.0)
	for q in bolts:  # the ring eats other wizards' bolts
		if q.o != b.o and not mates(q.o, b.o) and not q.orbiting and q.age < q.life and q.pos.distance_to(b.pos) < q.r + b.r + 6.0:
			q.age = 99.0
			_event(Ev.FIZZ, b.pos, b.o.c)
			return false
	b.vel = Vector2.from_angle(b.orbit + PI / 2.0) * 400.0
	if armed:
		for p in tanks:
			if p == b.o or mates(p, b.o) or not p.alive or p.air > 0.0 or p.pos.distance_to(b.pos) > p.s.r + b.r + (20.0 if p.ward > 0.0 else 0.0):
				continue
			if p.ward > 0.0:
				_event(Ev.FIZZ, b.pos, b.o.c)
			else:
				_strike(b, p)
			return false
	return true


func _strike(b: Bolt, p: Tank) -> void:
	var s := b.s
	var foe := p != b.o and not mates(p, b.o)
	if b.heal and s.unholy and foe:
		_event(Ev.HIT, p.pos, b.o.c)
		_hurt(p, b.d * 1.5, b.o)
		b.o.hp = minf(b.o.s.hp, b.o.hp + b.d * 0.6)
		return
	if b.heal:
		if foe:
			b.o.tally.healed += 1
		p.hp = minf(p.s.hp, p.hp + b.d)
		_event(Ev.HEAL, p.pos, p.c)
		return
	if s.hook and foe and b.o.alive:  # never so hard that the tank flies past you
		var grip := 1.3 if has("ice") else 12.0
		p.vel += p.pos.direction_to(b.o.pos) * minf(s.hook, p.pos.distance_to(b.o.pos) * grip * (1.7 if s.scorpion else 0.85))
		p.vel += b.vel.normalized() * maxf(0.0, s.kb - 110.0) * 0.3
	else:
		p.vel += b.vel.normalized() * float(s.kb)
	if s.itch and foe:
		p.itch = 5.0 if s.itch_deep else 3.0
		p.itch_t = minf(p.itch_t, 0.5) if p.itch_t > 0.0 else 0.5
		p.itch_by = b.o
	p.slow = maxf(p.slow, s.slow)
	_event(Ev.HIT, b.pos, b.o.c)
	if s.boom > 0.0:
		_explode(b.pos, s.boom, b.d * 0.5, b.o, s.freeze)
	var k := _share(p, b.o)
	if p.s.ram > 20.0 and p.vel.length() > 90.0 and p.vel.normalized().dot(b.vel.normalized()) < -0.5:
		k *= 0.5  # the battering ram shields the front while driving
	_hurt(p, b.d * k, b.o)
	if foe and b.o.alive:
		b.o.hp = minf(b.o.s.hp, b.o.hp + b.d * s.vamp)
	if potato == b.o and foe:
		_pass_potato(p, b.o)
	if b.o.s.trade and foe and p.alive and b.o.alive and t > b.o.trade_t and ph == Ph.FIGHT:
		b.o.trade_t = t + 1.2
		var mine := b.o.pos
		b.o.pos = p.pos
		p.pos = mine
		for q: Tank in [p, b.o]:
			q.air = 0.0
			_event(Ev.SWAP, q.pos, q.c)
		if b.o.s.trade_bomb:
			_drop_mine(b.o, p.pos, 0.45)


func _explode(at: Vector2, r: float, dmg: float, o: Tank, freeze := 0) -> void:
	_event(Ev.BOOM, at, roundi(r), freeze)
	for p in tanks:
		var d := p.pos.distance_to(at)
		if p == o and p.s.orbit:  # your own ring never hurts you
			continue
		if not p.alive or p.air > 0.0 or p.ward > 0.0 or d > r + p.s.r:
			continue
		if freeze and p != o and not mates(p, o):
			p.ice = maxf(p.ice, 1.1)
		var k: float = 1.0 - 0.5 * d / (r + p.s.r)
		p.vel += at.direction_to(p.pos) * 260.0 * k
		_hurt(p, dmg * k * _share(p, o), o)


## You hurt yourself and your teammate half as much as anyone else.
func _share(p: Tank, by: Tank) -> float:
	return 0.5 if p == by or mates(p, by) else 1.0


## A burst of bolts out of a tank. They wait in _pending so the bolt list isn't changed while it is walked.
func _ring(p: Tank, n: int, dmg: float) -> void:
	var s := _plain
	var turn := randf() * TAU
	for i in n:
		var a := turn + i * TAU / n
		var b := _bolt(p, p.pos + Vector2.from_angle(a) * (p.s.r + 12.0), a, s)
		b.vel *= 0.75
		b.d = dmg
		b.safe = true
		b.life *= 0.7
		_pending.append(b)


func _hurt(p: Tank, d: float, by: Tank) -> void:
	if not p.alive or ph != Ph.FIGHT:
		return
	p.tally.taken += d
	if by and by != p:
		p.shover = by
		p.shoved_t = t
	if by == p:
		p.tally["self"] += d
	if p.c == boss and by and by != p:
		boss_harm[by.c] = boss_harm.get(by.c, 0.0) + minf(d, p.hp)
	p.hp -= d
	if p.s.quill and d > 4.0 and t > p.quill_t:
		p.quill_t = t + 0.5
		_ring(p, p.s.quill, 15.0)
		if p.s.cactus:
			p.hp += 8.0
	if p.hp > 0.0:
		return
	if p.lives > 0:
		p.lives -= 1
		p.hp = p.s.hp * 0.5 if p.s.council else minf(25.0, p.s.hp)
		p.ward = 0.5
		_event(Ev.SPARE, p.pos, p.c, p.s.council)
		if p.s.council:
			_explode(p.pos, 150.0, 30.0, p)
		return
	p.alive = false
	p.hp = 0.0
	var foe := by if by != p else null
	p.killer = foe
	p.sore_t = t + 1.0
	var times := 0
	if foe:
		if not mates(foe, p):
			foe.tally.kills += 1
		var key := "%s>%s" % [foe.id, p.id]
		_feud[key] = _feud.get(key, 0) + 1
		times = _feud[key]
		if foe.bot and randf() < 0.4:
			foe.taunts += 1
			foe.taunt_kind = randi() % Cards.TAUNTS.size()
	_event(Ev.DIE, p.pos, p.c, foe.c if foe else 255, times)
	if has("burst"):
		_ring(p, 14, 22.0)


func _hazards(dt: float) -> void:
	var early := has("lava")
	lava = clampf((clock - (3.0 if early else SUDDEN_DEATH)) * (11.0 if early else 16.0), 0.0, H / 2.0 + 10.0)
	var middle := Vector2(W, H) / 2.0
	var hole := has("hole")
	for p in tanks:
		if not p.alive or p.air > 0.0:
			continue
		if lava > 0.0 and not Rect2(lava, lava, W - 2.0 * lava, maxf(0.0, H - 2.0 * lava)).has_point(p.pos):
			_burn(p, 24.0 * dt)
		if hole and p.pos.distance_to(middle) < 34.0:
			_burn(p, 30.0 * dt)
	for m in mines.duplicate():
		m.arm -= dt
		if m.arm < 0.0 and tanks.any(func(p): return p != m.o and p.alive and p.air <= 0.0 and p.pos.distance_to(m.pos) < p.s.r + 14.0):
			mines.erase(m)
			_explode(m.pos, 74.0, 40.0, m.o)
	if has("meteor"):
		meteor_t -= dt
		if meteor_t < 0.0:
			meteor_t = randf_range(0.4, 0.8)
			meteors.append({"pos": Vector2(randf_range(60, W - 60), randf_range(60, H - 60)), "t": 1.2})
	if meteors:
		for m in meteors:
			m.t -= dt
			if m.t <= 0.0:
				_explode(m.pos, 64.0, 38.0, m.get("o"))
		meteors = meteors.filter(func(m): return m.t > 0.0)
	if has("swap"):
		swap_t -= dt
		if swap_t <= 0.0:
			swap_t = 7.0
			var alive := tanks.filter(func(p): return p.alive)
			var spots := alive.map(func(p): return p.pos)
			for i in alive.size():
				alive[i].pos = spots[(i + 1) % spots.size()]
				alive[i].air = 0.0
				_event(Ev.SWAP, alive[i].pos, alive[i].c)


func _burn(p: Tank, d: float, by: Tank = null) -> void:
	p.quill_t = maxf(p.quill_t, t + 0.1)
	_hurt(p, d, by)


# --- echoes, trails, twins, sandwiches and the hot potion ---

func _floor_things(dt: float) -> void:
	for e in echoes.duplicate():
		e.t -= dt
		if e.t <= 0.0:
			echoes.erase(e)
			if e.o.alive:
				_volley(e.o, e.pos, e.aim, e.k, 0.5, e.heal, e.casts)
	for p in tanks:
		if not p.alive or not p.s.glue or p.air > 0.0 or p.pos.distance_to(p.trail_at) < 44.0:
			continue
		p.trail_at = p.pos
		puddles.append({"pos": p.pos, "o": p, "t": 5.0})
		var own := puddles.filter(func(q): return q.o == p)
		if own.size() > 12:
			puddles.erase(own[0])
	for q in puddles:
		q.t -= dt
		for p in tanks:
			if p == q.o or not p.alive or p.air > 0.0 or p.ward > 0.0 or mates(p, q.o) or p.pos.distance_to(q.pos) > p.s.r + 18.0:
				continue
			p.slow = maxf(p.slow, 0.6)
			if q.o.s.burn and ph == Ph.FIGHT:
				_burn(p, 38.0 * dt, q.o)
	puddles = puddles.filter(func(q): return q.t > 0.0)
	for d in twins.duplicate():
		d.t -= dt
		if d.t <= 0.0:
			twins.erase(d)
		elif tanks.any(func(p): return p != d.o and p.alive and p.air <= 0.0 and not mates(p, d.o) and p.pos.distance_to(d.pos) < p.s.r + 20.0):
			_pop_twin(d)
	if has("snack"):
		_serve(dt)
	if has("blood"):
		for p in tanks:
			if p.alive:
				_burn(p, 3.0 * dt)
	if has("potato"):
		_tick_potato(dt)


func _pop_twin(d: Dictionary) -> void:
	twins.erase(d)
	if d.o.s.trojan:
		_explode(d.pos, 115.0, 60.0, d.o)
	else:
		_event(Ev.FIZZ, d.pos, d.o.c)


func _serve(dt: float) -> void:
	snack_t -= dt
	if snack_t <= 0.0:
		snack_t = randf_range(3.5, 5.5)
		var walls := live_walls(map, broken, t)
		var edge := lava + 70.0
		for i in 12:  # look for a clear spot
			if snacks.size() >= 3 or edge > H / 2.0 - 10.0:
				break
			var at := Vector2(randf_range(edge, W - edge), randf_range(edge, H - edge))
			if walls.any(func(w): return w.touches(at, 34.0)) or Maps.over_gap(map, at, 26.0) or (has("hole") and at.distance_to(Vector2(W, H) / 2.0) < 110.0):
				continue
			snacks.append(at)
			break
	for at in snacks.duplicate():
		for p in tanks:
			if p.alive and p.air <= 0.0 and p.pos.distance_to(at) < p.s.r + 18.0:
				snacks.erase(at)
				p.hp = minf(p.s.hp, p.hp + 35.0)
				p.tally.snacks += 1
				_event(Ev.SNACK, at, p.c)
				break


func _tick_potato(dt: float) -> void:
	potato_t -= dt
	potato_wait -= dt
	if potato and (not potato.alive or not tanks.has(potato)):  # the holder is gone: someone else gets a fresh one
		potato = null
		potato_t = 1.5
	if potato_t > 0.0:
		return
	if potato:
		var p := potato
		potato = null
		potato_t = 1.5
		p.tally.potions += 1
		_explode(p.pos, 120.0, 30.0, potato_by)
		_hurt(p, 30.0, potato_by)
		return
	var alive := tanks.filter(func(p): return p.alive)
	if alive:
		potato = alive.pick_random()
		potato_by = null
		potato_t = FUSE
		potato_wait = 0.5
		_event(Ev.POTATO, potato.pos, potato.c)


func _pass_potato(to: Tank, from: Tank) -> void:
	if potato_wait > 0.0 or not to.alive or not potato:
		return
	potato = to
	potato_by = from
	potato_wait = 0.7
	potato_t = maxf(potato_t, 1.2)  # always a moment to do something about it
	_event(Ev.POTATO, to.pos, to.c)


# --- bots: good enough to practise against, not to be proud of ---

func _think(p: Tank, dt: float, walls: Array, armed: bool) -> void:
	var foe: Tank = null
	var fd := INF
	for q in tanks:
		if q != p and q.alive and not mates(p, q) and q.pos.distance_to(p.pos) < fd:
			fd = q.pos.distance_to(p.pos)
			foe = q
	var target_at := foe.pos if foe else Vector2.ZERO
	var target_vel := foe.vel if foe else Vector2.ZERO
	for d in twins:  # fooled by cardboard
		if d.o != p and not mates(p, d.o) and d.pos.distance_to(p.pos) < fd:
			fd = d.pos.distance_to(p.pos)
			target_at = d.pos
			target_vel = Vector2.ZERO
	p.wobble = p.wobble * (1.0 - dt) + randf_range(-1.6, 1.6) * dt
	var see := foe != null
	var safe := true  # no teammate in the way
	p.fire = false
	if foe:
		for i in range(1, 16):
			var at := p.pos.lerp(target_at, i / 16.0)
			if walls.any(func(w): return w.touches(at, 6.0)):
				see = false
				break
			if tanks.any(func(q): return q.alive and mates(p, q) and q.pos.distance_to(at) < q.s.r + 12.0):
				safe = false
		var lead: Vector2 = target_at + target_vel * (fd / p.s.bs * 0.7)
		var want := p.pos.angle_to_point(lead) + p.wobble
		p.want_aim = rotate_toward(p.want_aim, want, 6.0 * dt)
		p.fire = armed and safe and (see or p.s.ghost) and absf(angle_difference(p.want_aim, want)) < 0.25 and sin(t * 2.0 + p.c * 2.0) > -0.6
		if p.s.charge and _wound(p) < 0.8 and fd > 160.0:
			p.fire = false
	p.move_t -= dt
	if p.move_t < 0.0:
		p.move_t = randf_range(0.25, 0.55)
		var best := -INF
		var edge := lava + 45.0
		for i in 9:
			var dir := Vector2.from_angle(i * PI / 4.0) if i < 8 else Vector2.ZERO
			var at := p.pos + dir * 75.0
			var v := randf() * 45.0
			if not Rect2(edge, edge, W - 2.0 * edge, maxf(0.0, H - 2.0 * edge)).has_point(at):
				v -= 150.0
			for w in walls:
				if w.touches(at, p.s.r + 4.0):
					v -= 140.0
			v -= _pitfall(p, dir)
			if foe:
				v -= absf(foe.pos.distance_to(at) - (0.0 if potato == p or p.s.scorpion else (300.0 if see else 120.0))) * 0.35
			for b in bolts:
				if b.o != p:
					v -= maxf(0.0, 70.0 - at.distance_to(b.pos + b.vel * 0.15))
			for m in meteors:
				if m.pos.distance_to(at) < 85.0:
					v -= 120.0
			for m in mines:
				if m.pos.distance_to(at) < 60.0:
					v -= 90.0
			for q in puddles:
				if q.o != p and q.pos.distance_to(at) < 40.0:
					v -= 40.0
			for snack in snacks:
				if p.hp < p.s.hp - 15.0:
					v += maxf(0.0, 400.0 - snack.distance_to(at)) * 0.5
			if v > best:
				best = v
				p.move = -dir if p.s.flip else dir
	if not armed:
		return
	if p.itch > 0.0 and p.hop_cd <= 0.0 and p.move != Vector2.ZERO and randf() < 0.02 and _lands(p):
		p.hops += 1
	if p.ward_cd <= 0.0 and randf() < 0.05:
		for b in bolts:
			if b.o != p and b.pos.distance_to(p.pos) < 95.0 and (p.pos - b.pos).dot(b.vel) > 0.0:
				p.wards += 1
				break
	if p.hop_cd <= 0.0 and p.move != Vector2.ZERO and randf() < (0.012 if see else 0.03) and _lands(p):
		p.hops += 1


## For bots: how bad it is to drive this way because of a gap.
func _pitfall(p: Tank, dir: Vector2) -> float:
	if not Maps.gaps(map):
		return 0.0
	for far in [30.0, 75.0]:
		if Maps.over_gap(map, p.pos + dir * far + p.vel * 0.08, 10.0):
			return 400.0 - far
	return 0.0


## For bots: would a hop come down on the floor?
func _lands(p: Tank) -> bool:
	var way := p.move * (-1.0 if p.s.flip else 1.0)
	return not Maps.over_gap(map, _keep_in(p.pos + way.normalized() * float(p.s.hop_v) * HOP_TIME, p.s.r, false), 14.0)


# --- what every computer needs to draw the game ---

## Fast-changing state, sent about 30 times a second.
func snapshot() -> Dictionary:
	var list := []
	for p in tanks:
		list.append({
			"c": p.c, "alive": p.alive, "x": p.pos.x, "y": p.pos.y, "vx": p.vel.x, "vy": p.vel.y, "h": p.h, "q": p.aim, "hp": ceilf(p.hp), "max": p.s.hp,
			"ward": p.ward > 0.0, "slow": p.slow > 0.0, "ice": p.ice > 0.0, "potato": p == potato, "itch": p.itch > 0.0, "ready": p.ready,
			"charged": p.alive and _wound(p) >= 1.0, "air": maxf(0.0, p.air / HOP_TIME),
			"ward_cd": clampf(p.ward_cd / p.s.ward_cd, 0.0, 1.0), "hop_cd": clampf(p.hop_cd / p.s.hop_cd, 0.0, 1.0), "ack": p.ack, "age": p.ack_t,
		})
	var b := PackedInt32Array()
	for o in bolts:
		b.append_array([o.id, roundi(o.pos.x), roundi(o.pos.y), 4 if o.heal else o.o.c, mini(63, roundi(o.r))])
	var m := PackedInt32Array()
	for o in mines:
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c])
	for at in snacks:
		m.append_array([roundi(at.x), roundi(at.y), Thing.SANDWICH * 8])
	for o in twins:
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c + Thing.TWIN * 8])
	for i in range(puddles.size() - 1, -1, -1):  # newest first: if there are too many, the oldest go missing
		var o := puddles[i]
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c + (Thing.FIRE if o.o.s.burn else Thing.GLUE) * 8])
	m = m.slice(0, MAX_THINGS * 3)
	var rocks := PackedInt32Array()
	for o in meteors:
		rocks.append_array([roundi(o.pos.x), roundi(o.pos.y), roundi(o.t / 1.2 * 100.0)])
	return {
		"t": roundi(t * 1000.0), "ph": ph, "tm": tm, "round": round_no, "map": map, "broken": broken, "lava": lava, "winner": winner,
		"swap": swap_t if has("swap") else 0.0, "fuse": maxf(0.0, potato_t) if potato else 0.0, "tanks": list, "bolts": b, "mines": m, "meteors": rocks,
		"events": events.map(func(e): return e.slice(0, 7)),
	}


## Slow-changing state: names, scores, cards ("step" is only for the host, and is not sent). Sent when it changes, and repeated in case it gets lost.
func roster() -> Dictionary:
	return {
		"mode": mode, "boss": boss, "target": target + extra, "step": target, "rules": rules.duplicate(), "awards": awards.duplicate(true),
		"players": tanks.map(func(p): return {"c": p.c, "name": p.name, "bot": p.bot, "away": p.away, "wins": p.wins, "half": p.half, "cards": p.cards.duplicate(), "offer": p.offer.duplicate(), "pick": p.pick}),
	}
