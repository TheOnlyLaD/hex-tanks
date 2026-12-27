extends SceneTree
## Players who lose their connection, come back, or share a name.
##   godot --headless --path . -s res://tests/drop_test.gd

var bad := 0


func check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
		print("WRONG: " + what)


func press(k: int, shots := 0) -> Dictionary:
	return {"k": k, "move": Vector2.RIGHT, "aim": 0.0, "fire": false, "shots": shots, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": 0, "name": "Sam"}


func game(mode: int, people: int) -> Sim:
	var sim := Sim.new(5)
	sim.set_mode(mode)
	for i in people:
		sim.add("p%d" % i, "Sam" if i == 1 else "P%d" % i)
	while sim.tanks.size() < Modes.seats(mode):
		sim.add("bot%d" % sim.tanks.size(), "Bot%d" % sim.tanks.size(), true)
	sim.start_match()
	for i in 150:
		sim.step(1.0 / 60.0)
	return sim


func _init() -> void:
	for m in Modes.LIST.size():
		var name: String = Modes.LIST[m].name + ": "
		var sim := game(m, 3)
		var p := sim.find("p1")
		sim.controls("p1", press(7))
		p.cards = [4, 5]
		p.wins = 2
		p.half = 1
		sim.set_away("p1")
		var r: Dictionary = Codec.unpack_roster(Codec.pack_roster(sim.roster(), 0, 9))
		check(name + "the others hear about it", r.players[1].away and r.players[1].bot and not r.players[0].away and r.stamp == 9)
		for i in 60:
			sim.step(1.0 / 60.0)
		sim.controls("p1", press(90, 6))
		check(name + "back with the same tank", sim.find("p1") == p and not p.bot and not p.away and p.cards == [4, 5] and p.wins == 2 and p.half == 1)
		check(name + "clicks from the time away are forgotten", p.used_shots == 6)

		sim.set_away("p1")
		check(name + "someone else can't take the seat", sim.add("x", "Eve") != p)
		check(name + "back after closing the game", sim.add("new", "Sam") == p and not p.bot and p.name == "Sam" and p.wins == 2 and p.ack == 0)
		sim.controls("new", press(1))
		check(name + "and driving again", p.ack == 1 and p.move == Vector2.RIGHT)

		sim.set_away("new")
		var n := sim.tanks.size()
		sim.remove("new")
		check(name + "after two minutes a plain bot keeps the tank", sim.tanks.size() == n and p.bot and not p.away and sim.find("new") == null)

	var sim := Sim.new(1)
	for i in 3:
		sim.add("p%d" % i, "Sam")
	for i in 3:
		for k in 3:  # the lobby repeats it all the time
			sim.rename("p%d" % i, "Sam")
	check("three Sams", sim.tanks.map(func(p): return p.name) == ["Sam", "Sam 2", "Sam 3"])
	sim.set_away("p2")
	check("the third Sam comes back", sim.add("q", "Sam") == sim.tanks[2])
	sim.set_away("q")
	sim.remove("q")
	check("in the lobby a lost player's tank goes away", sim.tanks.size() == 2)
	sim.controls("p0", press(1))
	for i in 6:
		sim.step(1.0 / 60.0)
	var s := Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot()))
	check("speed and age arrive", absf(s.tanks[0].vx - sim.tanks[0].vel.x) < 0.1 and absf(s.tanks[0].age - 0.1) < 0.002 and s.tanks[0].ack == 1)
	print("All good" if bad == 0 else "%d wrong" % bad)
	quit(bad)
