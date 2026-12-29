class_name Quest
## The solo adventure's data: five chapters, who waits in them, and every number that sets the difficulty.
## quest_sim.gd plays it. Nothing here draws anything.
##
## A run is a path of stops. Each chapter is a list of columns, and each column a list of stops to choose from:
##   fight      one to three tanks. Won: an upgrade.
##   tough      one strong tank. Won: an upgrade and a treasure.
##   contest    two tanks that keep coming back, and a goal: whoever gets there first wins. Won: a special upgrade.
##   rest       a heart back, or an upgrade if none is missing
##   treasure   a treasure, without a fight
##   event      a surprise with something to choose, see surprises.gd
##   boss       ends the chapter. Won: a treasure, a heart, and a house rule for the next chapter.
## Lose a battle and you lose a heart, pick an upgrade as losers do, and try again. No hearts left: the run is over.

## "place" is a look from maps.gd, "boss" an id in Bosses.LIST, and "other" one that may wait there instead after a player's first run. "foes" are the ordinary enemies: a name of at most 12 letters
## and the cards they collect, the most typical first.
const CHAPTERS: Array[Dictionary] = [
	{"name": "The Craft Table", "place": "craft", "boss": "gnome", "other": "king", "foes": [
		{"name": "Snippy", "cards": ["rapid", "wheels", "bouncy", "twin", "lap", "stutter"]},
		{"name": "Gluestick", "cards": ["glue", "frost", "plate", "sticky", "hat", "shrub"]},
		{"name": "Crayonella", "cards": ["bouncy", "split", "grow", "wiggle", "hat", "dice"]},
		{"name": "Paperclip", "cards": ["homing", "tiny", "rear", "kick", "side", "rocket"]}]},
	{"name": "The Toy Railway", "place": "rail", "boss": "baron", "other": "bounce", "foes": [
		{"name": "Choo Choo", "cards": ["ram", "plate", "wheels", "hook", "shove", "shrub", "panic"]},
		{"name": "Ticket Tina", "cards": ["rapid", "twin", "fumble", "hat", "stutter", "wheels", "lap"]},
		{"name": "Coal Cole", "cards": ["boom", "itch", "plate", "mines", "popper", "rocket", "kick"]},
		{"name": "Whistler", "cards": ["shove", "homing", "rear", "boomer", "bouncy", "hat", "side"]}]},
	{"name": "Outer Space", "place": "space", "boss": "frost", "other": "king", "foes": [
		{"name": "Zorp", "cards": ["homing", "grow", "wiggle", "bubble", "ghost", "hat", "frost", "tiny"]},
		{"name": "Comet Carl", "cards": ["boomer", "rocket", "wheels", "shove", "cannon", "rapid", "lap", "jumpy"]},
		{"name": "Major Tim", "cards": ["charge", "bubble", "chair", "plate", "bouncy", "hat", "shrub", "kick"]},
		{"name": "Rockelle", "cards": ["rocks", "plate", "echo", "shove", "popper", "hat", "itch", "wheels"]}]},
	{"name": "The Haunted House", "place": "haunt", "boss": "vacuum", "other": "pinwheel", "foes": [
		{"name": "Boo-ris", "cards": ["ghost", "vanish", "vamp", "wheels", "homing", "grow", "hat", "jumpy", "tiny"]},
		{"name": "Mummy Dust", "cards": ["plate", "itch", "frost", "shrub", "spare", "hat", "shove", "chair", "plate"]},
		{"name": "Cackles", "cards": ["split", "muddle", "owl", "hat", "bouncy", "rapid", "wiggle", "rocket", "fumble"]},
		{"name": "Jack O.", "cards": ["boom", "sticky", "plate", "mines", "popper", "hat", "itch", "wheels", "shrub"]}]},
	{"name": "The Fun Fair", "place": "fair", "boss": "recycler", "foes": [
		{"name": "Popcorn Pat", "cards": ["popper", "split", "rapid", "bouncy", "cannon", "hat", "twin", "wheels", "jumpy", "shrub"]},
		{"name": "Bumper Bea", "cards": ["ram", "plate", "wheels", "shove", "vamp", "hook", "rocket", "shrub", "kick", "panic"]},
		{"name": "Ringmaster", "cards": ["boomer", "twin", "side", "rear", "homing", "hat", "bouncy", "grow", "echo", "shrub"]},
		{"name": "Candyfloss", "cards": ["bubble", "puff", "sticky", "frost", "quill", "jumpy", "shrub", "hat", "dice", "plate"]}]},
]

