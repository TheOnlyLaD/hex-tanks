extends SceneTree
## Tests every step of playing online from this computer, one at a time, and says which ones work.
##   godot --headless --main-pack HexTanks.pck -s res://scripts/net_check.gd
## The report has no addresses in it, so it is safe to share.

var out: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _say(ok: bool, text: String) -> void:
	out.append(("ok    " if ok else "FAIL  ") + text)
	print(out[-1])


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _run() -> void:
	print("%s online check, version %d.%d" % [GameName.TEXT, Net.VERSION, Net.BUILD])
	var real := true
	for a in OS.get_cmdline_user_args():
		real = real and (not a.begins_with("--signal=") or a == "--signal=none")
	if real:
		_say(IP.resolve_hostname("0.peerjs.com", IP.TYPE_IPV4) != "", "find the matchmaking server's address")
		await _public_address()

	if real:
		var newest := Newest.new()
		root.add_child(newest)
		newest.look()
		await newest.request_completed
		_say(newest.version != "", "read the newest version from the download page: %s" % newest.version)
	var host := Net.new()
	root.add_child(host)
	var began := Time.get_ticks_msec()
	host.host()
	while not host.status().code_ready and host.active and Time.get_ticks_msec() - began < 20000:
		await process_frame
	_say(host.status().code_ready, "register as a host, %d ms" % (Time.get_ticks_msec() - began))
	await _join(host, "join by address on this computer", "127.0.0.1:%d" % host._udp.get_local_port())
	if host.status().code_ready:
		await _join(host, "join that host from a second copy")
		print("waiting 75 seconds to see whether the host stays registered")
		await _wait(75.0)
		await _join(host, "join again after 75 seconds")
		_say(host._ws_open, "host still connected to matchmaking")
	print("message servers connected: %d" % host._mail.ready_count)
	if real:
		_say(host._public != "", "host learned its public address")
		_say(host._upnp_port > 0, "router opened a port by itself (nice to have)")
	host.close()
	print("done")
	quit()


func _join(host: Net, what: String, way := "") -> void:
	var guest := Net.new()
	root.add_child(guest)
	var end := ["no answer"]
	guest.opened.connect(func(): end[0] = "")
	guest.failed.connect(func(m): end[0] = m)
	var began := Time.get_ticks_msec()
	guest.join(way if way else host.code)
	while end[0] == "no answer" and Time.get_ticks_msec() - began < 30000:
		await process_frame
	_say(end[0] == "", "%s, %d ms %s" % [what, Time.get_ticks_msec() - began, end[0]])
	guest.close()
	guest.queue_free()
	await _wait(1.0)


## Asks both address servers from one port. If they see different ports, the router makes a new one for every
## destination and direct connections usually fail.
func _public_address() -> void:
	var udp := PacketPeerUDP.new()
	udp.bind(0, "0.0.0.0")
	var seen := {}
	for s in Net.STUN:
		var ip := IP.resolve_hostname(s[0], IP.TYPE_IPV4)
		if ip == "":
			_say(false, "find " + s[0])
			continue
		for attempt in 4:
			var b := StreamPeerBuffer.new()
			b.big_endian = true
			b.put_u16(1); b.put_u16(0); b.put_u32(0x2112A442); b.put_data(Crypto.new().generate_random_bytes(12))
			udp.set_dest_address(ip, s[1])
			udp.put_packet(b.data_array)
			await _wait(0.6)
			while udp.get_available_packet_count() > 0:
				var d := udp.get_packet()
				if udp.get_packet_ip() == ip and not seen.has(s[0]):
					var got := _mapped(d)
					if got != "":
						seen[s[0]] = got
			if seen.has(s[0]):
				break
		_say(seen.has(s[0]), "public address from " + s[0])
	if seen.size() == Net.STUN.size():
		var all := seen.values()
		_say(all[0] == all[1], "router keeps the same port for everyone (needed for direct connections)")
		_say(all[0].ends_with(":%d" % udp.get_local_port()), "router keeps the port number unchanged (nice to have)")
		_say(not all[0].begins_with("100."), "not behind a shared provider address, as far as this can tell")


func _mapped(d: PackedByteArray) -> String:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.data_array = d
	b.seek(mini(20, d.size()))
	while b.get_available_bytes() >= 12:
		var type := b.get_u16()
		var size := b.get_u16()
		var at := b.get_position()
		if type == 0x0020:
			b.get_u16()
			var port := b.get_u16() ^ 0x2112
			var ip := b.get_u32() ^ 0x2112A442
			return "%d.%d.%d.%d:%d" % [ip >> 24 & 255, ip >> 16 & 255, ip >> 8 & 255, ip & 255, port]
		b.seek(mini(d.size(), at + size + (4 - size % 4) % 4))
	return ""
