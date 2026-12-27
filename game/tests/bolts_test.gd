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
	print("bolts: problems ", bad)
	quit(1 if bad else 0)
