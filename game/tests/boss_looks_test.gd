extends SceneTree
## Every boss must dress, move and undress without leaving anything behind. godot --headless --path . -s tests/boss_looks_test.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bad := 0
	var hands := [[], ["wheels", "hat", "ram"], ["owl", "mirror", "plate", "vanish"]]
	for hand: Array in hands:
		var tank := TankView.new(0, hand.map(func(id): return Cards.at(id)))
		root.add_child(tank)
		_pose(tank, 0.0)
		var before := _nodes(tank)
		var high := tank.hull.position.y
		for kind in BossLooks.KINDS.size():
			tank.set_boss(true, kind)
			var dressed := _nodes(tank)
			if dressed <= before or tank.boss.kind != kind:
				print("WRONG: %s wears nothing" % BossLooks.KINDS[kind])
				bad += 1
			for wind in [0.0, 0.5, 1.0]:
				_pose(tank, wind)
			tank.set_mine(true)  # marks are made again; the boss's mat stays
			tank.set_mine(false)
			if _nodes(tank) != dressed:
				print("WRONG: %s loses something when the marks change" % BossLooks.KINDS[kind])
				bad += 1
			if kind > 0 and tank.hats[0].visible:
				print("WRONG: %s wears two hats" % BossLooks.KINDS[kind])
				bad += 1
			if BossLooks.headgear(kind, Color.RED).is_empty():
				print("WRONG: %s has no hat to lose" % BossLooks.KINDS[kind])
				bad += 1
		tank.set_boss(false)
		_pose(tank, 0.0)
		if _nodes(tank) != before or not tank.hats[0].visible or tank.hull.position.y != high:
			print("WRONG: a tank isn't itself again after being a boss")
			bad += 1
		tank.free()
	for b in Bosses.LIST:
		if BossLooks.KINDS.find(b.id) != Bosses.at(b.id) or not UiStop.portrait(b.name):
			print("WRONG: %s has no look or no portrait" % b.name)
			bad += 1
	print("problems: ", bad)
	quit(1 if bad else 0)


func _pose(tank: TankView, wind: float) -> void:
	for i in 5:
		tank.pose({"x": 640.0, "y": 360.0, "h": 0.0, "q": 0.0, "air": 0.0, "ward": false, "ice": false, "slow": false, "wind": wind}, 36.0, 0.05, i * 0.05)


func _nodes(tank: TankView) -> int:
	return tank.find_children("*", "Node3D", true, false).size()
