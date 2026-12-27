extends Node
## Saves pictures of the solo adventure's intro and ending, two for every line.
## godot --path . --fixed-fps 60 res://tests/story_shots.tscn -- <folder> [intro or ending] [shot number]
## Needs --fixed-fps: drawing is off between pictures.

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args else "user://"
	var only := int(args[2]) if args.size() > 2 else -1
	seed(5)
	var game: Node = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for kind: String in ([args[1]] if args.size() > 1 else ["intro", "ending"]):
		var over := [false]
		game.tell(kind, func(): over[0] = true, true)
		var line := Vector2i(-1, -1)
		var wait := 0.0
		var left := 0
		RenderingServer.render_loop_enabled = false
		while not over[0]:
			await get_tree().process_frame
			if over[0]:
				break
			var now := Vector2i(game.story.shot, game.story._line)
			if only >= 0 and now.x != only:
				game.story.next()
				continue
			if now != line:
				line = now
				left = 2
				wait = 1.2
			wait -= 1.0 / 60.0
			if left and wait <= 0.0:
				left -= 1
				wait = 0.9
				RenderingServer.render_loop_enabled = true
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(folder.path_join("%s-%d-%d-%d.png" % [kind, now.x, now.y, 2 - left]))
				RenderingServer.render_loop_enabled = false
	get_tree().quit()
