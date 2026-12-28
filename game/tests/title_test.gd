extends Node
## The title scene: letters fall when clicked and get up again, and it leaves nothing behind when a game starts.
## godot --headless --path . --fixed-fps 60 res://tests/title_test.tscn

var bad := 0
var game: Node


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(200)
	var stage: TitleStage = game.title
	check("every letter of the name is there", stage.letters.size() == "".join(GameName.rows).replace(" ", "").length())
	check("they stand up", stage.letters.all(func(l): return absf(l.rotation.x) < 0.5))
	for l: TitleLetter in stage.letters:
		var at: Vector2 = game.camera.unproject_position(l.middle())
		check("the mouse finds a letter", stage.letter_at(at) == l and at.x > TitleStage.MENU_WIDE - 20.0)
	var ui: Ui = game.ui
	for pad in [true, false]:
		ui.pad.active = pad
		ui._name_keys()
		await frames(5)
		check("the box leaves the name free with a %s (%d)" % ["controller" if pad else "mouse", box_end()], box_end() <= TitleStage.MENU_WIDE)
	ui.show_way_back("Back to Maximilian's game", "Host it myself")
	await frames(5)
	check("and with an unfinished match (%d)" % box_end(), box_end() <= TitleStage.MENU_WIDE)
	ui.show_way_back("")
	var one: TitleLetter = stage.letters[-1]
	var fell := [0]
	one.slammed.connect(func(): fell[0] += 1)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = game.camera.unproject_position(one.middle())
	e.global_position = e.position
	get_viewport().push_input(e, true)
	await frames(80)
	check("a click knocks it over", fell[0] > 0)
	await frames(300)
	for i in 3:
		game._practice("Tester")
		await frames(5)
		check("a game takes the title away", not is_instance_valid(stage) and game.title == null and lights() == 1)
		check("and shows its tanks", game.tanks.size() == 3)
		check("and the camera looks at the arena", not game.camera._held)
		game._to_menu("")
		await frames(5)
		stage = game.title
		check("and back", stage != null and game.tanks.is_empty() and lights() == 1)
	print("title: ", "all fine" if bad == 0 else "%d WRONG" % bad)
	get_tree().quit(mini(bad, 1))


## How many skies the arena has. The preview on "Your tank" has one too, in a world of its own.
func lights() -> int:
	return game.find_children("*", "WorldEnvironment", true, false).filter(func(w): return w.get_viewport() == get_viewport()).size()


## Where the box on the left of the title ends.
func box_end() -> float:
	var box: Control = game.ui.menu._form
	while not box is PanelContainer:
		box = box.get_parent()
	return box.get_global_rect().end.x
