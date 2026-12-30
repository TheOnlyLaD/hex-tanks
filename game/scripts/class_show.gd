class_name ClassShow
extends RefCounted
## What makes the signature moves of the tank classes hit hard: the tank that does it rocks, whoever it is done to slides away in a
## cloud of dust, and the camera feels it. The pictures are in spells_view.gd, under "signature moves".
## It goes by the events that every computer already gets. In a crowd each move is drawn smaller, and only what happens to the
## player at this computer stays big, so nobody gets lost behind paper.

enum Hit { BOLT, RAM, SHIELD, BOULDER }  ## Third number of a HIT event. The fourth is the colour of whoever was hit.

const CALM := 2.2            ## How fast a crowd is forgotten.
const CROWDED := 7.0         ## With this much going on, other players' smaller moves are left out.
const SLIDE := 0.4           ## Seconds someone who was rammed raises dust.

var camera: CameraRig
var spells: SpellsView
var _crowd := 0.0
var _slides: Array[Dictionary] = []   # tanks sliding away: view, seconds left
var _dust_t := 0.0
var _caught := {}            # colour slot -> bolts in that castle's shield
var _squeezes: Array[Dictionary] = []  # tanks in a kraken's arms
var _left := {}              # colour slot -> where a clock was when it turned back time


func _init(rig: CameraRig, effects: SpellsView) -> void:
	camera = rig
	spells = effects


## For a new round and for the replay.
func clear() -> void:
	_crowd = 0.0
	_slides.clear()
	_caught.clear()
	_squeezes.clear()
	_left.clear()


## Every frame, after the tanks are posed.
func pose(dt: float) -> void:
	_crowd *= exp(-CALM * dt)
	_dust_t -= dt
	var puff := _dust_t <= 0.0
	if puff:
		_dust_t = 0.06
	for s in _slides.duplicate():
		s.t -= dt
		if s.t <= 0.0 or not is_instance_valid(s.view):
			_slides.erase(s)
		elif puff and s.view.visible:
			spells.puffs(s.view.position + Vector3(0, 0.3, 0), 1, 0.75, 1.5, 0.35)
	for s in _squeezes.duplicate():
		s.t += dt
		if s.t >= [0.36, 0.74][s.done]:  # as its arms do, see SpellsView._pose_water()
			s.done += 1
			if is_instance_valid(s.view) and s.view.visible:
				s.view.bounce(0.8)
				_feel(0.14, s.mine)
			if s.done > 1:
				_squeezes.erase(s)


