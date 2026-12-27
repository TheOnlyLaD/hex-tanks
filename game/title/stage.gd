class_name TitleStage
extends Node3D
## The title screen's 3D scene: the game's name as big cardboard letters on the craft table, with four tanks playing in front.
## The orange one points at the mouse and casts on a click. Letters wobble, or fall over when it hits them.
## Only a picture: nothing here is a real match, so nothing can get stuck or lose.

signal sound(kind: String)    ## for clicks only; the scene is silent by itself

const MENU_WIDE := 548.0      ## pixels the menu covers on the left, at the usual window size
const NAME_WIDE := 23.6       ## metres
const NAME_TALL := 14.6
const BACK := 2.4             ## how far each row stands behind the one below it
const TILT := 26.0
const HERO := Vector3(-3.0, 0.0, 8.6)
const HERO_SIZE := 33.0       ## radius in arena units; a normal tank is 20
const RIVAL_SIZE := 26.0
const RING := Vector2(7.6, 4.3)
const COLOURS: Array[int] = [0, 1, 2, 3, 0, 2, 1, 3, 2, 0, 1, 3, 0, 2, 1]
## Looks for the tanks that drive around. Everyone gets another one each time the title opens.
const HANDS: Array[Array] = [["wheels", "ram"], ["rocket", "owl"], ["hat", "hat", "mirror"], ["plate", "side"], ["magnet", "hat"],
	["shrub", "quill"], ["popper", "wheels"], ["cannon", "rear"], ["charge", "spare"]]

var camera: CameraRig
var spells: SpellsView
var letters: Array[TitleLetter] = []
var _hero: TankView
var _hero_ward := 0.0
var _rivals: Array[Dictionary] = []  # view, angle, air, q
var _bolts: Array[Dictionary] = []   # node, vel, left, colour, letter, hard, at_hero
var _time := 0.0
var _next_cast := 2.6
var _still := 99.0                   # seconds since the mouse moved
var _aim := 0.0
var _clicked := -99.0                # when the player last cast
static var _last_look := -1


func _init(with_camera: CameraRig, with_spells: SpellsView) -> void:
	camera = with_camera
	spells = with_spells


func _ready() -> void:
	_table()
	_name()
	_hero = TankView.new(0, _cards(["hat"]))
	add_child(_hero)
	var hands := HANDS.duplicate()
	hands.shuffle()
	for i in 3:
		var view := TankView.new(i + 1, _cards(hands[i]))
		add_child(view)
		_rivals.append({"view": view, "angle": i * TAU / 3.0, "air": 0.0, "q": 0.0})
	for t: TankView in [_hero] + _rivals.map(func(r): return r.view):
		t.last_pos = HERO
	_process(0.0)


func _cards(ids: Array) -> Array:
	return ids.map(func(id): return Cards.at(id))


## A clear table with one of the arenas' mats on it, another one each time.
func _table() -> void:
	var style := ArenaStyle.current()
	var look := randi() % style.themes.size()
	if look == _last_look:
		look = (look + 1) % style.themes.size()
	_last_look = look
	style.begin(self, look, [])
	style.light()
	var mat := style.floor_material()
	mat.set_shader_parameter("swap", -1.0)
	var plane := PlaneMesh.new()
	plane.size = ArenaStyle.HALF * 2.0
	Shapes.put(self, plane, mat, Vector3.ZERO, Vector3.ZERO, false)
	style.rim()
	style.scenery()


func _name() -> void:
	var rows := GameName.rows
	var hidden := 0.35  # the camera looks down, so a row behind another needs a little more height to show whole
	var tall := (NAME_TALL - hidden * (rows.size() - 1)) / rows.size() - TitleLetter.EDGE * 2.0
	for row in rows:  # one size for all rows, set by the widest
		var gaps := (row.length() - 1) * 0.12 + row.length() * TitleLetter.EDGE * 2.0
		var letters_wide := 0.0
		for c in row:
			letters_wide += TitleLetter.width_of(c) if c != " " else 0.4
		tall = minf(tall, (NAME_WIDE - gaps) / letters_wide)
	var step := tall + TitleLetter.EDGE * 2.0 + hidden
	var n := 0
	for i in rows.size():
		var up := rows.size() - 1 - i
		var x := 0.0
		var made: Array[TitleLetter] = []
		for c in rows[i]:
			if c == " ":
				x += tall * 0.4
				continue
			var l := TitleLetter.new(c, tall, Shapes.COLOURS[COLOURS[n % COLOURS.size()]], 0.35 + n * 0.1)
			l.position = Vector3(x + l.wide / 2.0, up * step, -up * BACK)
			l.rotation.z = [0.05, -0.035, 0.03, -0.05, 0.04][n % 5]
			l.slammed.connect(_slam.bind(l))
			add_child(l)
			made.append(l)
			x += l.wide + 0.12
			n += 1
		for l in made:
			l.position.x -= (x - 0.12) / 2.0
		letters.append_array(made)
		if up:
			_shelf(x + 1.0, up * step, -up * BACK - 1.1)


