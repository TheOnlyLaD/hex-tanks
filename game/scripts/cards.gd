class_name Cards
## Every card, fusion, taunt and award. This is the file to edit for balance.
##
## A card changes a tank's stats with "add" (adds), "mul" (multiplies) and "set" (replaces).
## The stats themselves are listed in BASE. Rules without stats are looked up by id in sim.gd.
## Online play sends positions in these lists, so add new entries at the end and don't reorder.
## "once" means a player is never offered a second copy. "min" is the fewest players a rule makes sense with.

## Modelled on ROUNDS: nearly every upgrade gives something and costs something, in small steps, and builds come from
## stacking. The text says only what the card does; Cards.lines() turns its numbers into the plus and minus lines.
## "tier" is how rare it is, see TIERS.

const BASE := {
	"hp": 120.0, "spd": 215.0, "r": 20.0,           # health, speed, size
	"dmg": 26.0, "rate": 0.44, "bs": 520.0,         # bolt damage, seconds between casts, bolt speed
	"br": 6.5, "life": 1.5, "bounce": 1, "n": 1, "spread": 0.02,
	"split": 0, "fan": 3, "homing": 0.0, "boom": 0.0, "grow": 0, "grow_rate": 13.0, "max_r": 24.0,
	"vamp": 0.0, "slow": 0.0, "ret": 0, "bless": 0, "ghost": 0, "kb": 110.0,
	"rear": 0, "side": 0, "ram": 0.0, "mine": 0, "regen": 0.0, "quill": 0, "lives": 0,
	"ward_cd": 3.2, "hop_cd": 2.4, "hop_v": 480.0, "stomp": 14.0,
	# switched on by fusions
	"orbit": 0, "freeze": 0, "drain": 0, "pinball": 0, "soup": 0, "disco": 0, "cactus": 0, "council": 0, "unholy": 0, "cooker": 0,
	# spells: pull per hit, echoes per cast, stuck bolts and how long they wait, damage per half second, best charge and its size
	"hook": 0.0, "echo": 0, "sticky": 0, "stick_n": 6, "stick_t": 6.0, "itch": 0.0, "charge": 0.0, "charge_r": 1.9,
	"trade": 0, "wiggle": 0.0, "hungry": 0, "steer": 0.0,
	# parts
	"magnet": 0.0, "owl": 0, "glue": 0, "cannon": 0, "mirror": 0, "panic": 0.0, "popper": 0, "decoy": 0,
	# rules
	"flip": 0,
	# switched on by the newer fusions
	"scorpion": 0, "itch_deep": 0, "trade_bomb": 0, "snake": 0, "buffet": 0, "policy": 0, "burn": 0, "finale": 0, "trojan": 0,
}

