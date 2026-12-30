class_name Overlay
extends Control
## Names, health bars, cooldowns, floating notes and speech bubbles, drawn flat on top of the 3D view.

const TOP := 92.0      ## floating notes stay below the scores,
const CLEAR := 7.0     ## metres around news that small notes stay out of
const FEW := 3
const STAMP := 1.3       ## seconds the word stays that says how a round ended
const LAST_STAMP := 1.05  ## it is gone when the replay begins
const MARKED := 3.5    ## seconds a marked spot stays
const FONT := preload("res://fonts/LilitaOne.woff2")

static var INK: Color
static var flashes := 1.0    ## 0 to 1, set by Options


static func _static_init() -> void:
	restyle()


static func restyle() -> void:
	INK = Style.pick({"cardboard": Color("4a2c17"), "cartoon": Color("12303a"), "night": Color("120d2a"), "sweet": Color("3b1a14"), "ink": Color("2e1810")})


var camera: Camera3D
var bars: Array[Dictionary] = []   # filled in every frame by main.gd
var saves: Array[Dictionary] = []  # the same: rescues, as {at, k (0 to 1), team}
var mice: Array[Dictionary] = []   # the same: mice on their way back, as {at, n: cheeses so far}
var notes: Array[Dictionary] = []  # floating text
var heed := true                   # whether the next note matters to this player, see note()
var corner := ""                   # small text in the bottom right corner
var crate := {}                    # at, text, colour: words over a spot in the arena
var order := ""                    # what to do right now, under the boss's health
var low_top := 0.0                 # and below this, the strip that says what to do
var tips: Array[Dictionary] = []   # a word over the arrow at what this round is about: at, text
var hint := ""                     # one line near the bottom of the screen
var aim := PackedVector3Array()    # dots along the way of my next shot, see Crosshair
var aim_turn := 0                  # how many of them come before it bounces
var cross := {}                    # crosshair of a fizzled player: at, ready (0 to 1), slot
var bubbles := {}                  # colour slot -> {text, t}
var points: Array[Dictionary] = []  # what a mode is about, before its first rounds: like marks, with a colour
var marks: Array[Dictionary] = []  # spots that a teammate or I marked: {c, words, tank, at, t}
var _lag := {}                     # colour slot -> {hp, shown, wait}: the health just lost stays on the bar for a moment
var _stamp := {}                   # one big word: at, text, colour, t
var _sting := 0.0                  # the screen's edges glow when I am hurt


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


## A few words over a spot. With `heed` off they are about someone else and nothing much: they go sooner, only FEW are up at once,
## and none covers the news of a knockout.
func note(at: Vector3, text: String, colour := Color.WHITE) -> void:
	if heed:
		notes = notes.filter(func(n): return n.loud or n.at.distance_to(at) > CLEAR)
	elif notes.any(func(n): return n.loud and n.at.distance_to(at) < CLEAR) or notes.filter(func(n): return not n.loud).size() >= FEW:
		return
	notes.append({"at": at, "text": text, "colour": colour, "t": 0.0, "loud": heed, "life": 1.7 if heed else 1.1})


## One big word over a spot, for how a round ended. The `last` one of a match is bigger and stays longer.
func stamp(at: Vector3, text: String, colour: Color, last := false) -> void:
	_stamp = {"at": at, "text": text, "colour": colour, "t": 0.0, "size": 84 if last else 58, "life": LAST_STAMP if last else STAMP}


func say(slot: int, text: String) -> void:
	bubbles[slot] = {"text": text, "t": 0.0}


## How long words stay.
static func said_for(text: String) -> float:
	return 1.3 + text.split(" ").size() * 0.25


## A spot for my team, from the player of colour `c`. With `tank` it stays with that tank for as long as that can be seen.
func mark(c: int, words: String, at: Vector3, tank := -1) -> void:
	marks = marks.filter(func(m): return m.c != c)  # one each
	marks.append({"c": c, "words": words, "tank": tank, "at": at, "t": 0.0})


## I was hurt. `hard` goes from 0 to 1.
func sting(hard: float) -> void:
	_sting = maxf(_sting, hard)


func _follow_health(dt: float) -> void:
	var now := {}
	for b in bars:
		if now.has(b.c):
			continue  # a double, which shows the same
		var l: Dictionary = _lag.get(b.c, {"hp": b.hp, "shown": b.hp, "wait": 0.0})
		if b.ghost or l.get("ghost", false):  # time that runs out is nothing lost, and neither is what a ghost had left
			l = {"hp": b.hp, "shown": b.hp, "wait": 0.0}
		l.ghost = b.ghost
		if b.hp < l.hp - 2.0:
			l.wait = 0.28
		l.hp = b.hp
		l.wait = maxf(0.0, l.wait - dt)
		if l.wait <= 0.0:
			l.shown = move_toward(l.shown, b.hp, b.max * 1.8 * dt)
		l.shown = maxf(l.shown, b.hp)
		now[b.c] = l
	_lag = now


