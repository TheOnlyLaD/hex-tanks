extends Node
## Saves pictures of the title screen: while the letters rise, at rest, and after some clicks on them.
## godot --path . --fixed-fps 60 res://tests/title_shots.tscn -- <folder> [name rows, such as TREADFUL/MAGIC]
## Needs --fixed-fps: drawing is off between pictures.

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args else "user://"
	seed(5)
	if args.size() > 1:
		GameName.rows.assign(args[1].split("/"))
	var game: Node = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	game.ui.menu.show_learn()
	await _shot(folder, "rise", 50)
	await _shot(folder, "rest", 190)
	for i in [1, 4, 6]:
		var l: TitleLetter = game.title.letters[i % game.title.letters.size()]
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = game.camera.unproject_position(l.middle())
		e.global_position = e.position
		get_viewport().push_input(e, true)
		await _frames(12)
	await _shot(folder, "click", 24)
	await _shot(folder, "knocked", 22)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(folder: String, shot_name: String, wait: int) -> void:
	RenderingServer.render_loop_enabled = false
	await _frames(wait)
	RenderingServer.render_loop_enabled = true
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(shot_name + ".png"))
	RenderingServer.render_loop_enabled = false
	print("saved ", shot_name)
