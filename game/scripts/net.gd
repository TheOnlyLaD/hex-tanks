class_name Net
extends Node
## Connects players straight to each other, with no router setup and no server of your own:
##   1. Ask a public STUN server which address this computer has on the internet.
##   2. Swap addresses with friends through free public servers, using the four-letter code: PeerJS's matchmaking
##      server first, and public message servers (see mailbox.gd) if that brings no answer within a few seconds.
##   3. Both sides send small packets at each other until one gets through (UDP hole punching). Both may also ask their
##      router to open a port (UPnP).
##   4. If nothing gets through in a few seconds, the host borrows an address on a public relay for that friend (see relay.gd).
## After that the game talks directly, computer to computer, or through the relay if it has to.
##
## The messages are built so that losing one never matters: each carries the full current state.

signal opened                 ## Host: the room is ready. Guest: connected to the host.
signal failed(message: String)
signal lost(message: String)
signal progress(text: String)  ## Guest: how far joining is.
signal stuck(text: String)     ## Host: a friend tried to join and can't.
signal status_changed         ## Host: something in status() is different.
signal joined(id: String)
signal went_quiet(id: String)  ## Host: this player's connection dropped. They may still come back.
signal left(id: String)
signal controls(id: String, data: Dictionary)
signal snapshot(data: Dictionary)
signal roster(data: Dictionary)
signal bolts(data: Dictionary)   ## those that didn't fit in a snapshot
signal look(id: String, data: PackedByteArray)   ## see scripts/looks.gd

enum Kind { PUNCH, PUNCH_BACK, CONTROLS, SNAPSHOT, ROSTER, BYE, FULL, LOOK, BOLTS }

const MAGIC := 0x5848      # "HX"
const VERSION := 11        ## Raise this when old and new copies of the game can't play together.
const BUILD := 0           ## Counts builds within a VERSION. The title screen shows both, as "Version 7.0".
const SIGNAL_URL := "wss://0.peerjs.com/peerjs"
const MAIL_SERVERS := ["wss://broker.emqx.io:8084/mqtt", "wss://broker.hivemq.com:8884/mqtt", "wss://test.mosquitto.org:8081/mqtt"]
const MAIL_AFTER := 1.2    ## Seconds a guest gives PeerJS before asking through the message servers too. It takes about half a second when it is well.
const ROOM := "hextanks-gd3-"  ## Stays the same in every version, so a guest can find any host and be told if theirs differs.
const OLD_ROOMS := ["hextanks-gd1-", "hextanks-gd2-"]  ## Versions 1 and 2 each had their own.
const OFFERS := 3          ## How often a guest looks for the host before giving up.
const STUN := [["stun.l.google.com", 19302], ["stun.cloudflare.com", 3478]]
const PORT := 24642        ## The host listens here if it can, so it can be forwarded by hand and typed with an address.
const LETTERS := "bcdfghjkmnpqrstvwxyz"
const JOIN_TIME := 22.0
const NO_SERVER_TIME := 10.0  ## A guest without internet hears about it sooner.
const QUIET_AFTER := 0.8   ## Seconds of silence after which someone joining with the same name is the same person, back after a crash.
const AWAY_AFTER := 2.5    ## Seconds of silence before a bot drives a player's tank for them.
const KEEP_SEAT := 120.0   ## How long the host waits for them to come back.
const SEEK_AGAIN := 5.0    ## Then a guest also asks matchmaking for the host again, in case an address has changed.
const RELAY_AFTER := 3.0   ## Seconds the host tries to reach a guest directly before it offers the relay.
const RELAYED := "relay "  ## In front of a guest's address when packets go through the relay.
const GIVE_UP := 90.0      ## How long a guest keeps trying to reach a host that went silent.

