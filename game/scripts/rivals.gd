class_name Rivals
## The wizards who play when no friend does. Each has a fixed look, a way of fighting, cards they like and things they say.
## How good they are is the bot level in Settings (SKILLS in sim_bots.gd): a rival changes how a bot fights, not how fast it reacts.
##
## A bot is a rival when it is added under a rival's name, see Sim.add_rival(). Any other name gives a bot without a style.
## Taunts go online by position: add new rivals at the end, never reorder, and give each exactly LINES lines.
##
## style, all optional, compared with a plain bot:
##   range    how far from a foe it likes to be (plain: 270). Some cards ask for their own distance, and they win.
##   will     how much it insists on that distance (plain: 1)
##   circle   how much it drives around a foe instead of standing (plain: 1). turns: how often it changes direction (plain: 1)
##   dodge, ward, hop, trigger   multiply what its level says. 0.5 means half as often.
##   leap     how keen it is to hop onto people (plain: 1)
##   flee     how much farther away it stays once it is below half health
##   middle   how strongly it holds the middle of the arena
##   shake    multiplies how far its aim wanders
##   still    how much it likes to stand while it can see a foe
##   steps    [drive, stand]: stops now and then, times in seconds. burst: [cast, rest], the same for casting
##   ranges   [[distance, seconds], ...]: instead of `range`, one after the other. whim: true picks one at random
##   loops    drives in little circles for that many seconds, every now and then, for no reason at all
##   roam     true: drives from place to place, whatever the foe does. trick: prefers a shot off a wall for that many of every 4 seconds
##   hides    true: gets a wall in between after shooting for a while. hoppy: hops whenever it can
##   shots    [how many, rest]: casts that many bolts and then none for that many seconds. lead: multiplies how well it aims ahead
##   reach    casts only when its foe is closer than this. stands: true: with `steps`, casts only while it stands, until it is right in front of its foe
##   lands    casts freely in the air and for that many seconds after a hop, and otherwise as `shots` says
##   answers  casts freely for that many seconds after a ward or a hit, and otherwise as `shots` says
##   sprays   true: during its `loops` it casts wherever it happens to look, which is everywhere
##   bank     true: shoots around corners, except on Easy
##   corner   how strongly it keeps to the corner that is farthest from its foe
##   revs     true: with `ranges`, stands still during the last of them before it goes again, whatever comes
##   rooted   true: once it is where `middle` wants it, bolts don't move it
##   rings    how much of the time it rings bells for the fun of it. shoves: true: goes out of its way to push people into gaps
##   moat     true: likes a gap between itself and its foe
##   aims     who it goes for: "near" (plain), "weak", "leader" (most points) or "grudge" (whoever hit it last)

##
## plans: what it sets out to do in a round and how likely each is, see PLANS in sim_sense.gd. "own" is no plan: just its style.

const LINES := 6                 ## say: one for hello, four for fizzling someone, one when nearly beaten.
const FIRST := 16                ## Lower numbers are the taunts of players, Cards.TAUNTS.
enum Say { HELLO, GOTCHA, HURT }

