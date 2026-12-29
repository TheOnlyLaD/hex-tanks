extends Node
## A controller in the hands of a monkey: presses anything on every screen of the real game, for as long as you like. Looks for screens
## where nothing is highlighted, buttons that the D-pad can't get to, and script errors. A freeze shows as a test that never ends.
## Uses its own settings files only if HOME is a fresh folder. Nothing leaves this computer.
##   HOME=$(mktemp -d) godot --headless --fixed-fps 60 --path . res://tests/pad_walk.tscn -- --router=none [seed] [presses]

const PAD := 1
const BUTTONS: Array[JoyButton] = [JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
	JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_BACK, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]

var game: Node
var ui: Ui
var bad := {}
var seen := {}
var last := []
var idle := 0


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	seed(int(args[0]) if args else 1)
	var presses := int(args[1]) if args.size() > 1 else 600
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	ui = game.ui
	game.net.plugged = false  # whatever address it types, nothing is sent
	for c in ui.quit_pressed.get_connections():
		ui.quit_pressed.disconnect(c.callable)
	await _frames(30)
	for i in presses:
		await _press()
		_look()
		if i % 40 == 39:
			_hurry()
		if i % 90 == 0:
			_jump()
			await _frames(randi_range(2, 80))
	for k in bad:
		print("WRONG %s: %d times, first %s" % [k, bad[k][0], bad[k][1]])
	print("screens seen: ", seen)
	print("%d wrong" % bad.size())
	get_tree().quit(1 if bad else 0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _press() -> void:
	var b: JoyButton = BUTTONS.pick_random()
	last.append(b)
	last = last.slice(-6)
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = PAD
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(randi_range(1, 4))
	if randf() < 0.1:  # puts it down and takes the mouse for a moment
		var m := InputEventMouseMotion.new()
		m.relative = Vector2(20, 0)
		Input.parse_input_event(m)
		await _frames(2)
	if randf() < 0.3:
		await _frames(randi_range(10, 60))


## Somewhere else at once, or the monkey would spend its life in the first match it finds.
func _jump() -> void:
	var where := randi() % 7
	last.append("jump %d" % where)
	ui.learned = randf() < 0.7
	if randf() < 0.3:
		ui.options.set_theme(Style.OFFERED.pick_random())
	match where:
		0: game._to_menu("")
		1:
			game._to_menu("")
			ui.sheets.pick_random().open()
		2: game._alone("Tester")
		3: game._host("Tester")
		4:
			game._to_menu("")
			game._quest("Tester", randf() < 0.5)
		5, 6:
			game._alone("Tester")
			var s: Sim = game.sim
			s.set_mode(randi() % Modes.LIST.size())
			s.target = 1
			while s.tanks.size() < 4:
				s.add("bot%d" % randi(), "Bot", true)
			game._start()


## Matches take too long to wait for.
func _hurry() -> void:
	var s: Sim = game.sim
	if not s or s.ph != Sim.Ph.FIGHT or randf() < 0.3:
		return
	var best: Sim.Tank = s.tanks.pick_random()
	if Modes.hat_mode(s.mode):
		best.worn = Modes.HAT.hold
	elif Modes.ball_mode(s.mode):
		for p in s.tanks:
			p.spills = 0 if p == best else Modes.BALL.spills
	elif not s is LessonSim:
		for p in s.tanks:
			if p != best and not s.mates(p, best):
				for i in 9:
					p.bubble = false
					s._hurt(p, 9999.0, best)


func _fail(what: String, detail: String) -> void:
	if not bad.has(what):
		bad[what] = [0, "%s, after %s" % [detail, last]]
	bad[what][0] += 1


func _name(c: Node) -> String:
	return "nothing" if not c else c.get_script().resource_path.get_file().get_basename() if c.get_script() else str(c.name)


func _says(c: Control) -> String:
	return c.text if c is Button else c.get_class()


func _look() -> void:
	if not ui.pad.active:
		return
	ui.pad._look()
	var now: Control = ui.pad.screen()
	var what := _name(now)
	seen[what] = seen.get(what, 0) + 1
	if not now:
		return
	var all: Array = ui.pad._choices()
	idle = idle + 1 if all.is_empty() and not game.story else 0  # the story listens to the controller itself
	if all.is_empty():
		if idle == 12:  # longer than any of them takes to go on
			_fail("%s has nothing to press" % what, "")
		return
	if now == ui.lobby and not ui.pad._focus():
		return
	if not ui.pad._focus():
		_fail("nothing is highlighted on %s" % what, "")
		return
	var found := [ui.pad._focus()]
	for c in found:
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Control = null if c is UiSlider and d.x else ui.pad.beside(c, d)
			if next and not next in found:
				found.append(next)
	for c in all:
		if not c in found:
			_fail("the D-pad can't get to \"%s\" on %s" % [_says(c), what], "from \"%s\"" % _says(found[0]))