func _process(dt: float) -> void:
	_follow_health(dt)
	_sting = move_toward(_sting, 0.0, dt * 2.8)
	if _stamp:
		_stamp.t += dt
		if _stamp.t > _stamp.life:
			_stamp = {}
	for n in notes:
		n.t += dt
	notes = notes.filter(func(n): return n.t < n.life).slice(-8)
	for k in bubbles.keys():
		bubbles[k].t += dt
		if bubbles[k].t > said_for(bubbles[k].text):
			bubbles.erase(k)
	for m in marks:
		m.t += dt
		for b in bars:
			if b.c == m.tank:
				m.at = b.at
				break
	marks = marks.filter(func(m): return m.t < MARKED)
	queue_redraw()


func _text(at: Vector2, text: String, size: int, colour: Color) -> void:
	size = UiLook.px(size)
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	at.x = clampf(at.x - w / 2.0, 8.0, maxf(8.0, get_viewport_rect().size.x - w - 8.0))
	draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(6, size / 3), Color(INK, colour.a))
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


## Soft coral edges, clear in the middle where the fight is.
func _draw_sting() -> void:
	var s := get_viewport_rect().size
	var deep := s.y * 0.09
	var a := Color(1.0, 0.33, 0.3, 0.36 * _sting * flashes)
	var none := Color(a, 0.0)
	var inner := Rect2(Vector2.ZERO, s).grow(-deep)
	var o := [Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]
	var n := [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for i in 4:
		var j := (i + 1) % 4
		draw_polygon([o[i], o[j], n[j], n[i]], [a, a, none, none])


## A pin over the spot, or at the edge of the screen on the side where it is.
func _draw_mark(m: Dictionary) -> void:
	var s := get_viewport_rect().size
	var to := camera.unproject_position(m.at)
	if camera.is_position_behind(m.at):
		to = s - to
	var tip := to.clamp(Vector2(60, 128), s - Vector2(60, 70))
	var out := tip.distance_to(to) > 4.0
	var way := (to - tip).normalized() if out else Vector2.DOWN
	var a := clampf((MARKED - m.t) * 3.0, 0.0, 1.0)
	if not out:
		tip.y -= 10.0 + (62.0 if m.tank >= 0 else 0.0) + absf(sin(m.t * 5.0)) * 10.0  # clear of the tank it is about
	var mid := tip - way * 30.0
	var side := way.orthogonal() * 13.0
	draw_colored_polygon([tip + way * 5.0, mid + side * 1.35, mid - side * 1.35], Color(INK, a))
	var paint: Color = m.colour if m.has("colour") else Style.team(m.c)
	draw_circle(mid, 19.0, Color(INK, a))
	draw_colored_polygon([tip, mid + side, mid - side], Color(paint, a))
	draw_circle(mid, 15.0, Color(paint, a))
	draw_circle(mid, 6.0, Color(1, 1, 1, a))
	_text(mid + Vector2(0, -26.0 if way.y > -0.5 else 40.0), m.words, 20, Color(1, 1, 1, a))


## A ring that fills up until the next throw, with a dot where it will land.
func _draw_cross() -> void:
	var at := camera.unproject_position(cross.at)
	var full: bool = cross.ready >= 1.0
	var r := 17.0 if full else 14.0
	var c := Style.team(cross.slot).lightened(0.25)
	draw_arc(at, r, 0.0, TAU, 32, Color(INK, 0.85), 8.0, true)
	draw_arc(at, r, -PI / 2, -PI / 2 + TAU * cross.ready, 32, c if full else Color.WHITE, 4.0, true)
	for i in 4:
		var way := Vector2.from_angle(i * PI / 2)
		draw_line(at + way * (r + 3.0), at + way * (r + 11.0), INK, 7.0)
		draw_line(at + way * (r + 4.0), at + way * (r + 10.0), c, 3.0)
	draw_circle(at, 4.5, INK)
	draw_circle(at, 2.5, Color.WHITE)


func _draw() -> void:
	if not camera:
		return
	if _sting > 0.0:
		_draw_sting()
	for i in aim.size():
		var dot := camera.unproject_position(aim[i])
		var there := clampf(1.0 - i * 0.03, 0.5, 1.0) if i < aim_turn else 0.42
		var r := maxf(3.0, 4.6 - i * 0.12) if i < aim_turn else 2.8
		draw_circle(dot, r + 1.8, Color(INK, 0.7 * there), true, -1, true)
		draw_circle(dot, r, Color(1, 1, 1, 0.95 * there), true, -1, true)
	if cross:
		_draw_cross()
	for b in bars:
		var at := camera.unproject_position(b.at)
		var lag: Dictionary = _lag.get(b.c, {"shown": b.hp, "wait": 0.0})
		at.y += sin(lag.wait * 75.0) * lag.wait * 14.0  # rattles
		var w := 130.0 if b.wide else 58.0  # the boss
		var box := Rect2(at.x - w / 2.0, at.y, w, 9.0)
		draw_rect(box.grow(3.0), INK)
		draw_rect(box, Color(INK.lightened(0.15)))
		var full: float = clampf(b.hp / b.max, 0.0, 1.0)
		draw_rect(Rect2(box.position, Vector2(w * clampf(lag.shown / b.max, 0.0, 1.0), 9.0)), Color("ff9a3c"))
		draw_rect(Rect2(box.position, Vector2(w * full, 9.0)), (Color.WHITE if b.team < 0 else Style.side(b.team).lightened(0.25)) if full > 0.35 else Color("ff5470"))
		if b.ghost:  # not health but time, so it doesn't look like either
			draw_rect(Rect2(box.position, Vector2(w * full, 9.0)), Color("6fd6ea"))
		if b.mine:  # your own ward and hop, as two thin lines filling up
			for i in 2:
				var cd: float = b.ward_cd if i == 0 else minf(1.0, b.hop_cd)
				var line := Rect2(box.position + Vector2(i * (w / 2.0 + 1.0), 14.0), Vector2(w / 2.0 - 1.0, 5.0))
				draw_rect(line.grow(1.5), INK)
				draw_rect(Rect2(line.position, Vector2(line.size.x * (1.0 - cd), 5.0)), (Color("bdf1ff") if i == 0 else Color("ffd15c")) if cd <= 0.0 else Color("7f9aa0"))
		if Style.MARKS:
			var spot := box.position + Vector2(-15.0, 4.5)
			draw_colored_polygon(UiMark.outline(b.c, spot, 13.0), INK)
			draw_colored_polygon(UiMark.outline(b.c, spot, 11.0), Color.WHITE)
			draw_colored_polygon(UiMark.outline(b.c, spot, 8.0), Style.team(b.c))
		if b.get("left", 0) > 0:  # seconds the golden hat still needs
			_text(camera.unproject_position(b.at + Vector3(0, 5.4, -1.0)), str(b.left), 34 if b.left > 5 else 42, Color("ffd23f"))
		if b.get("gems", 0) > 0 and not b.ghost:  # points on a map with a goal of its own, and how many it takes
			var row := camera.unproject_position(b.at + Vector3(0, 5.2, -1.0))
			for i: int in b.gems_of:
				var mid := row + Vector2((i - (b.gems_of - 1) / 2.0) * 17.0, 0.0)
				var got: bool = i < b.gems
				draw_colored_polygon([mid + Vector2(0, -11), mid + Vector2(10, 0), mid + Vector2(0, 11), mid + Vector2(-10, 0)], Color(INK, 1.0 if got else 0.55))
				if got:
					draw_colored_polygon([mid + Vector2(0, -7), mid + Vector2(6.5, 0), mid + Vector2(0, 7), mid + Vector2(-6.5, 0)], Color("ffd23f"))
		if b.get("wanted", false):  # on a double too, or it would give the real one away
			_text(camera.unproject_position(b.at + Vector3(0, 4.6, 0)), "Wanted", 22, Color("ffd23f"))
		if b.get("you", false):  # which one is yours, before a round starts
			var tip := camera.unproject_position(b.at + Vector3(0, 4.4, 0)) - Vector2(0, 6.0 + absf(sin(Time.get_ticks_msec() * 0.006)) * 9.0)
			draw_colored_polygon([tip + Vector2(-19, -22), tip + Vector2(19, -22), tip + Vector2(0, 5)], INK)
			draw_colored_polygon([tip + Vector2(-12, -18), tip + Vector2(12, -18), tip + Vector2(0, -2)], Color("ffd23f"))
			_text(tip - Vector2(0, 28), "You", 24, Color("ffd23f"))
		if b.name != "":
			_text(at + Vector2(0, 34), b.name, 18, Color.WHITE)
		if bubbles.has(b.c):
			var s: Dictionary = bubbles[b.c]
			var pop: float = minf(1.0, s.t * 9.0)
			var size := int(UiLook.px(20) * pop) + 2
			var top := camera.unproject_position(b.at + Vector3(0, 4.6, 0)) + Vector2(0, 8)
			if notes.any(func(n): return n.loud and n.at.distance_to(b.at) < 4.0):
				top.y -= 46.0  # over the news, not behind it
			var half := FONT.get_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0 + 16.0
			var x := clampf(top.x, half, maxf(half, get_viewport_rect().size.x - half))
			Chat.draw_bubble(self, top, s.text, size, Color.WHITE, INK, false, x - top.x)
	for m in marks:
		_draw_mark(m)
	for m in points:
		_draw_mark(m)
	for m in mice:  # a row of cheeses: how many it has, and how many it takes
		var row := camera.unproject_position(m.at)
		var near: bool = m.n >= Sim.ENOUGH - 1  # everyone should notice
		var big := 1.0 + (0.18 * absf(sin(Time.get_ticks_msec() * 0.008)) if near else 0.0)
		for i in Sim.ENOUGH:
			var mid := row + Vector2((i - (Sim.ENOUGH - 1) / 2.0) * 17.0, 0.0) * big
			var got: bool = i < m.n
			draw_colored_polygon([mid + Vector2(-9, 8) * big, mid + Vector2(9, 8) * big, mid + Vector2(9, -2) * big, mid + Vector2(-9, -8) * big], Color(INK, 1.0 if got else 0.55))
			if got:
				draw_colored_polygon([mid + Vector2(-6, 5) * big, mid + Vector2(6, 5) * big, mid + Vector2(6, 0) * big, mid + Vector2(-6, -4) * big], Color("ff7a3c") if near else Color("ffd23f"))
	for t in tips:
		if not camera.is_position_behind(t.at):
			var tip := camera.unproject_position(t.at)
			var most := get_viewport_rect().size
			if Rect2(Vector2.ZERO, most).has_point(tip):  # what is out of sight has no word
				_text(Vector2(tip.x, clampf(tip.y, maxf(TOP, low_top + 24.0), most.y - 20.0)), t.text, 24, Color("ffe36a"))
	for s in saves:
		var at := camera.unproject_position(s.at)
		draw_arc(at, 27.0, 0.0, TAU, 32, INK, 13.0, true)
		draw_arc(at, 27.0, 0.0, TAU, 32, INK.lightened(0.25), 7.0, true)
		if s.k > 0.0:
			draw_arc(at, 27.0, -PI / 2.0, -PI / 2.0 + TAU * s.k, 32, Style.side(s.team).lightened(0.3) if s.team >= 0 else Color.WHITE, 7.0, true)
	if corner != "":
		var end := get_viewport_rect().size - Vector2(FONT.get_string_size(corner, HORIZONTAL_ALIGNMENT_LEFT, -1, UiLook.px(20)).x / 2.0 + 16.0, 16.0)
		_text(end, corner, 20, Color.WHITE)
	if crate:  # how many are under a boss's crate
		_text(camera.unproject_position(crate.at), crate.text, 40, crate.colour)
	if order != "":
		_text(Vector2(get_viewport_rect().size.x / 2.0, 136.0), order, 26, Color("ffe36a"))
	if hint != "":
		var screen := get_viewport_rect().size
		_text(Vector2(screen.x / 2.0, screen.y - 70.0), hint, 26, Color.WHITE)
	if _stamp:
		_draw_stamp()
	for n in notes:
		var c: Color = n.colour
		c.a = clampf((n.life - n.t) * 3.0, 0.0, 1.0)
		var at := camera.unproject_position(n.at) - Vector2(0, 30.0 + n.t * 34.0)
		var top := maxf(TOP, low_top + 24.0)
		if _stamp and n.at.distance_to(_stamp.at) < 3.0:  # below the big word, however high that is
			top += 28.0 + _stamp.size
		_text(Vector2(at.x, maxf(at.y, top)), n.text, 26, c)


## It lands a little crooked, too big at first, in steps like everything made of paper.
func _draw_stamp() -> void:
	var beat := int(_stamp.t * 14.0)
	var big: float = [1.7, 1.25, 0.92][beat] if beat < 3 else 1.0
	var c: Color = _stamp.colour
	c.a = clampf((_stamp.life - _stamp.t) * 6.0, 0.0, 1.0)
	var screen := get_viewport_rect().size
	var size := UiLook.px(_stamp.size)
	var wide := FONT.get_string_size(_stamp.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	big *= minf(1.0, (screen.x - 40.0) / wide)
	var at := camera.unproject_position(_stamp.at) - Vector2(0, 124.0 + _stamp.t * 34.0)  # rises with the line below it
	at.x = clampf(at.x, minf(screen.x / 2.0, wide / 2.0 + 20.0), maxf(screen.x / 2.0, screen.x - wide / 2.0 - 20.0))
	at.y = clampf(at.y, maxf(TOP, low_top) + 30.0, screen.y - 160.0)
	draw_set_transform(at, -0.06, Vector2.ONE * big)
	draw_string_outline(FONT, Vector2(-wide / 2.0, size * 0.35), _stamp.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, size / 3, Color(INK, c.a))
	draw_string(FONT, Vector2(-wide / 2.0, size * 0.35), _stamp.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	draw_set_transform(Vector2.ZERO)
