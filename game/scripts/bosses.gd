class_name Bosses
## The bosses. In Boss Fight one of them is drawn each round, and the adventure picks its own. What each attack does is in
## sim_boss.gd, the warnings on the floor are in boss_view.gd, and what they look like is in tank_view.gd.
##
## A boss attacks by itself, so it makes no difference whether a person or a bot drives it, and a guest needs no extra button.
## Online play sends positions in LIST, so add new bosses at the end and don't reorder.

## "text" is for the banner. "every" is the pause between attacks, "wind" the warning before one, "go" how long the attack lasts,
## all in seconds. "hp" and "spd" are on top of what Modes.BOSS does to any boss.
const LIST: Array[Dictionary] = [
	{"id": "king", "name": "King Cardboard", "text": "Slip through the gaps in his rings.", "every": 4.6, "wind": 0.8, "go": 0.9, "hp": 0.94, "spd": 1.0},
	{"id": "frost", "name": "Professor Frostbite", "text": "The big snowballs freeze you solid.", "every": 5.0, "wind": 0.9, "go": 0.0, "hp": 1.0, "spd": 1.0},
	{"id": "baron", "name": "Baron von Boom", "text": "Watch the floor. Rocks fall where you stand.", "every": 5.0, "wind": 0.7, "go": 1.1, "hp": 1.0, "spd": 1.0},
	{"id": "gnome", "name": "The Gnomefather", "text": "Run over his gnomes to break them.", "every": 6.0, "wind": 0.8, "go": 0.0, "hp": 0.92, "spd": 1.0},
	{"id": "bounce", "name": "Sir Bouncealot", "text": "Get out of the way before he lands.", "every": 5.4, "wind": 0.7, "go": 0.0, "hp": 0.72, "spd": 1.05},
	{"id": "pinwheel", "name": "Madame Pinwheel", "text": "Circle with her bolts, or hide behind a wall.", "every": 5.5, "wind": 0.9, "go": 2.4, "hp": 1.0, "spd": 1.0},
	{"id": "vacuum", "name": "Count Vacula", "text": "Hide behind a wall or drive away hard.", "every": 6.0, "wind": 0.8, "go": 1.9, "hp": 1.06, "spd": 1.0},
	{"id": "recycler", "name": "The Recycler", "text": "Knows every other boss's trick.", "every": 4.6, "wind": 0.8, "go": 0.0, "hp": 0.95, "spd": 1.0},
]
const TRICKS := 7            ## The first so many have an attack of their own. The Recycler borrows theirs.

const ANGRY := 0.5           ## Below this share of its health a boss attacks sooner, and harder.
const HURRY := 0.7           ## How much shorter the pauses get then.
const REACH := 420.0         ## Longest leap.
const THUD := 135.0          ## Reach of the shock when a boss lands from a leap.
const PULL := 560.0          ## How far away Count Vacula still pulls.
const BLAST := 190.0         ## Reach of his blast, from his middle.


## Position in LIST of a boss, or -1.
static func at(id: String) -> int:
	for i in LIST.size():
		if LIST[i].id == id:
			return i
	return -1


## Its entry in LIST. The first one if there is no such boss.
static func who(kind: int) -> Dictionary:
	return LIST[kind if kind >= 0 and kind < LIST.size() else 0]
