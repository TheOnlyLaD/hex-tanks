class_name Cards
## Every card, fusion, taunt and award. This is the file to edit for balance.
##
## A card changes a tank's stats with "add" (adds), "mul" (multiplies) and "set" (replaces).
## The stats themselves are listed in BASE. Rules without stats are looked up by id in sim.gd.
## Online play sends positions in these lists, so add new entries at the end and don't reorder.
## "again" is what a second or third copy does, where more of the same would be no use. It replaces the card's "add" and "mul".
##
## A class is a card with "becomes": it turns a tank into something else, and a tank has only one. Cards with "class" go to tanks of
## that class, and "only" says that they make no sense without it. "master" is a masterpiece, for whoever has another card of the class, see EARNED.
## A match can be played without classes, see Custom: then there are no class cards, and those that aren't "only" are for everyone.
##
## "team" is a card or rule for two teammates. It only comes up in modes with teams.
## "once" means a player is never offered a second copy. "min" is the fewest players a rule makes sense with.
## "gone" is a rule that was taken out of the game. It only keeps its place in the list and does nothing: ask laws() for the rules in play.

## Modelled on ROUNDS: nearly every upgrade gives something and costs something, in small steps, and builds come from
## stacking. The text says only what the card does; StatSheet turns its numbers into the plus and minus lines.
## "tier" is how rare it is, see TIERS.

const BASE := {
	"hp": 120.0, "spd": 215.0, "r": 20.0,           # health, speed, size
	"dmg": 26.0, "rate": 0.44, "bs": 520.0,         # bolt damage, seconds between casts, bolt speed
	"br": 6.5, "life": 1.5, "bounce": 1, "n": 1, "spread": 0.02,
	"split": 0, "fan": 3, "homing": 0.0, "boom": 0.0, "grow": 0, "grow_rate": 13.0, "max_r": 24.0,
	"vamp": 0.0, "slow": 0.0, "ret": 0, "bless": 0, "ghost": 0, "kb": 110.0,
	"rear": 0, "side": 0, "ram": 0.0, "mine": 0, "regen": 0.0, "quill": 0, "lives": 0,
	"ward_cd": 3.2, "ward_t": 0.42, "hop_cd": 2.4, "hop_v": 480.0, "hop_t": 0.46, "stomp": 14.0,  # seconds between hops, how fast and how long one flies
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
	# third set. Spells: repeats per cast, changes of mind, seconds of muddle and fumble, puffs per hit, extra damage from a sign
	"stutter": 0, "second": 0, "muddle": 0.0, "fumble": 0.0, "puff": 0, "kick": 0.0, "dice": 0, "shotgun": 0, "rocks": 0,
	# parts: pans, gnomes, bubbles, seconds of victory lap, chairs, seconds unseen
	"pan": 0, "jumpy": 0, "gnome": 0, "bubble": 0, "lap": 0.0, "chair": 0, "vanish": 0.0,
	# what bounces off its back, wards that are ready at once after catching a bolt, seconds of sugar at the start of a round
	"doors": 0, "hats": 0, "sugar": 0.0,
	# and its fusions
	"brain": 0, "pocket": 0, "quiz": 0, "swift": 0, "double": 0, "blower": 0, "encore": 0, "kitchen": 0, "smoke": 0, "party": 0,
	"popstar": 0, "getaway": 0, "sniper": 0, "cloak": 0,
	# fourth set: how much faster a bolt gets per second (1 = by its own first speed), and the fusions of fast, slow, big and tiny bolts
	"rush": 0.0, "plough": 0, "chill": 0, "ticket": 0, "sand": 0,
	# casting: extra bolts in a burst, whether they get stronger, and whether casting without a break gets faster
	"volley": 0, "drums": 0, "rev": 0,
	# what a ward does besides warding: health, shove, how much stronger the next cast, seconds of chill, how far it zaps you; and the fusions
	"mend": 0.0, "space": 0.0, "payback": 1.0, "snap": 0.0, "blink": 0.0, "helping": 0, "lost": 0, "revenge": 0, "freezer": 0, "gift": 0,
	# classes and what only they can get: rubble it can carry, how much its own rubble does, doubles, how much harder a trick hits
	"dozer": 0, "bump": 0.0, "rouser": 0, "wrecking": 0,
	"show": 0, "trick": 1.0, "rabbit": 0,
	"castle": 0, "bash": 27.0, "edges": 0, "umbrella": 0, "sip": 0.0, "change": 0, "dog": 0,
	# a hearse: seconds as a ghost, health on coming back, what haunting steals, whether that health comes from whoever it hit
	"hearse": 0.0, "grave": 25.0, "steals": 0.0, "rites": 0, "souls": 0, "soul": 0, "carry": 0.0,  # "soul" is a ghost it has sent out
	# a garden shed: flowers, bolts out of a destroyed one, seconds one holds a tank, seconds until it grows back
	"shed": 0, "compost": 0, "trap": 0.0, "regrow": 0.0,
	"truck": 0, "skate": 1.0, "scoop": 0.0, "axel": 0, "hard": 0,   # how much faster it is on its own ice, extra damage to tanks on it
	"van": 0, "feedback": 0, "chord": 0, "bass": 0, "wave": 0,      # "wave" is a bolt that goes through tanks
	"train": 0, "wagons": 0, "dining": 0.0, "runaway": 0, "powder": 0,  # wagons at the start of a round, the most it can have, health for each new one
	"sub": 0.0, "splash": 0, "tube": 0, "whirl": 0, "kraken": 0.0,  # seconds it can stay down, and seconds its tentacles hold on
	"clock": 0, "cuckoo": 0, "bomb": 0, "second_wind": 0.0, "twice": 0,
	"mosquito": 0, "parcel": 0.0, "bouncy_castle": 0, "fridge": 0,  # the fifth set of fusions
	# sixth set, see sim_party.gd. Seconds of fame, upgrades it can steal from one tank, health swaps a round, then how hard its
	# shark bites, how much it gets of all damage to famous tanks, how far its ward pulls, how much of its pain others feel, and how many
	"fame": 0.0, "steal": 0, "deal": 0, "shark": 0.0, "agent": 0.0, "hug": 0.0, "misery": 0.0, "therapy": 0,
	# for teammates: damage of the wire between them, how much of their damage a bodyguard takes, how much faster it rescues, seconds of speed
	"cables": 0.0, "body": 0.0, "aid": 0, "five": 0.0,
	# only for starters, see BOLDER: bolts fly on through tanks, bolts set off potions, pans hit tanks, seconds a ward leaves whoever it pulled slow and without ward or hop
	"through": 0, "brew": 0, "bonk": 0, "daze": 0.0,
}

