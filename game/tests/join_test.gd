extends SceneTree
## Joining between two copies of Net on this computer, and what the players are told when it doesn't work:
##   godot --headless --path . -s res://tests/join_test.gd
## Needs no internet: matchmaking is left out, and the cards that would come through it are handed over here.

var bad := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "WRONG   ") + what)
	bad += int(not ok)


func _net() -> Net:
	var n := Net.new()
	root.add_child(n)
	n.signal_url = "ws://127.0.0.1:1/x"
	n._mail_urls = []
	n.use_stun = false
	return n


## What a player hears from this Net.
func _hear(n: Net) -> Array:
	var said := []
	n.failed.connect(func(m): said.append(m))
	n.stuck.connect(func(m): said.append(m))
	n.progress.connect(func(m): said.append(m))
	n.opened.connect(func(): said.append("opened"))
	return said


## A card the way it arrives, through JSON.
func _sent(n: Net, change := {}) -> Dictionary:
	return JSON.parse_string(JSON.stringify(n._card().merged(change, true)))


func _until(done: Callable, seconds: float) -> void:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame


func _run() -> void:
	var host := _net()
	host.host()
	await _until(func(): return host._is_open, 2.0)

	var guest := _net()
	var said := _hear(guest)
	guest.join(host.code)
	host._got_addresses(_sent(guest))
	guest._got_addresses(_sent(host))
	await _until(func(): return guest._is_open, 5.0)
	_check(said == ["Found it! Connecting...", "opened"], "a guest hears that the game was found, and gets in: %s" % [said])
	guest.close()

	var told := _hear(host)
	host._got_addresses(_sent(guest, {"key": "0123456789abcdef", "v": Net.VERSION - 1}))
	host._got_addresses(_sent(guest, {"key": "0123456789abcdef", "v": Net.VERSION - 1}))  # the same, through another server
	_check(told.size() == 1 and "older version" in told[0] and host.status().trouble == told[0], "the host hears once about a friend with an older version")
	_check(not host._dialing.has("0123456789abcdef"), "and doesn't knock for them")

	told.clear()
	host._got_addresses(_sent(guest, {"key": "0123456789abcdee", "addrs": [["127.0.0.1", 9]]}))
	host._dialing["0123456789abcdee"].until = host._clock + 0.3
	await _until(func(): return told.size() > 0, 2.0)
	_check(told.size() == 1 and "found your game" in told[0], "the host hears about a friend who can't get in")
	host.close()

	var texts := {}
	for c in [["open", {"open": true}, -1], ["mine", {}, 1], ["strict", {"strict": true}, 0], ["both", {}, 0], ["home", {"addrs": [["203.0.113.9", 5000]]}, 0]]:
		said = _hear(guest)
		guest.join("krzt")
		guest._got_addresses(_sent(host, {"addrs": [["127.0.0.1", 9]]}.merged(c[1], true)))
		guest._public = "203.0.113.9"
		guest._router = c[2]
		guest._clock = Net.JOIN_TIME
		await _until(func(): return not guest.active, 2.0)
		texts[said[-1]] = c[0]
		_check(said[-1].begins_with("Found the game"), "%s: %s" % [c[0], said[-1]])
	_check(texts.size() == 5, "each case has advice of its own")

	_check("KRZT" in guest._not_found(), "an unknown code: " + guest._not_found())

	said = _hear(guest)
	guest.join("127.0.0.1:9")
	guest._clock = Net.JOIN_TIME
	await _until(func(): return not guest.active, 2.0)
	_check(said and "port 9 " in said[-1], "a wrong address: %s" % [said])
	print("%d problems" % bad)
	quit(1 if bad else 0)
