extends SceneTree
## Every spell must show on its bolts, and every shape must exist. godot --headless --path . -s tests/bolts_test.gd


func _initialize() -> void:
	var bad := 0
	var plain := BoltLooks.of([])
	for i in Cards.LIST.size():
		var card: Dictionary = Cards.LIST[i]
		if card.kind == "spell" and BoltLooks.of([i]) == plain:
			print("WRONG: %s does not show on its bolts" % card.id)
			bad += 1
	for id: String in BoltLooks.BODY + BoltLooks.FACE + BoltLooks.CROWN + BoltLooks.TRAIL:
		if Cards.at(id) < 0:
			print("WRONG: no card is called ", id)
			bad += 1
	var looks := BoltLooks.new()
	var keys := ["body star", "trail plain"]
	for part in [["body", BoltLooks.BODY + BoltLooks.PAIRS.keys()], ["face", BoltLooks.FACE], ["crown", BoltLooks.CROWN], ["trail", BoltLooks.TRAIL]]:
		for id: String in part[1]:
			keys.append(part[0] + " " + id)
	for key: String in keys:
		var pieces := looks._draw(key)
		if pieces.is_empty():
			print("WRONG: nothing is drawn for ", key)
			bad += 1
		elif key.begins_with("body"):
			var far := 0.0
			for v: Vector3 in Shapes.merge(pieces).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				far = maxf(far, Vector2(v.x, v.y).length())
			if absf(far - BoltLooks.R) > 0.09:
				print("WRONG: %s reaches %.2f, so it lies about its size" % [key, far])
				bad += 1
	var ghost := Cards.at("ghost")
	var grow := Cards.at("grow")
	var eyes := Cards.at("homing")
	if BoltLooks.of([ghost, grow]).body != "moon" or BoltLooks.of([ghost, eyes]) != {"body": "ghost", "face": "homing", "crown": "", "trail": "plain"}:
		print("WRONG: cards do not combine")
		bad += 1
	var sizes := [2.9, 3.6, 6.5, 13.0, 26.0].map(func(r): return BoltLooks.reach(r * Shapes.U))
	for i in range(2, 5):
		if sizes[i] < sizes[i - 1] * 1.4:
			print("WRONG: bolts of different sizes look alike: ", sizes)
			bad += 1
	looks.free()
	await process_frame
	var spells := SpellsView.new()  # and every effect must play: an error in one fails this test
	root.add_child(spells)
	for kind: String in Sim.Ev.keys():
		if kind != "NONE":
			spells.play(kind, Vector3.UP, 0, 3)
	await process_frame
	spells.free()
	bad += _online()
	print("bolts: problems ", bad)
	quit(1 if bad else 0)


## Hundreds of bolts reach the guests, in more than one packet if they must.
func _online() -> int:
	var bad := 0
	var sim := Sim.new(5)
	for i in 4:
		sim.add("bot%d" % i, "Bot%d" % i, true)
	sim._bolt_id = 59800  # the numbers start again on the way
	for i in Sim.MAX_BOLTS:
		var b := sim._bolt(sim.tanks[i % 4], Vector2(randf() * Sim.W, randf() * Sim.H), 0.0, sim.tanks[0].s)
		b.id = sim._next_bolt() if randf() < 0.9 else (sim._next_bolt() + randi() % 300) % 60000
		sim._bolt_id = b.id
		b.heal = i % 9 == 0
		b.r = randf_range(4.0, 60.0)
		sim.bolts.append(b)
	var sent := {}
	var snap := sim.snapshot()
	for i in range(0, snap.bolts.size(), 5):
		sent[snap.bolts[i]] = Array(snap.bolts.slice(i + 1, i + 4)) + [Codec._radius(Codec._notch(snap.bolts[i + 4]))]
	var parts := Codec.pack_parts(snap)
	var back := Codec.unpack_snapshot(parts[0])
	var got: PackedInt32Array = back.bolts
	for i in range(1, parts.size()):
		got.append_array(Codec.unpack_bolts(parts[i]).bolts)
	var same := 0
	for i in range(0, got.size(), 5):
		same += int(sent.get(got[i]) == Array(got.slice(i + 1, i + 5)))
	if back.more != parts.size() - 1 or same != sent.size() or got.size() != snap.bolts.size() or parts.any(func(x): return x.size() > Codec.MTU):
		print("WRONG: %d of %d bolts arrive in %d parts" % [same, sent.size(), parts.size()])
		bad += 1

	if [2, 3, 7, 16, 40].any(func(r): return absi(Codec._radius(Codec._notch(r)) - r) > (0 if r < 17 else 1)):
		print("WRONG: bolts arrive in another size")
		bad += 1

	# one tank's stream doesn't take away the others' bolts
	for i in 300:
		sim.bolts.append(sim._bolt(sim.tanks[0], Vector2(200, 200), 0.0, sim.tanks[0].s))
	sim._thin_out()
	var have := sim.tanks.map(func(p): return sim.bolts.filter(func(b): return b.o == p).size())
	if sim.bolts.size() != Sim.MAX_BOLTS or have != [100, 100, 100, 100]:
		print("WRONG: the limit is not shared fairly: %s" % [have])
		bad += 1

	# a slow computer gets fewer
	sim.keep_up(12.0)
	if sim.most_bolts != 380:
		print("WRONG: a slow computer still gets %d" % sim.most_bolts)
		bad += 1
	for i in 30:
		sim.keep_up(2.0)
	if sim.most_bolts != Sim.MAX_BOLTS:
		print("WRONG: and never gets more again")
		bad += 1

	# a packet with bolts is lost, or comes too early
	var game: Node = load("res://scripts/main.gd").new()
	var at := func(t: int, x: int, all: bool) -> Dictionary:
		return {"t": t, "more": 0 if all else 1, "last": 5, "bolts": PackedInt32Array([5, x, 50, 1, 6] + ([9, x, 90, 2, 6] if all else []))}
	var three: Array[Dictionary] = [at.call(0, 100, true), at.call(33, 110, true), at.call(66, 120, false)]
	game._fly_on(three[2], three[1], three[0])
	if three[2].bolts != PackedInt32Array([5, 120, 50, 1, 6, 9, 120, 90, 2, 6]):
		print("WRONG: bolts blink when a packet is lost: %s" % [three[2].bolts])
		bad += 1
	three[2] = at.call(66, 120, false)
	game.history = three
	game._more_bolts({"t": 99, "bolts": PackedInt32Array([9, 130, 90, 2, 6])})
	game._more_bolts({"t": 66, "bolts": PackedInt32Array([9, 121, 90, 2, 6])})
	if three[2].bolts.size() != 10 or three[2].more != 0 or game._early.size() != 1:
		print("WRONG: the second packet is not used")
		bad += 1
	game.free()
	return bad
