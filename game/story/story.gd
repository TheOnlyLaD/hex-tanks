class_name Story
extends Node3D
## The solo adventure's story, played with the game's own tanks: "intro" before the first fight, "ending" after the last boss.
## A list of shots, each with a few lines to read. A click, Space or A goes to the next line. Skip, Esc or B ends it.
## main.tell() plays one. The shots only depend on the time since they started, so going ahead never breaks anything.

signal finished                 ## once: at the end, or skipped
signal sound(kind: String)

const SEEN := "user://story.cfg"
const SIZE := 24.0              ## radius of a tank in arena units; a normal one is 20
const BIG := 54.0               ## The Recycler's
const RECYCLER := 7             ## its number among the bosses
const HOMES: Array[Vector3] = [Vector3(-1.7, 0, 0.6), Vector3(-5.1, 0, 0), Vector3(1.7, 0, 0), Vector3(5.1, 0, 0.5)]
const GRAVITY := 22.0

var camera: CameraRig
var spells: SpellsView
var ui: Ui
var kind := "intro"
var shot := -1

var _shots: Array[Dictionary] = []   # lines, begin, run
var _starts := PackedFloat32Array()  # when each line of this shot begins, then when the shot ends
var _line := -1
var _t := 0.0                        # seconds into the shot
var _time := 0.0
var _done := {}                      # what _once() has let through
var _over := false
var _look := 0                       # which mat is on the table
var _table: Node3D
var _set: Node3D                     # everything that belongs to one shot
var _wizards: Array[TankView] = []   # by colour, the player's is 0
var _stacks: Array = []              # the hats on top of each wizard's own
var _boss: TankView
var _box_head := false               # it has no look of its own yet
var _bits: Array[Dictionary] = []    # what flies out of The Recycler: node, from, to, wait, time, turn
var _loose: Array[Dictionary] = []   # hats on their way into The Recycler: node, from, wait
var _small: Node3D                   # the wizard inside The Recycler
var _gift: Node3D
var _letters: Array[TitleLetter] = []
var _layer := CanvasLayer.new()
var _strip: Label


func _init(with_camera: CameraRig, with_spells: SpellsView, with_ui: Ui, which := "intro") -> void:
	camera = with_camera
	spells = with_spells
	ui = with_ui
	kind = which


## Whether the intro has been on this computer before.
static func seen() -> bool:
	return FileAccess.file_exists(SEEN)


static func _remember() -> void:
	var f := ConfigFile.new()
	f.set_value("story", "intro", true)
	f.save(SEEN)


func _ready() -> void:
	_look = randi() % 6
	_shots = _intro() if kind == "intro" else _ending()
	_layer.layer = 50
	add_child(_layer)
	_build()
	_go(0)


## Another art style: this shot starts again in it.
func restyle(with_spells: SpellsView) -> void:
	spells = with_spells
	_build()
	_go(shot)


func _build() -> void:
	if _table:
		remove_child(_table)
		_table.free()
	_table = Node3D.new()
	add_child(_table)
	ArenaStyle.current().table(_table, _look)
	UiLook.clear(_layer)
	var page := UiLook.fill(Control.new())
	page.theme = UiLook.theme()
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	page.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			next())
	_layer.add_child(page)
	_strip = UiLook.shout("", 34)
	page.add_child(_strip)
	var button := UiLook.button(ui, "Skip", skip, "Button", false)
	page.add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 24)


# --- going on ---

func _go(to: int) -> void:
	shot = to
	_t = 0.0
	_line = -1
	_done.clear()
	_wizards.clear()
	_stacks.clear()
	_bits.clear()
	_loose.clear()
	_letters.clear()
	_boss = null
	_small = null
	_gift = null
	if _set:
		remove_child(_set)
		_set.queue_free()
	_set = Node3D.new()
	add_child(_set)
	_starts = PackedFloat32Array([0.0])
	for text: String in _shots[to].lines:
		_starts.append(_starts[-1] + maxf(2.3, 1.2 + text.split(" ").size() * Reading.WORD))
	_shots[to].begin.call()
	_process(0.0)


