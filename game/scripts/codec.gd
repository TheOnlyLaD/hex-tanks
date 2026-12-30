class_name Codec
## Turns game state into small packets and back. Everything read here may come from a stranger's computer,
## so sizes and ranges are checked, and a bad packet comes back as an empty Dictionary.

const MTU := 1180  ## Bigger packets get lost on some home networks.
const MOST_DOUBLES := 12
const MOST_SHIELDS := 14
const MOST_BALLS := 3
const ICE_ROWS := 3  ## Rows of a Rink in one snapshot, 8 bytes each.
static var _ice_turn := 0


static func pack_snapshot(s: Dictionary) -> PackedByteArray:
	return pack_parts(s)[0]


## The snapshot, and after it the bolts that didn't fit in, for unpack_bolts(). A lost part only costs some bolts their update.
static func pack_parts(s: Dictionary) -> Array[PackedByteArray]:
	var b := StreamPeerBuffer.new()
	b.put_u32(s.t)
	b.put_u8(s.ph); b.put_u8(clampi(roundi(s.tm * 5.0), 0, 255)); b.put_u16(s.round); b.put_u8(s.get("twist", -1) & 255); b.put_u8(s.map); b.put_u16(s.broken)
	b.put_u16(roundi(s.lava)); b.put_u8(s.winner & 255); b.put_u8(roundi(s.swap * 10.0)); b.put_u8(roundi(s.fuse * 10.0)); b.put_u8(roundi(s.quake * 10.0))
	b.put_u8(roundi(s.get("wind", 0.0) * 31.0) | clampi(s.get("wind_kind", 0), 0, 7) << 5)
	var hunt: Array = s.get("hunt", [])  # kind, who it follows, whether it stays put now, how many are under it, x, y, share of the time left
	b.put_u8(hunt[0] | hunt[1] << 2 | hunt[2] << 4 | hunt[3] << 5 if hunt else 0)
	if hunt:
		b.put_u16(hunt[4]); b.put_u16(hunt[5]); b.put_u8(roundi(hunt[6] * 255.0))
	b.put_u8(s.tanks.size())
	for p in s.tanks:
		b.put_u8(p.c | int(p.alive) << 3 | int(p.ward if p.alive else p.get("down", false)) << 4 | int(p.slow) << 5 | int(p.ice) << 6 | int(p.potato) << 7)
		b.put_u8(int(p.itch) | int(p.charged) << 1 | int(p.ready) << 2 | int(p.hat) << 3 | clampi(p.get("rubble", 0), 0, 3) << 4 | int(p.get("famous", false)) << 6 | int(p.get("owing", false)) << 7)
		b.put_u8(int(p.muddle) | int(p.sign) << 1 | int(p.bubble) << 2 | int(p.zoom) << 3 | int(p.seated) << 4 | int(p.hidden) << 5 | p.puff << 6)
		b.put_u8(roundi(p.worn * 255.0))
		b.put_u8(int(p.get("ghost", false)) | int(p.get("held", false)) << 1 | int(p.get("stuck", false)) << 2 | clampi(p.get("streak", 0), 0, 15) << 3 | int(p.get("parcel", false)) << 7)
		b.put_16(roundi(p.x * 20.0)); b.put_16(roundi(p.y * 20.0))
		b.put_u16(_angle(p.h)); b.put_u16(_angle(p.q))
		b.put_u16(clampi(int(p.hp), 0, 65535)); b.put_u16(int(p.max))
		b.put_u8(roundi(p.air * 200.0)); b.put_u8(roundi(p.ward_cd * 200.0)); b.put_u8(_wait(p.hop_cd))
		b.put_16(clampi(roundi(p.vx * 10.0), -32767, 32767)); b.put_16(clampi(roundi(p.vy * 10.0), -32767, 32767))
		b.put_u32(p.ack); b.put_u16(mini(65535, roundi(p.age * 1000.0))); b.put_u8(p.get("hopped", 0))
		b.put_u8(ceili(minf(15.0, p.get("hop_late", 0.0) * 35.0)) << 4 | mini(15, roundi(p.get("hop_was", 0.0) * 35.0)) if p.get("hop_late", 0.0) > 0.0 else 0)
	var doubles: Array = s.get("doubles", []).slice(0, MOST_DOUBLES)
	b.put_u8(doubles.size())
	for d in doubles:
		b.put_u8(d.c | d.mirror << 2)
		b.put_16(roundi(d.x * 20.0)); b.put_16(roundi(d.y * 20.0)); b.put_u16(_angle(d.h)); b.put_u16(_angle(d.q)); b.put_u8(roundi(d.air * 200.0))
		b.put_16(clampi(roundi(d.get("vx", 0.0) * 10.0), -32767, 32767)); b.put_16(clampi(roundi(d.get("vy", 0.0) * 10.0), -32767, 32767))
	var safes: Array = s.get("safes", [])  # only where there are gaps: the spot each climbs back out to
	b.put_u8(safes.size())
	for at in safes:
		b.put_16(at[0]); b.put_16(at[1])
	var wands: Array = s.get("wands", [])  # only with Big Recoil: when each may cast again in ms, which presses are done, how far it has revved up, the last beat a Tour Van cast on
	b.put_u8(wands.size())
	for w in wands:
		b.put_u16(w[0]); b.put_u16(w[1]); b.put_u8(w[2]); b.put_u8(w[3])
	var shields: Array = s.get("shields", []).slice(0, MOST_SHIELDS)
	b.put_u8(shields.size())
	for d in shields:
		b.put_u8(d[0]); b.put_16(d[1]); b.put_16(d[2])
	var balls: Array = s.get("balls", []).slice(0, MOST_BALLS)
	var pots: Array = s.get("pots", []).slice(0, Sim.MAX_PLAYERS)
	b.put_u8(balls.size() | pots.size() << 4)
	for d in balls:
		b.put_u16(clampi(d[0], 0, 32767) | d[2] << 15); b.put_u16(clampi(d[1], 0, 65535)); b.put_16(d[3] if d.size() > 4 else 0); b.put_16(d[4] if d.size() > 4 else 0)
	for d in pots:
		b.put_u8(d[0] | d[1] << 2 | clampi(d[2], 0, 3) << 4)
	var goal: Array = s.get("goal", [])  # only on a map with a goal of its own, see SimGoal._goal_news()
	b.put_u8(goal[6].size() if goal else 0)
	if goal:
		b.put_u16(clampi(goal[0], 0, 65535)); b.put_u16(clampi(goal[1], 0, 65535)); b.put_u8(goal[2] | goal[4] << 3 | goal[5] << 4); b.put_u8(goal[3])
		for d in goal[6]:
			b.put_u8(d[0] | d[2] << 2); b.put_u8(d[1]); b.put_u8(d[3])
	var ice: PackedByteArray = s.get("rink", PackedByteArray())
	b.put_u8(255 if ice.is_empty() else _ice_turn)
	if ice:  # a strip at a time. All of it is there after twelve
		b.put_data(ice.slice(_ice_turn * ICE_ROWS * 8, (_ice_turn + 1) * ICE_ROWS * 8))
		_ice_turn = (_ice_turn + 1) % (Rink.TALL / ICE_ROWS)
	var mice: Array = s.get("mice", []).slice(0, Sim.MAX_PLAYERS)
	var cheeses: Array = s.get("cheeses", []).slice(0, Sim.MOST_CHEESE)
	b.put_u8(mice.size() | cheeses.size() << 4)
	for d in mice:
		b.put_u8(d[0] | d[3] << 2 | d[4] << 3 | (d[5] & 15) << 4); b.put_u16(clampi(d[1], 0, 65535)); b.put_u16(clampi(d[2], 0, 65535))
	for at in cheeses:
		b.put_u16(roundi(at.x)); b.put_u16(roundi(at.y))
	for list in [[s.mines, 3], [s.meteors, 3]]:
		var n: int = mini(Sim.MAX_THINGS, list[0].size() / list[1])
		b.put_u8(n)
		for i in n:
			b.put_u16(list[0][i * 3]); b.put_u16(list[0][i * 3 + 1]); b.put_u8(list[0][i * 3 + 2])
	# In a crowd, bolts that arrive late are worse than a few missing sparks, and most events have been sent before.
	var spare: int = (MTU - 6 - b.get_size() - s.bolts.size() / 5 * 4) / 12
	var ev: Array = Sim.newest(s.events, clampi(spare, 8, 24))
	b.put_u8(ev.size())
	for e in ev:
		b.put_u32(e[0]); b.put_u8(e[1]); b.put_16(e[2]); b.put_16(e[3]); b.put_u8(e[4]); b.put_u8(e[5]); b.put_u8(e[6])
	var order := PackedInt64Array()  # by id, so that each only needs its distance to the one before
	for i in range(0, s.bolts.size(), 5):
		order.append(s.bolts[i] << 16 | i)
	order.sort()
	var parts_at := b.get_position()
	b.put_u8(0)
	var next := _put_bolts(b, s.bolts, order, 0)
	var out: Array[PackedByteArray] = [PackedByteArray()]
	while next < order.size():
		var more := StreamPeerBuffer.new()
		more.put_u32(s.t)
		next = _put_bolts(more, s.bolts, order, next)
		out.append(more.data_array)
	b.seek(parts_at)
	b.put_u8(out.size() - 1)
	out[0] = b.data_array
	return out


