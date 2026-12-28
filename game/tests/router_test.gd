extends SceneTree
## A host asking its router to let friends in, with a pretend router that answers in every way real ones do:
##   godot --headless --path . -s res://tests/router_test.gd

var bad := 0
var router: Node
var port := 0   # the one this host listens on. Another test may have the usual one.


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "WRONG   ") + what)
	bad += int(not ok)


func _until(done: Callable, seconds := 6.0) -> void:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame


func _ask(change := {}) -> Net:
	var n := Net.new()
	root.add_child(n)
	n.host()
	port = n._udp.get_local_port()
	for k in change:
		router.set(k, change[k])
	await _until(func(): return n.status().door != Net.Door.ASKING)
	return n


## Leaves the game. The router's answers go back to normal.
func _done(n: Net) -> void:
	n.close()
	await _until(func(): return router.open.is_empty(), 1.0)
	n.queue_free()
	var normal := {"answers": true, "outside": "9.8.7.6", "online": true, "taken": false, "refuses_all": false, "only_forever": false}
	for k in normal:
		router.set(k, normal[k])


func _run() -> void:
	router = load("res://tests/router.gd").new()
	root.add_child(router)
	if not router.start():
		print("skipped: another program answers for the router on this computer")
		quit()
		return

	var n := await _ask()
	var s := n.status()
	_check(s.door == Net.Door.OPEN and router.open == {port: [port, Net.LEASE]}, "the router opens the port: %s" % [router.open])
	_check(s.address == "9.8.7.6:%d" % port and s.outside and s.invite.begins_with(s.address + " "), "the address comes from the router")
	_check(Net.parse(s.invite).size() == s.invite.split(" ").size(), "what the host copies is what a friend's game can read")
	router.open.clear()  # it restarted
	n._next_ask = 0.0
	await _until(func(): return router.open.has(port))
	_check(router.open.has(port), "the port is asked for again now and then")
	await _until(func(): return n._thread == null)
	router.answers = false
	n._next_ask = 0.0
	await _until(func(): return n._thread != null)
	await _until(func(): return n._thread == null)
	_check(n.status().door == Net.Door.OPEN and n._next_ask < n._clock + 61.0, "a router that misses one question doesn't count as shut")
	n._lease_ends = 0.0
	n._next_ask = 0.0
	await _until(func(): return n.status().door == Net.Door.SHUT)
	_check(n.status().door == Net.Door.SHUT, "but it does once the port must have closed")
	router.answers = true
	n._next_ask = 0.0
	await _until(func(): return n.status().door == Net.Door.OPEN)
	_check(n.status().door == Net.Door.OPEN, "and it is asked again")
	n.close()
	await _until(func(): return router.open.is_empty())
	_check(router.open.is_empty(), "leaving closes the port")
	_done(n)

	n = await _ask({"taken": true})
	_check(n.status().address == "9.8.7.6:%d" % (port + 1) and router.open == {port + 1: [port, Net.LEASE]}, "a second host in the same home gets the next port: %s" % n.status().address)
	await _done(n)

	n = await _ask({"only_forever": true})
	_check(n.status().door == Net.Door.OPEN and router.open == {port: [port, 0]}, "a router that takes no lease that ends")
	await _done(n)

	n = await _ask({"refuses_all": true})
	_check(n.status().door == Net.Door.SHUT and n.status().address == "9.8.7.6:%d" % port, "a router that refuses still says the address, for a port opened by hand")
	await _done(n)

	n = await _ask({"outside": "100.70.1.2"})
	_check(n.status().door == Net.Door.SHARED and not n.status().outside, "an address shared between homes")
	await _done(n)

	n = await _ask({"outside": "192.168.0.4"})
	_check(n.status().door == Net.Door.SHARED, "a router behind another router")
	await _done(n)

	n = await _ask({"online": false})
	_check(n.status().door == Net.Door.OFFLINE, "a router without internet")
	await _done(n)

	n = await _ask({"answers": false})
	_check(n.status().door == Net.Door.SHUT and not n.status().outside, "no router that answers")
	await _done(n)

	n = Net.new()
	root.add_child(n)
	n.host()
	await _until(func(): return n._thread != null)
	n.close()
	await _until(func(): return n._old_threads.is_empty())
	await create_timer(0.5).timeout
	_check(router.open.is_empty(), "leaving before the router answers leaves no port open")
	print("%d problems" % bad)
	quit(1 if bad else 0)
