class_name Mailbox
extends RefCounted
## Passes small notes between players through free public message servers (MQTT over a secure web socket).
## It talks to every server in the list at once, so matchmaking survives any one of them being down.
##
## Those servers are open to everyone, so notes are encrypted with a key made from the room code, and the
## room's name on the server is scrambled the same way. A four-letter code can still be guessed by brute force,
## so never put anything in a note that must stay secret.

signal note(topic: String, data: Dictionary)

const MAX_NOTE := 2000

var ready_count := 0          ## How many servers are connected now.

var _lines: Array[Dictionary] = []   # {url, ws, up, sent_hello, buffer, next_try, next_ping}
var _topics: Array[String] = []
var _key := PackedByteArray()
var _iv_seen := {}
var _clock := 0.0


## `secret` is the room code. Everyone with the same code can read each other's notes.
func open(urls: Array, secret: String, topics: Array[String]) -> void:
	close()
	_key = ("hex tanks " + secret).to_utf8_buffer()
	for i in 20000:
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(_key)
		_key = h.finish()
	_topics = topics
	for url in urls:
		_lines.append({"url": url, "ws": null, "up": false, "hello": false, "buffer": PackedByteArray(), "next_try": 0.0, "next_ping": 0.0})


func close() -> void:
	for l in _lines:
		if l.ws:
			l.ws.close()
	_lines.clear()
	_iv_seen.clear()
	ready_count = 0


func poll(dt: float) -> void:
	_clock += dt
	ready_count = 0
	for l in _lines:
		_poll_line(l)
		ready_count += int(l.up)


func send(topic: String, data: Dictionary) -> void:
	var note_bytes := _seal(JSON.stringify(data).to_utf8_buffer())
	for l in _lines:
		if l.up:
			_packet(l, 0x30, _text(_scramble(topic)) + note_bytes)


func _scramble(topic: String) -> String:
	return "hextanks/" + (topic.to_utf8_buffer() + _key).hex_encode().sha256_text().left(32)


func _poll_line(l: Dictionary) -> void:
	if not l.ws:
		if _clock < l.next_try:
			return
		l.next_try = _clock + 5.0
		l.ws = WebSocketPeer.new()
		l.ws.supported_protocols = PackedStringArray(["mqtt"])
		l.up = false
		l.hello = false
		l.buffer = PackedByteArray()
		if l.ws.connect_to_url(l.url) != OK:
			l.ws = null
		return
	l.ws.poll()
	var state: int = l.ws.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED:
		l.ws = null
		l.up = false
		return
	if state != WebSocketPeer.STATE_OPEN:
		return
	if not l.hello:
		l.hello = true
		var id := "ht" + Crypto.new().generate_random_bytes(8).hex_encode()
		_packet(l, 0x10, _text("MQTT") + PackedByteArray([4, 2, 0, 60]) + _text(id))
	if l.up and _clock > l.next_ping:
		l.next_ping = _clock + 25.0
		_packet(l, 0xC0, PackedByteArray())
	while l.ws.get_available_packet_count() > 0:
		l.buffer.append_array(l.ws.get_packet())
	if l.buffer.size() > 65536:
		l.ws.close()
		return
	_read(l)


## Takes whole MQTT packets out of the buffer. One web socket message may hold several, or part of one.
func _read(l: Dictionary) -> void:
	while l.buffer.size() >= 2:
		var size := 0
		var at := 1
		var whole := false
		while at < mini(5, l.buffer.size()):
			size |= (l.buffer[at] & 127) << (7 * (at - 1))
			at += 1
			if l.buffer[at - 1] < 128:
				whole = true
				break
		if not whole or l.buffer.size() < at + size:
			return
		var type: int = l.buffer[0] >> 4
		var body: PackedByteArray = l.buffer.slice(at, at + size)
		l.buffer = l.buffer.slice(at + size)
		if type == 2 and body.size() == 2:
			if body[1] != 0:
				l.ws.close()
				return
			l.up = true
			l.next_ping = _clock + 25.0
			for i in _topics.size():
				_packet(l, 0x82, PackedByteArray([0, i + 1]) + _text(_scramble(_topics[i])) + PackedByteArray([0]))
		elif type == 3 and body.size() > 2:
			var n := body[0] << 8 | body[1]
			if body.size() < 2 + n or body.size() - 2 - n > MAX_NOTE:
				continue
			var name := body.slice(2, 2 + n).get_string_from_ascii()
			for t in _topics:
				if _scramble(t) == name:
					var data := _unseal(body.slice(2 + n))
					if data:
						note.emit(t, data)


func _packet(l: Dictionary, head: int, body: PackedByteArray) -> void:
	var out := PackedByteArray([head])
	var n := body.size()
	while true:
		var b := n & 127
		n >>= 7
		out.append(b | (128 if n else 0))
		if n == 0:
			break
	l.ws.send(out + body, WebSocketPeer.WRITE_MODE_BINARY)


static func _text(s: String) -> PackedByteArray:
	var b := s.to_utf8_buffer()
	return PackedByteArray([b.size() >> 8, b.size() & 255]) + b


func _seal(plain: PackedByteArray) -> PackedByteArray:
	var c := Crypto.new()
	var iv := c.generate_random_bytes(16)
	var pad := 16 - plain.size() % 16
	for i in pad:
		plain.append(pad)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _key, iv)
	var body := iv + aes.update(plain)
	aes.finish()
	return c.hmac_digest(HashingContext.HASH_SHA256, _key, body) + body


## Returns {} for anything not made with our key, and for notes already read from another server.
func _unseal(d: PackedByteArray) -> Dictionary:
	if d.size() < 64 or d.size() % 16 != 0:
		return {}
	var body := d.slice(32)
	if not Crypto.new().constant_time_compare(d.slice(0, 32), Crypto.new().hmac_digest(HashingContext.HASH_SHA256, _key, body)):
		return {}
	var iv := body.slice(0, 16)
	if _iv_seen.has(iv.hex_encode()):
		return {}
	if _iv_seen.size() > 500:
		_iv_seen.clear()
	_iv_seen[iv.hex_encode()] = true
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _key, iv)
	var plain := aes.update(body.slice(16))
	aes.finish()
	var pad: int = plain[-1]
	if pad < 1 or pad > 16:
		return {}
	var json := JSON.new()
	if json.parse(plain.slice(0, plain.size() - pad).get_string_from_utf8()) != OK or not json.data is Dictionary:
		return {}
	return json.data
