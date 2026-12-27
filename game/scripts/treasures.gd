class_name Treasures
## Special finds of the solo adventure. A run keeps the ids of what it has found, each only once.
## What they do in a battle is in treasure_sim.gd. "add", "mul" and "set" change the tank's stats, like on a card.
## "run" changes the run around the battles: ask total() for it.
##   choices  extra cards on every offer     rerolls  offers that may be dealt again after each battle
##   lives    extra hearts
## "card" is the card whose picture stands in until the treasure has its own.
## To add one: a row at the end, its effect in treasure_sim.gd, and a check in tests/treasure_test.gd.

const LIST: Array[Dictionary] = [
	# The run
	{"id": "glasses", "name": "Reading Glasses", "text": "One more card to choose from, every time.", "card": "homing", "run": {"choices": 1}},
	{"id": "coin", "name": "Two-Headed Coin", "text": "Once after every battle, you may swap the cards on offer for new ones.", "card": "dice", "run": {"rerolls": 1}},
	{"id": "cat", "name": "Cardboard Cat", "text": "It has used up eight of its nine lives. The last one is yours: one more heart.", "card": "spare", "run": {"lives": 1}},
	{"id": "carbon", "name": "Carbon Paper", "text": "One card in three that you pick comes with a free copy.", "card": "twin"},
	{"id": "cauldron", "name": "Pocket Cauldron", "text": "If one of your cards can fuse, the other half is always on offer.", "card": "mines"},
	# Something happens
	{"id": "glue", "name": "I'm Rubber, You're Glue", "text": "The first two hits of every battle go back to whoever cast them, twice as hard.", "card": "bouncy"},
	{"id": "teapot", "name": "Bottomless Teapot", "text": "Every enemy that fizzles pours you 40 health.", "card": "vamp"},
	{"id": "loaf", "name": "Emergency Sandwich", "text": "Once a battle, when things look bad, you eat it and get a third of your health back.", "card": "plate"},
	{"id": "clock", "name": "Cuckoo Clock", "text": "Every five seconds it goes cuckoo, and your enemies can only stand and stare.", "card": "frost"},
	{"id": "domino", "name": "Domino Mask", "text": "Enemies go off when half their health is gone, and again when they fizzle. Not you.", "card": "boom"},
	{"id": "metronome", "name": "Metronome", "text": "Every fifth cast hits four times as hard.", "card": "rapid"},
	{"id": "watch", "name": "Slow Pocket Watch", "text": "Hop, and for a moment your enemies only crawl and forget to cast.", "card": "rocket"},
	{"id": "board", "name": "Loose Floorboard", "text": "You push harder, and the arena hurts enemies four times as much: gaps, lava, trains.", "card": "shove", "add": {"kb": 450.0}},
	{"id": "wasps", "name": "Jar of Wasps", "text": "Your ward lets six angry wasps out.", "card": "split"},
	{"id": "crown", "name": "Paper Crown", "text": "Your first hit of a battle, and the first after every fizzle, hurts three times as much.", "card": "charge"},
	{"id": "puppet", "name": "Sock Puppet", "text": "A cardboard twin keeps turning up. It explodes when it is shot or touched.", "card": "decoy", "set": {"trojan": 1}},
	{"id": "candles", "name": "Birthday Candles", "text": "The less health you have, the harder you hit. Up to twice as hard.", "card": "panic"},
	{"id": "fingers", "name": "Sticky Fingers", "text": "You start every battle with a card from each enemy, borrowed without asking.", "card": "magnet"},
	{"id": "curtain", "name": "Stage Curtain", "text": "You are invisible for the first seven seconds of every battle, even when you cast.", "card": "vanish"},
	{"id": "compass", "name": "Broken Compass", "text": "Your enemies steer backward for the first ten seconds.", "card": "muddle"},
	{"id": "box", "name": "Music Box", "text": "Your enemies sleep through the first four seconds of every battle.", "card": "echo"},
	{"id": "mat", "name": "Unwelcome Mat", "text": "Your enemies arrive with a fifth of their health missing.", "card": "itch"},
	# A bargain
	{"id": "slippers", "name": "Concrete Slippers", "text": "Twice the health, but you can't hop.", "card": "tiny", "mul": {"hp": 2.0}},
	{"id": "jar", "name": "Glass Teacup", "text": "You hit twice as hard, with a quarter less health.", "card": "bubble", "mul": {"dmg": 2.0, "hp": 0.75}},
]


static func at(id: String) -> int:
	return LIST.find_custom(func(f): return f.id == id)


## Up to `count` ids this run hasn't found yet, in random order.
static func offer(finds: Array, count := 3) -> Array:
	var left := LIST.map(func(f): return f.id).filter(func(id): return not finds.has(id))
	left.shuffle()
	return left.slice(0, count)


## What a run's finds add up to for one of the "run" words above. 0 without any.
static func total(finds: Array, what: String) -> float:
	var sum := 0.0
	for f in LIST:
		if finds.has(f.id):
			sum += f.get("run", {}).get(what, 0.0)
	return sum


## About 1.6 times as wide as high, like a card's. Until a treasure has one of its own it borrows a card's.
static func picture(id: String) -> Texture2D:
	var own := UiArt.picture("find_" + id)
	return own if own else UiArt.picture(LIST[at(id)].card)


## Changes a tank's stats in place.
static func improve(s: Dictionary, finds: Array) -> void:
	for f in LIST:
		if finds.has(f.id):
			for k in f.get("add", {}):
				s[k] += f.add[k]
			for k in f.get("mul", {}):
				s[k] *= f.mul[k]
			s.merge(f.get("set", {}), true)


## Whether the upgrade just picked comes with a free copy. `cards` is the hand with the pick already in it.
static func copies(finds: Array, cards: Array, card: int) -> bool:
	return finds.has("carbon") and not Cards.LIST[card].get("once", false) and cards.count(card) < Cards.MAX_COPIES and randf() < 1.0 / 3.0


## Only ids that exist, each once. For finds read from a file.
static func clean(finds: Variant) -> Array:
	return LIST.map(func(f): return f.id).filter(func(id): return id in finds) if finds is Array else []
