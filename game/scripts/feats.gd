class_name Feats
## The achievements. Each one watches a number in the player's record (scripts/record.gd) and is earned when it reaches `goal`.
## None of them makes a tank stronger. Some unlock something for the tank to wear: see "earn" in looks.gd.
##
## `stat` is a key in Record.COUNTS, or in Record.SETS, where it means how many different ones.
## `place` narrows "maps" down to the maps with that look in maps.gd.
## `foe` narrows "foes" down to one boss, by its id in bosses.gd. Beating it counts in the adventure and in Boss Fight.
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
	{"id": "hat_win", "name": "Finders Keepers", "text": "Win a round of Golden Hat.", "stat": "hat_rounds", "goal": 1},
	{"id": "hat_time", "name": "It Suits You", "text": "Wear the golden hat for five minutes in all.", "stat": "hat_seconds", "goal": 300},
	{"id": "hat_steal", "name": "Hats Off", "text": "Fizzle the golden hat's wearer 15 times.", "stat": "hat_kills", "goal": 15},
	{"id": "hat_one", "name": "Glued On", "text": "Win a round of Golden Hat without dropping it.", "stat": "hat_straight", "goal": 1},
	{"id": "hat_late", "name": "Not So Fast", "text": "Win Golden Hat when a rival needs three seconds or less.", "stat": "hat_late", "goal": 1},
	{"id": "gnomes", "name": "Gnome Man's Land", "text": "Plant 40 garden gnomes.", "stat": "gnomes", "goal": 40},
	{"id": "pan", "name": "Breakfast Is Served", "text": "Swat 40 bolts with a frying pan.", "stat": "pans", "goal": 40},
	{"id": "bubbles", "name": "Can't Stop Popping", "text": "Let your bubble soak up 40 hits.", "stat": "bubbles", "goal": 40},
	{"id": "vanish", "name": "Who Said That?", "text": "Vanish, then fizzle someone within three seconds.", "stat": "unseen", "goal": 1},
	{"id": "tastes", "name": "Try Anything Once", "text": "Pick 40 different upgrades.", "stat": "cards", "goal": 40},
	{"id": "two", "name": "Health and Safety", "text": "Own two fusions at once.", "stat": "double_fused", "goal": 1},
	{"id": "train", "name": "Right on Time", "text": "Finish someone off by knocking them under a train.", "stat": "trains", "goal": 1},
	{"id": "rail", "name": "All Aboard", "text": "Win a round on every railway map.", "stat": "maps", "place": "rail", "goal": 0},
	{"id": "space", "name": "One Small Hop", "text": "Win a round on every space map.", "stat": "maps", "place": "space", "goal": 0},
	{"id": "haunt", "name": "Not Even Scared", "text": "Win a round on every haunted map.", "stat": "maps", "place": "haunt", "goal": 0},
	{"id": "fair", "name": "Season Ticket", "text": "Win a round on every fairground map.", "stat": "maps", "place": "fair", "goal": 0},
	{"id": "quest1", "name": "Off You Go", "text": "Win a battle in the adventure.", "stat": "quest_battles", "goal": 1},
	{"id": "quest50", "name": "Seasoned Traveller", "text": "Win 50 battles in the adventure.", "stat": "quest_battles", "goal": 50},
	{"id": "quest_won", "name": "Happily Ever After", "text": "Finish the adventure.", "stat": "quest_won", "goal": 1},
	{"id": "quest_hard", "name": "The Hard Way", "text": "Finish the adventure on Hard.", "stat": "quest_hard", "goal": 1},
	{"id": "quest_hearts", "name": "Heart of Cardboard", "text": "Finish the adventure without losing a heart.", "stat": "quest_hearts", "goal": 1},
	{"id": "quest_clean", "name": "Was That the Boss?", "text": "Beat a boss in the adventure without losing any health.", "stat": "quest_clean", "goal": 1},
	{"id": "quest_bosses", "name": "Career Ladder", "text": "Beat 20 bosses in the adventure.", "stat": "quest_bosses", "goal": 20},
	{"id": "quest_event", "name": "What Could Go Wrong?", "text": "Stop for 10 surprises in the adventure.", "stat": "quest_events", "goal": 10},
	{"id": "quest_class", "name": "Career Change", "text": "Finish the adventure as two different classes.", "stat": "quest_classes", "goal": 2},
	{"id": "quest_worst", "name": "Glutton for Cardboard", "text": "Finish the adventure with all the extra trouble.", "stat": "quest_worst", "goal": 1},
	{"id": "foe_king", "name": "Flat-Packed", "text": "Beat King Cardboard in Boss Fight.", "stat": "foes", "foe": "king", "goal": 1},
	{"id": "foe_frost", "name": "Cold Shoulder", "text": "Beat Professor Frostbite.", "stat": "foes", "foe": "frost", "goal": 1},
	{"id": "foe_baron", "name": "Boom and Bust", "text": "Beat Baron von Boom.", "stat": "foes", "foe": "baron", "goal": 1},
	{"id": "foe_gnome", "name": "An Offer You Refused", "text": "Beat The Gnomefather.", "stat": "foes", "foe": "gnome", "goal": 1},
	{"id": "foe_bounce", "name": "Grounded", "text": "Beat Sir Bouncealot in Boss Fight.", "stat": "foes", "foe": "bounce", "goal": 1},
	{"id": "foe_pinwheel", "name": "Dizzy Spell", "text": "Beat Madame Pinwheel in Boss Fight.", "stat": "foes", "foe": "pinwheel", "goal": 1},
	{"id": "foe_vacuum", "name": "That Sucked", "text": "Beat Count Vacula.", "stat": "foes", "foe": "vacuum", "goal": 1},
	{"id": "foe_recycler", "name": "Bin Day", "text": "Beat The Recycler.", "stat": "foes", "foe": "recycler", "goal": 1},
	{"id": "regulars", "name": "Regulars", "text": "Finish matches with the same friend on five evenings.", "stat": "friend_evenings", "goal": 5},
	{"id": "arch", "name": "Arch-Rivals", "text": "Play 10 matches against the same friend.", "stat": "friend_matches", "goal": 10},
	{"id": "upset", "name": "Enough Is Enough", "text": "Beat a friend who won the last three against you.", "stat": "streaks_ended", "goal": 1},
	{"id": "duo", "name": "Better Together", "text": "Win five matches on a team with a friend.", "stat": "friend_with", "goal": 5},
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
		"maps": return maxi(1, maps(feat).size())
		_: return Cards.FUSIONS.size()


## The maps an achievement asks for. Never the practice room, or one that a host has to switch on.
static func maps(feat: Dictionary) -> Array:
	return Maps.fitting(2).filter(func(m): return not Maps.spare(m) and (not feat.has("place") or Maps.LIST[m].get("place", "") == feat.place))
