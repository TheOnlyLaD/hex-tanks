extends SceneTree
## Plays bot matches with every house rule through the arena, and checks it against the simulation.
##   godot --headless --path . -s arenas/check.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bad := 0
	var arena := ArenaView.new()
	root.add_child(arena)
	var rule_ids := Cards.laws()
	var slowest := 0
	var meteors := 0
	var broke := 0
	var most := 0
	for game in 36:
		var sim := Sim.new(99)
		for i in 4:
			sim.add("bot%d" % i, "Bot", true)
		sim.rules = [rule_ids[game % rule_ids.size()], rule_ids[(game + 4) % rule_ids.size()], rule_ids[(game + 9) % rule_ids.size()]]
		if game % 18 > 14:
			sim.rules = [Cards.at("meteor"), Cards.at("rubber")]
		ArenaStyle.use(ArenaStyle.ALL.keys()[game % ArenaStyle.ALL.size()])
		sim.map_bag = [game % Maps.fitting(4).size()]
		sim.start_round()
		var seen := 0
		for f in 1500:
			sim.step(1.0 / 60.0)
			if f % 3 == 0:
				var s := Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot()))
				var t0 := Time.get_ticks_usec()
				arena.setup(s.map, sim.rules, s.broken)
				slowest = maxi(slowest, Time.get_ticks_usec() - t0)
				arena.pose(s, 0.05, f / 60.0, sim.tanks[0].pos if sim.tanks[0].alive else Vector2(-1, -1), sim.t)
				for e in s.events:
					if e[0] > seen:
						seen = e[0]
						arena.on_event(e)
				meteors += s.meteors.size() / 3
				if arena._rocks.size() != s.meteors.size() / 3:
					bad += 1
				var now := {}
				for w in Maps.solids(s.map, 0, sim.t):
					now[w.i] = Shapes.at(w.middle().x, w.middle().y)
				for i in arena._walls.size():
					var gone := bool(s.broken >> i & 1)
					broke += int(gone)
					var e := Maps.spec(s.map, i)
					if e.has("door"):  # on its way up or down for a moment
						continue
					if e.has("gate") and not gone:  # right up while it is solid, and never all the way up while it isn't
						var up: bool = arena._walls[i].position.y > -0.01
						if up != now.has(i):
							bad += 1
						continue
					if arena._walls[i].visible == gone or not gone and not Maps.spec(s.map, i).has("tunnel") and arena._walls[i].position.distance_to(now[i]) > 0.01:
						bad += 1
			if f % 60 == 0:
				await process_frame
				most = maxi(most, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
			if sim.ph != Sim.Ph.FIGHT and sim.ph != Sim.Ph.COUNT:
				break
	# In every style, whatever touches the floor must fill its wall's rectangle, give or take a few centimetres.
	for id in ArenaStyle.ALL:
		ArenaStyle.use(id)
		if ArenaStyle.current().themes.size() < Maps.fitting(4).size():
			bad += 1
			print(id, " needs one theme per map")
		for map in Maps.LIST.size():
			arena.setup(map, [[], [Cards.at("rubber")], [Cards.at("ice"), Cards.at("wrap")]][map % 3])
			for i in arena._walls.size():
				var e := Maps.spec(map, i)
				if e.has("tunnel"):
					continue
				var r: float = e.get("bumper", e.get("planet", e.get("bell", e.get("thick", 0.0))))
				var size: Vector2 = (e.box.size if e.has("box") else Vector2(r + e.get("arm", 0.0), r) * 2.0) * Shapes.U
				if e.has("ride"):  # built driving along +X
					size = Vector2(maxf(size.x, size.y), minf(size.x, size.y))
				var box := AABB()
				for m in arena._walls[i].find_children("*", "Node3D", true, false):
					if m is MeshInstance3D:
						var b: AABB = (m.transform if m.get_parent() == arena._walls[i] else m.get_parent().transform * m.transform) * m.mesh.get_aabb()
						if b.position.y < (0.8 if e.has("arm") else 0.3):  # an arm's tips are above the floor
							box = box.merge(b)
				if absf(box.size.x - size.x) > 0.12 or absf(box.size.z - size.y) > 0.12:
					bad += 1
					print(id, " wall ", map, "/", i, " is ", box.size, " but should be ", size)
	print("problems %d, meteor frames %d, broken wall frames %d, slowest setup %.1f ms, most nodes %d" % [bad, meteors, broke, slowest / 1000.0, most])
	quit(int(bad > 0))