# --- difficulty: every number is below ---

## By how good the player set the bots, like SimBots.SKILLS: hearts, what all enemies' health and damage is multiplied by, and how
## many positions in SKILLS they are better.
const LEVELS: Array[Dictionary] = [
	{"hearts": 5, "hp": 0.8, "dmg": 0.62, "skill": -1},
	{"hearts": 3, "hp": 1.0, "dmg": 0.8, "skill": 0},
	{"hearts": 3, "hp": 1.2, "dmg": 1.15, "skill": 1},
]
## One line per chapter. For each kind of battle: health and damage compared with an ordinary tank, how many cards, and how good
## the bot is (a position in SimBots.SKILLS). A boss's health is on top of what makes it a boss, see Modes.BOSS. "helpers" fight at its side.
## By chapter 4 the player has a dozen cards and half a dozen treasures, so these numbers climb steeply. Health decides how long a
## battle lasts, damage how hard it is: tests/balance/trip_tune.py finds the damage. Bosses hit softer because their attacks don't.
const STAGES: Array[Dictionary] = [
	{"fight": {"hp": 0.8, "dmg": 0.8, "cards": 0, "skill": 0}, "tough": {"hp": 1.4, "dmg": 0.6, "cards": 2, "skill": 0},
		"boss": {"hp": 3.2, "dmg": 0.25, "cards": 0, "skill": 0, "helpers": 0}},
	{"fight": {"hp": 1.1, "dmg": 0.7, "cards": 1, "skill": 1}, "tough": {"hp": 2.0, "dmg": 0.4, "cards": 3, "skill": 1},
		"boss": {"hp": 4.5, "dmg": 0.36, "cards": 0, "skill": 1, "helpers": 0}},
	{"fight": {"hp": 1.7, "dmg": 1.1, "cards": 2, "skill": 1}, "tough": {"hp": 3.0, "dmg": 0.8, "cards": 4, "skill": 1},
		"boss": {"hp": 7.0, "dmg": 0.42, "cards": 1, "skill": 1, "helpers": 0}},
	{"fight": {"hp": 2.4, "dmg": 1.7, "cards": 4, "skill": 1}, "tough": {"hp": 4.5, "dmg": 1.4, "cards": 5, "skill": 1},
		"boss": {"hp": 7.0, "dmg": 0.4, "cards": 1, "skill": 1, "helpers": 1}},
	{"fight": {"hp": 3.0, "dmg": 1.8, "cards": 5, "skill": 1}, "tough": {"hp": 5.5, "dmg": 1.5, "cards": 6, "skill": 1},
		"boss": {"hp": 9.0, "dmg": 0.88, "cards": 2, "skill": 1, "helpers": 1}},
]
## Several at once are each weaker: by how many there are.
const GROUPS := {1: {"hp": 1.0, "dmg": 1.0}, 2: {"hp": 0.6, "dmg": 0.75}, 3: {"hp": 0.4, "dmg": 0.6}}
## How likely an ordinary fight is against one, two or three, by chapter.
const CROWD: Array[Array] = [[0.7, 0.3, 0.0], [0.5, 0.4, 0.1], [0.4, 0.4, 0.2], [0.35, 0.4, 0.25], [0.3, 0.4, 0.3]]
const HELPER := {"hp": 0.35, "dmg": 0.5}
const TIRED := 0.88          ## Enemies' health, each time you try the same stop again.
const LONG := 30.0           ## Seconds of fighting until a boss gets tired, so that no build has to chip away at one for a minute.
const WEARY := 0.04          ## How much more it is hurt for every second after that.
const ALONE := 1.5           ## How much harder a castle's shield hits a lone foe: it has nobody to bounce on to.
const HEART_AFTER_BOSS := 1
const WEAK := 0.75           ## The next enemies' health, after some surprises.
const STRONG := 1.3
## The bosses that may stand in for the usual ones, compared with those. Only here: Boss Fight has its own numbers in bosses.gd.
const OTHERS := {"king": {"hp": 1.0, "dmg": 1.0}, "bounce": {"hp": 0.8, "dmg": 1.0}, "pinwheel": {"hp": 0.8, "dmg": 1.0}}
## Rivals who are harder or easier than their neighbours, by what their health and damage are multiplied by.
const RIVALS := {"abra": {"hp": 0.7, "dmg": 0.65}, "merlinish": {"hp": 1.0, "dmg": 0.85}}
const CLASSY := 3            ## From this chapter on, counting from 0, rivals who like a class have it.
## The map of each chapter's contest, one with a "win" in maps.gd. The first chapter has none.
const CONTESTS: Array[String] = ["", "Double Track", "Asteroid Belt", "Grave Goods", "High Striker"]
const CONTEST := {"hp": [0.55, 0.55, 0.55, 0.55, 0.35], "dmg": [0.35, 0.3, 0.3, 0.35, 0.2]}  ## Its tanks, compared with an ordinary fight, and how hard they hit in each chapter: racing them should decide it, not surviving them.
const BELLS := 0.35          ## How much a bell counts for them: two wands ring it twice as often as one.
const BACK := 5.0            ## Seconds until a fizzled tank is back in a contest,
const BACK_HP := 0.6         ## and with how much of its health.
## How likely an ordinary fight after the first chapter has a twist, and which there may be: the others are about the scores of a match.
const TWISTY := 0.35
const TWISTS: Array[String] = ["back", "table", "cold", "again"]
const RECYCLED := 2          ## How many of the player's upgrades the last boss copies at half health.

