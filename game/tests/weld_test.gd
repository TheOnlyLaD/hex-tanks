extends SceneTree
## Joining the pieces of tanks and arenas (scripts/weld.gd) must not lose, move or recolour any of them.
##   godot --headless --path . -s tests/weld_test.gd

var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
		print("FAILED  ", what)


func _run() -> void:
	for id in Style.OFFERED:
		Style.ACTIVE = id
		Shapes.restyle()
		var hands := [[], ["wheels", "ram", "plate", "rocket", "mines"], ["quill", "shrub", "spare", "hat", "side", "rear", "magnet", "owl"], ["glue", "cannon", "mirror", "panic", "popper", "decoy", "charge"],
			["jumpy", "gnome", "bubble", "lap", "chair", "vanish", "pan"], ["mend", "space", "payback", "snap", "blink"]]
		for i in Cards.LIST.size():
			if Cards.LIST[i].has("becomes"):
				hands.append(Cards.LIST.filter(func(c): return c.id == Cards.LIST[i].id or c.get("class", "") == Cards.LIST[i].id).map(func(c): return c.id))
		var looks := 0
		for list in Looks.LISTS:
			looks = maxi(looks, list.size())
		for i in maxi(looks, hands.size()):
			var hand: Array = hands[i % hands.size()]
			var wears := range(Looks.LISTS.size()).map(func(k): return i % Looks.LISTS[k].size())
			var one := _look_at(func(): return TankView.new(i % 4, hand.map(func(c): return Cards.at(c)), wears), i % 3)
			check("%s: tank %d with %s and look %s\n  %s\n  %s" % [id, i, hand, wears, one[0], one[1]], _same(one[0], one[1]))
			check("%s: tank %d is drawn in fewer pieces (%d, then %d)" % [id, i, one[0].meshes, one[1].meshes], one[1].meshes < one[0].meshes * 0.6)
		for map in [0, 7, 20, 26, 33, 48]:
			var one := _look_at(func():
				var arena := ArenaView.new()
				arena.setup(map, [Cards.at("wind"), Cards.at("blood")])
				return arena)
			check("%s: map %d\n  %s\n  %s" % [id, map, one[0], one[1]], _same(one[0], one[1]))
	print("weld: %s" % ("all good" if failed == 0 else "%d failed" % failed))
	quit(mini(failed, 1))


## What there is to see before and after joining.
## A tank also drives a little with much going on, so a part that moves by itself and was joined to its neighbours shows up.
func _look_at(make: Callable, busy := -1) -> Array:
	var out := []
	for on in [false, true]:
		Weld.on = on
		seed(5)
		var thing: Node3D = make.call()
		root.add_child(thing)
		for k in 9 if busy >= 0 else 0:
			thing.pose({"x": 400.0 + k * 3.0, "y": 300.0, "h": 0.4, "q": 1.1, "air": 0.0 if busy else 0.4, "ward": busy == 1, "ice": false, "slow": false, "charged": busy == 1, "seated": busy == 2, "bubble": busy == 2, "muddle": busy == 1,
				"zoom": busy == 2, "sign": busy == 1, "potato": busy == 2, "itch": busy == 1, "puff": busy, "hp": 20.0, "max": 100.0, "ghost": false, "beat": 0.1 * k, "streak": k, "rubble": k % 4, "clock": 1.0}, 20.0, 0.05, 3.0 + k * 0.05)
		if thing is ArenaView:  # let what moves in it move
			for k in 6:
				thing.pose({"broken": 0, "lava": 0.0, "ph": Sim.Ph.FIGHT, "swap": 0.0, "meteors": PackedInt32Array()}, 0.1, 2.0 + k * 0.7, Vector2(300, 300), 1.0 + k * 0.7)
		var sum := {"centre": Vector3.ZERO, "meshes": 0, "corners": 0, "labels": thing.find_children("*", "Label3D", true, false).size(), "box": AABB(), "area": 0.0, "colour": Vector3.ZERO}
		for m: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
			if m.mesh and m.is_visible_in_tree():
				_add(sum, m, thing)
		out.append(sum)
		thing.free()
	Weld.on = true
	return out


func _add(sum: Dictionary, m: MeshInstance3D, thing: Node3D) -> void:
	var at := m.transform
	var up := m.get_parent()
	while up != thing:
		at = up.transform * at
		up = up.get_parent()
	var a := m.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = at * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
	var paint := Weld._paint(m.material_override)
	var own: Variant = a[Mesh.ARRAY_CUSTOM0]
	sum.meshes += 1
	sum.corners += order.size()
	for i in range(0, order.size(), 3):
		var p := points[order[i]]
		var area := (points[order[i + 1]] - p).cross(points[order[i + 2]] - p).length()
		sum.area += area
		sum.centre += p * area
		sum.box = sum.box.expand(p) if sum.box.has_volume() or sum.corners > order.size() else AABB(p, Vector3.ONE * 0.001)
		var c := Color.BLACK
		if own:
			c = Color(own[order[i] * 4], own[order[i] * 4 + 1], own[order[i] * 4 + 2])
		elif paint:
			c = paint.colour
			if paint.spots and a[Mesh.ARRAY_COLOR]:
				var spot: Color = a[Mesh.ARRAY_COLOR][order[i]]
				c *= spot.srgb_to_linear() if paint.srgb else spot
		sum.colour += Vector3(c.r, c.g, c.b) * area


func _same(a: Dictionary, b: Dictionary) -> bool:
	return a.centre.distance_to(b.centre) < 0.002 * a.area and a.corners == b.corners and a.labels == b.labels and absf(a.area - b.area) < 0.002 * a.area + 0.01 and a.box.position.distance_to(b.box.position) < 0.02 \
		and a.box.size.distance_to(b.box.size) < 0.02 and a.colour.distance_to(b.colour) < 0.005 * a.area + 0.01
