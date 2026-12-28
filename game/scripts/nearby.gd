class_name Nearby
extends Node
## Finds games that are open right now, while the title is showing. It asks everyone on this computer's own networks, and the
## friends in Friends at the address they had. Nobody else is asked: there is no list of games anywhere.
## The answer comes from Net._say_hello(). Both packets stay the same in every version, so games of another version are seen too.

signal changed

const EVERY := 3.0         ## Seconds between questions.
const CALM := 15.0         ## The same for friends' addresses, once the title has been open for a while.
const CALM_AFTER := 60.0
const PATIENCE := 3        ## A game that didn't answer this many questions in a row is gone.
const MOST := 8

var games := {}            ## id -> {name, players, seats, version, full, at: [[ip, port], ...], missed}. No name if it answered from the internet.
var local := true          ## Ask on this computer's own networks. Tests turn it off.
var _udp: PacketPeerUDP
var _word := PackedByteArray()   # comes back in every answer, so nobody can answer without being asked
var _friends: Array = []
var _homes: Array = []
var _clock := 0.0
var _next := 0.0
var _next_friends := 0.0


func start() -> void:
	stop()
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	if _udp.bind(0) != OK:
		_udp = null
		return
	_word = Crypto.new().generate_random_bytes(8)
	_homes = Net._home_addresses()
	_clock = 0.0
	_next = 0.0
	_next_friends = 0.0
	refresh()


func stop() -> void:
	if _udp:
		_udp.close()
	_udp = null
	if games:
		games.clear()
		changed.emit()


## The list of friends is another one now.
func refresh() -> void:
	_friends = []
	for f in Friends.all():
		for a in Net.parse(f.room):
			if not _friends.has(a):
				_friends.append(a)
	_next_friends = 0.0


## The open game at one of these addresses or with this name, or {}.
func find(who: String, room: String) -> Dictionary:
	var at := Net.parse(room)
	for g in games.values():
		if g.at.any(func(a): return at.has(a)) or (g.name and who != Friends.ANYBODY and Friends.same_name(g.name, who)):
			return g
	return {}


func _process(dt: float) -> void:
	if not _udp:
		return
	_clock += dt
	if _clock > _next:
		_next = _clock + EVERY
		_ask()
	while _udp and _udp.get_available_packet_count() > 0:
		var d := _udp.get_packet()
		_read(d, _udp.get_packet_ip(), _udp.get_packet_port())


func _ask() -> void:
	var to := []
	if local:
		var nets := ["255.255.255.255"]  # Windows sends this one out on one network only, so ask on each by itself too
		for ip: String in _homes:
			nets.append(ip.get_basename() + ".255")
		for net in nets:
			for i in Net.SPARE_PORTS:
				to.append([net, Net.PORT + i])
	var friends := _clock >= _next_friends
	if friends:
		_next_friends = _clock + (EVERY if _clock < CALM_AFTER else CALM) - 0.1
		to.append_array(_friends)
	var gone := []
	for id in games:
		if friends or games[id].name:
			games[id].missed += 1
		if games[id].missed > PATIENCE:
			gone.append(id)
	for id in gone:
		games.erase(id)
	if gone:
		changed.emit()
	var d := PackedByteArray([0, 0, Net.VERSION, Net.Kind.SEEK])
	d.encode_u16(0, Net.MAGIC)
	d.append_array(_word)
	for a in to:
		if _udp.set_dest_address(a[0], a[1]) == OK:
			_udp.put_packet(d)


func _read(d: PackedByteArray, ip: String, port: int) -> void:
	if d.size() < 23 or d.size() > 80 or d.decode_u16(0) != Net.MAGIC or d[3] != Net.Kind.HERE or d.slice(4, 12) != _word:
		return
	var id := d.slice(12, 20).hex_encode()
	var g: Dictionary = games.get(id, {"at": [], "name": ""})
	if g.at.is_empty() and games.size() >= MOST:
		return
	var was := g.duplicate(true)
	var said := d.slice(23).get_string_from_utf8()
	g.merge({"version": d[2], "missed": 0}, true)
	if said or not g.name:  # one that also answered from the internet has said less there
		g.merge({"name": Sim.clean_name(said) if said else "", "players": d[20], "seats": d[21], "full": d[22] == 1}, true)
	if not g.at.has([ip, port]) and g.at.size() < 4:
		g.at.append([ip, port])
	games[id] = g
	was.missed = 0
	if was != g:
		changed.emit()
