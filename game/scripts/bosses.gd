class_name Bosses
## The bosses' names. A stand-in until their attacks are merged.

const LIST: Array[Dictionary] = [
	{"id": "king", "name": "King Cardboard", "text": "A ring of bolts."},
	{"id": "frost", "name": "Professor Frostbite", "text": "Big slow snowballs that freeze."},
	{"id": "baron", "name": "Baron von Boom", "text": "Rocks fall where you stand."},
	{"id": "gnome", "name": "The Gnomefather", "text": "Throws out gnomes that shoot."},
	{"id": "bounce", "name": "Sir Bouncealot", "text": "Leaps onto you with a shockwave."},
	{"id": "pinwheel", "name": "Madame Pinwheel", "text": "Sprays a spiral of bolts."},
	{"id": "vacuum", "name": "Count Vacula", "text": "Sucks you in, then blasts whoever is close."},
	{"id": "recycler", "name": "The Recycler", "text": "Uses everyone else's attacks in turn."},
]


static func at(id: String) -> int:
	return LIST.find_custom(func(b): return b.id == id)