const LIST: Array[Dictionary] = [
	# Spells: change your bolt.
	{"id": "split", "kind": "spell", "tier": "uncommon", "name": "Split Decision", "text": "Your bolt splits into three in mid-air.", "add": {"split": 1}, "mul": {"rate": 1.1}, "again": {"add": {"split": 1}, "mul": {"dmg": 1.12}}},
	{"id": "bouncy", "kind": "spell", "tier": "common", "name": "Rubber Magic", "text": "Your bolts bounce off more walls.", "add": {"bounce": 2, "life": 0.4}, "mul": {"dmg": 1.08, "bs": 1.1, "ward_cd": 1.08}},
	{"id": "twin", "kind": "spell", "tier": "uncommon", "name": "Double Vision", "text": "Cast one extra bolt.", "add": {"n": 1}, "mul": {"dmg": 0.74, "br": 0.85, "rate": 1.05}},
	{"id": "homing", "kind": "spell", "tier": "uncommon", "name": "Nosy Bolts", "text": "Your bolts bend toward the nearest tank.", "add": {"homing": 0.8}, "mul": {"dmg": 0.95, "bs": 0.92}, "again": {"add": {"homing": 0.4}, "mul": {"dmg": 1.08}}},
	{"id": "boom", "kind": "spell", "tier": "uncommon", "name": "Extra Fireball", "text": "Your bolts explode. The blast hurts you too.", "add": {"boom": 60.0}, "mul": {"rate": 1.12, "br": 1.3, "bs": 0.92}, "again": {"add": {"boom": 20.0}, "mul": {"dmg": 1.16}}},
	{"id": "grow", "kind": "spell", "tier": "uncommon", "name": "Growth Spurt", "text": "Your bolts swell as they fly and hit harder from far away.", "add": {"grow": 1}, "mul": {"rate": 1.15, "dmg": 0.94}, "again": {"add": {"grow": 1}}},
	{"id": "vamp", "kind": "spell", "tier": "uncommon", "name": "Borrowed Blood", "text": "Your hits heal you.", "add": {"vamp": 0.25}, "mul": {"dmg": 0.95}},
	{"id": "rapid", "kind": "spell", "tier": "common", "name": "Chili Wand", "text": "A hotter wand with a shakier aim.", "add": {"spread": 0.07}, "mul": {"rate": 0.74, "dmg": 0.9, "br": 0.8}},
	{"id": "frost", "class": "truck", "kind": "spell", "tier": "common", "name": "Cold Shoulder", "text": "Your hits slow a tank to a crawl.", "add": {"slow": 1.0}, "mul": {"bs": 0.93}, "again": {"add": {"slow": 0.5}, "mul": {"dmg": 1.12}}},
	{"id": "boomer", "kind": "spell", "tier": "common", "name": "Boomerang Hex", "text": "Your bolts fly back, hitting harder, but never hurt you. Catch one to recast.", "add": {"ret": 1}, "mul": {"bs": 1.2, "dmg": 1.24, "ward_cd": 1.08}},
	{"id": "bless", "class": "hearse", "kind": "spell", "tier": "uncommon", "name": "Bless You", "text": "One cast in four heals whoever it hits.", "mul": {"dmg": 1.8}, "set": {"bless": 1}, "once": true},
	{"id": "ghost", "class": "hearse", "kind": "spell", "tier": "rare", "name": "Ghost Bolt", "text": "Your bolts drift straight through walls and other bolts.", "mul": {"bs": 0.9, "dmg": 1.1}, "set": {"ghost": 1}, "once": true},
	{"id": "shove", "kind": "spell", "tier": "common", "name": "Rude Wind", "text": "Your hits launch tanks across the arena.", "add": {"kb": 520.0}, "mul": {"dmg": 1.08, "br": 1.3, "rate": 1.05}},
	# Parts: bolt onto your tank and never come off.
	{"id": "plate", "kind": "part", "tier": "common", "name": "Oven Doors", "text": "Bolts that hit your back come out of your wand, hotter.", "add": {"doors": 1, "hp": -4.0}, "mul": {"spd": 0.94}},
	{"id": "rear", "kind": "part", "tier": "common", "name": "Back-Up Wand", "text": "Every cast also fires backward.", "add": {"rear": 1, "bounce": 1}, "mul": {"rate": 1.05}, "again": {"add": {"rear": 1}, "mul": {"dmg": 1.15}}},
	{"id": "side", "kind": "part", "tier": "uncommon", "name": "Side Wands", "text": "Two extra bolts swing out wide and meet again where you aim.", "add": {"side": 1}, "mul": {"rate": 1.12}},
	{"id": "wheels", "kind": "part", "tier": "common", "name": "Monster Wheels", "text": "Big wheels, thin floor.", "add": {"hp": -4.0}, "mul": {"spd": 1.24}, "again": {"add": {"hp": -2.0}, "mul": {"spd": 1.12, "dmg": 1.08}}},
	{"id": "ram", "class": "dozer", "kind": "part", "tier": "uncommon", "name": "Battering Ram", "text": "Drive into tanks to hurt them. Bolts hurt your front less.", "add": {"ram": 50.0, "hp": 11.0}, "mul": {"spd": 1.15, "bs": 0.95}, "again": {"add": {"ram": 38.0, "hp": 11.0}, "mul": {"spd": 1.08}}},
	{"id": "hat", "kind": "part", "tier": "common", "name": "Second Hat", "text": "Catch a bolt with your ward, and the next ward is ready at once.", "add": {"hats": 1, "ward_t": 0.06}, "mul": {"ward_cd": 0.8, "dmg": 0.98}, "again": {"add": {"hats": 1, "ward_t": 0.04, "hp": 8.0}, "mul": {"ward_cd": 0.88, "dmg": 1.1}}},
	{"id": "rocket", "kind": "part", "tier": "common", "name": "Rocket Exhaust", "text": "Whoosh.", "add": {"hp": -5.0}, "mul": {"hop_cd": 0.7, "hop_v": 1.12, "bs": 1.06}, "again": {"add": {"hp": -2.0}, "mul": {"hop_cd": 0.85, "hop_v": 1.06, "bs": 1.06, "dmg": 1.08}}},
	{"id": "mines", "kind": "part", "tier": "uncommon", "name": "Leaky Cauldron", "text": "You drop an exploding potion every few seconds.", "add": {"mine": 1, "hp": 14.0}, "mul": {"spd": 0.97}, "again": {"add": {"mine": 1, "hp": 10.0}, "mul": {"dmg": 1.1}}},
	{"id": "tiny", "kind": "part", "tier": "common", "name": "Toy Chassis", "text": "Your tank shrinks.", "add": {"hp": -7.0}, "mul": {"r": 0.82, "spd": 1.05, "br": 0.85}},
	{"id": "shrub", "class": "shed", "kind": "part", "tier": "common", "name": "Healing Shrub", "text": "Slowly regrow health.", "add": {"regen": 2.6}, "mul": {"spd": 0.96}},
	{"id": "quill", "class": "shed", "kind": "part", "tier": "uncommon", "name": "Porcupine Crate", "text": "When you are hit, bolts burst out of you.", "add": {"quill": 7}, "mul": {"spd": 0.95}},
	{"id": "spare", "class": "hearse", "kind": "part", "tier": "rare", "name": "Spare Wizard", "text": "Come back once per round with 25 health.", "add": {"lives": 1, "hp": -12.0}},
	# House rules: change the game for everybody.
	{"id": "ice", "kind": "rule", "name": "The Floor Is Ice", "text": "Everybody slides."},
	{"id": "return", "kind": "rule", "name": "Bolts Come Back", "text": "A bolt that misses returns to whoever cast it."},
	{"id": "rubber", "kind": "rule", "name": "Rubber Walls", "text": "All bolts bounce three more times, faster and harder each time.", "add": {"bounce": 3, "life": 0.8}},
	{"id": "slowmo", "kind": "rule", "name": "Lazy Bolts", "text": "All bolts fly at half speed and last far longer.", "mul": {"bs": 0.5, "life": 2.4}},
	{"id": "big", "kind": "rule", "name": "Big Head", "text": "Every hit you land blows you up a size. Getting hit lets air out."},
	{"id": "fog", "kind": "rule", "name": "Lights Out", "text": "You can only see close to your own tank."},
	{"id": "wrap", "kind": "rule", "name": "No Edges", "text": "Leave one side, come in on the other."},
	{"id": "crumble", "kind": "rule", "name": "Cheap Walls", "text": "Bolts smash the walls to bits.", "gone": true},
	{"id": "meteor", "kind": "rule", "name": "Meteor Shower", "text": "Rocks fall from the sky. Watch the shadows."},
	{"id": "burst", "kind": "rule", "name": "Loud Goodbyes", "text": "Tanks explode into bolts when they die."},
	{"id": "lava", "kind": "rule", "name": "High Tide", "text": "Lava rolls in from the edges, out again, and in again."},
	{"id": "hole", "kind": "rule", "name": "Hungry Hole", "text": "A hole in the middle swallows tanks and bolts, and spits them out."},
	{"id": "swap", "kind": "rule", "name": "Musical Tanks", "text": "Everyone swaps places every seven seconds."},
	{"id": "recoil", "kind": "rule", "name": "Big Recoil", "text": "Casting throws you backward."},
	{"id": "brakes", "kind": "rule", "name": "No Brakes", "text": "Nobody can stop driving."},
	# --- second set. Kinds are mixed from here on, because the order can't change. ---
	{"id": "hook", "class": "dozer", "kind": "spell", "tier": "uncommon", "name": "Fishing Spell", "text": "Your hits yank tanks toward you.", "mul": {"dmg": 1.2, "bs": 0.95}, "set": {"hook": 1300.0}, "once": true},
	{"id": "echo", "class": "van", "kind": "spell", "tier": "uncommon", "name": "Deja Vu", "text": "Every cast repeats a moment later, at half strength.", "add": {"echo": 1}, "mul": {"rate": 1.17}, "again": {"add": {"echo": 1}}},
	{"id": "sticky", "kind": "spell", "tier": "uncommon", "name": "Chewing Gum Hex", "text": "Your bolts stick where they land, then leap at tanks that come near.", "add": {"bounce": -1}, "mul": {"rate": 1.12}, "set": {"sticky": 1}, "once": true},
	{"id": "itch", "kind": "spell", "tier": "common", "name": "Itchy Curse", "text": "Your hits keep hurting for three seconds, unless they hop.", "add": {"itch": 2.4}, "mul": {"bs": 1.08, "dmg": 0.95, "br": 0.85}},
	{"id": "charge", "kind": "spell", "tier": "uncommon", "name": "Wind-Up Spell", "text": "Hold your fire for two seconds, and the next cast is enormous.", "mul": {"rate": 1.08}, "set": {"charge": 3.5}, "once": true},
	{"id": "trade", "class": "show", "kind": "spell", "tier": "rare", "name": "Swapsies", "text": "Hit a tank and you two swap places.", "add": {"hp": 18.0}, "mul": {"bs": 1.1, "rate": 1.05}, "set": {"trade": 1}, "once": true},
	{"id": "wiggle", "kind": "spell", "tier": "common", "name": "Dizzy Bolts", "text": "Your bolts snake through the air.", "mul": {"dmg": 1.55, "bs": 1.1, "rate": 1.04}, "set": {"wiggle": 0.72}, "once": true},
	{"id": "hungry", "class": "hearse", "kind": "spell", "tier": "rare", "name": "Hungry Bolts", "text": "Each bolt can eat one enemy bolt and grow.", "mul": {"br": 1.25, "bs": 0.92, "dmg": 0.82}, "set": {"hungry": 1}, "once": true},
	{"id": "steer", "kind": "spell", "tier": "rare", "name": "Back-Seat Driver", "text": "Your bolts keep turning toward wherever you aim.", "add": {"life": 0.4}, "mul": {"bs": 0.92}, "set": {"steer": 3.4}, "once": true},
	{"id": "magnet", "kind": "part", "tier": "uncommon", "name": "Wrong Magnet", "text": "Enemy bolts slow to a crawl near you.", "add": {"magnet": 1.0}, "mul": {"spd": 0.92}},
	{"id": "owl", "class": "shed", "kind": "part", "tier": "uncommon", "name": "Angry Owl", "text": "An owl rides along and casts at the nearest tank.", "add": {"owl": 1}, "mul": {"rate": 1.05}},
	{"id": "glue", "kind": "part", "tier": "common", "name": "Glue Tank", "text": "You leave a trail of glue that slows everyone else.", "add": {"hp": 15.0}, "mul": {"hop_cd": 1.1}, "set": {"glue": 1}, "once": true},
	{"id": "cannon", "class": "dozer", "kind": "part", "tier": "uncommon", "name": "Cannonball", "text": "Your landings shove tanks and send bolts back.", "add": {"stomp": 8.0}, "mul": {"br": 1.15, "hop_cd": 1.25}, "set": {"cannon": 1}, "once": true},
	{"id": "mirror", "class": "castle", "kind": "part", "tier": "rare", "name": "Hall of Mirrors", "text": "Your ward sends back three bolts for every one it catches.", "mul": {"ward_cd": 0.85}, "set": {"mirror": 1}, "once": true},
	{"id": "panic", "kind": "part", "tier": "uncommon", "name": "Panic Button", "text": "Below half health you drive and cast much faster.", "add": {"hp": -8.0}, "set": {"panic": 0.5}, "once": true},
	{"id": "popper", "kind": "part", "tier": "common", "name": "Party Popper", "text": "Every hop fires six bolts around you.", "add": {"popper": 1, "hp": 7.0}, "mul": {"hop_cd": 1.05}, "again": {"add": {"popper": 1}, "mul": {"hop_cd": 0.88}}},
	{"id": "decoy", "class": "show", "kind": "part", "tier": "uncommon", "name": "Cardboard Twin", "text": "Every hop leaves a fake you behind. Homing bolts and bots fall for it.", "mul": {"hop_cd": 0.92, "dmg": 0.96}, "set": {"decoy": 1}, "once": true},
	{"id": "snack", "kind": "rule", "name": "Room Service", "text": "A sandwich lands between everybody. It heals you completely."},
	{"id": "blood", "kind": "rule", "name": "Vampire Hours", "text": "Everyone slowly loses health. Hitting tanks wins it back.", "add": {"vamp": 0.5}},
	{"id": "moon", "kind": "rule", "name": "Moon Gravity", "text": "Everyone floats through long, high hops, and lands hard.", "add": {"stomp": 12.0}, "mul": {"hop_t": 1.75, "hop_cd": 0.6}},
	{"id": "wind", "kind": "rule", "name": "Windy Day", "text": "Sudden gusts sweep bolts and tanks along, all the same way."},
	{"id": "potato", "kind": "rule", "name": "Hot Potion", "text": "Someone holds a ticking potion. Hit or bump a tank to pass it on."},
	{"id": "sore", "kind": "rule", "name": "Sore Losers", "text": "Fizzled wizards can cast rocks onto whoever got them.", "min": 3},
	{"id": "fat", "kind": "rule", "name": "Big Magic", "text": "All bolts are more than twice as big.", "mul": {"br": 2.2, "max_r": 1.4}},
	{"id": "bumper", "kind": "rule", "name": "Bumper Cars", "text": "Everyone is fast and bounces off walls and tanks. Bumping hurts.", "add": {"ram": 11.0}, "mul": {"spd": 1.25}},
	{"id": "opposite", "kind": "rule", "name": "Opposite Day", "text": "Everybody's steering is backward.", "set": {"flip": 1}},
	# --- third set ---
	{"id": "stutter", "class": "van", "kind": "spell", "tier": "uncommon", "name": "Stutter Spell", "text": "Every cast c-c-comes out as three smaller ones.", "mul": {"rate": 1.17, "br": 0.8}, "set": {"stutter": 2}, "once": true},
	{"id": "second", "kind": "spell", "tier": "uncommon", "name": "Second Thoughts", "text": "Your bolts stop in mid-air, then dart at the nearest tank.", "mul": {"dmg": 0.92}, "set": {"second": 1}, "once": true},
	{"id": "muddle", "class": "truck", "kind": "spell", "tier": "uncommon", "name": "Wrong Way Hex", "text": "Your hits turn a tank's steering backward for a moment.", "add": {"muddle": 1.4}, "mul": {"rate": 1.03}, "again": {"add": {"muddle": 0.6}, "mul": {"dmg": 1.12}}},
	{"id": "fumble", "kind": "spell", "tier": "common", "name": "Buttered Buttons", "text": "A tank you hit can't ward or hop for two seconds.", "mul": {"bs": 1.1, "rate": 1.14}, "set": {"fumble": 2.0}, "once": true},
	{"id": "puff", "kind": "spell", "tier": "common", "name": "Hot Air Hex", "text": "Your hits puff a tank up, which makes it easier to hit.", "add": {"puff": 1}, "mul": {"br": 1.25, "bs": 0.9}, "again": {"add": {"puff": 1}, "mul": {"dmg": 1.12}}},
	{"id": "kick", "kind": "spell", "tier": "common", "name": "Kick Me Sign", "text": "Your hits pin on a sign. The next hit hurts more and kicks far.", "add": {"kick": 0.4}, "mul": {"rate": 1.08}},
	{"id": "dice", "kind": "spell", "tier": "common", "name": "Loaded Dice", "text": "Every cast rolls a die: one tickles, six wallops.", "mul": {"rate": 1.05}, "set": {"dice": 1}, "once": true},
	{"id": "shotgun", "kind": "spell", "tier": "uncommon", "name": "Handful of Hexes", "text": "You throw a handful of small bolts, but not far.", "set": {"shotgun": 1}, "once": true},
	{"id": "rocks", "class": "van", "kind": "spell", "tier": "uncommon", "name": "Rock Concert", "text": "Every third cast also drops a rock near the closest tank.", "mul": {"rate": 1.02}, "set": {"rocks": 1}, "once": true},
	{"id": "pan", "kind": "part", "tier": "uncommon", "name": "Frying Pan", "text": "A frying pan circles your tank. Bolts it bats away are yours.", "add": {"pan": 1}, "mul": {"spd": 0.94}, "again": {"add": {"pan": 1}, "mul": {"spd": 0.95, "rate": 1.08}}},
	{"id": "jumpy", "kind": "part", "tier": "common", "name": "Jumpy Springs", "text": "Every hit bounces you up, out of reach of the next.", "add": {"hp": -4.0}, "mul": {"ward_cd": 1.06}, "set": {"jumpy": 1}, "once": true},
	{"id": "gnome", "class": "shed", "kind": "part", "tier": "uncommon", "name": "Garden Gnome", "text": "You plant gnomes. They cast at whoever comes near.", "add": {"gnome": 1}, "mul": {"rate": 1.03}, "again": {"add": {"gnome": 1}, "mul": {"dmg": 1.12}}},
	{"id": "bubble", "kind": "part", "tier": "uncommon", "name": "Bubble Wrap", "text": "A bubble soaks up one hit, then grows back.", "add": {"bubble": 1}, "mul": {"ward_cd": 1.12}},
	{"id": "lap", "kind": "part", "tier": "common", "name": "Victory Lap", "text": "Landing a hit makes you drive much faster for a moment.", "add": {"lap": 1.2, "hp": 5.0}, "mul": {"bs": 0.95}, "again": {"add": {"lap": 0.6, "hp": 5.0}, "mul": {"dmg": 1.12}}},
	{"id": "chair", "kind": "part", "tier": "common", "name": "Folding Chair", "text": "Stand still for a second and you cast much faster.", "add": {"chair": 1.5, "hp": 12.0}, "mul": {"bs": 1.1, "spd": 0.96}, "again": {"add": {"chair": 1, "hp": 10.0}, "mul": {"dmg": 1.14}}},
	{"id": "vanish", "class": "show", "kind": "part", "tier": "rare", "name": "Vanishing Act", "text": "Your ward hides you for two seconds, until you cast.", "add": {"hp": 11.0}, "mul": {"dmg": 1.06, "ward_cd": 0.88}, "set": {"vanish": 2.0}, "once": true},
	{"id": "espresso", "kind": "rule", "name": "Triple Espresso", "text": "Everyone casts twice as fast, but bolts hurt half as much.", "mul": {"rate": 0.5, "dmg": 0.55}},
	{"id": "glass", "kind": "rule", "name": "Paper Tanks", "text": "Everyone has 40% less health.", "mul": {"hp": 0.6}},
	{"id": "spin", "kind": "rule", "name": "Spin Cycle", "text": "The whole floor turns, and carries tanks and bolts around."},
	{"id": "quake", "kind": "rule", "name": "Noisy Neighbours", "text": "Every four seconds the floor throws up everyone standing on it."},
	{"id": "hide", "kind": "rule", "name": "Hide and Seek", "text": "Tanks fade from sight until they cast or get hit."},
	{"id": "star", "kind": "rule", "name": "Lucky Stars", "text": "Stars land on the floor. With one, your next cast hits three times as hard."},
	{"id": "grab", "kind": "rule", "name": "Grab Bag", "text": "Every round, each tank borrows one random upgrade."},
	# --- fourth set: faster, slower, bigger and smaller bolts ---
	{"id": "express", "kind": "spell", "tier": "common", "name": "Express Delivery", "text": "Your bolts fly much faster.", "mul": {"bs": 1.5, "dmg": 0.86}, "again": {"mul": {"bs": 1.2, "dmg": 1.08}}},
	{"id": "snail", "kind": "spell", "tier": "common", "name": "Snail Mail", "text": "Slow, heavy bolts that stay in the air for ages.", "add": {"life": 1.8}, "mul": {"dmg": 1.5, "bs": 0.65, "br": 1.5}, "again": {"add": {"life": 0.8}, "mul": {"dmg": 1.25, "bs": 0.92, "br": 1.2}}},
	{"id": "huge", "kind": "spell", "tier": "common", "name": "Oversized Load", "text": "Your bolts are twice as wide. It is hard to miss.", "mul": {"br": 2.0, "dmg": 1.08, "bs": 0.94}, "again": {"mul": {"br": 1.4, "dmg": 1.08, "bs": 0.97}}},
	{"id": "speck", "kind": "spell", "tier": "common", "name": "Fine Print", "text": "Tiny bolts that are hard to spot and hurt more.", "mul": {"dmg": 1.25, "br": 0.55}, "again": {"mul": {"dmg": 1.14, "br": 0.8}}},
	{"id": "late", "kind": "spell", "tier": "uncommon", "name": "Running Late", "text": "Your bolts start slowly, then go faster and faster.", "add": {"rush": 3.2}, "mul": {"bs": 0.55, "dmg": 1.3}, "once": true},
	# and faster casting, bursts and streams
	{"id": "sugar", "kind": "spell", "tier": "common", "name": "Sugar Rush", "text": "Every round starts with five seconds of fast driving and very fast casting.", "add": {"sugar": 5.0, "hp": -8.0}, "again": {"add": {"sugar": 2.5}, "mul": {"dmg": 1.08}}},
	{"id": "volley", "kind": "spell", "tier": "uncommon", "name": "Three-Round Burp", "text": "Every cast is three strong bolts, then a long rest.", "mul": {"rate": 2.2, "dmg": 0.9}, "set": {"volley": 2}, "once": true},
	{"id": "stream", "kind": "spell", "tier": "uncommon", "name": "Runaway Wand", "text": "Hold to pour out a stream of weak little bolts.", "add": {"spread": 0.05}, "mul": {"rate": 0.3, "dmg": 0.42, "br": 0.75}, "once": true},
	# and wards that do more
	{"id": "mend", "kind": "part", "tier": "common", "name": "Chicken Soup", "text": "Your ward throws out healing soup, more for every bolt. Anyone can take it.", "add": {"mend": 18.0}, "mul": {"ward_cd": 1.08}, "again": {"add": {"mend": 10.0}, "mul": {"ward_cd": 1.04}}},
	{"id": "space", "class": "castle", "kind": "part", "tier": "common", "name": "Personal Space", "text": "Your ward shoves nearby tanks far away.", "add": {"space": 1000.0, "hp": 11.0}, "mul": {"spd": 0.96, "ward_cd": 0.92}, "again": {"add": {"space": 400.0, "hp": 13.0}, "mul": {"spd": 0.98}}},
	{"id": "payback", "class": "castle", "kind": "part", "tier": "uncommon", "name": "Payback Time", "text": "After you ward, your next cast hits much harder.", "add": {"payback": 0.95}, "mul": {"rate": 1.05}, "again": {"add": {"payback": 0.8}}},
	{"id": "snap", "class": "truck", "kind": "part", "tier": "common", "name": "Cold Snap", "text": "Your ward chills every tank near you to a crawl.", "add": {"snap": 1.8, "hp": 6.0}, "mul": {"ward_cd": 1.08}, "again": {"add": {"snap": 0.8, "hp": 6.0}, "mul": {"ward_cd": 1.04}}},
	{"id": "blink", "class": "show", "kind": "part", "tier": "uncommon", "name": "Stage Exit", "text": "Your ward zaps you ahead, even through walls.", "add": {"hp": 12.0}, "mul": {"hop_cd": 1.03, "ward_cd": 0.88}, "set": {"blink": 200.0}, "once": true},
	# --- classes, each with the cards only it can get ---
	{"id": "dozer", "becomes": "dozer", "kind": "part", "tier": "uncommon", "name": "Bulldozer", "text": "Drive through walls for rubble, ward to throw it. Your blade stops bolts.", "add": {"hp": 6.0}, "mul": {"spd": 0.95}, "set": {"dozer": 1}, "once": true},
	{"id": "bump", "class": "dozer", "only": true, "kind": "part", "tier": "common", "name": "Speed Bump", "text": "Drive into tanks to flatten them: slow, and no hopping.", "add": {"ram": 26.0, "hp": 6.0}, "mul": {"bs": 0.95}, "set": {"bump": 1.6}, "once": true},
	{"id": "rouser", "class": "dozer", "only": true, "kind": "part", "tier": "uncommon", "name": "Rubble Rouser", "text": "Your boulders burst into six flying stones.", "mul": {"ward_cd": 1.12}, "set": {"rouser": 6}, "once": true},
	{"id": "wrecking", "class": "dozer", "only": true, "master": true, "kind": "part", "tier": "rare", "name": "Wrecking Ball", "text": "Hold ward to swing a boulder on a chain. Let go to throw it.", "add": {"hp": 14.0}, "mul": {"rate": 1.03}, "set": {"wrecking": 1}, "once": true},
	{"id": "show", "becomes": "show", "kind": "part", "tier": "uncommon", "name": "Magic Show", "text": "A double mirrors your driving and casts fake bolts. Hop to swap places.", "mul": {"hop_cd": 0.8, "ward_cd": 1.08}, "set": {"show": 1}, "once": true},
	{"id": "misdirect", "class": "show", "only": true, "kind": "part", "tier": "common", "name": "Misdirection", "text": "After you swap with a double, your next cast hits much harder.", "mul": {"hop_cd": 0.92, "ward_cd": 1.08}, "set": {"trick": 1.9}, "once": true},
	{"id": "rabbit", "class": "show", "only": true, "kind": "part", "tier": "uncommon", "name": "Rabbit Season", "text": "Whoever pops a double gets chased by an exploding rabbit.", "add": {"hp": 5.0}, "mul": {"bs": 0.95}, "set": {"rabbit": 1}, "once": true},
	{"id": "house", "class": "show", "only": true, "master": true, "kind": "part", "tier": "rare", "name": "Full House", "text": "Three doubles, each driving its own way.", "add": {"hp": 16.0}, "mul": {"hop_cd": 0.9, "ward_cd": 1.06}, "set": {"show": 3}, "once": true},
	{"id": "castle", "becomes": "castle", "kind": "part", "tier": "uncommon", "name": "Rolling Castle", "text": "Hold ward: your shield catches bolts. Cast to throw it, harder for each one.", "add": {"hp": 6.0}, "mul": {"spd": 0.97}, "set": {"castle": 1}, "once": true},
	{"id": "edges", "class": "castle", "only": true, "kind": "part", "tier": "common", "name": "Pointy Edges", "text": "Your shield bounces off two more tanks or walls.", "add": {"hp": 12.0}, "mul": {"bs": 0.95}, "set": {"edges": 2}, "once": true},
	{"id": "umbrella", "class": "castle", "only": true, "kind": "part", "tier": "uncommon", "name": "Big Umbrella", "text": "A shield twice as wide, which also covers a teammate. Every catch heals you.", "add": {"hp": 9.0}, "mul": {"spd": 0.97}, "set": {"umbrella": 1, "sip": 4.0}, "once": true},
	{"id": "change", "class": "castle", "only": true, "kind": "part", "tier": "uncommon", "name": "Loose Change", "text": "When your shield hits, the bolts it caught burst out in a ring.", "mul": {"rate": 1.05}, "set": {"change": 1}, "once": true},
	{"id": "dog", "class": "castle", "only": true, "kind": "part", "tier": "uncommon", "name": "Good Dog", "text": "Ward while your shield is out: it rushes home, through everyone.", "add": {"hp": 12.0}, "mul": {"bs": 0.95}, "set": {"dog": 1}, "once": true},
	{"id": "table", "class": "castle", "only": true, "master": true, "kind": "part", "tier": "rare", "name": "Round Table", "text": "Three shields. Each throw sends two at once, and one stays with you.", "mul": {"bash": 0.65, "rate": 1.12}, "set": {"castle": 3}, "once": true},
	{"id": "hearse", "becomes": "hearse", "kind": "part", "tier": "uncommon", "name": "Hearse", "text": "Hits pull out ghosts, ward sends them. Fizzled? Hit anyone in time to return.", "mul": {"hp": 0.62}, "set": {"hearse": 4.2, "souls": 3}, "once": true},
	{"id": "haunting", "class": "hearse", "only": true, "kind": "part", "tier": "uncommon", "name": "Haunting", "text": "Your little ghosts bring back health. As a ghost, float through tanks to steal some.", "mul": {"ward_cd": 1.08}, "set": {"steals": 16.0}, "once": true},
	{"id": "bearers", "class": "hearse", "only": true, "kind": "part", "tier": "common", "name": "Pallbearers", "text": "Your little ghosts hold whoever they catch. You stay a ghost for longer.", "add": {"hearse": 3.0, "grave": 20.0, "hp": 10.0}, "mul": {"spd": 0.98}, "set": {"carry": 0.7}, "once": true},
	{"id": "rites", "class": "hearse", "only": true, "master": true, "kind": "part", "tier": "rare", "name": "Last Rites", "text": "The health you come back with is taken from the tank you hit.", "add": {"grave": 20.0}, "mul": {"dmg": 1.13, "rate": 1.03}, "set": {"rites": 1}, "once": true},
	{"id": "shed", "becomes": "shed", "kind": "part", "tier": "uncommon", "name": "Garden Shed", "text": "Every hop plants a flower. Flowers cast where you aim, instead of you.", "add": {"hp": -4.0}, "mul": {"hop_cd": 0.77}, "set": {"shed": 4}, "once": true},
	{"id": "compost", "class": "shed", "only": true, "kind": "part", "tier": "common", "name": "Compost", "text": "A flower that gets destroyed bursts into bolts.", "mul": {"bs": 0.95}, "set": {"compost": 4}, "once": true},
	{"id": "trap", "class": "shed", "only": true, "kind": "part", "tier": "uncommon", "name": "Venus Tank Trap", "text": "Your flowers grab whoever drives over them.", "add": {"hp": 14.0}, "mul": {"ward_cd": 1.08}, "set": {"trap": 1.6}, "once": true},
	{"id": "overgrown", "class": "shed", "only": true, "master": true, "kind": "part", "tier": "rare", "name": "Overgrown", "text": "Start every round with six flowers. Destroyed ones grow back.", "add": {"shed": 2, "hp": 12.0}, "mul": {"ward_cd": 1.08}, "set": {"regrow": 1.8}, "once": true},
	{"id": "truck", "becomes": "truck", "kind": "part", "tier": "uncommon", "name": "Ice Cream Truck", "text": "You leave ice behind you. You skate on it, everyone else slides.", "add": {"hp": 32.0}, "mul": {"spd": 0.92}, "set": {"truck": 1, "skate": 1.65}, "once": true},
	{"id": "scoops", "class": "truck", "only": true, "kind": "spell", "tier": "common", "name": "Two Scoops", "text": "Your bolts leave ice where they end. Hits on your ice hurt more.", "mul": {"dmg": 1.06, "hop_cd": 1.06}, "set": {"scoop": 0.3}, "once": true},
	{"id": "axel", "class": "truck", "only": true, "kind": "part", "tier": "uncommon", "name": "Triple Axel", "text": "Hop from your ice to spin. You bat bolts away and fling tanks.", "add": {"hp": 8.0}, "mul": {"ward_cd": 1.08}, "set": {"axel": 1}, "once": true},
	{"id": "hard", "class": "truck", "only": true, "master": true, "kind": "part", "tier": "rare", "name": "Hard Freeze", "text": "Your ward freezes the floor around you. Enemies who stop on ice get stuck.", "add": {"hp": 20.0}, "mul": {"dmg": 1.18, "ward_cd": 1.06}, "set": {"hard": 1}, "once": true},
	{"id": "van", "becomes": "van", "kind": "part", "tier": "uncommon", "name": "Tour Van", "text": "Cast on the beat, as the ring closes. Hits in a row grow stronger.", "add": {"hp": 10.0}, "mul": {"br": 1.25, "bs": 0.95}, "set": {"van": 1}, "once": true},
	{"id": "feedback", "class": "van", "only": true, "kind": "part", "tier": "common", "name": "Feedback", "text": "Ward on the beat to blast away bolts and tanks near you.", "add": {"hp": 11.0}, "mul": {"spd": 0.96}, "set": {"feedback": 1}, "once": true},
	{"id": "chord", "class": "van", "only": true, "kind": "spell", "tier": "uncommon", "name": "Power Chord", "text": "Every fourth cast in a row adds a wave, through tanks and walls.", "mul": {"ward_cd": 1.1}, "set": {"chord": 1}, "once": true},
	{"id": "bass", "class": "van", "only": true, "master": true, "kind": "part", "tier": "rare", "name": "Drop the Bass", "text": "After four casts in a row, your next beat throws every enemy up.", "add": {"hp": 18.0}, "mul": {"dmg": 1.06, "hop_cd": 1.08}, "set": {"bass": 1}, "once": true},
	# --- sixth set: cards and house rules for messing with your friends ---
	{"id": "fame", "kind": "spell", "tier": "common", "name": "Five Seconds of Fame", "text": "Tanks you hit are famous: everyone's bolts bend toward them.", "mul": {"ward_cd": 1.06}, "set": {"fame": 5.0}, "once": true},
	{"id": "fingers", "kind": "spell", "tier": "uncommon", "name": "Sticky Fingers", "text": "Your first hit each round steals an upgrade until the round ends.", "mul": {"rate": 1.06, "bs": 1.05}, "set": {"steal": 1}, "once": true},
	{"id": "deal", "kind": "spell", "tier": "rare", "name": "Raw Deal", "text": "Once a round, hitting a healthier tank swaps your health with theirs.", "mul": {"dmg": 0.92, "rate": 1.08}, "set": {"deal": 1}, "once": true},
	{"id": "shark", "kind": "part", "tier": "uncommon", "name": "Loan Shark", "text": "A tank you hit must hit someone within three seconds, or you take health.", "add": {"shark": 28.0, "hp": 3.0}, "mul": {"spd": 0.97}, "again": {"add": {"shark": 12.0, "hp": 8.0}, "mul": {"dmg": 1.1}}},
	{"id": "hug", "kind": "part", "tier": "common", "name": "Group Hug", "text": "Your ward pulls every enemy near you in close.", "add": {"hug": 230.0}, "mul": {"spd": 0.97}, "again": {"add": {"hug": 60.0, "hp": 14.0}, "mul": {"ward_cd": 0.92}}},
	{"id": "misery", "kind": "part", "tier": "uncommon", "name": "Misery Loves Company", "text": "The closest enemy feels half of all the damage you take.", "add": {"misery": 0.5, "hp": -13.0}, "mul": {"hop_cd": 1.08}, "again": {"add": {"misery": 0.12}}},
	{"id": "santa", "kind": "rule", "name": "Secret Santa", "text": "You pick an upgrade for someone else, and someone picks yours.", "min": 3},
	{"id": "picnic", "kind": "rule", "name": "Picnic Time", "text": "Share the picnic blanket with an enemy, and you both heal fast."},
	{"id": "rope", "kind": "rule", "name": "Three-Legged Race", "text": "Everyone is tied together with stretchy rope."},
	{"id": "cables", "team": true, "kind": "part", "tier": "uncommon", "name": "Jumper Cables", "text": "A live wire links you and your teammate. It zaps enemies who touch it.", "add": {"cables": 12.0, "hp": 6.0}, "mul": {"hop_cd": 1.06}, "again": {"add": {"cables": 7.0}}},
	{"id": "body", "team": true, "kind": "part", "tier": "common", "name": "Bodyguard", "text": "Near your teammate, you take part of their hits, at half the pain.", "add": {"hp": 20.0}, "mul": {"spd": 0.95}, "set": {"body": 0.5}, "once": true},
	{"id": "aid", "team": true, "kind": "part", "tier": "common", "name": "First Aid Kit", "text": "You rescue teammates twice as fast, with nearly full health.", "add": {"hp": 16.0}, "mul": {"hop_cd": 1.08}, "set": {"aid": 1}, "once": true},
	{"id": "five", "team": true, "kind": "part", "tier": "common", "name": "High Five", "text": "Touch your teammate: you both speed up, wards and hops ready.", "mul": {"spd": 1.06, "ward_cd": 1.06}, "set": {"five": 2.5}, "once": true},
	{"id": "kind", "team": true, "kind": "rule", "tier": "common", "name": "Friendlier Fire", "text": "Your bolts heal your teammate instead of hurting them."},
	# --- three more classes ---
	{"id": "train", "becomes": "train", "kind": "part", "tier": "uncommon", "name": "Little Train", "text": "You pull wagons that cast along and stop bolts. Hurt a tank for another.", "mul": {"rate": 1.02}, "set": {"train": 2, "wagons": 4}, "once": true},
	{"id": "dining", "class": "train", "only": true, "kind": "part", "tier": "common", "name": "Dining Car", "text": "Every new wagon brings you a hot meal, and health.", "add": {"hp": 8.0}, "mul": {"bs": 0.96}, "set": {"dining": 10.0}, "once": true},
	{"id": "runaway", "class": "train", "only": true, "kind": "part", "tier": "uncommon", "name": "Runaway Wagon", "text": "Your ward sends your last wagon after someone. It explodes.", "add": {"hp": 5.0}, "mul": {"spd": 0.98}, "set": {"runaway": 1}, "once": true},
	{"id": "powder", "class": "train", "only": true, "kind": "part", "tier": "uncommon", "name": "Powder Wagon", "text": "Whoever breaks one of your wagons sets off a big bang.", "mul": {"ward_cd": 1.06}, "set": {"powder": 1}, "once": true},
	{"id": "grand", "class": "train", "only": true, "master": true, "kind": "part", "tier": "rare", "name": "Grand Express", "text": "Up to seven wagons, and you start every round with five.", "mul": {"rate": 1.04}, "set": {"train": 5, "wagons": 7}, "once": true},
	{"id": "sub", "becomes": "sub", "kind": "part", "tier": "uncommon", "name": "Submarine", "text": "Hold ward to dive out of reach, even below walls. Surface under tanks.", "add": {"hp": 6.0}, "mul": {"ward_cd": 1.1}, "set": {"sub": 1.8}, "once": true},
	{"id": "splash", "class": "sub", "only": true, "kind": "part", "tier": "common", "name": "Big Splash", "text": "You surface in a huge wave that sweeps tanks and bolts away.", "add": {"hp": 8.0}, "mul": {"spd": 0.98}, "set": {"splash": 1}, "once": true},
	{"id": "tube", "class": "sub", "only": true, "kind": "part", "tier": "uncommon", "name": "Torpedo Tube", "text": "Cast while you are down there: torpedoes that chase tanks through walls.", "mul": {"bs": 0.96}, "set": {"tube": 1}, "once": true},
	{"id": "whirl", "class": "sub", "only": true, "kind": "part", "tier": "uncommon", "name": "Whirlpool", "text": "Where you dive, a whirlpool drags everyone in.", "add": {"hp": 14.0}, "mul": {"dmg": 1.12, "spd": 0.97}, "set": {"whirl": 1}, "once": true},
	{"id": "kraken", "class": "sub", "only": true, "master": true, "kind": "part", "tier": "rare", "name": "Release the Kraken", "text": "When you surface, giant tentacles grab every enemy near you.", "add": {"hp": 10.0}, "mul": {"dmg": 1.08, "ward_cd": 1.05}, "set": {"kraken": 1.1}, "once": true},
	{"id": "clock", "becomes": "clock", "kind": "part", "tier": "uncommon", "name": "Grandfather Clock", "text": "Your ward takes you back three seconds, to where and how healthy you were.", "mul": {"ward_cd": 1.45}, "set": {"clock": 1}, "once": true},
	{"id": "wind2", "class": "clock", "only": true, "kind": "part", "tier": "common", "name": "Second Wind", "text": "After going back you drive and cast much faster for a moment.", "add": {"hp": 6.0}, "mul": {"bs": 0.96}, "set": {"second_wind": 2.0}, "once": true},
	{"id": "cuckoo", "class": "clock", "only": true, "kind": "part", "tier": "uncommon", "name": "Cuckoo!", "text": "Going back sends out two cuckoos that peck whoever is closest.", "add": {"hp": 4.0}, "mul": {"spd": 0.98}, "set": {"cuckoo": 1}, "once": true},
	{"id": "bomb", "class": "clock", "only": true, "kind": "part", "tier": "uncommon", "name": "Time Bomb", "text": "When you go back, a bomb stays where you just were.", "mul": {"rate": 1.03}, "set": {"bomb": 1}, "once": true},
	{"id": "twice", "class": "clock", "only": true, "master": true, "kind": "part", "tier": "rare", "name": "Twice Upon a Time", "text": "Going back leaves a shade that repeats your last three seconds, casts and all.", "add": {"hp": 10.0}, "mul": {"ward_cd": 0.95, "spd": 0.97}, "set": {"twice": 1}, "once": true},
]