## To the next line, or the next shot after the last one.
func next() -> void:
	if _over:
		return
	if _line + 1 < _shots[shot].lines.size():
		_t = _starts[_line + 1]
	else:
		_next_shot()


func _next_shot() -> void:
	if shot + 1 < _shots.size():
		_go(shot + 1)
	else:
		skip()


func skip() -> void:
	if _over:
		return
	_over = true
	if kind == "intro":
		_remember()
	finished.emit()


## Before every other piece, so that no key reaches the screens behind.
func _input(e: InputEvent) -> void:
	if _over or not (e is InputEventKey or e is InputEventJoypadButton):
		return
	if e is InputEventKey and e.physical_keycode >= KEY_F1 and e.physical_keycode <= KEY_F12:
		return
	get_viewport().set_input_as_handled()
	if not e.is_pressed() or e.is_echo():
		return
	if (e is InputEventKey and e.physical_keycode == KEY_ESCAPE) or (e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]):
		skip()
	elif (e is InputEventKey and e.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT]) or (e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A):
		next()


func _process(dt: float) -> void:
	if _over:
		return
	dt = minf(dt, 0.1)
	_time += dt
	_t += dt
	if _t >= _starts[-1]:
		_next_shot()
		return
	var now := 0
	while now + 1 < _starts.size() - 1 and _t >= _starts[now + 1]:
		now += 1
	if now != _line:
		_line = now
		_strip.text = _shots[shot].lines[now]
	_shots[shot].run.call(dt)
	_place_strip()
	spells.pose([], PackedInt32Array(), dt, _time)


func _place_strip() -> void:
	var size := get_viewport().get_visible_rect().size
	var big: bool = _strip.text == _strip.text.to_upper()
	var font := 64 if big else 34
	if _strip.get_theme_font_size("font_size") != font:
		_strip.add_theme_font_size_override("font_size", font)
	_strip.visible = _strip.text != "THE END"  # that one is built out of cardboard
	_strip.size = _strip.get_combined_minimum_size()
	_strip.pivot_offset = _strip.size / 2.0
	_strip.scale = Vector2.ONE * _pop(_since(_line), 0.22)
	_strip.rotation = [-0.012, 0.01, -0.006][_line % 3]
	_strip.position = Vector2((size.x - _strip.size.x) / 2.0, size.y * 0.87 - _strip.size.y / 2.0)


# --- helpers for the shots ---

## Seconds since a line began, negative before it.
func _since(line: int) -> float:
	return _t - _starts[line]


## True once in a shot, the first time `when` has passed.
func _once(what: String, when: float) -> bool:
	if when < 0.0 or _done.has(what):
		return false
	_done[what] = true
	return true


static func _ease(t: float, time: float) -> float:
	return smoothstep(0.0, time, t)


## Grows from nothing to 1, a little past it on the way.
static func _pop(t: float, time := 0.3) -> float:
	var k := clampf(t / time, 0.0, 1.0)
	return maxf(0.001, 1.0 + 2.7 * pow(k - 1.0, 3.0) + 1.7 * pow(k - 1.0, 2.0))


## Looks at a point from `far` metres away, `turn` degrees around it and `down` degrees above. Further off in a narrow window.
func _view(to: Vector3, far: float, down: float, turn := 0.0) -> void:
	var size := get_viewport().get_visible_rect().size
	far *= maxf(1.0, 1.7 / (size.x / size.y))
	var turned := Basis(Vector3.UP, deg_to_rad(turn)) * Basis(Vector3.RIGHT, -deg_to_rad(down))
	camera.hold(Transform3D(turned, to + turned.z * far))


func _tank(slot: int, look: Array = []) -> TankView:
	var view := TankView.new(slot, [], look)
	_set.add_child(view)
	return view


