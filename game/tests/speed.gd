extends Node
## Measures how fast the game draws, in a calm fight and a crowded late one, and what each graphics effect costs.
## godot --path . res://tests/speed.tscn -- [seconds for each] [themes]
## With `themes` it compares the themes instead, without the effects one by one.
## With `where` it stops the clock in crowded fights, with every class, and counts what the draw calls and triangles go to. These counts
## are the same on every computer, with or without a graphics card. A theme's id after it counts only that theme.
## With `modes` it counts the same in every mode and on maps with a lot on them, in the last round of a match: `modes [theme]`.

const LATE := [["split", "twin", "hat", "hat", "wheels", "owl", "rapid", "mirror"], ["boomer", "boom", "twin", "side", "plate", "plate", "quill", "spare"],
	["echo", "rapid", "twin", "rear", "side", "magnet", "popper", "decoy"], ["glue", "wheels", "mines", "rocket", "panic", "cannon", "shrub", "ram"]]
## Every class with the cards that add the most to it. A fight has one of each at most.
const CLASSES := [[["dozer", "bump", "rouser", "wrecking", "wheels", "side"], ["show", "misdirect", "rabbit", "house", "hat"], ["castle", "edges", "umbrella", "dog", "table"], ["hearse", "haunting", "bearers", "rites", "spare"]],
	[["shed", "compost", "trap", "overgrown", "owl"], ["truck", "scoops", "axel", "hard", "wheels"], ["van", "feedback", "chord", "bass", "twin"], ["dozer", "bump", "wrecking", "ram"]]]
## What a match can come to in its last round: name, mode, map.
const LAST := [["free for all", "solo", "Centre Stage"], ["2v2", "teams", "Drawbridge"], ["chaos", "chaos", "Two Garages"], ["boss fight", "boss", "Boxing Ring"], ["golden hat", "hat", "Crossroads"],
	["cauldron ball", "ball", "Conveyor Cup"], ["trophy, kegs", "solo", "Conveyor Lanes"], ["gems, cannons, trains", "solo", "Double Track"], ["ring in space", "solo", "Asteroid Belt"],
	["bells", "solo", "High Striker"], ["haunted", "solo", "Trapdoor Hall"]]
var game: Node
var each := 5.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	each = float(args[0]) if args else 5.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	AudioServer.set_bus_mute(0, true)
	await get_tree().create_timer(1.0).timeout
	print("SPEED %s, %s, window %s" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name(), get_window().size])
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if args.size() > 1 and args[1] == "themes":
		for id in Style.OFFERED:
			game.ui.options.set_theme(id)
			await _fight([[], [], [], []], [])
			await _time("%s, calm" % id)
			await _fight(LATE, ["meteor", "rubber", "burst"])
			await _time("%s, late" % id)
		get_tree().quit()
		return
	if args.size() > 1 and args[1] == "where":
		for id in [args[2]] if args.size() > 2 else Style.OFFERED:
			game.ui.options.set_theme(id)
			for one in [["calm", [[], [], [], []], []], ["late", LATE, ["meteor", "rubber", "burst"]], ["classes 1", CLASSES[0], []], ["classes 2", CLASSES[1], []]]:
				RenderingServer.render_loop_enabled = false  # nobody looks at the countdown
				await _fight(one[1], one[2])
				RenderingServer.render_loop_enabled = true
				_plain()
				await _where("%s, %s" % [id, one[0]])
		get_tree().quit()
		return
	if args.size() > 1 and args[1] == "modes":
		for id in [args[2]] if args.size() > 2 else Style.OFFERED:
			game.ui.options.set_theme(id)
			for one in LAST:
				RenderingServer.render_loop_enabled = false
				await _fight(LATE, ["rubber", "burst"], one[1], one[2])
				RenderingServer.render_loop_enabled = true
				_plain()
				await _where("%s, %s" % [id, one[0]])
		get_tree().quit()
		return
	await _fight([[], [], [], []], [])
	_plain()
	await _time("calm fight")
	await _fight(LATE, ["meteor", "rubber", "burst"])
	_plain()
	await _time("late fight")
	await _parts("late")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	await get_tree().create_timer(1.0).timeout
	print("SPEED fullscreen is %s" % get_window().size)
	_plain()
	await _time("full")
	await _parts("full")
	get_tree().quit()


## Everything as on High, whatever this computer's own setting is.
func _plain() -> void:
	var view := get_viewport()
	view.msaa_3d = Viewport.MSAA_2X
	view.scaling_3d_scale = 1.0
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	var env := _world()
	env.ssao_enabled = true
	_sun().shadow_enabled = true


