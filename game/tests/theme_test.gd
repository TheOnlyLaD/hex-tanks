extends Node
## Changing the theme in Settings, over and over: on the title, in the lobby, through a whole match and in the practice round.
## The game must look like the new theme at once and carry on where it was.
## godot --headless --path . --fixed-fps 60 res://tests/theme_test.tscn

var bad := 0
var game: Node
var options: Options
var turn := 0


func check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
	print("ok    " if ok else "WRONG ", what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	options = game.ui.options
	var before := Style.ACTIVE
	for id in Style.OFFERED:
		check("%s has a name, a line about it and an arena" % id, Style.ALL[id].has("name") and Style.ALL[id].has("text") and ArenaStyle.ALL.has(id))
		for a in 4:
			for b in a:
				var p := Style.team(a)
				var q := Style.team(b)
				check("%s: tanks %d and %d differ" % [id, b, a], Vector3(p.r - q.r, p.g - q.g, p.b - q.b).length() > 0.3)
			var ink := UiLook.INK.srgb_to_linear().get_luminance()
			check("%s: names on colour %d can be read" % [id, a], (UiLook.player(a).srgb_to_linear().get_luminance() + 0.05) / (ink + 0.05) >= 4.5)
	game.ui.menu.type(["Tester", "203.0.113.25:24642", "", ""])
	await frames(5)
	await _all_themes("title")
	check("the title keeps what was typed", game.ui.menu.typed().slice(0, 2) == ["Tester", "203.0.113.25:24642"])
	game.ui.settings.open()
	await _all_themes("settings")
	check("Settings stays open", game.ui.settings.visible)
	game.ui.settings.close()

	game._practice("Tester")
	game.sim.to_lobby()
	await frames(5)
	await _all_themes("lobby")
	game.sim.target = 2
	game._start()
	var seen := {}
	for i in 900:
		await frames(20)
		var ph: int = game.sim.ph
		if seen.size() >= 4 and ph == Sim.Ph.COUNT:  # the next round decides it, whoever wins
			for p in game.sim.tanks:
				p.wins = game.sim.target - 1
				p.half = Modes.need(game.sim.mode, game.sim.tanks.size()) - 1
		if ph == Sim.Ph.FIGHT and seen.get(ph, 0) >= 5:  # that was enough shooting
			for p in game.sim.tanks.slice(1):
				p.hp = minf(p.hp, 1.0)
		if seen.get(ph, 0) < 3 * Style.OFFERED.size():
			seen[ph] = seen.get(ph, 0) + 1
			await _next("part %d of a match" % ph)
			if ph == Sim.Ph.FIGHT and seen[ph] == 4:
				game.ui.pause.toggle()
				await _next("pause")
				check("the pause menu stays", game.ui.pause.visible)
				game.ui.pause.close()
		if ph == Sim.Ph.WIN and seen[ph] >= 3:
			break
	check("a whole match was seen: %s" % seen, seen.has(Sim.Ph.FIGHT) and seen.has(Sim.Ph.WIN) and seen.size() >= 4)

	game._to_menu("")
	await frames(3)
	game._learn("Tester")
	await frames(30)
	await _all_themes("practice round")
	game._to_menu("")
	await frames(3)

	var saved := ConfigFile.new()
	options.set_theme("ink")
	options.save()
	check("the choice is saved", saved.load(Style.FILE) == OK and saved.get_value("picture", "theme") == "ink")
	options.set_theme(before)
	options.save()
	print("theme: ", "all fine" if bad == 0 else "%d WRONG" % bad)
	get_tree().quit(mini(bad, 1))


func _all_themes(where: String) -> void:
	for i in Style.OFFERED.size() + 1:
		await _next(where)
	var nodes := get_tree().get_node_count()
	var left := 0
	for lap in 4:  # there is more to see at some moments than at others. What is really left behind stays
		for i in Style.OFFERED.size():
			await _next(where)
		left = get_tree().get_node_count()
		if left - nodes < 120:
			break
	check("%s: nothing is left behind (%d, then %d)" % [where, nodes, left], left - nodes < 120)


func _next(where: String) -> void:
	turn += 1
	var id: String = Style.OFFERED[turn % Style.OFFERED.size()]
	options.set_theme(id)
	await frames(4)
	var skies := game.find_children("*", "WorldEnvironment", true, false).filter(func(w): return w.get_viewport() == get_viewport()).size()
	var right: bool = Style.ACTIVE == id and Shapes.INK == Style.colour("line") and skies == 1 and is_instance_valid(game.spells)
	if game.sim:
		var alive: int = game.snap.tanks.filter(func(p): return p.alive).size()
		var shown: int = game.podium.spots.size() if game.podium else game.tanks.size()
		var wanted: int = game.sim.tanks.size() if game.podium else alive
		right = right and game.title == null and (shown == wanted or (game._replay_time() >= 0.0 and shown > 0))
		if not right:
			print("  shown %d, wanted %d, skies %d" % [shown, wanted, skies])
	else:
		right = right and game.title != null
	check("%s in %s" % [where, Style.ALL[id].name], right)