## What a class is called, and the two things to know about it.
const CLASSES := {
	"dozer": {"name": "Bulldozer", "tip": "Push against a wall to break it and scoop up rubble. Ward throws rubble."},
	"show": {"name": "Magic Show", "tip": "Your double mirrors your driving. Hop to swap places with it."},
	"castle": {"name": "Rolling Castle", "tip": "Hold ward to catch bolts with your shield. Cast while holding it to throw it."},
	"hearse": {"name": "Hearse", "tip": "Hits give you little ghosts, ward sends them out. Fizzle and you are one too: hit anyone to come back."},
	"shed": {"name": "Garden Shed", "tip": "Hop to plant flowers. They cast at the spot you aim at, so stay out of sight."},
	"truck": {"name": "Ice Cream Truck", "tip": "Your trail is ice, and you are fast on it. Go round in circles to make more."},
	"van": {"name": "Tour Van", "tip": "Press to cast as the ring closes on your van. Don't hold the button."},
	"train": {"name": "Little Train", "tip": "Your wagons cast with you and stop bolts. Every tank you hurt adds one, so keep them out of the way."},
	"sub": {"name": "Submarine", "tip": "Hold ward to dive. Nothing can hit you down there. Let go to burst up under someone."},
	"clock": {"name": "Grandfather Clock", "tip": "Ward takes you back three seconds: place, health and all. A pale shade shows where to."},
}

