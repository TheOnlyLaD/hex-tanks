class_name Looks
## What players can choose for their tank: hat, paint, face and wand tip. Looks only: nothing here changes how a tank plays.
## A look is an Array of four numbers, one position in each list below. Its shapes are in looks_view.gd.
##
## Positions go online and into the settings file: add new entries at the end and never reorder.
## To stay easy to tell apart, a tank keeps its own colour on the hat and on most of the hull. Everything added is white,
## card brown or a darker shade of that colour, with only small touches of anything else.

enum Part { HAT, PAINT, FACE, TIP }

const PARTS: Array[String] = ["Hat", "Paint", "Face", "Wand"]
const PLAIN: Array[int] = [0, 0, 0, 0]

## rise: how much higher the next hat sits when a card stacks them. earn: the achievement (feats.gd) that unlocks it, in any of the lists.
const HATS: Array[Dictionary] = [
	{"id": "wizard", "name": "Wizard hat", "rise": 0.5},
	{"id": "top", "name": "Top hat", "rise": 0.98},
	{"id": "party", "name": "Party hat", "rise": 0.5},
	{"id": "boat", "name": "Paper hat", "rise": 0.55},
	{"id": "propeller", "name": "Propeller cap", "rise": 0.75},
	{"id": "viking", "name": "Viking helmet", "rise": 0.55},
	{"id": "mushroom", "name": "Mushroom", "rise": 0.8},
	{"id": "cowboy", "name": "Cowboy hat", "rise": 0.66},
	{"id": "cat", "name": "Cat ears", "rise": 0.55},
	{"id": "duck", "name": "Rubber duck", "rise": 1.2},
	{"id": "bucket", "name": "Bucket", "rise": 0.85},
	{"id": "cake", "name": "Birthday cake", "rise": 1.0},
	{"id": "cup", "name": "Trophy cup", "rise": 1.15, "earn": "win10"},
	{"id": "halo", "name": "Halo", "rise": 0.95, "earn": "clean"},
	{"id": "grad", "name": "Graduation cap", "rise": 0.65, "earn": "fuse10"},
	{"id": "chef", "name": "Chef's hat", "rise": 1.15, "earn": "snacks"},
	{"id": "hatbox", "name": "Hat box", "rise": 0.95, "earn": "hat_time"},
	{"id": "pot", "name": "Flowerpot", "rise": 0.95, "earn": "gnomes"},
	{"id": "egg", "name": "Fried egg", "rise": 0.55, "earn": "pan"},
	{"id": "guard", "name": "Conductor's cap", "rise": 0.7, "earn": "rail"},
	{"id": "space", "name": "Space helmet", "rise": 0.85, "earn": "space"},
	{"id": "pumpkin", "name": "Pumpkin", "rise": 0.95, "earn": "haunt"},
	{"id": "explorer", "name": "Explorer's helmet", "rise": 0.8, "earn": "quest50"},
	{"id": "castle", "name": "Castle", "rise": 1.1, "earn": "quest_won"},
	{"id": "snowman", "name": "Snowman", "rise": 1.2, "earn": "foe_frost"},
	{"id": "bomb", "name": "Bomb", "rise": 1.1, "earn": "foe_baron"},
	{"id": "fedora", "name": "Fedora", "rise": 0.75, "earn": "foe_gnome"},
	{"id": "knight", "name": "Knight's helmet", "rise": 0.8, "earn": "foe_bounce"},
	{"id": "plunger", "name": "Plunger", "rise": 0.6, "earn": "foe_vacuum"},
	{"id": "keg", "name": "Powder keg", "rise": 1.05, "earn": "kegs"},
	{"id": "soup", "name": "Soup cauldron", "rise": 0.95, "earn": "spills"},
	{"id": "bell", "name": "Bell", "rise": 1.1, "earn": "goals"},
]
## The second colour is "paper", "kraft" or "dark" (a darker shade of the tank's own colour).
const PAINTS: Array[Dictionary] = [
	{"id": "plain", "name": "Plain", "with": "paper"},
	{"id": "stripes", "name": "Racing stripes", "with": "paper"},
	{"id": "dots", "name": "Polka dots", "with": "paper"},
	{"id": "checks", "name": "Checkers", "with": "dark"},
	{"id": "tiger", "name": "Tiger", "with": "dark"},
	{"id": "flames", "name": "Flames", "with": "paper"},
	{"id": "stars", "name": "Stars", "with": "paper"},
	{"id": "patches", "name": "Patched up", "with": "kraft"},
	{"id": "zigzag", "name": "Zigzag", "with": "paper"},
	{"id": "hearts", "name": "Hearts", "with": "paper"},
	{"id": "scales", "name": "Dragon scales", "with": "dark", "earn": "quest_bosses"},
	{"id": "map", "name": "Treasure map", "with": "paper", "earn": "quest_hard"},
	{"id": "parcel", "name": "Parcel tape", "with": "kraft", "earn": "foe_recycler"},
	{"id": "swirl", "name": "Swirls", "with": "paper", "earn": "twists"},
]
const FACES: Array[Dictionary] = [
	{"id": "beard", "name": "Long beard"},
	{"id": "moustache", "name": "Big moustache"},
	{"id": "glasses", "name": "Reading glasses"},
	{"id": "shades", "name": "Sunglasses"},
	{"id": "monocle", "name": "Monocle"},
	{"id": "patch", "name": "Eye patch"},
	{"id": "clown", "name": "Clown nose"},
	{"id": "braids", "name": "Braided beard"},
	{"id": "mask", "name": "Burglar's mask", "earn": "hat_steal"},
	{"id": "stars", "name": "Star glasses", "earn": "stages"},
]
const TIPS: Array[Dictionary] = [
	{"id": "orb", "name": "Orb"},
	{"id": "star", "name": "Star"},
	{"id": "moon", "name": "Moon"},
	{"id": "heart", "name": "Heart"},
	{"id": "flower", "name": "Flower"},
	{"id": "gem", "name": "Gem"},
	{"id": "bolt", "name": "Lightning bolt", "earn": "streak"},
	{"id": "lens", "name": "Magnifying glass", "earn": "maps"},
	{"id": "bubble", "name": "Bubbles", "earn": "bubbles"},
	{"id": "lolly", "name": "Lollipop", "earn": "fair"},
	{"id": "key", "name": "Golden key", "earn": "quest_hearts"},
	{"id": "pinwheel", "name": "Pinwheel", "earn": "foe_pinwheel"},
	{"id": "fork", "name": "Fork", "earn": "starters"},
]
const LISTS: Array[Array] = [HATS, PAINTS, FACES, TIPS]