## All four in a row, with the player's own tank as the orange one. `more` hats go on top of their own.
func _four(more := 0) -> void:
	for i in 4:
		var view := _tank(i, ui.look if i == 0 else [[1, 1, 1, 0], [0, 2, 2, 1], [0, 5, 4, 2]][i - 1])
		view.last_pos = HOMES[i]
		_wizards.append(view)
		var kind_of := Looks.entry(view.look, Looks.Part.HAT)
		var on := view.hats[0]
		var stack: Array[Node3D] = []
		for n in more:
			var h: Node3D
			if kind == "ending" and i == 0 and n == 0:  # the stolen one, just like the spare below it
				h = Node3D.new()
				on.add_child(h)
				LooksView.hat(h, kind_of.id, Shapes.COLOURS[0], 1.0, view.spinners)
			else:
				h = _hat((i + n + 1) % 4, on)
			h.position = Vector3(-0.05, kind_of.rise if n == 0 else 0.5, 0)
			stack.append(h)
			on = h
		_stacks.append(stack)


func _recycler() -> void:
	_boss = _tank(2)
	if _boss.get_method_argument_count("set_boss") > 1:
		_boss.call("set_boss", true, RECYCLER)
		return
	_boss.set_boss(true)  # no look of its own yet: a box with a funnel for hats
	_box_head = true
	var box := Shapes.card(Style.colour("board"), 0.05, 0.0, true)
	Shapes.put(_boss.turret, Shapes.box(Vector3(1.7, 1.5, 1.7), 0.06), box, Vector3(-0.1, 2.6, 0))
	Shapes.put(_boss.turret, Shapes.rod(0.4, 1.15, 0.9), box, Vector3(-0.1, 3.7, 0))


## Drives, turns and hops. `h` is where the hull points, 0 to the right and PI / 2 at the camera.
func _pose(view: TankView, at: Vector3, h: float, q: float, dt: float, air := 0.0, bald := false, radius := SIZE) -> void:
	view.pose({"x": at.x / Shapes.U + Sim.W / 2.0, "y": at.z / Shapes.U + Sim.H / 2.0, "h": h, "q": q, "air": air, "ward": false, "ice": false, "slow": false}, radius, dt, _time)
	view.hats[0].visible = not bald  # pose() puts it back on


func _hat(colour: int, on: Node3D) -> Node3D:
	var h := Node3D.new()
	on.add_child(h)
	LooksView.hat(h, "wizard", Shapes.COLOURS[colour], 1.0, [])
	return h


func _head(i: int) -> Vector3:
	return _wizards[i].position + Vector3(0, 2.3, 0) * SIZE / 20.0


## From 1 to 0 over and over, for hopping on the spot.
func _hops(t: float, gap: float) -> float:
	var k := fposmod(t, gap) / 0.5
	return 1.0 - k if k < 1.0 and t > 0.0 else 0.0


