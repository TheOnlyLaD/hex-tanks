extends Node
## The solo adventure's story: it plays to the end by itself, can be skipped and stepped through, survives another art
## style, and gives everything back afterwards.
## godot --headless --path . --fixed-fps 60 res://tests/story_test.tscn

var bad := 0
var game: Node
var ends := 0


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		get_viewport().push_input(e, true)


func worlds() -> int:
	return get_tree().root.find_children("*", "WorldEnvironment", true, false).size()


func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Story.SEEN))
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(5)
	var before := worlds()
	var ended := func(): ends += 1

	game.tell("intro", ended)
	await frames(3)
	check("the intro takes the title's place", game.story != null and game.title == null and not game.ui.visible and worlds() == before)
	var lines := {}
	var t := 0
	while ends == 0 and t < 60 * 90:
		lines[game.story._strip.text] = true
		await frames(1)
		t += 1
	print("      intro: %.0f seconds" % (t / 60.0))
	check("it ends by itself within 50 seconds, once", ends == 1 and t < 60 * 50)
	check("with every line shown", lines.size() == 13)
	await frames(3)
	check("the title and the menu are back", game.story == null and game.title != null and game.ui.visible and worlds() == before)
	game.tell("intro", ended)
	check("the second time it goes straight on", ends == 2 and game.story == null)
	game.tell("intro", ended, true)
	await frames(30)
	check("unless asked for", game.story != null)
	key(KEY_SPACE)
	await frames(2)
	check("Space shows the next line", game.story.shot == 0 and game.story._line == 1)
	key(KEY_SPACE)
	await frames(2)
	check("and then the next shot", game.story.shot == 1 and game.story._line == 0)
	key(KEY_ESCAPE)
	await frames(2)
	check("Escape skips it all", ends == 3 and game.story == null)

	# in the middle of a match, as after the last boss
	game._alone("Tester")
	var sim: Sim = game.sim
	sim.start_match()
	while sim.ph != Sim.Ph.FIGHT:
		await frames(1)
	await frames(30)
	var was := sim.t
	game.tell("ending", ended)
	await frames(60)
	check("the match waits during the ending", sim.t == was and game.tanks.is_empty())
	game.ui.options.set_theme("ink") if game.ui.options.has_method("set_theme") else game._restyle()
	await frames(5)
	print("      worlds ", before, " ", worlds())
	check("another art style keeps the story going", game.story != null and game.title == null and worlds() == before)
	t = 0
	while ends == 3 and t < 60 * 90:
		await frames(1)
		t += 1
	print("      ending: %.0f seconds" % (t / 60.0))
	check("the ending ends too", ends == 4 and t < 60 * 50)
	await frames(10)
	check("and the match goes on", game.story == null and sim.t > was and sim.t < was + 1.0 and game.tanks.size() == 3 and game.ui.visible and worlds() == before)
	game.tell("ending", ended)
	await frames(5)
	for i in 30:
		if game.story:
			game.story.next()
			await frames(1)
	check("clicking through it works", ends == 5 and game.story == null)
	game.tell("ending", ended)
	await frames(5)
	game._to_menu("")
	await frames(3)
	check("leaving for the menu stops it without going on", ends == 5 and game.story == null and game.title != null and worlds() == before)
	print("%d problems" % bad)
	get_tree().quit(1 if bad else 0)
