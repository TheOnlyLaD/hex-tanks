extends Node
## Clicks and types through the screens as a player would, then plays a whole match of the real rules.
## Run: godot --headless --path . res://ui/tests/ui_test.tscn

var ui: Ui
var got := []
var bad := 0


## The winner can throw out a house rule instead of making one: with the mouse, with a number key, and everyone reads it.
func _throw_out() -> void:
	var s := Sim.new(2)
	for n in ["Ann", "Bob", "Cid"]:
		s.add(n, n)
	s.custom.twists = 0
	s.start_match()
	ui.set_session(0, true)
	for way in ["mouse", "key"]:
		s.rules = [Cards.at("meteor"), Cards.at("swap")]
		s.round_no += 1
		s.winner = 0
		s._start_draft()
		got.clear()
		ui.refresh(s.snapshot(), s.roster())
		await get_tree().process_frame
		var outs: Array = ui.draft._outs()
		check("three new rules and two to throw out", ui.draft._hand.get_child_count() == 3 and outs.map(func(b): return b.text) == ["Meteor Shower (4)", "Musical Tanks (5)"])
		outs[1].mouse_entered.emit()
		check("pointing at one tells what it does", ui.draft._sub.text.begins_with("Throw out Musical Tanks: "))
		outs[1].mouse_exited.emit()
		check("and then the line is back", ui.draft._sub.text.ends_with("A new one pushes out Meteor Shower."))
		var card: UiCard = ui.draft._hand.get_child(0).get_child(-1).get_child(0)
		card.mouse_entered.emit()
		check("pointing at a new one shows which would go", outs[0].modulate.a < 0.6 and outs[1].modulate.a == 1.0)
		card.mouse_exited.emit()
		check("only then", outs[0].modulate.a == 1.0)
		await press(KEY_5)
		check("a press in the first moment throws nothing out", got.is_empty())
		await get_tree().create_timer(0.8).timeout
		if way == "key":
			await press(KEY_5)
		else:
			await click(outs[1])
		check("the %s throws it out" % way, got.pop_back() == ["pick", 4])
	s.choose(s.by_colour(0), 4)
	ui.refresh(s.snapshot(), s.roster())
	check("the rules below the table are the ones that hold now", ui.draft._build.get_children().map(func(t): return t.get_node("Text").text) == ["Meteor Shower"])
	check("the table crosses it out", ui.draft._seats[0].gone and ui.draft._seats[0].note == "Thrown out")
	check("and says so", ui.draft._sub.text == "Musical Tanks is gone. No new rule this time.")
	s.choose(s.by_colour(1), 4)
	check("nobody else can", s.by_colour(1).pick < 0 and s.rules == [Cards.at("meteor")])
	s.map_bag = [0]  # a map with a goal says it in another place
	s.start_round()
	ui.refresh(s.snapshot(), s.roster())
	check("the next countdown says it once more", "Musical Tanks is gone." in [ui.hud._under.text, ui.hud._also.text])
	for way in ["plain", "goal", "twist"]:  # a new rule pushes the oldest out, and everyone reads that too
		s.rules = [Cards.at("ice"), Cards.at("swap")]
		s.winner = 0
		s._start_draft()
		s.by_colour(0).offer[0] = Cards.at("quake")
		ui.refresh(s.snapshot(), s.roster())
		s.choose(s.by_colour(0), 0)
		ui.refresh(s.snapshot(), s.roster())
		s.choose(s.by_colour(1), 0)
		s.choose(s.by_colour(2), 0)
		ui.refresh(s.snapshot(), s.roster())
		check("the table says which rule a new one pushes out", ui.draft._sub.text == "New rule for everyone: Noisy Neighbours. The Floor Is Ice drops out: only 2 rules count at once.")
		var goals := range(Maps.LIST.size()).filter(func(m): return Maps.LIST[m].has("win") and Maps.LIST[m].win.kind == "ring")
		s.map_bag = [goals[0] if way == "goal" else 0]
		s.start_round()
		var snap := s.snapshot()
		snap.twist = Twists.at("table") if way == "twist" else -1
		ui.refresh(snap, s.roster())
		var said: String = {"plain": ui.hud._also, "goal": ui.hud._over, "twist": ui.hud._also}[way].text
		check("so does the countdown, %s: %s" % [way, said], said.ends_with("The Floor Is Ice drops out: only 2 rules count at once." if way == "plain" else "New rule: Noisy Neighbours, in place of The Floor Is Ice"))
		if way == "goal":
			check("and what to do on this map stays the big words", ui.hud._banner.text == UiObjective.job(ui)[0])
		if way == "twist":
			check("the twist is marked as gone after the round", ui.hud._rules.get_child(0).get_node("Text").text == "This round only: Tiny Table")
			check("beside two rules it fits (%d of 900)" % ui.hud._rules.get_combined_minimum_size().x, ui.hud._rules.get_combined_minimum_size().x <= 900.0)
	got.clear()


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func click(c: Control) -> void:
	var at := c.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
	await get_tree().process_frame


func press(code: Key, letter := 0) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.unicode = letter if down else 0
		e.pressed = down
		get_viewport().push_input(e, true)
	await get_tree().process_frame