const LIST: Array[Dictionary] = [
	# Spells: change your bolt.
	{"id": "split", "kind": "spell", "tier": "uncommon", "name": "Split Decision", "text": "Your bolt splits into three in mid-air.", "add": {"split": 1}, "mul": {"rate": 1.1}},
	{"id": "bouncy", "kind": "spell", "tier": "common", "name": "Rubber Magic", "text": "Your bolts bounce off more walls.", "add": {"bounce": 2, "life": 0.4}, "mul": {"dmg": 1.14, "ward_cd": 1.08}},
	{"id": "twin", "kind": "spell", "tier": "uncommon", "name": "Double Vision", "text": "Cast one extra bolt.", "add": {"n": 1}, "mul": {"dmg": 0.74, "rate": 1.08}},
	{"id": "homing", "kind": "spell", "tier": "uncommon", "name": "Nosy Bolts", "text": "Your bolts bend toward the nearest tank.", "add": {"homing": 0.8}, "mul": {"dmg": 0.82}},
	{"id": "boom", "kind": "spell", "tier": "uncommon", "name": "Extra Fireball", "text": "Your bolts explode. Stand back, it hurts you too.", "add": {"boom": 60.0}, "mul": {"rate": 1.18}},
	{"id": "grow", "kind": "spell", "tier": "uncommon", "name": "Growth Spurt", "text": "Your bolts swell as they fly and hit harder from far away.", "add": {"grow": 1}, "mul": {"rate": 1.2, "dmg": 0.94}},
	{"id": "vamp", "kind": "spell", "tier": "uncommon", "name": "Borrowed Blood", "text": "Your hits heal you.", "add": {"vamp": 0.25}, "mul": {"dmg": 0.95}},
	{"id": "rapid", "kind": "spell", "tier": "common", "name": "Chili Wand", "text": "A hotter wand with a shakier aim.", "add": {"spread": 0.07}, "mul": {"rate": 0.74, "dmg": 0.88}},
	{"id": "frost", "kind": "spell", "tier": "common", "name": "Cold Shoulder", "text": "Your hits slow a tank to a crawl.", "add": {"slow": 1.0}, "mul": {"rate": 1.08}},
	{"id": "boomer", "kind": "spell", "tier": "common", "name": "Boomerang Hex", "text": "Bolts fly home, hitting harder. Catch one to recast.", "add": {"ret": 1}, "mul": {"bs": 1.2, "dmg": 1.05, "ward_cd": 1.08}},
	{"id": "bless", "kind": "spell", "tier": "uncommon", "name": "Bless You", "text": "One cast in four heals whoever it hits.", "mul": {"dmg": 1.8}, "set": {"bless": 1}, "once": true},
	{"id": "ghost", "kind": "spell", "tier": "rare", "name": "Ghost Bolt", "text": "Your bolts drift straight through walls.", "mul": {"bs": 0.85}, "set": {"ghost": 1}, "once": true},
	{"id": "shove", "kind": "spell", "tier": "common", "name": "Rude Wind", "text": "Your hits launch tanks across the arena.", "add": {"kb": 520.0}, "mul": {"dmg": 1.12, "rate": 1.05}},
	# Parts: bolt onto your tank and never come off.
	{"id": "plate", "kind": "part", "tier": "common", "name": "Oven Doors", "text": "Two old oven doors, bolted on.", "add": {"hp": 17.0}, "mul": {"spd": 0.93}},
	{"id": "rear", "kind": "part", "tier": "common", "name": "Back-Up Wand", "text": "Every cast also fires backward.", "add": {"rear": 1}, "mul": {"rate": 1.05}},
	{"id": "side", "kind": "part", "tier": "uncommon", "name": "Side Wands", "text": "Every cast also fires left and right.", "add": {"side": 1}, "mul": {"rate": 1.12}},
	{"id": "wheels", "kind": "part", "tier": "common", "name": "Monster Wheels", "text": "Big wheels, thin floor.", "add": {"hp": -5.0}, "mul": {"spd": 1.18}},
	{"id": "ram", "kind": "part", "tier": "uncommon", "name": "Battering Ram", "text": "Drive into tanks to hurt them. Bolts to your front do less.", "add": {"ram": 50.0, "hp": 6.0}, "mul": {"spd": 1.12, "bs": 0.95}},
	{"id": "hat", "kind": "part", "tier": "common", "name": "Second Hat", "text": "A hat on your hat. Hats stack.", "mul": {"ward_cd": 0.78, "dmg": 0.98}},
	{"id": "rocket", "kind": "part", "tier": "common", "name": "Rocket Exhaust", "text": "Whoosh.", "add": {"hp": -8.0}, "mul": {"hop_cd": 0.7, "hop_v": 1.12}},
	{"id": "mines", "kind": "part", "tier": "uncommon", "name": "Leaky Cauldron", "text": "You drop an exploding potion every few seconds.", "add": {"mine": 1}, "mul": {"spd": 0.97}},
	{"id": "tiny", "kind": "part", "tier": "common", "name": "Toy Chassis", "text": "Your tank shrinks.", "add": {"hp": -14.0}, "mul": {"r": 0.82, "spd": 1.05}},
	{"id": "shrub", "kind": "part", "tier": "common", "name": "Healing Shrub", "text": "Slowly regrow health.", "add": {"regen": 2.6}, "mul": {"spd": 0.96}},
	{"id": "quill", "kind": "part", "tier": "uncommon", "name": "Porcupine Crate", "text": "When you are hit, bolts burst out of you.", "add": {"quill": 7}, "mul": {"spd": 0.95}},
	{"id": "spare", "kind": "part", "tier": "rare", "name": "Spare Wizard", "text": "Come back once per round with 25 health.", "add": {"lives": 1, "hp": -12.0}},
	# House rules: change the game for everybody.
	{"id": "ice", "kind": "rule", "name": "The Floor Is Ice", "text": "Everybody slides."},
	{"id": "return", "kind": "rule", "name": "Bolts Come Back", "text": "A bolt that misses returns to whoever cast it."},
	{"id": "rubber", "kind": "rule", "name": "Rubber Walls", "text": "All bolts bounce three more times.", "add": {"bounce": 3, "life": 0.6}},
	{"id": "slowmo", "kind": "rule", "name": "Lazy Bolts", "text": "All bolts fly at half speed and last far longer.", "mul": {"bs": 0.5, "life": 2.4}},
	{"id": "big", "kind": "rule", "name": "Everyone Is Huge", "text": "All tanks are 40% bigger.", "mul": {"r": 1.4}},
	{"id": "fog", "kind": "rule", "name": "Lights Out", "text": "You can only see close to your own tank."},
	{"id": "wrap", "kind": "rule", "name": "No Edges", "text": "Leave one side, come in on the other."},
	{"id": "crumble", "kind": "rule", "name": "Cheap Walls", "text": "Bolts smash the walls to bits."},
	{"id": "meteor", "kind": "rule", "name": "Meteor Shower", "text": "Rocks fall from the sky. Watch the shadows."},
	{"id": "burst", "kind": "rule", "name": "Loud Goodbyes", "text": "Tanks explode into bolts when they die."},
	{"id": "lava", "kind": "rule", "name": "Closing Time", "text": "Lava creeps in from the start of every round."},
	{"id": "hole", "kind": "rule", "name": "Hungry Hole", "text": "A hole in the middle pulls in tanks and bolts."},
	{"id": "swap", "kind": "rule", "name": "Musical Tanks", "text": "Everyone swaps places every seven seconds."},
	{"id": "recoil", "kind": "rule", "name": "Big Recoil", "text": "Casting throws you backward."},
	{"id": "brakes", "kind": "rule", "name": "No Brakes", "text": "Nobody can stop driving."},
	# --- second set. Kinds are mixed from here on, because the order can't change. ---
	{"id": "hook", "kind": "spell", "tier": "uncommon", "name": "Fishing Spell", "text": "Your hits yank tanks toward you.", "mul": {"dmg": 1.2, "bs": 0.95}, "set": {"hook": 1300.0}, "once": true},
	{"id": "echo", "kind": "spell", "tier": "uncommon", "name": "Deja Vu", "text": "Every cast happens again a moment later, from the same spot, at half strength.", "add": {"echo": 1}, "mul": {"rate": 1.17}},
	{"id": "sticky", "kind": "spell", "tier": "uncommon", "name": "Chewing Gum Hex", "text": "Your bolts stick where they land, then leap at whoever comes near.", "add": {"bounce": -1}, "mul": {"rate": 1.12}, "set": {"sticky": 1}, "once": true},
	{"id": "itch", "kind": "spell", "tier": "common", "name": "Itchy Curse", "text": "Your hits keep hurting for three seconds. A hop shakes it off.", "add": {"itch": 2.2}, "mul": {"dmg": 0.92}},
	{"id": "charge", "kind": "spell", "tier": "uncommon", "name": "Wind-Up Spell", "text": "Hold your fire for two seconds and the next cast is enormous.", "mul": {"rate": 1.08}, "set": {"charge": 3.5}, "once": true},
	{"id": "trade", "kind": "spell", "tier": "rare", "name": "Swapsies", "text": "Hit a tank and you two swap places.", "add": {"hp": 18.0}, "mul": {"bs": 1.1, "rate": 1.05}, "set": {"trade": 1}, "once": true},
	{"id": "wiggle", "kind": "spell", "tier": "common", "name": "Dizzy Bolts", "text": "Your bolts snake through the air.", "mul": {"dmg": 1.18, "bs": 0.94}, "set": {"wiggle": 0.6}, "once": true},
	{"id": "hungry", "kind": "spell", "tier": "rare", "name": "Hungry Bolts", "text": "Each bolt can eat one enemy bolt and grow.", "mul": {"dmg": 0.8}, "set": {"hungry": 1}, "once": true},
	{"id": "steer", "kind": "spell", "tier": "rare", "name": "Back-Seat Driver", "text": "Your bolts keep turning toward wherever you aim.", "add": {"life": 0.4}, "mul": {"bs": 0.92}, "set": {"steer": 3.4}, "once": true},
	{"id": "magnet", "kind": "part", "tier": "uncommon", "name": "Wrong Magnet", "text": "Enemy bolts bend away from you.", "add": {"magnet": 0.8}, "mul": {"spd": 0.92}},
	{"id": "owl", "kind": "part", "tier": "uncommon", "name": "Angry Owl", "text": "An owl rides along and casts at the nearest tank by itself.", "add": {"owl": 1}, "mul": {"rate": 1.08}},
	{"id": "glue", "kind": "part", "tier": "common", "name": "Glue Tank", "text": "You leave a trail of glue that slows everyone else.", "add": {"hp": 15.0}, "mul": {"hop_cd": 1.1}, "set": {"glue": 1}, "once": true},
	{"id": "cannon", "kind": "part", "tier": "uncommon", "name": "Cannonball", "text": "Your landings shove tanks away and send bolts back.", "add": {"stomp": 8.0}, "mul": {"hop_cd": 1.18}, "set": {"cannon": 1}, "once": true},
	{"id": "mirror", "kind": "part", "tier": "rare", "name": "Hall of Mirrors", "text": "Your ward sends back three bolts for every one it catches.", "mul": {"ward_cd": 0.85}, "set": {"mirror": 1}, "once": true},
	{"id": "panic", "kind": "part", "tier": "uncommon", "name": "Panic Button", "text": "Below half health you drive and cast much faster.", "add": {"hp": -8.0}, "set": {"panic": 0.5}, "once": true},
	{"id": "popper", "kind": "part", "tier": "common", "name": "Party Popper", "text": "Every hop fires six bolts around you.", "add": {"popper": 1}, "mul": {"hop_cd": 1.05}},
	{"id": "decoy", "kind": "part", "tier": "uncommon", "name": "Cardboard Twin", "text": "Hopping leaves a fake you behind. Bots and chasing bolts fall for it.", "mul": {"hop_cd": 0.92, "dmg": 0.96}, "set": {"decoy": 1}, "once": true},
	{"id": "snack", "kind": "rule", "name": "Room Service", "text": "Sandwiches appear. The first to reach one heals."},
	{"id": "blood", "kind": "rule", "name": "Vampire Hours", "text": "Everyone slowly loses health. Hitting tanks wins it back.", "add": {"vamp": 0.5}},
	{"id": "moon", "kind": "rule", "name": "Moon Gravity", "text": "Everyone hops much farther, and almost without rest.", "mul": {"hop_v": 1.4, "hop_cd": 0.35}},
	{"id": "wind", "kind": "rule", "name": "Windy Day", "text": "Wind bends every bolt, and it keeps changing its mind."},
	{"id": "potato", "kind": "rule", "name": "Hot Potion", "text": "Someone holds a ticking potion. Hit or bump a tank to pass it on."},
	{"id": "sore", "kind": "rule", "name": "Sore Losers", "text": "Fizzled wizards can cast rocks onto whoever got them.", "min": 3},
	{"id": "fat", "kind": "rule", "name": "Big Magic", "text": "All bolts are more than twice as big.", "mul": {"br": 2.2, "max_r": 1.4}},
	{"id": "bumper", "kind": "rule", "name": "Bumper Cars", "text": "Everyone hurts and shoves the tanks they drive into.", "add": {"ram": 14.0}},
	{"id": "opposite", "kind": "rule", "name": "Opposite Day", "text": "Everybody's steering is backward.", "set": {"flip": 1}},
]

