extends SceneTree
## Hats and paint: reading them from files and packets, who wears what, and that they never touch play.
##   godot --headless --path . -s res://tests/looks_test.gd

var bad := 0


func check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
		print("WRONG: " + what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	check("one name for each kind of look", Looks.PARTS.size() == Looks.LISTS.size() and Looks.PLAIN.size() == Looks.LISTS.size())
	for junk in [null, "hat", 7, [], ["a", null, {}, []], [-1, 99, 1e30, NAN], PackedByteArray([255, 255, 255, 255])]:
		check("junk is plain: %s" % [junk], Looks.clean(junk) == Looks.PLAIN)
	check("a longer look from a newer copy keeps what we know", Looks.clean([3, 2, 1, 4, 9, 9]) == ([3, 2, 1, 4] as Array[int]))
	for list in Looks.LISTS:
		var seen := {}
		for l in list:
			check("no two called " + l.name, not seen.has(l.id) and not seen.has(l.name))
			seen[l.id] = true
			seen[l.name] = true

	var sim := Sim.new(5)
	sim.add("me", "Ann")
	sim.add("bob", "Bob")
	sim.add("bot1", "Merlin-ish", true)
	check("people start plain", sim.find("bob").look == Looks.PLAIN)
	check("a bot always dresses the same", sim.find("bot1").look == Looks.of_bot("Merlin-ish"))
	sim.find("me").look = Looks.clean([5, 4, 3, 2])
	sim.find("me").mark = Looks.mark_in(Looks.pack_mine([1, 2, 3, 4], 4000000000))
	check("a mark needs its place", Looks.mark_in(PackedByteArray([1, 2, 3, 4])) == 0)
	var sent := Looks.unpack(Looks.pack(sim.roster().players))
	check("everyone's look arrives", sent.size() == 3 and sent[0].look == sim.find("me").look and sent[2].look == sim.find("bot1").look and sent[0].mark == 4000000000 and sent[1].mark == 0)
	check("bad packets are dropped", Looks.unpack(PackedByteArray([1, 2, 3])).is_empty() and Looks.unpack(PackedByteArray(range(50))).is_empty())
	check("the roster packet is as it always was", not "look" in str(Codec.unpack_roster(Codec.pack_roster(sim.roster(), 0))))
	sim.start_match()
	var before := str(sim.tanks.map(func(p): return p.s))
	sim.find("me").look = Looks.clean([9, 1, 1, 1])
	sim._place()
	check("a look changes no numbers", str(sim.tanks.map(func(p): return p.s)) == before)

	for part in Looks.LISTS.size():  # everything can be built, also in a stack, and by the boss
		for i in Looks.LISTS[part].size():
			var look := Looks.PLAIN.duplicate()
			look[part] = i
			var held := [Cards.at("hat"), Cards.at("hat"), Cards.at("spare"), Cards.at("rear")] if part != 1 else []
			var t := TankView.new(i % 4, held, look)
			root.add_child(t)
			t.set_boss(i % 2 == 1)
			t.pose({"x": 640.0, "y": 360.0, "h": 0.0, "q": 0.0, "air": 0.0, "ward": false, "ice": false, "slow": false}, 20.0, 0.1, 1.0)
			check("%s: %d hats" % [Looks.LISTS[part][i].name, t.hats.size()], t.hats.size() == (3 if held else 1))
			check("%s adds a shape for every piece" % Looks.LISTS[part][i].name, t.find_children("*", "MeshInstance3D", true, false).all(func(m): return m.mesh != null and m.mesh.get_surface_count() > 0))
			t.free()
	print("looks: %d problems" % bad)
	quit(1 if bad else 0)
