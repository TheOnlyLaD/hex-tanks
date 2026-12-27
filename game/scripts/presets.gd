class_name Presets
## Ready-made custom matches, and the ones the player saved. scripts/custom.gd says what can be changed, ui/match_rules.gd shows these.
##
## "set" holds the numbers. "stay" are house rules that are on from the start and never pushed out. "rules" are the house rules winners
## can pick from, "cards" the upgrades losers can, "maps" the maps; leave one out for all of them, or give [] for none.
## Everything goes by id or name, so the lists in cards.gd and maps.gd can grow. Look at one with tests/presets_play.gd before
## adding it: rounds should end by tanks hitting each other, and not in a few seconds.

const LIST: Array[Dictionary] = [
	{"name": "Moon Bounce", "text": "Huge hops, soft landings, hard stomps.", "set": {"health": 150, "damage": 150, "speed": 130, "cards": 1}, "stay": ["moon"],
		"rules": ["rubber", "wind", "fat", "snack", "quake", "star", "hole"],
		"cards": ["rocket", "popper", "cannon", "decoy", "jumpy", "mines", "twin", "boom", "bouncy", "homing", "spare", "shove", "tiny", "wheels", "rear", "bubble"]},
	{"name": "Bumper Derby", "text": "Icy floor, fast tanks. Drive into everyone.", "set": {"speed": 130, "damage": 150, "cards": 2}, "stay": ["bumper", "ice"],
		"rules": ["big", "wrap", "spin", "snack", "crumble", "brakes"],
		"cards": ["ram", "wheels", "shove", "hook", "plate", "jumpy", "lap", "rocket", "cannon", "trade", "vamp", "kick", "puff", "shrub", "tiny", "mines"]},
	{"name": "Glass Cannons", "text": "Two good hits and you're out. Don't blink.", "set": {"health": 50, "damage": 150, "speed": 130}},
	{"name": "Heavyweights", "text": "Slow giants with triple health and three upgrades.", "set": {"health": 300, "speed": 70, "cards": 3}, "stay": ["fat"]},
	{"name": "Bolt Storm", "text": "More bolts than floor.", "set": {"health": 200, "damage": 150, "cards": 2}, "stay": ["espresso", "rubber"],
		"rules": ["return", "fat", "wrap", "wind", "slowmo", "burst"],
		"cards": ["twin", "side", "rear", "split", "bouncy", "rapid", "shotgun", "stutter", "echo", "popper", "quill", "pan", "bubble", "mirror", "magnet", "hungry", "owl", "wiggle", "speck", "snail"]},
	{"name": "Sneaky Wizards", "text": "Tanks fade from sight. Cast and you give yourself away.", "set": {"health": 150, "damage": 150, "cards": 1}, "stay": ["hide"],
		"rules": ["fog", "crumble", "wrap", "slowmo", "star", "swap", "snack"],
		"cards": ["vanish", "decoy", "mines", "gnome", "ghost", "bouncy", "charge", "steer", "tiny", "wheels", "lap", "boom", "glue", "trade", "sticky", "spare", "speck"]},
	{"name": "The Sky Is Falling", "text": "Rocks from above, lava from the sides.", "set": {"health": 150, "speed": 130}, "stay": ["meteor", "lava"]},
	{"name": "Hot Potion Party", "text": "Keep swapping places, and don't be the one holding it.", "set": {"health": 200, "speed": 130}, "stay": ["potato", "swap"]},
	{"name": "Backwards Day", "text": "Steering is backward and the arena has no edges.", "set": {"health": 150, "damage": 150, "cards": 1}, "stay": ["opposite", "wrap"]},
	{"name": "Everything at Once", "text": "Five upgrades and three house rules, right away.", "set": {"health": 200, "damage": 150, "cards": 5, "rules": 3}},
]
const OWN := 5                 ## How many matches of their own a player can keep.
const NAME := 12               ## Letters in the name of one. UiPadKeys takes a longer box for an address.
const FILE := "user://presets.cfg"


## The preset as a custom match, see Custom.
static func make(p: Dictionary) -> Dictionary:
	var c := Custom.normal()
	c.merge(p.get("set", {}), true)
	c.stay = p.get("stay", []).map(func(id): return Cards.at(id))
	for i in Cards.LIST.size():
		var d := Cards.LIST[i]
		var kind := "rules" if d.kind == "rule" else "cards"
		if p.has(kind) and not d.id in p[kind] and not c.stay.has(i):
			c.off.append(i)
	if p.has("maps"):
		c.maps = Custom.all_maps().filter(func(m): return not Maps.LIST[m].name in p.maps)
	if p.has("cards"):  # its own choice of cards, for everyone
		c.classes = 0
	return Custom.clean(c)


## The name of the preset these rules are, or "" if they are something else.
static func name_of(c: Dictionary) -> String:
	for p in LIST:
		if make(p) == c:
			return p.name
	return ""


## Something nobody planned: other numbers, up to two rules that stay and a few to start with.
static func surprise() -> Dictionary:
	var c := Custom.normal()
	c.health = [100, 150, 200].pick_random()
	c.damage = [100, 150, 200].pick_random()
	c.speed = [100, 130, 160].pick_random()
	c.cards = [0, 1, 2, 3].pick_random()
	var rules := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind == "rule" and not Cards.LIST[i].has("min"))
	rules.shuffle()
	c.stay = rules.slice(0, randi_range(1, Custom.MOST_STAY))
	return Custom.clean(c)


## The player's own, oldest first: {name, custom}. Each has its place, so taking one away leaves a hole ({}).
static func own() -> Array:
	var cfg := ConfigFile.new()
	var there := cfg.load(FILE) == OK
	var out := []
	for i in OWN:
		var part := "own%d" % i
		out.append({"name": tidy(cfg.get_value(part, "name", "")), "custom": Custom.read(cfg, part)} if there and cfg.has_section(part) else {})
	return out


static func tidy(name: Variant) -> String:
	return str(name).strip_edges().left(NAME)


static func keep(place: int, name: String, c: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	var part := "own%d" % place
	cfg.set_value(part, "name", tidy(name) if tidy(name) else "My rules %d" % (place + 1))
	Custom.write(cfg, part, c)
	cfg.save(FILE)


static func drop(place: int) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK and cfg.has_section("own%d" % place):
		cfg.erase_section("own%d" % place)
		cfg.save(FILE)
