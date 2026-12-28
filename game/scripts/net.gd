class_name Net
extends Node
## Connects players straight to each other, computer to computer. It contacts nobody else: no servers, no lookup services.
##   1. The host asks its own router (UPnP) to open a port and to say which address this home has on the internet.
##   2. The host sends friends that address, and they type or paste it.
##   3. A friend's game knocks there with small UDP packets until the host answers.
## So the host's router has to let friends in. If it doesn't open the port by itself, the host can forward it by hand, someone
## else can host, or everyone can be on the same network or VPN.
##
## The messages are built so that losing one never matters: each carries the full current state.

signal opened                 ## Host: the game is open. Guest: connected to the host.
signal failed(message: String)
signal lost(message: String)
signal stuck(text: String)     ## Host: a friend tried to join and can't.
signal waiting                 ## Guest: the host doesn't answer yet, but the game keeps knocking, see join().
signal status_changed         ## Host: something in status() is different.
signal joined(id: String)
signal went_quiet(id: String)  ## Host: this player's connection dropped. They may still come back.
signal left(id: String)
signal controls(id: String, data: Dictionary)
signal snapshot(data: Dictionary)
signal roster(data: Dictionary)
signal bolts(data: Dictionary)   ## those that didn't fit in a snapshot
signal look(id: String, data: PackedByteArray)   ## see scripts/looks.gd

## SEEK and HERE find open games, see nearby.gd. Every version understands them, so never change their numbers.
enum Kind { PUNCH, PUNCH_BACK, CONTROLS, SNAPSHOT, ROSTER, BYE, FULL, LOOK, BOLTS, REMOVED, CHAT, HEIR, WATCH, SEEK = 200, HERE = 201 }  ## CHAT to WATCH are kept for quick chat, saving the match when the host drops, and watching.
## Whether the host's router lets friends in. SHUT: it didn't answer or refused. SHARED: it has no internet address of its own,
## because it sits behind another router or the provider shares one address between homes. OFFLINE: it has no internet.
enum Door { ASKING, SHUT, OPEN, SHARED, OFFLINE }

const MAGIC := 0x5848      # "HX"
const VERSION := 12        ## Raise this when old and new copies of the game can't play together.
const BUILD := 0           ## Counts builds within a VERSION. The title screen shows both, as "Version 7.0".
const PORT := 24642        ## The host listens here if it can, so it can be forwarded by hand.
const JOIN_TIME := 15.0
const QUIET_AFTER := 0.8   ## Seconds of silence after which someone joining with the same name is the same person, back after a crash.
const AWAY_AFTER := 2.5    ## Seconds of silence before a bot drives a player's tank for them.
const KEEP_SEAT := 120.0   ## How long the host waits for them to come back.
const GIVE_UP := 90.0      ## How long a guest in a lobby keeps trying to reach a host that went silent.
const HOLD_ON := 1800.0    ## The same during a match, which the host may have to open again first.
const GOODBYES := 6        ## How often a player who leaves says so,
const GOODBYE_EVERY := 80  ## and how many ms apart. Together longer than most gaps in a bad connection.
const CLOSED := "The host closed the game."
const SILENT := "Lost the connection to the host. If they are still playing, join again with the same name to get your tank back."
const LEASE := 7200        ## Seconds after which the router closes the port by itself, should the game crash.
const ASK_AGAIN := {Door.OPEN: 3000.0, Door.SHUT: 120.0, Door.SHARED: 120.0, Door.OFFLINE: 20.0}  ## Seconds until the router is asked again.
const SPARE_PORTS := 4     ## How many ports to try, for two hosts in one home.
const NOT_HOMES := ["vethernet", "virtualbox", "vmware", "docker"]  ## Networks that only exist inside this computer.

var hosting := false
var active := false
var in_match := false      ## Guest: closing the whole game now keeps the seat, so the player can come back to it.
var links := {}            ## Host: key -> {addr, port, heard}. Guest: only the host, under "host".
var use_router := true
var about := Callable()    ## Host: gives {name, players, seats, full} for friends who are looking for a game.
var by_hand := ""          ## This home's internet address, typed by a host whose router doesn't say it.
var plugged := true        ## Tests pull the cable by setting this to false.