## Boxes that hold up a higher row.
func _shelf(wide: float, tall: float, z: float) -> void:
	var count := maxi(2, roundi(wide / 6.0))
	var size := Vector3(wide / count, tall - 0.05, 3.4)
	for i in count:
		var at := Vector3((i + 0.5) * size.x - wide / 2.0, size.y / 2.0, z)
		Shapes.put(self, Shapes.box(size - Vector3(0.06, 0, 0.06), 0.05), Shapes.card(Style.colour("board"), 0.0, 0.0, true), at)
		Shapes.put(self, Shapes.box(Vector3(size.x, 0.9, 0.9), 0.02), Shapes.card(Style.colour("tape")), at + Vector3(0, size.y / 2.0 - 0.42, 0))


# --- every frame ---

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_time += dt
	_still += dt
	_frame()
	_next_cast -= dt
	if _next_cast <= 0.0:
		_next_cast = randf_range(1.3, 2.4)
		_rival_casts(_rivals.pick_random())
	for r in _rivals:
		_drive(r, dt)
	_hero_ward -= dt
	if _still > 4.0:  # nobody is pointing, so it looks around
		var target: Vector3 = _rivals[int(_time / 3.0) % 3].view.position
		_aim = lerp_angle(_aim, atan2(target.z - HERO.z, target.x - HERO.x), 1.0 - exp(-5.0 * dt))
	_hero.pose(_state(HERO, PI / 2.0 - 0.5, _aim, 0.0, _hero_ward > 0.0), HERO_SIZE, dt, _time)
	_fly(dt)
	spells.pose([], PackedInt32Array(), dt, _time)


## Puts the name in the free part of the window, right of the menu.
func _frame() -> void:
	var size := get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(camera.fov / 2.0))
	var taken := clampf(MENU_WIDE / size.x, 0.0, 0.6)
	var far := maxf(38.5, (NAME_WIDE + 1.0) / (2.0 * half * size.x / size.y * (1.0 - taken)))
	var tilt := deg_to_rad(TILT)
	var side := taken * half * far * size.x / size.y
	var sway := Vector3(sin(_time * 0.31) * 0.5, sin(_time * 0.23) * 0.25, 0)
	camera.hold(Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(-side, 4.6, 3.0) + Vector3(0, sin(tilt), cos(tilt)) * far + sway))


func _drive(r: Dictionary, dt: float) -> void:
	r.angle += dt * 0.42
	var at := HERO + Vector3(cos(r.angle) * RING.x, 0, sin(r.angle) * RING.y)
	var heading := atan2(cos(r.angle) * RING.y, -sin(r.angle) * RING.x)
	if r.air > 0.0:
		r.air = maxf(0.0, r.air - dt / 0.55)
		if r.air == 0.0:
			r.view.land()
			spells.sparks(at + Vector3(0, 0.3, 0), 6, Color("d9c8a8"), 7.0, 0.4, 0.4)
	elif randf() < dt * 0.12:
		r.air = 1.0
	r.q = lerp_angle(r.q, r.get("want", heading), 1.0 - exp(-9.0 * dt))
	if r.has("want"):
		r.wait -= dt
		if r.wait <= 0.0:
			r.shoot.call()
			r.erase("want")
	r.view.pose(_state(at, heading, r.q, r.air, false), RIVAL_SIZE, dt, _time)


func _state(at: Vector3, h: float, q: float, air: float, ward: bool) -> Dictionary:
	return {"x": at.x / Shapes.U + Sim.W / 2.0, "y": at.z / Shapes.U + Sim.H / 2.0, "h": h, "q": q, "air": air, "ward": ward, "ice": false, "slow": false}


# --- casting ---

