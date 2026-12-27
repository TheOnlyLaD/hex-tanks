class_name Relay
extends RefCounted
## A way round for two homes that can't reach each other: a public relay server passes the packets on (TURN, RFC 5766).
## Only the host needs this. It borrows an address on the relay, and to a friend that is just one more address to try.
## It shares the game's socket: Net hands packets from the relay to read(), and calls poll() every frame.

signal ready(guest: String)  ## `address` is there, and this guest can reach it
signal note(text: String)

## Name, port, and either the secret its owner publishes for everybody to make logins from, or a user name and a password.
const SERVERS := [["staticauth.openrelay.metered.ca", 80, "openrelayprojectsecret"], ["staticauth.openrelay.metered.ca", 443, "openrelayprojectsecret"]]
const COOKIE := 0x2112A442
const TRY_EVERY := 0.5     ## Seconds before asking again, since any packet can get lost.
const TRIES := 5           ## Then on to the next server.
const RENEW := 200.0       ## Seconds. A borrowed address lasts ten minutes and a guest's permission five, so once may fail.

const ALLOCATE := 0x003
const REFRESH := 0x004
const PERMIT := 0x008
const SEND := 0x016
const DATA := 0x017
const DONE := 0x100        ## added to the kind of request that worked
const REFUSED := 0x110     ## and to one that didn't

const USERNAME := 0x06
const INTEGRITY := 0x08
const ERROR := 0x09
const LIFETIME := 0x0D
const PEER := 0x12
const PAYLOAD := 0x13
const REALM := 0x14
const NONCE := 0x15
const RELAYED := 0x16
const TRANSPORT := 0x19

var servers: Array = SERVERS
var address := []          ## [ip, port] borrowed on the relay, or empty
var failed := false        ## no server would help

var _udp: PacketPeerUDP
var _on := false
var _server := 0
var _dns := -1
var _ip := ""
var _port := 0
var _clock := 0.0
var _next := 0.0
var _tries := 0
var _renew := INF
var _user := ""
var _realm := ""
var _nonce := PackedByteArray()
var _key := PackedByteArray()
var _guests := {}          # ip -> the relay lets it through
var _asked := {}           # id of a request -> the guest's ip, or ""


## Lets a guest in, and first borrows an address if there is none yet.
func allow(ip: String, udp: PacketPeerUDP) -> void:
	_udp = udp
	if not _guests.has(ip):
		_guests[ip] = false
		_tries = 0
		_next = 0.0
	if not _on:
		_on = true
		failed = false
		_server = -1
		_next_server()


func allowed(ip: String) -> bool:
	return _guests.get(ip, false)


## Gives the address back.
func stop() -> void:
	if address:
		_ask(REFRESH, "", _number(LIFETIME, 0))
	_on = false
	address = []
	_guests.clear()
	_asked.clear()
	_renew = INF


func poll(dt: float) -> void:
	if not _on:
		return
	_clock += dt
	if _dns >= 0:
		match IP.get_resolve_item_status(_dns):
			IP.RESOLVER_STATUS_WAITING:
				return
			IP.RESOLVER_STATUS_DONE:
				_ip = IP.get_resolve_item_address(_dns)
		IP.erase_resolve_item(_dns)
		_dns = -1
		if _ip == "":
			_next_server()
			return
	if _clock > _renew:
		_renew = _clock + RENEW
		_ask(REFRESH, "", _number(LIFETIME, 600))
		for ip in _guests:
			_ask(PERMIT, ip, _place(PEER, ip, 0))
	if _clock < _next or (address and not _guests.values().has(false)):
		return
	_next = _clock + TRY_EVERY
	_tries += 1
	if not address:
		if _tries > TRIES:
			_next_server()
		else:
			_ask(ALLOCATE, "", _attribute(TRANSPORT, PackedByteArray([17, 0, 0, 0])))  # 17 is UDP
	elif _tries <= TRIES:
		for ip in _guests:
			if not _guests[ip]:
				_ask(PERMIT, ip, _place(PEER, ip, 0))


func is_relay(ip: String, port: int) -> bool:
	return _on and ip == _ip and port == _port


## A packet from the relay. When it carries one from a guest, this returns [ip, port, packet], otherwise [].
func read(d: PackedByteArray) -> Array:
	if d.size() < 20 or _u32(d, 4) != COOKIE or _u16(d, 2) + 20 > d.size():
		return []
	var kind := _u16(d, 0)
	var got := _attributes(d)
	if kind == DATA:
		return _read_place(got[PEER]) + [got[PAYLOAD]] if got.has(PEER) and got.has(PAYLOAD) and got[PEER].size() == 8 else []
	var id := d.slice(8, 20)
	if not _asked.has(id):
		return []
	var guest: String = _asked[id]
	_asked.erase(id)
	match kind:
		ALLOCATE + DONE:
			if got.has(RELAYED) and got[RELAYED].size() == 8 and not address:
				address = _read_place(got[RELAYED])
				_renew = _clock + RENEW
				_tries = 0
				_next = 0.0
				note.emit("borrowed an address on a relay")
		PERMIT + DONE:
			if _guests.get(guest) == false:
				_guests[guest] = true
				ready.emit(guest)
		ALLOCATE + REFUSED, PERMIT + REFUSED, REFRESH + REFUSED:
			var error := 0
			if got.has(ERROR) and got[ERROR].size() >= 4:
				error = got[ERROR][2] * 100 + got[ERROR][3]
			if got.has(NONCE) and (error == 438 or (error == 401 and _key.is_empty())):  # it wants a login, or the old one ran out
				_nonce = got[NONCE]
				_log_in(got[REALM].get_string_from_utf8() if got.has(REALM) else _realm)
				_next = 0.0
				if kind == REFRESH + REFUSED:
					_renew = 0.0
			elif kind == ALLOCATE + REFUSED:
				note.emit("a relay refused (%d)" % error)
				_next_server()
			elif kind == REFRESH + REFUSED:
				note.emit("the relay let go (%d)" % error)
				stop()  # friends who came through it look for us again, and that starts it anew
	return []


