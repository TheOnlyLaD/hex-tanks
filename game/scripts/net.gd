class_name Net
extends Node
## Connects players straight to each other, with no router setup and no server of your own:
##   1. Ask a public STUN server which address this computer has on the internet.
##   2. Swap addresses with friends through free public servers, using the four-letter code: PeerJS's matchmaking
##      server first, and public message servers (see mailbox.gd) if that brings no answer within a few seconds.
##   3. Both sides send small packets at each other until one gets through (UDP hole punching).
## After that the game talks directly, computer to computer. The host may also ask the router to open a port (UPnP).
##
## The messages are built so that losing one never matters: each carries the full current state.

signal opened                 ## Host: the room is ready. Guest: connected to the host.
signal failed(message: String)
signal lost(message: String)
signal status_changed         ## Host: something in status() is different.
signal joined(id: String)
signal left(id: String)
signal controls(id: String, data: Dictionary)
signal snapshot(data: Dictionary)
signal roster(data: Dictionary)

enum Kind { PUNCH, PUNCH_BACK, CONTROLS, SNAPSHOT, ROSTER, BYE, FULL }

const MAGIC := 0x5848      # "HX"
const VERSION := 3         ## Raise this when old and new copies of the game can't play together.
const BUILD := 3           ## Counts builds within a VERSION. The title screen shows both, as "Version 3.3".
const SIGNAL_URL := "wss://0.peerjs.com/peerjs"
const MAIL_SERVERS := ["wss://broker.emqx.io:8084/mqtt", "wss://broker.hivemq.com:8884/mqtt", "wss://test.mosquitto.org:8081/mqtt"]
const MAIL_AFTER := 2.5    ## Seconds a guest gives PeerJS before asking through the message servers too.
const ROOM := "hextanks-gd3-"  ## Stays the same in every version, so a guest can find any host and be told if theirs differs.
const OLD_ROOMS := ["hextanks-gd1-", "hextanks-gd2-"]  ## Versions 1 and 2 each had their own.
const OFFERS := 3          ## How often a guest looks for the host before giving up.
const STUN := [["stun.l.google.com", 19302], ["stun.cloudflare.com", 3478]]
const PORT := 24642        ## The host listens here if it can, so it can be forwarded by hand and typed with an address.
const LETTERS := "bcdfghjkmnpqrstvwxyz"
const JOIN_TIME := 22.0
const QUIET := 7.0         ## Seconds of silence before a player counts as gone.

var hosting := false
var active := false
var code := ""
var links := {}            ## Host: key -> {addr, port, heard}. Guest: only the host, under "host".
var signal_url := SIGNAL_URL
var use_stun := true

var _udp := PacketPeerUDP.new()
var _ws := WebSocketPeer.new()
var _mail := Mailbox.new()
var _mail_urls: Array = MAIL_SERVERS
var _next_mail := 0.0
var _my_key := ""          # secret per player, proves who a packet is from
var _my_addrs: Array = []
var _dialing := {}         # key -> {addrs, until}
var _clock := 0.0
var _started := 0.0
var _next_beat := 0.0
var _next_punch := 0.0
var _next_stun := 0.0
var _public := ""
var _public_port := 0
var _upnp_address := ""
var _ws_open := false
var _offers := 0           # guest: how often it has asked for the host
var _next_offer := 0.0
var _empty_rooms := {}     # rooms the server says nobody is in
var _is_open := false
var _tries := 0
var _stun_ids: Array = []
var _thread: Thread
var _upnp: UPNP
var _upnp_port := 0
var _router := -1          # -1 still asking, 0 it did not open the port, 1 it did
var _direct := false       # guest: joining by address, without matchmaking
var _last_status := {}


## Goes to the game's log file, so a failed connection can be looked into later. Never put addresses in it.
func _note(text: String) -> void:
	print("[online %.1f %s] %s" % [_clock, "host" if hosting else "guest", text])


func _ready() -> void:
	for a in OS.get_cmdline_user_args():  # used by the tests
		if a == "--signal=none":  # as if PeerJS were down
			signal_url = "ws://127.0.0.1:1/x"
		elif a.begins_with("--signal="):
			signal_url = a.trim_prefix("--signal=")
			use_stun = false
			_mail_urls = []
		if a.begins_with("--mail="):
			_mail_urls = [a.trim_prefix("--mail=")]
	_mail.note.connect(_got_note)