## Fusions: owning both cards in "need" transforms them. Every spell and part is in at least one.
const FUSIONS: Array[Dictionary] = [
	{"need": ["boomer", "boom"], "name": "Ring of Ruin", "text": "Your bolts circle you, block shots and explode on anyone they touch.", "mul": {"spd": 1.15, "dmg": 1.25}, "set": {"orbit": 1, "ret": 0}},
	{"need": ["split", "homing"], "name": "Wasp Nest", "text": "Your bolt bursts into five angry, chasing stingers.", "add": {"homing": 2.2}, "set": {"fan": 5}},
	{"need": ["frost", "boom"], "name": "Snow Globe", "text": "Your explosions freeze everyone inside solid.", "add": {"boom": 30.0}, "set": {"freeze": 1}},
	{"need": ["rapid", "twin"], "name": "Hex Hose", "text": "You no longer cast bolts. You spray them.", "add": {"spread": 0.1}, "mul": {"rate": 0.42, "dmg": 0.6}},
	{"need": ["ghost", "grow"], "name": "Haunted Moon", "text": "Your bolts swell into huge ghostly moons.", "mul": {"rate": 1.25}, "set": {"grow_rate": 52.0, "max_r": 44.0}},
	{"need": ["vamp", "ram"], "name": "Count Truckula", "text": "Ramming hits far harder and drinks their health.", "add": {"ram": 22.0}, "mul": {"spd": 1.15}, "set": {"drain": 1}},
	{"need": ["bouncy", "shove"], "name": "Pinball Wizard", "text": "Every bounce makes your bolts faster and stronger. They never hurt you.", "add": {"bounce": 2}, "mul": {"dmg": 1.1, "bs": 1.15}, "set": {"pinball": 1}},
	{"need": ["mines", "rocket"], "name": "Potion Stomp", "text": "You land harder, and scatter three exploding potions.", "mul": {"stomp": 2.0}, "set": {"soup": 1}},
	{"need": ["rear", "side"], "name": "Disco Tank", "text": "Every cast fires eight ways, and spins.", "set": {"disco": 1}},
	{"need": ["quill", "shrub"], "name": "Angry Cactus", "text": "Being hit heals you a little and fires twice the spikes.", "mul": {"quill": 2}, "set": {"cactus": 1}},
	{"need": ["spare", "hat"], "name": "Wizard Council", "text": "Come back with half your health and a huge bang.", "set": {"council": 1}},
	{"need": ["tiny", "wheels"], "name": "Angry Hornet", "text": "Hop almost without rest, and stomp three times harder.", "mul": {"hop_cd": 0.4, "stomp": 3.0}},
	{"need": ["bless", "vamp"], "name": "Unholy Water", "text": "Your healing bolts now badly hurt enemies and heal you.", "set": {"unholy": 1}},
	{"need": ["plate", "boom"], "name": "Pressure Cooker", "text": "Your ward goes off like a bomb.", "mul": {"ward_cd": 0.8}, "set": {"cooker": 1}},
	{"need": ["hook", "ram"], "name": "Scorpion Tank", "text": "Your hits reel tanks all the way in, right onto your ram.", "add": {"ram": 4.0}, "set": {"hook": 3200.0, "scorpion": 1}},
	{"need": ["echo", "twin"], "name": "Broken Record", "text": "Every cast repeats itself three times. Three times. Three times.", "add": {"echo": 2}},
	{"need": ["sticky", "boom"], "name": "Bad Wallpaper", "text": "Twice as many stuck bolts, waiting longer, and all of them explode.", "add": {"boom": 20.0}, "mul": {"rate": 0.88, "stick_n": 2, "stick_t": 2.0}},
	{"need": ["itch", "frost"], "name": "Freezer Burn", "text": "Your curse hurts more, lasts longer, and hopping no longer helps.", "mul": {"itch": 1.8}, "set": {"itch_deep": 1}},
	{"need": ["charge", "grow"], "name": "The Big One", "text": "A fully wound spell is the size of a tank.", "mul": {"bs": 1.1}, "set": {"charge": 5.0, "charge_r": 3.6}},
	{"need": ["trade", "mines"], "name": "Bad Trade", "text": "You swap places and leave a potion where they land.", "set": {"trade_bomb": 1}},
	{"need": ["wiggle", "homing"], "name": "Snake Charmer", "text": "Your bolts slither after people from any distance.", "add": {"homing": 2.0, "life": 1.0}, "set": {"snake": 1}},
	{"need": ["hungry", "vamp"], "name": "Bolt Buffet", "text": "Every bolt you eat heals you.", "set": {"buffet": 1}},
	{"need": ["magnet", "mirror"], "name": "Return Policy", "text": "Bolts that come too close become yours and go back.", "set": {"policy": 1}},
	{"need": ["owl", "rapid"], "name": "Owl Parliament", "text": "Two more owls join. They never agree on anything.", "add": {"owl": 2}, "mul": {"rate": 0.9}},
	{"need": ["glue", "wheels"], "name": "Burning Rubber", "text": "Your trail is on fire.", "mul": {"spd": 1.1}, "set": {"burn": 1}},
	{"need": ["cannon", "popper"], "name": "Grand Finale", "text": "Your landings fire twelve bolts as well.", "set": {"finale": 1}},
	{"need": ["panic", "plate"], "name": "Nervous Wreck", "text": "You are always panicking.", "set": {"panic": 9.0}},
	{"need": ["steer", "ghost"], "name": "Poltergeist", "text": "Your bolts obey your aim and refuse to leave.", "add": {"steer": 3.0}, "mul": {"life": 2.0}},
	{"need": ["decoy", "mines"], "name": "Trojan Tank", "text": "Your cardboard twin explodes when shot or touched.", "set": {"trojan": 1}},
]