## Fusions: owning both cards in "need" transforms them. Every spell and part is in at least one.
const FUSIONS: Array[Dictionary] = [
	{"need": ["boomer", "boom"], "name": "Ring of Ruin", "text": "Your bolts circle you, block shots and explode on anyone they touch.", "mul": {"spd": 1.15, "dmg": 1.25}, "set": {"orbit": 1, "ret": 0}},
	{"need": ["split", "homing"], "name": "Wasp Nest", "text": "Your bolt bursts into five angry, chasing stingers.", "add": {"homing": 2.2}, "set": {"fan": 5}},
	{"need": ["frost", "boom"], "name": "Snow Globe", "text": "Your explosions freeze everyone inside solid.", "add": {"boom": 30.0}, "mul": {"dmg": 1.25}, "set": {"freeze": 1}},
	{"need": ["rapid", "twin"], "name": "Hex Hose", "text": "You no longer cast bolts. You spray them.", "add": {"spread": 0.1}, "mul": {"rate": 0.42, "dmg": 0.6}},
	{"need": ["ghost", "grow"], "name": "Haunted Moon", "text": "Your bolts swell into huge ghostly moons.", "mul": {"rate": 1.25}, "set": {"grow_rate": 52.0, "max_r": 44.0}},
	{"need": ["vamp", "ram"], "name": "Count Truckula", "text": "Ramming hits far harder and drinks their health.", "add": {"ram": 22.0}, "mul": {"spd": 1.15}, "set": {"drain": 1}},
	{"need": ["bouncy", "shove"], "name": "Pinball Wizard", "text": "Every bounce makes your bolts faster and stronger. They never hurt you.", "add": {"bounce": 2}, "mul": {"dmg": 1.1, "bs": 1.15}, "set": {"pinball": 1}},
	{"need": ["mines", "rocket"], "name": "Potion Stomp", "text": "You land harder, and scatter three potions that never hurt you.", "mul": {"stomp": 2.0}, "set": {"soup": 1}},
	{"need": ["rear", "side"], "name": "Disco Tank", "text": "Every cast fires eight ways, and spins.", "mul": {"rate": 1.1}, "set": {"disco": 1}},
	{"need": ["quill", "shrub"], "name": "Angry Cactus", "text": "Being hit heals you a little and fires twice the spikes.", "mul": {"quill": 2}, "set": {"cactus": 1}},
	{"need": ["spare", "hat"], "name": "Wizard Council", "text": "Come back with half your health and a huge bang.", "set": {"council": 1}},
	{"need": ["tiny", "wheels"], "name": "Angry Hornet", "text": "Hop almost without rest, and stomp three times harder.", "mul": {"hop_cd": 0.4, "stomp": 3.0}},
	{"need": ["bless", "vamp"], "name": "Unholy Water", "text": "Your healing bolts now badly hurt enemies and heal you.", "set": {"unholy": 1}},
	{"need": ["plate", "boom"], "name": "Pressure Cooker", "text": "Your ward goes off like a bomb.", "mul": {"ward_cd": 0.8}, "set": {"cooker": 1}},
	{"need": ["hook", "ram"], "name": "Scorpion Tank", "text": "Your hits reel tanks all the way in, right onto your ram.", "add": {"ram": -15.0}, "set": {"hook": 3200.0, "scorpion": 1}},
	{"need": ["echo", "twin"], "name": "Broken Record", "text": "Every cast repeats itself three times. Three times. Three times.", "add": {"echo": 2}},
	{"need": ["sticky", "boom"], "name": "Bad Wallpaper", "text": "Twice as many stuck bolts, waiting longer, and all of them explode.", "add": {"boom": 20.0}, "mul": {"rate": 0.8, "stick_n": 2, "stick_t": 2.0}},
	{"need": ["itch", "frost"], "name": "Freezer Burn", "text": "Your curse hurts more, lasts longer, and hopping no longer helps.", "mul": {"itch": 1.8}, "set": {"itch_deep": 1}},
	{"need": ["charge", "grow"], "name": "The Big One", "text": "A fully wound spell is the size of a tank.", "mul": {"bs": 1.1}, "set": {"charge": 5.0, "charge_r": 3.6}},
	{"need": ["trade", "mines"], "name": "Bad Trade", "text": "You swap places and leave a potion where they land.", "set": {"trade_bomb": 1}},
	{"need": ["wiggle", "homing"], "name": "Snake Charmer", "text": "Your bolts slither after people from any distance.", "add": {"homing": 2.0, "life": 1.0}, "mul": {"dmg": 1.1}, "set": {"snake": 1}},
	{"need": ["hungry", "vamp"], "name": "Bolt Buffet", "text": "Every bolt you eat heals you.", "set": {"buffet": 1}},
	{"need": ["magnet", "mirror"], "name": "Return Policy", "text": "Bolts that come too close become yours and go back.", "set": {"policy": 1}},
	{"need": ["owl", "rapid"], "name": "Owl Parliament", "text": "Two more owls join. They never agree on anything.", "add": {"owl": 2}, "mul": {"rate": 0.9}},
	{"need": ["glue", "wheels"], "name": "Burning Rubber", "text": "Your trail is on fire.", "mul": {"spd": 1.15, "rate": 0.9}, "set": {"burn": 1}},
	{"need": ["cannon", "popper"], "name": "Grand Finale", "text": "Landing after a hop fires twelve bolts as well.", "mul": {"hop_cd": 0.88}, "set": {"finale": 1}},
	{"need": ["panic", "plate"], "name": "Nervous Wreck", "text": "You are always panicking.", "set": {"panic": 9.0}},
	{"need": ["steer", "ghost"], "name": "Poltergeist", "text": "Your bolts obey your aim and refuse to leave.", "add": {"steer": 3.0}, "mul": {"life": 2.0, "dmg": 1.12}},
	{"need": ["decoy", "mines"], "name": "Trojan Tank", "text": "Your cardboard twin explodes when shot or touched.", "mul": {"hop_cd": 0.8}, "set": {"trojan": 1}},
	# --- third set ---
	{"need": ["stutter", "rapid"], "name": "Tongue Twister", "text": "Every cast comes out as six in a row.", "set": {"stutter": 5}},
	{"need": ["second", "wiggle"], "name": "Overthinking", "text": "Your bolts stop and change their minds three times.", "mul": {"dmg": 1.12}, "set": {"second": 3}},
	{"need": ["muddle", "frost"], "name": "Brain Freeze", "text": "Your hits freeze a tank solid, and it wakes up steering backward.", "mul": {"dmg": 1.3}, "set": {"brain": 1}},
	{"need": ["fumble", "hat"], "name": "Pickpocket", "text": "Make a tank fumble, and your own ward and hop are ready at once.", "mul": {"dmg": 1.12}, "set": {"pocket": 1}},
	{"need": ["puff", "quill"], "name": "Pop Quiz", "text": "A tank puffed all the way up bursts.", "set": {"quiz": 1}},
	{"need": ["kick", "ram"], "name": "Swift Kick", "text": "Hitting a sign hurts even more and kicks the tank high into the air.", "add": {"kick": 0.5}, "set": {"swift": 1}},
	{"need": ["dice", "twin"], "name": "Double or Nothing", "text": "Every cast hits nearly three times as hard, or fizzles.", "set": {"double": 1}},
	{"need": ["shotgun", "shove"], "name": "Leaf Blower", "text": "Your handful blows other bolts out of the air.", "mul": {"rate": 1.1}, "set": {"blower": 1}},
	{"need": ["rocks", "echo"], "name": "Encore", "text": "A rock comes down with every cast.", "mul": {"rate": 0.83}, "set": {"encore": 1}},
	{"need": ["pan", "plate"], "name": "Full Kitchen", "text": "Your pan bats bolts back harder, straight at whoever cast them.", "set": {"kitchen": 1}},
	{"need": ["jumpy", "vanish"], "name": "Smoke Bomb", "text": "Getting hit makes you vanish too.", "mul": {"dmg": 1.1, "ward_cd": 0.9}, "set": {"smoke": 1}},
	{"need": ["gnome", "shrub"], "name": "Garden Party", "text": "Room for three gnomes, and standing near one heals you.", "set": {"party": 1}},
	{"need": ["bubble", "popper"], "name": "Pop Star", "text": "When your bubble pops, bolts burst out of it.", "set": {"popstar": 1}},
	{"need": ["lap", "wheels"], "name": "Getaway Car", "text": "Your victory lap lasts longer and readies your hop.", "add": {"lap": 1.2}, "mul": {"dmg": 1.3, "rate": 0.9}, "set": {"getaway": 1}},
	{"need": ["chair", "charge"], "name": "Sunday Sniper", "text": "Sit still, and your bolts hit harder, fly faster and wind up sooner.", "set": {"sniper": 1}},
	{"need": ["vanish", "decoy"], "name": "Now You See Me", "text": "Vanishing leaves a cardboard twin behind and lasts longer.", "mul": {"dmg": 1.12, "ward_cd": 0.85}, "set": {"vanish": 3.0, "cloak": 1}},
	# --- fourth set ---
	{"need": ["express", "late"], "name": "Speeding Ticket", "text": "The faster your bolts are going, the harder they hit.", "set": {"ticket": 1}},
	{"need": ["snail", "frost"], "name": "Cold Front", "text": "Your slow bolts chill every enemy they pass.", "mul": {"dmg": 1.12}, "set": {"chill": 1}},
	{"need": ["huge", "shove"], "name": "Steamroller", "text": "Your bolts roll straight over other bolts.", "mul": {"dmg": 1.12, "br": 1.2}, "set": {"plough": 1}},
	{"need": ["speck", "shotgun"], "name": "Pocket Sand", "text": "Your handful holds almost twice as many.", "set": {"sand": 1}},
	{"need": ["volley", "kick"], "name": "Drumroll", "text": "Your burst has five bolts, and each hits harder than the last.", "mul": {"rate": 1.3, "dmg": 0.85}, "set": {"volley": 4, "drums": 1}},
	{"need": ["sugar", "stream"], "name": "Popcorn Machine", "text": "The longer you keep casting, the faster it gets.", "set": {"rev": 1}},
	{"need": ["mend", "hat"], "name": "Second Helping", "text": "Your soup heals twice as much and brings back your hat.", "mul": {"mend": 2.0}, "set": {"helping": 1}},
	{"need": ["space", "shove"], "name": "Get Lost", "text": "Your ward also hurts the tanks it shoves, and sends bolts back.", "set": {"lost": 1}},
	{"need": ["payback", "rapid"], "name": "Revenge Season", "text": "All your casts hit harder for two seconds after a ward.", "set": {"revenge": 1}},
	{"need": ["snap", "plate"], "name": "Walk-In Freezer", "text": "Your ward freezes nearby tanks solid.", "mul": {"ward_cd": 0.82, "dmg": 1.08}, "set": {"freezer": 1}},
	{"need": ["blink", "mines"], "name": "Parting Gift", "text": "You leave three potions where you were.", "mul": {"ward_cd": 0.7, "dmg": 1.12}, "set": {"gift": 1}},
	# --- fifth set, for cards that had no partner outside a class ---
	{"need": ["vamp", "itch"], "name": "Mosquito Bite", "text": "Your itch heals you for as much as it hurts.", "add": {"itch": 3.0}, "mul": {"dmg": 1.16}, "set": {"mosquito": 1}},
	{"need": ["snail", "steer"], "name": "Special Delivery", "text": "The longer you steer a slow bolt, the harder it hits.", "mul": {"dmg": 1.12}, "set": {"parcel": 0.65}},
	{"need": ["puff", "jumpy"], "name": "Bouncy Castle", "text": "Land on a puffed-up tank to hurt it badly and bounce off again.", "set": {"bouncy_castle": 1}},
	{"need": ["magnet", "pan"], "name": "Fridge Magnet", "text": "Bolts stick to your pan and fly off with your next cast.", "mul": {"dmg": 1.14}, "set": {"fridge": 1}},
	# --- sixth set, see sim_party.gd ---
	{"need": ["fame", "shark"], "name": "Talent Agent", "text": "Whenever anyone hits a famous tank, you get health.", "set": {"agent": 0.18}},
	{"need": ["fingers", "deal"], "name": "Tank Robbery", "text": "You steal two upgrades from every tank you hit.", "mul": {"dmg": 0.92}, "set": {"steal": 2}},
	{"need": ["hug", "misery"], "name": "Group Therapy", "text": "Every enemy near you feels your pain, not just the closest.", "add": {"hug": 60.0}, "set": {"therapy": 1}},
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
	{"key": "bonks", "name": "Peanut Gallery", "text": "bonked %d tanks from the sidelines"},
	{"key": "stolen", "name": "Cat Burglar", "text": "stole %d upgrades"},
	{"key": "picnic", "name": "Worst Picnic Guest", "text": "cast at friends on the blanket %d times"},
	{"key": "rescues", "name": "Team Player", "text": "helped a teammate out %d times"},
	{"key": "goals", "name": "Soup Spiller", "text": "spilled %d cauldrons"},
	{"key": "cheese", "name": "Big Cheese", "text": "ate %d cheeses as a mouse"},
]

