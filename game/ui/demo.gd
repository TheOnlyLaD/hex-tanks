extends Node2D
## Plays the real game rules with bots and a flat arena, to look at every screen without the 3D game or a second computer.
## Open ui/demo.tscn in Godot and press F6. F1 to F8 jump to a screen.
## With "-- --shots=<folder>" it saves a picture of each screen and closes. "--only=menu,lobby" saves just those. "--big" shows large text.

var sim := Sim.new(3)
var ui: Ui
var seen := 0
var seq := 0
var picked := -1
var paused := false
var long_names := false
var quest := {}            ## what a battle of the adventure adds to the roster


func _ready() -> void:
	ui = load("res://ui/ui.tscn").instantiate()
	add_child(ui)
	ui.practice_pressed.connect(func(n): _open(n, true, 3))
	ui.alone_pressed.connect(func(n): _open(n, true, 3))
	ui.host_pressed.connect(func(n): _open(n, false, 0))
	ui.join_pressed.connect(func(_n, _address): ui.set_busy("Joining..."))
	ui.cancel_pressed.connect(func(): ui.set_busy(""))
	ui.leave_pressed.connect(func(): ui.show_menu())
	ui.quit_pressed.connect(func(): get_tree().quit())
	ui.start_pressed.connect(func(): sim.start_match())
	ui.add_bot_pressed.connect(func(): sim.add("bot%d" % randi(), ["Gandolf", "Hexy", "Wandalf", "Mort"][randi() % 4], true))
	ui.remove_bot_pressed.connect(func(c): sim.remove(sim.by_colour(c).id))
	ui.mode_changed.connect(func(n): sim.set_mode(n))
	ui.mix_pressed.connect(func():
		Modes.mix(sim)
		ui.my_colour = sim.find("me").c)
	ui.custom_changed.connect(func(c): sim.set_custom(c))
	ui.remove_player_pressed.connect(func(c): sim.kick(sim.by_colour(c).id))
	ui.keep_pressed.connect(func(): sim.call("keep_playing"))
	ui.lobby_pressed.connect(func(): sim.to_lobby())
	ui.length_changed.connect(func(n): sim.set_length(n))
	ui.card_picked.connect(func(k): picked = k)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots(a.trim_prefix("--shots="))
		if a == "--big":
			ui.options.set_big_text(true)
		if a == "--long":
			long_names = true


func _open(n: String, solo: bool, bots: int) -> void:
	sim = Sim.new(3)
	seen = 0
	sim.add("me", n)
	for i in bots:
		sim.add("bot%d" % i, ["Gandolf", "Hexy", "Wandalf"][i], true)
	ui.set_session(0, true, solo)
	if solo:
		sim.start_match()


func _physics_process(dt: float) -> void:
	if not ui.in_menu and not paused:
		var me := sim.find("me")
		if me:
			var held := not ui.wants_keyboard()
			seq += 1
			var move := Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
			sim.controls("me", {"k": seq, "move": move if held else Vector2.ZERO, "aim": me.pos.angle_to_point(get_global_mouse_position()),
				"fire": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and held, "shots": 0, "wards": me.wards, "hops": me.hops, "taunts": 0, "taunt_kind": 0,
				"pick": picked, "pick_round": sim.round_no if picked >= 0 else -1})
		sim.step(dt)
		if sim.ph != Sim.Ph.DRAFT:
			picked = -1
	if not ui.in_menu:
		_push()
	queue_redraw()


func _push() -> void:
	var s := sim.snapshot()
	var all := sim.roster()
	if quest:
		all.quest = quest
	ui.refresh(s, all)
	for e in s.events:
		if e[0] > seen:
			seen = e[0]
			ui.game_event(e)


func _draw() -> void:
	for x in 16:
		for y in 9:
			draw_rect(Rect2(x * 80, y * 80, 80, 80), Color("2a7f86") if (x + y) % 2 else Color("2f8a90"))
	for w: Maps.Solid in Sim.live_walls(sim.map, sim.broken, sim.t):
		if w.is_round:
			draw_line(w.a, w.b + Vector2(0.1, 0), Shapes.STONE, w.r * 2.0)
		else:
			draw_rect(w.rect, Shapes.STONE)
	for b in sim.bolts:
		draw_circle(b.pos, b.r, UiLook.player(b.o.c))
	for t in sim.tanks:
		if t.alive:
			draw_circle(t.pos, t.s.r + 3, Shapes.INK)
			draw_circle(t.pos, t.s.r, UiLook.player(t.c))
			draw_line(t.pos, t.pos + Vector2.from_angle(t.aim) * 34, Shapes.INK, 7)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and e.keycode >= KEY_F1 and e.keycode <= KEY_F8:
		stage(["menu", "lobby", "count", "hand", "table", "fusion", "awards", "awards_guest", "settings"][e.keycode - KEY_F1])