## Fills the rest of a packet with bolts, 4 bytes each. Returns the place in `order` where it had to stop.
static func _put_bolts(b: StreamPeerBuffer, bolts: PackedInt32Array, order: PackedInt64Array, from: int) -> int:
	if from >= order.size():
		return from
	var last := (order[from] >> 16) - 1
	b.put_u16(last + 1)
	for i in range(from, order.size()):
		if b.get_size() + 6 > MTU:
			return i
		var j := order[i] & 0xffff
		var gap := (order[i] >> 16) - last - 1
		last = order[i] >> 16
		b.put_u32(clampi(bolts[j + 1], 0, 2047) | clampi(bolts[j + 2], 0, 1023) << 11 | bolts[j + 3] << 21 | _notch(bolts[j + 4]) << 24 | mini(gap, 7) << 29)
		if gap >= 7:
			b.put_u16(gap)
	return order.size()


## A bolt's radius in 5 bits: exact up to 16, then in steps of 3 up to 64.
static func _notch(r: int) -> int:
	return clampi(r - 1 if r <= 16 else 15 + roundi((r - 16) / 3.0), 0, 31)


static func _radius(notch: int) -> int:
	return notch + 1 if notch < 16 else 16 + (notch - 15) * 3


## The rest of the packet: id, x, y, colour and radius of each bolt.
static func _get_bolts(b: StreamPeerBuffer) -> PackedInt32Array:
	var out := PackedInt32Array()
	if b.get_available_bytes() < 2:
		return out
	var id := b.get_u16() - 1
	while b.get_available_bytes() >= 4 and out.size() < Sim.MAX_BOLTS * 5:
		var v := b.get_u32()
		var gap := v >> 29
		if gap == 7 and b.get_available_bytes() >= 2:
			gap = b.get_u16()
		id += gap + 1
		out.append_array([id & 0xffff, v & 2047, v >> 11 & 1023, v >> 21 & 7, _radius(v >> 24 & 31)])
	return out


