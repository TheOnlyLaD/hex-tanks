class_name UiTryOut
extends Control
## A short scene of what a card does, drawn from above: your own tank with that card, against another one. It is the real game underneath,
## so a new card shows itself without anybody drawing it. It plays over the picture of a card you point at.

const LASTS := 6.0          ## Seconds until it starts again.
const HIGH := 156.0         ## It is never lower than this, and pushes up over the top of the card if its picture is.
const WIDE := 470.0         ## How much of the arena fits from left to right.
const APART := 130.0        ## Of the two tanks, from the middle.
const DT := 1.0 / 60.0
const MAP := 0              ## The scenes with walls need this one.

## What your tank does besides casting, by the id of the card. The rest is told by its text, see _acts().
##   drive: into the other one   roam: around   still   ward   hop   dodge: the other one casts at you   weak: hardly any health
##   wall: there is one between you   lane: walls above and below   slow: waits before every cast   smart: a bot drives
const ACTS := {
	"ram": "drive", "bump": "drive", "wheels": "roam", "mines": "roam", "glue": "roam", "tiny": "roam dodge", "shrub": "dodge", "quill": "dodge",
	"spare": "dodge weak", "panic": "dodge weak", "chair": "still", "charge": "slow", "ghost": "wall", "bouncy": "lane", "plate": "dodge back",
	"magnet": "dodge", "pan": "dodge", "bubble": "dodge", "jumpy": "dodge", "hungry": "dodge", "misery": "dodge", "body": "dodge",
	"hat": "dodge ward", "mirror": "dodge ward", "blink": "ward wall", "sugar": "roam", "lap": "roam", "five": "roam", "mend": "roam",
	# rules
	"rubber": "lane", "meteor": "roam", "hole": "roam", "brakes": "roam", "ice": "roam", "opposite": "roam", "bumper": "drive", "moon": "hop", "quake": "roam",
	"fog": "roam", "blood": "dodge", "wrap": "roam",
}

## Rules that a few seconds between two tanks say nothing about.
const WORDS_DO := ["santa", "grab", "sore", "fog", "wrap", "lava", "picnic", "opposite", "burst", "potato", "star", "snack", "glass"]

var card := -1
var cards := []             # those the tank has already
var custom := {}
var colour := 0
var sim: Sim
var _acts := []
var _me: Sim.Tank
var _foe: Sim.Tank
var _time := 0.0
var _left := 0.0            # until the next step
var _home := Vector2.ZERO   # the middle of it all
var _look_at := Vector2.ZERO
var _wide := WIDE
var _said := []             # numbers that float up: where, what, colour, age
var _seen := 0              # the last event that was looked at
var _rings := []            # where, how wide, colour, age
var _hp := {}


func _init(what: int, has := [], settings := {}, who := 0) -> void:
	card = what
	cards = has.duplicate()
	custom = settings
	colour = who
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	begin()


func begin() -> void:
	var c: Dictionary = Cards.LIST[card]
	_acts = acts(card)
	if Cards.class_of(cards + [card]) and c.kind != "rule":
		_acts.append_array(["smart", "dodge"])
	sim = Sim.new(99)
	if custom:
		sim.set_custom(custom)
	sim.custom.twists = 0
	sim.custom.stay = []
	sim.custom.rules = 0
	var team: bool = c.get("team", false)
	if team:
		sim.mode = 1
	for i in 4 if team else 2:
		sim.add("try%d" % i, "Try %d" % i)
	sim.start_match()
	for p in sim.tanks:
		p.starter = -1
	_me = sim.tanks[0]
	_foe = sim.tanks.filter(func(p): return p != _me and not sim.mates(p, _me))[0]
	for p in sim.tanks:
		p.cards = []
	sim.rules = [card] if c.kind == "rule" else []  # none of those that hold now, they would only get in the way
	if c.kind != "rule":
		_me.cards = cards + [card]
	sim.start_round()
	sim.map = MAP
	sim.goal = {}
	sim.broken = 0 if "wall" in _acts or "lane" in _acts else 0xffff
	sim.ph = Sim.Ph.FIGHT
	sim.swap_t = 2.0  # what a rule does comes soon
	sim.quake_t = 1.6
	sim.meteor_t = 0.2
	sim.snack_t = 0.6
	sim.star_t = 0.4
	sim.potato_wait = 0.4
	_home = Vector2(385, 360) if "wall" in _acts else Vector2(640, 360)
	_look_at = _home
	_wide = WIDE
	_me.pos = _home + Vector2(-APART, 0)
	_foe.pos = _home + Vector2(APART, 0)
	for p in sim.tanks:
		if p != _me and p != _foe:
			p.pos = _home + (Vector2(-110, 80) if sim.mates(p, _me) else Vector2(135, 80))
		p.safe = p.pos
		p.trail_at = p.pos
		p.h = 0.0 if p.pos.x < _home.x else PI
		p.aim = p.h
		p.want_aim = p.h
		p.hop_cd = 0.0
		p.cd = 0.3
		_hp[p.c] = p.hp
	if "weak" in _acts:
		_me.hp = minf(_me.hp, 22.0)
	if "smart" in _acts:
		_me.bot = true
		_me.skill = 2
	_time = 0.0
	_left = 0.0
	_seen = 0
	_said = []
	_rings = []