var _udp := PacketPeerUDP.new()
var _my_key := ""          # secret per player, proves who a packet is from
var _dialing := {}         # key -> {addrs, until}
var _refused := {}         # host: keys of guests who found the game full or were removed -> the message that says so
var _clock := 0.0
var _next_punch := 0.0
var _next_ask := 0.0
var _next_knock := 0.0
var _patience := JOIN_TIME # guest: how long to keep knocking
var _slow := false         # guest: nobody has answered for a while
var _is_open := false
var _trouble := ""         # host: what kept the last friend out
var _told := {}            # host: keys of guests the player has heard about
var _thread: Thread        # talks to the router, which can take seconds
var _old_threads: Array[Thread] = []
var _session := 0          # counts games hosted and joined, so an answer for the last one is not used in this one
var _upnp: UPNP
var _upnp_port := 0        # the port the router opened, or 0
var _lease_ends := 0.0
var _outside := ""         # this home's address on the internet
var _door := Door.ASKING
var _homes: Array = []     # this computer's addresses on its own networks
var _leaving: PacketPeerUDP  # still says goodbye after a game was left
var _goodbyes := []        # to these, as [address, port]
var _goodbyes_left := 0
var _next_goodbye := 0
var _expected := []        # host: keys of friends from a match that is carried on
var _last_status := {}
var _proven := false       # host: someone came in from the internet, so the way in works whatever the router said
var _id := PackedByteArray()  # host: tells this game from others, and isn't a secret like the key
var _hellos := 0           # host: how many were said in this second
var _hello_second := 0


## Goes to the game's log file, so a failed connection can be looked into later. Never put addresses in it.
func _note(text: String) -> void:
	print("[online %.1f %s] %s" % [_clock, "host" if hosting else "guest", text])


func _ready() -> void:
	if "--router=none" in OS.get_cmdline_user_args():  # used by the tests
		use_router = false


## With `key`, `friends` and `port` from before, friends who are still looking for this game find their way back.
func host(key := "", friends := [], port := PORT) -> void:
	_begin(true, port)
	_slow = false
	if key:
		_my_key = key
	_expected = friends


## `text` holds the host's address, such as "203.0.113.25:24642". With several in it, whichever answers first is used.
## `patience` is how many seconds to keep knocking, for a host who still has to open the game.
func join(text: String, patience := JOIN_TIME) -> void:
	_begin(false)
	_patience = patience
	_slow = false
	_dialing["host"] = {"addrs": parse(text), "until": INF}
	_note("knocking at %d addresses, version %d.%d" % [_dialing.host.addrs.size(), VERSION, BUILD])


## Every address in a text, as [ip, port]. The text may be a whole message from a friend, and the port may be left out.
static func parse(text: String) -> Array:
	var out := []
	for m in RegEx.create_from_string("(?<![\\d.])(\\d{1,3}(?:\\.\\d{1,3}){3})(?!\\.?\\d)(?::(\\d+))?").search_all(text):
		var port := int(m.get_string(2)) if m.get_string(2) else PORT
		var at := [m.get_string(1), port]
		if at[0].is_valid_ip_address() and port > 0 and port < 65536 and not out.has(at) and out.size() < 8:
			out.append(at)
	return out


## What the host's lobby shows about how friends can get in. `address` is the one to show, "" if there is none.
## `invite` also has this computer's addresses at home, for friends on the same network or VPN.
func status() -> Dictionary:
	var port := _udp.get_local_port()
	var ways := _homes.map(func(ip): return "%s:%d" % [ip, port])
	port = _upnp_port if _upnp_port else port
	var outside := _outside if _outside else by_hand
	if outside:
		ways.push_front("%s:%d" % [outside, port])
	return {"address": ways[0] if ways else "", "invite": " ".join(ways), "outside": outside != "", "port": port, "door": _door, "trouble": _trouble,
		"proven": _proven, "home": _homes[0] if _homes else "", "said": _outside != ""}


