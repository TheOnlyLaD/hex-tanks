extends SceneTree
## Pictures of tanks, bolts, mines and effects, without playing a match.
##   godot --path . -s tests/art.gd -- <folder> [scene...]    scenes: parts states teams mines events hats paint faces stacks crowd

var arena: ArenaView
var spells: SpellsView
var cam := Camera3D.new()
var tanks: Array[TankView] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	arena = ArenaView.new()
	root.add_child(arena)
	spells = SpellsView.new()
	root.add_child(spells)
	root.add_child(cam)
	cam.far = 400.0
	cam.fov = 35.0
	var all := {
		"parts": [["magnet"], ["owl"], ["glue"], ["cannon"], ["mirror"], ["panic"], ["popper"], ["decoy"], ["charge"], ["owl", "rapid", "magnet", "mirror", "popper", "cannon", "glue", "panic", "plate"]],
		"states": [[], [], [], ["charge"], ["panic"], []],
		"rush": [["owl", "glue", "mirror"], ["magnet", "panic", "cannon"], ["popper", "decoy", "charge"], ["owl", "rapid"], ["wheels", "side", "plate"]],
		"boss": [[], ["wheels", "hat", "ram"], [], ["owl", "mirror", "plate"], []],
		"hats": Looks.HATS.map(func(_h): return []),
		"paint": Looks.PAINTS.map(func(_h): return []),
		"faces": Looks.FACES.map(func(_h): return []),
		"stacks": Looks.HATS.map(func(_h): return ["hat", "hat"]),
		"crowd": [["wheels", "owl"], ["ram", "side"], ["magnet", "plate"], ["mirror", "hat"]],
		"teams": [[], ["wheels"], ["ram"], []],
	}
	for scene in (a.slice(1) if a.size() > 1 else ["parts", "states", "teams", "mines", "events", "wind", "blood", "moon", "rush"]):
		for t in tanks:
			t.queue_free()
		tanks.clear()
		spells.clear()
		var rules := [Cards.at(scene)] if Cards.at(scene) >= 0 and scene in ["wind", "blood", "moon"] else []
		arena.setup(0 if rules.is_empty() else 3, rules, 255 if rules.is_empty() else 0)
		var held: Array = all.get(scene, [])
		var near: bool = all.has(scene) and scene != "rush"
		for i in held.size():
			var t := TankView.new([0, 1, 2, 3][i % 4], held[i].map(func(c): return Cards.at(c)), _look(scene, i))
			root.add_child(t)
			tanks.append(t)
			if scene == "boss":  # the fourth is dressed before it is built, the last is dressed and undressed
				t.set_boss(true)
				t.set_mine(i == 2)
				t.set_boss(i != 4)
			if scene == "teams":
				t.set_team([0, 1, 1, 0][i])
				t.set_mine(i == 0)
		if scene == "states" :
			tanks[5].set_rules([Cards.at("bumper")])
		var back := Vector3(0, sin(deg_to_rad(56.0)), cos(deg_to_rad(56.0)))
		cam.position = back * (32.0 if near else 60.0)
		cam.look_at(Vector3.ZERO)
		var close: bool = scene in ["hats", "paint", "faces"]
		if close:
			cam.position = back * 21.0 + Vector3(0, 0, 1.6)
		if scene == "boss":  # marks are rebuilt without losing the boss's own
			tanks[3].set_mine(true)
			tanks[3].set_mine(false)
		for f in 14:
			var time := 2.0 + f * 0.07
			for i in tanks.size():
				var col := i % 5
				tanks[i].pose({"x": 640 + (col - 2) * (85 if close else 110) if held.size() > 5 else (360 if scene == "boss" else 560) + i * (140 if scene == "boss" else 110), "y": 300 + (i / 5) * (90 if close else 120), "h": 0.5 + (i * 1.7 if scene == "boss" else 0.0), "q": (1.35 if close else 0.9) + (i * 1.7 if scene == "boss" else 0.0), "air": 0.0,
					"ward": false, "ice": scene == "states" and i == 0, "slow": false, "potato": scene == "states" and i == 1, "fuse": 3.0,
					"itch": scene == "states" and i == 2, "charged": scene == "states" and i == 3, "hp": 20.0, "max": 120.0}, 36.0 if scene == "boss" and i < 4 else 20.0, 0.07, time)
			var mines := PackedInt32Array()
			var bolts := []
			if scene == "mines":
				for k in 5:
					for c in 4:
						mines.append_array([440 + k * 100, 220 + c * 90, c + k * 8])
				for k in 6:
					bolts.append([k, 420 + k * 90 + f * 4, 590, k % 5, [6.5, 10.0, 14.0, 24.0, 40.0, 6.5][k]])
			if scene == "events" and f == 10:
				var n := 0
				for e in ["BOOM", "STICK", "LEAP", "EAT", "OWL", "SNACK", "POTATO", "POP", "SHOCK", "DIE"]:
					_play(e, Shapes.at(360 + (n % 5) * 140, 240 + n / 5 * 220, 1.35), n % 4, 70 if e == "BOOM" else 130 if e == "SHOCK" else 0)
					n += 1
			arena.pose({"broken": 255 if rules.is_empty() else 0, "lava": 0.0, "swap": 0.0, "ph": Sim.Ph.FIGHT, "meteors": PackedInt32Array(), "t": 2000}, 0.07, time)
			spells.pose(bolts, mines, 0.05, time)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/art-%s.jpg" % [a[0], scene], 0.9)
	quit()


func _look(scene: String, i: int) -> Array:
	match scene:
		"hats", "stacks": return [i, 0, 0, i]
		"paint": return [0, i, 0, i]
		"faces": return [4, 0, i, i]
		"crowd": return [[9, 4, 3, 3], [11, 3, 1, 1], [6, 9, 2, 4], [10, 7, 5, 5]][i]
		"boss": return [[0, 0, 0, 0], [7, 5, 1, 1], [9, 0, 3, 0], [6, 0, 0, 0], [1, 1, 1, 1]][i]
	return []


func _play(kind: String, at: Vector3, slot: int, r: int) -> void:
	if not spells.play(kind, at, slot, r):
		spells.event([0, Sim.Ev[kind], int(at.x / Shapes.U + 640), int(at.z / Shapes.U + 360), r if kind == "BOOM" else slot, 0, 0])