## How often a card of each tier turns up, compared with a common one.
const TIERS := {"common": 1.0, "uncommon": 0.5, "rare": 0.15}
const MAX_UPGRADES := 16  ## A tank that takes more loses its oldest. Only very long matches get there.
const REPEAT_COST := 0.5  ## Second and third copies of a card only cost this much of the first, so stacking one card pays.
const MAX_COPIES := 3     ## Of one card, unless it says "once".
const FUSION_AT := 4      ## One fusion per this many upgrades, so the first can come with the 4th upgrade and the second with the 8th.
const DUEL_FUSION_AT := 3 ## The same between two tanks if a point takes them more round wins, see Modes.DUEL_NEED: they pick fewer cards in a match.
const EARNED := 1          ## So many other cards of its class a tank needs before it is offered the masterpiece. With two, few matches would last long enough.
const HP_PER_CARD := 7.0  ## Every upgrade also adds a little health, so late rounds stay long enough to enjoy.
## What players choose from in the lobby, by id: the upgrade they have from the first round on, see Tank.starter. Each one is about another
## button or part of the tank and shows at once, and none belongs to a class or a team. The controls send positions in here.
const STARTERS: Array[String] = ["shotgun", "boomer", "popper", "mines", "pan", "hug"]
## What a starter does on top of its card, and the words for both, so that round 1 is about more than aiming. The same card picked later
## is the ordinary one: a match starts livelier this way, and nobody grows any faster. See stats().
const BOLDER := {
	"shotgun": {"text": "You throw a big handful of small bolts. Up close it sends tanks flying.", "add": {"n": 3, "kb": 550.0}},
	"boomer": {"text": "Your bolts are big boomerangs. They fly through everyone, hit again on the way home, and never hurt you.", "set": {"through": 1}, "mul": {"br": 1.7, "dmg": 1.15, "rate": 1.15}},
	"popper": {"text": "Every hop fires six bolts around you, and the next hop is never far away.", "mul": {"hop_cd": 0.6, "rate": 1.08}},
	"mines": {"text": "You drop potions that never hurt you. Shoot one to set it off, and it sets off the next.", "set": {"brew": 1}},
	"pan": {"text": "Two frying pans circle you, bat bolts away and bonk tanks.", "add": {"pan": 1}, "set": {"bonk": 1}, "mul": {"spd": 0.94, "rate": 1.18}},
	"hug": {"text": "Your ward pulls in every enemy from far around. For a second they're slow and can't ward or hop.", "add": {"hug": 120.0}, "set": {"daze": 1.3}, "mul": {"ward_cd": 0.85}},
}
const MAX_RULES := 2  ## Another one pushes out the oldest. Custom matches can have more, see Custom.most_rules().

