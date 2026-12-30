extends Node
## The Accessibility page of Settings: colours for colour blindness, player shapes, large text, screen shake and flashes.
## godot --headless --path . --fixed-fps 60 res://tests/access_test.tscn

## How a colour looks with red, green and blue blindness, in linear light (Machado, Oliveira and Fernandes, 2009).
const SIGHT := {
	"normal": [1, 0, 0, 0, 1, 0, 0, 0, 1],
	"red": [0.152286, 1.052583, -0.204868, 0.114503, 0.786281, 0.099216, -0.003882, -0.048116, 1.051998],
	"green": [0.367322, 0.860646, -0.227968, 0.280085, 0.672501, 0.047413, -0.011820, 0.042940, 0.968881],
	"blue": [1.255528, -0.076749, -0.178779, -0.078411, 0.930809, 0.147602, 0.004733, 0.691367, 0.303900]}
const APART := 22.0        ## CIE76 distance. The normal colours come as close as 10 to each other with blue blindness.
const SCREENS := ["menu", "settings", "lobby", "lobby_teams", "lobby_hat", "lobby_solo", "count", "count_teams", "count_boss", "fight", "fight_goal", "fight_goal_trophy", "count_goal_bells", "fight_twist", "fight_teams", "fight_long", "over",
	"hand", "hand_class", "hand_only", "hand_busy", "peek", "rule", "rule_out", "rule_three", "table", "table_out", "table_teams", "awards", "awards_teams", "match_rules", "match_cards", "match_maps", "looks", "feats", "stats", "fusions",
	"quest_sheet", "quest_map", "quest_haunt", "quest_cards", "quest_rules", "quest_treasure", "quest_event", "quest_event2", "quest_won", "quest_boss"]

var bad := 0


func check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
	print("ok    " if ok else "WRONG ", what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _lab(c: Color, m: Array) -> Vector3:
	var l := c.srgb_to_linear()
	var s := []
	for i in 3:
		s.append(clampf(m[i * 3] * l.r + m[i * 3 + 1] * l.g + m[i * 3 + 2] * l.b, 0.0, 1.0))
	var f := []
	for row in [[0.4339, 0.3762, 0.1899], [0.2126, 0.7152, 0.0722], [0.0177, 0.1095, 0.8730]]:
		var t: float = row[0] * s[0] + row[1] * s[1] + row[2] * s[2]
		f.append(pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0)
	return Vector3(116.0 * f[1] - 16.0, 500.0 * (f[0] - f[1]), 200.0 * (f[1] - f[2]))


func _ready() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(5)
	var ui: Ui = game.ui
	var o := ui.options

	check("nothing is changed until the player asks", not Style.CLEAR and not Style.MARKS and not UiLook.bigger and o.jolt == 1.0 and o.flashes == 1.0)
	game._practice("Tester")
	while game.sim.ph != Sim.Ph.FIGHT:
		await frames(5)
	ui.pause.toggle()
	ui.settings.open()
	ui.settings.turn_to(1)
	await frames(3)
	o.set_clear_colours(true)
	await frames(4)
	check("clear colours bring the shapes, in the middle of a match", Style.MARKS and Style.team(0) == Color(Style.CLEAR_TEAMS[0]) and Shapes.COLOURS[1] == Style.team(1))
	check("the page stays open", ui.settings.visible and ui.settings._tab == 1 and ui.settings._pages[1].visible)
	check("names carry shapes", _marks_in(ui.settings) >= 4)
	check("the scores do too", _marks_in(ui.hud) == game.sim.tanks.size())
	for id in Style.OFFERED:
		o.set_theme(id)
		await frames(3)
		for sight in SIGHT:
			var least := INF
			for a in 4:
				for b in a:
					least = minf(least, _lab(Style.team(a), SIGHT[sight]).distance_to(_lab(Style.team(b), SIGHT[sight])))
			check("%s: tanks stay apart with %s sight (%d)" % [id, sight, least], least >= APART)
	o.set_marks(false)
	await frames(3)
	check("shapes can go while the colours stay", Style.CLEAR and _marks_in(ui.hud) == 0)
	o.set_marks(true)

	o.set_flashes(0.0)
	check("no flashes", SpellsView.flashes == 0.0 and Shapes.flash_paint().albedo_color.a == 0.0 and Overlay.flashes == 0.0)
	o.set_theme(Style.OFFERED[0])
	await frames(3)
	check("also after changing the theme", Shapes.flash_paint().albedo_color.a == 0.0)
	game.spells.flash(Vector3.ZERO, Color.RED, 9.0)
	var shows: int = game.spells._shows.size()
	game.spells._pop(Vector3.ZERO, 1.0, Color.WHITE, 0.1)
	check("no light and no white burst", game.spells._shows.size() == shows and game.spells._lights.all(func(l): return l.get_meta("power", 0.0) == 0.0))
	o.set_jolt(0.5)
	check("half the shake", CameraRig.strength == 0.5)
	o.set_big_text(true)
	await frames(3)
	check("large text", UiLook.px(UiLook.SMALL) >= 18 and UiLook.px(92) == 92)
	o.save()
	var again := Options.new()
	check("everything is remembered", again.big_text and again.jolt == 0.5 and again.flashes == 0.0 and Style._kept("clear_colours", false) and Style._kept("shapes", false))
	again.free()
	var old := ConfigFile.new()
	old.load(Options.FILE)
	old.set_value("picture", "shake", false)
	old.save(Options.FILE)
	again = Options.new()
	check("shaking turned off before 7.1 stays off", again.jolt == 0.0)
	again.free()
	game.queue_free()
	await frames(3)

	# Every screen fits, with large text and shapes.
	var demo: Node = load("res://ui/demo.tscn").instantiate()
	add_child(demo)
	await frames(3)
	var room := get_viewport().get_visible_rect().grow(2.0)
	for id in Style.OFFERED:
		demo.ui.options.set_theme(id)
		await frames(2)
		for big in [false, true]:
			demo.ui.options.set_big_text(big)
			await frames(2)
			var out := []
			for s in SCREENS:
				demo.stage(s)
				if s == "settings":
					demo.ui.settings.turn_to(1)
				await frames(10)
				for c: Control in demo.ui.find_children("*", "Control", true, false):
					if (c is Label or c is Button) and c.is_visible_in_tree() and not (c is Label and c.text == ""):
						var r: Rect2 = c.get_global_transform() * Rect2(Vector2.ZERO, c.size)
						if not room.encloses(r):
							out.append("%s: %s %s" % [s, c.text.left(24), r])
			check("%s, %s text: everything is on the screen %s" % [id, "large" if big else "normal", out.slice(0, 12)], out.is_empty())
			var tight := []
			for c in Cards.LIST:
				if not UiCard._plan(c.name, c.text, "", 0 if c.kind == "rule" else StatSheet.card(Cards.at(c.id)).size()).fits:
					tight.append(c.name)
			if ResourceLoader.exists(UiFind.LIST):
				for t in load(UiFind.LIST).get("LIST"):
					if not UiCard._plan(t.name, t.text, "", 0).fits:
						tight.append(t.name)
			check("cards hold their words %s" % [tight], tight.is_empty())
	print("access: ", "all fine" if bad == 0 else "%d WRONG" % bad)
	get_tree().quit(mini(bad, 1))


func _marks_in(from: Node) -> int:
	return from.find_children("*", "Control", true, false).filter(func(c): return c is UiMark and not c.is_queued_for_deletion()).size()
