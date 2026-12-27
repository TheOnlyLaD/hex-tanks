class_name Custom
## A custom match: what the host changed from the normal rules, as one Dictionary that travels with the roster.
## The numbers are in ROWS. "off" lists the cards and house rules that never come up, "maps" the maps that never do,
## both as positions in Cards.LIST and Maps.LIST. sim.gd asks here what is still in play.
##
## "fun" marks a number that makes the match just for fun: achievements and statistics don't count, see counts().
## Leaving cards, rules or maps out doesn't, because everybody still plays by the usual numbers.
## To add a number: a row at the end of ROWS, then use it where it matters (health and speed are used in Modes.stats).

const ROWS: Array[Dictionary] = [
	{"id": "health", "name": "Health", "unit": "%", "normal": 100, "values": [50, 100, 150, 200, 300], "short": "%d%% health"},
	{"id": "damage", "name": "Damage", "unit": "%", "normal": 100, "values": [50, 100, 150, 200], "short": "%d%% damage"},
	{"id": "speed", "name": "Tank speed", "unit": "%", "normal": 100, "values": [70, 100, 130, 160], "short": "%d%% tank speed"},
	{"id": "cards", "name": "Starting upgrades", "unit": "", "normal": 0, "values": [0, 1, 2, 3, 5], "short": "%d starting upgrade%s"},
	{"id": "rules", "name": "Starting house rules", "unit": "", "normal": 0, "values": [0, 1, 2, 3], "short": "%d starting rule%s"},
]
const SAVED := "user://custom.cfg"


static func normal() -> Dictionary:
	var c := {"off": [], "maps": []}
	for r in ROWS:
		c[r.id] = r.normal
	return c


static func is_normal(c: Dictionary) -> bool:
	return c.off.is_empty() and c.maps.is_empty() and counts(c)


## Whether achievements and statistics count.
static func counts(c: Dictionary) -> bool:
	return ROWS.all(func(r): return c[r.id] == r.normal)


## Only what the game knows, in a fixed order, and always with a map to play on. It may come from another computer or an old file.
static func clean(c: Dictionary) -> Dictionary:
	var out := normal()
	for r in ROWS:
		if c.get(r.id) in r.values:
			out[r.id] = int(c[r.id])
	out.off = _known(c.get("off"), Cards.LIST.size())
	out.maps = _known(c.get("maps"), Maps.LIST.size()).filter(func(m): return not Maps.LIST[m].has("lesson"))
	if out.maps.size() >= all_maps().size():
		out.maps = []
	return out


static func _known(list: Variant, size: int) -> Array:
	var out := []
	if list is Array:
		for i in size:
			if i in list or float(i) in list:
				out.append(i)
	return out


static func all_maps() -> Array:
	return range(Maps.LIST.size()).filter(func(m): return not Maps.LIST[m].has("lesson"))


## The maps for this many tanks. If the host left none that fit, all that fit are back in.
static func maps(c: Dictionary, players: int) -> Array:
	var fit := Maps.fitting(players)
	var left := fit.filter(func(m): return not c.maps.has(m))
	return left if left else fit


## What the host changed, a few words each, for the lobby.
static func changes(c: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for r in ROWS:
		if c[r.id] != r.normal:
			out.append(r.short % ([c[r.id]] if r.unit else [c[r.id], "" if c[r.id] == 1 else "s"]))
	var rules: int = c.off.filter(func(i): return Cards.LIST[i].kind == "rule").size()
	for pair in [["upgrades", c.off.size() - rules, Cards.LIST.filter(func(d): return d.kind != "rule").size()],
			["house rules", rules, Cards.LIST.filter(func(d): return d.kind == "rule").size()]]:
		if pair[1] == pair[2]:
			out.append("no " + pair[0])
		elif pair[1]:
			out.append("%d %s off" % [pair[1], pair[0] if pair[1] > 1 else pair[0].trim_suffix("s")])
	if c.maps:
		var left: int = all_maps().size() - c.maps.size()
		out.append("%d map%s" % [left, "" if left == 1 else "s"] if left < 4 else "%d map%s off" % [c.maps.size(), "" if c.maps.size() == 1 else "s"])
	return out


## For the roster packet, which has little room: the numbers, then the two lists as bits. Nothing at all for a normal match.
static func pack(c: Dictionary) -> String:
	if is_normal(c):
		return ""
	return "%s|%s|%s" % [",".join(ROWS.map(func(r): return str(c[r.id]))), _bits(c.off, Cards.LIST.size()), _bits(c.maps, Maps.LIST.size())]


static func unpack(text: Variant) -> Dictionary:
	var parts := (text as String).split("|") if text is String and text.length() < 400 else PackedStringArray()
	if parts.size() != 3:
		return normal()
	var c := {"off": _from_bits(parts[1]), "maps": _from_bits(parts[2])}
	var numbers := parts[0].split(",")
	for i in mini(numbers.size(), ROWS.size()):
		c[ROWS[i].id] = numbers[i].to_int()
	return clean(c)


static func _bits(list: Array, size: int) -> String:
	var out := ""
	for i in range(0, size, 4):
		var four := 0
		for k in 4:
			four |= int(list.has(i + k)) << k
		out += "%x" % four
	return out


static func _from_bits(text: String) -> Array:
	var out := []
	for i in text.length() if text.is_valid_hex_number() else 0:
		for k in 4:
			if text[i].hex_to_int() >> k & 1:
				out.append(i * 4 + k)
	return out


## Remembers the last custom match on this computer. Cards and maps go by name, because positions may differ in a later version.
static func save(c: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for r in ROWS:
		cfg.set_value("match", r.id, c[r.id])
	cfg.set_value("match", "off", c.off.map(func(i): return Cards.LIST[i].id))
	cfg.set_value("match", "maps", c.maps.map(func(m): return Maps.LIST[m].name))
	cfg.save(SAVED)


## The last custom match, or the normal rules if there wasn't one.
static func load_last() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVED) != OK:
		return normal()
	var c := {}
	for r in ROWS:
		c[r.id] = cfg.get_value("match", r.id, r.normal)
	var off: Variant = cfg.get_value("match", "off", [])
	var gone: Variant = cfg.get_value("match", "maps", [])
	c.off = range(Cards.LIST.size()).filter(func(i): return off is Array and Cards.LIST[i].id in off)
	c.maps = range(Maps.LIST.size()).filter(func(m): return gone is Array and Maps.LIST[m].name in gone)
	return clean(c)
