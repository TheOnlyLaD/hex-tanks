class_name Why
## What finished a tank off. sim_harm.gd is told with every hit, and sends it as Ev.WHY just before Ev.DIE. Online play sends the
## number: add new ones at the end of the enum, and give each a line in LIST. How they look is in knock_show.gd.
##
## A cause can carry the fusion that did it: use with(), and split it again with cause() and fusion().

enum { BOLT, BOUNCE, BACK, BOOM, POTION, METEOR, POTATO, RAM, STOMP, WARD, GAP, TRAIN, LAVA, HOLE, FIRE, QUAKE,
	BOULDER, SWING, RABBIT, SHIELD, HAUNT, SOUL, POPPED, FLOWER, BASS, WAVE,
	ITCH, PAIN, ZAP, CRUMBS, PARCEL, CRATE, BLOOD, SLAM, KEG, GUN, SHARK, BONK,
	WAGON, CROSSED, SURGE, TORPEDO, KRAKEN, CUCKOO, TIME }

enum Look { PLAIN, PING, FLAT, FALL, BURN, BANG, ICE, GHOST, STAGE }  ## Nine ways to go, see knock_show.gd.

const FEW := 64  ## Causes fit below this, and a fusion's number goes on top.

## [how it looks, the word at the end of a round, with someone who did it: who and whom, without: whom]. An empty text means the usual one.
const LIST := {
	BOLT: [Look.PLAIN, "", "", ""],
	BOUNCE: [Look.PING, "Ricochet!", "%s bounced one off a wall into %s", "%s was hit by their own bounce"],
	BACK: [Look.PING, "Return to sender!", "%s sent it back to %s", ""],
	BOOM: [Look.BANG, "Kaboom!", "%s blew up %s", "%s blew up"],
	POTION: [Look.BANG, "Watch your step!", "%s's potion got %s", "%s drove over a potion"],
	METEOR: [Look.BANG, "Incoming!", "%s dropped a rock on %s", "A rock landed on %s"],
	POTATO: [Look.BANG, "Hot potion!", "%s passed the hot potion to %s", "%s kept the hot potion"],
	RAM: [Look.FLAT, "Flattened!", "%s ran over %s", ""],
	STOMP: [Look.FLAT, "Stomped!", "%s landed on %s", ""],
	WARD: [Look.STAGE, "Get back!", "%s's ward got %s", ""],
	GAP: [Look.FALL, "Mind the gap!", "%s knocked %s into a gap", "%s fell in"],
	TRAIN: [Look.FLAT, "All aboard!", "%s put %s in front of a train", "%s was hit by a train"],
	LAVA: [Look.BURN, "Too hot!", "%s left %s in the lava", "%s stayed in the lava"],
	HOLE: [Look.FALL, "Down it goes!", "%s fed %s to the hole", "The hole got %s"],
	FIRE: [Look.BURN, "Burned!", "%s's fire got %s", ""],
	QUAKE: [Look.FLAT, "Shaken!", "", "The earthquake got %s"],
	BOULDER: [Look.FLAT, "Rock solid!", "%s threw a boulder at %s", ""],
	SWING: [Look.FLAT, "Wrecked!", "%s's wrecking ball got %s", ""],
	RABBIT: [Look.STAGE, "Ta-da!", "%s's rabbit got %s", ""],
	SHIELD: [Look.FLAT, "Shielded!", "%s's shield got %s", ""],
	HAUNT: [Look.GHOST, "Boo!", "%s haunted %s", ""],
	SOUL: [Look.GHOST, "Boo!", "%s's ghosts got %s", ""],
	POPPED: [Look.GHOST, "Rest in peace!", "%s popped %s's ghost", "%s didn't come back"],
	FLOWER: [Look.STAGE, "Flower power!", "%s's flowers got %s", ""],
	BASS: [Look.STAGE, "Bass drop!", "%s dropped the bass on %s", ""],
	WAVE: [Look.STAGE, "Encore!", "%s played %s off the stage", ""],
	ITCH: [Look.STAGE, "Itchy!", "%s's itch got %s", ""],
	PAIN: [Look.STAGE, "Ouch, too!", "%s shared the pain with %s", ""],
	ZAP: [Look.STAGE, "Zapped!", "%s's cable got %s", ""],
	CRUMBS: [Look.PLAIN, "", "", ""],
	PARCEL: [Look.BANG, "Special delivery!", "%s's parcel got %s", "%s's parcel burst"],
	CRATE: [Look.FLAT, "Heavy!", "%s dropped a crate on %s", ""],
	BLOOD: [Look.PLAIN, "", "", ""],
	SLAM: [Look.FLAT, "Squashed!", "%s squashed %s", ""],
	KEG: [Look.BANG, "Rolled out the barrel!", "%s blew up a keg next to %s", "A keg got %s"],
	GUN: [Look.BANG, "Fire!", "%s fired the cannon at %s", "The cannon got %s"],
	SHARK: [Look.FLAT, "Chomp!", "%s's shark got %s", ""],
	BONK: [Look.FLAT, "Bonk!", "%s hit %s with a frying pan", ""],
	WAGON: [Look.BANG, "Mind the wagon!", "%s's wagon got %s", ""],
	SURGE: [Look.STAGE, "Up periscope!", "%s came up under %s", ""],
	TORPEDO: [Look.BANG, "Torpedo!", "%s sank %s", ""],
	KRAKEN: [Look.STAGE, "Kraken!", "%s's kraken got %s", ""],
	CUCKOO: [Look.STAGE, "Cuckoo!", "%s's cuckoo pecked %s", ""],
	TIME: [Look.BANG, "Time's up!", "%s's time bomb got %s", ""],
	CROSSED: [Look.FLAT, "End of the line!", "%s's train ran into %s", ""],
}