## Sets up one screen with believable data.
func stage(what: String) -> void:
	if what == "awards_starter":
		stage("awards")
		_push()
		ui.awards._open(true)
		return
	seed(4)
	paused = false
	picked = -1
	ui.peek.set_process(true)
	quest = {}
	if what == "settings_access":
		stage("settings")
		ui.settings.turn_to(1)
		return
	if what == "peek":
		stage("hand_only")
		_push()
		ui.peek.set_process(false)
		ui.peek.visible = true
		ui.peek.refresh()
		return
	var shown_page := 0
	if what.begins_with("feats"):  # feats3 is the third page
		shown_page = maxi(1, int(what.trim_prefix("feats"))) - 1
		what = "feats"
	if what in ["menu", "settings", "looks", "feats", "stats", "friends", "fusions"]:
		ui.show_menu()
		if what == "looks":
			ui.look = Looks.clean([9, 2, 3, 3])
			ui.garage.open()
		if what == "settings":
			ui.settings.open()
		if what in ["feats", "stats", "friends", "fusions"]:
			_friends()
			ui.trophies.open()
			ui.trophies._turn_to(["feats", "stats", "friends", "fusions"].find(what), shown_page)
		return
	if what.begins_with("quest"):
		_quest(what)
		return
	if what in ["news", "news_count"]:
		ui.toast.say.call_deferred("Streak over" if what == "news" else "Old scores", "Maximilianus ends your run of 4 wins." if what == "news" else "You lead Bob 12 to 9.\nMaximilianus leads you 29 to 12.")
		what = "awards" if what == "news" else "count"
	if what == "players":
		stage("fight")
		sim.tanks[3].bot = false
		_push()
		ui.chat_sheet.open()
		return
	var last := what.ends_with("_last")  # somebody needs a single point
	what = what.trim_suffix("_last")
	var half := what == "over_half"
	if half:
		what = "over"
	ui.show_menu()
	_open("Rosie", false, 0)
	sim.set_length(1)
	if what == "lobby_alone":  # the host, before anyone has come
		ui.set_online({"address": "203.0.113.125:24642", "invite": "", "outside": true, "port": 24642, "door": Net.Door.OPEN})
		return
	if what == "lobby_solo":
		ui.set_session(0, true, true)
		sim.add("bot1", "Gandolf", true)
		return
	if what == "lobby_teams":
		sim.set_mode(1)
		sim.add("friend", "WWWWWWWWWWWW" if long_names else "Big Dave").ready = true
		sim.tonight = {"Rosie": 1, sim.tanks[1].name: 2}
		return
	if what in ["count_teams", "fight_teams", "rule_teams", "rule_out_teams", "table_teams", "table_out_teams", "awards_teams"]:
		sim.set_mode(1)
		what = what.trim_suffix("_teams")
	elif what in ["count_boss", "over_boss", "lobby_boss"]:
		sim.set_mode(3)
		what = what.trim_suffix("_boss")
	elif what in ["count_hat", "fight_hat", "lobby_hat"]:
		sim.set_mode(4)
		what = what.trim_suffix("_hat")
	elif what in ["count_ball", "fight_ball", "lobby_ball"]:
		sim.set_mode(5)
		what = what.trim_suffix("_ball")
	elif what == "fight_goal_teams":
		sim.set_mode(1)
	elif what == "count_chaos":
		sim.set_mode(2)
	if what in ["lobby_custom", "guest_custom", "match_rules", "match_cards", "match_maps", "match_guest", "presets", "preset_rules", "preset_lobby"]:
		sim.add("friend", "Big Dave")
		sim.set_mode(1 if what == "lobby_custom" else 0)
		sim.set_custom({"health": 150, "damage": 100, "speed": 130, "cards": 2, "rules": 1, "off": [1, 6, 14, 28, 30, 45, 60, 77], "maps": [2, 9, 10]})
		if "guest" in what:
			ui.set_session(1, false)
		_push()
		if what.begins_with("preset"):
			sim.set_custom(Presets.make(Presets.LIST[0]))
			Presets.keep(0, "Dave's mess", Presets.surprise())
			_push()
		if what.begins_with("match") or what in ["presets", "preset_rules"]:
			ui.match_rules.open()
			ui.match_rules._turn_to({"match_cards": 1, "match_maps": 4, "match_guest": 3, "presets": UiMatchRules.PRESETS, "preset_rules": 3}.get(what, 0))
			if what == "match_rules":
				ui.match_rules.refresh()
				ui.match_rules._explain("classes")  # the longest of the tips
		return
	if what in ["lobby", "lobby_starter"]:
		ui.starter = 0 if what == "lobby_starter" else -1
		sim.add("friend", "Big Dave").ready = true
		sim.add("friend2", "WWWWWWWWWWWW" if long_names else "Ann")
		sim.add("bot1", "Gandolf", true)
		sim.tonight = {"Rosie": 1, sim.tanks[1].name: 2, sim.tanks[2].name: 12 if long_names else 0}
		return
	sim.add("friend", "Big Dave")
	sim.add("bot1", "Gandolf", true)
	sim.add("bot2", "Hexy", true)
	sim.start_match()
	paused = true
	if what == "fight_long":  # playing on after a match
		sim.set("extra", 7)
		what = "fight"
	if what == "count_chaos":
		return
	sim.round_no = 4
	sim.tanks[0].wins = 1
	sim.tanks[1].wins = 2
	if Modes.need(sim.mode, sim.tanks.size()) > 1:  # one round into the next point
		for t in sim.tanks:
			t.half = int(Modes.won(sim.mode, t.c, 0))
	sim.tanks[0].cards = [Cards.at("boomer"), Cards.at("tiny"), Cards.at("wheels")]
	sim.tanks[2].cards = [Cards.at("spare"), Cards.at("quill"), Cards.at("homing")]
	if long_names:
		for i in Cards.LIST.size():  # far more cards than a real match gives anyone
			if Cards.LIST[i].kind != "rule" and i % 5 != 1:
				sim.tanks[0].cards.append(i)
				sim.tanks[1].cards.append(i)
		for t in sim.tanks:
			t.name = "WWWWWWWWWWWW"
		sim.target = 7
	sim.rules = [Cards.at("ice"), Cards.at("meteor"), Cards.at("hole")]
	var goal_kind := "ring"
	for kind in SimGoal.KINDS:
		if what.ends_with("_" + kind):
			goal_kind = kind
	if what.contains("goal"):  # a map with a goal of its own. The names are as long as they get
		for t in sim.tanks:
			t.name = "WWWWWWWWWWWW"
		sim.rules = []
		sim.map = range(Maps.LIST.size()).filter(func(m): return Maps.LIST[m].get("win", {}).get("kind", "") == goal_kind)[0]
		sim.goal = sim._goal_here()
		sim._set_out_goal()
		if not what.begins_with("count_goal"):
			sim.ph = Sim.Ph.FIGHT
			sim.goal_by = sim.tanks[1] if goal_kind in ["ring", "trophy"] else null
			for i in 4:
				sim.tanks[i].got = [1.0, 2.5, 0.0, 0.6][i] if goal_kind == "ring" else [1.0, 2.0, 0.0, 1.0][i] if goal_kind != "trophy" else 0.0
			sim.tanks[0].alive = what != "fight_goal_out"
	elif what == "count" and (Modes.teams(sim.mode) or Modes.back(sim.mode) > 0.0):
		sim.round_no = 1
		sim.rules = []
	elif what in ["count", "count_late", "count_map", "count_wanted"]:  # a round with a lot to say about it
		_push()
		sim.rules = sim.rules.slice(1) + [Cards.at("swap")]
		if what == "count_map":
			sim.map = range(Maps.LIST.size()).filter(func(m): return Maps.shoots(m))[0]
		elif what != "count":
			sim._set_twist(Twists.at("wanted" if what == "count_wanted" else "table"))
	elif what == "fight_twist":
		sim.ph = Sim.Ph.FIGHT
		for t in sim.tanks:
			t.name = "WWWWWWWWWWWW"
		sim._set_twist(Twists.at("wanted"))
	elif what == "fight_late":
		sim.ph = Sim.Ph.FIGHT
		sim.round_no = 7
		sim._set_twist(Twists.at("main"))
		for i in 3:
			sim.tanks[i].cards.append(Cards.at(["show", "dozer", "castle"][i]))
	elif what == "fight":
		sim.ph = Sim.Ph.FIGHT
		sim.tanks[3].alive = false
		sim.tanks[2].away = true
		sim.tanks[0].ward_cd = 1.2
		if Modes.hat_mode(sim.mode):
			sim.tm = 60.0
			for i in 4:
				sim.tanks[i].worn = [4.0, 11.5, 0.0, 7.0][i]
			sim.tanks[1].hat = true
		if Modes.ball_mode(sim.mode):
			sim.tm = 60.0
			sim._set_out_balls()
			for i in 4:
				sim.tanks[i].spills = [1, 3, 0, 2][i]
	elif what == "over":
		sim.ph = Sim.Ph.OVER
		sim.tm = 2.0
		sim.winner = 1
		for t in sim.tanks:
			if Modes.won(sim.mode, t.c, 1):
				t.half = 1 if half else Modes.need(sim.mode, sim.tanks.size())
		_push()
		ui.set_replay(true)
	elif what in ["hand", "hand_class", "hand_only", "hand_busy", "hand_long", "hand_santa", "hand_try", "hand_try2", "rule", "rule_out", "rule_three", "table_out", "table", "table_early", "table_santa", "table_news", "fusion"]:
		sim.winner = 0 if what in ["rule", "rule_out", "rule_three", "table_out"] else 1
		if what == "rule":
			sim.rules = [Cards.at("meteor"), Cards.at("swap"), Cards.at("fog")]
		if what in ["rule_out", "table_out"]:
			sim.rules = [Cards.at("meteor"), Cards.at("swap")]
		if what == "rule_three":  # the longest names, in a match with more rules than usual
			var long := range(Cards.LIST.size()).filter(func(c): return Cards.LIST[c].kind == "rule")
			long.sort_custom(func(a, b): return Cards.LIST[a].name.length() > Cards.LIST[b].name.length())
			sim.custom.rules = 3
			sim.rules = long.slice(0, 3)
		if what.ends_with("santa"):
			seed(4)
			sim.rules = [Cards.at("santa")]
		sim._start_draft()
		if what == "hand_class":
			sim.tanks[0].offer = [Cards.at("show"), Cards.at("dozer"), Cards.at("boom")]
		elif what == "hand_only":
			sim.tanks[0].cards = [Cards.at("dozer"), Cards.at("ram"), Cards.at("tiny")]
			sim.tanks[0].offer = [Cards.at("wrecking"), Cards.at("ram"), Cards.at("rapid")]
		elif what == "hand_busy":
			sim.tanks[0].cards = ["split", "homing", "boom", "grow", "rapid", "gnome"].map(func(id): return Cards.at(id))
			sim.tanks[0].offer = [Cards.at("twin"), Cards.at("frost"), Cards.at("ghost")]
		elif what == "hand_long":  # the longest texts
			sim.tanks[0].offer = [Cards.at("kick"), Cards.at("sugar"), Cards.at("shark")]
		elif not what in ["rule", "rule_out", "rule_three", "table_out"]:
			sim.tanks[0].offer = [Cards.at("boom"), Cards.at("plate"), Cards.at("bless")]
			sim.tanks[2].offer = [Cards.at("bouncy"), Cards.at("popper"), Cards.at("tiny")]  # nothing that could make a fusion
		if what == "hand_try2":
			sim.tanks[0].cards = ["split", "homing", "boom", "grow", "rapid", "gnome"].map(func(id): return Cards.at(id))
			sim.tanks[0].offer = [Cards.at("twin"), Cards.at("frost"), Cards.at("ghost")]
		if what in ["hand_try", "hand_try2"]:  # somebody points at the first card
			_point.call_deferred()
		if what == "rule_out":  # and here at a rule to throw out
			_point_out.call_deferred()
		if what == "table_out":
			for p in sim.tanks:
				sim.choose(p, 3 if p == sim.tanks[0] else 1)
		if what == "hand_santa":
			sim.gets(sim.tanks[0]).cards = [Cards.at("boom"), Cards.at("wheels"), Cards.at("boom")]
		if what == "table_santa":
			for p in [sim.tanks[1], sim.tanks[0], sim.tanks[3]]:
				sim.choose(p, 1)
		if what == "table_news":  # two of the others got more than a card: the longest fusion, and a class
			var need: Array = Array(Cards.FUSIONS).filter(func(f): return f.text.length() > 60)[0].need
			sim.tanks[2].cards = [Cards.at(need[0])]
			sim.tanks[2].offer = [Cards.at(need[1])]
			sim.tanks[3].offer = [Cards.at("hearse")]
			sim.choose(sim.tanks[0], 1)
			sim.choose(sim.tanks[1], 1)
			sim.choose(sim.tanks[2], 0)
			sim.choose(sim.tanks[3], 0)
		if what == "table_early":  # others are still choosing, one of them a person
			sim.choose(sim.tanks[0], 1)
			sim.choose(sim.tanks[2], 2)
		if what == "table" or what == "fusion":
			sim.choose(sim.tanks[1], 1)
			sim.choose(sim.tanks[0], 1 if what == "table" else 0)
			sim.choose(sim.tanks[2], 2)
		if what == "fusion":
			sim.choose(sim.tanks[3], 0)
			for i in 10:
				sim.step(0.02)
		if last:
			sim.target = 3
			sim.tanks[0].wins = 2
			sim.tanks[1].wins = 2
	elif what == "awards":
		sim.tanks[1].wins = 3
		sim.winner = 1
		sim.ph = Sim.Ph.WIN
		sim.tonight = {"Rosie": 1, sim.tanks[1].name: 2}
		sim.tanks[1].ready = true
		sim.awards = [[0, 1, 7], [1, 0, 84], [6, 2, 1]]