var hosting := false
var active := false
var code := ""
var in_match := false      ## Guest: closing the whole game now keeps the seat, so the player can come back to it.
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
var _dialing := {}         # key -> {addrs, until}, and for the host {since, relay: whether it was offered}
var _refused := {}         # host: keys of guests who found the game full
var _relay := Relay.new()  # host: for guests who can't be reached directly
var _relay_idle := 0.0
var _relay_address := []   # guest: which of the host's addresses is the relay
var _clock := 0.0
var _started := 0.0
var _next_beat := 0.0
var _next_punch := 0.0
var _next_stun := 0.0
var _public := ""
var _public_port := 0
var _upnp_address := ""
var _ws_open := false      # the matchmaking server knows us
var _ws_since := -1.0      # when the line to it was opened, or -1
var _offers := 0           # guest: how often it has asked for the host
var _next_offer := 0.0
var _empty_rooms := {}     # rooms the server says nobody is in
var _is_open := false
var _tries := 0
var _stun_ids := {}        # id of a question -> which server it went to
var _stun_ports := {}      # which server -> the port it saw us use
var _lookups := {}         # which server -> its address being looked up
var _their := {}           # guest: what the host's card says about its router, see _card()
var _trouble := ""         # host: what kept the last friend out
var _told := {}            # host: keys of guests the player has heard about
var _stun: Array = STUN
var _thread: Thread
var _old_threads: Array[Thread] = []
var _session := 0          # counts games hosted and joined, so an answer for the last one is not used in this one
var _upnp: UPNP
var _upnp_port := 0
var _router := -1          # -1 still asking, 0 it did not open the port, 1 it did
var _direct := false       # guest: joining by address, without matchmaking
var _expected := []        # host: keys of friends from a match that is carried on
var _seeking := false      # guest: looking for the host, at first or again after losing it
var _seek_from := 0.0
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
		if a.begins_with("--stun="):
			_stun = [[a.get_slice("=", 1).get_slice(":", 0), int(a.get_slice(":", 1))]]
			use_stun = true
		if a.begins_with("--mail="):
			_mail_urls = [a.trim_prefix("--mail=")]
		if a.begins_with("--relay="):  # host:port:secret, or none
			var at := a.trim_prefix("--relay=").split(":")
			_relay.servers = [[at[0], int(at[1]), at[2]]] if at.size() == 3 else []
	_relay.note.connect(_note)
	_relay.ready.connect(_offer_relay)
	_mail.note.connect(_got_note)


## With `room` and `key` from before, it opens the same room again. Friends who are still looking for it find their way back.
func host(room := "", key := "", friends := []) -> void:
	_begin(true)
	code = room if room else _random_code()
	if key:
		_my_key = key
	_expected = friends
	_open_signal()
	_mail.open(_mail_urls, code, ["host"])
	_ask_router()


## `room` is a four-letter code, or the host's address such as "203.0.113.25:24642".
func join(room: String) -> void:
	_begin(false)
	_seeking = true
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
	_ask_router()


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
	return {"code": code, "address": address, "code_ready": _ws_open or _mail.ready_count > 0, "port": port, "port_open": _router, "trouble": _trouble}


func close(goodbye := true) -> void:
	if active and _is_open and goodbye:
		for key in links:
			for i in 3:  # nobody answers this one, so say it a few times
				_send(links[key].addr, links[key].port, Kind.BYE)
	active = false
	_relay.stop()
	_udp.close()
	_ws.close()
	_mail.close()
	links.clear()
	if _thread:
		_old_threads.append(_thread)  # still talking to the router for a second or two: nobody should have to wait for that
		_thread = null
	if _upnp_port and _upnp:
		_upnp.delete_port_mapping(_upnp_port, "UDP")
	_upnp_port = 0


func _exit_tree() -> void:
	close(hosting or not in_match)
	for t in _old_threads:
		t.wait_to_finish()
	_old_threads.clear()


func _begin(as_host: bool) -> void:
	close()
	hosting = as_host
	active = true
	in_match = false
	_expected = []
	_session += 1
	_is_open = false
	_ws_open = false
	_offers = 0
	_next_offer = 0.0
	_next_mail = MAIL_AFTER
	_empty_rooms.clear()
	_tries = 0
	_public = ""
	_public_port = 0
	_stun_ids.clear()
	_stun_ports.clear()
	_their = {}
	_trouble = ""
	_told.clear()
	_upnp_address = ""
	_router = -1
	_direct = false
	_last_status = {}
	_seeking = false
	_seek_from = 0.0
	_dialing.clear()
	_refused.clear()
	_clock = 0.0
	_started = 0.0
	_next_stun = 0.0
	_next_beat = 5.0
	_my_key = Crypto.new().generate_random_bytes(8).hex_encode()
	_udp = PacketPeerUDP.new()
	if not hosting or _udp.bind(PORT, "0.0.0.0", 1 << 20) != OK:  # a second copy on this computer may have it
		_udp.bind(0, "0.0.0.0", 1 << 20)
	_list_addresses()
	_relay_idle = 0.0
	_relay_address = []


