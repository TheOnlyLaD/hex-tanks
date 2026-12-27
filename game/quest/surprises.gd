class_name Surprises
## What waits at a "?" stop of the solo adventure: a short text and two or three things to do about it. quest_sim.gd carries them out.
##
## "does" is a list of these, done in order:
##   heart      a lost heart back                      pay       costs a heart
##   big_heart  room for one more heart, and the heart
##   card, rare, treasure, rule, class                 a pick, as after a battle
##   scrap      lose one of three of your upgrades     copy      a second copy of one of three
##   toss       lose one of up to three treasures
##   lucky      a random upgrade at once
##   weak       the enemies of the next battle have less health, see Quest.WEAK      strong    more, see Quest.STRONG
##   duel       a tough fight, right now, against `rival`
## "needs" hides a choice that can't be made now: "heart" one to spare, "hurt" one lost, "cards" three to give away, "copy" one that
## can be doubled, "finds" a treasure to give away. A whole surprise can have the same, and "plain": no class yet.
## "odds" is a second "does" and "then" for the other half of the time.
## "gives" says in a few words what it means, "then" is a line on the next screen.
## "picture" is the id of a card's picture, or with find_ in front a treasure's.
## Every surprise needs a choice without "needs", so nobody gets stuck. To add one: a row. tests/quest_test.gd tries every choice.

