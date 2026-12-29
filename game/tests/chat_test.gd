extends Node
## Quick chat: the host's rules for it, the packets, and the real game with a pretend keyboard and controller. With a folder it saves pictures.
## godot --headless --path . res://tests/chat_test.tscn [-- <folder>]

var game: Node
var ui: Ui
var sim: Sim
var folder := ""
var bad := 0


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	bad += 0 if ok else 1


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	await wait(0.08)


func tap(k: Key) -> void:
	await key(k, true)
	await key(k, false)


func pad(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	await wait(0.08)


func stick(x: float, y: float) -> void:
	for a in [[JOY_AXIS_RIGHT_X, x], [JOY_AXIS_RIGHT_Y, y]]:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		Input.parse_input_event(e)
	await wait(0.08)


func shot(what: String) -> void:
	if folder:
		await wait(0.25)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, what])


func _ready() -> void:
	if OS.get_cmdline_user_args():
		folder = OS.get_cmdline_user_args()[0]
	_words()
	_rules()
	_packets()
	await _play()
	print("All good" if bad == 0 else "%d wrong" % bad)
	get_tree().quit(mini(bad, 1))


func _words() -> void:
	var rivals := Rivals.boss_taunt(Bosses.LIST.size() - 1, Bosses.Say.WON)
	check("what rivals and bosses say stays below the marks (%d)" % rivals, rivals < Chat.MARK)
	check("every number fits in a byte", Chat.FIRST + Chat.LINES.size() <= 256)
	for wheel in [Chat.FIGHT, Chat.TEAM, Chat.CARDS, Chat.LOBBY]:
		check("a wheel has eight known phrases", wheel.size() == 8 and wheel.all(func(l): return Chat.LINES.has(l) and Chat.words(Chat.at(l)) == l))
	check("no phrase is without a wheel", Chat.LINES.all(func(l): return l in Chat.FIGHT + Chat.TEAM + Chat.CARDS + Chat.LOBBY))


func _say(s: Sim, p: Sim.Tank, kind: int, spot := Vector2i.ZERO) -> Array:
	var c := {"k": p.ack + 1, "move": Vector2.ZERO, "aim": 0.0, "fire": false, "shots": 0, "wards": 0, "hops": 0, "taunts": p.taunts + 1, "taunt_kind": kind, "spot": spot, "pick": -1, "pick_round": 0, "name": p.name}
	s.controls(p.id, c)
	var last: int = s._ev_id
	s.step(1.0 / 60.0)
	return s.events.filter(func(e): return e[0] > last and e[1] in [Sim.Ev.TAUNT, Sim.Ev.CALL])


func _quiet(s: Sim) -> void:
	for p in s.tanks:
		p.breath = Chat.MOST
		p.taunt_t = 0.0