func host() -> void:
	_begin(true)
	code = _random_code()
	_open_signal()
	_mail.open(_mail_urls, code, ["host"])


## `room` is a four-letter code, or the host's address such as "203.0.113.25:24642".
func join(room: String) -> void:
	_begin(false)
	var at := parse_address(room)
	if at:
		_direct = true
		code = ""
		_dialing["host"] = {"addrs": [at], "until": INF}
		_note("joining by address")
		return
	code = room.to_lower()
	_open_signal()
	_mail.open(_mail_urls, code, ["guest-" + _my_key.sha256_text().left(16)])


## [ip, port] from what a player typed, or [] if it isn't an address. The port may be left out.
static func parse_address(text: String) -> Array:
	var p := text.strip_edges().split(":")
	if p.size() > 2 or p[0].count(".") != 3 or not p[0].is_valid_ip_address():
		return []
	if p.size() == 1:
		return [p[0], PORT]
	return [p[0], int(p[1])] if p[1].is_valid_int() and int(p[1]) > 0 and int(p[1]) < 65536 else []


## What the host's lobby shows about how friends can get in.
func status() -> Dictionary:
	var port := _udp.get_local_port()
	var address := _public
	if address == "" and _upnp_port and _upnp_address != "":
		address = _upnp_address
	if address != "":
		address += ":%d" % (port if _router == 1 or _public_port == 0 or port == PORT else _public_port)
	return {"code": code, "address": address, "code_ready": _ws_open or _mail.ready_count > 0, "port": port, "port_open": _router}


func close() -> void:
	if active and _is_open:
		for key in links:
			_send(links[key].addr, links[key].port, Kind.BYE)
	active = false
	_udp.close()
	_ws.close()
	_mail.close()
	links.clear()
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	if _upnp_port and _upnp:
		_upnp.delete_port_mapping(_upnp_port, "UDP")
	_upnp_port = 0


func _exit_tree() -> void:
	close()


func _begin(as_host: bool) -> void:
	close()
	hosting = as_host
	active = true
	_is_open = false
	_ws_open = false
	_offers = 0
	_next_offer = 0.0
	_next_mail = MAIL_AFTER
	_empty_rooms.clear()
	_tries = 0
	_public = ""
	_public_port = 0
	_upnp_address = ""
	_router = -1
	_direct = false
	_last_status = {}
	_my_addrs = []
	_dialing.clear()
	_clock = 0.0
	_started = 0.0
	_next_stun = 0.0
	_next_beat = 5.0
	_my_key = Crypto.new().generate_random_bytes(8).hex_encode()
	_udp = PacketPeerUDP.new()
	if not hosting or _udp.bind(PORT, "0.0.0.0", 1 << 20) != OK:  # a second copy on this computer may have it
		_udp.bind(0, "0.0.0.0", 1 << 20)
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or _is_172_private(ip):
			_my_addrs.append([ip, _udp.get_local_port()])
	if not use_stun:
		_my_addrs.append(["127.0.0.1", _udp.get_local_port()])
	elif hosting:
		_thread = Thread.new()
		_thread.start(_open_router.bind(_udp.get_local_port()))


static func _is_172_private(ip: String) -> bool:
	var p := ip.split(".")
	return p.size() == 4 and p[0] == "172" and int(p[1]) >= 16 and int(p[1]) <= 31


func _random_code() -> String:
	var out := ""
	for i in 4:
		out += LETTERS[randi() % LETTERS.length()]
	return out