## House rules that don't come up beside each other, because the two together drag: rounds take twice as long and hardly anything hits.
## All others were played in pairs too, see tests/balance/mess.py. A custom match can still have any of them on for good.
const APART: Array[Array] = [["slowmo", "ice"], ["slowmo", "hole"], ["slowmo", "spin"], ["slowmo", "quake"], ["opposite", "ice"], ["lava", "hole"]]

static var _at := {}


static func at(id: String) -> int:
	if _at.is_empty():
		for i in LIST.size():
			_at[LIST[i].id] = i
	return _at.get(id, -1)


## The house rules in play, as positions in LIST.
static func laws() -> Array:
	return range(LIST.size()).filter(func(i): return LIST[i].kind == "rule" and not LIST[i].has("gone"))


## The house rules that shouldn't join these ones, see APART.
static func apart(rules: Array) -> Array:
	var out := []
	for pair in APART:
		for i in 2:
			if rules.has(at(pair[i])):
				out.append(at(pair[1 - i]))
	return out


## Multiplying one of these by more than 1 makes a tank worse. For every other stat, less than 1 does.
const LESS_IS_BETTER := ["rate", "ward_cd", "hop_cd", "r"]
static var _cheap := {}


## The card as a second or third copy: what it says under "again", or the same gains for part of the cost.
static func again(card: int) -> Dictionary:
	if not _cheap.has(card):
		var c: Dictionary = LIST[card].duplicate(true)
		if c.has("again"):
			c.add = c.again.get("add", {})
			c.mul = c.again.get("mul", {})
			_cheap[card] = c
			return c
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