const LIST: Array[Dictionary] = [
	{"id": "coat", "title": "The Man in the Coat", "picture": "fumble", "needs": "cards",
		"text": "He opens his coat. It is full of upgrades. \"One of yours for two of mine. No questions about where they're from.\"",
		"do": [
			{"say": "Deal", "gives": "Give up 1 upgrade, pick 2 others", "does": ["scrap", "card", "card"]},
			{"say": "Ask where they're from", "gives": "He runs. He drops something", "does": ["lucky"], "odds": {"does": [], "then": "He runs. He drops nothing."}, "then": "He runs. He drops an upgrade."}]},
	{"id": "vending", "title": "Vending Machine", "picture": "find_teapot",
		"text": "It hums. Under the coin slot someone has written HEARTS ONLY.",
		"do": [
			{"say": "Put a heart in", "gives": "Pay 1 heart, pick a treasure", "needs": "heart", "does": ["pay", "treasure"]},
			{"say": "Kick it", "gives": "Half the time, an upgrade", "does": ["lucky"], "then": "Clunk. An upgrade falls out.", "odds": {"does": [], "then": "It hums a little louder. Nothing else."}}]},
	{"id": "copier", "title": "The Photocopier", "picture": "find_carbon", "needs": "copy",
		"text": "Still warm. One sheet of paper left.",
		"do": [
			{"say": "Copy an upgrade", "gives": "A second copy of one of yours", "does": ["copy"]},
			{"say": "Copy your bottom", "gives": "The next enemies laugh themselves weak", "does": ["weak"], "then": "You put it up on every wall. Your next enemies can't stop laughing."}]},
	{"id": "print", "title": "Very Small Print", "picture": "return",
		"text": "A contract, forty pages long, and a pen on a string. The first page only says CONGRATULATIONS.",
		"do": [
			{"say": "Sign it", "gives": "Pick a rare upgrade. The next enemies are tougher", "does": ["strong", "rare"]},
			{"say": "Read it first", "gives": "It takes all day, but it mends a heart", "does": ["heart"], "needs": "hurt", "then": "Page 31 is a recipe for soup. You feel much better."},
			{"say": "Steal the pen", "gives": "A normal upgrade", "does": ["card"], "then": "It is a nice pen."}]},
	{"id": "box", "title": "The Suggestion Box", "picture": "wind",
		"text": "\"We value your opinion,\" says the box. It has teeth.",
		"do": [
			{"say": "Suggest a house rule", "gives": "A new house rule for this chapter", "does": ["rule"]},
			{"say": "Complain about the enemies", "gives": "The next ones have less health", "does": ["weak"], "then": "Your complaint has been heard. The next enemies have been told off."}]},
	{"id": "well", "title": "The Wishing Mug", "picture": "find_cauldron",
		"text": "Somebody left cold coffee here long ago. Now people throw things in and make wishes.",
		"do": [
			{"say": "Throw in a treasure", "gives": "Lose 1 treasure, room for 1 more heart", "needs": "finds", "does": ["toss", "big_heart"]},
			{"say": "Drink it", "gives": "Mends a heart", "needs": "hurt", "does": ["heart"], "then": "Cold, old, and exactly what you needed."},
			{"say": "Fish something out", "gives": "A random upgrade", "does": ["lucky"], "then": "It is still a bit wet."}]},
	{"id": "chair", "title": "A Very Comfy Chair", "picture": "chair",
		"text": "Nobody is in it. Nobody is looking. It has a blanket.",
		"do": [
			{"say": "Five more minutes", "gives": "Mends a heart, but the next enemies are tougher", "needs": "hurt", "does": ["heart", "strong"], "then": "You slept wonderfully. The enemies used the time."},
			{"say": "Bolt it to your tank", "gives": "Pick an upgrade", "does": ["card"]}]},
	{"id": "samples", "title": "Free Samples", "picture": "snack",
		"text": "A tray of upgrades, cut into cubes, with toothpicks. A sign says ONE EACH.",
		"do": [
			{"say": "Take one", "gives": "Pick an upgrade", "does": ["card"]},
			{"say": "Take two", "gives": "2 random upgrades. The next enemies saw that", "does": ["lucky", "lucky", "strong"], "then": "You take two. Somebody gasps."}]},
	{"id": "duck", "title": "A Duck in the Road", "picture": "owl",
		"text": "It will not move. It looks you straight in the eye. Slowly, it draws a wand.",
		"do": [
			{"say": "Accept the duel", "gives": "A tough fight now, for an upgrade and a treasure", "does": ["duel"], "rival": "quackers"},
			{"say": "Go around", "gives": "It takes a while, and you find something", "does": ["lucky"], "odds": {"does": [], "then": "The duck watches you go. It knows what you did."}, "then": "There was an upgrade behind the duck. It was guarding it."}]},
	{"id": "fortune", "title": "Fortune Teller", "picture": "find_glasses",
		"text": "\"I see a boss in your future.\" Everybody has a boss in their future. That is how chapters work.",
		"do": [
			{"say": "Ask how to win", "gives": "The next enemies have less health", "does": ["weak"], "then": "\"Shoot them,\" she says. It helps more than you'd think."},
			{"say": "Look in the ball yourself", "gives": "Pay 1 heart, pick a rare upgrade", "needs": "heart", "does": ["pay", "rare"]},
			{"say": "Ask for lottery numbers", "gives": "Half the time, an upgrade", "does": ["card"], "odds": {"does": [], "then": "7, 12, 31, 40. There is no lottery."}}]},
	{"id": "dress", "title": "Dressing-Up Box", "picture": "hat", "needs": "plain",
		"text": "Costumes for tanks. Somebody took a lot of trouble over these.",
		"do": [
			{"say": "Try them on", "gives": "Pick a class for your tank", "does": ["class"]},
			{"say": "I'm fine as I am", "gives": "Pick an upgrade", "does": ["card"]}]},
	{"id": "bin", "title": "The Recycling Bin", "picture": "potato", "needs": "cards",
		"text": "PAPER, says one hole. REGRETS, says the other.",
		"do": [
			{"say": "Throw in a regret", "gives": "Give up 1 upgrade, pick a rare one", "does": ["scrap", "rare"]},
			{"say": "Rummage", "gives": "A random upgrade", "does": ["lucky"], "then": "Somebody threw this away. Probably for a reason."}]},
]


static func at(id: String) -> Dictionary:
	for s in LIST:
		if s.id == id:
			return s
	return {}