## Makes a proper look out of anything, such as a settings file or a packet from a newer copy: what it doesn't know is plain.
static func clean(from: Variant) -> Array[int]:
	var out := PLAIN.duplicate()
	if from is Array or from is PackedByteArray:
		for i in mini(LISTS.size(), from.size()):
			var n: Variant = from[i]
			if (n is int or n is float) and n >= 0 and n < LISTS[i].size():
				out[i] = int(n)
	return out


static func entry(look: Array, part: Part) -> Dictionary:
	return LISTS[part][look[part]]


## True for a look everyone has, or one whose achievement is in `done`.
static func open(part: int, i: int, done := {}) -> bool:
	return not LISTS[part][i].has("earn") or done.has(LISTS[part][i].earn)


static func surprise(rng := RandomNumberGenerator.new(), done := {}) -> Array[int]:
	var out := PLAIN.duplicate()
	for i in LISTS.size():
		var all := range(LISTS[i].size()).filter(func(n): return open(i, n, done))
		out[i] = all[rng.randi_range(0, all.size() - 1)]
	return out


## Every bot has its own look, the same one each time.
static func of_bot(bot_name: String) -> Array[int]:
	if Rivals.find(bot_name) >= 0:
		return Rivals.look(Rivals.find(bot_name))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(bot_name)
	return surprise(rng)


## Guest to host: a look and the mark of this copy of the game, see friends.gd.
static func pack_mine(look: Array, mark: int) -> PackedByteArray:
	var out := PackedByteArray(clean(look))
	out.resize(out.size() + 4)
	out.encode_u32(PLAIN.size(), mark)
	return out


## The mark in there, or 0.
static func mark_in(data: PackedByteArray, at := 0) -> int:
	return data.decode_u32(at + PLAIN.size()) if data.size() >= at + PLAIN.size() + 4 else 0


## Host to guests: nine bytes per tank, its colour slot, its look and its mark.
static func pack(players: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for p in players:
		out.append(p.c)
		out.append_array(pack_mine(p.look, p.get("mark", 0)))
	return out


## Colour slot -> {look, mark}. A bad packet comes back empty.
static func unpack(data: PackedByteArray) -> Dictionary:
	var size := PLAIN.size() + 5
	var out := {}
	if data.size() % size or data.size() > size * Sim.MAX_PLAYERS:
		return out
	for i in range(0, data.size(), size):
		out[data[i] & 3] = {"look": clean(data.slice(i + 1, i + size)), "mark": mark_in(data, i + 1)}
	return out


## The name of what an achievement unlocks, or "".
static func earned_by(feat: String) -> String:
	for list in LISTS:
		for l in list:
			if l.get("earn", "") == feat:
				return l.name
	return ""