func find_button(root: Node, text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


func _ready() -> void:
	ui = load("res://ui/ui.tscn").instantiate()
	add_child(ui)
	ui.host_pressed.connect(func(n): got.append(["host", n]))
	ui.join_pressed.connect(func(n, c): got.append(["join", n, c]))
	ui.card_picked.connect(func(k): got.append(["pick", k]))
	ui.leave_pressed.connect(func(): got.append(["leave"]))
	ui.learn_pressed.connect(func(n): got.append(["learn", n]))
	ui.start_pressed.connect(func(): got.append(["start"]))
	await get_tree().create_timer(0.2).timeout

	ui.menu._name.text = "Rosie"
	if not ui.learned:
		await click(find_button(ui, "New here? Learn in 30 seconds"))
		check("the practice round is offered to someone new", got.pop_back() == ["learn", "Rosie"])
	ui.learned = true
	ui.menu.show_learn()
	await get_tree().process_frame
	await click(find_button(ui, "How to play"))
	check("How to play opens its sheet", ui.guide.visible)
	for tab in UiGuide.TABS:
		await click(find_button(ui.guide, tab))
		await get_tree().process_frame
		var sheet: Rect2 = ui.guide.get_child(1).get_child(0).get_global_rect()
		check("its %s page fits on the screen" % tab, get_viewport().get_visible_rect().encloses(sheet))
	await press(KEY_ESCAPE)
	check("Esc closes it", not ui.guide.visible)
	await click(find_button(ui, "How to play"))
	await click(find_button(ui.guide, "Play the practice round"))
	check("the practice round stays within reach there", got.pop_back() == ["learn", "Rosie"])
	ui.guide.close()
	ui.look = Looks.PLAIN.duplicate()
	await click(find_button(ui, "Your tank"))
	check("the looks open, and typing there is not driving", ui.garage.visible and ui.wants_keyboard())
	await click(find_button(ui.garage, ">"))
	check("the next hat goes on (%s)" % ui.garage._names[0].text, ui.look[0] == 1 and ui.garage._tank.look == ui.look)
	await click(find_button(ui.garage, "<"))
	await click(find_button(ui.garage, "<"))
	check("and the list goes round", ui.garage._shown[0] == Looks.HATS.size() - 1)
	check("a locked hat is only tried on, and says how to get it", ui.look[0] == 0 and "is locked" in ui.garage._note.text)
	ui.record.done[Looks.HATS[-1].earn] = 1
	await click(find_button(ui.garage, ">"))
	await click(find_button(ui.garage, "<"))
	check("once earned it is worn", ui.look[0] == Looks.HATS.size() - 1)
	ui.record.done.clear()
	await click(find_button(ui.garage, "Back"))
	var kept := ConfigFile.new()
	kept.load(Ui.SETTINGS)
	check("the look is remembered", not ui.garage.visible and Looks.clean(kept.get_value("player", "look")) == ui.look)
	ui.look = Looks.PLAIN.duplicate()
	ui.save_settings()
	await click(find_button(ui, "Host a game"))
	check("hosting sends the name", got.pop_back() == ["host", "Rosie"])
	await click(find_button(ui, "Join a friend"))
	check("joining has a sheet of its own", ui.join.visible)
	await get_tree().process_frame
	await click(ui.join._address)
	for ch in "10.0.0.":
		await press(KEY_A, ch.unicode_at(0))
	check("join waits for a whole address", ui.join._join.disabled)
	for ch in "7:24642":
		await press(KEY_A, ch.unicode_at(0))
	check("typing is not driving", ui.wants_keyboard())
	await click(find_button(ui.join.foot, "Join"))
	check("joining sends name and address", got.pop_back() == ["join", "Rosie", "10.0.0.7:24642"])
	ui.set_busy("Joining...")
	check("waiting offers a way back", find_button(ui, "Back") != null)

	var sim := Sim.new(2)
	sim.add("me", "Rosie")
	sim.add("dave", "100% [b]Dave")
	ui.set_session(0, true)
	ui.refresh(sim.snapshot(), sim.roster())
	await get_tree().process_frame
	check("the lobby shows", ui.lobby.visible and not ui.menu.visible)
	check("the arena can have the keys", not ui.wants_keyboard())
	ui.remove_player_pressed.connect(func(c): got.append(["remove", c]))
	ui.ready_pressed.connect(func(): got.append(["ready"]))
	check("a friend who isn't ready doesn't hold up the host", find_button(ui, "Start anyway (Enter)") != null)
	var tiles: Dictionary = ui.lobby._starter._tiles
	check("the lobby offers a surprise and every starter", ui.lobby._starter.visible and tiles.keys() == [-1] + range(Cards.STARTERS.size()) and tiles[-1].theme_type_variation == "OnButton")
	await click(tiles[2])
	var saved := ConfigFile.new()
	saved.load(ui.SETTINGS)
	check("a click picks one, and it is remembered", ui.starter == 2 and tiles[2].theme_type_variation == "OnButton" and tiles[-1].theme_type_variation == "" and saved.get_value("player", "starter") == Cards.STARTERS[2])
	ui.pad._screen = ui.lobby
	check("a controller gets from the seats to them", ui.pad.beside(ui.lobby._start, Vector2i(1, 0)) in tiles.values())
	ui.pad._screen = null
	var normal: Dictionary = sim.custom
	sim.set_custom({"starters": 0})
	ui.refresh(sim.snapshot(), sim.roster())
	check("not when the host has switched them off", not ui.lobby._starter.visible)
	sim.set_custom({"off": [Cards.at(Cards.STARTERS[2])]})
	ui.refresh(sim.snapshot(), sim.roster())
	check("and without a card that is off", ui.starter == -1 and not ui.lobby._starter._tiles.has(2))
	sim.set_custom(normal)
	ui.refresh(sim.snapshot(), sim.roster())
	await get_tree().process_frame
	await click(find_button(ui.lobby, "Remove"))
	ui.refresh(sim.snapshot(), sim.roster())
	await get_tree().process_frame
	check("removing a friend asks first", got.is_empty() or got[-1][0] != "remove")
	await click(find_button(ui.lobby, "Sure?"))
	check("and is reported", got.pop_back() == ["remove", 1])
	ui.set_session(1, false)
	ui.refresh(sim.snapshot(), sim.roster())
	await get_tree().process_frame
	await click(find_button(ui.lobby, "Ready (Enter)"))
	check("a guest can be ready, and can't remove anyone", got.pop_back() == ["ready"] and not find_button(ui.lobby, "Remove") and not ui.lobby._start.visible)
	await press(KEY_ENTER)
	check("with Enter too", got.pop_back() == ["ready"])
	ui.set_session(0, true)
	sim.tanks[1].ready = true
	ui.refresh(sim.snapshot(), sim.roster())
	await get_tree().process_frame
	await press(KEY_ENTER)
	check("Enter starts", got.pop_back() == ["start"])
	await click(find_button(ui, "Start (Enter)"))
	check("start is reported", got.pop_back() == ["start"])
	await press(KEY_ESCAPE)
	check("Esc opens the menu", ui.pause.visible)
	ui.refresh(sim.snapshot(), sim.roster())
	await get_tree().process_frame
	await click(find_button(ui.pause, "Players and chat"))
	await get_tree().process_frame
	await click(find_button(ui.chat_sheet, "Remove"))
	check("removing someone from the menu asks first", got.is_empty() or got[-1][0] != "remove")
	await get_tree().process_frame
	await click(find_button(ui.chat_sheet, "Sure?"))
	check("a friend can be removed from there, after asking", got.pop_back() == ["remove", 1])
	await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	check("Esc closes it", not ui.pause.visible)

	sim.start_match()
	sim.tanks[0].cards = [Cards.at("boomer")]
	sim.winner = 1
	sim._start_draft()
	sim.tanks[0].offer = [Cards.at("plate"), Cards.at("boom"), Cards.at("frost")]
	ui.refresh(sim.snapshot(), sim.roster())
	await press(KEY_2)
	check("a pick in the first moment is ignored", got.is_empty())
	await get_tree().create_timer(0.9).timeout
	await click(ui.draft._hand.get_child(1).get_child(0).get_child(0))
	check("clicking a card picks it", got.pop_back() == ["pick", 1])
	await press(KEY_3)
	check("only one pick counts", got.is_empty())
	sim.choose(sim.tanks[0], 1)
	sim.choose(sim.tanks[1], 0)
	ui.refresh(sim.snapshot(), sim.roster())
	for e in sim.snapshot().events:
		ui.game_event(e)
	await get_tree().create_timer(0.8).timeout
	check("the fusion is announced", ui.fusion.visible)
	await get_tree().create_timer(8.5).timeout
	check("and goes away", not ui.fusion.visible)
	sim.tanks[0].cards.append(Cards.at("show"))
	ui.refresh(sim.snapshot(), sim.roster())
	await get_tree().create_timer(0.8).timeout
	check("so is a new class", ui.fusion.visible and ui.fusion.find_children("*", "Label", true, false).any(func(l): return l.text == "Magic Show"))
	await get_tree().create_timer(8.5).timeout
	check("once", not ui.fusion.visible)

	# Achievements.
	await press(KEY_ESCAPE)
	await get_tree().process_frame
	await click(find_button(ui.pause, "Achievements"))
	check("the achievements open from the menu", ui.trophies.visible and ui.wants_keyboard())
	var sizes := {}
	for tab in UiTrophies.Tab.size():
		for what in [false, true]:
			for i in Cards.FUSIONS.size():
				if what: ui.record.sets.fusions[i] = 1
			for f in Feats.LIST:
				if what: ui.record.done[f.id] = 1
			for i in 8:
				if what: ui.record.friends.meet({"name": "Maximilian %d" % i, "mark": i + 1}).merge({"with": 100, "with_won": 99, "kills": 1000, "deaths": 1000, "matches": 300, "wins": 200, "lost": 100, "run": -100, "evenings": 50, "classes": {Cards.at("truck"): 1}}, true)
			for page in 4:  # turning past the last page stays there
				ui.trophies._turn_to(tab, page)
				await get_tree().process_frame
				await get_tree().process_frame
				sizes[ui.trophies._page_box.size] = true
		ui.record.sets.fusions.clear()
		ui.record.done.clear()
		ui.record.friends.list.clear()
	check("every page fits %s" % [sizes.keys()], sizes.size() == 1)
	ui.trophies._turn_to(0, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	await click(find_button(ui.trophies, ">"))
	check("the pages turn", ui.trophies._where.text.begins_with("Page 2 of "))
	await press(KEY_ESCAPE)
	check("Esc closes them", not ui.trophies.visible and ui.pause.visible)
	await press(KEY_ESCAPE)
	ui.ui_sound.connect(func(k):
		if k == "achievement": got.append(k))
	got.clear()
	ui.toast.add(0)
	ui.toast.add(1)
	await get_tree().process_frame
	check("notices wait while cards are picked", ui.draft.visible and got.is_empty() and ui.toast.get_child_count() == 0)
	ui.draft.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	check("one notice at a time, with its sound", got == ["achievement"] and ui.toast.get_child_count() == 1)

	# Modes and teams.
	ui.mode_changed.connect(func(n): got.append(["mode", n]))
	ui.mix_pressed.connect(func(): got.append(["mix"]))
	ui.lobby_pressed.connect(func(): got.append(["lobby"]))
	got.clear()
	var duo := Sim.new(2)
	for n in ["Rosie", "Dave", "Bo", "Sue"]:
		duo.add(n, n)
	ui.set_session(0, true)
	ui.refresh(duo.snapshot(), duo.roster())
	await get_tree().process_frame
	await click(find_button(ui, "2v2"))
	check("picking a mode is reported", got.pop_back() == ["mode", 1])
	ui.options.bots = 1
	ui.lobby._name_bots()
	check("nobody asks how good bots are when there are none", not ui.lobby._skill.visible)
	duo.tanks[3].bot = true
	ui.refresh(duo.snapshot(), duo.roster())
	await get_tree().process_frame
	await click(find_button(ui, "Bots: Normal"))
	check("the host picks how good the bots are", ui.options.bots == 2 and find_button(ui, "Bots: Hard") != null)
	duo.tanks[3].bot = false
	ui.refresh(duo.snapshot(), duo.roster())
	await get_tree().process_frame
	ui.length_changed.emit(2)
	var usual := ConfigFile.new()
	usual.load(Ui.SETTINGS)
	check("the next game opens with the same mode and length", ui.usual_match(false) == [duo.mode, 2] and ui.usual_match(true) == [0, 1] and usual.get_value("player", "last_match") == ui.last_match)
	ui.options.bots = 1
	check("mixing is only for teams", find_button(ui, "Mix teams") == null)
	duo.set_mode(1)
	ui.refresh(duo.snapshot(), duo.roster())
	await get_tree().process_frame
	await click(find_button(ui, "Mix teams"))
	check("mixing teams is reported", got.pop_back() == ["mix"])
	ui.set_session(1, false)
	ui.refresh(duo.snapshot(), duo.roster())
	await get_tree().process_frame
	check("guests see the mode but can't change it", find_button(ui, "2v2 teams") != null and find_button(ui, "Chaos") == null)
	ui.set_session(3, true)
	duo.start_match()
	duo.winner = 0
	duo._start_draft()
	ui.refresh(duo.snapshot(), duo.roster())
	check("the winner's teammate votes too", ui.draft._title.text.begins_with("Your team won"))
	duo.choose(duo.by_colour(0), 0)
	duo.choose(duo.by_colour(3), 1)
	duo.choose(duo.by_colour(1), 1)
	duo.choose(duo.by_colour(2), 1)
	ui.refresh(duo.snapshot(), duo.roster())
	check("a split vote names the rule that won", ui.draft._sub.text == "Coin toss! New rule for everyone: " + Cards.LIST[duo.rules[0]].name)
	var ends := {}
	for i in 20:  # one votes for a new rule, one for throwing out the oldest
		duo.round_no += 1
		duo.rules = [Cards.at("meteor"), Cards.at("swap")]
		duo.winner = 0
		duo._start_draft()
		ui.refresh(duo.snapshot(), duo.roster())
		duo.choose(duo.by_colour(0), 0)
		duo.choose(duo.by_colour(3), 3)
		ui.refresh(duo.snapshot(), duo.roster())
		ends[duo.rules.size()] = ui.draft._sub.text == ("Coin toss! Meteor Shower is gone. No new rule this time." if duo.rules.size() == 1 else "Coin toss! New rule for everyone: " + Cards.LIST[duo.rules[-1]].name + ". Meteor Shower drops out: only 2 rules count at once.")
	check("also when one of them throws a rule out %s" % ends, ends == {1: true, 2: true})
	await _throw_out()
	duo.ph = Sim.Ph.WIN
	ui.refresh(duo.snapshot(), duo.roster())
	await get_tree().process_frame
	check("the team wins the match", ui.awards._title.text == "Your team wins the match!")
	ui.keep_pressed.connect(func(): got.append(["keep"]))
	if duo.roster().has("step"):  # the rules can play on
		await click(find_button(ui, "Keep playing to 4"))
		check("playing on is reported", got.pop_back() == ["keep"])
	await click(find_button(ui.awards, "First upgrade"))
	await get_tree().process_frame
	await click(ui.awards._starter._tiles[2])
	check("another first upgrade for the next match, right from the awards", ui.starter == 2 and not ui.awards._starter.is_visible_in_tree())
	ui.starter = -1
	got.clear()
	ui.awards._age = 0.0
	await press(KEY_ENTER)
	check("a key from the last fight starts nothing", got.is_empty())
	ui.awards._age = 2.0
	await press(KEY_ENTER)
	check("Enter is a rematch", got.pop_back() == ["start"])
	await click(find_button(ui.awards, "Lobby"))
	check("the lobby button is reported", got.pop_back() == ["lobby"])
	ui.set_session(0, true)

	# Two round wins make a point in some modes.
	duo.to_lobby()
	duo.start_match()
	duo.winner = 0
	duo.ph = Sim.Ph.OVER
	for t in duo.tanks:
		t.half = int(duo.tanks[0] == t or Modes.mates(duo.mode, t.c, duo.tanks[0].c))
	duo.winner = duo.tanks[0].c
	ui.set_session(duo.winner, true)
	ui.refresh(duo.snapshot(), duo.roster())
	check("half a point is a round win", ui.hud._low.text == "Your team wins the round" and ui.toward(ui.me()) == 0.5)
	for t in duo.tanks:
		t.half *= 2
	ui.refresh(duo.snapshot(), duo.roster())
	check("the second makes a point", ui.hud._low.text == "Your team scores a point" and ui.toward(ui.me()) == 0.0)
	ui.set_session(0, true)

	# Reading what everyone picked: long enough for newcomers, over at once when all people are ready.
	var read := Sim.new(4)
	for n in ["rosie", "dave"]:
		read.add(n, n)
	read.add("bot", "Bot", true)
	read.custom.classes = 0  # one's own class or fusion would fill the screen
	read.custom.starters = 0
	read.start_match()
	read.winner = 1
	read._start_draft()
	check("time to pick follows the words (%.0f s)" % read.tm, read.tm >= 25.0 and read.tm <= 45.0)
	ui.set_session(0, true)
	for p in read.tanks:
		read.choose(p, 0)
	read.step(0.01)
	check("the table stays up for a while (%.1f s)" % read.tm, read.tm >= 4.9 and read.tm <= 45.0)
	var long := range(Cards.LIST.size())
	long.sort_custom(func(a, b): return Reading.words(a) > Reading.words(b))
	check("but never drags, whatever is on it", Reading.table(long.slice(0, 4), [0, 1]) <= Reading.TABLE_MOST)
	ui.refresh(read.snapshot(), read.roster())
	await get_tree().create_timer(0.9).timeout
	ui.refresh(read.snapshot(), read.roster())
	got.clear()
	check("more time is on offer", ui.more_button.visible)
	await press(KEY_T)
	await press(KEY_T)
	check("T asks for it, once", got == [["pick", Sim.MORE]] and not ui.more_button.visible)
	ui.fusion.add(read.tanks[1].c, 0)
	await get_tree().process_frame
	check("what the others fused is only on their cards", not ui.fusion.visible and ui.fusion._queue.is_empty())
	got.clear()
	await press(KEY_SPACE)
	var near := read.roster()
	near.target = 1
	near.players[1].wins = 0
	near.players[0].wins = -1
	near.players[2].wins = -1
	ui.refresh(read.snapshot(), near)
	check("the cards say who is close to winning: %s" % ui.draft._stake.text, ui.draft._stake.visible and ui.draft._stake.text == near.players[1].name + " needs one more point to win the match!")
	ui.refresh(read.snapshot(), read.roster())
	check("and nothing before that", not ui.draft._stake.visible)
	check("Space says ready", got.pop_back() == ["pick", Sim.READY])
	await press(KEY_SPACE)
	check("but only once", got.is_empty())
	var says := {"k": 1, "move": Vector2.ZERO, "aim": 0.0, "fire": false, "shots": 0, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": Sim.READY, "pick_round": read.round_no}
	read.controls("rosie", says)
	for i in 60:
		read.step(1.0 / 60.0)
	var over_net := Codec.unpack_snapshot(Codec.pack_snapshot(read.snapshot()))
	check("one ready player waits for the other", read.ph == Sim.Ph.DRAFT and over_net.tanks[0].ready and not over_net.tanks[1].ready)
	ui.refresh(read.snapshot(), read.roster())
	check("and sees who that is", ui.ready_button.text == "Waiting for " + read.tanks[1].name)
	read.set_away("dave")
	read.step(1.0 / 60.0)
	check("nobody waits for someone who dropped out", read.ph == Sim.Ph.COUNT)
	ui.refresh(read.snapshot(), read.roster())
	check("the button goes away", not ui.ready_button.visible)
	ui.set_session(0, true)

	# The boss keeps the title until the next round, so a challenger who wins is told they are next.
	duo.to_lobby()
	duo.set_mode(3)
	duo.start_match()
	duo.boss = 1
	duo.winner = 0
	duo.ph = Sim.Ph.OVER
	ui.refresh(duo.snapshot(), duo.roster())
	check("landing the final hit makes you the next boss", ui.hud._low.text == "You are the next boss!")
	duo.winner = 1
	ui.refresh(duo.snapshot(), duo.roster())
	check("a boss who survives wins the round", ui.hud._low.text == "The boss wins the round")

	# A player who leaves while everyone is choosing.
	sim.add("late", "Late")
	sim._start_draft()
	ui.my_colour = -1
	ui.refresh(sim.snapshot(), sim.roster())
	sim.remove("late")
	ui.refresh(sim.snapshot(), sim.roster())
	check("someone leaving leaves their card to a bot", ui.draft._seats.size() == 3 and ui.roster.players[2].away)
	sim.tanks[2].away = false
	sim.remove(sim.tanks[2].id)
	ui.refresh(sim.snapshot(), sim.roster())
	check("a bot that is taken out takes its card along", ui.draft._seats.size() == 2)
	check("the version is read from the code", Newest.read(FileAccess.get_file_as_string("res://scripts/net.gd")) == [Net.VERSION, Net.BUILD] and Newest.read("404: Not Found").is_empty())
	check("no word of a new version without one", not ui.menu._get.visible)
	ui.show_newer("99.1")
	check("a newer version has a button", ui.menu._get.visible and ui.menu._get.text == "Get version 99.1")
	ui.menu.hide_name()
	ui._restyle()
	check("also after a change of theme", ui.menu._get.visible)
	check("and the name stays hidden behind the title scene", not ui.menu._title.visible)
	ui.show_menu("Lost the connection to the host.")
	check("losing the connection explains itself", ui.menu.visible and ui.menu._note.visible)

	# An unfinished match, and one that stands still.
	ui.show_way_back("Back to Sam's game", "Host it myself")
	check("both ways to go on with a match", find_button(ui.menu, "Back to Sam's game") != null and find_button(ui.menu, "Host it myself") != null)
	ui.show_way_back("")
	check("and neither without one", not ui.menu._back.get_parent().visible)
	ui.play_on_pressed.connect(func(): got.append(["play on"]))
	var wait := Sim.new(2)
	wait.add("me", "Rosie")
	wait.add("k", "Sam")
	wait.start_match()
	ui.set_session(0, true)
	ui.refresh(wait.snapshot(), wait.roster())
	ui.show_hold({"title": "Lost touch with Sam", "text": "It waits.", "buttons": [["Play on with bots", "play_on_pressed"]]})
	await get_tree().process_frame
	await get_tree().process_frame
	check("a paused match says so, and keys don't drive", ui.hold.visible and ui.wants_keyboard())
	ui._restyle()
	await get_tree().process_frame
	await get_tree().process_frame
	await click(find_button(ui.hold, "Play on with bots"))
	check("the player can play on, also after a change of theme", got.pop_back() == ["play on"])
	await press(KEY_ESCAPE)
	check("the menu opens over it", ui.pause.visible)
	await press(KEY_ESCAPE)
	ui.show_hold({})
	check("and it goes away", not ui.hold.visible)
	ui.show_menu()

	# Joining by address.
	got.clear()
	ui.show_menu()
	await get_tree().process_frame
	ui.show_menu("Nobody answered at that address.")
	ui.join.open()
	ui.join.tell("Nobody answered at that address.")
	await get_tree().process_frame
	check("a failure explains itself on the sheet", ui.join._note.is_visible_in_tree())
	check("after a failure the address is still there", ui.join._address.text == "10.0.0.7:24642" and not ui.join._join.disabled)
	DisplayServer.clipboard_set("no address in here, 1.2.3 either")
	await click(find_button(ui, "Paste address"))
	check("pasting something else says what to copy", ui.join._address.text == "10.0.0.7:24642" and "Copy the message" in ui.join._note_text.text)
	DisplayServer.clipboard_set("Come play! 203.0.113.25:24642 192.168.1.20:24642.")
	await get_tree().process_frame
	await click(find_button(ui, "Paste address"))
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		check("pasting takes the addresses out of a message", ui.join._address.text == "203.0.113.25:24642 192.168.1.20:24642" and not ui.join._join.disabled)
	var home := Sim.new(2)
	home.add("me", "Rosie")
	var info := {"address": "203.0.113.25:24642", "invite": "203.0.113.25:24642 192.168.1.20:24642", "outside": true, "port": 24642, "door": Net.Door.ASKING}
	ui.set_online({})
	ui.set_session(0, true)
	ui.refresh(home.snapshot(), home.roster())
	check("the address can't be copied before the router has answered", ui.lobby._way_in.visible and ui.lobby._copy.disabled)
	ui.set_online(info)
	check("nor while it is being asked", ui.lobby._copy.disabled and "Asking" in ui.lobby._status.text)
	info.door = Net.Door.SHUT
	ui.set_online(info)
	check("the lobby says when friends can't get in, and which port to forward", "didn't open" in ui.lobby._status.text)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await click(find_button(ui.lobby, "Help"))
	check("Help says what to do, and which port to forward", ui.let_in.visible and ui.let_in._shown.any(func(t): return "24642" in t))
	await get_tree().process_frame
	await get_tree().process_frame
	await click(find_button(ui.let_in, "Back"))
	check("the address starts hidden but can be copied", not "203" in ui.lobby._where.text and not ui.lobby._copy.disabled)
	await get_tree().process_frame
	await click(find_button(ui, "Show"))
	check("Show shows it", ui.lobby._where.text == "203.0.113.25:24642")
	await click(find_button(ui.lobby, "Copy invite"))
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		check("Copy copies every way in", Net.parse(DisplayServer.clipboard_get()) == Net.parse(info.invite))
	info.door = Net.Door.OPEN
	ui.set_online(info)
	check("and when they can", ui.lobby._status.text.begins_with("Friends can join"))
	info.door = Net.Door.SHUT
	info.proven = true
	ui.set_online(info)
	check("a friend who came in proves that friends can", ui.lobby._status.text.begins_with("Friends can join"))
	info.trouble = "A friend tried to join with an older version."
	ui.set_online(info)
	check("someone who couldn't get in matters more", ui.lobby._status.text == info.trouble)
	ui.set_session(1, false)
	ui.refresh(home.snapshot(), home.roster())
	check("guests see no address", not ui.lobby._way_in.visible)
	ui.show_menu()

	# Friends from before, and games that are open.
	for f in Hosts.all():
		Hosts.forget(f.room)
	Hosts.remember("Mort", "203.0.113.9:24642", "203.0.113.9:24642")
	Hosts.remember("Rosie", "203.0.113.7:24642", "203.0.113.7:24642")
	ui.nearby = Nearby.new()
	var game := func(called, at): return {"name": called, "players": 2, "seats": 4, "version": Net.VERSION, "full": false, "at": [[at, 24642]], "missed": 0}
	ui.show_nearby()
	check("nothing is open yet", ui.menu._join.text == "Join a friend" and ui.join.entries().map(func(e): return e.name) == ["Rosie", "Mort"])
	ui.nearby.games = {"a": game.call("", "203.0.113.9")}
	ui.show_nearby()
	check("the title says when a friend's game is open", ui.menu._join.text == "Join Mort: open now")
	ui.nearby.games.b = game.call("Dave", "192.168.1.30")
	ui.show_nearby()
	check("open games come first", ui.join.entries().map(func(e): return e.name) == ["Mort", "Dave", "Rosie"])
	ui.join.open()
	await get_tree().process_frame
	await get_tree().process_frame
	got.clear()
	await click(find_button(ui.join._list, "Join"))
	check("one click joins it", got.size() > 0 and got.pop_back()[2] == "203.0.113.9:24642" and not ui.join.visible)
	ui.join.open()
	await get_tree().process_frame
	await get_tree().process_frame
	await click(find_button(ui.join, "Forget"))
	await get_tree().process_frame
	check("a friend can be forgotten", Hosts.all().map(func(f): return f.name) == ["Rosie"])
	ui.nearby.free()
	ui.nearby = null
	ui.show_menu()

	# Every screen has a button that leads out, and it works.
	ui.cancel_pressed.connect(func(): got.append(["cancel"]))
	got.clear()
	ui.set_busy("Joining...")
	await click(find_button(ui, "Back"))
	check("connecting: Back", got.pop_back() == ["cancel"])
	await press(KEY_ESCAPE)
	check("connecting: Esc", got.pop_back() == ["cancel"])
	for host in [true, false]:
		var way := Sim.new(2)
		way.add("me", "Rosie")
		way.add("dave", "Dave")
		ui.show_menu()
		ui.set_session(0, host)
		check("before the first news from the host there is a Menu button", find_button(ui, "Menu (Esc)") != null)
		ui.refresh(way.snapshot(), way.roster())
		await get_tree().process_frame
		await click(find_button(ui, "Back"))
		check("lobby: Back", got.pop_back() == ["leave"])
		way.start_match()
		for ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT, Sim.Ph.OVER, Sim.Ph.DRAFT]:
			way.ph = ph
			if ph == Sim.Ph.DRAFT:
				way.winner = 0
				way._start_draft()
			ui.refresh(way.snapshot(), way.roster())
			await get_tree().process_frame
			await click(find_button(ui, "Menu (Esc)"))
			await get_tree().process_frame
			await click(find_button(ui.pause, "End the game for everyone" if host else "Main menu"))
			check("phase %d: Menu, then leave" % ph, got.pop_back() == ["leave"] and not ui.pause.visible)
		way.winner = 0
		way.ph = Sim.Ph.WIN
		ui.refresh(way.snapshot(), way.roster())
		await get_tree().create_timer(0.1).timeout
		await click(find_button(ui.awards, "Main menu"))
		check("awards: Main menu", got.pop_back() == ["leave"])
	ui.show_menu()

	# Pointing at a card plays a scene of it, and every card can play one, on a bare tank and on one with a few cards.
	var shown := UiCard.new(Cards.at("split"))
	shown.tries = [[], Custom.plain(), 0]
	add_child(shown)
	shown._raise(true)
	check("pointing at a card shows it in action", shown._scene != null and shown._scene.sim.tanks[0].cards == [Cards.at("split")])
	shown._raise(false)
	check("and only then", shown._scene == null)
	shown.queue_free()
	var idle := []
	for c in Cards.LIST.size():
		if Cards.LIST[c].has("gone") or not UiTryOut.shows(c):
			continue
		for has in [[], [Cards.at("boom"), Cards.at("hat")]]:
			var play := UiTryOut.new(c, has, Custom.normal(), 1)
			play.size = Vector2(268, 156)
			play.begin()
			var did := 0
			for i in 60 * 7 if has.is_empty() else 60 * 3:
				play.step()
				did = maxi(did, play._seen)
			if did < 2:
				idle.append(Cards.LIST[c].id)
			play.free()
	check("every card can play a scene %s" % [idle], idle.is_empty())
	var wordy := Cards.LIST.filter(func(c): return not c.has("gone") and c.text.split(" ").size() > 15)
	check("no card takes long to read %s" % [wordy.map(func(c): return c.id)], wordy.is_empty())

	# Every card, with every strip it can carry, and every fusion and rule, fits its space.
	var longest := ""
	for c in Cards.laws():
		if Cards.LIST[c].name.length() > longest.length():
			longest = Cards.LIST[c].name
	var tight := []
	for c in Cards.LIST.size():
		var hands := [[], [c]]
		for f in Cards.FUSIONS:
			if Cards.LIST[c].id in f.need:
				hands.append([Cards.at(f.need[0] if f.need[1] == Cards.LIST[c].id else f.need[1])])
				hands.append(["split", "homing", "boom", "grow", "rapid", "gnome"].map(func(id): return Cards.at(id)) + hands[-1])
		for hand in hands:
			var card := UiCard.new(c)
			if Cards.LIST[c].kind == "rule":
				card.note = "Replaces " + longest
			else:
				card.compare(hand)
			for large in [false, true]:
				UiLook.bigger = large
				var called: String = Cards.LIST[c].name + (" in large text" if large else "")
				if not card.layout().fits and not tight.has(called):
					tight.append(called)
			UiLook.bigger = false
			card.free()
	check("every card's words fit, whatever the tank has %s" % [tight], tight.is_empty())
	var wide := []
	for c in Cards.LIST.size():
		for held in [[], [c], _odd(c)]:
			for l in (StatSheet.card(c, held) if Cards.LIST[c].kind != "rule" else []):
				if UiTrade.fit(l[1], l[2], l[3]) < UiTrade.LETTERS - 2 and not wide.has(l):
					wide.append(l)
	check("every plus and minus fits on a line %s" % [wide], wide.is_empty())
	var rule_names: Array = Cards.laws().map(func(c):
		var t := UiLook.tag(Cards.LIST[c].name, UiLook.KINDS.rule, 18)
		add_child(t)
		var w := t.get_combined_minimum_size().x
		t.queue_free()
		return w)
	rule_names.sort()
	var widest := 0.0
	for w in rule_names.slice(-Cards.MAX_RULES):
		widest += w + 8.0
	check("the longest %d rules fit beside the dials (%d of 900)" % [Cards.MAX_RULES, widest], widest <= 900.0)

	# A whole match of bots, every phase, as a watcher.
	sim = Sim.new(3)
	for i in 4:
		sim.add("bot%d" % i, "Bot %d" % i, true)
	ui.set_session(2, true, true)
	sim.start_match()
	var phases := {}
	var seen := 0
	for i in 60 * 900:
		sim.step(1.0 / 60.0)
		phases[sim.ph] = true
		var s := sim.snapshot()
		ui.refresh(s, sim.roster())
		for e in s.events:
			if e[0] > seen:
				seen = e[0]
				ui.game_event(e)
		if i % 60 == 0:
			await get_tree().process_frame
		if sim.ph == Sim.Ph.WIN:
			break
	check("a full match reaches the awards", ui.awards.visible and sim.ph == Sim.Ph.WIN and phases.size() == 5)
	await get_tree().create_timer(2.5).timeout
	await click(find_button(ui.awards, "Main menu"))
	check("leave is reported", got.pop_back() == ["leave"])

	# A custom match: the host changes it, everyone sees what is different.
	var own := Sim.new(3)
	for n in ["me", "dave"]:
		own.add(n, n)
	ui.custom_changed.connect(func(c): own.set_custom(c))
	ui.set_session(0, true)
	ui.refresh(own.snapshot(), own.roster())
	await get_tree().process_frame
	check("a normal match says nothing about rules", not ui.lobby._custom.visible)
	await click(find_button(ui, "Match rules"))
	check("the rules open, and keys there are not driving", ui.match_rules.visible and ui.wants_keyboard())
	await click(find_button(ui.match_rules, "Surprise me"))
	ui.refresh(own.snapshot(), own.roster())
	check("a surprise is something else", not Custom.is_normal(own.custom))
	await click(ui.match_rules._cells[1][0])
	ui.refresh(own.snapshot(), own.roster())
	check("one click sets up a preset", own.custom == Presets.make(Presets.LIST[1]) and ui.match_rules._cells[1][0].theme_type_variation == "OnButton")
	check("and the lobby says which", ui.lobby._called.text == Presets.LIST[1].name)
	for i in Presets.OWN:
		Presets.drop(i)
	ui.match_rules._turn_to(0)
	for r in Custom.ROWS:
		ui.match_rules._values[r.id][0].mouse_entered.emit()
		ui.refresh(own.snapshot(), own.roster())
		await get_tree().process_frame
		check("pointing at %s says what it does" % r.id, ui.match_rules._hint.text == UiMatchRules.ROW_TIPS.get(r.id))
	ui.match_rules._turn_to(UiMatchRules.PRESETS)
	await get_tree().process_frame
	await get_tree().process_frame
	await click(ui.match_rules._keep[0])
	await get_tree().process_frame
	await get_tree().process_frame
	var line: LineEdit = ui.match_rules._body.find_children("*", "LineEdit", true, false)[0]
	line.text = ""
	await click(line)
	await press(KEY_Z, "Z".unicode_at(0))
	check("your own is kept, under the name you type", Presets.own()[0].name == "Z" and Presets.own()[0].custom == own.custom)
	await click(find_button(ui.match_rules, "Normal rules"))
	ui.refresh(own.snapshot(), own.roster())
	check("normal rules can't be saved", Custom.is_normal(own.custom) and ui.match_rules._keep[0].disabled)
	await click(find_button(ui.match_rules, "Use"))
	ui.refresh(own.snapshot(), own.roster())
	check("and comes back with one click", own.custom == Presets.own()[0].custom)
	await click(find_button(ui.match_rules, "Delete"))
	check("deleting asks first", not Presets.own()[0].is_empty())
	await click(find_button(ui.match_rules, "Sure?"))
	await get_tree().process_frame
	check("then does it", Presets.own()[0].is_empty())
	await click(find_button(ui.match_rules, "Normal rules"))
	ui.refresh(own.snapshot(), own.roster())
	await click(find_button(ui.match_rules, "Numbers"))
	await click(find_button(ui.match_rules, "150%"))
	ui.refresh(own.snapshot(), own.roster())
	check("the host changes the health", own.custom.health == 150 and "Just for fun" in ui.match_rules._hint.text)
	for page in [UiMatchRules.PRESETS, 1, 2, 3, 4]:
		ui.match_rules._turn_to(page)
		await get_tree().process_frame
		await get_tree().process_frame
		var sheet: Rect2 = ui.match_rules._body.get_parent().get_parent().get_parent().get_global_rect()
		check("page %d fits the screen %s" % [page, sheet], sheet.size.y <= 700.0 and sheet.size.x <= 1240.0)
	await click(ui.match_rules._pieces[0])
	ui.refresh(own.snapshot(), own.roster())
	check("a click takes a map out", own.custom.maps == [0] + Maps.spares() and find_button(ui.match_rules, "Maps %d/%d" % [Custom.all_maps().size() - 1 - Maps.spares().size(), Custom.all_maps().size()]) != null)
	await click(find_button(ui.match_rules, "All off"))
	ui.refresh(own.snapshot(), own.roster())
	check("one map always stays in", own.custom.maps.size() == Custom.all_maps().size() - 1)
	await click(find_button(ui.match_rules, "All on"))
	ui.refresh(own.snapshot(), own.roster())
	check("all of them go back in", own.custom.maps.is_empty())
	await press(KEY_ESCAPE)
	check("Esc closes the rules, not the lobby", not ui.match_rules.visible and not ui.pause.visible)
	own.set_custom(Custom.normal())
	ui.refresh(own.snapshot(), own.roster())
	await click(find_button(ui, "Match rules"))
	await get_tree().process_frame
	await click(find_button(ui.match_rules, "Same as last time"))
	check("last time's rules are one click away", own.custom.health == 150)
	await click(find_button(ui.match_rules, "Back"))
	ui.set_session(1, false)
	ui.refresh(own.snapshot(), Codec.unpack_roster(Codec.pack_roster(own.roster(), 1)))
	await get_tree().process_frame
	check("guests read what changed", ui.lobby._custom.is_visible_in_tree() and ui.lobby._changes.text == ui.lobby._sentence(["150% health", "%d more maps" % Maps.spares().size()]) and ui.lobby._fun.visible)
	check("beside the lobby, not over it", not ui.lobby._custom.get_global_rect().intersects(ui.lobby.get_child(0).get_global_rect()))
	await click(find_button(ui, "See all"))
	await get_tree().process_frame
	await click(find_button(ui.match_rules, "200%"))
	check("and can look but not touch", ui.match_rules.visible and own.custom.health == 150 and not ui.match_rules._reset.visible)
	own.start_match()
	ui.refresh(own.snapshot(), Codec.unpack_roster(Codec.pack_roster(own.roster(), 1)))
	check("the sheet closes when the match starts", not ui.match_rules.visible)

	_objective()
	await _adventure()
	print("All good" if bad == 0 else "%d wrong" % bad)
	get_tree().quit(bad)


## The banner and the strip under the scores say what to do on every map with a goal.
func _objective() -> void:
	var s := Sim.new(5)
	for i in 4:
		s.add("p%d" % i, ["Rosie", "Dave", "Gandolf", "Hexy"][i])
	s.start_match()
	var show := func():
		ui.refresh(s.snapshot(), Codec.unpack_roster(Codec.pack_roster(s.roster(), s.tanks[0].c)))
	ui.set_session(s.tanks[0].c, false)
	for kind in SimGoal.KINDS:
		s.map_bag = [Maps.LIST.find_custom(func(m): return m.get("win", {}).get("kind", "") == kind)]
		s.start_round()
		show.call()
		check(kind + ": the banner says what to do", ui.hud._banner.text == UiObjective.job(ui)[0] and "last one standing" in ui.hud._also.text and not "%" in ui.hud._banner.text + ui.hud._under.text)
		s.ph = Sim.Ph.FIGHT
		show.call()
		check(kind + ": and the fight goes on saying it", ui.hud.objective.visible and ui.hud.objective._text.text != "")
		if kind == "trophy":
			var before: String = ui.hud.objective._text.text
			s.goal_by = s.tanks[0]
			show.call()
			check("whoever has the trophy reads where to take it", "home" in ui.hud.objective._text.text and before != ui.hud.objective._text.text)
			s.goal_by = s.tanks[1]
			show.call()
			check("the others read whom to stop", "Stop Dave" in ui.hud.objective._text.text)
			s.tanks[0].alive = false
			show.call()
			check("nobody who is out is told to do anything", ui.hud.objective._text.text == "Dave has the trophy")
	s.goal = {}
	s.map = 0
	s.twist = -1
	for t in s.tanks:
		t.alive = true
	show.call()
	check("a plain round has no strip", not ui.hud.objective.visible)


## The solo adventure: every kind of screen is shown from one Dictionary and says what was picked.
func _adventure() -> void:
	ui.quest_pressed.connect(func(n, fresh): got.append(["quest", n, fresh]))
	ui.quest_chosen.connect(func(k): got.append(["chosen", k]))
	var picked := func(): return got.any(func(g): return g[0] == "chosen")
	ui.quest_reroll.connect(func(): got.append(["reroll"]))
	ui.quest_again.connect(func(): got.append(["again"]))
	ui.show_menu()
	await click(find_button(ui, "Solo adventure"))
	check("the title opens the adventure's sheet", ui.quest_start.visible)
	await get_tree().process_frame
	await click(find_button(ui.quest_start, "Hard"))
	check("which sets how hard it is", ui.options.bots == 2)
	await click(find_button(ui.quest_start, "Normal"))
	await click(find_button(ui.quest_start, "Start"))
	check("and starts a run", got.pop_back() == ["quest", ui.player_name, true] and not ui.quest_start.visible)
	ui.quest_saved = {"chapter": 1, "hearts": 2}
	await get_tree().process_frame
	ui.quest_start.open()
	await get_tree().process_frame
	await get_tree().process_frame
	await click(find_button(ui.quest_start, "Continue, chapter 2"))
	check("or goes on with the saved one", got.pop_back() == ["quest", ui.player_name, false])
	ui.quest_saved = {}
	var view := {"at": "map", "chapters": [{"name": "The Craft Table", "place": "craft", "boss": "King Cardboard"}, {"name": "The Railway", "place": "rail", "boss": "Baron von Boom"}],
		"chapter": 0, "stops": [["fight"], ["fight", "rest"], ["boss"]], "taken": [], "hearts": 2, "max_hearts": 3, "cards": [Cards.at("boomer")], "finds": ["nothing_like_it"]}
	ui.show_quest(view)
	check("the map is up, and keys there are not driving", ui.quest.visible and ui.wants_keyboard() and not ui.hud.visible and not ui.lobby.visible)
	await press(KEY_SPACE)
	check("a key still held from the battle does nothing", not picked.call())
	await get_tree().create_timer(0.8).timeout
	await press(KEY_SPACE)
	await get_tree().create_timer(0.8).timeout
	check("Space goes to the only stop", got.pop_back() == ["chosen", 0])
	check("a line says that Tab explains what you carry", ui.quest._look_up.visible)
	ui.toast.add(0)
	await get_tree().create_timer(0.6).timeout
	var note: Control = ui.toast.get_child(-1)
	check("a notice stays clear of the Go button", ui.quest._go and not note.get_global_rect().intersects(ui.quest._go.get_global_rect()))
	note.position.x = 900.0  # where a battle puts it
	await get_tree().process_frame
	await get_tree().process_frame
	check("also one left over from a battle", note.position.x < 100.0)
	note.queue_free()
	view.taken = [0]
	ui.show_quest(view)
	await get_tree().create_timer(0.8).timeout
	await click(ui.quest._trail._buttons[1])
	await click(ui.quest._trail._buttons[0])
	await get_tree().create_timer(0.8).timeout
	check("a click picks one of two ways, once", got.pop_back() == ["chosen", 1] and not picked.call())
	view.merge({"at": "cards", "offer": [Cards.at("boom"), Cards.at("bless"), Cards.at("boomer")], "rerolls": 1}, true)
	ui.show_quest(view)
	check("cards say what they fuse with, and which you have", ui.quest._hand[0].note_hot and ui.quest._hand[2].note == UiCard.ANOTHER)
	await get_tree().create_timer(0.8).timeout
	await click(find_button(ui, "Swap these for others (1 left)"))
	check("an offer can be swapped", got.pop_back() == ["reroll"])
	await press(KEY_2)
	await get_tree().create_timer(0.7).timeout
	check("a number key picks a card", got.pop_back() == ["chosen", 1])
	view.merge({"at": "treasure", "offer": ["one", "two", "three"]}, true)
	ui.show_quest(view)
	await get_tree().create_timer(0.8).timeout
	await press(KEY_ESCAPE)
	await press(KEY_1)
	check("not while the menu is open", ui.pause.visible and not picked.call())
	await press(KEY_ESCAPE)
	await click(ui.quest._hand[2])
	await get_tree().create_timer(0.7).timeout
	check("a click picks a treasure", got.pop_back() == ["chosen", 2])
	view.merge({"at": "lost", "stats": [["Battles won", "3"]]}, true)
	ui.show_quest(view)
	await get_tree().create_timer(0.8).timeout
	await click(find_button(ui, "New run"))
	check("the end of a run offers another", got.pop_back() == ["again"])
	await click(find_button(ui, "Main menu"))
	check("or the way out", got.pop_back() == ["leave"])
	var fight := Sim.new(3)
	fight.add("me", "me")
	fight.add("foe", "Foe", true)
	fight.start_match()
	ui.show_quest({})
	var all := fight.roster()
	all.quest = {"title": "Chapter 1: The Craft Table", "hearts": 2, "max_hearts": 3, "big": "Fight 2"}
	ui.refresh(fight.snapshot(), all)
	check("a battle shows the chapter and the hearts, not scores", ui.hud.visible and not ui.quest.visible and ui.hud._chips.get_child_count() == 2 and ui.hud._banner.text == "Fight 2")
	ui.show_quest(view)
	ui.show_menu()
	check("the title has none of it", not ui.quest.visible and ui.quest_view.is_empty())


## A tank with a card that fuses with this one, and some that make long numbers.
func _odd(card: int) -> Array:
	var out := [Cards.at("dice"), Cards.at("dice")]
	for f in Cards.FUSIONS:
		if Cards.LIST[card].id in f.need:
			out.append(Cards.at(f.need[0] if f.need[1] == Cards.LIST[card].id else f.need[1]))
	return out