const TAUNTS: Array[String] = ["Nice aim!", "Hat check!", "Oops.", "Boo!"]

## End-of-match awards, best first. Each player gets one if anything fits. %d is the number.
const AWARDS: Array[Dictionary] = [
	{"key": "kills", "name": "Hat Collector", "text": "fizzled %d wizards"},
	{"key": "self", "name": "Own Worst Enemy", "text": "did %d damage to themselves"},
	{"key": "reflect", "name": "Return to Sender", "text": "knocked back %d bolts"},
	{"key": "stomps", "name": "Heavy Boots", "text": "stomped %d tanks"},
	{"key": "healed", "name": "Good Samaritan", "text": "healed enemies %d times"},
	{"key": "miss", "name": "Wall Inspector", "text": "missed with %d bolts"},
	{"key": "hops", "name": "Kangaroo", "text": "hopped %d times"},
	{"key": "taunts", "name": "Loudmouth", "text": "taunted %d times"},
	{"key": "taken", "name": "Punching Bag", "text": "took %d damage"},
	{"key": "potions", "name": "Butterfingers", "text": "was left holding %d hot potions"},
	{"key": "snacks", "name": "Professional Luncher", "text": "ate %d sandwiches"},
	{"key": "hat", "name": "Best Dressed", "text": "wore the golden hat for %d seconds"},
]