## starters: ids from Cards.STARTERS, the one they like best first. Without them any will do.
## goals: how much they care for the goal of a map that has one, by its kind, or "any" for the rest. 1 is as much as a plain bot.
## hunts: true: goes after whoever is about to win the match. For the few it suits: nobody passes the Gatekeeper, Mort comes for those whose
## time is up, and the Showman wants the spotlight back. The others fight on as always, so that leading isn't punished by everybody.
## look: ids from looks.gd. tag: a few words for the lobby. place: where they are at home, a `place` in maps.gd.
const LIST: Array[Dictionary] = [
	{"id": "gandolf", "name": "Gandolf", "title": "the Gatekeeper", "tag": "answers when hit", "place": "craft",
		"about": "Parks in the middle and hardly casts, until you hit first.",
		"look": ["cowboy", "checks", "beard", "orb"], "starters": ["pan", "boomer", "popper"], "cards": ["hat", "plate", "mirror", "magnet", "pan", "quill", "castle", "edges"],
		"style": {"range": 260.0, "will": 0.1, "circle": 0.0, "rooted": true, "still": 60.0, "ward": 2.6, "dodge": 1.3, "shake": 0.6, "hop": 0.0, "leap": 0.0, "middle": 1.4, "shots": [1, 2.0], "answers": 1.4},
		"goals": {"ring": 2.0, "pinata": 1.5, "any": 0.4}, "plans": {"own": 3.0, "hold": 1.0}, "hunts": true,
		"say": ["You shall not putt!", "Fore!", "Hole in one!", "Back you go!", "Mind the green!", "I need a caddy!"]},
	{"id": "merlinish", "name": "Merlin-ish", "title": "the Nearly Wizard", "tag": "one careful shot", "place": "space",
		"about": "Keeps to the farthest corner and takes one careful shot at a time.",
		"look": ["wizard", "stars", "glasses", "star"], "starters": ["boomer", "popper", "hug"], "cards": ["grow", "charge", "chair", "homing", "echo", "split"],
		"style": {"range": 600.0, "will": 2.0, "corner": 0.7, "circle": 0.0, "still": 140.0, "flee": 80.0, "shots": [1, 1.0], "ward": 1.6, "shake": 0.0, "lead": 1.8, "dodge": 1.4, "hop": 0.8, "leap": 0.0, "moat": true},
		"goals": {"bells": 2.0, "paint": 2.0, "pinata": 1.5, "ring": 0.6, "any": 0.4}, "plans": {"own": 4.0, "late": 1.0},
		"say": ["Technically magic!", "It worked!", "Page 12 was right!", "I meant that!", "Take notes!", "Wrong page!"]},
	{"id": "hexy", "name": "Hexy", "title": "the Alley Cat", "tag": "darts in and out", "place": "haunt",
		"about": "Darts in, scratches, and is gone again. Harmless from afar.",
		"look": ["cat", "tiger", "shades", "moon"], "starters": ["shotgun", "boomer", "popper"], "cards": ["wheels", "itch", "frost", "boomer", "tiny", "muddle", "truck", "axel"],
		"style": {"ranges": [[90.0, 1.1], [430.0, 1.4]], "will": 3.5, "circle": 2.4, "turns": 0.4, "dodge": 1.3, "hop": 0.6, "reach": 270.0, "lead": 1.4, "shake": 0.6, "flee": 60.0},
		"goals": {"trophy": 2.0, "gems": 2.0, "race": 2.0}, "plans": {"own": 5.0, "late": 1.0},
		"say": ["Here, mousey.", "Purrfect.", "Nine to go.", "Too slow!", "Off my sofa!", "Hiss!"]},
	{"id": "wandalf", "name": "Wandalf", "title": "the Lost", "tag": "wanders, trick shots", "place": "rail",
		"about": "Wanders about and shoots around corners. Possibly by accident.",
		"look": ["propeller", "zigzag", "monocle", "gem"], "starters": ["boomer", "popper", "pan"], "cards": ["bouncy", "wiggle", "shove", "second", "rear", "side"],
		"style": {"roam": true, "trick": 2.7, "bank": true, "circle": 0.0, "shake": 0.4, "lead": 1.6, "dodge": 1.6, "hop": 1.4, "rings": 0.5},
		"goals": {"tour": 2.0, "paint": 1.5}, "plans": {"own": 1.0, "rounds": 2.0},
		"say": ["Is this platform 3?", "Off the wall!", "All angles!", "Was that you?", "Geometry!", "I took a wrong turn!"]},
	{"id": "spellma", "name": "Spellma", "title": "the Gardener", "tag": "hides behind walls", "place": "craft",
		"about": "Hides, pops out, shoots, hides again. Mind the floor.",
		"look": ["mushroom", "hearts", "glasses", "flower"], "starters": ["mines", "boomer", "pan"], "cards": ["gnome", "shrub", "mines", "glue", "sticky", "decoy", "shed", "compost"],
		"style": {"range": 330.0, "hides": true, "flee": 80.0, "hop": 0.4, "leap": 0.0},
		"goals": {"any": 0.6}, "plans": {"wait": 4.0, "own": 1.0},
		"say": ["Wipe your tracks!", "Compost!", "Mind the potions!", "Off the lawn!", "That'll learn you!", "My begonias!"]},
	{"id": "abra", "name": "Abra", "title": "the Jumpy", "tag": "hops, then casts", "place": "fair",
		"about": "Up, over, and down on your hat. Casts after every hop.",
		"look": ["top", "dots", "moustache", "heart"], "starters": ["popper", "shotgun", "hug"], "cards": ["jumpy", "cannon", "popper", "vanish", "rocket", "tiny", "show", "rabbit"],
		"style": {"range": 170.0, "will": 2.0, "circle": 0.8, "hop": 6.0, "leap": 20.0, "hoppy": true, "lands": 1.1, "lead": 1.4, "shake": 0.6},
		"goals": {"ring": 1.5, "gems": 1.5}, "plans": {"own": 5.0, "rush": 1.0},
		"say": ["Ta-da!", "Flat as a card!", "Up my sleeve!", "Now you're gone!", "Applause, please!", "Trap door! Trap door!"]},
	{"id": "mort", "name": "Mort", "title": "the Patient", "tag": "walks, stops, casts", "place": "haunt",
		"about": "Walks up to you, stops, casts, walks on. Likes whoever is hurt.",
		"look": ["bucket", "patches", "patch", "orb"], "starters": ["hug", "pan", "mines"], "cards": ["vamp", "itch", "fumble", "spare", "kick", "bless", "hearse", "haunting"],
		"style": {"range": 110.0, "will": 2.4, "circle": 0.0, "steps": [0.8, 1.7], "lead": 1.8, "stands": true, "ward": 3.2, "dodge": 1.8, "hop": 0.0, "leap": 0.0, "aims": "weak", "shake": 0.15},
		"goals": {"any": 0.4}, "plans": {"own": 4.0, "hunt": 0.7, "late": 0.7}, "hunts": true,
		"say": ["No rush.", "Next, please.", "Sign here.", "Right on time.", "It comes to us all.", "Not my appointment!"]},
	{"id": "prestor", "name": "Prestor", "title": "the Showman", "tag": "never stops casting", "place": "fair",
		"about": "Struts left and right. Quantity over quality, and then more quantity.",
		"look": ["party", "flames", "clown", "star"], "starters": ["shotgun", "popper", "boomer"], "cards": ["rapid", "twin", "stutter", "boom", "rocks", "shotgun", "van", "chord"],
		"style": {"range": 250.0, "circle": 5.0, "turns": 2.6, "burst": [9.0, 0.1], "shake": 2.1, "ward": 0.5, "aims": "leader"},
		"goals": {"any": 1.5}, "plans": {"own": 4.0, "hunt": 1.0}, "hunts": true,
		"say": ["Showtime!", "Encore!", "Front row seats!", "No refunds!", "Too much? Never!", "Cut the music!"]},
	{"id": "brunhex", "name": "Brunhex", "title": "the Battering", "tag": "charges at you", "place": "rail",
		"about": "Backs up, revs, and drives straight at you. That is the whole plan.",
		"look": ["viking", "stripes", "braids", "gem"], "starters": ["hug", "shotgun", "popper"], "cards": ["ram", "plate", "wheels", "hook", "bubble", "lap", "dozer", "bump"],
		"style": {"ranges": [[10.0, 2.0], [430.0, 1.2], [430.0, 0.8]], "will": 5.0, "revs": true, "circle": 0.0, "dodge": 0.4, "ward": 2.0, "hop": 1.2, "leap": 5.0, "aims": "grudge", "shoves": true, "reach": 200.0},
		"goals": {"ring": 1.5, "trophy": 1.5, "race": 1.5, "bells": 0.4, "paint": 0.4}, "plans": {"own": 2.0, "rush": 1.0},
		"say": ["Honk honk!", "Coming through!", "Right of way!", "Squish!", "Was that a bump?", "Tis but a dent!"]},
	{"id": "quackers", "name": "Sir Quackers", "title": "the Unwise", "tag": "nobody knows", "place": "space",
		"about": "Has a plan. The plan is to spin around and cast everywhere.",
		"look": ["duck", "plain", "monocle", "flower"], "cards": ["dice", "puff", "owl", "trade", "panic", "hungry", "show", "misdirect"],
		"style": {"ranges": [[90.0, 1.0], [250.0, 1.2], [480.0, 1.2], [270.0, 0.8]], "whim": true, "will": 1.8, "circle": 1.8, "turns": 4.0, "loops": 1.2, "lead": 1.5, "shake": 0.4, "sprays": true, "burst": [0.9, 0.7], "hop": 2.0, "leap": 6.0, "aims": "grudge", "rings": 0.4},
		"goals": {"any": 1.5}, "plans": {"rush": 1.0, "wait": 1.0, "rounds": 1.0, "late": 1.0, "hold": 1.0, "far": 1.0, "own": 5.0},
		"say": ["Quack.", "Quack!", "Quack?", "Honourable quack!", "Bill's in the post!", "QUACK!"]},
]