## The class of a tank holding these cards, or "".
static func class_of(cards: Array) -> String:
	for c in cards:
		if LIST[c].has("becomes"):
			return LIST[c].becomes
	return ""


## Whether a card may be dealt to a tank holding `cards`. `classes` is whether the match has them. Never true for a class itself,
## which sim.gd deals separately, or for a rule that is gone.
static func fits(card: int, cards: Array, classes: bool) -> bool:
	var c := LIST[card]
	if c.has("becomes") or c.has("gone"):
		return false
	if not c.has("class") or not classes:
		return not c.get("only", false)
	if class_of(cards) != c["class"]:
		return false
	return not c.get("master", false) or cards.filter(func(i): return LIST[i].get("class", "") == c["class"]).size() >= EARNED


## Makes room for a new card by dropping the oldest, but never the class or the starter. Changes the list.
static func trim(cards: Array) -> void:
	while cards.size() > MAX_UPGRADES:
		var i := int(BOLDER.has(LIST[cards[0]].id))
		while i < cards.size() - 1 and LIST[cards[i]].has("becomes"):
			i += 1
		cards.remove_at(i)


## The cards a tank plays with this round: its own, one borrowed if Grab Bag is on, and those it stole, without those that were stolen.
static func held(cards: Array, loan: int, loot := [], lost := []) -> Array:
	var out := cards
	if loan >= 0 or loot:
		out = cards + ([loan] if loan >= 0 else []) + loot
	if lost:
		out = out.duplicate()
		for c in lost:
			out.erase(c)
	return out


