extends Node
## Plays the solo adventure in the real game with a bot in the player's seat, and saves pictures of what it meets.
## godot --path . --fixed-fps 60 res://tests/quest_shots.tscn -- <folder> [chapter to begin in, 1 to 5]
## Without a folder it saves nothing and only checks that a run goes from start to end. Uses the saved run: give it a fresh HOME.

var game: Node
var folder := ""
var count := {}


func _ready() -> void:
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps, see lesson_shots.gd
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args else ""
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await _wait(0.5)
	await _shot("title")
	game.ui.options.bots = 0
	game._quest("Tester", true)
	await _wait(3.0)
	await _shot("intro")
	if game.story:
		game.story.skip()
	await _wait(0.2)
	var sim: QuestSim = game.sim
	_take_over(sim)
	if args.size() > 1:
		_skip_to(sim, int(args[1]) - 1)
	var turn := -1
	var battle_t := 0.0
	while not sim.at in ["won", "lost"]:
		await get_tree().process_frame
		if sim.turn != turn:
			turn = sim.turn
			battle_t = 0.0
			await _wait(1.6 if sim.at == "battle" else 0.9)
			await _shot(sim.at if sim.at != "battle" else sim.stop + "-intro")
			if sim.at != "battle":
				var k := sim.bot_choice()
				if game.ui.has_signal("quest_chosen"):
					game.ui.emit_signal("quest_chosen", k)
				else:
					sim.pick(k)
		elif sim.at == "battle":
			battle_t += get_process_delta_time()
			if battle_t > 5.0 and battle_t < 5.02:
				await _shot(sim.stop)
			if battle_t > 200.0:
				print("WRONG a battle doesn't end: map ", sim.map)
				get_tree().quit(1)
				return
	await _wait(3.0)
	if game.story:
		await _shot("ending")
		game.story.skip()
	await _wait(1.5)
	await _shot(sim.at)
	print("ok    the run ended: ", sim.at, " after ", sim.run.battles, " battles, in chapter ", sim.run.chapter + 1)
	print("ok    " if Quest.saved().is_empty() else "WRONG ", "a finished run isn't kept")
	game._to_menu("")
	game._quest("Tester", false)
	await _wait(0.5)
	while not game.sim is QuestSim:
		await _wait(1.0)
	game.sim.pick(0)
	await _wait(0.2)
	game._to_menu("")
	var there := not Quest.saved().is_empty()
	game._quest("Tester", false)
	await _wait(0.2)
	var on: bool = game.sim is QuestSim and game.sim.at == "map"
	print("ok    " if there and on else "WRONG ", "leaving and coming back goes on at the map")
	get_tree().quit(0 if there and on else 1)


## A bot drives. The game keeps sending "me" the keyboard, so the tank answers to another name.
func _take_over(sim: QuestSim) -> void:
	sim.you.id = "auto"
	sim.you.bot = true
	sim.you.skill = 2


## Begins in a later chapter, with as many upgrades as one would have by then.
func _skip_to(sim: QuestSim, chapter: int) -> void:
	sim.run.chapter = chapter
	for i in chapter * 3:
		sim.run.cards.append(Cards.LIST[sim._draw([["spell", "part"].pick_random()], [])[0]].id)
	sim.run.finds = ["teapot", "loaf", "domino", "glasses"].slice(0, chapter)
	sim._load_out()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	if folder == "":
		return
	count[name] = count.get(name, 0) + 1
	if count[name] > 2:
		return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s-%d.jpg" % [folder, name, count[name]], 0.85)
	RenderingServer.render_loop_enabled = false