static func names() -> Array[String]:
	var out: Array[String] = []
	out.assign(LIST.map(func(r): return r.name))
	return out


## The position of the rival with this name or id, or -1.
static func find(what: String) -> int:
	return LIST.find_custom(func(r): return r.name == what or r.id == what)


## Their hat, paint, face and wand tip, as Looks wants them.
static func look(i: int) -> Array[int]:
	var out := Looks.PLAIN.duplicate()
	for part in Looks.LISTS.size():
		out[part] = maxi(0, Looks.LISTS[part].find_custom(func(l): return l.id == LIST[i].look[part]))
	return out


## `n` cards for a match where they start with some: their favourites first, then second copies of those that allow it.
static func deck(i: int, n: int) -> Array:
	var all: Array = LIST[i].cards.map(func(id): return Cards.at(id))
	var out := all.slice(0, n)
	for copy in Cards.MAX_COPIES - 1:
		for c in all:
			if out.size() < n and not Cards.LIST[c].get("once", false):
				out.append(c)
	return out


## The rivals at home in a `place` of maps.gd.
static func at_home(place: String) -> Array:
	return range(LIST.size()).filter(func(i): return LIST[i].place == place)


## A number for something to say, and back. Copies of the game that don't know it show an ordinary taunt.
static func taunt(i: int, what: Say) -> int:
	var line: int = 0 if what == Say.HELLO else LINES - 1 if what == Say.HURT else randi_range(1, LINES - 2)
	return FIRST + i * LINES + line


## The same for something a boss says. They come after the rivals.
static func boss_taunt(boss: int, what: Bosses.Say) -> int:
	return FIRST + LIST.size() * LINES + boss * Bosses.Say.size() + what


static func words(kind: int) -> String:
	var n := kind - FIRST
	if n >= 0 and n < LIST.size() * LINES:
		return LIST[n / LINES].say[n % LINES]
	n -= LIST.size() * LINES
	if n >= 0 and n < Bosses.LIST.size() * Bosses.Say.size():
		return Bosses.LIST[n / Bosses.Say.size()].say[n % Bosses.Say.size()]
	return Cards.TAUNTS[clampi(kind, 0, Cards.TAUNTS.size() - 1)]
