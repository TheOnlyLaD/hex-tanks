extends Node
## Plays the practice round in the real game with real key and mouse events, and saves a picture of each part.
## godot --path . --fixed-fps 60 res://tests/lesson_shots.tscn -- <folder>

var game: Node
var folder := "user://"
var began := 0.0
var clock := 0.0             # game seconds


func _process(dt: float) -> void:
	clock += dt


func _ready() -> void:
	# Nothing is drawn between pictures, which is far quicker without a graphics card. It needs --fixed-fps,
	# and must go if the game ever uses GPU particles.
	RenderingServer.render_loop_enabled = false
	if OS.get_cmdline_user_args():
		folder = OS.get_cmdline_user_args()[0]
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	game.ui.learned = false
	game.ui.menu.show_learn()
	await _wait(1.5)
	await _shot("0-title")
	await _press_button(game.ui.menu._learn)
	var sim: LessonSim = game.sim
	began = clock
	await _wait(0.7)
	await _shot("1-drive")
	while sim.part == LessonSim.Part.DRIVE:
		_steer(sim, sim.ring if sim.ring != Vector2.INF else sim.you.pos)
		await get_tree().process_frame
	_steer(sim, sim.you.pos)
	await _wait(0.7)
	await _shot("2-cast")
	await _shoot_all(sim, LessonSim.Part.CAST)
	while not sim.frozen:
		await get_tree().process_frame
	await _wait(0.3)
	await _shot("3-ward")
	await _tap(KEY_SPACE)
	await _until_part(sim, LessonSim.Part.HOP)
	await _wait(0.5)
	await _shot("4-hop")
	while sim.part == LessonSim.Part.HOP:
		if sim.rest < 0.0 and sim.you.air <= 0.0 and sim.you.pos.y < 543.0:
			var to := Vector2(640, 480)
			_steer(sim, to if sim.you.pos.distance_to(to) > 25.0 else Vector2(sim.you.pos.x, 700))
			if sim.you.pos.distance_to(to) < 40.0:
				await _tap(KEY_SHIFT)
		await get_tree().process_frame
	_steer(sim, sim.you.pos)
	await _wait(1.0)
	await _shot("5-pick")
	await _tap(KEY_1)
	await _until_part(sim, LessonSim.Part.TRY)
	await _wait(0.5)
	await _shot("6-try")
	await _shoot_all(sim, LessonSim.Part.TRY)
	print("took %.1f s" % (clock - began))
	await _wait(0.8)
	await _shot("7-done")
	print("learned ", game.ui.learned)
	for b: Button in find_children("*", "Button", true, false):
		if b.text == "Main menu" and b.is_visible_in_tree():
			await _press_button(b)
			break
	await _wait(1.0)
	await _shot("8-title-after")
	var left := get_tree().root.find_children("*", "LessonCoach", true, false).size()
	print("back at the title ", game.mode == "menu", ", lesson gone ", left == 0)
	game._practice("Tester")
	await _wait(0.6)
	print("normal practice shows scores ", game.ui.hud._chips.visible)
	get_tree().quit()


func _shoot_all(sim: LessonSim, part: int) -> void:
	while sim.part == part:
		for d in sim.dummies:
			if d.alive:
				var at: Vector2 = game.camera.unproject_position(Shapes.at(d.pos.x, d.pos.y, 0.8))
				get_viewport().warp_mouse(at)
				var move := InputEventMouseMotion.new()
				move.position = at
				Input.parse_input_event(move)
				await get_tree().process_frame
				await _click(at)
				break
		await _wait(0.1)


func _until_part(sim: LessonSim, part: int) -> void:
	while sim.part != part:
		await get_tree().process_frame


func _steer(sim: LessonSim, to: Vector2) -> void:
	var d := to - sim.you.pos
	for k in [[KEY_D, d.x > 12.0], [KEY_A, d.x < -12.0], [KEY_S, d.y > 12.0], [KEY_W, d.y < -12.0]]:
		if Input.is_physical_key_pressed(k[0]) != k[1]:
			_key(k[0], k[1])


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(0.06)
	_key(code, false)


func _press_button(b: Button) -> void:
	await _click(b.get_global_rect().get_center())
	await get_tree().process_frame


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(shot_name + ".png"))
	RenderingServer.render_loop_enabled = false
