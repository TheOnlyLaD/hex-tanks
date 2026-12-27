class_name Feats
## The achievements. Each one watches a number in the player's record (scripts/record.gd) and is earned when it reaches `goal`.
## None of them makes a tank stronger. Some unlock a hat or a wand tip: see "earn" in looks.gd.
##
## `stat` is a key in Record.COUNTS, or in Record.SETS, where it means how many different ones.
## The record keeps earned ones by id, so the order here can change but an id can't.

const LIST: Array[Dictionary] = [
	{"id": "win1", "name": "Beginner's Luck", "text": "Win a match.", "stat": "wins", "goal": 1},
	{"id": "win10", "name": "Not Luck Anymore", "text": "Win 10 matches.", "stat": "wins", "goal": 10},
	{"id": "win50", "name": "Archwizard", "text": "Win 50 matches.", "stat": "wins", "goal": 50},
	{"id": "friend1", "name": "Sorry, Friend", "text": "Win an online match against another person.", "stat": "wins_people", "goal": 1},
	{"id": "friend20", "name": "Still Friends?", "text": "Win 20 online matches against other people.", "stat": "wins_people", "goal": 20},
	{"id": "modes", "name": "Well Rounded", "text": "Win a match in every mode.", "stat": "modes", "goal": 0},
	{"id": "sweep", "name": "No Points for You", "text": "Win a match while nobody else scores.", "stat": "sweeps", "goal": 1},
	{"id": "behind", "name": "Never in Doubt", "text": "Win a match after being two behind.", "stat": "comebacks", "goal": 1},
	{"id": "kills25", "name": "Wand Safety", "text": "Fizzle 25 wizards.", "stat": "kills", "goal": 25},
	{"id": "kills250", "name": "Hat Hoarder", "text": "Fizzle 250 wizards.", "stat": "kills", "goal": 250},
	{"id": "triple", "name": "Hat Trick", "text": "Fizzle three wizards in one round.", "stat": "triples", "goal": 1},
	{"id": "nemesis", "name": "It's Personal", "text": "Fizzle the same wizard five times in one match.", "stat": "nemeses", "goal": 1},
	{"id": "gap", "name": "Mind the Gap", "text": "Finish someone off by knocking them into a gap.", "stat": "gaps", "goal": 1},
	{"id": "last", "name": "The Last Word", "text": "Fizzle someone after you have fizzled out yourself.", "stat": "last_words", "goal": 1},
	{"id": "called", "name": "Called It", "text": "Taunt, then fizzle someone within three seconds.", "stat": "called", "goal": 1},
	{"id": "clean", "name": "Not a Scratch", "text": "Win a round without losing any health.", "stat": "clean", "goal": 1},
	{"id": "thread", "name": "By a Thread", "text": "Win a round with 10 health or less.", "stat": "close", "goal": 1},
	{"id": "streak", "name": "On a Roll", "text": "Win five rounds in a row.", "stat": "best_streak", "goal": 5},
	{"id": "spare", "name": "Plan B", "text": "Win a round with your spare wizard.", "stat": "spares", "goal": 1},
	{"id": "slayer", "name": "Giant Slayer", "text": "Land the final hit on the boss.", "stat": "bosses", "goal": 1},
	{"id": "boss", "name": "Management Material", "text": "Win a round as the boss.", "stat": "boss_rounds", "goal": 1},
	{"id": "ward", "name": "No, You Have It", "text": "Send back 50 bolts.", "stat": "reflects", "goal": 50},
	{"id": "hops", "name": "Frequent Flyer", "text": "Hop 500 times.", "stat": "hops", "goal": 500},
	{"id": "snacks", "name": "Crumbs Everywhere", "text": "Eat 10 sandwiches.", "stat": "snacks", "goal": 10},
	{"id": "fuse1", "name": "It Was Like That", "text": "Fuse two cards.", "stat": "fusions", "goal": 1},
	{"id": "fuse10", "name": "Mad Science", "text": "Discover 10 different fusions.", "stat": "fusions", "goal": 10},
	{"id": "fuse_all", "name": "Terrible Genius", "text": "Discover every fusion.", "stat": "fusions", "goal": 0},
	{"id": "rules", "name": "Lawmaker", "text": "Choose 12 different house rules.", "stat": "rules", "goal": 12},
	{"id": "maps", "name": "World Tour", "text": "Win a round on every map.", "stat": "maps", "goal": 0},
]


static func at(id: String) -> int:
	for i in LIST.size():
		if LIST[i].id == id:
			return i
	return -1


## A goal of 0 means all there are, however many cards, maps or modes the game has by now.
static func goal(feat: Dictionary) -> int:
	if feat.goal > 0:
		return feat.goal
	match feat.stat:
		"modes": return Modes.LIST.size()
		"maps": return Maps.fitting(2).size()  # without the practice room
		_: return Cards.FUSIONS.size()