func _rules() -> void:
	var s := Sim.new(5)
	for n in ["Rosie", "Dave", "Bo", "Sue"]:
		s.add(n, n)
	s.set_mode(1)
	var me: Sim.Tank = s.tanks[0]
	check("a phrase in the lobby", _say(s, me, Chat.at("Ready?")).size() == 1)
	_quiet(s)
	var heard := 0
	for i in 20:
		heard += _say(s, me, Chat.at("Hurry up!")).size()
		for k in 30:
			s.step(1.0 / 60.0)
	check("someone who keeps pressing is slowed down (%d of 20)" % heard, heard >= 6 and heard <= 9)
	_quiet(s)
	check("nobody can speak a boss's lines", _say(s, me, Rivals.boss_taunt(0, Bosses.Say.HELLO))[0][5] == 0)
	_quiet(s)
	check("no marks in the lobby", _say(s, me, Chat.MARK, Vector2i(100, 50)).is_empty())
	s.start_match()
	s.ph = Sim.Ph.FIGHT
	s.map = 0
	var mate: Sim.Tank = s.tanks.filter(func(p): return s.mates(me, p))[0]
	var foe: Sim.Tank = s.tanks.filter(func(p): return p != me and not s.mates(me, p))[0]
	for i in 4:
		s.tanks[i].pos = Vector2(200 + i * 280, 300)
		s.tanks[i].doubles.clear()  # what they start with is random
		s.tanks[i].vanish = 0.0
	for case in [["the floor", Vector2(640, 660), Chat.Call.HERE, 255], ["a foe", foe.pos, Chat.Call.FOE, foe.c], ["a teammate", mate.pos, Chat.Call.MATE, mate.c], ["myself", me.pos, Chat.Call.HELP, me.c]]:
		_quiet(s)
		for i in 4:  # the step before may have moved them
			s.tanks[i].pos = Vector2(200 + i * 280, 300)
			s.tanks[i].vel = Vector2.ZERO
		var e := _say(s, me, Chat.MARK, Chat.pack_spot(case[1]))
		check("marking %s" % case[0], e.size() == 1 and e[0][1] == Sim.Ev.CALL and e[0][5] == case[2] and e[0][6] == case[3] and Vector2(e[0][2], e[0][3]).distance_to(case[1]) < 5.0)
	_quiet(s)
	foe.vanish = 5.0
	check("a mark doesn't give a hiding tank away", _say(s, me, Chat.MARK, Chat.pack_spot(foe.pos))[0][6] == 255)
	_quiet(s)
	me.alive = false
	check("someone who is out can still talk and mark", _say(s, me, Chat.at("Behind you!")).size() == 1)
	_quiet(s)
	check("both", _say(s, me, Chat.MARK, Chat.pack_spot(Vector2(300, 600))).size() == 1)
	_quiet(s)
	check("no faces without cards", _say(s, me, Chat.FACE, Vector2i(foe.c, 0)).is_empty())
	s.set("mode", 0)
	_quiet(s)
	check("no marks when everyone is alone", _say(s, me, Chat.MARK, Vector2i(10, 10)).is_empty())


func _packets() -> void:
	var c := {"k": 7, "move": Vector2.RIGHT, "aim": 1.0, "fire": true, "shots": 1, "wards": 2, "hops": 3, "taunts": 4, "taunt_kind": Chat.at("Rematch!"), "spot": Vector2i(251, 141), "pick": 1, "pick_round": 5, "press": 9, "name": "Sam"}
	var data := Codec.pack_controls(c)
	var back := Codec.unpack_controls(data)
	check("the controls carry it (%d bytes)" % data.size(), back.taunt_kind == c.taunt_kind and back.spot == c.spot and back.name == "Sam" and back.pick == 1)
	check("cut short, they are refused", range(data.size()).all(func(n): return Codec.unpack_controls(data.slice(0, n)).is_empty()))
	check("a spot keeps its place", Chat.spot(Chat.pack_spot(Vector2(1280, 720))).distance_to(Vector2(1280, 720)) < 5.0 and Chat.spot(Chat.pack_spot(Vector2(333, 222))).distance_to(Vector2(333, 222)) < 5.0)