## How often a card of each tier turns up, compared with a common one.
const TIERS := {"common": 1.0, "uncommon": 0.5, "rare": 0.15}
const MAX_UPGRADES := 16  ## A tank that takes more loses its oldest. Only very long matches get there.
const REPEAT_COST := 0.5  ## Second and third copies of a card only cost this much of the first, so stacking one card pays.
const MAX_COPIES := 3     ## Of one card, unless it says "once".
const FUSION_AT := 4      ## One fusion per this many upgrades, so the first can come with the 4th upgrade and the second with the 8th.
const HP_PER_CARD := 7.0  ## Every upgrade also adds a little health, so late rounds stay long enough to enjoy.
const MAX_RULES := 3  ## A fourth rule pushes out the oldest.

static var _at := {}


static func at(id: String) -> int:
	if _at.is_empty():
		for i in LIST.size():
			_at[LIST[i].id] = i
	return _at.get(id, -1)


## Multiplying one of these by more than 1 makes a tank worse. For every other stat, less than 1 does.
const LESS_IS_BETTER := ["rate", "ward_cd", "hop_cd", "r"]
static var _cheap := {}


## The card as a second or third copy: the same gains for part of the cost.
static func again(card: int) -> Dictionary:
	if not _cheap.has(card):
		var c: Dictionary = LIST[card].duplicate(true)
		for k in c.get("add", {}):
			if k == "spread" or (k == "hp" and c.add[k] < 0.0):
				c.add[k] *= REPEAT_COST
		for k in c.get("mul", {}):
			if (c.mul[k] > 1.0) == LESS_IS_BETTER.has(k):
				c.mul[k] = lerpf(1.0, c.mul[k], REPEAT_COST)
		_cheap[card] = c
	return _cheap[card]