func _point_out() -> void:
	await get_tree().create_timer(0.5).timeout
	if ui.draft.choosing():
		var b: Button = ui.draft._outs()[0]
		get_viewport().warp_mouse(b.get_global_rect().get_center())
		b.mouse_entered.emit()


## A few people to have played with.
func _point() -> void:
	await get_tree().create_timer(1.0).timeout
	if ui.draft.choosing():
		var card: UiCard = ui.draft._hand.get_child(0).get_child(-1).get_child(0)
		card._raise(true)


func _friends() -> void:
	var now := int(Time.get_unix_time_from_system())
	ui.record.friends.list.clear()
	for f in [["Dan", 9, 0, 0, 0, 0, 0, 0, -1, 400], ["Maximilianus", 210, 240, 41, 12, 29, -5, 11, 3, 40], ["Cat", 31, 30, 9, 4, 4, 1, 3, 2, 3], ["Bob", 55, 42, 21, 12, 9, 4, 6, 6, 0]]:
		var e := Friends._blank(f[0])
		e.merge({"kills": f[1], "deaths": f[2], "matches": f[3], "wins": f[4], "lost": f[5], "run": f[6], "best": maxi(0, f[6]), "with": f[7], "evenings": f[8], "last": now - f[9] * 86400}, true)
		e.with_won = e["with"] / 2
		if f[8] > 0:
			e.classes = {Cards.at(["dozer", "show", "castle"][f[8] % 3]): 4}
		ui.record.friends.list.append(e)
	ui.record.sets.classes = {Cards.at("van"): 3}