## Host: asks the router once more at once, after the player changed something on it.
func ask_again() -> void:
	if active and hosting and not _thread and _door != Door.OPEN:
		_door = Door.ASKING
		_next_ask = 0.0


func close(goodbye := true) -> void:
	if active and _is_open and goodbye:
		_stop_goodbyes()
		_leaving = _udp
		_goodbyes = links.values().map(func(l): return [l.addr, l.port])
		_goodbyes_left = GOODBYES
		_say_goodbye()
		_udp = PacketPeerUDP.new()
	active = false
	_session += 1
	_udp.close()
	links.clear()
	if _thread:
		_old_threads.append(_thread)  # still talking to the router for a few seconds: nobody should have to wait for that
		_thread = null
	if _upnp_port:
		_shut_port(_upnp, _upnp_port)
	_upnp_port = 0


## Nobody answers a goodbye, and a bad line can lose everything for a moment. So it is said again for a while after leaving.
func _say_goodbye() -> void:
	var now := _udp
	_udp = _leaving
	for at in _goodbyes:
		_send(at[0], at[1], Kind.BYE)
	_udp = now
	_goodbyes_left -= 1
	_next_goodbye = Time.get_ticks_msec() + GOODBYE_EVERY
	if _goodbyes_left <= 0 or _goodbyes.is_empty():
		_stop_goodbyes()


func _stop_goodbyes() -> void:
	if _leaving:
		_leaving.close()
	_leaving = null
	_goodbyes_left = 0


func _shut_port(u: UPNP, port: int) -> void:
	var t := Thread.new()
	t.start(func(): u.delete_port_mapping(port, "UDP"))
	_old_threads.append(t)


func _exit_tree() -> void:
	close(hosting or not in_match)
	while _goodbyes_left > 0:
		OS.delay_msec(GOODBYE_EVERY)
		_say_goodbye()
	for t in _old_threads:
		t.wait_to_finish()
	_old_threads.clear()


func _begin(as_host: bool, port := PORT) -> void:
	close()
	_stop_goodbyes()  # the next game needs the port
	hosting = as_host
	active = true
	in_match = false
	_expected = []
	_is_open = false
	_trouble = ""
	_told.clear()
	_outside = ""
	_proven = false
	_id = Crypto.new().generate_random_bytes(8)
	_door = Door.ASKING
	_last_status = {}
	_dialing.clear()
	_refused.clear()
	_clock = 0.0
	_next_punch = 0.0
	_next_knock = 0.0
	_next_ask = 0.0
	_my_key = Crypto.new().generate_random_bytes(8).hex_encode()
	_udp = PacketPeerUDP.new()
	# A second copy on this computer may have the port. The spare ones are where nearby.gd looks.
	if not hosting or not ([port] + range(PORT, PORT + SPARE_PORTS)).any(func(p): return _udp.bind(p, "0.0.0.0", 1 << 20) == OK):
		_udp.bind(0, "0.0.0.0", 1 << 20)
	_homes = _home_addresses()


## This computer's addresses on its own networks, VPNs included. Those that start like most homes' come first.
static func _home_addresses() -> Array:
	var out := []
	for net in IP.get_local_interfaces():
		if NOT_HOMES.any(func(n): return n in net.friendly.to_lower()):
			continue
		for ip in net.addresses:
			if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254.") and not out.has(ip):
				out.append(ip)
	var rank := func(ip): return 0 if ip.begins_with("192.168.") else 1 if ip.begins_with("10.") else 2
	out.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	return out.slice(0, 3)


# --- the host's router ---

func _ask_router() -> void:
	if not use_router:
		_door = Door.SHUT
		return
	_homes = _home_addresses()
	_thread = Thread.new()
	UPNPDevice.new()  # Godot warns when the first one of a kind is made outside the main thread
	_thread.start(_knock_at_router.bind(UPNP.new(), _udp.get_local_port(), _upnp_port, _session))