## The same for a player in a roster.
static func held_by(p: Dictionary) -> Array:
	return held(p.get("cards", []), p.get("loan", -1), p.get("loot", []), p.get("lost", []))


## The least and most a pile of the same card can do, as in custom matches with few cards. Four copies stay inside.
const LIMITS := {"r": [8.0, 60.0], "spd": [40.0, 700.0], "bs": [80.0, 2400.0], "br": [3.0, 26.0], "rate": [0.04, 5.0], "hop_v": [100.0, 1400.0], "hop_cd": [0.2, 12.0]}

## What a card says. `starter` is whether it is the one its tank began the match with.
static func text(card: int, starter := false) -> String:
	return BOLDER[LIST[card].id].text if starter else LIST[card].text


## The full stats of a tank holding `cards` while `rules` are active. `starter` is whether it began the match with the first of them.
static func stats(cards: Array, rules: Array, starter := false) -> Dictionary:
	var s := BASE.duplicate()
	var had := {}
	for c in cards:
		_apply(s, again(c) if had.has(c) else LIST[c])
		had[c] = true
	if starter:
		_apply(s, BOLDER[LIST[cards[0]].id])
	for c in rules:
		_apply(s, LIST[c])
	for f in fusions(cards):
		_apply(s, FUSIONS[f])
	s.hp = maxf(30.0, s.hp + HP_PER_CARD * cards.size())
	s.bounce = maxi(0, s.bounce)
	for k in LIMITS:
		s[k] = clampf(s[k], LIMITS[k][0], LIMITS[k][1])
	s.ward_cd = maxf(s.ward_cd, s.ward_t + 0.3)  # nobody is warded all the time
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


static func tier(card: int) -> String:
	return LIST[card].get("tier", "common")
