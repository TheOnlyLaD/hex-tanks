class_name Podium
extends Node3D
## The end of a match in 3D: everyone's tank, with all it collected, on cardboard boxes as high as they finished.
## Each tank stands above its card on the awards screen and drops in together with it. ui/awards.gd says who stands where.

const PIXELS := 33.3          ## to a metre at the front, at any window size, so the boxes line up with the cards
const TILT := 13.0            ## degrees the camera looks down
const HEIGHTS: Array[float] = [2.4, 1.7, 1.2, 0.7]   ## of the boxes, for first to fourth place
const BOX := Vector2(6.6, 4.6)
const SIZE := 30.0            ## radius of a tank in arena units; a normal one is 20
const HOP := 0.35             ## of a normal hop, so the winner stays below the title
const DROP := 0.45            ## seconds from up in the air to its box
const CONFETTI := 0.9         ## seconds between throws

var camera: CameraRig
var spells: SpellsView
var ui: Ui
var spots: Array[Dictionary] = []   # view, at, place, wait, hop, spin
var _time := 0.0
var _next_throw := 0.0
var _look := 0
var _key := 0
var _built: Node3D


func _init(with_camera: CameraRig, with_spells: SpellsView, with_ui: Ui) -> void:
	camera = with_camera
	spells = with_spells
	ui = with_ui
	_look = randi() % ArenaStyle.current().themes.size()


func _ready() -> void:
	ArenaStyle.current().table(self, _look)
	_process(0.0)


## Everyone stands in place already, for when the theme changes while it shows.
func skip() -> void:
	_time = 10.0
	for s in spots:
		s.wait = 0.0


## Online, the last scores can arrive a moment after the match ends, so this looks for changes.
func _build(order: Array) -> void:
	if _built:
		remove_child(_built)
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	spots.clear()
	for i in order.size():
		var p: Dictionary = order[i].player
		var place: int = order[i].place
		var tall := HEIGHTS[place - 1]
		var at := Vector3((i - (order.size() - 1) / 2.0) * UiAwards.STEP / PIXELS, tall, 0)
		_box(at, tall, place, p.c)
		var view := TankView.new(p.c, p.cards, p.get("look", []))
		_built.add_child(view)
		view.set_boss(place == 1)  # the winner gets the crown and the cape
		view.last_pos = Vector3(at.x, 0, 0)
		spots.append({"view": view, "at": at, "place": place, "wait": maxf(0.0, UiAwards.wait(place, order) - _time), "hop": randf_range(0.8, 1.6), "air": 0.0, "landed": false})


func _box(at: Vector3, tall: float, place: int, slot: int) -> void:
	Shapes.put(_built, Shapes.box(Vector3(BOX.x, tall, BOX.y), 0.06), Shapes.card(Style.colour("board"), 0.05, 0.0, true), Vector3(at.x, tall / 2.0, 0))
	Shapes.put(_built, Shapes.box(Vector3(BOX.x + 0.1, 0.45, BOX.y + 0.1), 0.02), Shapes.card(Style.team(slot)), Vector3(at.x, tall - 0.22, 0))
	if tall < 1.0:
		return
	var number := TextMesh.new()
	number.font = UiLook.HEADING
	number.font_size = 64
	number.pixel_size = minf(1.7, tall - 0.55) / 50.0
	number.depth = 0.12
	number.text = str(place)
	Shapes.put(_built, number, Shapes.card(UiLook.PAPER), Vector3(at.x, (tall - 0.45) / 2.0, BOX.y / 2.0 + 0.06), Vector3.ZERO, false)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_time += dt
	var order := UiAwards.order(ui)
	var key := hash(order)
	if key != _key and order:
		_key = key
		_build(order)
	_frame()
	for s in spots:
		_pose(s, dt)
	_throw(dt)
	spells.pose([], PackedInt32Array(), dt, _time)


## Puts the floor right above the cards, whatever the window's shape.
func _frame() -> void:
	var size := get_viewport().get_visible_rect().size
	var tilt := deg_to_rad(TILT)
	var far := size.y / PIXELS / (2.0 * tan(deg_to_rad(CameraRig.FOV / 2.0)))
	var up := (size.y / 2.0 - UiAwards.FOOT) / PIXELS / cos(tilt)
	var sway := Vector3(sin(_time * 0.4) * 0.25, 0, 0)
	camera.hold(Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(0, up, 0) + Vector3(0, sin(tilt), cos(tilt)) * far + sway))


func _pose(s: Dictionary, dt: float) -> void:
	var view: TankView = s.view
	s.wait -= dt
	view.visible = s.wait < DROP
	var fall := clampf(s.wait / DROP, 0.0, 1.0)
	if s.wait <= 0.0 and not s.landed:
		s.landed = true
		view.land()
		camera.shake(0.12 if s.place > 1 else 0.3)
		spells.sparks(s.at + Vector3(0, 0.3, 1.0), 10, Color("d9c8a8"), 9.0, 0.4, 0.5)
	if s.air > 0.0:
		s.air = maxf(0.0, s.air - dt / 0.5)
		if s.air == 0.0:
			view.land()
	elif s.landed and s.place == 1:
		s.hop -= dt
		if s.hop <= 0.0:
			s.hop = randf_range(0.7, 1.5)
			s.air = 1.0
	var facing := PI / 2.0 - 0.45 * signf(s.at.x) if s.place > 1 else PI / 2.0 - 0.35
	var aim := facing + sin(_time * 1.3 + s.at.x) * 0.25
	if s.place == 1 and s.air > 0.0:
		aim += (1.0 - s.air) * TAU  # a twirl
	view.pose({"x": s.at.x / Shapes.U + Sim.W / 2.0, "y": Sim.H / 2.0, "h": facing, "q": aim, "air": s.air, "ward": false, "ice": false, "slow": false}, SIZE, dt, _time)
	view.position.y = view.position.y * HOP + s.at.y + fall * fall * 9.0


## Confetti over the winner.
func _throw(dt: float) -> void:
	_next_throw -= dt
	if _next_throw > 0.0:
		return
	_next_throw = CONFETTI
	for s in spots:
		if s.place == 1 and s.landed:
			for i in 4:
				var from: Vector3 = s.at + Vector3([-3.6, 3.6][i % 2], 2.0, -1.0)
				spells.sparks(from, 7, Shapes.COLOURS[i], 17.0, 0.55, 1.3)