## Many home routers will open a port when asked nicely. It closes by itself after two hours, or when the host leaves.
func _open_router(port: int) -> void:
	var u := UPNP.new()
	if u.discover(2000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
		# Some routers refuse a lease that ends, and only take one that stays until it is removed.
		if u.add_port_mapping(port, port, "Hex Tanks", "UDP", 7200) == UPNP.UPNP_RESULT_SUCCESS or u.add_port_mapping(port, port, "Hex Tanks", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS:
			_router_opened.call_deferred(u, port, u.query_external_address())
			return
	_router_refused.call_deferred()


func _router_refused() -> void:
	_router = 0
	_note("the router did not open a port")


func _router_opened(u: UPNP, port: int, address: String) -> void:
	_upnp = u
	_upnp_port = port
	_router = 1
	_upnp_address = address if address.is_valid_ip_address() else ""
	_note("the router opened a port")
	if active and address.is_valid_ip_address():
		_add_address(address, port)


func _add_address(ip: String, port: int) -> void:
	if not _my_addrs.has([ip, port]):
		_my_addrs.append([ip, port])


# --- matchmaking (the same small protocol the PeerJS library speaks) ---

func _open_signal() -> void:
	_ws = WebSocketPeer.new()
	_ws_open = false
	var id := ROOM + code if hosting else ROOM + "guest-" + _my_key
	var url := "%s?key=peerjs&id=%s&token=%s&version=1.5.5" % [signal_url, id, _my_key.left(8)]
	if _ws.connect_to_url(url) != OK and not hosting:
		_fail("Could not reach any matchmaking server. Check your internet connection, or join by address.")


func _poll_signal() -> void:
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED:
		if _is_open and not hosting:
			return  # a guest is done with matchmaking once connected
		if _clock > _next_beat:
			_next_beat = _clock + 5.0
			_note("matchmaking connection closed (%d %s), trying again" % [_ws.get_close_code(), _ws.get_close_reason()])
			_open_signal()
		return
	if state != WebSocketPeer.STATE_OPEN:
		return
	if _ws_open and _clock > _next_beat:
		_next_beat = _clock + 5.0
		_ws.send_text('{"type":"HEARTBEAT"}')
	while _ws.get_available_packet_count() > 0:
		var json := JSON.new()
		if json.parse(_ws.get_packet().get_string_from_utf8()) != OK or not json.data is Dictionary:
			continue
		var m: Dictionary = json.data
		match m.get("type"):
			"OPEN":
				_ws_open = true
				_note("matchmaking server accepted us, version %d.%d" % [VERSION, BUILD])
			"ID-TAKEN":
				_note("room name taken")
				_tries += 1
				if hosting and _tries < 6:
					code = _random_code()
					_open_signal()
					_mail.open(_mail_urls, code, ["host"])
					return
			"ERROR":
				_note("matchmaking error: " + str(m.get("payload")).left(120))
			"OFFER", "ANSWER":
				_got_addresses(_undress(m.get("payload")))
			"EXPIRE":  # nobody has that name
				_empty_rooms[m.get("src")] = true
				_note("nobody at " + str(m.get("src")).left(24))
				# The host may only be reconnecting, so ask again before giving up.
				if not hosting and not _is_open and _dialing.is_empty() and m.get("src") == ROOM + code:
					if _offers >= OFFERS and (_mail.ready_count == 0 or _clock > MAIL_AFTER + 8.0):
						_fail(_not_found())
						return
					_next_offer = _clock + 1.0


func _not_found() -> String:
	# Hosts from versions 1 and 2 can't answer this copy, but the server doesn't call their rooms empty.
	for i in OLD_ROOMS.size():
		if _empty_rooms.has(ROOM + code) and not _empty_rooms.has(OLD_ROOMS[i] + code):
			return _mismatch(i + 1)
	return "No game found with that code. Check it with the host. You both need the same version, and yours is %d.%d." % [VERSION, BUILD]


func _mismatch(theirs: int) -> String:
	var older := theirs < VERSION
	return "The host has %s version of the game (%d). Yours is %d.%d. %s the newest copy." % ["an older" if older else "a newer", theirs, VERSION, BUILD, "The host needs" if older else "You need"]


func _card() -> Dictionary:
	return {"key": _my_key, "addrs": _my_addrs.slice(0, 8), "v": VERSION, "b": BUILD}


func _signal_send(type: String, dst: String) -> void:
	# The public server hangs up on anything that doesn't look like a browser's own connection request, so ours is
	# dressed as one. The card goes in twice, in case the server drops fields it doesn't know.
	var id := "dc_" + _my_key.left(10)
	_ws.send_text(JSON.stringify({"type": type, "dst": dst, "payload": {
		"sdp": {"type": type.to_lower(), "sdp": "v=0\r\na=" + JSON.stringify(_card()) + "\r\n"},
		"type": "data", "connectionId": id, "label": id, "reliable": false, "serialization": "binary", "browser": "chrome", "metadata": _card()}}))


## The card inside a message from _signal_send, or from version 3.2 and older, which sent it bare.
static func _undress(p: Variant) -> Variant:
	if not p is Dictionary or p.has("addrs"):
		return p
	if p.get("metadata") is Dictionary and p.metadata.has("addrs"):
		return p.metadata
	if p.get("sdp") is Dictionary and p.sdp.get("sdp") is String:
		var json := JSON.new()
		if json.parse(p.sdp.sdp.get_slice("a=", 1).strip_edges()) == OK:
			return json.data
	return null


## The same swap through the message servers.
func _got_note(_topic: String, data: Dictionary) -> void:
	if not active or (not hosting and (_is_open or not _dialing.is_empty())):
		return
	_note("a message server delivered a note")
	if not hosting:
		_got_addresses(data)
	elif data.get("key") is String and data.key.length() == 16:
		if not _dialing.has(data.key) and not links.has(data.key):
			_got_addresses(data, false)
		_mail.send("guest-" + data.key.sha256_text().left(16), _card())


func _got_addresses(p: Variant, answer := true) -> void:
	if not p is Dictionary or not p.get("addrs") is Array or not p.get("key") is String or p.key.length() != 16:
		return
	var theirs := int(p.v) if p.get("v") is float else 0
	if not hosting and theirs != VERSION:
		_fail(_mismatch(theirs))
		return
	var addrs := []
	for a in p.addrs.slice(0, 8):
		if a is Array and a.size() == 2 and a[0] is String and a[0].is_valid_ip_address() and int(a[1]) > 1023 and int(a[1]) < 65536:
			addrs.append([a[0], int(a[1])])
	_note("got %d addresses from the other side, version %d, public address known here: %s" % [addrs.size(), theirs, _public != ""])
	if hosting:
		if _dialing.size() > 12:
			return
		_dialing[p.key] = {"addrs": addrs, "until": _clock + 15.0}
		if answer:
			_signal_send("ANSWER", ROOM + "guest-" + p.key)
	else:
		_dialing["host"] = {"addrs": addrs, "until": _clock + 60.0}


# --- finding our own public address ---

func _ask_stun() -> void:
	for s in STUN:
		var ip := IP.resolve_hostname(s[0], IP.TYPE_IPV4)
		if ip == "":
			continue
		var id := Crypto.new().generate_random_bytes(12)
		_stun_ids.append(id)
		var b := StreamPeerBuffer.new()
		b.big_endian = true
		b.put_u16(1); b.put_u16(0); b.put_u32(0x2112A442); b.put_data(id)
		_udp.set_dest_address(ip, s[1])
		_udp.put_packet(b.data_array)


func _read_stun(d: PackedByteArray) -> void:
	if not _stun_ids.has(d.slice(8, 20)):
		return
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.data_array = d
	b.seek(20)
	while b.get_available_bytes() >= 4:
		var type := b.get_u16()
		var size := b.get_u16()
		var at := b.get_position()
		if type == 0x0020 and size >= 8 and b.get_available_bytes() >= 8:
			b.get_u16()
			var port := b.get_u16() ^ 0x2112
			var ip := b.get_u32() ^ 0x2112A442
			_public_port = port
			_public = "%d.%d.%d.%d" % [ip >> 24 & 255, ip >> 16 & 255, ip >> 8 & 255, ip & 255]
			_add_address(_public, port)
			return
		b.seek(mini(d.size(), at + size + (4 - size % 4) % 4))


# --- every frame ---

func _process(dt: float) -> void:
	if not active:
		return
	_clock += dt
	if hosting and not _is_open:  # friends can join by address even if matchmaking is down
		_is_open = true
		opened.emit()
	if not _direct:
		_poll_signal()
		if active and (hosting or not _is_open):
			_mail.poll(dt)
		if not hosting and active and not _is_open and _dialing.is_empty() and _mail.ready_count > 0 and _clock > _next_mail and (_public or not use_stun or _clock > 4.0):
			_next_mail = _clock + 2.0
			_mail.send("host", _card())
	if not active:
		return
	if use_stun and not _direct and _clock > _next_stun:
		_next_stun = _clock + (20.0 if _public else 1.0)  # keeps the router's door open for the host
		_ask_stun()
	if hosting and status() != _last_status:
		_last_status = status()
		status_changed.emit()
	if not hosting and not _direct and not _is_open and _dialing.is_empty() and _ws_open and _clock > _next_offer and (_public or not use_stun or _clock > 4.0):
		_next_offer = _clock + 7.0
		_offers += 1
		_signal_send("OFFER", ROOM + code)
		if _offers == 1:
			for old in OLD_ROOMS:
				_signal_send("OFFER", old + code)
	if _clock > _next_punch:
		_next_punch = _clock + 0.1
		for key in _dialing.keys():
			if _clock > _dialing[key].until:
				_dialing.erase(key)
				continue
			for a in _dialing[key].addrs:
				_send(a[0], a[1], Kind.PUNCH)
	_read_packets()
	if not active:
		return
	if not hosting and not _is_open and _clock > JOIN_TIME:
		if _direct:
			_fail("Nobody answered at that address. The host may need to forward UDP port %d to their computer." % PORT)
		elif _dialing.is_empty():
			_fail(_not_found() if _ws_open or _mail.ready_count > 0 else "Could not reach any matchmaking server. Check your internet connection, or join by address.")
		else:
			_fail("Found the game, but your two networks won't connect directly. Try having someone else host.")
		return
	for key in links.keys():
		if _clock - links[key].heard > QUIET:
			_drop(key, "Lost the connection to the host.")
			if not active:
				return


func _read_packets() -> void:
	for i in 400:
		if not active or _udp.get_available_packet_count() == 0:
			return
		var d := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		var port := _udp.get_packet_port()
		if d.size() >= 20 and d[0] == 1 and d[1] == 1:
			_read_stun(d)
			continue
		if d.size() < 12 or d.decode_u16(0) != MAGIC:
			continue
		if d[2] != VERSION:
			if hosting and d[3] == Kind.PUNCH:
				_send(ip, port, Kind.PUNCH_BACK)  # tells them our version
			elif not hosting and not _is_open and _dialing.has("host"):
				_fail(_mismatch(d[2]))
			continue
		var key := d.slice(4, 12).hex_encode() if hosting else "host"
		var body := d.slice(12)
		match d[3]:
			Kind.PUNCH:
				if hosting and not _dialing.has(key) and not links.has(key) and _dialing.size() < 12:  # someone joining by address
					_dialing[key] = {"addrs": [[ip, port]], "until": _clock + 15.0}
				if _dialing.has(key) or links.has(key):
					_send(ip, port, Kind.PUNCH_BACK)
			Kind.PUNCH_BACK:
				if not _dialing.has(key):
					continue
				_dialing.erase(key)
				links[key] = {"addr": ip, "port": port, "heard": _clock}
				_note("connected")
				if hosting:
					joined.emit(key)
				else:
					_is_open = true
					opened.emit()
			Kind.CONTROLS:
				# A guest may find its way through before the host's own punch is answered.
				if hosting and _dialing.has(key) and not links.has(key):
					_dialing.erase(key)
					links[key] = {"addr": ip, "port": port, "heard": _clock}
					joined.emit(key)
				if hosting and links.has(key):
					links[key].merge({"addr": ip, "port": port, "heard": _clock}, true)  # follows a guest whose address changes
					var c := Codec.unpack_controls(body)
					if c:
						controls.emit(key, c)
			Kind.SNAPSHOT, Kind.ROSTER:
				if hosting or not links.has("host") or links.host.addr != ip or links.host.port != port:
					continue
				links.host.heard = _clock
				var s := Codec.unpack_snapshot(body) if d[3] == Kind.SNAPSHOT else Codec.unpack_roster(body)
				if s:
					(snapshot if d[3] == Kind.SNAPSHOT else roster).emit(s)
			Kind.BYE, Kind.FULL:
				if links.has(key) and links[key].addr == ip and links[key].port == port:
					_drop(key, "That game is full." if d[3] == Kind.FULL else "The host left the game.")


func _send(ip: String, port: int, kind: int, body := PackedByteArray()) -> void:
	var d := PackedByteArray()
	d.resize(4)
	d.encode_u16(0, MAGIC)
	d[2] = VERSION
	d[3] = kind
	d.append_array(_my_key.hex_decode())
	d.append_array(body)
	if _udp.set_dest_address(ip, port) == OK:
		_udp.put_packet(d)


func send_all(kind: int, body: PackedByteArray) -> void:
	for key in links:
		_send(links[key].addr, links[key].port, kind, body)


func send_to(key: String, kind: int, body := PackedByteArray()) -> void:
	if links.has(key):
		_send(links[key].addr, links[key].port, kind, body)


func turn_away(key: String) -> void:
	send_to(key, Kind.FULL)
	links.erase(key)


func _drop(key: String, message: String) -> void:
	links.erase(key)
	if hosting:
		left.emit(key)
	else:
		close()
		lost.emit(message)


func _fail(message: String) -> void:
	_note("gave up: " + message)
	close()
	failed.emit(message)
