class_name Style
## The art style, in one place. Tanks, spells, arenas and menus all read it.
##
## To switch: change ACTIVE to another name below. To add a style: add an entry to ALL, then look for
## `Style.is_a("...")` and `Style.pick(...)` in scripts/, arenas/ and ui/ for the shapes and materials that differ.

const ACTIVE := "cardboard"

const ALL := {
	"cardboard": {  # cut, folded and taped together on a desk
		"teams": ["f2702a", "38a9e0", "ee5f96", "f8cf3a", "ffffff"],
		"line": "f7f1e2", "line_width": 0.75,       # outline colour, and how thick compared with the cartoon style
		"ink": "5d3a20", "paper": "f7f1e2", "board": "c08a55", "board_light": "d6a570", "tape": "e8cf94",
		"blast": ["ff5a2c", "ffa62c", "ffe36a"], "frost": ["6cc4ea", "b5e6f8", "ffffff"], "potion": "7bdc4a",
		"sides": ["ffb52e", "5b7cff"],               # 2v2: Team Sun, Team Storm
		"coarse": true,                              # few-sided meshes, like folded paper
		"flash": 0.25,                               # strength of light flashes from spells
	},
	"cartoon": {  # toon shading, dark outlines, glowing bolts
		"teams": ["ff8a3c", "5fd4ff", "ff6fa5", "ffe04a", "ffffff"],
		"line": "12303a", "line_width": 1.0,
		"ink": "12303a", "paper": "f6ecd6", "board": "c98d4f", "board_light": "dcae78", "tape": "ffd15c",
		"blast": ["ff7a2c", "ffa62c", "ffe04a"], "frost": ["9fe8ff", "d2f4ff", "ffffff"], "potion": "a6ee5b",
		"sides": ["ffb52e", "5b7cff"],
		"coarse": false,
		"flash": 1.0,
	},
}


static func is_a(style: String) -> bool:
	return ACTIVE == style


## A colour by name, for example Style.colour("tape").
static func colour(key: String) -> Color:
	return Color(ALL[ACTIVE][key])


static func value(key: String) -> Variant:
	return ALL[ACTIVE][key]


## Chooses from {"cardboard": ..., "cartoon": ...}. A style that isn't listed gets the first entry.
static func pick(options: Dictionary) -> Variant:
	return options.get(ACTIVE, options.values()[0])


static func team(slot: int) -> Color:
	return Color(ALL[ACTIVE].teams[clampi(slot, 0, 4)])


## The accent colour of a side in 2v2. 0 is Team Sun, 1 is Team Storm.
static func side(team_no: int) -> Color:
	return Color(ALL[ACTIVE].sides[clampi(team_no, 0, 1)])