func send(ip: String, port: int, body: PackedByteArray) -> void:
	if address:
		_put(_message(SEND, _place(PEER, ip, port) + _attribute(PAYLOAD, body), Crypto.new().generate_random_bytes(12)))


func _next_server() -> void:
	_server += 1
	_ip = ""
	_key.clear()
	_nonce.clear()
	_asked.clear()
	_tries = 0
	_next = 0.0
	if _server >= servers.size():
		_on = false
		failed = true
		_guests.clear()
		note.emit("no relay answered")
		return
	_port = servers[_server][1]
	if servers[_server][0].is_valid_ip_address():
		_ip = servers[_server][0]
	else:
		_dns = IP.resolve_hostname_queue_item(servers[_server][0], IP.TYPE_IPV4)


func _log_in(realm: String) -> void:
	var s: Array = servers[_server]
	var password := ""
	if s.size() > 3:
		_user = s[2]
		password = s[3]
	elif _user == "" or _realm != realm or _key.is_empty():
		_user = str(int(Time.get_unix_time_from_system()) + 86400)
	if s.size() == 3:
		password = Marshalls.raw_to_base64(_sign(s[2].to_utf8_buffer(), _user.to_utf8_buffer()))
	_realm = realm
	_key = ("%s:%s:%s" % [_user, realm, password]).md5_buffer()


static func _sign(key: PackedByteArray, message: PackedByteArray) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA1, key, message)


# --- the messages ---

func _ask(kind: int, guest: String, body: PackedByteArray) -> void:
	var id := Crypto.new().generate_random_bytes(12)
	if _asked.size() > 60:
		_asked.clear()
	_asked[id] = guest
	if _key:
		body += _attribute(USERNAME, _user.to_utf8_buffer()) + _attribute(REALM, _realm.to_utf8_buffer()) + _attribute(NONCE, _nonce)
		var signed := _message(kind, body, id)
		signed[2] = (body.size() + 24) >> 8  # the length already counts the signature
		signed[3] = (body.size() + 24) & 255
		body += _attribute(INTEGRITY, _sign(_key, signed))
	_put(_message(kind, body, id))


func _put(d: PackedByteArray) -> void:
	if _ip != "" and _udp and _udp.set_dest_address(_ip, _port) == OK:
		_udp.put_packet(d)


static func _message(kind: int, body: PackedByteArray, id: PackedByteArray) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u16(kind); b.put_u16(body.size()); b.put_u32(COOKIE); b.put_data(id); b.put_data(body)
	return b.data_array


static func _attribute(kind: int, value: PackedByteArray) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u16(kind); b.put_u16(value.size()); b.put_data(value)
	for i in (4 - value.size() % 4) % 4:
		b.put_u8(0)
	return b.data_array


static func _number(kind: int, n: int) -> PackedByteArray:
	return _attribute(kind, PackedByteArray([n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255]))


## Addresses are sent scrambled with the cookie, so that routers don't rewrite them.
static func _place(kind: int, ip: String, port: int) -> PackedByteArray:
	var n := ip.split(".")
	port ^= COOKIE >> 16
	return _attribute(kind, PackedByteArray([0, 1, port >> 8, port & 255, int(n[0]) ^ 0x21, int(n[1]) ^ 0x12, int(n[2]) ^ 0xA4, int(n[3]) ^ 0x42]))


static func _read_place(v: PackedByteArray) -> Array:
	return ["%d.%d.%d.%d" % [v[4] ^ 0x21, v[5] ^ 0x12, v[6] ^ 0xA4, v[7] ^ 0x42], (v[2] << 8 | v[3]) ^ (COOKIE >> 16)]


static func _attributes(d: PackedByteArray) -> Dictionary:
	var out := {}
	var at := 20
	while at + 4 <= d.size():
		var size := _u16(d, at + 2)
		if at + 4 + size > d.size():
			break
		if not out.has(_u16(d, at)):
			out[_u16(d, at)] = d.slice(at + 4, at + 4 + size)
		at += 4 + size + (4 - size % 4) % 4
	return out


static func _u16(d: PackedByteArray, at: int) -> int:
	return d[at] << 8 | d[at + 1]


static func _u32(d: PackedByteArray, at: int) -> int:
	return _u16(d, at) << 16 | _u16(d, at + 2)
