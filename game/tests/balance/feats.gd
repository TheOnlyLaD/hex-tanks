extends SceneTree
## Which achievements a match can bring: bots play whole matches, each seat with a record of its own that watches as if a player sat there.
## Prints how often each number moved, per seat and match, and what every achievement stands at after all matches together.
## godot --headless --path . -s tests/balance/feats.gd -- mode=0 players=4 length=1 seconds=60 seed=1
## A bot is no person: it never taunts on purpose, hops for fun or goes for an achievement. A 0 is a reason to look, not a proof.

const DT := 1.0 / 60.0

var how := {"mode": 0, "players": 4, "length": 1, "seconds": 60, "seed": 1}

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var two := a.split("=")
		how[two[0]] = int(two[1])
	seed(how.seed)
	var folder := "user://feats_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	var records: Array[Record] = []
	var first := {}  # achievement -> the match a seat first had it in
	var matches := [0]
	for i in how.players:
		var r := Record.new("%s/%d.json" % [folder, i])
		r.earned.connect(func(f): first.get_or_add(Feats.LIST[f].id, []).append(matches[0]))
		records.append(r)
	var end: float = Time.get_ticks_msec() + how.seconds * 1000.0
	while Time.get_ticks_msec() < end:
		matches[0] += 1
		_match(records)
	var seats: float = matches[0] * records.size()
	print("mode %s, %d players, length %d: %d matches" % [Modes.LIST[how.mode].id, how.players, how.length, matches[0]])
	for k in Record.COUNTS:
		var n := 0
		for r in records:
			n += r.count(k)
		if not k.begins_with("quest"):
			print("  %-16s %8.2f" % [k, n / seats])
	for k in Record.SETS:
		var all := {}
		for r in records:
			all.merge(r.sets[k])
		print("  %-16s %s different for a seat, together %s" % [k, records.map(func(r): return r.sets[k].size()), all.keys()])
	for f in Feats.LIST:
		if first.has(f.id):
			print("  + %-14s %s" % [f.id, first[f.id]])
	for r in records:
		DirAccess.remove_absolute(r.file)
		DirAccess.remove_absolute(r.file + Record.SPARE_FILE)
		r.free()
	DirAccess.remove_absolute(folder)
	quit()

func _match(records: Array[Record]) -> void:
	var s := Sim.new(5)
	s.skill = 1
	for i in records.size():
		s.add("bot%d" % i, "P%d" % i, true)
	s.set_mode(how.mode)
	s.set_length(how.length)
	var slots := s.tanks.map(func(p): return p.c)
	var tell := func():
		var snap := s.snapshot()
		var roster := s.roster()
		for i in records.size():
			records[i].follow(snap, roster, slots[i])
	for r in records:
		r.reset()
	tell.call()
	s.start_match()
	var n := 0
	while s.ph != Sim.Ph.WIN:
		s.step(DT)
		n += 1
		if n % 3 == 0:
			tell.call()
	tell.call()