static func _apply(s: Dictionary, card: Dictionary) -> void:
	for k in card.get("add", {}):
		s[k] += card.add[k]
	for k in card.get("mul", {}):
		s[k] *= card.mul[k]
	for k in card.get("set", {}):
		s[k] = card.set[k]


## The full stats of a tank holding `cards` while `rules` are active.
static func stats(cards: Array, rules: Array) -> Dictionary:
	var s := BASE.duplicate()
	var had := {}
	for c in cards:
		_apply(s, again(c) if had.has(c) else LIST[c])
		had[c] = true
	for c in rules:
		_apply(s, LIST[c])
	for f in fusions(cards):
		_apply(s, FUSIONS[f])
	s.hp = maxf(30.0, s.hp + HP_PER_CARD * cards.size())
	s.bounce = maxi(0, s.bounce)
	return s


static func fusions(cards: Array) -> Array[int]:
	var out: Array[int] = []
	for f in FUSIONS.size():
		if cards.has(at(FUSIONS[f].need[0])) and cards.has(at(FUSIONS[f].need[1])):
			out.append(f)
	return out


## The fusion that taking `card` would complete, or -1.
static func fusion_with(cards: Array, card: int) -> int:
	var had := fusions(cards)
	for f in fusions(cards + [card]):
		if not had.has(f):
			return f
	return -1