## `tanks` are the TankViews by colour slot. Call it after SpellsView.event().
func happen(e: Array, tanks: Dictionary, me: int) -> void:
	var slot: int = e[4]
	var b: int = e[5]
	var at := Shapes.at(e[2], e[3], SpellsView.BOLT_HEIGHT)
	var view: TankView = tanks.get(slot)
	match e[1]:
		Sim.Ev.HIT:
			if b == Hit.BOLT:
				return
			var victim: TankView = tanks.get(e[6])
			var mine: bool = slot == me or e[6] == me
			var k := _room(1.6, mine)
			var way := Vector3.ZERO
			if b == Hit.RAM and view:
				way = _flat(at - view.position)
				view.rock(way, 0.8)
			elif b == Hit.SHIELD:
				way = spells.shield_way(at)
			else:
				way = spells.way_of(at)
			if k > 0.0:
				if b == Hit.SHIELD:
					spells.bash(at, way, slot, k)
				else:
					spells.ram(at, way, b == Hit.BOULDER, k)
			if victim and victim.visible:
				_slides.append({"view": victim, "t": SLIDE})
			_feel(0.32, mine, way * 0.3 if e[6] != me else Vector3.ZERO)  # whoever is hit already gets a jolt for the damage
		Sim.Ev.BOULDER:
			_rock_back(view, 0.6)
			if _room(0.6, slot == me) > 0.0:
				spells.sweep(at, _aim(view), 2.6, ClassLooks.STONE)
			_feel(0.1, slot == me, _aim(view) * -0.2)
		Sim.Ev.RUBBLE:
			_bounce(view, 0.35)
		Sim.Ev.DOUBLE:
			var k := _room(1.0, slot == me)
			if k > 0.0:
				spells.unmask(at, slot, k)
			_feel(0.12, slot == me)
		Sim.Ev.SWITCH:  # only ever shown to the wizard who did it
			_bounce(view, 0.8)
			camera.punch(0.7)
		Sim.Ev.CATCH:
			_caught[slot] = b
			if view:
				view.rock(_flat(view.position - at), 0.3)
			if _room(0.3, slot == me) > 0.0:
				spells.caught(at, b / float(Sim.MOST_CAUGHT))
			_feel(0.06, slot == me)
		Sim.Ev.HURL:
			if b == 1:  # called home: it turns around in the air
				return
			var full: float = _caught.get(slot, 0) / float(Sim.MOST_CAUGHT)
			_caught.erase(slot)
			if view:
				view.rock(_aim(view), 0.7)
			if _room(0.8, slot == me) > 0.0:
				spells.hurl(at, _aim(view), full)
			_feel(0.08 + 0.1 * full, slot == me, _aim(view) * 0.25)
		Sim.Ev.HOME:
			_bounce(view, 0.4)
			_feel(0.06, slot == me)
		Sim.Ev.SPILL:
			_feel(0.2, slot == me)
		Sim.Ev.GHOST:
			spells.pass_on(at, slot, maxf(0.5, _room(2.0, slot == me)))
			_feel(0.7, slot == me)
			camera.punch(1.4 if slot == me else 0.6)
		Sim.Ev.RISE:
			var from: TankView = tanks.get(e[6])
			spells.climb_out(at, slot, maxf(0.5, _room(2.0, slot == me)))
			if from and from != view:
				spells.stream(from.position + Vector3(0, 1.2, 0), at, Color("ff9cc0") if b else GraveLooks.PALE)
			_bounce(view, 1.0)
			_feel(0.55, slot == me or e[6] == me)
			camera.punch(1.6 if slot == me else 0.6)
		Sim.Ev.HAUNT:
			if view and _room(0.8, slot == me or b == me) > 0.0:
				spells.stream(at, view.position + Vector3(0, 1.2, 0), GraveLooks.PALE)
			_feel(0.18, slot == me or b == me)
		Sim.Ev.SOUL:
			if view and _room(0.4, slot == me) > 0.0:
				spells.stream(at, view.position + Vector3(0, 1.2, 0), GraveLooks.PALE)
		Sim.Ev.SEND:
			var k := _room(1.2, slot == me)
			if k > 0.0:
				spells.send_off(at, mini(b, 6), k)
			_bounce(view, 0.8)
			_feel(0.2, slot == me)
		Sim.Ev.BOING:  # at the tank that was landed on
			var under: TankView = tanks.get(e[6])
			spells.boing(at, slot, maxf(0.5, _room(1.6, slot == me or e[6] == me)))
			if under:
				under.bounce(1.0)
			_bounce(view, 1.0)
			_feel(0.4, slot == me or e[6] == me)
			if slot == me:
				camera.punch(0.9)
		Sim.Ev.DERAIL:
			_feel(0.22, slot == me)
		Sim.Ev.DIVE:
			_bounce(view, 0.6)
			_feel(0.08, slot == me)
		Sim.Ev.SURFACE:
			if view:
				view.kit.sub.leap()
				if view.count("kraken"):  # how far its arms get
					var reach := (Sim.GRASP + 40.0) * Shapes.U
					spells._show(Shapes.ring(0.965, 1.0), Vector3(at.x, 0.24, at.z), SubLooks.INK, reach * 0.4, reach, 0.35, 0.85, 1.4)
			_feel(0.4, slot == me)
			if slot == me:
				camera.punch(1.1)
		Sim.Ev.GRAB:
			spells.grab(at, maxf(0.8, _room(1.2, slot == me or b == me)))
			var held: TankView = tanks.get(b)
			if held:
				held.kit.in_arms(SpellsView.GRASPED + 0.2)
				held.rock(Vector3.ZERO, 0.8)
				_squeezes.append({"view": held, "mine": b == me, "t": 0.0, "done": 0})
			_feel(0.35, slot == me or b == me)
		Sim.Ev.REWIND:
			if b and view:
				view.kit.clock.rewind()
				_bounce(view, 0.9)
				if _left.has(slot):  # which way it went
					spells.stream(_left[slot], at, ClockLooks.PALE)
					_left.erase(slot)
			else:
				_left[slot] = at
				spells.puffs(at, 3, 0.6, 4.0, 0.4)
			_feel(0.12, slot == me)
			if b and slot == me:
				camera.punch(0.8)
		Sim.Ev.RUNAWAY:
			_bounce(view, 0.8)
			_feel(0.15, slot == me)
		Sim.Ev.FLING:
			_bounce(view, 0.7)
			_feel(0.12, slot == me)
		Sim.Ev.CAST:
			if b == 1:
				spells.bloom(at, slot, _room(0.25, slot == me) > 0.0)
		Sim.Ev.PLANT:
			spells.sprout(at, slot)
		Sim.Ev.CHOMP:
			spells.snap(at, maxf(0.5, _room(1.2, slot == me or b == me)))
			var caught: TankView = tanks.get(b)
			if caught:
				caught.rock(Vector3.ZERO, 0.8)
			_feel(0.35, slot == me or b == me)
		Sim.Ev.LAND:
			if view and view.count("truck"):
				spells.frost(at, 7, 0.6, _room(0.6, slot == me))
		Sim.Ev.AXEL:
			spells.spin_out(at, maxf(0.5, _room(1.2, slot == me)))
			_feel(0.1, slot == me)
		Sim.Ev.STUCK:  # the first colour is whoever is stuck
			spells.frost(at, 10, 1.0, maxf(0.5, _room(1.0, slot == me or b == me)))
			_bounce(view, 0.7)
			_feel(0.25, slot == me or b == me)
		Sim.Ev.BEAT:
			var full := clampf((b - 1) / 7.0, 0.0, 1.0)
			_bounce(view, 0.25 + 0.55 * full)
			if _room(0.35, slot == me) > 0.0:
				spells.beat(at, _aim(view), full)
			if b > 3:
				_feel(0.02 + 0.06 * full, slot == me, _aim(view) * -0.12 * full)
		Sim.Ev.FEEDBACK:
			_bounce(view, 0.9)
			_feel(0.2, slot == me)
		Sim.Ev.CHORD:
			_bounce(view, 1.0)
			if _room(0.8, slot == me) > 0.0:
				spells.sweep(at, _aim(view), 4.2, VanLooks.GOLD)
			_feel(0.18, slot == me, _aim(view) * -0.25)
		Sim.Ev.BASS:
			_bounce(view, 1.0)
			spells.drop(at)
			for c in tanks:
				if c != slot and tanks[c].visible:
					spells.puffs(tanks[c].position + Vector3(0, 0.3, 0), 5, 0.9, 9.0, 0.5)
			camera.punch(1.6)


## How big to draw a move that is worth `much`: 1 when little is going on, less in a crowd, and 0 to leave it out.
func _room(much: float, mine: bool) -> float:
	var full := _crowd
	_crowd += much
	if mine:
		return clampf(1.2 - full * 0.06, 0.75, 1.0)
	return 0.0 if full > CROWDED else clampf(1.1 - full * 0.09, 0.5, 1.0)


func _feel(amount: float, mine: bool, push := Vector3.ZERO) -> void:
	camera.shake(amount if mine else amount * 0.35)
	if mine and push != Vector3.ZERO:
		camera.kick(push.normalized(), push.length())


func _bounce(view: TankView, much: float) -> void:
	if view:
		view.bounce(much)


func _rock_back(view: TankView, much: float) -> void:
	if view:
		view.rock(-_aim(view), much)


func _aim(view: TankView) -> Vector3:
	return Vector3(cos(view.turret.rotation.y), 0, -sin(view.turret.rotation.y)) if view else Vector3.ZERO


func _flat(way: Vector3) -> Vector3:
	way.y = 0.0
	return way.normalized()