static func shows(what: int) -> bool:
	return what >= 0 and not Cards.LIST[what].id in WORDS_DO


## What there is to do for a card to show itself.
static func acts(what: int) -> Array:
	var c: Dictionary = Cards.LIST[what]
	var text: String = c.text.to_lower()
	var out: Array = Array(ACTS.get(c.id, "").split(" ", false))
	if c.kind == "rule":
		return out + ["dodge"]
	if text.contains("ward"):
		out.append_array(["ward", "dodge"])
	if text.contains("hop") and not text.contains("hop shakes") or text.contains("landing"):
		out.append("hop")
	return out


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_left = minf(_left + dt, 0.1)  # a slow computer shows it slower rather than falling behind
	while _left >= DT:
		_left -= DT
		step()
	for list: Array in [_said, _rings]:
		for e in list:
			e[3] += dt
	_said = _said.filter(func(e): return e[3] < 0.9)
	_rings = _rings.filter(func(e): return e[3] < 0.35)
	queue_redraw()


func step() -> void:
	_time += DT
	if _time > LASTS or sim.ph != Sim.Ph.FIGHT:
		begin()
	if not _me.bot:
		_play(_me, _foe)
	for p in sim.tanks:
		if p != _me:
			_spar(p)
	sim.step(DT)
	if _me.alive and _foe.alive:  # keeps both in the picture
		var gap := (_me.pos - _foe.pos).abs()
		var want := clampf(maxf(gap.x + 190.0, (gap.y + 130.0) * size.x / size.y), WIDE, 900.0)
		_wide = lerpf(_wide, want, 0.08)
		_look_at = _look_at.lerp((_me.pos + _foe.pos) / 2.0 if want > WIDE or _me.bot else _home, 0.08)
	for e in sim.events:
		if e[0] > _seen:
			_seen = e[0]
			_notice(e)
	for p in sim.tanks:
		var by: float = p.hp - _hp.get(p.c, p.hp)
		if absf(by) >= 1.0 and p.alive:
			var at := p.pos + Vector2(0, -30)
			for e in _said:  # above the one before
				if e[3] < 0.35 and absf(e[0].x - at.x) < 40.0:
					at.y = minf(at.y, e[0].y - 34.0)
			_said.append([at, ("+%d" if by > 0.0 else "%d") % roundi(by), UiLook.GOOD if by > 0.0 else UiLook.BAD, 0.0])
			_hp[p.c] = p.hp
		if p.hp < p.s.hp * 0.4 and not "weak" in _acts and p.alive and p.haunt <= 0.0:  # the scene goes on
			p.hp = p.s.hp
			_hp[p.c] = p.hp


func _notice(e: Array) -> void:
	var at := Vector2(e[2], e[3])
	if e[1] == Sim.Ev.BOOM:
		_rings.append([at, maxf(30.0, e[4]), UiLook.HOT, 0.0])
	elif e[1] in [Sim.Ev.WARD, Sim.Ev.REFLECT, Sim.Ev.CATCH, Sim.Ev.CLANG, Sim.Ev.SHOCK]:
		_rings.append([at, 46.0, UiLook.PAPER, 0.0])


## Your tank shows off the card.
func _play(p: Sim.Tank, foe: Sim.Tank) -> void:
	p.want_aim = p.pos.angle_to_point(foe.pos)
	if "lane" in _acts:
		p.want_aim = -0.95
	var rest := 2.3 if "slow" in _acts else 0.0
	p.fire = _time > 0.4 and p.idle >= rest
	p.move = Vector2.ZERO
	if "drive" in _acts:
		p.move = (foe.pos - p.pos).normalized() if fmod(_time, 2.0) < 1.3 else (_home + Vector2(-190, 0) - p.pos).limit_length(1.0)
	elif "roam" in _acts:
		p.move = (_home + Vector2.from_angle(_time * 2.4 + PI) * Vector2(170, 90) - p.pos).limit_length(60.0) / 60.0
	elif "ward" in _acts or "hop" in _acts or "still" in _acts or "lane" in _acts or "back" in _acts:
		pass
	else:
		p.move = Vector2(0, cos(_time * 2.2) * 0.35)
	if "back" in _acts:
		p.h = PI
		p.want_aim = PI
	if "hop" in _acts and p.hop_cd <= 0.0 and _time > 0.5:
		p.move = Vector2.from_angle(_time * 1.9)
		p.hops = p.used_hops + 1
	if "ward" in _acts and p.ward_cd <= 0.0:
		var near := sim.bolts.any(func(b): return b.o != p and b.pos.distance_to(p.pos) < 95.0 and b.vel.dot(p.pos - b.pos) > 0.0)
		if near:
			p.move = Vector2.RIGHT
			p.wards = p.used_wards + 1