func _world() -> Environment:
	return game.arena.find_children("*", "WorldEnvironment", true, false)[-1].environment


func _sun() -> Light3D:
	return game.arena.find_children("*", "DirectionalLight3D", true, false)[-1]


## Turns one thing off at a time.
func _parts(name_start: String) -> void:
	var view := get_viewport()
	_world().ssao_enabled = false
	await _time(name_start + ", no contact shadows")
	_plain()
	RenderingServer.directional_shadow_atlas_set_size(1024, true)
	await _time(name_start + ", small shadows")
	_sun().shadow_enabled = false
	await _time(name_start + ", no shadows")
	_plain()
	view.msaa_3d = Viewport.MSAA_DISABLED
	await _time(name_start + ", no anti-aliasing")
	_plain()
	view.scaling_3d_scale = 0.6
	await _time(name_start + ", 60% size")
	_plain()


## Hides one part of the picture at a time, in a game that stands still.
func _where(what: String) -> void:
	game.process_mode = PROCESS_MODE_DISABLED
	var all := await _count()
	var rest := all
	var line := ""
	var parts := [["tanks", game.tanks.values() + game.stand_ins.values()], ["bolts and effects", [game.spells]], ["menus and names", [game.ui, game.overlay]]]
	for part in [["crowd", game.crowd], ["goal", game.goal_view], ["ball", game.ball_view], ["teams", game.team_view], ["party", game.party], ["boss", game.boss_view], ["what they throw", game.gallery]]:
		parts.append([part[0], [part[1]]])
	for part in parts:
		var shown: Array = part[1].filter(func(n): return n.visible)
		for n in shown: n.visible = false
		var less := all - await _count()
		for n in shown: n.visible = true
		rest -= less
		if less.x == 0: continue
		line += " %s %d, %dk |" % [part[0], less.x, less.y / 1000]
	_sun().shadow_enabled = false
	var flat := await _count()
	_sun().shadow_enabled = true
	print("SPEED %-20s %s | %5d draw calls %5dk triangles |%s arena %d, %dk | of all that for shadows %d, %dk" % [what, Maps.LIST[game.sim.map].name, all.x, all.y / 1000, line, rest.x, rest.y / 1000, all.x - flat.x, (all.y - flat.y) / 1000])
	game.process_mode = PROCESS_MODE_INHERIT


func _count() -> Vector2i:
	for i in 3:
		await RenderingServer.frame_post_draw
	return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


## With a mode it is the last round of a match in it, and everybody is one round or two from winning.
func _fight(hands: Array, rules: Array, mode := "", map := "") -> void:
	seed(4)
	game._practice("Tester")
	var sim: Sim = game.sim
	sim.add("bot9", "Morticia", true)
	for p in sim.tanks:
		p.bot = true
	sim.rules = rules.map(func(r): return Cards.at(r))
	for i in 4:
		sim.tanks[i].cards = hands[i].map(func(c): return Cards.at(c))
	if mode:
		sim.mode = Modes.LIST.map(func(m): return m.id).find(mode)
		sim.start_match()
		sim.rules = rules.map(func(r): return Cards.at(r))
		for i in 4:
			sim.tanks[i].cards = hands[i].map(func(c): return Cards.at(c))
			sim.tanks[i].wins = sim.target - (1 if i == 0 else 2)
	sim.map_bag = [Maps.LIST.map(func(m): return m.name).find(map) if map else 7]
	sim.start_round()
	while sim.ph != Sim.Ph.FIGHT:
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout


func _time(what: String) -> void:
	var view := get_viewport().get_viewport_rid()
	var ms := []
	var gpu := 0.0
	var draw := 0.0
	var calls := 0.0
	var tris := 0.0
	var bolts := 0
	var end := Time.get_ticks_msec() + each * 1000.0
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() < end or ms.size() < 5:
		for p in game.sim.tanks:  # nobody goes down
			p.hp = 5000.0
			p.s.hp = 5000.0
		game.sim.clock = 5.0
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - last) / 1000.0)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		draw += RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu()
		calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		tris += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		bolts += game.sim.bolts.size()
	var n := ms.size()
	var total := 0.0
	for m in ms: total += m
	ms.sort()
	print("SPEED %-26s %5.0f a second | frame %.2f ms, slowest 1%% %.2f | graphics card %.2f, drawing calls on the processor %.2f | %d draw calls, %dk triangles, %d bolts" % [
		what, n * 1000.0 / total, total / n, ms[mini(n - 1, int(n * 0.99))], gpu / n, draw / n, calls / n, tris / n / 1000.0, bolts / n])
