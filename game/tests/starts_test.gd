extends SceneTree
## How often each starting spot wins, with bots. Seats are shuffled, so only the spot can make a difference.
## godot --headless -s tests/starts_test.gd -- <players> <rounds per map> [first map] [last map]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var players := int(a[0])
	var rounds := int(a[1])
	var from := int(a[2]) if a.size() > 2 else 0
	var to := int(a[3]) if a.size() > 3 else Maps.LIST.size() - 1
	for m in range(from, to + 1):
		if not Maps.fitting(players).has(m):
			continue
		var wins := {}
		var spots := {}
		for g in rounds:
			var s := Sim.new()
			for i in players:
				s.add("bot%d" % i, "B", true)
			s.start_match()
			s.rules = []
			s.map_bag = [m]
			s.start_round()
			var began := {}
			for p in s.tanks:
				# A three-player triangle is turned upside down half the time: count both ways as one.
				var at := Vector2i(p.pos)
				if players == 3 and s.tanks.filter(func(q): return q.pos.y > Sim.H / 2.0).size() == 1:
					at.y = int(Sim.H) - at.y
				began[p.id] = at
				spots[at] = true
			while s.ph != Sim.Ph.OVER and s.clock < 60.0:
				s.step(1.0 / 60.0)
			for p in s.tanks:
				if p.alive:
					wins[began[p.id]] = wins.get(began[p.id], 0) + 1
		var line := ""
		for at in spots:
			line += "  %s %d%%" % [at, roundi(100.0 * wins.get(at, 0) / rounds)]
		print("%-18s%s" % [Maps.LIST[m].name, line])
	quit()