func _list_addresses() -> void:
	_my_addrs = []
	for ip in IP.get_local_addresses():
		if _is_private(ip) and not ip.begins_with("127."):
			_my_addrs.append([ip, _udp.get_local_port()])
	if not use_stun:
		_my_addrs.append(["127.0.0.1", _udp.get_local_port()])


## Guest: the host went silent. Its address or ours may have changed, so swap them again while still listening on the
## old ones. The host knows us by our key, so the game simply goes on.
func _seek_again() -> void:
	_note("looking for the host again")
	_seeking = true
	_seek_from = _clock
	_offers = 0
	_next_offer = _clock
	_next_mail = _clock + MAIL_AFTER
	_public = ""
	_public_port = 0
	_next_stun = 0.0
	_list_addresses()
	_open_signal()
	_mail.open(_mail_urls, code, ["guest-" + _my_key.sha256_text().left(16)])


func _found_again() -> void:
	_note("heard the host again")
	_seeking = false
	_dialing.clear()
	_ws.close()
	_mail.close()


static func _is_private(ip: String) -> bool:
	return ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("127.") or _is_172_private(ip)


static func _is_172_private(ip: String) -> bool:
	var p := ip.split(".")
	return p.size() == 4 and p[0] == "172" and int(p[1]) >= 16 and int(p[1]) <= 31


func _random_code() -> String:
	var out := ""
	for i in 4:
		out += LETTERS[randi() % LETTERS.length()]
	return out


func _ask_router() -> void:
	if use_stun:
		_thread = Thread.new()
		UPNPDevice.new()  # Godot warns when the first one of a kind is made outside the main thread
		_thread.start(_open_router.bind(UPNP.new(), _udp.get_local_port(), _session))


