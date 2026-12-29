extends SceneTree
## Bots play whole matches with no graphics. Run: godot --headless -s tests/sim_test.gd -- [matches] [which one to start with]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args else 10
	var first := int(args[1]) if args.size() > 1 else 0  # modes and numbers of players go in turns
	var lengths := []
	var seen := {}
	var fused := {}
	var biggest := 0
	var bad := 0
	for g in range(first, first + games):
		var sim := Sim.new(5)
		sim.mode = g % Modes.LIST.size()
		for i in maxi(Modes.seats(sim.mode), 2 + g % 4 % 3):
			sim.add("bot%d" % i, "Player %d" % i, true)
		sim.start_match()
		var was := -1
		var steps := 0
		while sim.ph != Sim.Ph.WIN and steps < 60 * 1800:
			steps += 1
			sim.step(1.0 / 60.0)
			if sim.ph != was:
				was = sim.ph
				if was == Sim.Ph.OVER:
					lengths.append(sim.clock)
				if was == Sim.Ph.DRAFT:
					for p in sim.tanks:
						for c in p.offer:
							if c == null or (Cards.LIST[c].kind == "rule") != Modes.won(sim.mode, p.c, sim.winner):
								bad += 1
			for p in sim.tanks:
				if not p.pos.is_finite() or not is_finite(p.hp):
					bad += 1
			if steps % 5 == 0:
				var snap := sim.snapshot()
				var bytes := Codec.pack_snapshot(snap)
				biggest = maxi(biggest, bytes.size())
				var back := Codec.unpack_snapshot(bytes)
				if back.is_empty() or back.tanks.size() != snap.tanks.size() or absf(back.tanks[0].x - snap.tanks[0].x) > 0.1 or back.events.size() > snap.events.size():
					bad += 1
				if Codec.unpack_roster(Codec.pack_roster(sim.roster(), 1)).get("players", []).size() != sim.tanks.size():
					bad += 1
		if sim.ph != Sim.Ph.WIN:
			bad += 1
			print("STUCK in %s, round %d, phase %d for %.0f s, wins %s" % [Modes.LIST[sim.mode].id, sim.round_no, sim.ph, sim.clock, sim.tanks.map(func(p): return p.wins)])
		for p in sim.tanks:
			for c in p.cards:
				seen[c] = true
			for f in Cards.fusions(p.cards):
				fused[f] = fused.get(f, 0) + 1
	lengths.sort()
	print("games %d rounds %d median %.1fs longest %.1fs | cards %d/%d fusions %d/%d (%s) | biggest packet %d | problems %d" % [
		games, lengths.size(), lengths[lengths.size() / 2], lengths[-1], seen.size(), Cards.LIST.filter(func(c): return c.kind != "rule").size(), fused.size(), Cards.FUSIONS.size(), fused.values(), biggest, bad])
	# Junk from the network must never crash the unpackers.
	for i in 3000:
		var junk := PackedByteArray()
		for j in randi() % 200:
			junk.append(randi() % 256)
		Codec.unpack_snapshot(junk)
		Codec.unpack_roster(junk)
		Codec.unpack_controls(junk)
	print("junk packets survived")
	quit(1 if bad else 0)