## The solo adventure, with made-up runs.
func _quest(what: String) -> void:
	var v := {"at": "map", "chapter": 1, "hearts": 2, "max_hearts": 3, "health": 0.7, "finds": ["glasses", "teapot"], "cards": [Cards.at("boomer"), Cards.at("tiny"), Cards.at("wheels"), Cards.at("homing")],
		"chapters": [{"name": "The Craft Table", "place": "craft", "boss": "King Cardboard"}, {"name": "The Railway", "place": "rail", "boss": "Baron von Boom"}, {"name": "Outer Space", "place": "space", "boss": "Sir Bouncealot"},
			{"name": "The Haunted House", "place": "haunt", "boss": "Count Vacula"}, {"name": "The Fairground", "place": "fair", "boss": "The Recycler"}],
		"stops": [["fight", "contest"], ["fight", "treasure"], ["tough", "rest", "fight"], ["boss"]], "taken": [0, 1], "rules": [Cards.at("ice")]}
	match what:
		"quest_start": v.merge({"chapter": 0, "taken": [], "cards": [], "finds": [], "hearts": 3, "health": 1.0}, true)
		"quest_space": v.merge({"chapter": 2, "taken": [0]}, true)
		"quest_haunt": v.merge({"chapter": 3, "taken": [0, 0, 1]}, true)
		"quest_fair": v.merge({"chapter": 4, "taken": [0, 0]}, true)
		"quest_cards": v.merge({"at": "cards", "offer": [Cards.at("boom"), Cards.at("wheels"), Cards.at("bless")], "rerolls": 2}, true)
		"quest_rules": v.merge({"at": "cards", "text": "A new chapter needs a new house rule. It holds for everyone.", "offer": [Cards.at("ice"), Cards.at("meteor"), Cards.at("fog")]}, true)
		"quest_event", "quest_event2":
			var s := Surprises.at("print" if what == "quest_event" else "coat")
			v.merge({"at": "event", "text": s.text, "event": s}, true)
		"quest_scrap": v.merge({"at": "cards", "pick": "scrap", "text": "This one goes. Pick what you'll miss least.", "offer": [Cards.at("boom"), Cards.at("wheels"), Cards.at("bless")]}, true)
		"quest_treasure": v.merge({"at": "treasure", "offer": ["teapot", "glue", "loaf", "clock"]}, true)
		"quest_won", "quest_lost": v.merge({"at": what.trim_prefix("quest_"), "chapter": 4 if what == "quest_won" else 2,
			"stats": [["Battles won", "14"], ["Bosses beaten", "5"], ["Wizards fizzled", "37"], ["Upgrades", "11"], ["Hearts lost", "2"], ["Time", "24 min"]],
			"beaten": {"name": "Count Vacula", "left": 0.08}, "trouble": 1, "cards": range(0, 22, 2)}, true)
	ui.record.counts.quest_open = 2
	ui.record.counts.quest_won = 1
	ui.record.sets.quest_classes = {Cards.at("dozer"): 1}
	ui.quest_trouble = 2
	if what == "quest_title":
		ui.quest_saved = {"chapter": 1, "hearts": 2}
		ui.show_menu()
		return
	ui.show_menu()
	_open("Rosie", true, 1)
	paused = true
	if what == "quest_sheet":
		ui.show_menu()
		ui.quest_saved = {"chapter": 1, "hearts": 2}
		ui.quest_start.open()
	elif what in ["quest_hud", "quest_boss"]:
		sim.tanks[1].name = "Baron von Boom"
		sim.tanks[1].hp *= 0.6
		if what == "quest_boss":
			sim.boss = 1
			sim.ph = Sim.Ph.FIGHT
		quest = {"title": "Chapter 2: The Railway", "hearts": 2, "max_hearts": 3, "big": "Gandolf", "small": "House rule: Rubber Walls. Bolts bounce."}
	else:
		ui.show_quest(v)