## The others stand there, drive up and down a little, and cast if the card is about that.
func _spar(p: Sim.Tank) -> void:
	var from := _home + Vector2(APART, 0)
	p.want_aim = p.pos.angle_to_point(_me.pos)
	if sim.mates(p, _me):
		p.want_aim = p.pos.angle_to_point(_foe.pos)
	elif p == _foe:
		p.move = ((from + Vector2(0, sin(_time * 1.6) * 40.0) - p.pos) / 30.0).limit_length(0.6)
		if "dodge" in _acts and fmod(_time, 1.3) < DT * 1.5 and _time > 0.5:
			p.shots = p.used_shots + 1


# The picture.

func _draw() -> void:
	var k := size.x / _wide
	var mid := size / 2.0
	draw_set_transform(mid - _look_at * k, 0.0, Vector2.ONE * k)
	var floor := UiLook.PANEL_LOW
	var all := Rect2(_look_at - size / k / 2.0, size / k)
	draw_rect(all, floor)
	for x in range(int(all.position.x / 80.0), int(all.end.x / 80.0) + 1):
		for y in range(int(all.position.y / 80.0), int(all.end.y / 80.0) + 1):
			if (x + y) % 2:
				draw_rect(Rect2(x * 80, y * 80, 80, 80).intersection(all), floor.lightened(0.06))
	if sim == null:
		return
	if sim.rink.bits:
		for x in range(int(all.position.x / Rink.CELL), int(all.end.x / Rink.CELL) + 1):
			for y in range(int(all.position.y / Rink.CELL), int(all.end.y / Rink.CELL) + 1):
				if sim.rink.has(Vector2(x + 0.5, y + 0.5) * Rink.CELL):
					draw_rect(Rect2(x * Rink.CELL, y * Rink.CELL, Rink.CELL, Rink.CELL), Color("bfe8f5"))
	for w in Maps.solids(sim.map, sim.broken, sim.t):
		draw_rect(w.rect.grow(3), UiLook.INK)
		draw_rect(w.rect, UiLook.PAPER_LOW)
	_things()
	for p in sim.tanks:  # ropes and wires
		for q in sim.tanks:
			if p.c < q.c and p.alive and q.alive and (sim.has("rope") or sim.mates(p, q) and p.s.cables + q.s.cables > 0.0 and p.pos.distance_to(q.pos) < SimTeam.WIRE):
				draw_line(p.pos, q.pos, UiLook.INK, 9.0, true)
				draw_line(p.pos, q.pos, UiLook.HOT, 4.0, true)
	for d in sim.tanks.filter(func(p): return p.alive).map(func(p): return p.doubles.map(func(d): return [d, p])):
		for pair in d:
			_tank(pair[0], pair[1], 0.75)
	for p in sim.tanks:
		if p.alive:
			_tank(p, p, 0.45 if p.haunt > 0.0 or sim.hidden(p) else 1.0)
	for b in sim.bolts:
		_blob(b.pos, b.r, Color("f4f0ff") if b.kind == Sim.Kind.SOUL else Shapes.STONE if b.kind in [Sim.Kind.BOULDER, Sim.Kind.BALL] else UiLook.GOOD if b.heal else UiLook.player(b.o.c))
	for o in sim.shields:
		_blob(o.pos, 17.0, UiLook.player(o.o.c))
	for r in _rings:
		draw_arc(r[0], r[1] * (0.4 + r[3] / 0.35 * 0.6), 0, TAU, 32, Color(r[2], 1.0 - r[3] / 0.35), 9.0, true)
	for m in sim.meteors:
		draw_arc(m.pos, 64.0, 0, TAU, 32, UiLook.BAD, 5.0, true)
		draw_circle(m.pos, 64.0 * (1.0 - m.t / 1.2), Color(UiLook.BAD, 0.5), true, -1, true)
	for s in _said:
		var at: Vector2 = s[0] - Vector2(0, s[3] * 46.0)
		var big := 40
		var wide := UiLook.HEAVY.get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		at.x -= wide / 2.0
		draw_string_outline(UiLook.HEAVY, at, s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, big, 14, UiLook.PAPER)
		draw_string(UiLook.HEAVY, at, s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, big, s[2])