## Extra trouble for those who have finished a run. Each step has everything before it too, and finishing with it opens the next one.
## What they do is in quest_sim.gd, by their position here plus one: see QuestSim.trouble().
const TROUBLE: Array[Dictionary] = [
	{"name": "Homework", "text": "Every enemy brings one more upgrade."},
	{"name": "House Rules", "text": "The first chapter has a house rule too."},
	{"name": "Bad Mood", "text": "Bosses are angry from the start."},
	{"name": "No Nurse", "text": "Only every second boss mends a heart."},
	{"name": "Thin Cardboard", "text": "You start with a heart missing."},
]

## House rules that make no sense with everybody against one player.
const NO_RULES: Array[String] = ["sore", "grab"]
const SAVED := "user://quest.save"


## The stops of a whole run: chapters of columns of choices. There is always a way with a fight and one without.
## The first chapter is short and has no surprises, and the second always has one, so everybody meets them.
static func path() -> Array:
	var out := []
	for i in CHAPTERS.size():
		var quiet := ["rest", "treasure"]
		quiet.shuffle()
		var columns := [["fight"] if i == 0 else ["fight", "contest"]]
		if i > 0:
			columns.append(["fight", "event"] if i == 1 or randf() < 0.5 else ["fight", ["tough", quiet[1]].pick_random()])
		columns.append(["tough", quiet[0]])
		if i > 1 and not columns[1].has("event"):
			columns[2].append("event")
		for c in columns:
			c.shuffle()
		columns.append(["boss"])
		out.append(columns)
	return out


## Who waits at the end of each chapter, as ids. The first run has the usual ones, later runs mix them. Nobody comes twice.
static func bosses(mixed: bool) -> Array:
	var out := []
	for c in CHAPTERS:
		out.append(c.other if mixed and c.has("other") and not out.has(c.other) and randf() < 0.5 else c.boss)
	return out


## How many tanks wait at an ordinary fight.
static func crowd(chapter: int) -> int:
	var at := randf()
	for i in 3:
		at -= CROWD[chapter][i]
		if at < 0.0:
			return i + 1
	return 1


## How near a lost battle was, in words.
static func close_call(left: float) -> String:
	var share := maxi(1, roundi(left * 100.0))
	return ("had only %d%% health left" if share <= 25 else "had %d%% health left") % share


# --- the saved run ---

static func save(run: Dictionary) -> void:
	var f := FileAccess.open(SAVED + ".new", FileAccess.WRITE)
	if not f:
		return
	var ok := f.store_var(run)
	f.close()
	if ok:  # a crash while writing must not cost the last good copy
		DirAccess.rename_absolute(SAVED + ".new", SAVED)


## The run to go on with, or {}.
static func saved() -> Dictionary:
	var f := FileAccess.open(SAVED, FileAccess.READ)
	var run: Variant = f.get_var() if f and f.get_length() > 0 else null
	return run if QuestSim.fits(run) else {}


static func forget() -> void:
	DirAccess.remove_absolute(SAVED)
