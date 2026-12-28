extends SceneTree
## Joining between two copies of Net on this computer, and what the players are told when it doesn't work:
##   godot --headless --path . -s res://tests/join_test.gd

var bad := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "WRONG   ") + what)
	bad += int(not ok)


func _net() -> Net:
	var n := Net.new()
	root.add_child(n)
	n.use_router = false
	return n


## What a player hears from this Net.
func _hear(n: Net) -> Array:
	var said := []
	n.failed.connect(func(m): said.append(m))
	n.stuck.connect(func(m): said.append(m))
	n.opened.connect(func(): said.append("opened"))
	return said


func _until(done: Callable, seconds: float) -> void:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame


func _run() -> void:
	for t in [
			["203.0.113.25:24642", [["203.0.113.25", 24642]]],
			["  203.0.113.25 ", [["203.0.113.25", Net.PORT]]],
			["Come play at 203.0.113.25:5000. Bring snacks!", [["203.0.113.25", 5000]]],
			["203.0.113.25:24642 192.168.1.20:24642", [["203.0.113.25", 24642], ["192.168.1.20", 24642]]],
			["1.2.3.4:5000 1.2.3.4:5000", [["1.2.3.4", 5000]]],
			["krzt", []], ["", []], ["1.2.3", []], ["1.2.3.4.5", []], ["300.1.1.1", []], ["1.2.3.4:0", []], ["1.2.3.4:99999", []]]:
		_check(Net.parse(t[0]) == t[1], "reads \"%s\" as %s" % [t[0], Net.parse(t[0])])
	for t in [["10.1.2.3", true], ["192.168.4.4", true], ["172.16.0.1", true], ["100.70.0.1", true], ["172.32.0.1", false], ["100.128.0.1", false], ["203.0.113.25", false]]:
		_check(Net.is_private(t[0]) == t[1], "%s is %s" % [t[0], "private" if t[1] else "on the internet"])

	var host := _net()
	var told := _hear(host)
	host.host()
	await _until(func(): return host._is_open, 2.0)
	var port: int = host._udp.get_local_port()
	_check(host.status().door == Net.Door.SHUT and host.status().invite.ends_with(":%d" % port), "without a router there is still the address at home")

	var guest := _net()
	var said := _hear(guest)
	guest.join("127.0.0.1:9 127.0.0.1:%d" % port)
	await _until(func(): return guest._is_open and host.links.size() == 1, 5.0)
	_check(said == ["opened"] and host.links.size() == 1, "a guest gets in at whichever address answers: %s" % [said])

	var old := PacketPeerUDP.new()
	old.set_dest_address("127.0.0.1", port)
	var knock := PackedByteArray([0x48, 0x58, Net.VERSION - 1, Net.Kind.PUNCH, 1, 2, 3, 4, 5, 6, 7, 8])
	told.clear()
	for i in 2:
		old.put_packet(knock)
	await _until(func(): return old.get_available_packet_count() > 0 and told, 2.0)
	_check(told.size() == 1 and "older version" in told[0] and host.status().trouble == told[0], "the host hears once about a friend with an older version")
	_check(old.get_packet()[2] == Net.VERSION and host.links.size() == 1, "who hears the host's version, and doesn't get in")

	# The host's game closes without a word and is opened again.
	var key := host._my_key
	var friends := host.links.keys()
	host.close(false)
	await create_timer(0.3).timeout
	host.host(key, friends)
	guest.send_all(Net.Kind.CONTROLS, Codec.pack_controls({"k": 1, "move": Vector2.ZERO, "aim": 0.0, "fire": false, "shots": 0, "wards": 0, "hops": 0, "taunts": 0, "taunt_kind": 0, "pick": -1, "pick_round": -1, "name": "Ann", "hold": false, "t": 0, "bent": 0}))
	await _until(func(): return host.links.size() == 1, 2.0)
	_check(host._udp.get_local_port() != port or host.links.size() == 1, "a guest who never stopped sending is back at once")

	if host.links.is_empty():  # another test took the port meanwhile
		guest.join("127.0.0.1:%d" % host._udp.get_local_port())
		await _until(func(): return host.links.size() == 1 and guest._is_open, 5.0)

	var lost := []
	guest.lost.connect(func(m): lost.append(m))
	host.turn_away(host.links.keys()[0], Net.Kind.REMOVED)
	await _until(func(): return lost, 2.0)
	_check(lost.size() == 1 and "removed you" in lost[0] and not guest.active and host.links.is_empty(), "a removed guest is told so: %s" % [lost])
	guest.join("127.0.0.1:%d" % host._udp.get_local_port())
	await _until(func(): return host.links.size() == 1 and guest._is_open, 5.0)
	_check(host.links.size() == 1, "and can join again")
	guest.close()
	host.close()

	for t in [["127.0.0.1:9", "own network or VPN"], ["203.0.113.25:9 192.168.1.2:9", "still open"]]:
		said = _hear(guest)
		guest.join(t[0])
		guest._clock = Net.JOIN_TIME
		await _until(func(): return not guest.active, 2.0)
		_check(said and t[1] in said[-1], "nobody at %s: %s" % [t[0], said])
	port = 25311  # not the usual one, which another test may take meanwhile
	# The host leaves while the guest's line is dead for a moment.
	for again in [false, true]:
		host.host("", [], port)
		await _until(func(): return host._is_open, 2.0)
		_check(host._udp.get_local_port() == port, "the host has its port again")
		if again:
			break
		guest.join("127.0.0.1:%d" % port)
		await _until(func(): return guest._is_open and host.links, 3.0)
		var heard := []
		guest.lost.connect(func(m): heard.append(m))
		guest.plugged = false
		host.close()
		var end := Time.get_ticks_msec() + 200
		await _until(func(): return Time.get_ticks_msec() > end, 1.0)
		guest.plugged = true
		await _until(func(): return heard, 1.0)
		_check(heard == [Net.CLOSED], "a goodbye gets through a bad line: %s" % [heard])
	# The host crashes and opens the match again, but has never heard of this guest. Then it opens another game instead.
	guest.join("127.0.0.1:%d" % port)
	await _until(func(): return guest._is_open and host.links, 3.0)
	var name := host._my_key
	host.close(false)
	host.host(name, [], port)
	await _until(func(): return host.links, 6.0)
	_check(host.links.has(guest._my_key) and guest.active, "a guest the host doesn't know gets back into its match")
	var left := []
	guest.lost.connect(func(m): left.append(m))
	host.close(false)
	host.host("", [], port)
	await _until(func(): return left, 6.0)
	_check(left == [Net.CLOSED] and host.links.is_empty(), "but not into another one: %s" % [left])
	host.close()
	print("%d problems" % bad)
	quit(1 if bad else 0)