static var _by_name := {}


## The cause with the fusion of that name on top.
static func with(why: int, fusion_name: String) -> int:
	if _by_name.is_empty():
		for i in Cards.FUSIONS.size():
			_by_name[Cards.FUSIONS[i].name] = i
	return why % FEW + FEW * (_by_name.get(fusion_name, -1) + 1)


static func cause(why: int) -> int:
	return why % FEW


## The number in Cards.FUSIONS, or -1.
static func fusion(why: int) -> int:
	return why / FEW - 1


## How a knockout looks. A fusion that freezes always ends in ice.
static func look(why: int) -> Look:
	var f := fusion(why)
	if f >= 0 and f < Cards.FUSIONS.size() and Cards.FUSIONS[f].name in ["Snow Globe", "Freezer Burn"]:
		return Look.ICE
	return LIST.get(cause(why), LIST[BOLT])[0]


## The words above a knockout. `by` is empty if nobody did it.
static func words(why: int, gone: String, by: String) -> String:
	var out := _words(why, gone, by)
	if out.begins_with("You's "):  # what a player without a name is called
		out = "Your" + out.substr(5)
	return out.replace(" You's ", " your ")


static func _words(why: int, gone: String, by: String) -> String:
	var f := fusion(why)
	if by and f >= 0 and f < Cards.FUSIONS.size():
		return "%s got %s with %s" % [by, gone, Cards.FUSIONS[f].name]
	var line: Array = LIST.get(cause(why), LIST[BOLT])
	if by:
		return (line[2] if line[2] else "%s fizzled %s") % [by, gone]
	return (line[3] if line[3] else "%s fizzled out") % gone


## The big word when a knockout ends the round, or nothing after an ordinary bolt.
static func stamp(why: int) -> String:
	var f := fusion(why)
	if f >= 0 and f < Cards.FUSIONS.size():
		return Cards.FUSIONS[f].name + "!"
	return LIST.get(cause(why), LIST[BOLT])[1]
