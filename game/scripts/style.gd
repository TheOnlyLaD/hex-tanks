class_name Style
## The art style, in one place. Tanks, spells, arenas and menus all read it.
##
## Players choose one in Settings, and can change it in the middle of a match. Everybody online sees their own choice.
## `like` is the style that is asked next when a style has no value of its own, so new things only need "cardboard".
## To add a style: an entry in ALL, one in ArenaStyle.ALL, then look for `Style.is_a("...")` and `Style.pick(...)`
## in scripts/, arenas/ and ui/ for the shapes and materials that differ.

const FILE := "user://settings.cfg"       ## Options saves the choice here. It is read here too, because everything else asks for colours right away.
static var ACTIVE: String = _saved()
static var CLEAR := bool(_kept("clear_colours", false))   ## tank colours that stay apart with any kind of colour blindness, in every theme
static var MARKS := bool(_kept("shapes", false))          ## a shape on every name and health bar as well as the colour, see UiMark

## Chosen by working out how they look with red, green and blue colour blindness: they also differ in how light they are.
## Same order as the normal ones: orange, blue, pink, yellow. A theme can have its own under "clear".
const CLEAR_TEAMS := ["cf4312", "2f60e6", "ffabe0", "ffe92e", "ffffff"]

const ALL := {
	"cardboard": {  # cut, folded and taped together on a desk
		"name": "Cardboard Craft", "text": "Cut, folded and taped together on a craft table.",
		"teams": ["f2702a", "38a9e0", "ee5f96", "f8cf3a", "ffffff"],
		"line": "f7f1e2", "line_width": 0.75,       # outline colour, and how thick compared with the cartoon style
		"ink": "5d3a20", "paper": "f7f1e2", "board": "c08a55", "board_light": "d6a570", "tape": "e8cf94",
		"blast": ["ff5a2c", "ffa62c", "ffe36a"], "frost": ["6cc4ea", "b5e6f8", "ffffff"], "potion": "7bdc4a",
		"sides": ["ffb52e", "5b7cff"],               # 2v2: Team Sun, Team Storm
		"coarse": true,                              # few-sided meshes, like folded paper
		"flash": 0.25,                               # strength of light flashes from spells
		"mark": "fffdf6", "ward": "dff8ff",          # your own tank's ring on the floor and other pale marks; the ward bubble
	},
	"night": {  # glowing runes, bolts that light the floor
		"name": "Midnight Magic", "text": "Glowing runes and crystals after dark.", "like": "cartoon",
		"teams": ["ff7a24", "2fc4ff", "ff4fa0", "ffe23a", "ffffff"],
		"line": "0a0818", "line_width": 0.8,
		"ink": "140f2e", "paper": "ece8ff", "board": "4a3f86", "board_light": "5d50a0", "tape": "9a7cff",
		"blast": ["ff5a2c", "ffa62c", "ffe36a"], "frost": ["4fb4ff", "a5e2ff", "ffffff"], "potion": "7bff5a",
		"sides": ["ffb52e", "6f86ff"],
		"coarse": false,
		"flash": 1.3,
	},
	"ink": {  # an old book: flat colour, ink outlines and hatched shadows
		"name": "Living Manuscript", "text": "Drawn in ink on the pages of an old spellbook.", "like": "cardboard",
		"teams": ["cc461a", "2458bc", "c23a7c", "e8ae1e", "fffaf0"],
		"line": "24130e", "line_width": 1.05,
		"ink": "3a2015", "paper": "f6e9c8", "board": "d9c08a", "board_light": "e6d2a2", "tape": "b8894a",
		"blast": ["c8371f", "e9a21e", "f6e2a0"], "frost": ["3f86b8", "a9d3e4", "fdf8ea"], "potion": "6f9e2c",
		"sides": ["d99a1c", "3a4fc0"],
		"mark": "3a2015", "ward": "4a86c8",
		"coarse": false,
		"flash": 0.0,
	},
	"sweet": {  # hard candy tanks on icing, between walls of chocolate and wafer
		"name": "Sweet Shop", "text": "Candy tanks on icing floors, with walls of chocolate and wafer.", "like": "cartoon",
		"teams": ["ff7a1f", "1fa8f0", "f0468f", "ffd21f", "ffffff"],
		"line": "3b1a14", "line_width": 0.8,
		"ink": "3b1a14", "paper": "fff6e8", "board": "8a5238", "board_light": "a86c48", "tape": "ff9ec0",
		"blast": ["ff4f4f", "ffa03c", "ffe98a"], "frost": ["58c4f0", "b0e8ff", "ffffff"], "potion": "6fe04a",
		"sides": ["ffb52e", "6f86ff"],
		"mark": "fffaf0", "ward": "d8f6ff",
		"coarse": false,
		"flash": 0.0,
	},
	"cartoon": {  # toon shading, dark outlines, glowing bolts. The look we started with, not offered in Settings
		"teams": ["ff8a3c", "5fd4ff", "ff6fa5", "ffe04a", "ffffff"],
		"line": "12303a", "line_width": 1.0,
		"ink": "12303a", "paper": "f6ecd6", "board": "c98d4f", "board_light": "dcae78", "tape": "ffd15c",
		"blast": ["ff7a2c", "ffa62c", "ffe04a"], "frost": ["9fe8ff", "d2f4ff", "ffffff"], "potion": "a6ee5b",
		"sides": ["ffb52e", "5b7cff"],
		"coarse": false,
		"flash": 1.0,
	},
}


const OFFERED: Array[String] = ["cardboard", "night", "ink", "sweet"]   ## what Settings shows, in this order


## The player's choice from last time. TREADFUL_THEME=night in the environment forces one, for tests and pictures.
static func _saved() -> String:
	var forced := OS.get_environment("TREADFUL_THEME")
	if ALL.has(forced):
		return forced
	var cfg := ConfigFile.new()
	var id := str(cfg.get_value("picture", "theme", "")) if cfg.load(FILE) == OK else ""
	return id if OFFERED.has(id) else OFFERED[0]


static func _kept(key: String, otherwise: Variant) -> Variant:
	var cfg := ConfigFile.new()
	return cfg.get_value("access", key, otherwise) if cfg.load(FILE) == OK else otherwise


## Only Options.set_theme() should call this: everything already on screen has to be made again.
static func use(style: String) -> void:
	if ALL.has(style):
		ACTIVE = style


static func is_a(style: String) -> bool:
	return ACTIVE == style


## A colour by name, for example Style.colour("tape").
static func colour(key: String) -> Color:
	return Color(value(key))


static func value(key: String) -> Variant:
	var id := ACTIVE
	while not ALL[id].has(key):
		id = ALL[id].get("like", "cardboard")
	return ALL[id][key]


## Chooses from {"cardboard": ..., "cartoon": ...}. A style that isn't listed gets what the style it is `like` gets, or the first entry.
static func pick(options: Dictionary) -> Variant:
	var id := ACTIVE
	while id != "" and not options.has(id):
		id = ALL[id].get("like", "")
	return options[id] if id != "" else options.values()[0]


static func team(slot: int) -> Color:
	var list: Array = ALL[ACTIVE].get("clear", CLEAR_TEAMS) if CLEAR else ALL[ACTIVE].teams
	return Color(list[clampi(slot, 0, 4)])


## The accent colour of a side in 2v2. 0 is Team Sun, 1 is Team Storm.
static func side(team_no: int) -> Color:
	return Color(ALL[ACTIVE].sides[clampi(team_no, 0, 1)])