## Turns to a letter or to the orange tank, then casts.
func _rival_casts(r: Dictionary) -> void:
	if r.has("want"):
		return
	var letter: TitleLetter = null if randf() < 0.4 else letters.pick_random()
	var to := letter.middle() if letter else HERO + Vector3(0, 2.0, 0)
	var way: Vector3 = to - r.view.position
	r.want = atan2(way.z, way.x)
	r.wait = 0.35
	r.shoot = func(): _cast(r.view, r.want, to, letter, 6.0)


func _cast(from: TankView, q: float, to: Vector3, letter: TitleLetter, strength: float) -> void:
	from.kick()
	var tip := from.position + Vector3(cos(q) * 1.8, 1.5, sin(q) * 1.8) * from.scale.x
	spells.sparks(tip, 3, Color("fff6c9"), 6.0, 0.25, 0.2)
	_bolt(tip, to, from.colour, letter, strength)


func _bolt(from: Vector3, to: Vector3, slot: int, letter: TitleLetter, strength: float) -> void:
	var node := Shapes.put(self, Shapes.star(5, 0.95, 0.46, 0.16), Shapes.paint(Shapes.COLOURS[slot], 0.08, 0.8), from)
	_bolts.append({"node": node, "vel": from.direction_to(to) * 24.0, "left": from.distance_to(to) / 24.0, "slot": slot, "letter": letter, "strength": strength,
		"at_hero": slot != 0 and letter == null})


func _fly(dt: float) -> void:
	for b: Dictionary in _bolts.duplicate():
		b.left -= dt
		b.node.position += b.vel * dt
		b.node.rotation.z -= dt * 11.0
		if b.at_hero and b.left < 0.12:  # sent back into the name
			_hero_ward = 0.35
			_end(b)
			var at: Vector3 = b.node.position
			spells.ring(at, 2.2, Color.WHITE, 0.25)
			var letter: TitleLetter = letters.pick_random()
			_bolt(at, letter.middle(), 0, letter, 20.0 if randf() < 0.35 else 9.0)  # usually only a wobble, so the name stays readable
		elif b.left <= 0.0:
			_end(b)
			_hit(b)


func _end(b: Dictionary) -> void:
	_bolts.erase(b)
	b.node.queue_free()


func _hit(b: Dictionary) -> void:
	var at: Vector3 = b.node.position
	spells.sparks(at, 10, Shapes.COLOURS[b.slot], 13.0, 0.42)
	if not b.letter:
		for r in _rivals:  # near misses make them jump
			if r.air == 0.0 and r.view.position.distance_to(at) < 3.2:
				r.air = 1.0
		return
	var hard: bool = b.strength > 10.0
	if hard:
		var blast: Array = Style.value("blast")
		for i in 3:
			spells.sparks(at, 6, Color(blast[i]), 15.0, 0.6, 0.7)
	b.letter.knock(b.strength)
	if _time - _clicked < 3.0:
		sound.emit("letter_hit")
	for l in letters:  # its neighbours feel it too
		if l != b.letter and l.middle().distance_to(at) < b.letter.wide * 1.5:
			l.knock(b.strength * 0.22)


func _slam(l: TitleLetter) -> void:
	camera.shake(0.12)
	if _time - _clicked < 3.0:
		sound.emit("letter_fall")
	spells.sparks(l.global_position + Vector3(0, 0.6, -l.tall * 0.6), 9, Color("d9c8a8"), 9.0, 0.5, 0.5)


# --- the mouse ---

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_still = 0.0
		_point(e.position)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_still = 0.0
		var letter := letter_at(e.position)
		_cast(_hero, _aim, _point(e.position), letter, 20.0)
		_clicked = _time
		sound.emit("cast_1")


## Turns the orange tank to whatever is under the mouse and says where that is.
func _point(mouse: Vector2) -> Vector3:
	var letter := letter_at(mouse)
	var to := Vector3.ZERO
	if letter:
		to = letter.middle()
	else:
		var hit: Variant = Plane(Vector3.UP, 0.6).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
		to = hit if hit != null else HERO + Vector3(0, 1, -30)
		to = HERO + (to - HERO).limit_length(45.0)
	_aim = atan2(to.z - HERO.z, to.x - HERO.x)
	return to


func letter_at(mouse: Vector2) -> TitleLetter:
	for i in range(letters.size() - 1, -1, -1):  # the lowest row is in front
		var l := letters[i]
		var hit: Variant = Plane(Vector3.BACK, l.position.z).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
		if hit != null and absf(hit.x - l.position.x) < l.wide / 2.0 and hit.y > l.position.y and hit.y < l.position.y + l.tall:
			return l
	return null
