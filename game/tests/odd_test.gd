extends Node
## Odd moments and bad input: a second game, bolts caught in mid-air, players gone at the wrong time, junk from another player's game, damaged files.
## godot --headless --path . --fixed-fps 60 res://tests/odd_test.tscn   (-- 5 2000: another seed, and how many junk packets)
## A script error counts as a failure too: run_all.sh looks for them.

const JUNK: Array = [null, true, -1, 7.5, 1e300, "x", "", [], [[]], {}, {"a": 1}]

var bad := 0
var game: Node


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "WRONG ", what)
	if not ok:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(3)
	seed(int(args[0]) if args else 1)
	piles()
	bolts()
	leaving()
	hops()
	files()
	rosters()
	await second_game()
	await junk(int(args[1]) if args.size() > 1 else 400)
	print("problems: ", bad)
	get_tree().quit(1 if bad else 0)


func fight(players: int) -> Sim:
	var sim := Sim.new()
	for i in players:
		sim.add("p%d" % i, "P%d" % i)
	sim.start_match()
	sim.map = 0
	sim.rules = []
	sim.ph = Sim.Ph.FIGHT
	return sim


## A custom match with only a few cards left gives many copies of one.
func piles() -> void:
	var fine := true
	for c in Cards.LIST.size():
		var many := []
		many.resize(30)
		many.fill(c)
		var s := Cards.stats(many if Cards.LIST[c].kind != "rule" else [], [])
		fine = fine and s.r >= 8.0 and s.spd <= 700.0 and s.ward_cd > s.ward_t and s.hop_cd > 0.1
	check("thirty copies of a card still make a tank you can see and hit", fine)


func bolts() -> void:
	var sim := fight(2)
	var a := sim.tanks[0]
	var b := sim.tanks[1]
	a.s.second = 1
	var bolt := Sim.Bolt.new()
	bolt.o = a
	bolt.s = a.s
	bolt.hang = 0.3
	bolt.keep = Vector2(400, 0)
	sim._take_over(bolt, b, Vector2.LEFT)
	sim._think_again(bolt, 0.31)
	check("a bolt warded while it hangs in the air flies back", bolt.vel.x < 0.0)


func leaving() -> void:
	var sim := fight(3)
	var gone := sim.tanks[2]
	gone.bot = true  # for a person, a bot would take over
	sim.remove(gone.id)
	check("a tank that left the fight is not alive for its bolts", sim.tanks.size() == 2 and not gone.alive)
	var was: Sim = game.sim
	game.sim = Sim.new()
	game.sim.add("me", "Me")
	game.sim.add("bot", "Bot", true)
	game.sim.add("friend", "Friend")
	game.sim.set_away("friend")
	for c in [2, 1]:  # the friend, then the bot
		game._remove_bot(c)
	check("removing bots leaves a friend who lost the connection", game.sim.tanks.size() == 2 and game.sim.find("friend") != null)
	game.sim = was


func files() -> void:
	var cfg := ConfigFile.new()
	for v in JUNK + [NAN, INF]:
		if v != null:
			cfg.set_value("a", "b", v)
		for usual in [1.0, 1, true, "me"]:
			var got: Variant = Options.read(cfg, "a", "b", usual)
			if typeof(got) != typeof(usual) and not (got is float and usual is int) and not (got is int and usual is float) or got is float and not is_finite(got):
				check("setting %s read as %s for %s" % [v, got, usual], false)
	var path := "user://odd_test.json"
	for v in JUNK:
		for text in [JSON.stringify(v), JSON.stringify({"counts": v, "sets": v, "rivals": v, "done": v}), '{"counts": {"kills": 3', JSON.stringify({"counts": {"kills": v}, "sets": {"cards": {"x": v, "5": v, "9999": 3}}, "rivals": [v, ["A", v], [v, [1, 2, 3, 4]]], "done": {"x": v}})]:
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_string(text)
			f.close()
			var r := Record.new(path)
			r.favourite("cards")
			for feat in Feats.LIST:
				r.progress(feat)
			r.free()
	DirAccess.remove_absolute(path)
	check("damaged files are read", true)


## A real roster with one value after another swapped for junk.
## A guest has already hopped on its own screen, so the host must not refuse because its clock is a little behind.
func hops() -> void:
	for early in [0.0, 0.05, 0.09, 0.5]:
		var sim := fight(2)
		var p := sim.tanks[0]
		p.hop_cd = early
		p.hops += 1
		sim.step(1.0 / 60.0)
		check("a guest's hop %d ms early %s" % [early * 1000, "waits for nobody" if early < 0.4 else "is too early"], (p.air > 0.0) == (early < 0.4))
		for i in 60:
			sim.step(1.0 / 60.0)
		check("and it is only one hop", p.used_hops == p.hops and p.tally.hops == (1 if early < 0.4 else 0))


