extends SceneTree
## Tests every step of playing online from this computer, one at a time, and says which ones work.
##   godot --headless --main-pack TreadfulMagic.pck -s res://scripts/net_check.gd
## The report has no addresses in it, so it is safe to share.

var out: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _say(ok: bool, text: String) -> void:
	out.append(("ok    " if ok else "FAIL  ") + text)
	print(out[-1])


func _run() -> void:
	print("%s online check, version %d.%d" % [GameName.TEXT, Net.VERSION, Net.BUILD])
	var newest := Newest.new()
	root.add_child(newest)
	newest.look()
	await newest.request_completed
	_say(newest.version != "", "read the newest version from the download page: %s" % newest.version)

	var host := Net.new()
	root.add_child(host)
	var began := Time.get_ticks_msec()
	host.host()
	while host.status().door == Net.Door.ASKING and Time.get_ticks_msec() - began < 20000:
		await process_frame
	var s := host.status()
	_say(s.door == Net.Door.OPEN, "the router lets friends in: %s, %d ms" % [Net.Door.keys()[s.door].to_lower(), Time.get_ticks_msec() - began])
	_say(s.outside, "the router said this home's address on the internet")
	var ways: Array = s.invite.split(" ", false)
	_say(ways.size() > int(s.outside), "this computer has an address at home")
	await _join("join on this computer", "127.0.0.1:%d" % host._udp.get_local_port())
	if ways.size() > int(s.outside):
		await _join("join by the address at home", ways[-1])
	await _join("join with everything the host copies", s.invite)
	if s.outside:  # many routers don't let a home call itself, so a failure here means little
		await _join("join by the internet address, from inside this home (nice to have)", ways[0])
	host.close()
	print("done")
	quit()


func _join(what: String, way: String) -> void:
	var guest := Net.new()
	root.add_child(guest)
	var end := ["no answer"]
	guest.opened.connect(func(): end[0] = "")
	guest.failed.connect(func(m): end[0] = m)
	var began := Time.get_ticks_msec()
	guest.join(way)
	while end[0] == "no answer" and Time.get_ticks_msec() - began < 30000:
		await process_frame
	_say(end[0] == "", "%s, %d ms %s" % [what, Time.get_ticks_msec() - began, end[0]])
	guest.close()
	guest.queue_free()
	await create_timer(1.0).timeout
