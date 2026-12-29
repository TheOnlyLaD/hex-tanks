class_name SimBeat
extends SimFloor
## Tour Van: its wand never rests, but it only casts well on the beat of the music, see Beat. Only presses count, never holding the
## button. On the beat the streak grows, and with it the damage. Off the beat it squeaks, and the streak is over.
## A player on another computer says when they pressed by the clock they see and hear, so the connection doesn't spoil their timing.

const LONGEST := 8           ## A streak gets no longer.
const DROP_AT := 4           ## With Drop the Bass the next cast after this many starts it again.
const FIRST := 1.15        ## How hard the first cast of a streak hits, compared with a tank that casts as often.
const RISE := 0.1           ## And how much each one after that adds.
const SQUEAKED := 0.3        ## Seconds in which nothing happens after a squeak, so that hammering the button gets nowhere.
const FORGET := 2.6          ## Seconds without a cast until the streak is over.
const QUICKEST := 0.2        ## Seconds between beats that a finger can still follow. Faster vans hit harder instead.
const NEAR_BEAT := Vector2(0.06, 0.12)  ## The least and most a cast may be off, in seconds. In between it is a quarter of a beat.
const FEEDBACK := 190.0      ## How far a sound wave stops bolts.
const WAVE := {"dmg": 22.0, "bs": 520.0, "br": 32.0, "kb": 260.0, "bounce": 0, "ghost": 1, "life": 0.95, "wave": 1}
const BACK_OFF := 750.0         ## And how fast tanks as near as that are thrown back.
const DROP := 34.0           ## Damage of a dropped bass.
const SLOPPY := [0.12, 0.07, 0.03]  ## How far off bots press, in seconds, by level.


## Seconds between two beats for a tank that casts every `rate` seconds.
static func beat_of(music: String, rate: float) -> float:
	var out := Beat.step(music, rate)
	while out < QUICKEST:
		out *= 2.0
	return out


## How far off the beat still counts.
static func leeway(beat: float) -> float:
	return clampf(beat * 0.25, NEAR_BEAT.x, NEAR_BEAT.y)


func _beat(p: Tank) -> float:
	return beat_of(Beat.track(mode, boss, boss_kind, target + extra, tanks, twist), p.s.rate)


## When a player pressed. Someone else's packet says so; without one it is now.
func _pressed(p: Tank) -> float:
	return p.pressed if t - p.pressed < 0.35 else t


## Called instead of casting whenever the wand is ready.
func _play(p: Tank) -> void:
	if p.streak and p.idle > FORGET:
		p.streak = 0
	var beat := _beat(p)
	if p.bot and p.fire:
		p.keen_t = t
	if p.bot and _taps(p, beat) and t - p.keen_t < 0.2:
		p.shots += 1
		p.pressed = t
	if p.shots <= p.used_shots:
		return
	p.used_shots = p.shots
	var at := _pressed(p)
	var number := roundi(at / beat)
	var good := absf(Beat.off(at, beat)) <= leeway(beat)
	if p.cd > 0.0 or good and number == p.beat:  # twice on one beat: nothing gained, nothing lost
		return
	if not good:
		p.streak = 0
		p.cd = SQUEAKED
		_event(Ev.SQUEAK, p.pos, p.c)
		return
	p.beat = number
	if p.s.bass and p.streak >= DROP_AT:
		p.streak = 0
		_drop_bass(p)
	p.streak = mini(p.streak + 1, LONGEST)
	p.chord = p.chord % 4 + 1 if p.streak > 1 else 1
	# As strong in the long run as a wand that casts whenever it can: a beat is never quite as long as its rest would be.
	var rest: float = p.s.rate * (0.6 if panicking(p) else 1.0) * (SUGAR if p.s.sugar and p.zoom > 0.0 else 1.0) * (1.0 - 0.5 * p.rev) / (1.0 + 0.5 * p.s.chair if p.sit > SIT else 1.0)
	p.swell = minf(4.0, beat / rest) * (FIRST + RISE * (p.streak - 1))
	_event(Ev.BEAT, p.pos, p.c, p.streak)
	_cast(p)
	p.swell = 1.0
	p.cd = 0.0
	if p.s.chord and p.chord == 4:
		_event(Ev.CHORD, p.pos, p.c)
		bolts.append(_bolt(p, p.pos + Vector2.from_angle(p.aim) * (p.s.r + 12.0), p.aim, _special("wave", WAVE)))


## Bots hold the button down when they want to cast. This is when a finger would come down, about once a beat.
func _taps(p: Tank, beat: float) -> bool:
	if t < p.tap_t:
		return false
	var next := (floorf(t / beat + 0.5) + 1.0) * beat
	var by: float = SLOPPY[clampi(p.skill if p.skill > -2 else skill, 0, SLOPPY.size() - 1)]
	var first := p.tap_t == 0.0
	p.tap_t = maxf(t + 0.05, next + randfn(0.0, by))
	return not first


## A ward on the beat stops every bolt around, and throws tanks back.
func _feed_back(p: Tank) -> void:
	var beat := _beat(p)
	if absf(Beat.off(_pressed(p), beat)) > leeway(beat):
		return
	_event(Ev.FEEDBACK, p.pos, p.c, roundi(FEEDBACK))
	for b in bolts:
		if b.o != p and not mates(p, b.o) and not b.orbiting and b.pos.distance_to(p.pos) < FEEDBACK + b.r:
			b.age = 99.0
	for q in tanks:
		if q != p and q.grounded() and q.haunt <= 0.0 and q.ward <= 0.0 and not mates(p, q) and q.pos.distance_to(p.pos) < FEEDBACK + q.s.r:
			q.vel += p.pos.direction_to(q.pos) * BACK_OFF


## Everyone else is thrown into the air, away from the van.
func _drop_bass(p: Tank) -> void:
	_event(Ev.BASS, p.pos, p.c)
	for q in tanks:
		if q == p or not q.grounded() or q.ward > 0.0 or mates(p, q):
			continue
		_hurt(q, DROP, p, Why.BASS)
		if q.grounded():  # it may have become a ghost
			_toss(q, p.pos.direction_to(q.pos) * 150.0)
			q.hop_cd = maxf(q.hop_cd, 1.0)