## {t, bolts}: more bolts for the snapshot of that moment.
static func unpack_bolts(data: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	return {"t": b.get_u32(), "bolts": _get_bolts(b)} if data.size() >= 6 else {}


static func unpack_snapshot(data: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	if b.get_available_bytes() < 20:
		return {}
	var s := {"t": b.get_u32(), "ph": b.get_u8(), "tm": b.get_u8() / 5.0, "round": b.get_u16(), "twist": b.get_u8(), "map": b.get_u8(), "broken": b.get_u16(),
		"lava": float(b.get_u16()), "winner": b.get_u8(), "swap": b.get_u8() / 10.0, "fuse": b.get_u8() / 10.0, "quake": b.get_u8() / 10.0, "tanks": [], "events": []}
	var wind := b.get_u8()
	s.wind = (wind & 31) / 31.0
	s.wind_kind = wind >> 5
	s.hunt = []
	var hunt := b.get_u8()
	if hunt:
		s.hunt = [hunt & 3, hunt >> 2 & 3, hunt >> 4 & 1, hunt >> 5, b.get_u16(), b.get_u16(), b.get_u8() / 255.0]
	if s.twist >= Twists.LIST.size():
		s.twist = -1
	if s.winner >= Sim.MAX_PLAYERS:
		s.winner = -1
	if s.ph > Sim.Ph.WIN or s.map >= Maps.LIST.size():
		return {}
	var n := b.get_u8()
	if n > Sim.MAX_PLAYERS or b.get_available_bytes() < n * 32:
		return {}
	for i in n:
		var f := b.get_u8()
		var g := b.get_u8()
		var e := b.get_u8()
		var worn := b.get_u8() / 255.0
		var more := b.get_u8()
		s.tanks.append({"potato": bool(f & 128), "itch": bool(g & 1), "charged": bool(g & 2), "ready": bool(g & 4), "hat": bool(g & 8), "rubble": g >> 4 & 3, "famous": bool(g & 64), "owing": bool(g & 128), "worn": worn, "ghost": bool(more & 1), "held": bool(more & 2), "stuck": bool(more & 4), "streak": more >> 3 & 15, "parcel": bool(more & 128), "down": f & 24 == 16,
			"muddle": bool(e & 1), "sign": bool(e & 2), "bubble": bool(e & 4), "zoom": bool(e & 8), "seated": bool(e & 16), "hidden": bool(e & 32), "puff": e >> 6,
			"c": f & 3, "alive": bool(f & 8), "ward": f & 24 == 24, "slow": bool(f & 32), "ice": bool(f & 64),
			"x": b.get_16() / 20.0, "y": b.get_16() / 20.0, "h": b.get_u16() / 65536.0 * TAU, "q": b.get_u16() / 65536.0 * TAU,
			"hp": float(b.get_u16()), "max": maxf(1.0, b.get_u16()), "air": b.get_u8() / 200.0, "ward_cd": b.get_u8() / 200.0, "hop_cd": _waited(b.get_u8()), "vx": b.get_16() / 10.0, "vy": b.get_16() / 10.0, "ack": b.get_u32(), "age": b.get_u16() / 1000.0, "hopped": b.get_u8()})
		var late := b.get_u8()
		s.tanks[-1].hop_late = (late >> 4) / 35.0
		s.tanks[-1].hop_was = (late & 15) / 35.0
	s.doubles = []
	n = b.get_u8() if b.get_available_bytes() > 0 else 0
	if n > MOST_DOUBLES or b.get_available_bytes() < n * 14:
		return {}
	for i in n:
		var who := b.get_u8()
		s.doubles.append({"c": who & 3, "mirror": who >> 2 & 3, "x": b.get_16() / 20.0, "y": b.get_16() / 20.0, "h": b.get_u16() / 65536.0 * TAU, "q": b.get_u16() / 65536.0 * TAU, "air": b.get_u8() / 200.0, "vx": b.get_16() / 10.0, "vy": b.get_16() / 10.0})
	s.safes = []
	n = b.get_u8() if b.get_available_bytes() > 0 else 0
	if n > Sim.MAX_PLAYERS or b.get_available_bytes() < n * 4:
		return {}
	for i in n:
		s.safes.append([b.get_16(), b.get_16()])
	s.wands = []
	n = b.get_u8() if b.get_available_bytes() > 0 else 0
	if n > Sim.MAX_PLAYERS or b.get_available_bytes() < n * 6:
		return {}
	for i in n:
		s.wands.append([b.get_u16(), b.get_u16(), b.get_u8(), b.get_u8()])
	s.shields = []
	n = b.get_u8() if b.get_available_bytes() > 0 else 0
	if n > MOST_SHIELDS or b.get_available_bytes() < n * 5:
		return {}
	for i in n:
		s.shields.append([b.get_u8() & 27, b.get_16(), b.get_16()])
	s.balls = []
	s.pots = []
	n = b.get_u8() if b.get_available_bytes() > 0 else 0
	if (n & 15) > MOST_BALLS or n >> 4 > Sim.MAX_PLAYERS or b.get_available_bytes() < (n & 15) * 8 + (n >> 4):
		return {}
	for i in n & 15:
		var x := b.get_u16()
		s.balls.append([x & 32767, b.get_u16(), x >> 15, b.get_16(), b.get_16()])
	for i in n >> 4:
		var pot := b.get_u8()
		s.pots.append([pot & 3, pot >> 2 & 3, pot >> 4 & 3])
	s.goal = []
	n = b.get_u8() if b.get_available_bytes() > 0 else 0
	if n > Sim.MAX_PLAYERS or n and (b.get_available_bytes() < 6 + n * 3 or not Maps.LIST[s.map].has("win")):
		return {}
	if n:
		var x := b.get_u16()
		var y := b.get_u16()
		var bits := b.get_u8()
		s.goal = [x, y, mini(bits & 7, Sim.MAX_PLAYERS), b.get_u8() & 15, bits >> 3 & 1, bits >> 4 & 1, []]
		for i in n:
			var who := b.get_u8()
			s.goal[6].append([who & 3, mini(b.get_u8(), 200), who >> 2 & 3, b.get_u8()])
	s.rink_row = 0
	s.rink = PackedByteArray()
	n = b.get_u8() if b.get_available_bytes() > 0 else 255
	if n != 255:
		if n >= Rink.TALL / ICE_ROWS or b.get_available_bytes() < ICE_ROWS * 8:
			return {}
		s.rink_row = n * ICE_ROWS
		s.rink = b.get_data(ICE_ROWS * 8)[1]
	s.mice = []
	s.cheeses = []
	n = b.get_u8() if b.get_available_bytes() > 0 else 0
	if b.get_available_bytes() < (n & 15) * 5 + (n >> 4) * 4:
		return {}
	for i in n & 15:
		var bits := b.get_u8()
		s.mice.append([bits & 3, b.get_u16(), b.get_u16(), bits >> 2 & 1, bits >> 3 & 1, bits >> 4 & 15])
	for i in n >> 4:
		s.cheeses.append(Vector2(b.get_u16(), b.get_u16()))
	for key in ["mines", "meteors"]:
		var list := PackedInt32Array()
		n = b.get_u8() if b.get_available_bytes() > 0 else 0
		if b.get_available_bytes() < n * 5:
			return {}
		for i in n:
			list.append_array([b.get_u16(), b.get_u16(), b.get_u8()])
		s[key] = list
	n = b.get_u8() if b.get_available_bytes() > 0 else 0
	if b.get_available_bytes() < n * 12:
		return {}
	for i in n:
		var e := [b.get_u32(), b.get_u8(), b.get_16(), b.get_16(), b.get_u8(), b.get_u8(), b.get_u8()]
		if e[1] < Sim.Ev.size():
			s.events.append(e)
	s.more = b.get_u8() if b.get_available_bytes() > 0 else 0  # how many packets with more bolts belong to this
	s.bolts = _get_bolts(b)
	s.last = s.bolts[-5] if s.bolts else -1  # bolts after this one are in those
	return s


static func _angle(a: float) -> int:
	return int(fposmod(a, TAU) / TAU * 65535.0)


## `stamp` only ever grows, so an old copy that arrives late can be told apart.
static func pack_roster(r: Dictionary, you: int, stamp := 0) -> PackedByteArray:
	var list := []
	for p in r.players:
		list.append([p.c, p.name, 2 if p.away else int(p.bot), p.wins, p.cards, p.offer, p.pick, p.half, p.loan, p.loot, p.lost, p.gift, p.get("won", 0), p.get("outs", 0)])
	var raw := JSON.stringify([you, r.target, r.rules, r.awards, list, r.mode, r.boss, stamp, Custom.pack(r.custom), r.get("boss_kind", -1), r.get("length", -1)]).to_utf8_buffer()
	return raw.compress(FileAccess.COMPRESSION_DEFLATE)


static func unpack_roster(data: PackedByteArray) -> Dictionary:
	if data.size() < 8 or data.size() > MTU or data[0] != 0x78:  # 0x78 starts every zlib stream
		return {}
	var raw := data.decompress_dynamic(16384, FileAccess.COMPRESSION_DEFLATE)
	var json := JSON.new()
	if raw.is_empty() or json.parse(raw.get_string_from_utf8()) != OK:
		return {}
	var a: Variant = json.data
	if not (a is Array and a.size() == 11 and a[2] is Array and a[3] is Array and a[4] is Array and a[4].size() <= Sim.MAX_PLAYERS):
		return {}
	if not _numbers([a[0], a[1], a[5], a[6], a[7], a[9], a[10]]):
		return {}
	var out := {"stamp": int(a[7]), "length": clampi(int(a[10]), -1, Stakes.LENGTHS.size() - 1), "you": int(a[0]), "target": clampi(int(a[1]), 1, 99), "mode": clampi(int(a[5]), 0, Modes.LIST.size() - 1), "boss": clampi(int(a[6]), -1, Sim.MAX_PLAYERS - 1), "boss_kind": clampi(int(a[9]), -1, Bosses.LIST.size() - 1), "rules": _cards(a[2]), "awards": [], "players": []}
	out.custom = Custom.unpack(a[8])
	out.counts = Custom.counts(out.custom)
	for w in a[3]:
		if w is Array and w.size() == 3 and _numbers(w):
			out.awards.append([clampi(int(w[0]), 0, Cards.AWARDS.size() - 1), int(w[1]) & 3, int(w[2])])
	for p in a[4]:
		if not (p is Array and p.size() == 14 and [4, 5, 9, 10].all(func(i): return p[i] is Array) and _numbers([p[0], p[2], p[3], p[6], p[7], p[8], p[11], p[12], p[13]])):
			return {}
		out.players.append({"c": int(p[0]) & 3, "name": Sim.clean_name(p[1]), "bot": int(p[2]) > 0, "away": int(p[2]) == 2, "wins": int(p[3]), "won": clampi(int(p[12]), 0, 999), "half": clampi(int(p[7]), 0, 9), "cards": _cards(p[4]), "loan": clampi(int(p[8]), -1, Cards.LIST.size() - 1), "loot": _cards(p[9]), "lost": _cards(p[10]), "gift": clampi(int(p[11]), -1, Sim.MAX_PLAYERS - 1), "offer": _cards(p[5]), "outs": clampi(int(p[13]), 0, _cards(p[5]).size()), "pick": clampi(int(p[6]), -1, Sim.READY - 1)})
	return out


static func _numbers(list: Array) -> bool:
	return list.all(func(n): return (n is float or n is int) and absf(n) < 1e15)


static func _cards(list: Array) -> Array:
	var out := []
	for c in list.slice(0, 64):
		if (c is float or c is int) and int(c) >= 0 and int(c) < Cards.LIST.size():
			out.append(int(c))
	return out


## How long until the next hop, as a part of the usual wait. More than all of it if somebody made it longer, as Group Hug does.
const LONGEST := 3.75

static func _wait(part: float) -> int:
	return roundi(part * 200.0) if part <= 1.0 else mini(255, 200 + ceili((part - 1.0) * 20.0))


static func _waited(byte: int) -> float:
	return byte / 200.0 if byte <= 200 else 1.0 + (byte - 200) / 20.0


static func pack_controls(c: Dictionary) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(c.k)
	b.put_8(roundi(c.move.x * 100.0)); b.put_8(roundi(c.move.y * 100.0)); b.put_u16(_angle(c.aim)); b.put_u8(int(c.fire) | int(c.get("hold", false)) << 1 | int(c.get("up", false)) << 2 | (int(c.get("lean", 0)) & 7) << 3 | (int(c.get("trade", 0)) & 3) << 6); b.put_u8(ceili(clampf(c.get("far", 0.0), 0.0, 1500.0) / 6.0))
	b.put_u16(c.shots); b.put_u16(c.wards); b.put_u16(c.hops); b.put_u16(c.taunts); b.put_u8(c.taunt_kind); b.put_8(c.pick); b.put_u16(c.pick_round); b.put_u16(c.get("press", 0))
	var spot: Vector2i = c.get("spot", Vector2i.ZERO)
	b.put_u8(spot.x); b.put_u8(spot.y); b.put_8(c.get("starter", -1))
	var way: Vector2 = c.get("hop_way", c.move)
	b.put_8(roundi(way.x * 100.0)); b.put_8(roundi(way.y * 100.0))
	var mouse: Vector2 = c.get("mouse", Vector2.INF)  # see SimMice
	b.put_u8(int(mouse != Vector2.INF) | int(c.get("mouse_air", false)) << 1 | (int(c.get("squasher", 7)) & 7) << 2)
	b.put_u8(int(c.get("squashed", 0)) & 31)
	b.put_u16(roundi(clampf(mouse.x, 0.0, Sim.W) * 40.0)); b.put_u16(roundi(clampf(mouse.y, 0.0, Sim.H) * 40.0))
	b.put_utf8_string(c.name)
	return b.data_array


static func unpack_controls(data: PackedByteArray) -> Dictionary:
	if data.size() < 39 or data.size() > 131:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var c := {"k": b.get_u32(), "move": Vector2(b.get_8(), b.get_8()) / 100.0, "aim": b.get_u16() / 65536.0 * TAU, "fire": b.get_u8(), "far": b.get_u8() * 6.0,
		"shots": b.get_u16(), "wards": b.get_u16(), "hops": b.get_u16(), "taunts": b.get_u16(), "taunt_kind": b.get_u8(), "pick": b.get_8(), "pick_round": b.get_u16(), "press": b.get_u16(), "spot": Vector2i(b.get_u8(), b.get_u8()), "starter": b.get_8(), "hop_way": Vector2(b.get_8(), b.get_8()) / 100.0}
	if c.starter >= Cards.STARTERS.size() or c.starter < 0:
		c.starter = -1
	c.lean = c.fire >> 3 & 7
	c.trade = c.fire >> 6 & 3
	c.hold = c.fire & 2 > 0
	c.up = c.fire & 4 > 0
	c.fire = c.fire & 1 > 0
	var has := b.get_u8()
	c.squashed = b.get_u8() & 31
	c.mouse = Vector2(b.get_u16(), b.get_u16()) / 40.0
	if not has & 1:
		c.mouse = Vector2.INF
	c.mouse_air = has & 2 > 0
	c.squasher = has >> 2 & 7
	var n := b.get_u32()
	if n != b.get_available_bytes():
		return {}
	c.name = Sim.clean_name(data.slice(-n).get_string_from_utf8() if n else "")
	return c