func _things() -> void:
	for o in sim.puddles:
		draw_circle(o.pos, 24.0, Color(UiLook.HOT if o.o.s.burn else UiLook.PAPER, 0.45), true, -1, true)
	if sim.has("hole"):
		_blob(Vector2(Sim.W, Sim.H) / 2.0, Sim.HOLE_R, Color.BLACK)
	for o in sim.mines:
		_blob(o.pos, 10.0, UiLook.BAD)
	for o in sim.twins:
		_hull(o.pos, 0.0, 0.0, 20.0, Color(UiLook.player(o.o.c), 0.7))
	for o in sim.gnomes:
		_blob(o.pos, 13.0, UiLook.BAD)
		_blob(o.pos, 6.0, UiLook.PAPER)
	for o in sim.bowls:
		_blob(o.pos, 14.0, UiLook.player(o.o.c))
		_blob(o.pos, 9.0, UiLook.HOT)
	for o in sim.flowers:
		if o.up:
			for i in 5:
				_blob(o.pos + Vector2.from_angle(i * TAU / 5.0) * 10.0, 7.0, UiLook.PAPER)
			_blob(o.pos, 7.0, UiLook.HOT)
	for at in sim.snacks + sim.stars:
		_blob(at, 13.0, UiLook.HOT)
	if sim.picnic != Vector2.INF:
		draw_rect(Rect2(sim.picnic - Vector2.ONE * 50.0, Vector2.ONE * 100.0), Color(UiLook.BAD, 0.6))


func _tank(p: Sim.Tank, own: Sim.Tank, there: float) -> void:
	var tone := Color(UiLook.player(own.c), there)
	var lift := sin(clampf(p.air / own.s.get("hop_t", Sim.HOP_TIME), 0.0, 1.0) * PI)
	if lift > 0.0:
		draw_circle(p.pos + Vector2(0, 14), own.s.r, Color(0, 0, 0, 0.35), true, -1, true)
	_hull(p.pos - Vector2(0, lift * 26.0), p.h, p.aim, own.s.r * (1.0 + lift * 0.25), tone)
	if p != own:
		return
	if p.ward > 0.0 or p.guard:
		draw_arc(p.pos, p.s.r + 15.0, 0, TAU, 32, UiLook.PAPER, 6.0, true)
	if p.s.magnet:
		draw_arc(p.pos, Sim.CRAWL_OUT + Sim.CRAWL_MORE * (p.s.magnet - 1.0), 0, TAU, 48, Color(UiLook.PAPER, 0.35), 4.0, true)
	if p.bubble:
		draw_arc(p.pos, p.s.r + 10.0, 0, TAU, 32, Color("9fdcff"), 4.0, true)
	if p.s.pan:
		for at in Sim.pans(p.pos, p.s.r, p.c, p.s.pan, sim.t):
			_blob(at, Sim.PAN * 0.8, Shapes.STONE)
	if p.slow > 0.0 or p.ice > 0.0:
		draw_arc(p.pos, p.s.r + 6.0, 0, TAU, 32, Color("bfe8f5"), 7.0, true)
	if p.puff:
		draw_arc(p.pos, p.s.r + 4.0, 0, TAU, 32, tone.lightened(0.4), 5.0, true)
	if p.muddle > 0.0 or p.fumble > 0.0 or p.itch > 0.0:  # something is wrong with it
		for i in 3:
			_blob(p.pos + Vector2.from_angle(_time * 6.0 + i * TAU / 3.0) * (p.s.r + 13.0), 5.0, UiLook.HOT)


## A tank from above: tracks, hull, wand, and the pointed hat of its wizard.
func _hull(at: Vector2, h: float, aim: float, r: float, tone: Color) -> void:
	var dark := Color(UiLook.INK, tone.a)
	var ahead := Vector2.from_angle(h) * r
	var across := ahead.orthogonal()
	for s: float in [-1.0, 1.0]:
		draw_line(at - ahead * 1.05 + across * s * 0.78, at + ahead * 1.05 + across * s * 0.78, dark, r * 0.55, true)
	draw_line(at - ahead * 1.0, at + ahead * 1.0, dark, r * 1.5, true)
	draw_line(at - ahead * 0.86, at + ahead * 0.86, tone, r * 1.18, true)
	var tip := at + Vector2.from_angle(aim) * r * 1.75
	draw_line(at, tip, dark, r * 0.5, true)
	draw_line(at, tip - Vector2.from_angle(aim) * r * 0.12, Color(UiLook.PAPER, tone.a), r * 0.24, true)
	draw_circle(at, r * 0.56, dark, true, -1, true)
	draw_circle(at, r * 0.42, tone.lightened(0.35), true, -1, true)


func _blob(at: Vector2, r: float, tone: Color) -> void:
	draw_circle(at, r + 3.5, UiLook.INK, true, -1, true)
	draw_circle(at, r, tone, true, -1, true)
