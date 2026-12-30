extends Node
## A game against bots from start to finish: the lobby, the pause, the camera that follows the fight, and the podium.
## godot --headless --path . --fixed-fps 60 res://tests/alone_test.tscn

var bad := 0
var game: Node


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func tab(down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_TAB
	e.keycode = KEY_TAB
	e.pressed = down
	Input.parse_input_event(e)


func _ready() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	seed(int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args() else 4)  # the game picks a random one
	game.ui.options.close_up = true
	game._alone("Tester")
	var sim: Sim = game.sim
	await frames(5)
	check("playing alone starts in a lobby", game.ui.lobby.visible and sim.ph == Sim.Ph.LOBBY and sim.tanks.size() == 3)
	check("which offers every mode and no address", game.ui.lobby._modes.all(func(b): return b.visible) and not game.ui.lobby._way_in.visible)
	game.ui.start_pressed.emit()
	await frames(3)
	check("Start starts", sim.ph == Sim.Ph.COUNT)
	check("someone who hasn't won yet gets a calm map (%s)" % Maps.LIST[sim.map].name, not game.ui.beginner() or Maps.calm(sim.map))
	check("someone new sees how to drive and cast", game.ui.hud._drive.visible == game.ui.new_here())
	sim.rules = []
	while sim.ph == Sim.Ph.COUNT:
		await frames(1)

	await frames(2)
	check("in a fight the pointer is a crosshair, and dots show where a shot goes", Crosshair.is_on() and game.overlay.aim.size() > 2)
	game.ui.options.aim_line = false
	await frames(2)
	check("the setting turns the dots off", Crosshair.is_on() and game.overlay.aim.is_empty())
	game.ui.options.aim_line = true
	game.ui.pause.toggle()
	await frames(2)
	check("a menu has the usual pointer", not Crosshair.is_on())
	var was := sim.t
	await frames(40)
	check("the menu stops the match", sim.t == was)
	game.ui.settings.open()
	game.ui.pause.close()
	await frames(20)
	check("so do the settings", sim.t == was)
	game.ui.settings.close()
	await frames(5)
	check("and it goes on afterwards", sim.t > was and sim.t < was + 0.5)

	sim.rules = [Cards.at("ice")]
	sim.tanks[0].cards = [Cards.at("split")]
	await frames(3)
	tab(true)
	await frames(3)
	was = sim.t
	var peek: UiPeek = game.ui.peek
	check("holding Tab shows the cards and what they do", peek.visible and peek.find_children("*", "Label", true, false).any(func(l): return l.text == Cards.LIST[Cards.at("split")].text))
	await frames(20)
	check("and the match waits", sim.t == was)
	game.ui.pause.toggle()
	await frames(2)
	check("the menu goes before it", not peek.visible)
	game.ui.pause.toggle()
	tab(false)
	await frames(5)
	check("letting go closes it", not peek.visible and sim.t > was)
	sim.rules = []
	sim.tanks[0].cards = []

	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(2)
	check("switching to another window opens the menu", game.ui.pause.visible)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check("and leaves it open", game.ui.pause.visible)
	game.ui.pause.close()
	await frames(2)

	# out: the bots finish faster
	for p in sim.tanks:
		p.bot = false
		p.move = Vector2.ZERO
		p.s.hp = 9999.0
		p.hp = 9999.0
	sim.map = 0
	var mine := sim.find("me")
	mine.alive = false
	await frames(30)
	check("no hurry at first", not game.ui.hud._hurry.visible)
	await frames(60)
	was = sim.t
	await frames(60)
	check("once you are out the rest goes faster (%.1f s in one)" % (sim.t - was), game.ui.hud._hurry.visible and sim.t - was > 2.8)
	sim.rules = [Cards.at("sore")]
	await frames(3)
	was = sim.t
	await frames(60)
	check("but not while you can drop rocks", not game.ui.hud._hurry.visible and sim.t - was < 1.1)
	sim.rules = []
	mine.alive = true

	# everyone near the middle, then one driving off to a corner
	for p in sim.tanks:
		p.bot = false
		p.fire = false
		p.move = Vector2.ZERO
		p.s.hp = 9999.0
		p.hp = 9999.0
	sim.map = 0
	sim.broken = 255
	for i in 3:
		sim.tanks[i].pos = Vector2(560 + i * 80, 330 + (i % 2) * 90)
	await frames(240)
	var camera: CameraRig = game.camera
	check("the camera moves in on a close fight (%.2f)" % camera._zoom, camera._zoom < 0.7)
	check("and shows everyone", outside(sim) == 0)
	var lost := 0
	for i in 150:
		sim.tanks[2].pos = sim.tanks[2].pos.move_toward(Vector2(1250, 690), 330.0 / 60.0)  # a very fast tank
		await frames(1)
		lost += outside(sim)
	check("nobody can drive out of the picture (%d)" % lost, lost == 0)
	sim.rules = [Cards.at("fog")]
	await frames(200)
	check("in the dark it shows the whole arena", camera._zoom > 0.99)
	sim.rules = []
	for i in 3:
		sim.tanks[i].pos = Vector2(560 + i * 80, 330 + (i % 2) * 90)
	await frames(240)
	check("back to close", camera._zoom < 0.7)
	sim.tanks[2].pos = Vector2(900, 330)
	sim.tanks[2].vanish = 99.0
	await frames(200)
	check("nor does it follow an invisible tank", camera._zoom > 0.99)
	sim.tanks[2].vanish = 0.0
	sim.tanks[2].pos = Vector2(720, 330)
	sim.hat_at = Vector2(1200, 80)
	await frames(200)
	check("the picture shows a golden hat on the floor", get_viewport().get_visible_rect().has_point(camera.unproject_position(Shapes.at(1200, 80, 1.0))))
	sim.hat_at = Vector2.INF
	game.ui.options.close_up = false
	await frames(5)
	check("the setting turns it off", camera._tanks.is_empty())

	# the end of a round, with the winner far from the last kill
	sim.map = 0
	sim.custom.twists = 0  # they would have more to say
	sim.start_round()
	await frames(5)
	check("a round starts with an arrow at your tank", game.overlay.bars.filter(func(b): return b.you).map(func(b): return b.c) == [sim.find("me").c])
	sim.map = range(Maps.LIST.size()).filter(Maps.rings)[0]
	await frames(3)
	check("it says what a bell is for (%s)" % game.ui.hud._under.text, game.ui.hud._under.visible and "Shoot the bell" in game.ui.hud._under.text)
	sim.map = 0
	while sim.ph != Sim.Ph.FIGHT:
		await frames(1)
	check("only then", game.overlay.bars.all(func(b): return not b.you))
	for spots in [[Vector2(90, 90), Vector2(1190, 630)], [Vector2(560, 330), Vector2(700, 400)]]:
		for p in sim.tanks:
			p.bot = false
			p.move = Vector2.ZERO
			p.s.hp = 100.0
			p.hp = 100.0
		sim.tanks[0].pos = spots[0]
		sim.tanks[1].pos = spots[1]
		await frames(60)
		for p in sim.tanks.slice(1):
			p.lives = 0
			sim._hurt(p, 999.0, sim.tanks[0])
			await frames(2)
		await frames(45)
		check("the last kill is shown with the winner in the picture", sim.ph == Sim.Ph.OVER and outside(sim) == 0)
		sim.start_round()
		while sim.ph != Sim.Ph.FIGHT:
			await frames(1)

	# picking cards: the others' classes are announced in short
	var me: Sim.Tank = sim.find("me")
	var rest := sim.tanks.filter(func(p): return p != me)
	sim.winner = rest[0].c
	sim._start_draft()
	await frames(10)
	me.offer = [Cards.at("dozer")]
	rest[1].offer = [Cards.at("show")]
	sim.choose(rest[1], 0)
	sim.choose(me, 0)
	if rest[0].pick < 0:
		sim.choose(rest[0], 0)
	var shown := {}
	RenderingServer.render_loop_enabled = false  # nobody looks, and it takes long
	for i in 60 * 12:
		await frames(1)
		var of: Array = game.ui.fusion._queue
		var band: Array = game.ui.fusion.get_children().filter(func(c): return c is Label and c.visible and c.text)
		if game.ui.fusion.visible and band:
			shown[band[0].text] = [shown.get(band[0].text, [0])[0] + 1, band.size(), of.size()]
	RenderingServer.render_loop_enabled = true
	print("      ", shown)
	var long: Array = shown.get("You are now the", [0, 0, 0])
	check("your own class is announced, with what it does", long[1] == 3 and long[0] > 200)
	check("another's is only on their card", shown.size() == 1)

	for ways in [[0, 3, 1, 1], [1, 4, 2, 2], [3, 4, 0, 0]]:  # mode, players, colour of the winner, wins
		sim.to_lobby()
		while sim.tanks.size() < ways[1]:
			game._add_bot()
		await frames(3)
		sim.set_mode(ways[0])
		sim.start_match()
		await frames(3)
		for p in sim.tanks:
			p.cards = [Cards.at("wheels"), Cards.at("ram")]
			p.wins = 1
		sim.winner = ways[2]
		for p in sim.tanks:
			if Modes.won(sim.mode, p.c, sim.winner):
				p.wins = 5
		sim.ph = Sim.Ph.WIN
		await frames(240)
		var stand: Podium = game.podium
		check("mode %d: everyone is on the podium" % ways[0], stand != null and stand.spots.size() == ways[1] and stand.spots.all(func(s): return s.landed) and game.tanks.is_empty())
		var top := stand.spots.filter(func(s): return s.place == 1)
		check("winners stand highest", top.size() == (2 if ways[0] == 1 else 1) and top.all(func(s): return Modes.won(sim.mode, s.view.colour, sim.winner)))
		for i in stand.spots.size():
			var card: Control = game.ui.awards._row.get_child(i)
			var at: Vector2 = camera.unproject_position(stand.spots[i].at)
			check("a tank is above its card (%s, %s)" % [at, card.get_global_rect()], absf(at.x - card.get_global_rect().get_center().x) < 24.0 and at.y < card.get_global_rect().position.y)
	game.ui.keep_pressed.emit()
	await _goal_ends_it()
	check("playing on takes the podium away", game.podium == null and game.find_children("*", "Podium", true, false).is_empty() and not camera._held)
	game._to_menu("")
	await frames(5)
	game._learn("Me")
	await frames(5)
	var coach: LessonCoach = game.get_children().filter(func(c): return c is LessonCoach)[0]
	coach._finish()
	await frames(5)
	coach.find_children("*", "Button", true, false).filter(func(b): return b.text == "Solo adventure")[0].pressed.emit()
	await frames(5)
	check("the practice round leads to the adventure", game.mode == "menu" and game.ui.quest_start.visible and not is_instance_valid(coach))
	print("alone: ", "all fine" if bad == 0 else "%d WRONG" % bad)
	get_tree().quit(mini(bad, 1))


## Someone has fizzled, and later the round ends because a goal was reached: that is what the camera and the replay show.
func _goal_ends_it() -> void:
	await frames(5)
	var s: Sim = game.sim
	s.ph = Sim.Ph.LOBBY
	s.set_mode(0)
	s.start_match()
	s.round_no = 4
	s.custom.maps = range(Maps.LIST.size()).filter(func(m): return Maps.LIST[m].name != "Double Track")
	s.map_bag = []
	s.start_round()
	while s.ph == Sim.Ph.COUNT:
		await frames(1)
	s._fizzle(s.tanks[2], s.tanks[1])
	await frames(90)
	s.ph = Sim.Ph.FIGHT
	s.tanks[0].got = s.goal.need
	s._goal_point(s.tanks[0], s.tanks[0].pos, 0.0)
	while s.ph == Sim.Ph.FIGHT:
		await frames(1)
	await frames(5)
	check("the last gem ends the round, not an earlier knockout", s.goal_winner() == s.tanks[0].c and game._kill.get("goal", "") == "gems" and game._kill.by == s.tanks[0].c)


## How many tanks the picture leaves out.
func outside(sim: Sim) -> int:
	var view := get_viewport().get_visible_rect()
	return sim.tanks.filter(func(p): return p.alive and not view.has_point(game.camera.unproject_position(Shapes.at(p.pos.x, p.pos.y, 1.0)))).size()
