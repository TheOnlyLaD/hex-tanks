extends SceneTree
## Renders pictures of the arenas with tanks and bolts in them, without the game running.
##   godot --path . -s arenas/preview.gd -- <style> <folder> [name map rules lava broken] ...
## `rules` is a comma list of card ids, or "-".

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	ArenaStyle.use(a[0])
	a.remove_at(0)
	var cam := Camera3D.new()
	var arena: Node3D = load("res://arenas/arena_view.gd").new()
	root.add_child(arena)
	root.add_child(cam)
	cam.fov = arena.CAMERA_FOV
	cam.transform = arena.camera_pose()
	cam.far = 400.0
	var where := [Vector2(330, 160), Vector2(960, 600), Vector2(820, 215), Vector2(190, 545)]
	var tanks: Array[Node3D] = []
	for i in 4:
		var t := TankView.new(i, [])
		root.add_child(t)
		tanks.append(t)
		t.pose({"x": where[i].x, "y": where[i].y, "h": i * 1.7, "q": i * 1.7 + 0.5, "air": 0.0, "ward": false, "ice": false, "slow": false}, 20.0, 0.016, 1.0)
	for i in 16:
		var b := Shapes.put(arena, Shapes.ball(0.33), Shapes.paint(Shapes.COLOURS[i % 5], 0.06, 1.5), Shapes.at(140 + i * 67, 100 + (i * 197) % 530, 0.9))
		b.name = "Bolt%d" % i
	for i in range(1, a.size() - 4, 5):
		var rules := []
		if a[i + 2] != "-":
			for r in a[i + 2].split(","):
				rules.append(Cards.at(r))
		arena.setup(int(a[i + 1]), rules)
		var spots := Maps.seats(int(a[i + 1]))
		for k in 4:
			tanks[k].position = Shapes.at(spots[k].x, spots[k].y)
		var s := {"map": int(a[i + 1]), "broken": int(a[i + 4]) | Maps.doors_down(int(a[i + 1])), "lava": float(a[i + 3]), "ph": Sim.Ph.FIGHT, "swap": 4.6 if rules.has(Cards.at("swap")) else 0.0, "meteors": PackedInt32Array()}
		if rules.has(Cards.at("meteor")):
			s.meteors = PackedInt32Array([520, 400, 60, 1000, 300, 25, 250, 420, 90])
		arena.on_event([1, Sim.Ev.BOOM, 700, 590, 70, 0, 0])
		for f in 8:
			arena.pose(s, 0.1 if f < 5 else 0.0, 2.0 + f * 0.1, where[0], 1.0)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [a[0], a[i]], 0.92)
	quit()
