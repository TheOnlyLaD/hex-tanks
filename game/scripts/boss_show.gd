class_name BossShow
extends Node
## The big moments every boss shares: stomping in during the countdown, falling apart as its health runs down, and the defeat.
## It goes by what every computer already knows (who the boss is, its health, the events), so nothing extra goes online.
## What a boss wears is TankView.set_boss(). Whatever that adds flies off when it loses, so a new outfit needs nothing here.

const STEPS := [0.0, 0.42, 0.84]   ## When it lands on its way in, in seconds. The sound "boss_enter" stomps at the same moments.
const STRIDE := 7.0                ## Metres it covers with each stomp.
const LOOK := 1.15                 ## Until when the camera looks at it: the shortest countdown is 1.6 s.
const CRACKS := [0.66, 0.33]       ## Parts of its health left at which pieces break off.
const AFTER := [0.2, 0.4, 0.6, 0.85]  ## Smaller blasts after it falls. The last is the biggest. The replay starts at 1.05 s.
const SOOT := Color("9c8d7a")

var camera: CameraRig
var spells: SpellsView
var _in := -1.0          # seconds since it began to stomp in, or -1
var _landed := 0         # steps taken so far
var _way := Vector3.ZERO # where it comes from
var _cracked := 0
var _smoke_t := 0.0
var _fall := -1.0        # seconds since it was beaten, or -1
var _blasts := 0
var _at := Vector3.ZERO
var _size := 1.0
var _slot := 0
var _who := -1            # whose entrance it is


func _init(rig: CameraRig, effects: SpellsView) -> void:
	camera = rig
	spells = effects


## A new round begins, with or without a boss.
func enter(on: bool) -> void:
	clear()
	_cracked = 0
	_in = 0.0 if on else -1.0
	_landed = 0
	_who = -1


func arriving() -> bool:
	return _in >= 0.0


## Forgets the blasts still to come, for example when the replay starts.
func clear() -> void:
	_fall = -1.0
	_in = -1.0


## Every frame, after the tanks are posed. `p` is the boss in the snapshot, `view` its tank and `close` whether the camera may move.
func pose(p: Dictionary, view: TankView, others: Array, fight: bool, close: bool, dt: float) -> void:
	if _fall >= 0.0:
		_after(dt)
	if not view or p.is_empty():
		return
	if _in >= 0.0:
		_stomp(view, others, close, dt)
	elif fight and view.visible:
		_wear_down(p, view, dt)


func _stomp(view: TankView, others: Array, close: bool, dt: float) -> void:
	if _who != view.colour:  # guests can hear who the boss is a moment after the round began
		_who = view.colour
		_way = Vector3(view.position.x, 0, view.position.z).normalized()
		if _way == Vector3.ZERO:
			_way = Vector3.BACK
	_in += dt
	var place := view.position
	while _landed < STEPS.size() and _in >= STEPS[_landed]:
		var last := _landed == STEPS.size() - 1
		var hard := [0.35, 0.6, 1.0][_landed] as float
		spells.slam(place + _way * STRIDE * (STEPS.size() - 1 - _landed), view.scale.x * lerpf(0.6, 1.3, hard), view.colour)
		camera.shake(0.9 * hard)
		camera.kick(Vector3.DOWN, 0.8 * hard)
		view.land()
		if last:
			camera.punch(1.5)
			for t: TankView in others:  # everyone else is shaken off the floor
				t.land()
		_landed += 1
	if _landed < STEPS.size():
		var k: float = (_in - STEPS[_landed - 1]) / (STEPS[_landed] - STEPS[_landed - 1])
		var left: float = STEPS.size() - _landed - k
		view.position += _way * STRIDE * left + Vector3(0, sin(k * PI) * 3.2, 0)
	if close and _in < LOOK:
		camera.look_near(place, 0.4)
	elif _in >= LOOK:
		camera.look_wide()
		_in = -1.0


## Pieces break off at two points, and it smokes more and more.
func _wear_down(p: Dictionary, view: TankView, dt: float) -> void:
	var left: float = p.hp / maxf(1.0, p.max)
	while _cracked < CRACKS.size() and left < CRACKS[_cracked]:
		_cracked += 1
		spells.crack(view.position + Vector3(0, 1.4 * view.scale.x, 0), view.colour, view.scale.x)
		camera.shake(0.55)
		camera.punch(0.8)
		_smoke_t = 0.0
	if left >= CRACKS[0]:  # it healed
		return
	_smoke_t -= dt
	if _smoke_t <= 0.0:
		var bad := left < CRACKS[1]
		_smoke_t = (0.16 if bad else 0.38) / maxf(0.3, SpellsView.detail)
		var back := Vector3(-cos(p.h), 0, -sin(p.h)) * view.scale.x
		spells.wisp(view.position + back + Vector3(0, 1.5 * view.scale.x, 0), 0.75 if bad else 0.5, SOOT)


## It gets angry, for bosses that do.
func enrage(view: TankView) -> void:
	if view and view.visible:
		spells.steam(view.position, view.scale.x, view.colour)
		view.land()
		camera.shake(0.7)
		camera.punch(1.2)


## It was beaten. Comes with the event, on top of the usual knockout.
func beaten(at: Vector3, slot: int, view: TankView) -> void:
	_in = -1.0
	_fall = 0.0
	_blasts = 0
	_at = at
	_slot = slot
	_size = view.scale.x if view else 1.7
	spells.topple(at, slot, _size)
	if view:
		for bit in view.boss_bits():
			spells.throw(bit)
	camera.shake(1.3)
	camera.punch(3.0)


func _after(dt: float) -> void:
	_fall += dt
	while _blasts < AFTER.size() and _fall >= AFTER[_blasts]:
		_blasts += 1
		var last := _blasts == AFTER.size()
		var off := Vector3.ZERO if last else Vector3.RIGHT.rotated(Vector3.UP, _blasts * 2.4 + _at.x) * 1.7 * _size
		spells.blast(_at + off, (2.9 if last else 1.5) * _size, _slot, last)
		camera.shake(0.9 if last else 0.45)
	if _blasts == AFTER.size():
		_fall = -1.0
