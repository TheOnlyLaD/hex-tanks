class_name Custom
## A custom match: what the host changed from the normal rules, as one Dictionary that travels with the roster.
## The numbers are in ROWS. "off" lists the cards and house rules that never come up, "maps" the maps that never do
## (normally Maps.spares()),
## both as positions in Cards.LIST and Maps.LIST. sim.gd asks here what is still in play.
##
## "stay" are house rules that are on from the start and never pushed out, at most MOST_STAY.
##
## A changed number, or a rule that stays, makes the match just for fun: achievements and statistics don't count, see counts().
## Leaving cards, rules or maps out doesn't, because everybody still plays by the usual numbers.
## "words" are for a row that isn't about numbers, and "fair" for one that changes nothing about who wins or how hard it is: it leaves the match counting.
## To add a number: a row at the end of ROWS, then use it where it matters (health and speed are used in Modes.stats).

const ROWS: Array[Dictionary] = [
	{"id": "health", "name": "Health", "unit": "%", "normal": 100, "values": [50, 100, 150, 200, 300], "short": "%d%% health"},
	{"id": "damage", "name": "Damage", "unit": "%", "normal": 100, "values": [50, 100, 150, 200], "short": "%d%% damage"},
	{"id": "speed", "name": "Tank speed", "unit": "%", "normal": 100, "values": [70, 100, 130, 160], "short": "%d%% tank speed"},
	{"id": "cards", "name": "Starting upgrades", "unit": "", "normal": 0, "values": [0, 1, 2, 3, 5], "short": "%d starting upgrade%s"},
	{"id": "rules", "name": "Starting house rules", "unit": "", "normal": 0, "values": [0, 1, 2, 3], "short": "%d starting rule%s"},
	{"id": "classes", "name": "Tank classes", "unit": "", "normal": 1, "values": [0, 1], "short": "no classes", "words": ["Off", "On"], "fair": true},
	{"id": "twists", "name": "Twist rounds", "unit": "", "normal": 1, "values": [0, 1], "short": "no twists", "words": ["Off", "On"], "fair": true},
	{"id": "starters", "name": "Pick a starter", "unit": "", "normal": 1, "values": [0, 1], "short": "no starters", "words": ["Off", "On"], "fair": true},
]
const MOST_STAY := 2         ## So that winners still have one to pick.
const SAVED := "user://custom.cfg"


static func normal() -> Dictionary:
	var c := {"off": [], "maps": Maps.spares(), "stay": []}
	for r in ROWS:
		c[r.id] = r.normal
	return c


## The same without starters, for anything outside of a match: the adventure, or a card by itself.
static func plain() -> Dictionary:
	var c := normal()
	c.starters = 0
	return c


static func is_normal(c: Dictionary) -> bool:
	return c == normal()


## Whether achievements and statistics count.
static func counts(c: Dictionary) -> bool:
	return c.stay.is_empty() and ROWS.all(func(r): return c[r.id] == r.normal or r.get("fair", false))


## Only what the game knows, in a fixed order, and always with a map to play on. It may come from another computer or an old file.
static func clean(c: Dictionary) -> Dictionary:
	var out := normal()
	for r in ROWS:
		if c.get(r.id) in r.values:
			out[r.id] = int(c[r.id])
	out.off = _known(c.get("off"), Cards.LIST.size()).filter(func(i): return not Cards.LIST[i].has("gone"))
	out.stay = _known(c.get("stay"), Cards.LIST.size()).filter(func(i): return Cards.laws().has(i) and not out.off.has(i)).slice(0, MOST_STAY)
	if c.get("maps") is Array:
		out.maps = _known(c.maps, Maps.LIST.size()).filter(func(m): return Maps.fitting(2).has(m))
	if out.maps.size() >= all_maps().size():
		out.maps = Maps.spares()
	return out


## Whether only a tank of the right class gets this card. Not if the host left that class out.
static func locked(c: Dictionary, card: int) -> bool:
	return c.classes == 1 and not c.off.has(Cards.at(Cards.LIST[card].get("class", "")))


## The starters players can choose from, as positions in Cards.STARTERS. None if the host switched them off, or every one of those cards.
static func starters(c: Dictionary) -> Array:
	return range(Cards.STARTERS.size()).filter(func(i): return c.starters == 1 and not c.off.has(Cards.at(Cards.STARTERS[i])))


## Whether the first of a tank's `cards` is the starter it has had from the first round on. Nothing takes it away, see Cards.trim() and Sim._mischief().
static func began(c: Dictionary, cards: Array) -> bool:
	return c.starters == 1 and not cards.is_empty() and Cards.BOLDER.has(Cards.LIST[cards[0]].id) and not c.off.has(cards[0])


static func _known(list: Variant, size: int) -> Array:
	var out := []
	if list is Array:
		for i in size:
			if i in list or float(i) in list:
				out.append(i)
	return out


static func all_maps() -> Array:
	return range(Maps.LIST.size()).filter(func(m): return Maps.fitting(2).has(m))


## The maps for this many tanks. If the host left none that fit, the usual ones are back in.
static func maps(c: Dictionary, players: int) -> Array:
	var fit := Maps.fitting(players)
	var left := fit.filter(func(m): return not c.maps.has(m))
	return left if left else fit.filter(func(m): return not Maps.spare(m))