## Many home routers will open a port when asked nicely. It closes by itself after two hours, or when the host leaves.
func _open_router(u: UPNP, port: int, session: int) -> void:
	if u.discover(2000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
		# Some routers refuse a lease that ends, and only take one that stays until it is removed.
		if u.add_port_mapping(port, port, GameName.TEXT, "UDP", 7200) == UPNP.UPNP_RESULT_SUCCESS or u.add_port_mapping(port, port, GameName.TEXT, "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS:
			_router_opened.call_deferred(u, port, u.query_external_address(), session)
			return
	_router_refused.call_deferred(session)


func _router_refused(session: int) -> void:
	if session != _session or not active:
		return
	_router = 0
	_note("the router did not open a port")


func _router_opened(u: UPNP, port: int, address: String, session: int) -> void:
	if session != _session or not active:
		u.delete_port_mapping(port, "UDP")
		return
	_upnp = u
	_upnp_port = port
	_router = 1
	_upnp_address = address if address.is_valid_ip_address() else ""
	_note("the router opened a port")
	if address.is_valid_ip_address():
		_add_address(address, port)
		if _seeking and _dialing.has("host"):  # the host already has the old list
			_say_where()


func _add_address(ip: String, port: int) -> void:
	if not _my_addrs.has([ip, port]):
		_my_addrs.append([ip, port])


# --- matchmaking (the same small protocol the PeerJS library speaks) ---

func _open_signal() -> void:
	_ws = WebSocketPeer.new()
	_ws_open = false
	_ws_since = -1.0
	var id := ROOM + code if hosting else ROOM + "guest-" + _my_key
	var url := "%s?key=peerjs&id=%s&token=%s&version=1.5.5" % [signal_url, id, _my_key.left(8)]
	_ws.connect_to_url(url)  # if this fails it reads as closed, and is tried again


func _poll_signal() -> void:
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED:
		if not hosting and not _seeking:
			return  # a guest is done with matchmaking once connected
		if _clock > _next_beat:
			_next_beat = _clock + 5.0
			_note("matchmaking connection closed (%d %s), trying again" % [_ws.get_close_code(), _ws.get_close_reason()])
			_open_signal()
		return
	if state != WebSocketPeer.STATE_OPEN:
		return
	if _ws_since < 0.0:
		_ws_since = _clock
	elif not _ws_open and _clock - _ws_since > 1.5:
		_ws_open = true  # it says nothing to someone who comes back before it noticed they were gone
		_note("matchmaking server still knew us")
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
				if _seeking and _dialing.is_empty() and m.get("src") == ROOM + code:
					if not _is_open and _offers >= OFFERS and (_mail.ready_count == 0 or _clock > MAIL_AFTER + 8.0):
						_fail(_not_found())
						return
					_next_offer = _clock + 1.0


func _not_found() -> String:
	# Hosts from versions 1 and 2 can't answer this copy, but the server doesn't call their rooms empty.
	for i in OLD_ROOMS.size():
		if _empty_rooms.has(ROOM + code) and not _empty_rooms.has(OLD_ROOMS[i] + code):
			return _mismatch(i + 1)
	return "There is no game with the code %s right now. Check the letters with the host, and that their game is still open." % code.to_upper()


## Whether this home's router gives every connection a port of its own, which makes direct connections hard. Two servers
## must have answered to know.
func _strict() -> bool:
	return _stun_ports.size() > 1 and _stun_ports.values().any(func(p): return p != _stun_ports.values()[0])


## Guest: the host was found, but no packet got through. Says what is most likely in the way, and what to try.
func _no_way_in() -> String:
	if _public and _dialing.host.addrs.any(func(a): return a[0] == _public):
		return "Found the game on your own network, but the host's computer doesn't answer. The host should allow %s in Windows Firewall. Guest Wi-Fi can also keep computers apart." % GameName.TEXT
	if _their.get("open", false):
		return "Found the game, but something blocks the way. The host should allow %s in Windows Firewall. If you use a VPN, or a school or work network, try without it." % GameName.TEXT
	if _router == 1:
		return "Found the game, but the host's router won't let you in. Yours lets friends in, so host the game yourself and have them join you."
	if _their.get("strict", false) and not _strict():
		return "Found the game, but the host's router won't let you in. You or another friend should host instead."
	return "Found the game, but your two routers won't connect. Have another friend host, or ask the host to forward UDP port %d on their router." % PORT


## Host: tells the player that a friend can't get in, once for each try.
func _keep_out(key: String, text: String) -> void:
	if _told.has(key):
		return
	_told[key] = true
	_trouble = text
	_note("a friend couldn't get in")
	stuck.emit(text)


func _mismatch(theirs: int) -> String:
	var older := theirs < VERSION
	return "The host has %s version of the game (%d). Yours is %d.%d. %s the newest copy." % ["an older" if older else "a newer", theirs, VERSION, BUILD, "The host needs" if older else "You need"]


func _card(with_relay := false) -> Dictionary:
	var out := {"key": _my_key, "addrs": _my_addrs.slice(0, 8), "v": VERSION, "b": BUILD, "open": _router == 1, "strict": _strict()}
	if with_relay:
		out.addrs = [_relay.address] + _my_addrs.slice(0, 7)
		out.relay = _relay.address
	return out


## Guest: tells the host our addresses.
func _say_where() -> void:
	if _ws_open:
		_signal_send("OFFER", ROOM + code)
	if _mail.ready_count > 0:
		_mail.send("host", _card())


## Host: a relay is ready for a guest who couldn't be reached, so say where it is.
func _offer_relay(guest: String) -> void:
	for key in _dialing:
		if _dialing[key].get("relay", false) and _dialing[key].addrs.any(func(a): return a[0] == guest):
			_note("offering the relay")
			_signal_send("ANSWER", ROOM + "guest-" + key, _card(true))
			_mail.send("guest-" + key.sha256_text().left(16), _card(true))


func _signal_send(type: String, dst: String, card := _card()) -> void:
	if not _ws_open:
		return
	# The public server hangs up on anything that doesn't look like a browser's own connection request, so ours is
	# dressed as one. The card goes in twice, in case the server drops fields it doesn't know.
	var id := "dc_" + _my_key.left(10)
	_ws.send_text(JSON.stringify({"type": type, "dst": dst, "payload": {
		"sdp": {"type": type.to_lower(), "sdp": "v=0\r\na=" + JSON.stringify(card) + "\r\n"},
		"type": "data", "connectionId": id, "label": id, "reliable": false, "serialization": "binary", "browser": "chrome", "metadata": card}}))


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
	if not active or (not hosting and (not _seeking or (not _dialing.is_empty() and not data.has("relay")))):
		return
	_note("a message server delivered a note")
	if not hosting:
		_got_addresses(data)
	elif data.get("key") is String and data.key.length() == 16:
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
		if a is Array and a.size() == 2 and a[0] is String and a[0].is_valid_ip_address() and a[1] is float and int(a[1]) > 1023 and int(a[1]) < 65536:
			addrs.append([a[0], int(a[1])])
	_note("got %d addresses from the other side, version %d, public address known here: %s" % [addrs.size(), theirs, _public != ""])
	if hosting:
		if links.has(p.key) and _clock - links[p.key].heard < 1.0:
			return  # already here: this came the other way round
		if theirs != VERSION:  # the answer tells them the same
			if answer:
				_signal_send("ANSWER", ROOM + "guest-" + p.key)
			_keep_out(p.key, "A friend tried to join with %s version of the game (%d). Yours is %d.%d. Everyone needs the same one." % ["an older" if theirs < VERSION else "a newer", theirs, VERSION, BUILD])
			return
		if _dialing.has(p.key):  # more addresses, or the same through another server
			_dialing[p.key].merge({"addrs": addrs, "until": _clock + 18.0}, true)
		elif _dialing.size() > 12:
			return
		else:
			_dialing[p.key] = {"addrs": addrs, "until": _clock + 18.0, "since": _clock}
		if answer:
			_signal_send("ANSWER", ROOM + "guest-" + p.key)
	else:
		if p.get("relay") is Array:
			_relay_address = addrs.slice(0, 1)
			_note("the host offers a relay")
		_their = p
		if not _is_open and not _dialing.has("host"):
			progress.emit("Found it! Connecting...")
		_dialing["host"] = {"addrs": addrs, "until": _clock + (12.0 if _is_open else 60.0), "key": p.key}


# --- finding our own public address ---

func _ask_stun() -> void:
	if _stun_ids.size() > 20:  # what those servers haven't answered by now is lost
		_stun_ids.clear()
	for i in _stun.size():
		if not _lookups.has(i):  # waiting for the answer here would freeze the game for as long as the internet is down
			_lookups[i] = IP.resolve_hostname_queue_item(_stun[i][0], IP.TYPE_IPV4)


## Sends the question to each server whose address is known by now.
func _poll_lookups() -> void:
	for i in _lookups.keys():
		var state := IP.get_resolve_item_status(_lookups[i])
		if state == IP.RESOLVER_STATUS_WAITING:
			continue
		var ip := IP.get_resolve_item_address(_lookups[i]) if state == IP.RESOLVER_STATUS_DONE else ""
		IP.erase_resolve_item(_lookups[i])
		_lookups.erase(i)
		if ip == "":
			continue
		var id := Crypto.new().generate_random_bytes(12)
		_stun_ids[id] = i
		var b := StreamPeerBuffer.new()
		b.big_endian = true
		b.put_u16(1); b.put_u16(0); b.put_u32(0x2112A442); b.put_data(id)
		_udp.set_dest_address(ip, _stun[i][1])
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
			_stun_ports[_stun_ids[d.slice(8, 20)]] = port
			_public = "%d.%d.%d.%d" % [ip >> 24 & 255, ip >> 16 & 255, ip >> 8 & 255, ip & 255]
			_add_address(_public, port)
			return
		b.seek(mini(d.size(), at + size + (4 - size % 4) % 4))


# --- every frame ---

func _process(dt: float) -> void:
	for t in _old_threads.filter(func(t): return not t.is_alive()):
		t.wait_to_finish()
		_old_threads.erase(t)
	if not active:
		return
	_clock += minf(dt, 0.25)  # a computer that froze for a while shouldn't think everyone else went quiet
	if hosting and not _is_open:  # friends can join by address even if matchmaking is down
		_is_open = true
		opened.emit()
	if not _direct:
		_poll_signal()
		if active and (hosting or _seeking):
			_mail.poll(dt)
		if _seeking and active and _dialing.is_empty() and _mail.ready_count > 0 and _clock > _next_mail and (_public or not use_stun or _clock > _seek_from + 4.0):
			_next_mail = _clock + 2.0
			_mail.send("host", _card())
	if not active:
		return
	if use_stun and not _direct and _clock > _next_stun:
		_next_stun = _clock + (20.0 if _public else 1.0)  # keeps the router's door open for the host
		_ask_stun()
	_poll_lookups()
	if hosting and status() != _last_status:
		_last_status = status()
		status_changed.emit()
	if _seeking and not _direct and _dialing.is_empty() and _ws_open and _clock > _next_offer and (_public or not use_stun or _clock > _seek_from + 4.0):
		_next_offer = _clock + 7.0
		_offers += 1
		_signal_send("OFFER", ROOM + code)
		if _offers == 1 and not _is_open:
			for old in OLD_ROOMS:
				_signal_send("OFFER", old + code)
	if _clock > _next_punch:
		_next_punch = _clock + 0.1
		for key in _dialing.keys():
			if _clock > _dialing[key].until:
				if hosting and _dialing[key].has("since") and not links.has(key):
					_keep_out(key, "A friend found your game, but something blocks the way. " + ("Allow %s in Windows Firewall, then have them try again." % GameName.TEXT if _router == 1 else "Have them host instead, or forward UDP port %d to this computer on your router." % _udp.get_local_port()))
				_dialing.erase(key)
				continue
			for a in _dialing[key].addrs:
				_send(a[0], a[1], Kind.PUNCH)
			if hosting and _clock > _dialing[key].get("since", INF) + RELAY_AFTER and not _dialing[key].get("relay", false):
				_dialing[key].relay = true
				_try_relay(_dialing[key].addrs)
	if hosting:
		_relay.poll(dt)
		if links.values().any(func(l): return l.addr.begins_with(RELAYED)) or not _dialing.is_empty():
			_relay_idle = _clock
		elif _clock > _relay_idle + 30.0:
			_relay.stop()
	_read_packets()
	if not active:
		return
	if not hosting and not _is_open and _clock > (JOIN_TIME if _direct or _ws_open or _mail.ready_count > 0 or not _dialing.is_empty() else NO_SERVER_TIME):
		if _direct:
			_fail("Nobody answered at that address. Check it with the host. Their router may also have to forward UDP port %d to their computer." % _dialing.host.addrs[0][1])
		elif _dialing.is_empty():
			_fail(_not_found() if _ws_open or _mail.ready_count > 0 else "Could not reach any matchmaking server. Check your internet connection, or join by address.")
		else:
			_fail(_no_way_in())
		return
	for key in links.keys():
		var silence: float = _clock - links[key].heard
		if hosting and silence > AWAY_AFTER and not links[key].away:
			links[key].away = true
			_note("a player went quiet")
			went_quiet.emit(key)
		if silence > (KEEP_SEAT if hosting else GIVE_UP):
			_drop(key, "Lost the connection to the host. If they are still playing, join again with the same name to get your tank back.")
			if not active:
				return
		elif not hosting and not _direct and not _seeking and silence > SEEK_AGAIN:
			_seek_again()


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
		if hosting and _relay.is_relay(ip, port):
			var got := _relay.read(d)
			if got.is_empty():
				continue
			ip = RELAYED + got[0]
			port = got[1]
			d = got[2]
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
				# A strict router gives the host a new port for every friend, so its knock can come from an address it didn't know.
				if not hosting and _dialing.has("host") and _dialing.host.get("key", "") == d.slice(4, 12).hex_encode() and not _dialing.host.addrs.has([ip, port]) and _dialing.host.addrs.size() < 12:
					_dialing.host.addrs.append([ip, port])
					_send(ip, port, Kind.PUNCH)
			Kind.PUNCH_BACK:
				if not _dialing.has(key):
					continue
				_dialing.erase(key)
				links[key] = {"addr": ip, "port": port, "heard": _clock, "away": false, "key": d.slice(4, 12)}
				_note("connected")
				if hosting:
					_trouble = ""
					joined.emit(key)
				elif _is_open:
					_found_again()
				else:
					_is_open = true
					_seeking = false
					opened.emit()
			Kind.CONTROLS:
				# A guest may find its way through before the host's own punch is answered.
				# A friend from a match that is carried on may never have stopped sending.
				if hosting and (_dialing.has(key) or _expected.has(key)) and not links.has(key):
					_dialing.erase(key)
					_expected.erase(key)
					links[key] = {"addr": ip, "port": port, "heard": _clock, "away": false}
					_trouble = ""
					joined.emit(key)
				if hosting and links.has(key):
					if links[key].away:
						_note("a player is back")
					links[key].merge({"addr": ip, "port": port, "heard": _clock, "away": false}, true)  # follows a guest whose address changes
					var c := Codec.unpack_controls(body)
					if c:
						controls.emit(key, c)
				elif hosting and _refused.has(key):  # the message that the game is full got lost
					_send(ip, port, Kind.FULL)
			Kind.SNAPSHOT, Kind.ROSTER:
				if hosting or not links.has("host") or links.host.key != d.slice(4, 12):
					continue
				links.host.merge({"addr": ip, "port": port, "heard": _clock}, true)
				if _seeking:
					_found_again()
				var s := Codec.unpack_snapshot(body) if d[3] == Kind.SNAPSHOT else Codec.unpack_roster(body)
				if s:
					(snapshot if d[3] == Kind.SNAPSHOT else roster).emit(s)
			Kind.BOLTS:
				if not hosting and links.has("host") and links.host.key == d.slice(4, 12):
					var more := Codec.unpack_bolts(body)
					if more:
						bolts.emit(more)
			Kind.LOOK:  # copies of the game from before looks skip this packet, so they can still play along
				if links.has(key) and (hosting or links.host.key == d.slice(4, 12)):
					look.emit(key, body)
			Kind.BYE, Kind.FULL:
				if links.has(key) and (hosting or links.host.key == d.slice(4, 12)):
					_drop(key, "That game is full." if d[3] == Kind.FULL else "The host left the game.")


func _send(ip: String, port: int, kind: int, body := PackedByteArray()) -> void:
	var d := PackedByteArray()
	d.resize(4)
	d.encode_u16(0, MAGIC)
	d[2] = VERSION
	d[3] = kind
	d.append_array(_my_key.hex_decode())
	d.append_array(body)
	if ip.begins_with(RELAYED):
		_relay.send(ip.trim_prefix(RELAYED), port, d)
	elif _udp.set_dest_address(ip, port) == OK:
		_udp.put_packet(d)


func send_all(kind: int, body: PackedByteArray) -> void:
	for key in links:
		if not links[key].away:
			_send(links[key].addr, links[key].port, kind, body)


## Host: this guest hasn't answered at any of its addresses.
func _try_relay(addrs: Array) -> void:
	var out: Array = addrs.map(func(a): return a[0]).filter(func(ip): return ip.count(".") == 3 and not _is_private(ip))
	if out.is_empty():
		_note("a guest can't be reached, and its public address isn't known")
		return
	if _relay.servers.is_empty():
		return
	_note("a guest can't be reached directly, asking a relay")
	if _relay.address and _relay.allowed(out[0]) and not links.values().any(func(l): return l.addr.begins_with(RELAYED)):
		_relay.stop()  # it was offered before and didn't help, so borrow a new address
	if _relay.address and _relay.allowed(out[0]):
		_offer_relay(out[0])
	else:
		_relay.allow(out[0], _udp)


## Guest: whether the game goes through a relay, which makes the ping longer.
func relayed() -> bool:
	return links.has("host") and not _relay_address.is_empty() and _relay_address[0] == [links.host.addr, links.host.port]


## Guest: seconds since the host was last heard.
func silence() -> float:
	return _clock - links.host.heard if links.has("host") else 0.0


## Host: whether this player's updates, normally 30 a second, have stopped for a moment.
func quiet(key: String) -> bool:
	return links.has(key) and _clock - links[key].heard > QUIET_AFTER


func send_to(key: String, kind: int, body := PackedByteArray()) -> void:
	if links.has(key):
		_send(links[key].addr, links[key].port, kind, body)


func turn_away(key: String) -> void:
	send_to(key, Kind.FULL)
	_refused[key] = true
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
