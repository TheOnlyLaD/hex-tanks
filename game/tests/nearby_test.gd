extends SceneTree
## Remembered friends, and finding games that are open now:
##   godot --headless --path . -s res://tests/nearby_test.gd

var bad := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "WRONG   ") + what)
	bad += int(not ok)


func _until(done: Callable, seconds: float) -> void:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame


func _names() -> Array:
	return Friends.all().map(func(f): return f.name)


func _run() -> void:
	for f in Friends.all():
		Friends.forget(f.room)
	Friends.remember("Ann", "203.0.113.25:24642 192.168.1.20:24642", "192.168.1.20:24642")
	_check(Friends.all()[0].room == "192.168.1.20:24642 203.0.113.25:24642", "the address that worked comes first: %s" % Friends.all()[0].room)
	Friends.remember("Bob", "198.51.100.4:24642", "198.51.100.4:24642")
	_check(_names() == ["Bob", "Ann"] and Friends.whose("203.0.113.25") == "Ann", "the last one played with comes first")
	Friends.remember("ann", "203.0.113.99:24642", "203.0.113.99:24642")
	_check(_names() == ["ann", "Bob"] and Friends.whose("203.0.113.25:24642") == "", "a new address replaces the old one")
	Friends.remember("Ann", "192.168.1.20:24642", "192.168.1.20:24642")
	_check(Friends.all()[0].room == "192.168.1.20:24642 203.0.113.99:24642", "joining at home keeps the address for elsewhere")
	Friends.remember("Wizard", "198.51.100.7:24642", "198.51.100.7:24642")
	Friends.remember("Wizard", "198.51.100.8:24642", "198.51.100.8:24642")
	_check(_names() == ["Wizard", "Wizard", "Ann", "Bob"], "two friends without a name stay two")
	Friends.remember("Cleo", "198.51.100.8:24642", "198.51.100.8:24642")
	_check(_names() == ["Cleo", "Wizard", "Ann", "Bob"], "the same address with another name is the same friend")
	for i in 9:
		Friends.remember("F%d" % i, "198.51.100.%d:24642" % (20 + i), "198.51.100.%d:24642" % (20 + i))
	_check(Friends.all().size() == Friends.MOST and _names()[0] == "F8", "only the last few are kept")
	var now := Time.get_unix_time_from_system()
	_check(Friends.when(now) == "today" and Friends.when(now - 86400.0) == "yesterday" and Friends.when(now - 5 * 86400.0) == "5 days ago", "when it was, in words")
	for f in Friends.all():
		Friends.forget(f.room)
	_check(Friends.all().is_empty(), "friends can be forgotten")
	var cfg := ConfigFile.new()
	cfg.set_value("friends", "hosts", [5, {"name": 3}, {"name": "X", "room": "nothing", "at": 1.0}])
	cfg.save(Friends.FILE)
	_check(Friends.all().is_empty(), "a damaged file is no trouble")

	var host := Net.new()
	root.add_child(host)
	host.use_router = false
	var info := {"name": "Rosie", "players": 2, "seats": 4, "full": false}
	host.about = func(): return info
	host.host()
	var port: int = host._udp.get_local_port()
	_check(port >= Net.PORT and port < Net.PORT + Net.SPARE_PORTS, "the host listens where others look (%d)" % port)
	Friends.remember("Rosie", "127.0.0.1:%d" % port, "127.0.0.1:%d" % port)
	Friends.remember("Gone", "127.0.0.1:9", "127.0.0.1:9")
	var seeker := Nearby.new()
	seeker.local = false
	root.add_child(seeker)
	seeker.start()
	await _until(func(): return seeker.games.size() == 1, 5.0)
	var g := seeker.find("Rosie", "127.0.0.1:%d" % port)
	_check(g.get("name") == "Rosie" and g.players == 2 and g.seats == 4 and g.version == Net.VERSION, "a friend's open game is found: %s" % g)
	_check(seeker.find("Gone", "127.0.0.1:9").is_empty() and host.links.is_empty() and host._dialing.is_empty(), "and nobody joined by looking")
	info.players = 4
	info.full = true
	seeker._next = 0.0
	await _until(func(): return seeker.games.values()[0].full, 5.0)
	_check(seeker.games.values()[0].full, "it is seen filling up")

	# An answer nobody asked for, and one from the internet.
	var d := PackedByteArray([0x48, 0x58, Net.VERSION, Net.Kind.HERE, 1, 2, 3, 4, 5, 6, 7, 8, 9, 9, 9, 9, 9, 9, 9, 9, 1, 4, 0])
	seeker._read(d, "127.0.0.1", 5)
	_check(seeker.games.size() == 1, "an answer without the right word is ignored")
	for i in 8:
		d[4 + i] = seeker._word[i]
	d[2] = Net.VERSION + 1
	seeker._read(d, "203.0.113.5", 5)
	_check(seeker.games.size() == 2 and seeker.find("", "203.0.113.5:5").version == Net.VERSION + 1, "a game of another version is found too")

	# The host closes the game.
	host.close()
	seeker._clock = 0.0
	for i in Nearby.PATIENCE + 1:
		seeker._next = 0.0
		seeker._next_friends = 0.0
		await _until(func(): return seeker._next > 0.0, 1.0)
	_check(seeker.games.is_empty(), "a game that closed goes away")
	seeker.stop()

	for t in [[[["192.168.1.5", 1]], [], "isn't connected"], [[["192.168.1.5", 1]], ["192.168.7.2"], "somewhere else"], [[["192.168.1.5", 1]], ["192.168.1.2"], "on your network"],
			[[["100.70.1.2", 1]], ["192.168.1.2", "100.90.3.4"], "on your network"], [[["203.0.113.5", 1], ["192.168.1.5", 1]], ["192.168.7.2"], "still open"]]:
		var said := Net.nobody(t[0], t[1])
		_check(t[2] in said, "nobody at %s from %s: %s" % [t[0], t[1], said])
	Friends.remember("Ann", "203.0.113.5:1", "203.0.113.5:1")
	_check("Either Ann" in Net.nobody([["203.0.113.5", 1]], ["192.168.7.2"]), "a friend who doesn't answer is named")
	host.by_hand = "203.0.113.77"
	host.host()
	_check(host.status().invite.begins_with("203.0.113.77:"), "an address typed by the host is sent along")
	host.close()
	print("%d problems" % bad)
	quit(1 if bad else 0)