## Drawing "the other players" is done by the real host; they only have no computers.
func _play() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	ui = game.ui
	ui.hinted = UiHints.LINES.keys()
	game.net.use_router = false
	await wait(0.3)
	game._host("Rosie")
	while game.mode != "host":
		await get_tree().process_frame
	sim = game.sim
	for n in ["Dave", "Bo", "Sue"]:
		sim.add(n, n)
	await wait(0.4)
	var snug := true
	for big in [true, false]:
		UiLook.bigger = big
		for lines in [Chat.FIGHT, Chat.TEAM, Chat.CARDS, Chat.LOBBY]:
			ui.talk._lines = lines
			for tank in [Vector2(100, 100), Vector2(1180, 100), Vector2(100, 620), Vector2(1180, 620), Vector2(640, 620)]:
				ui.talk.crowd = func(): return [tank]
				var mid: Vector2 = ui.talk._place()
				for i in 8:
					snug = snug and Rect2(Vector2.ZERO, ui.talk.size).encloses(ui.talk._box(i, mid))
					for k in i:
						snug = snug and not ui.talk._box(i, mid).intersects(ui.talk._box(k, mid))
	check("every wheel fits the screen, also in large text", snug)
	ui.talk.crowd = func(): return game.overlay.bars.map(func(b): return game.camera.unproject_position(b.at))
	await key(KEY_Q, true)
	check("holding Q opens the wheel in the lobby", ui.talk.open and ui.talk._lines == Chat.LOBBY)
	ui.talk._from = get_viewport().get_mouse_position() + Vector2(0, 60)  # as if the mouse had moved up
	await wait(0.05)
	check("a flick chooses", ui.talk.chosen == 0)
	await shot("lobby")
	await key(KEY_Q, false)
	await wait(0.1)
	check("letting go says it, over the tank", not ui.talk.open and game.overlay.bubbles.has(game.me) and game.overlay.bubbles[game.me].text == Chat.LOBBY[0])
	await key(KEY_Q, true)
	await key(KEY_Q, false)
	var before: int = game._taunts
	check("without a flick nothing is said", game._taunts == before)

	sim.set_mode(1)
	sim.start_match()
	while sim.ph != Sim.Ph.FIGHT:
		await wait(0.1)
	for p in sim.tanks:
		p.s.max = 9000.0
		p.s.hp = 9000.0
		p.hp = 9000.0
	var mine: Sim.Tank = sim.find("me")
	var mate: Sim.Tank = sim.tanks.filter(func(p): return sim.mates(mine, p))[0]
	var foes: Array = sim.tanks.filter(func(p): return p != mine and p != mate)
	await wait(0.4)
	await tap(KEY_E)
	check("E marks a spot", game.overlay.marks.size() == 1 and game.overlay.marks[0].c == game.me)
	_quiet(sim)
	_by(mate, Chat.MARK, Chat.pack_spot(foes[0].pos))
	_by(foes[0], Chat.at("Missed me!"))
	await wait(0.15)
	check("a teammate's mark shows", game.overlay.marks.any(func(m): return m.c == mate.c and m.words == "Get %s!" % foes[0].name))
	await key(KEY_Q, true)
	check("with a teammate the wheel is about teamwork", ui.talk._lines == Chat.TEAM)
	var aim: float = game._my_aim()
	ui.talk._from = get_viewport().get_mouse_position() + Vector2(-60, 0)
	await wait(0.05)
	check("the turret waits meanwhile", game._my_aim() == aim)
	await shot("fight")
	await key(KEY_Q, false)
	_by(foes[1], Chat.MARK, Chat.pack_spot(mine.pos))
	await wait(0.15)
	check("the other team's marks don't", not game.overlay.marks.any(func(m): return m.c == foes[1].c))
	mate.alive = false
	await wait(0.4)  # gone from the screen too
	_quiet(sim)
	_by(mate, Chat.at("Behind you!"))
	_by(foes[0], Chat.at("Truce?"))
	await wait(0.3)
	check("someone who is out talks under their score", ui.talk.said.has(mate.c) and ui.spot(mate.c).has_area())
	await shot("out")
	mate.alive = true

	ui.mute(foes[0].name, true)
	game.overlay.bubbles.clear()
	_quiet(sim)
	_by(foes[0], Chat.at("Truce?"))
	await wait(0.15)
	check("a muted player is quiet", game.overlay.bubbles.is_empty())
	await tap(KEY_ESCAPE)
	check("the menu leads to it", ui.pause._chat.visible)
	await shot("menu")
	ui.pause._chat.pressed.emit()
	await wait(0.1)
	var names: Array = ui.chat_sheet._list.find_children("*", "Button", true, false).map(func(b): return b.text)
	check("the sheet lists the others (%s)" % [names], names.count("Mute") == 2 and names.count("Unmute") == 1)
	await shot("sheet")
	await key(KEY_Q, true)
	check("no wheel over a sheet", not ui.talk.open)
	await key(KEY_Q, false)
	ui.options.set_chat(false)
	check("Off silences everybody else", not ui.hears(mate.c) and ui.hears(game.me))
	ui.options.set_chat(true)
	ui.mute(foes[0].name, false)
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)

	# the cards
	sim.set("mode", 0)
	sim.winner = foes[0].c
	sim._start_draft()
	foes[0].offer = [Cards.at("big"), Cards.at("ice"), Cards.at("bumper")]  # no fog or the like: the next round has marks on tanks
	for p in sim.tanks:  # nothing that fuses or is a class, which would be announced over the table
		if p != foes[0]:
			p.offer = [Cards.at("boom"), Cards.at("plate"), Cards.at("wheels")]
			p.cards = []
	await wait(0.9)
	_quiet(sim)
	_by(foes[0], Chat.at("Hurry up!"))
	_by(foes[1], Chat.at("I wanted that!"))
	await wait(0.2)
	check("words over the cards", ui.talk.said.size() == 2)
	await shot("hand")
	await tap(KEY_1)
	check("1 still picks a card", mine.pick == 0 and game._taunts > 0)
	for p in sim.tanks:
		if p != mine:
			sim.choose(p, 0)
	await wait(1.4)
	check("a card is aimed at, and not mine", ui.draft._aimed >= 0 and ui.draft._aimed != game.me)
	_quiet(sim)
	await tap(KEY_2)
	await wait(0.1)
	check("2 puts a face on it", ui.draft._faces[ui.draft._aimed].given.get(Chat.FACE + 1, []) == [game.me])
	_by(foes[0], Chat.FACE, Vector2i(game.me, 0))
	_by(foes[1], Chat.FACE + 3, Vector2i(foes[0].c, 0))
	_by(mate, Chat.FACE + 3, Vector2i(foes[0].c, 0))
	await wait(0.4)
	check("others' faces show too", ui.draft._faces[game.me].given.has(Chat.FACE) and ui.draft._faces[foes[0].c].given[Chat.FACE + 3].size() == 2)
	await shot("table")
	await pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	await pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	var was: int = ui.draft._aimed
	await pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	await pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	check("RB goes to the next card", ui.draft._aimed != was and ui.draft._aimed != game.me)
	_quiet(sim)
	await pad(JOY_BUTTON_DPAD_DOWN, true)
	await pad(JOY_BUTTON_DPAD_DOWN, false)
	check("the D-pad gives a face", ui.draft._faces[ui.draft._aimed].given.get(Chat.FACE + 2, []) == [game.me])
	await shot("table-pad")

	# with a controller in a fight
	sim.set("mode", 1)
	sim.custom.twists = 0
	sim.set("map_bag", [0])  # tanks are put on fixed spots, which could be a hole elsewhere
	sim.start_round()
	while sim.ph != Sim.Ph.FIGHT:
		await wait(0.1)
	_quiet(sim)
	var shots: int = game._shots
	await pad(JOY_BUTTON_Y, true)
	await stick(1.0, 0.0)
	check("Y and the right stick choose", ui.talk.open and ui.talk.chosen == 2)
	await stick(0.0, 0.0)
	await pad(JOY_BUTTON_Y, false)
	await wait(0.1)
	check("and letting go says it", game.overlay.bubbles.get(game.me, {}).get("text", "") == Chat.TEAM[2] and game._shots == shots)
	_quiet(sim)
	mine.pos = Vector2(300, 400)
	foes[0].pos = Vector2(700, 420)
	foes[1].pos = Vector2(300, 100)
	await stick(1.0, 0.0)
	await stick(0.0, 0.0)
	await pad(JOY_BUTTON_X, true)
	await pad(JOY_BUTTON_X, false)
	await wait(0.1)
	check("X marks the foe I aim at", game.overlay.marks.any(func(m): return m.c == game.me and m.tank == foes[0].c))

	# the awards
	sim.winner = 0
	sim.ph = Sim.Ph.WIN
	sim.awards = sim._judge()
	await wait(2.5)
	_quiet(sim)
	_by(mate, Chat.at("Good game!"))
	_by(foes[0], Chat.at("Rematch!"))
	await wait(0.2)
	check("words at the awards", ui.talk.said.size() == 2 and ui.spot(mate.c).has_area())
	await shot("awards")
	game._to_menu("")
	await wait(0.1)
	check("nothing lingers on the title", ui.talk.said.is_empty() and game.overlay.marks.is_empty() and not ui.talk.visible)


func _by(p: Sim.Tank, kind: int, spot := Vector2i.ZERO) -> void:
	p.taunts += 1
	p.taunt_kind = kind
	p.spot = spot