## What a card gives and costs, for the screens: a list of [true for a plus, text], pluses first.
## Only plain numbers are listed. Special effects are in the card's text. `owned` is for a player who has the card already.
static func lines(card: int, owned := false) -> Array:
	var c: Dictionary = again(card) if owned else LIST[card]
	var out := []
	var add: Dictionary = c.get("add", {})
	var mul: Dictionary = c.get("mul", {})
	if add.get("hp", 0.0) != 0.0:
		out.append([add.hp > 0.0, "%+d health" % roundi(add.hp)])
	if add.get("vamp", 0.0) > 0.0:
		out.append([true, "+%d%% of damage as health" % roundi(add.vamp * 100.0)])
	if add.get("bounce", 0) != 0:
		out.append([add.bounce > 0, "%+d bounce%s" % [add.bounce, "" if absi(add.bounce) == 1 else "s"]])
	if add.get("spread", 0.0) > 0.0:
		out.append([false, "Shakier aim"])
	if add.get("stomp", 0.0) > 0.0:
		out.append([true, "+%d landing damage" % roundi(add.stomp)])
	# name, and whether a bigger number is better
	for k in [["dmg", "damage", true], ["spd", "driving speed", true], ["bs", "bolt speed", true], ["r", "size", false], ["hop_v", "hop distance", true]]:
		if mul.has(k[0]):
			out.append([(mul[k[0]] > 1.0) == k[2], "%+d%% %s" % [roundi((mul[k[0]] - 1.0) * 100.0), k[1]]])
	for k in [["rate", "casting"], ["ward_cd", "ward"], ["hop_cd", "hop"]]:  # waiting times
		if mul.has(k[0]):
			var p := roundi((mul[k[0]] - 1.0) * 100.0)
			out.append([p < 0, "%d%% %s %s" % [absi(p), "quicker" if p < 0 else "slower", k[1]]])
	return out.filter(func(l): return l[0]) + out.filter(func(l): return not l[0])


static func tier(card: int) -> String:
	return LIST[card].get("tier", "common")
