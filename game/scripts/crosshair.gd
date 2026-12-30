class_name Crosshair
## What helps a player aim, on their own screen only: a crosshair instead of the mouse pointer, and dots along the way of the next shot.
## The dots only know the map and the player's own tank. Nothing about other tanks changes them, so they can't give away a hidden one.

const GAP := 26.0          ## Between two dots, in the units of the arena.
const FIRST := 48.0        ## How far from the middle of the tank they begin.
const FAR := 720.0         ## They never go further than this,
const AFTER := 150.0       ## and only this far after a bounce.
const DT := 1.0 / 60.0
const HIGH := 0.8          ## The height at which the pointer meets the arena, see CameraRig.aim_point(), so that the dots go through it.

static var _made := {}     # tank colour and size -> the picture
static var _now := []      # what the pointer looks like: [colour slot, size], or empty for the usual one


## Where a shot goes that leaves `from` at the angle `aim`: [dots, how many of them come before it bounces]. `s` are the tank's stats.
## It moves as in SimBolts._move_bolt(), without what other tanks do to it and without cards that make it turn on its own.
static func path(from: Vector2, aim: float, s: Dictionary, map: int, broken: int, now: float, wrap := false) -> Array:
	var dots: Array[Vector2] = []
	if s.orbit or s.disco:
		return [dots, 0]
	var girth: float = s.br * (0.8 if s.shotgun else 1.0)
	var all := Maps.solids(map, broken, now).filter(func(w): return not w.sheet)
	var wells := all.filter(func(w): return w.pull > 0.0)  # planets bend bolts
	var fans := Maps.patches(map).filter(func(f): return f.kind == "fan")
	var walls := [] if s.ghost else all
	var at: Vector2 = from + Vector2.from_angle(aim) * (s.r + 4.0)
	var vel := Vector2.from_angle(aim) * float(s.bs)
	var gone := from.distance_to(at)
	var left := FAR
	var next := FIRST
	var before := -1
	for i in ceili(s.life * (0.34 if s.shotgun else 1.0) / DT):
		for w: Maps.Solid in wells:
			var to: Vector2 = w.a - at
			var far := to.length()
			if far < w.reach and far > 1.0:
				vel = (vel + to / far * w.pull * (1.0 - 0.5 * far / w.reach) * DT).limit_length(maxf(vel.length(), 900.0))
		for f: Dictionary in fans:
			if f.box.has_point(at):
				vel = (vel + f.push * Maps.FAN_BOLT * DT).limit_length(maxf(vel.length(), 900.0))
		var hit := false
		for ax in 2:
			var size: float = Sim.W if ax == 0 else Sim.H
			at[ax] += vel[ax] * DT
			if at[ax] < girth or at[ax] > size - girth:
				if wrap:  # it goes on over there
					return [dots, before if before >= 0 else dots.size()]
				at[ax] = clampf(at[ax], girth, size - girth)
				vel[ax] = -vel[ax]
				hit = true
			for w: Maps.Solid in walls:
				if not w.is_round and not w.moves and w.touches(at, girth):
					at[ax] -= vel[ax] * DT
					vel[ax] = -vel[ax]
					hit = true
					break
		for w: Maps.Solid in walls:
			var out := w.push(at, girth) if w.is_round or w.moves else Vector2.ZERO
			if out != Vector2.ZERO:
				at += out
				if vel.dot(out) < 0.0:
					vel = vel.bounce(out.normalized())
					hit = true
		gone += vel.length() * DT
		if hit:
			if before >= 0 or s.bounce < 1 or s.sticky:
				break
			before = dots.size()
			left = minf(left, gone + AFTER)
		if gone > left:
			break
		if gone >= next:
			dots.append(at)
			next += GAP
	return [dots, before if before >= 0 else dots.size()]


## Turns the mouse pointer into a crosshair with a dot in the tank's colour, or back with `slot` -1. `tall` is the height of the window.
static func point(slot: int, tall := 720.0) -> void:
	var look := [] if slot < 0 else [slot, clampi(roundi(tall / 720.0 * 50.0 / 4.0) * 4, 40, 128), Style.team(slot)]
	if look == _now:
		return
	_now = look
	if look.is_empty():
		Input.set_custom_mouse_cursor(null)
		return
	if not _made.has(look):
		_made[look] = picture(look[1], look[2])
	Input.set_custom_mouse_cursor(_made[look], Input.CURSOR_ARROW, Vector2.ONE * look[1] / 2.0)


static func is_on() -> bool:
	return not _now.is_empty()


## A white ring with four ticks and a dark edge around everything, which stands out on light and dark floors alike.
static func picture(wide: int, tone: Color) -> Image:
	var img := Image.create_empty(wide, wide, false, Image.FORMAT_RGBA8)
	var k := wide / 46.0
	for y in wide:
		for x in wide:
			var p := (Vector2(x, y) + Vector2.ONE * 0.5 - Vector2.ONE * wide / 2.0) / k
			var far := p.length()
			var side := p.abs()
			if side.y > side.x:
				side = Vector2(side.y, side.x)
			var ring := absf(far - 12.5) - 1.7
			var tick := Vector2(maxf(absf(side.x - 16.5) - 3.5, 0.0), side.y).length() - 1.6
			var light := minf(ring, tick)
			var dot := far - 3.0
			var dark := clampf((2.2 - minf(light, dot)) * k + 0.5, 0.0, 1.0)
			var c := Color(Overlay.INK, dark)
			c = c.lerp(Color.WHITE, clampf(0.5 - light * k, 0.0, 1.0))
			c = c.lerp(tone.lightened(0.15), clampf(0.5 - dot * k, 0.0, 1.0))
			img.set_pixel(x, y, c)
	return img