## What the host changed, a few words each, for the lobby.
static func changes(c: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for r in ROWS:
		if c[r.id] != r.normal:
			out.append(r.short if r.has("words") else r.short % ([c[r.id]] if r.unit else [c[r.id], "" if c[r.id] == 1 else "s"]))
	for i in c.stay:
		out.append("%s stays on" % Cards.LIST[i].name)
	var rules: int = c.off.filter(func(i): return Cards.LIST[i].kind == "rule").size()
	for pair in [["upgrades", c.off.size() - rules, Cards.LIST.filter(func(d): return d.kind != "rule").size()],
			["house rules", rules, Cards.laws().size()]]:
		if pair[1] == pair[2]:
			out.append("no " + pair[0])
		elif pair[1] * 2 > pair[2]:
			var few: int = pair[2] - pair[1]
			out.append("only %d %s" % [few, pair[0] if few > 1 else pair[0].trim_suffix("s")])
		elif pair[1]:
			out.append("%d %s off" % [pair[1], pair[0] if pair[1] > 1 else pair[0].trim_suffix("s")])
	var left: int = all_maps().size() - c.maps.size()
	var gone: int = c.maps.filter(func(m): return not Maps.spare(m)).size()
	var more: int = Maps.spares().filter(func(m): return not c.maps.has(m)).size()
	if left < 4:
		out.append("%d map%s" % [left, "" if left == 1 else "s"])
	else:
		if gone:
			out.append("%d map%s off" % [gone, "" if gone == 1 else "s"])
		if more:
			out.append("%d more map%s" % [more, "" if more == 1 else "s"])
	return out


## For the roster packet, which has little room: the numbers with the rules that stay behind them, then the two lists as bits.
## Version 7.0 skips numbers it doesn't know, so add at the end of the first part. Nothing at all for a normal match.
static func pack(c: Dictionary) -> String:
	if is_normal(c):
		return ""
	return "%s|%s|%s" % [",".join((ROWS.map(func(r): return c[r.id]) + c.stay).map(func(n): return str(n))), _bits(c.off, Cards.LIST.size()), _bits(c.maps, Maps.LIST.size())]


static func unpack(text: Variant) -> Dictionary:
	var parts := (text as String).split("|") if text is String and text.length() < 400 else PackedStringArray()
	if parts.size() != 3:
		return normal()
	var c := {"off": _from_bits(parts[1]), "maps": _from_bits(parts[2]), "stay": []}
	var numbers := parts[0].split(",")
	for n in numbers.slice(ROWS.size(), ROWS.size() + MOST_STAY):
		c.stay.append(n.to_int())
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


## Remembers the last custom match on this computer.
static func save(c: Dictionary) -> void:
	var cfg := ConfigFile.new()
	write(cfg, "match", c)
	cfg.save(SAVED)


## The last custom match, or the normal rules if there wasn't one.
static func load_last() -> Dictionary:
	var cfg := ConfigFile.new()
	return read(cfg, "match") if cfg.load(SAVED) == OK else normal()


## Cards and maps are written by name, because positions may differ in a later version.
static func write(cfg: ConfigFile, part: String, c: Dictionary) -> void:
	for r in ROWS:
		cfg.set_value(part, r.id, c[r.id])
	cfg.set_value(part, "off", c.off.map(func(i): return Cards.LIST[i].id))
	cfg.set_value(part, "stay", c.stay.map(func(i): return Cards.LIST[i].id))
	cfg.set_value(part, "no_maps", c.maps.map(func(m): return Maps.LIST[m].name))


static func read(cfg: ConfigFile, part: String) -> Dictionary:
	var c := {}
	for r in ROWS:
		c[r.id] = cfg.get_value(part, r.id, r.normal)
	for key in ["off", "stay"]:
		var ids: Variant = cfg.get_value(part, key, [])
		c[key] = range(Cards.LIST.size()).filter(func(i): return ids is Array and Cards.LIST[i].id in ids)
	var gone: Variant = cfg.get_value(part, "no_maps", [])
	if not cfg.has_section_key(part, "no_maps"):  # from before 16.0, when every map was in turn
		gone = cfg.get_value(part, "maps", [])
		if not gone is Array:
			gone = []
		if gone.size() * 2 < all_maps().size():  # whoever had picked a few keeps just those
			gone = gone + Maps.spares().map(func(m): return Maps.LIST[m].name)
	c.maps = range(Maps.LIST.size()).filter(func(m): return gone is Array and Maps.LIST[m].name in gone)
	return clean(c)


## How many house rules count at once: more than usual if the match starts with more, or if all but the winners' would stay for good.
static func most_rules(c: Dictionary, mode := 0) -> int:
	return maxi(maxi(Modes.LIST[mode].get("rules", Cards.MAX_RULES), c.get("rules", 0)), c.get("stay", []).size() + 1)


## The rule that makes way when there are too many: the oldest that doesn't stay.
static func oldest(c: Dictionary, rules: Array) -> int:
	for r in rules:
		if not c.stay.has(r):
			return r
	return rules[0]