func rosters() -> void:
	var sim := fight(3)
	var data := Codec.pack_roster(sim.roster(), 1)
	check("a good roster is read", Codec.unpack_roster(data).size() > 0)
	var json := JSON.new()
	json.parse(data.decompress_dynamic(16384, FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
	for v in JUNK:
		for i in json.data.size():
			var a: Array = json.data.duplicate(true)
			a[i] = v
			_read(a)
		for i in json.data[4][0].size():
			var a: Array = json.data.duplicate(true)
			a[4][0][i] = v
			_read(a)
			a = json.data.duplicate(true)
			a[3] = [[v, 0, 1], [0, v, 1], [0, 1, v], v]
			_read(a)


func _read(a: Array) -> void:
	Codec.unpack_roster(JSON.stringify(a).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE))


## What was pressed in the last game must not happen again at the start of the next.
func second_game() -> void:
	game._practice("Tester")
	await frames(3)
	game._shots = 9; game._wards = 9; game._hops = 9; game._taunts = 9
	game._practice("Tester")
	game.sim.start_match()
	while game.sim.ph == Sim.Ph.COUNT:
		await frames(1)
	var me: Sim.Tank = game.sim.find("me")
	await frames(3)
	check("a second game starts with your hands off the controls", me.casts == 0 and me.ward <= 0.0 and me.air <= 0.0 and me.used_taunts == 0)


## Gives everyone a class and three of its cards, others each `turn`.
func _classes(host: Sim, turn: int) -> void:
	for i in host.tanks.size():
		var id: String = Cards.CLASSES.keys()[(turn * 4 + i) % Cards.CLASSES.size()]
		var own := range(Cards.LIST.size()).filter(func(c): return Cards.LIST[c].get("class", "") == id)
		own.shuffle()
		host.tanks[i].cards = [Cards.at(id)] + own.slice(0, 3)
		host._fresh(host.tanks[i], host.tanks[i].pos)
	host.ph = Sim.Ph.FIGHT


## A guest gets updates with random bytes changed. Nothing it draws or plays may stumble over them.
func junk(n: int) -> void:
	var host := fight(4)
	host.rules = [Cards.at("fog"), Cards.at("lava")]
	for p in host.tanks:
		p.bot = true
	_classes(host, 0)
	game._reset("guest")
	game.net.roster.emit(Codec.unpack_roster(Codec.pack_roster(host.roster(), 1)))
	for i in n:
		if i % 150 == 149:
			_classes(host, i / 150 + 1)
			game.net.roster.emit(Codec.unpack_roster(Codec.pack_roster(host.roster(), 1, i)))
		host.step(1.0 / 60.0)
		while host.bolts.size() < 330 and i % 300 < 60:  # now and then too many for one packet
			var p: Sim.Tank = host.tanks.pick_random()
			host.bolts.append(host._bolt(p, Vector2(randf() * Sim.W, randf() * Sim.H), randf() * TAU, p.s))
		var parts := Codec.pack_parts(host.snapshot())
		var s := parts[0]
		var r := Codec.pack_roster(host.roster(), 1, i)
		for k in randi() % 6:
			s[randi_range(4, s.size() - 1)] = randi() & 255  # not the time, or every later one would be old
		if randi() % 4 == 0:
			s = s.slice(0, randi() % s.size())
		var more: Array = parts.slice(1).map(func(d: PackedByteArray):
			for k in randi() % 4:
				d[randi() % d.size()] = randi() & 255
			return Codec.unpack_bolts(d.slice(0, randi() % (d.size() * 4))))
		var snap := Codec.unpack_snapshot(s)
		if more and randi() % 2 and more[0]:  # one part overtakes the rest
			game.net.bolts.emit(more.pop_front())
		if snap:
			game.net.snapshot.emit(snap)
		for m in more:
			if m:
				game.net.bolts.emit(m)
		if i % 20 == 0:
			var a: Array = JSON.parse_string(r.decompress_dynamic(16384, FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
			var where: Array = [a, a[4].pick_random()].pick_random()
			where[randi() % where.size()] = [JUNK.pick_random(), randi() % 40 - 5].pick_random()
			var got := Codec.unpack_roster(JSON.stringify(a).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE))
			if got:
				game.net.roster.emit(got)
		var c := Codec.pack_controls(game._controls())
		for k in 3:
			c[randi() % c.size()] = randi() & 255
		var read := Codec.unpack_controls(c)
		if read:
			host.controls("p1", read)
		await frames(1)
	check("%d junk updates later the guest still plays" % n, game.mode == "guest" and not game.snap.is_empty())