## Many home routers open a port when a game asks for it. `had` is the port it opened before, to keep that one open longer.
func _knock_at_router(u: UPNP, port: int, had: int, session: int) -> void:
	var door := Door.SHUT
	var opened_port := 0
	var outside := ""
	if u.discover(1000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS:
		if u.get_gateway() and u.get_gateway().is_valid_gateway():
			outside = u.query_external_address()
			for p in [had] if had else range(port, mini(port + SPARE_PORTS, 65536)):
				# Some routers refuse a lease that ends, and only take one that stays until it is removed.
				if u.add_port_mapping(p, port, GameName.TEXT, "UDP", LEASE) == UPNP.UPNP_RESULT_SUCCESS or u.add_port_mapping(p, port, GameName.TEXT, "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS:
					opened_port = p
					door = Door.OPEN
					break
		else:
			for i in u.get_device_count():
				match u.get_device(i).igd_status:
					UPNPDevice.IGD_STATUS_DISCONNECTED: door = Door.SHARED  # so Godot calls a router with a private address outside
					UPNPDevice.IGD_STATUS_UNKNOWN_DEVICE: door = Door.OFFLINE
	if session != _session:  # the game was left meanwhile
		if opened_port:
			u.delete_port_mapping(opened_port, "UDP")
		return
	_router_answered.call_deferred(u, door, opened_port, outside, session)


func _router_answered(u: UPNP, door: Door, port: int, outside: String, session: int) -> void:
	if session != _session:
		if port and not (active and hosting):  # a new game uses the same port
			_shut_port(u, port)
		return
	_thread.wait_to_finish()
	_thread = null
	if door != _door:
		_note("the router: " + Door.keys()[door].to_lower())
	if door != Door.OPEN and _door == Door.OPEN and _clock < _lease_ends:
		_next_ask = _clock + 60.0  # it may be restarting, or it just didn't answer this once
		return
	_next_ask = _clock + ASK_AGAIN[door]
	_lease_ends = _clock + LEASE
	_door = door
	_outside = outside if outside.is_valid_ip_address() else ""
	_upnp_port = port
	_upnp = u if port else null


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


## Guest: nobody answered. Says what is most likely in the way.
func _nobody() -> String:
	return nobody(_dialing.host.addrs, _homes)


## `homes` are this computer's own addresses.
static func nobody(addrs: Array, homes: Array) -> String:
	if homes.is_empty():
		return "This computer isn't connected to a network. Check your internet connection, then try again."
	if addrs.all(func(a): return is_private(a[0])):
		if not addrs.any(func(a): return homes.any(func(h): return near(a[0], h))):
			return "That address only works inside the host's own home or VPN, and this computer is somewhere else. Ask the host to copy their address again once their lobby says that friends can join."
		return "Nobody answered on your network. Is the host's game still open? The host should also allow %s in Windows Firewall." % GameName.TEXT
	var friend := Hosts.whose(Hosts.write(addrs))
	if friend:
		return "Nobody answered. Either %s isn't hosting right now, or their address has changed since you last played. Then ask them to copy it for you again." % friend
	return "Nobody answered at that address. Is the host's game still open, and does their lobby say that friends can join? If it does, the host should allow %s in Windows Firewall." % GameName.TEXT


## Whether two private addresses look like the same network. VPNs hand out theirs from a wide range.
static func near(a: String, b: String) -> bool:
	var wide := a.get_slice(".", 0) in ["10", "25", "26", "100"]
	return a.get_slice(".", 0) == b.get_slice(".", 0) and (wide or a.get_slice(".", 1) == b.get_slice(".", 1) and a.get_slice(".", 2) == b.get_slice(".", 2)) or a.begins_with("127.")


## Whether an address only means something inside one network. 100.64 to 100.127 is what providers and some VPNs use,
## and 25 and 26 are what Hamachi and Radmin VPN use.
static func is_private(ip: String) -> bool:
	var p := ip.split(".")
	return p[0] in ["10", "25", "26", "127"] or (p[0] == "192" and p[1] == "168") or (p[0] == "169" and p[1] == "254") \
		or (p[0] == "172" and int(p[1]) >= 16 and int(p[1]) <= 31) or (p[0] == "100" and int(p[1]) >= 64 and int(p[1]) <= 127)


# --- every frame ---

func _process(dt: float) -> void:
	for t in _old_threads.filter(func(t): return not t.is_alive()):
		t.wait_to_finish()
		_old_threads.erase(t)
	if _goodbyes_left > 0 and Time.get_ticks_msec() >= _next_goodbye:
		_say_goodbye()
	if not active:
		return
	_clock += minf(dt, 0.25)  # a computer that froze for a while shouldn't think everyone else went quiet
	if hosting:
		if not _is_open:
			_is_open = true
			opened.emit()
		if _clock > _next_ask and not _thread and _old_threads.is_empty():  # the last game's port has to be closed first
			_next_ask = INF
			_ask_router()
		if status() != _last_status:
			_last_status = status()
			status_changed.emit()
	if _clock > _next_punch:
		_next_punch = _clock + (0.5 if _slow else 0.1)
		for key in _dialing.keys():
			if _clock > _dialing[key].until:
				_dialing.erase(key)
				continue
			for a in _dialing[key].addrs:
				_send(a[0], a[1], Kind.PUNCH)
	_read_packets()
	if not active:
		return
	if not hosting and not _is_open and not _slow and _clock > JOIN_TIME and _patience > JOIN_TIME:
		_slow = true
		waiting.emit()
	if not hosting and not _is_open and _clock > _patience:
		_fail(_nobody())
		return
	if not hosting and _is_open and silence() > AWAY_AFTER and _clock > _next_knock:
		_next_knock = _clock + 0.5
		send_to("host", Kind.PUNCH, links.host.key)  # a host that crashed may not know this guest, if it came back under a new key
	for key in links.keys():
		var silence: float = _clock - links[key].heard
		if hosting and silence > AWAY_AFTER and not links[key].away:
			links[key].away = true
			_note("a player went quiet")
			_next_ask = minf(_next_ask, _clock + 5.0)  # a router that restarted has forgotten the port
			went_quiet.emit(key)
		if silence > (KEEP_SEAT if hosting else give_up()):
			if hosting:
				_expected.append(key)  # their game may still be trying, and can come back even now
			_drop(key, SILENT)
			if not active:
				return


func _read_packets() -> void:
	while not plugged and _udp.get_available_packet_count() > 0:
		_udp.get_packet()
	for i in 400:
		if not active or _udp.get_available_packet_count() == 0:
			return
		var d := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		var port := _udp.get_packet_port()
		if d.size() < 12 or d.decode_u16(0) != MAGIC:
			continue
		if d[3] == Kind.SEEK:
			if hosting:
				_say_hello(ip, port, d.slice(4, 12))
			continue
		if d[2] != VERSION:
			if hosting and d[3] == Kind.PUNCH:
				_send(ip, port, Kind.PUNCH_BACK)  # tells them our version
				_keep_out(d.slice(4, 12).hex_encode(), "A friend tried to join with %s version of the game (%d). Yours is %d.%d. Everyone needs the same one." % ["an older" if d[2] < VERSION else "a newer", d[2], VERSION, BUILD])
			elif not hosting and not _is_open and _dialing.has("host"):
				_fail(_mismatch(d[2]))
			continue
		var key := d.slice(4, 12).hex_encode() if hosting else "host"
		var body := d.slice(12)
		match d[3]:
			Kind.PUNCH:
				if hosting and body and body != _my_key.hex_decode():
					_send(ip, port, Kind.PUNCH_BACK)  # they are waiting for a game that is over
					continue
				if hosting and not _dialing.has(key) and not links.has(key) and _dialing.size() < 12:  # someone is joining
					_dialing[key] = {"addrs": [[ip, port]], "until": _clock + 15.0}
				if _dialing.has(key) or links.has(key):
					_send(ip, port, Kind.PUNCH_BACK)
			Kind.PUNCH_BACK:
				if not hosting and links.has("host") and links.host.key != d.slice(4, 12) and silence() > AWAY_AFTER:
					_drop(key, CLOSED)  # the host has opened another game
					return
				if not _dialing.has(key):
					continue
				_dialing.erase(key)
				links[key] = {"addr": ip, "port": port, "heard": _clock, "away": false, "key": d.slice(4, 12)}
				_note("connected")
				if hosting:
					_let_in(ip)
					joined.emit(key)
				else:
					_is_open = true
					opened.emit()
			Kind.CONTROLS:
				# A guest may find its way through before the host's own punch is answered.
				# A friend from a match that is carried on may never have stopped sending.
				if hosting and (_dialing.has(key) or _expected.has(key)) and not links.has(key):
					_dialing.erase(key)
					_expected.erase(key)
					links[key] = {"addr": ip, "port": port, "heard": _clock, "away": false}
					_let_in(ip)
					joined.emit(key)
				if hosting and links.has(key):
					if links[key].away:
						_note("a player is back")
					links[key].merge({"addr": ip, "port": port, "heard": _clock, "away": false}, true)  # follows a guest whose address changes
					var c := Codec.unpack_controls(body)
					if c:
						controls.emit(key, c)
				elif hosting and _refused.has(key):  # the message that says why got lost
					_send(ip, port, _refused[key])
			Kind.SNAPSHOT, Kind.ROSTER:
				if hosting or not links.has("host") or links.host.key != d.slice(4, 12):
					continue
				links.host.merge({"addr": ip, "port": port, "heard": _clock}, true)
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
			Kind.BYE, Kind.FULL, Kind.REMOVED:
				if links.has(key) and (hosting or links.host.key == d.slice(4, 12)):
					_drop(key, {Kind.FULL: "That game is full.", Kind.REMOVED: "The host removed you from the game."}.get(d[3], CLOSED))


func _let_in(ip: String) -> void:
	_trouble = ""
	_proven = _proven or not is_private(ip)


## Host: someone is looking for a game, see nearby.gd. `word` is theirs and goes back with the answer. On the same network they
## hear whose game it is. From the internet, where anyone can ask, only that it is open.
func _say_hello(ip: String, port: int, word: PackedByteArray) -> void:
	var now := int(_clock)
	_hellos = _hellos + 1 if now == _hello_second else 1
	_hello_second = now
	if _hellos > 40 or not about.is_valid():
		return
	var a: Dictionary = about.call()
	if a.is_empty():
		return
	var home := is_private(ip)
	var d := PackedByteArray([0, 0, VERSION, Kind.HERE])
	d.encode_u16(0, MAGIC)
	d.append_array(word)
	d.append_array(_id)
	d.append_array([a.players if home else 0, a.seats if home else 0, int(a.full)])
	if home:
		d.append_array(a.name.to_utf8_buffer())
	if _udp.set_dest_address(ip, port) == OK:
		_udp.put_packet(d)


## Guest: the address the host answered from.
func host_address() -> String:
	return "%s:%d" % [links.host.addr, links.host.port] if links.has("host") else ""


func _send(ip: String, port: int, kind: int, body := PackedByteArray()) -> void:
	if not plugged:
		return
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
		if not links[key].away:
			_send(links[key].addr, links[key].port, kind, body)


## Guest: how many seconds of silence it takes to stop waiting for the host.
func give_up() -> float:
	return HOLD_ON if in_match else GIVE_UP


## Guest: seconds since the host was last heard.
func silence() -> float:
	return _clock - links.host.heard if links.has("host") else 0.0


## Host: whether this player's updates, normally 30 a second, have stopped for a moment.
func quiet(key: String) -> bool:
	return links.has(key) and _clock - links[key].heard > QUIET_AFTER


func send_to(key: String, kind: int, body := PackedByteArray()) -> void:
	if links.has(key):
		_send(links[key].addr, links[key].port, kind, body)


## Host: ends this guest's connection. They can join again, which gives them a new key.
func turn_away(key: String, why := Kind.FULL) -> void:
	send_to(key, why)
	_refused[key] = why
	_expected.erase(key)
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