func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait(0.5)
	var only := Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--only="))
	for s in only[0].trim_prefix("--only=").split(",") if only else ["menu", "looks", "feats", "stats", "friends", "fusions", "news", "news_count", "lobby_solo", "busy", "lost", "lobby", "guest", "count", "count_late", "count_map", "count_wanted", "count_goal", "fight_goal", "count_goal_trophy", "fight_goal_trophy", "count_goal_gems", "fight_goal_gems", "count_goal_bells", "fight_goal_bells", "count_goal_paint", "fight_goal_paint", "count_goal_tour", "fight_goal_tour", "count_goal_race", "fight_goal_race", "count_goal_pinata", "fight_goal_pinata", "fight_goal_out", "fight_twist", "fight_goal_teams", "fight", "fight_late", "over_half", "over", "hand", "hand_class", "hand_only", "hand_busy", "hand_long", "hand_santa", "hand_try", "hand_try2", "peek", "rule", "rule_out", "rule_three", "table_out", "table", "table_early", "hand_last", "rule_last", "table_last", "table_teams_last", "table_santa", "table_news", "fusion_a", "fusion", "awards", "awards_guest", "awards_starter", "lobby_alone", "waiting", "pause", "players", "lobby_teams", "count_teams", "count_chaos", "fight_teams", "rule_teams", "rule_out_teams", "table_teams", "table_out_teams", "awards_teams", "lobby_boss", "count_boss", "over_boss", "lobby_hat", "count_hat", "fight_hat", "lobby_ball", "count_ball", "fight_ball", "fight_long", "address", "address_open", "address_down", "address_stuck", "lobby_starter", "lost_address", "help_shut", "help_shared", "help_open", "help_offline", "friends_join", "friends_sheet", "settings", "settings_see", "lobby_custom", "guest_custom", "match_rules", "match_cards", "match_maps", "match_guest", "presets", "preset_rules", "preset_lobby", "quest_title", "quest_sheet", "quest_hud", "quest_boss", "quest_rules", "quest_start", "quest_map", "quest_space", "quest_haunt", "quest_fair", "quest_cards", "quest_treasure", "quest_event", "quest_event2", "quest_scrap", "quest_won", "quest_lost"]:
		match s:
			"address":
				ui.show_menu()
				ui.join._address.text = "203.0.113.125:24642"
				ui.join.check()
				ui.join.open()
			"address_open":
				stage("lobby")
				ui.lobby._shown = true
				ui.set_online({"address": "203.0.113.125:24642", "invite": "", "outside": true, "port": 24642, "door": Net.Door.OPEN})
			"address_down":
				stage("lobby_teams")
				ui.lobby._shown = true
				ui.set_online({"address": "203.0.113.125:24642", "invite": "", "outside": true, "port": 24642, "door": Net.Door.SHUT})
			"address_stuck":
				stage("lobby")
				ui.set_online({"address": "203.0.113.125:24642", "invite": "", "outside": true, "port": 24642, "door": Net.Door.OPEN, "trouble": "A friend tried to join with an older version of the game (10). Yours is 11.1. Everyone needs the same one."})
			"lost_address":
				ui.show_menu()
				ui.join.open()
				ui.join.tell("Nobody answered at that address. Is the host's game still open, and does their lobby say that friends can join? The host should also allow Treadful Magic in Windows Firewall.")
			"help_shut", "help_shared", "help_open", "help_offline":
				stage("lobby")
				ui.set_online({"address": "192.168.1.20:24642", "invite": "", "outside": false, "port": 24642, "home": "192.168.1.20", "door": {"shut": Net.Door.SHUT, "shared": Net.Door.SHARED, "open": Net.Door.OPEN, "offline": Net.Door.OFFLINE}[s.get_slice("_", 1)]})
				ui.let_in.open()
			"friends_join":
				ui.show_menu()
				ui.nearby = Nearby.new()
				Hosts.forget("203.0.113.9:24642")
				Hosts.remember("Mort", "203.0.113.9:24642", "203.0.113.9:24642")
				Hosts.remember("Rosie", "203.0.113.7:24642", "203.0.113.7:24642")
				ui.nearby.games = {"a": {"name": "Dave", "players": 2, "seats": 4, "version": Net.VERSION, "full": false, "at": [["192.168.1.30", 24642]], "missed": 0},
					"b": {"name": "", "players": 0, "seats": 0, "version": Net.VERSION, "full": false, "at": [["203.0.113.7", 24642]], "missed": 0}}
				ui.show_nearby()
			"friends_sheet":
				ui.join.open()
			"busy":
				stage("menu")
				ui.set_busy("Joining...")
			"lost":
				ui.show_menu("Nobody answered at that address. Is the host's game still open, and does their lobby say that friends can join? The host should also allow Treadful Magic in Windows Firewall.")
			"guest":
				stage("lobby")
				ui.set_session(1, false)
			"awards_guest":
				stage("awards")
				ui.set_session(0, false)
			"settings_see":
				stage("settings")
				ui.settings.turn_to(1)
			"hand_try", "hand_try2":
				stage(s)
				await _wait(3.0)
			"waiting":
				stage("hand")
				sim.tanks[2].bot = false
				_push()
				ui.draft._open = 1.0
				ui.draft.pick(0)
			"fusion_a":
				stage("fusion")
			"pause":
				stage("fight")
				ui.pause.toggle()
			"fusion":
				pass
			_:
				stage(s)
		await _wait(0.42 if s == "fusion_a" else 0.8 if s == "fusion" else 2.6 if s.begins_with("awards") or s == "news" else 1.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, s])
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
