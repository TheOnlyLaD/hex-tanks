extends SceneTree
## Does a relay really pass packets on? Borrows an address and sends a packet to itself through it.
##   godot --headless --path . -s res://tests/relay_check.gd [-- host:port secret | host:port user password]
## Prints no addresses.

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var list: Array = Relay.SERVERS
	if a.size() > 1:
		list = [[a[0].get_slice(":", 0), int(a[0].get_slice(":", 1))] + Array(a.slice(1))]
	for s in list:
		await _try(s)
	quit()


func _try(s: Array) -> void:
	var host := PacketPeerUDP.new()
	host.bind(0, "0.0.0.0")
	var guest := PacketPeerUDP.new()
	guest.bind(0, "0.0.0.0")
	var relay := Relay.new()
	relay.servers = [s]
	relay.note.connect(func(text): print("  ", text))
	var ready := [false]
	relay.ready.connect(func(_guest): ready[0] = true)
	print("%s:%d" % [s[0], s[1]])
	# The guest's own public address, as the relay will see it: any STUN server tells.
	var mine := await _public(guest, relay)
	if mine == "":
		print("  could not find this computer's own address")
		return
	relay.allow(mine, host)
	var began := Time.get_ticks_msec()
	var times := []
	var next := 0
	var sent := {}
	var last := began
	while Time.get_ticks_msec() - began < 12000 and not relay.failed and times.size() < 40:
		await process_frame
		relay.poll((Time.get_ticks_msec() - last) / 1000.0)  # frames are much shorter without a window
		last = Time.get_ticks_msec()
		while host.get_available_packet_count():
			var d := host.get_packet()
			if relay.is_relay(host.get_packet_ip(), host.get_packet_port()):
				var got := relay.read(d)
				if got:
					relay.send(got[0], got[1], got[2])  # straight back, so that both ways are tested
		while guest.get_available_packet_count():
			var d := guest.get_packet()
			if d.size() == 1100 and sent.has(d[0]):
				times.append(Time.get_ticks_msec() - sent[d[0]])
				sent.erase(d[0])
		if ready[0] and Time.get_ticks_msec() > next and sent.size() < 80:
			if next == 0:
				print("  ready after %d ms" % (Time.get_ticks_msec() - began))
			next = Time.get_ticks_msec() + 50
			var d := PackedByteArray()
			d.resize(1100)
			d[0] = times.size() + sent.size()
			sent[d[0]] = Time.get_ticks_msec()
			guest.set_dest_address(relay.address[0], relay.address[1])
			guest.put_packet(d)
	times.sort()
	if times:
		print("  WORKS: %d packets of 1100 bytes there and back, middle time %d ms, slowest %d ms, %d missing" % [times.size(), times[times.size() / 2], times[-1], sent.size()])
	else:
		print("  FAILED: no packet came back" if ready[0] else "  FAILED: never got ready")
	relay.stop()


func _public(udp: PacketPeerUDP, _relay: Relay) -> String:
	for s in Net.STUN if OS.get_cmdline_user_args().is_empty() else []:
		var ip := IP.resolve_hostname(s[0], IP.TYPE_IPV4)
		if ip == "":
			continue
		udp.set_dest_address(ip, s[1])
		udp.put_packet(Relay._message(1, PackedByteArray(), Crypto.new().generate_random_bytes(12)))
		var began := Time.get_ticks_msec()
		while Time.get_ticks_msec() - began < 1500:
			await process_frame
			if udp.get_available_packet_count():
				var got := Relay._attributes(udp.get_packet())
				if got.has(0x20):
					return Relay._read_place(got[0x20])[0]
	return "127.0.0.1" if OS.get_cmdline_user_args() else ""