## Hats and scraps thrown out of the middle. Always the same ones, so they lie still from one shot to the next.
func _throw_out(from: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 64:
		var a := rng.randf() * TAU
		var r := rng.randf_range(3.4, 15.0)
		var node: Node3D
		if i % 5 == 4:
			node = Shapes.put(_set, Shapes.box(Vector3(rng.randf_range(0.6, 1.6), 0.12, rng.randf_range(0.5, 1.2)), 0.02), Shapes.card(Style.colour("board"), 0.03, 0.0, true))
		else:
			node = _hat(i % 4, _set)
		node.scale = Vector3.ONE * rng.randf_range(0.85, 1.25)
		_bits.append({"node": node, "from": from, "to": Vector3(cos(a) * r * 1.3, 0.06, sin(a) * r * 0.75 - 1.0), "wait": rng.randf() * 0.5, "time": rng.randf_range(1.3, 2.6),
			"turn": Vector3(0, rng.randf() * TAU, 0), "spin": rng.randf_range(6.0, 12.0)})


## `t`: seconds since the burst.
func _fly(t: float) -> void:
	for b in _bits:
		var gone: float = t - b.wait
		var k := clampf(gone / b.time, 0.0, 1.0)
		b.node.visible = gone > 0.0
		b.node.position = b.from.lerp(b.to, k) + Vector3(0, 0.5 * GRAVITY * b.time * b.time * k * (1.0 - k), 0)
		b.node.rotation = b.turn + Vector3(1.0, 0.4, 0.7) * b.spin * (1.0 - k)


# --- the intro ---

func _intro() -> Array[Dictionary]:
	return [
		{"lines": ["Once upon a desk, four wizards lived in tanks.", "Nobody knows why. It was cheaper than towers."], "begin": _four, "run": _run_home},
		{"lines": ["Their hats were magnificent.", "Some would say too magnificent."], "begin": _four.bind(8), "run": _run_hats},
		{"lines": ["Then came THE RECYCLER.", "He sees a hat and thinks: cardboard."], "begin": _begin_boss, "run": _run_boss},
		{"lines": ["He took every hat.", "Even yours.", "ESPECIALLY yours."], "begin": _begin_theft, "run": _run_theft},
		{"lines": ["Luckily, you own a spare.", "It's not about the hat. It's the principle.", "(It's about the hat.)", "THE GREAT HAT ROBBERY"], "begin": _four, "run": _run_leave},
	]


func _run_home(dt: float) -> void:
	_view(Vector3(0, 1.2, 0), 27.0 - _ease(_t, 5.0) * 9.0, 30.0 - _ease(_t, 5.0) * 12.0, sin(_time * 0.3) * 4.0)
	for i in 4:
		var hop := _since(1) - 0.3 - i * 0.25
		_pose(_wizards[i], HOMES[i], PI / 2.0 - 0.25 + i * 0.15, PI / 2.0 + sin(_time * 1.4 + i * 2.0) * 0.5, dt, clampf(1.0 - hop / 0.5, 0.0, 1.0) if hop > 0.0 else 0.0)
		if _once("land%d" % i, hop - 0.5):
			_wizards[i].land()
			sound.emit("land")


func _run_hats(dt: float) -> void:
	var up := _ease(_since(1), 1.6)
	_view(Vector3(0, 2.4 + up * 1.7, 0), 16.5 + up * 6.5, 10.0)
	for i in 4:
		_pose(_wizards[i], HOMES[i], PI / 2.0 - 0.25 + i * 0.15, PI / 2.0 - 0.15 + i * 0.1, dt)
		for n in _stacks[i].size():
			var since: float = _since(0) - 0.7 - i * 0.2 if n == 0 else _since(1) - 0.2 - n * 0.17 - i * 0.06
			var h: Node3D = _stacks[i][n]
			h.visible = since > 0.0
			h.scale = Vector3.ONE * _pop(since) * (0.96 if n else 1.0)
			h.rotation.z = sin(_time * 2.2 + i * 1.3 - n * 0.5) * 0.07
			h.rotation.x = cos(_time * 1.7 + i - n * 0.4) * 0.05
			if _once("hat%d-%d" % [i, n], since):
				if i == 0 or n == 0:
					sound.emit("pop")


func _begin_boss() -> void:
	_four(2)
	_recycler()
	_boss.last_pos = Vector3(-26, 0, -3)


func _run_boss(dt: float) -> void:
	var k := _ease(_t, 2.4)
	var at := Vector3(lerpf(-27.0, -13.0, k), 0, -3.0)
	_view(Vector3(-7.5, 3.2, 0), 25.0 - _ease(_since(1), 1.0) * 5.0, 12.0, -8.0)
	_pose(_boss, at, 0.25, 0.35, dt, 0.0, _box_head, BIG)
	_scared(dt, PI)
	if _once("enter", _t - 0.05):
		sound.emit("boss_enter")
	for i in 5:
		if _once("step%d" % i, _t - 0.35 - i * 0.42):
			camera.shake(0.28)
			spells.puffs(at + Vector3(0, 0.3, 2.0), 4, 1.2, 4.0)
			sound.emit("boss_step")
	if _once("land", _since(1) - 0.2):
		_boss.land()


## Everyone looks towards `way` and shivers.
func _scared(dt: float, way: float, bald: Array = []) -> void:
	for i in 4:
		var shiver := Vector3(sin(_time * 47.0 + i) * 0.05, 0, 0)
		_pose(_wizards[i], HOMES[i], PI / 2.0 + 0.3, way - 0.45, dt, 0.0, bald.has(i))
		_wizards[i].position += shiver


func _begin_theft() -> void:
	_begin_boss()
	_boss.last_pos = Vector3(-13, 0, -3)
	for i in 4:
		for n in 3:
			var node := _hat((i + n) % 4, _set)
			node.visible = false
			_loose.append({"node": node, "who": i, "n": n})


func _run_theft(dt: float) -> void:
	var gone := []
	var near := _ease(_since(2) + 0.1, 0.35)
	var mouth := Vector3(-13.2, 9.0, -3.0)
	for l in _loose:
		var since: float = (_since(1) - 0.35 if l.who == 0 else _since(0) - 0.25 - (4 - l.who) * 0.4) - (2 - l.n) * 0.13
		if since > 0.0 and l.n == 2 and not gone.has(l.who):
			gone.append(l.who)
		var k := clampf(since / 0.75, 0.0, 1.0)
		l.node.visible = since > 0.0 and k < 1.0
		l.node.position = (_head(l.who) + Vector3(0, l.n * 0.6, 0)).lerp(mouth, k * k) + Vector3(0, sin(k * PI) * 2.0, 0)
		l.node.rotation = Vector3(0.4, 1.0, 1.3) * k * 9.0
		l.node.scale = Vector3.ONE * lerpf(SIZE / 20.0, 0.7, k)
		if _once("take%d-%d" % [l.who, l.n], since) and l.n == 2:
			spells.puffs(_head(l.who), 3, 0.7, 3.0)
			sound.emit("vanish")
		if _once("eat%d-%d" % [l.who, l.n], since - 0.75):
			_boss.land()
			spells.ring(mouth, 1.6, Shapes.COLOURS[l.who], 0.25)
			if l.n == 0:
				sound.emit("eat")
	var hero := HOMES[0] + Vector3(0, 2.0, 0)
	_view(Vector3(-6.0, 3.6, 0).lerp(hero, near), lerpf(24.0, 6.6, near), lerpf(12.0, 5.0, near), lerpf(-8.0, 0.0, near))
	_pose(_boss, Vector3(-13, 0, -3), 0.25, 0.25 + sin(_time * 9.0) * 0.05, dt, 0.0, _box_head, BIG)
	_scared(dt, lerpf(PI, PI / 2.0 + 0.45, near), gone)


func _run_leave(dt: float) -> void:
	var go := maxf(0.0, _since(2) - 0.5)
	var at := HOMES[0] + Vector3(go * go * 9.0, 0, 2.6 * _ease(go, 0.8))
	var off := _ease(_since(1) - 0.2, 0.7)
	_view(HOMES[0] + Vector3(1.6 * off, 1.7, 0), 8.5 + off * 9.0, 7.0 + off * 6.0)
	var turn := _ease(_since(2), 0.45)
	var hat := _since(0) - 0.8
	_pose(_wizards[0], at, lerpf(PI / 2.0 + 0.2, 0.0, turn), lerpf(PI / 2.0 - 0.1, 0.25, turn), dt, 0.0, hat < 0.0)
	_wizards[0].hats[0].scale = Vector3.ONE * _pop(hat, 0.35)
	_wizards[0].visible = at.x < 40.0
	for i in range(1, 4):
		_pose(_wizards[i], HOMES[i], PI / 2.0, PI / 2.0 + (0.3 if i == 1 else -0.3) * (1.0 - turn) * (1.0 if i == 1 else -1.0) - turn * 0.7, dt, _hops(_since(2) - 0.4 - i * 0.15, 0.7), true)
	if _once("hat", hat):
		sound.emit("hat_on")
		_wizards[0].land()
		spells.sparks(_head(0), 10, Color("ffd15c"), 7.0, 0.3)
	if _once("go", _since(2) - 0.5):
		sound.emit("kick")
	if go > 0.0 and at.x < 25.0 and fposmod(_t, 0.12) < dt:
		spells.puffs(at + Vector3(-1.4, 0.4, 0), 2, 0.9, 3.0)
	if _once("name", _since(3)):
		sound.emit("award")


# --- the ending ---

func _ending() -> Array[Dictionary]:
	return [
		{"lines": ["The Recycler had eaten 4,012 hats.", "That is 4,011 too many."], "begin": _begin_burst, "run": _run_burst},
		{"lines": ["You took yours back.", "And a few more, for the trouble."], "begin": _begin_back, "run": _run_back},
		{"lines": ["Inside sat a small wizard with a very cold head.", "So you gave him a hat.", "The worst one."], "begin": _begin_gift, "run": _run_gift},
		{"lines": ["Everyone lived happily, hatted ever after.", "THE END", "(Until somebody recycles the sequel.)"], "begin": _begin_party, "run": _run_party},
	]


func _begin_burst() -> void:
	_recycler()
	_boss.last_pos = Vector3.ZERO
	_wizards.append(_tank(0, ui.look))
	_wizards[0].last_pos = Vector3(-7.5, 0, 3.5)
	_throw_out(Vector3(0, 4.0, 0))


func _run_burst(dt: float) -> void:
	var burst := _since(1) - 0.9
	_view(Vector3(-1.5, 3.4, 0), 24.0 + _ease(burst, 0.6) * 5.0, 14.0, _t * 1.5)
	var swell := clampf(_t / (_starts[1] + 0.9), 0.0, 1.0)
	_boss.visible = burst < 0.0
	if burst < 0.0:
		var wobble := sin(_time * (10.0 + swell * 25.0)) * swell
		_pose(_boss, Vector3(wobble * 0.25, 0, 0), PI / 2.0 + 0.4, PI / 2.0 + 0.2 + wobble * 0.3, dt, 0.0, _box_head, BIG * (1.0 + swell * swell * 0.22))
		_boss.tilt.scale += Vector3(0.12, -0.08, 0.12) * wobble
	_pose(_wizards[0], Vector3(-7.5, 0, 3.5) - Vector3(1.5, 0, 0) * _ease(_t - 2.0, 1.0), 0.3, atan2(-3.5, 7.5), dt, clampf(1.0 - burst / 0.5, 0.0, 1.0) if burst > 0.0 else 0.0)
	for i in 5:
		if _once("rumble%d" % i, _t - 0.5 - i * 0.5) and burst < 0.0:
			camera.shake(0.1 + i * 0.05)
			_boss.land()
			sound.emit("boss_step")
	if _once("burst", burst):
		camera.shake(0.9)
		sound.emit("boss_die")
		var blast: Array = Style.value("blast")
		for c in blast:
			spells.sparks(Vector3(0, 4, 0), 16, Color(c), 22.0, 0.9, 0.9)
		spells.puffs(Vector3(0, 3, 0), 14, 2.4, 10.0, 0.9)
		spells.flash(Vector3(0, 4, 0), Color(blast[0]), 6.0)
	_fly(burst)


func _begin_back() -> void:
	_four(9)
	_throw_out(Vector3(0, 9.0, 0))


## Hats fall onto the player's spare. The others already have theirs.
func _run_back(dt: float) -> void:
	var up := _ease(_since(1), 2.0)
	_view(Vector3(HOMES[0].x, 2.2 + up * 1.7, 0), 10.0 + up * 8.0, 8.0)
	_fly(9.0)
	for i in 4:
		_pose(_wizards[i], HOMES[i], PI / 2.0, PI / 2.0 - 0.1, dt, _hops(_since(1) - i * 0.3, 1.1 + i * 0.13) if i else 0.0)
		for h: Node3D in _stacks[i]:
			h.visible = i == 0
	for n in _stacks[0].size():
		var h: Node3D = _stacks[0][n]
		var rise: float = Looks.entry(_wizards[0].look, Looks.Part.HAT).rise if n == 0 else 0.5
		var landed: float = _since(1) - 0.3 - n * 0.2 if n else _since(0) - 0.9
		_drop_on(h, 0.96, landed, "pop" if n else "hat_on", sin(_time * 2.0 - n * 0.5) * 0.06, Vector3(-0.05, rise, 0))


## `since` it landed: before that it is still falling.
func _drop_on(h: Node3D, size: float, since: float, noise: String, lean: float, home: Vector3) -> void:
	h.visible = since > -0.35
	h.position = home + Vector3(0, maxf(0.0, -since) * 14.0, 0)
	h.rotation.z = lean + maxf(0.0, -since) * 2.0
	h.scale = Vector3.ONE * size
	if _once("drop%d" % h.get_instance_id(), since):
		_wizards[0].land()
		sound.emit(noise)


func _begin_gift() -> void:
	_throw_out(Vector3(0, 9, 0))
	for b in _bits:  # some room around the two
		if absf(b.to.x) < 5.0 and b.to.z > -3.0:
			b.node.hide()
			b.wait = 99.0
	_wizards.append(_tank(0, ui.look))
	_wizards[0].last_pos = Vector3(-3.0, 0, 0)
	_small = Node3D.new()
	_set.add_child(_small)
	_small.position = Vector3(1.6, 0.75, 0.2)
	_small.scale = Vector3.ONE * 1.3
	Shapes.put(_set, Shapes.box(Vector3(2.7, 0.8, 2.3), 0.05), Shapes.card(Style.colour("board"), 0.05, 0.0, true), Vector3(1.6, 0.4, 0.2), Vector3(0, 0.15, 0))
	var skin := Shapes.paint(Color("f4c9a0"), 0.04)
	Shapes.put(_small, Shapes.rod(0.6, 0.4, 0.5), Shapes.paint(Shapes.COLOURS[2].darkened(0.2)), Vector3(0, 0.25, 0))
	Shapes.put(_small, Shapes.ball(0.52), skin, Vector3(0, 0.8, 0))
	Shapes.put(_small, Shapes.ball(0.14), Shapes.paint(Color("7fb2e0"), 0.03), Vector3(0.54, 0.75, 0))  # a cold nose
	var face := Node3D.new()
	face.position.y = 0.25
	_small.add_child(face)
	LooksView.face(face, "moustache")
	for z in [-0.18, 0.18]:
		var e := Shapes.put(_small, Shapes.ball(0.15), Shapes.paint(Color.WHITE, 0.025), Vector3(0.42, 0.97, z))
		Shapes.put(e, Shapes.ball(0.075), Shapes.paint(Shapes.INK, 0.0), Vector3(0.1, 0.02, 0))
	_gift = Node3D.new()
	_small.add_child(_gift)
	var spinners: Array[Node3D] = []
	LooksView.hat(_gift, "egg", Color("ffd15c"), 1.0, spinners)


func _run_gift(dt: float) -> void:
	var near := _ease(_since(2), 0.4)
	_view(Vector3(-0.6, 1.5, 0).lerp(Vector3(1.6, 1.9, 0.2), near), lerpf(11.0, 6.0, near), 8.0)
	_fly(9.0)
	var throw_it := _since(1) - 0.7
	var k := clampf(throw_it / 0.6, 0.0, 1.0)
	_pose(_wizards[0], Vector3(-3.0, 0, 0), 0.7, 0.35 + near * 0.6, dt)
	var home := Vector3(-0.03, 1.24, 0)
	_gift.visible = throw_it > 0.0
	_gift.position = _small.to_local(_head(0)).lerp(home, k) + Vector3(0, sin(k * PI) * 1.6, 0)
	_gift.rotation = Vector3(0, 0, (1.0 - k) * 7.0 + sin(_time * 3.0) * 0.04)
	var shiver := sin(_time * 50.0) * 0.03 * (1.0 - _ease(throw_it - 0.6, 0.3))
	_small.position.x = 1.6 + shiver
	_small.rotation.y = -(PI / 2.0 - 0.15 + _ease(_since(1), 0.4) * (1.0 - near) * 0.9)  # towards the camera, or the player
	if _once("throw", throw_it):
		_wizards[0].kick()
		sound.emit("cast_1")
	if _once("on", throw_it - 0.6):
		sound.emit("hat_drop")
		spells.puffs(_small.position + Vector3(0, 1.7, 0), 3, 0.6, 3.0)
	_small.scale = Vector3(1.3, 1.3 - 0.35 * maxf(0.0, 1.0 - absf(throw_it - 0.68) / 0.12), 1.3)


func _begin_party() -> void:
	_begin_gift()
	for i in range(1, 4):
		_wizards.append(_tank(i, [[1, 1, 1, 0], [0, 2, 2, 1], [0, 5, 4, 2]][i - 1]))


func _run_party(dt: float) -> void:
	var back := _ease(_since(1) + 0.2, 0.9)
	_view(Vector3(1.4 - back * 0.9, 2.6 + back * 0.6, 0), 20.0 + back * 3.0, 9.0 + back * 3.0, sin(_time * 0.5) * 3.0)
	_fly(9.0)
	for i in 4:
		var at := Vector3([-5.6, -2.0, 5.2, 8.4][i], 0, [1.2, 0.2, 0.2, 1.2][i])
		_pose(_wizards[i], at, PI / 2.0 + sin(_time * 3.0 + i) * 0.5, PI / 2.0 + (_time * 5.0 if i % 2 else sin(_time * 4.0) * 0.8), dt, _hops(_t + i * 0.23, 0.92))
		_wizards[i].position.y *= 0.4  # low enough to leave the letters in view
	_gift.position = Vector3(-0.03, 1.24, 0)
	_small.position = Vector3(1.6, 0.75 + absf(sin(_time * 6.0)) * 0.5, 0.2)
	_small.rotation.y = -PI / 2.0 + sin(_time * 3.0) * 0.7
	if _once("letters", _since(1)):
		_the_end()
		sound.emit("council")
	if _once("knock", _since(2) - 0.9):
		_letters[-1].knock(22.0)
		sound.emit("letter_hit")
	if fposmod(_t, 0.8) < dt:
		var c := randi() % 4
		spells.sparks(Vector3([-9.0, 9.0][c % 2], 5.0, -1.0), 9, Shapes.COLOURS[c], 15.0, 0.5, 1.2)


func _the_end() -> void:
	var x := 0.0
	var wait := 0.0
	for c in "THE END":
		if c == " ":
			x += 1.3
			continue
		var l := TitleLetter.new(c, 3.0, Shapes.COLOURS[_letters.size() % 4], wait)
		_set.add_child(l)
		l.position = Vector3(x + l.wide / 2.0, 2.6, -4.5)
		l.slammed.connect(func():
			camera.shake(0.15)
			sound.emit("letter_fall"))
		x += l.wide + 0.12
		wait += 0.09
		_letters.append(l)
	for l in _letters:
		l.position.x -= x / 2.0 - 0.7
	Shapes.put(_set, Shapes.box(Vector3(x + 1.5, 2.55, 3.0), 0.05), Shapes.card(Style.colour("board"), 0.0, 0.0, true), Vector3(0.7, 1.28, -5.4))
