extends Node
## Plays the real game with a pretend controller, and checks the settings. Uses its own settings files only if HOME is a fresh folder:
## HOME=$(mktemp -d) godot --headless --path . res://tests/pad_test.tscn [-- <folder for screenshots>]

const PAD := 1   ## not the first one, because Windows doesn't always start counting at 0

var game: Node
var ui: Ui
var folder := ""
var bad := 0


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func button(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = PAD
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.07)


func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = PAD
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	await wait(0.07)


func on() -> String:
	var c := get_viewport().gui_get_focus_owner()
	return "" if not c else (c.text if c is Button else c.get_class())


func shot(what: String) -> void:
	if folder:
		await wait(0.3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, what])


func _ready() -> void:
	if OS.get_cmdline_user_args():
		folder = OS.get_cmdline_user_args()[0]
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	ui = game.ui
	await wait(0.4)

	# title
	check("nothing is highlighted before a controller is used", on() == "")
	await shot("title-keys")
	await button(JOY_BUTTON_DPAD_DOWN)
	check("the first press wakes the controller", ui.pad.active and ui.pad.device == PAD)
	check("the title starts on a button (%s)" % on(), on() != "")
	check("the controls line names the controller's buttons", "Left stick" in ui.settings._keys.text)
	await shot("title-pad")
	ui.menu._name.text = ""
	ui.pad._take(ui.menu._name)
	await button(JOY_BUTTON_A)
	check("A on a text box opens the letters", ui.keys.visible)
	await button(JOY_BUTTON_DPAD_RIGHT)
	await button(JOY_BUTTON_A)
	await button(JOY_BUTTON_DPAD_DOWN)
	await button(JOY_BUTTON_A)
	check("letters land in the name (%s)" % ui.menu._name.text, ui.menu._name.text == "Bk")
	await button(JOY_BUTTON_X)
	check("X deletes", ui.menu._name.text == "B")
	await shot("letters")
	await button(JOY_BUTTON_B)
	check("B closes the letters and returns to the box", not ui.keys.visible and get_viewport().gui_get_focus_owner() == ui.menu._name)
	ui.join.open()
	await wait(0.1)
	ui.pad._take(ui.join._address)
	await button(JOY_BUTTON_A)
	check("the address gets digits to pick from", ui.keys.visible and ui.keys._grid.get_child_count() == 12)
	await button(JOY_BUTTON_A)
	check("and they land in it (%s)" % ui.join._address.text, ui.join._address.text == "1")
	await button(JOY_BUTTON_B)
	ui.join._address.text = ""
	ui.join.check()
	ui.join.close()
	await wait(0.1)

	# settings
	var gone := []
	ui.pad._take(ui.menu._learn)
	for i in 12:  # reachable by hand from the middle of the sheet
		if on() == "Settings":
			break
		await button(JOY_BUTTON_DPAD_RIGHT if i % 2 == 0 else JOY_BUTTON_DPAD_UP)
	check("Settings can be reached from the title (%s)" % on(), on() == "Settings")
	await button(JOY_BUTTON_A)
	check("and opens", ui.settings.visible and get_viewport().gui_get_focus_owner() == ui.settings._music)
	for i in 10:
		await button(JOY_BUTTON_DPAD_LEFT)
	var bus := AudioServer.get_bus_index("Music")
	check("the music slider moves (%.2f) and turns the music down (%.1f dB)" % [ui.options.music, AudioServer.get_bus_volume_db(bus)], is_equal_approx(ui.options.music, 0.5) and absf(AudioServer.get_bus_volume_db(bus) + 12.04) < 0.1)
	check("sound effects stay as they were", AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Sfx")) == 0.0)
	await axis(JOY_AXIS_LEFT_Y, 1.0)
	await axis(JOY_AXIS_LEFT_Y, 0.0)
	check("the stick moves the highlight too", get_viewport().gui_get_focus_owner() == ui.settings._sound)
	await shot("settings")
	ui.options.set_graphics(0)
	await wait(0.1)
	var world := get_viewport().find_world_3d().environment
	check("Low is applied", get_viewport().scaling_3d_scale < 0.7 and not world.ssao_enabled and get_viewport().msaa_3d == Viewport.MSAA_DISABLED)
	await shot("low")
	ui.options.set_graphics(2)
	check("High brings the style's own light back", get_viewport().scaling_3d_scale == 1.0 and world.ssao_enabled == world.get_meta("contact"))
	ui.options.set_graphics(1)
	await wait(0.6)
	var again := Options.new()
	check("settings are remembered", is_equal_approx(again.music, 0.5) and again.graphics == 1)
	again.free()
	await button(JOY_BUTTON_B)
	check("B closes the settings", not ui.settings.visible)
	for b: Button in ui.menu.find_children("*", "Button", true, false):
		if b.text == "Settings":
			ui.pad._take(b)
	await button(JOY_BUTTON_DPAD_LEFT)
	check("Your tank is next to it (%s)" % on(), on() == "Your tank")
	await button(JOY_BUTTON_A)
	check("and opens too", ui.garage.visible)
	var hat: int = ui.look[0]
	ui.pad._take(ui.garage.find_children("*", "Button", true, false)[1])
	await button(JOY_BUTTON_A)
	check("A puts on the next hat", ui.look[0] == hat + 1)
	await shot("looks")
	await button(JOY_BUTTON_B)
	check("B closes it", not ui.garage.visible)

	# achievements
	ui.trophies.open()
	await wait(0.1)
	for i in 8:
		if on() == ">":
			break
		await button(JOY_BUTTON_DPAD_DOWN if i == 0 else JOY_BUTTON_DPAD_LEFT)
	await button(JOY_BUTTON_A)
	check("the pages turn with a controller", ui.trophies._where.text.begins_with("Page 2 of "))
	await button(JOY_BUTTON_B)
	check("and B closes them", not ui.trophies.visible)

	# every sheet is the same: title at the top left, Back at the bottom left, B closes
	for sheet in ui.sheets:
		sheet.open()
		await wait(0.1)
		var area := (sheet.body.get_parent().get_parent() as Control).get_global_rect()
		var back: Button = sheet.find_children("*", "Button", true, false).filter(func(b): return b.text == "Back")[0]
		var at := back.get_global_rect()
		check("%s: Back is at the bottom left, and everything fits %s %s" % [sheet.get_script().get_global_name(), area, at],
			at.position.x - area.position.x < 40.0 and area.end.y - at.end.y < 40.0 and area.size.x <= 1264.0 and area.size.y <= 704.0)
		check("the highlight is on it", ui.pad.screen() == sheet and on() != "")
		await button(JOY_BUTTON_B)
		check("B closes it", not sheet.visible)

	# a match
	ui.pad._take(ui.menu._learn)
	game._practice("Tester")
	var sim: Sim = game.sim
	await wait(0.2)
	check("nothing keeps the highlight while driving", on() == "" and ui.pad.screen() == null)
	while sim.ph != Sim.Ph.FIGHT:
		await wait(0.1)
	for t in sim.tanks:
		t.s.max = 9000.0
		t.hp = 9000.0
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = PAD
		e.button_index = JOY_BUTTON_BACK
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.1)
		check("holding %s looks up the cards" % ui.key_names.peek if down else "letting go puts them away", ui.peek.visible == down)
	check("a new arena keeps the graphics level", not get_viewport().find_world_3d().environment.ssao_enabled)
	var me := sim.find("me")
	await axis(JOY_AXIS_LEFT_X, 1.0)
	check("the left stick drives", me.move.x > 0.9)
	check("and points the turret until the right stick is used", absf(angle_difference(me.aim, 0.0)) < 0.1)
	await axis(JOY_AXIS_LEFT_X, 0.0)
	await axis(JOY_AXIS_RIGHT_Y, -1.0)
	await axis(JOY_AXIS_RIGHT_Y, 0.0)
	check("the right stick aims, and stays where it was left", absf(angle_difference(me.aim, -PI / 2.0)) < 0.1)
	await shot("aim")
	var before := [game._shots, game._hops, game._wards, game._taunts]
	await axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	check("the right trigger casts", game._shots == before[0] + 1 and game._controls().fire)
	await axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await button(JOY_BUTTON_A)
	check("the left trigger and A hop", game._hops == before[1] + 2)
	check("the record of the player counts along", ui.record.count("hops") >= 1 and ui.record.count("casts") >= 1)
	await button(JOY_BUTTON_B)
	await button(JOY_BUTTON_LEFT_SHOULDER)
	check("B and LB ward", game._wards == before[2] + 2)
	await button(JOY_BUTTON_DPAD_UP)
	check("the D-pad taunts", game._taunts == before[3] + 1)

	# the menu during a match
	before = [game._shots, game._hops, game._wards, game._taunts]
	await button(JOY_BUTTON_START)
	check("Start opens the menu (%s)" % on(), ui.pause.visible and on() == "Keep playing")
	await axis(JOY_AXIS_LEFT_X, 1.0)
	await axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	check("the tank ignores the controller meanwhile", game._controls().move == Vector2.ZERO and not game._controls().fire)
	await axis(JOY_AXIS_LEFT_X, 0.0)
	await axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await button(JOY_BUTTON_DPAD_DOWN)
	await shot("pause")
	await button(JOY_BUTTON_A)
	check("settings open during a match", ui.settings.visible and ui.wants_keyboard())
	await button(JOY_BUTTON_B)
	check("B goes back one step", ui.pause.visible and not ui.settings.visible)
	await button(JOY_BUTTON_B)
	check("and again to the game, without hopping or warding", not ui.pause.visible and [game._shots, game._hops, game._wards, game._taunts] == before)

	# cards
	sim.winner = 1
	sim._start_draft()
	await axis(JOY_AXIS_LEFT_X, 1.0)
	var first := get_viewport().gui_get_focus_owner()
	check("a card is highlighted", first is UiCard)
	await button(JOY_BUTTON_A)
	check("A in the first moment picks nothing", me.pick < 0)
	await wait(0.8)
	check("a stick still held from driving doesn't move the highlight", get_viewport().gui_get_focus_owner() == first)
	await axis(JOY_AXIS_LEFT_X, 0.0)
	await button(JOY_BUTTON_DPAD_RIGHT)
	check("the D-pad moves to the next card", get_viewport().gui_get_focus_owner() is UiCard and get_viewport().gui_get_focus_owner() != first)
	await shot("cards")
	await button(JOY_BUTTON_A)
	await wait(0.1)
	check("A picks it", me.pick == 1)
	for t in sim.tanks:
		if t.pick < 0:
			sim.choose(t, 0)
	await wait(1.6)
	check("Ready names the button (%s)" % ui.ready_button.text, ui.ready_button.visible and "(A)" in ui.ready_button.text)
	await shot("table")
	check("More time too (%s)" % ui.more_button.text, ui.more_button.visible and "(X)" in ui.more_button.text)
	await button(JOY_BUTTON_X)
	await wait(0.1)
	check("X asks for it", me.more and not me.ready and not ui.more_button.visible)
	await button(JOY_BUTTON_A)
	check("A says ready", ui.draft._ready_sent)

	# throwing out a house rule instead of making one
	sim.rules = [Cards.at("meteor"), Cards.at("swap")]
	sim.round_no += 1
	sim.winner = 0
	sim._start_draft()
	await wait(1.0)
	check("a new rule is highlighted first (%s)" % on(), get_viewport().gui_get_focus_owner() is UiCard)
	await button(JOY_BUTTON_DPAD_DOWN)
	check("down from there are the rules to throw out (%s)" % on(), on() in ["Meteor Shower", "Musical Tanks"])
	check("and it says what that one does", ui.draft._sub.text.begins_with("Throw out %s: " % on()))
	await shot("throw_out")
	await button(JOY_BUTTON_DPAD_UP)
	check("up are the new ones again", get_viewport().gui_get_focus_owner() is UiCard)
	await button(JOY_BUTTON_DPAD_DOWN)
	await button(JOY_BUTTON_A)
	await wait(0.1)
	check("A throws it out", me.pick >= 3 and sim.rules.size() == 1)
	sim.rules = []

	# awards
	sim.winner = 0
	sim.ph = Sim.Ph.WIN
	sim.tm = 99.0
	await wait(0.2)
	await button(JOY_BUTTON_A)
	check("a stray A doesn't leave the awards", sim.ph == Sim.Ph.WIN)
	await wait(0.8)
	check("the awards highlight a button (%s)" % on(), on() != "")
	await shot("awards")

	# lobby
	sim.to_lobby()
	await wait(0.3)
	check("in the lobby the tank keeps the controller", on() == "")
	var hops: int = game._hops
	await button(JOY_BUTTON_A)
	check("so A hops", game._hops == hops + 1)
	await button(JOY_BUTTON_DPAD_DOWN)
	check("until the D-pad picks a button (%s)" % on(), on() != "")
	await shot("lobby")
	await button(JOY_BUTTON_B)
	check("and B goes back to driving", on() == "")

	# the adventure's screens
	var got := []
	ui.quest_chosen.connect(func(k): got.append(k))
	var view := {"at": "map", "chapters": [{"name": "The Craft Table", "place": "craft", "boss": "King Cardboard"}], "chapter": 0,
		"stops": [["fight", "rest", "treasure"], ["boss"]], "taken": [], "hearts": 3, "max_hearts": 3, "cards": [], "finds": []}
	ui.show_quest(view)
	await wait(0.9)
	await button(JOY_BUTTON_DPAD_DOWN)
	check("the controller moves between the ways on the map", ui.quest._trail._buttons[1].has_focus())
	await shot("quest-map")
	await button(JOY_BUTTON_A)
	await wait(0.8)
	check("A drives there", got == [1])
	view.merge({"at": "cards", "offer": [Cards.at("boom"), Cards.at("bless"), Cards.at("boomer")]}, true)
	ui.show_quest(view)
	await wait(0.9)
	await button(JOY_BUTTON_DPAD_RIGHT)
	await button(JOY_BUTTON_A)
	await wait(0.8)
	check("and picks a card (%s)" % [got], got.size() == 2 and got[1] in [1, 2])
	ui.show_quest({})

	# the practice round
	game._learn("Tester")
	await wait(0.3)
	check("the practice round leaves the controller to the tank", ui.pad.screen() == null)
	await shot("lesson")
	game.sim.part = LessonSim.Part.DONE
	await wait(0.3)
	await button(JOY_BUTTON_A)
	check("a stray A doesn't leave its last sheet", game.sim is LessonSim)
	await shot("lesson-end")
	await wait(0.5)
	check("which can be used with the controller (%s)" % on(), on() == "Play with bots")
	await button(JOY_BUTTON_A)
	await wait(0.2)
	check("A starts a match from it", not game.sim is LessonSim and ui.pad.screen() == null)

	# buttons that are made again while they are highlighted, such as the players in a lobby
	for i in 3:
		var row := UiLook.button(ui, "row", func(): pass, "", false)
		ui.menu.add_child(row)
		ui.pad._take(row)
		row.free()
	ui.pad._leave()  # this once never came back
	check("leaving a screen whose buttons are gone", ui.pad._lent.is_empty())

	# back to mouse and keyboard
	await button(JOY_BUTTON_START)
	var held := get_viewport().gui_get_focus_owner()
	var e := InputEventKey.new()
	e.keycode = KEY_W
	e.physical_keycode = KEY_W
	e.pressed = true
	Input.parse_input_event(e)
	await wait(0.1)
	check("a key hands over to the keyboard", not ui.pad.active and on() == "" and held.focus_mode == Control.FOCUS_NONE and ui.key_names.ward == "Space")
	print("All good" if bad == 0 else "%d wrong" % bad)
	get_tree().quit(bad)
