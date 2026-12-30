extends Node
## All of the game's sound and music. Add one of these to the main scene, then:
##   follow(snapshot, roster, me)  every frame. Empty dictionaries mean "in the menus".
##   play_event(event)             for each game event, at the moment it is shown.
##   ui("click")                   for menu and card sounds. See UI below for the names.
##   set_replay(true / false)      around the final-kill replay.
##   place("quest") / place("")    while the solo adventure's map or cards are up, and after.
##   set_volume("Music" or "Sfx", 0..1) and set_muted(true / false).
## The sounds and music are made by the scripts in audio/source/.

## How loud each sound is, in decibels. This is the place to rebalance the mix.
const SOUNDS := {
	"soul_out": -11.0, "soul_send": -8.0, "bite": -15.0, "castle_bounce": -6.0, "cling": -11.0, "fling": -9.0,
	"cast_1": -11.0, "cast_2": -11.0, "cast_3": -11.0, "cast_fire": -11.0, "cast_ice": -11.0, "cast_ghost": -13.0, "cast_rapid": -12.0, "cast_heavy": -9.0,
	"cast_round": -14.0, "cast_tiny": -19.0, "cast_quick": -18.0, "cast_slow": -15.0, "cast_late": -17.0, "cast_pay": -8.0,
	"cast_stream_1": -16.0, "cast_stream_2": -16.0, "cast_stream_3": -16.0, "cast_stream_4": -16.0, "ward_shove": -7.0, "ward_chill": -10.0, "blink": -8.0,
	"hit_1": -8.0, "hit_2": -8.0, "hit_3": -8.0, "hit_me": -5.0, "ram": -5.0, "tick_1": -20.0, "tick_2": -20.0, "tick_3": -20.0, "fizz": -17.0,
	"boom_1": -5.0, "boom_2": -5.0, "boom_3": -5.0, "boom_big": -2.0, "boom_ice": -5.0, "freeze": -8.0,
	"ward": -10.0, "ward_ready": -15.0, "reflect": -4.0, "heal": -9.0, "spare": -5.0, "council": -3.0, "die": -3.0,
	"wall": -5.0, "hop": -12.0, "land": -9.0, "swap": -9.0, "swap_warn": -13.0, "meteor_fall": -10.0, "mine_drop": -14.0, "lava_warn": -9.0,
	"count": -6.0, "go": -4.0, "final_kill": 0.0, "slow_beat": -4.0, "replay": -9.0,
	"deal": -10.0, "flip": -10.0, "hover": -20.0, "pick": -7.0, "pick_part": -6.0, "pick_rule": -5.0, "fuse": -3.0,
	"taunt_0": -5.0, "taunt_1": -5.0, "taunt_2": -5.0, "taunt_3": -5.0,
	"click": -11.0, "back": -12.0, "error": -16.0, "join": -9.0, "leave": -11.0, "clock": -12.0, "score": -10.0, "award": -6.0,
	"stick": -13.0, "leap": -11.0, "eat": -11.0, "owl": -13.0, "snack": -8.0, "potato": -7.0, "pop": -9.0, "shock": -4.0, "fuse_tick": -10.0, "fall": -9.0, "bump": -19.0, "tube": -14.0,
	"letter_hit": -9.0, "letter_fall": -6.0, "wear_hat": -9.0, "wear_paint": -10.0, "wear_face": -12.0, "wear_wand": -10.0, "wear_all": -9.0,
	"ready": -10.0, "code": -9.0, "achievement": -12.0, "round_point": -7.0, "double_kill": -6.0,
	"boss_enter": -2.0, "boss_die": -2.0, "boss_step": -5.0, "hit_heavy_1": -5.0, "hit_heavy_2": -5.0, "hit_heavy_3": -5.0, "kill_crack": -6.0,
	"train_hit": -4.0, "train_whistle": -12.0, "spring": -7.0, "gate_slam": -14.0, "gate_open": -20.0, "trap_open": -17.0, "trap_shut": -17.0,
	"hat_on": -5.0, "hat_drop": -11.0, "hat_back": -12.0, "hat_tick": -10.0, "back_in": -14.0,
	"muddle": -11.0, "fumble": -12.0, "puff": -13.0, "sign": -14.0, "kick": -4.0, "clang": -13.0, "gnome_plant": -14.0, "gnome_cast": -15.0, "gnome_break": -11.0,
	"bubble": -9.0, "vanish": -10.0, "lap": -14.0, "quake": -3.0, "quake_warn": -6.0, "star": -9.0, "loan": -11.0,
	"boss_in_king": -5.0, "boss_in_frost": -5.0, "boss_in_baron": -6.0, "boss_in_gnome": -5.0, "boss_in_bounce": -5.0, "boss_in_pinwheel": -6.0, "boss_in_vacuum": -4.0, "boss_in_recycler": -3.0,
	"boss_wind_king": -8.0, "boss_wind_frost": -8.0, "boss_wind_baron": -9.0, "boss_wind_gnome": -11.0, "boss_wind_bounce": -10.0, "boss_wind_pinwheel": -8.0, "boss_wind_vacuum": -9.0,
	"boss_hit_king": -7.0, "boss_hit_frost": -8.0, "boss_hit_baron": -7.0, "boss_hit_gnome": -9.0, "boss_hit_bounce": -8.0, "boss_hit_pinwheel": -8.0, "boss_hit_vacuum": -9.0,
	"boss_blast": -3.0, "boss_angry": -2.0, "boss_crack": -3.0,
	"boss_out_king": -5.0, "boss_out_frost": -5.0, "boss_out_baron": -6.0, "boss_out_gnome": -5.0, "boss_out_bounce": -5.0, "boss_out_pinwheel": -6.0, "boss_out_vacuum": -4.0, "boss_out_recycler": -4.0,
	"quest_step": -11.0, "quest_open": -9.0, "quest_chest": -8.0, "quest_heal": -9.0, "quest_heart": -7.0, "find": -12.0, "find_clock": -10.0, "find_box": -8.0,
	"rubble": -10.0, "boulder": -5.0, "stone_break": -7.0, "squash": -8.0, "swing": -11.0, "double_pop": -7.0, "switch": -11.0, "rabbit": -8.0,
	"ghost": -6.0, "rise": -5.0, "rites": -4.0, "fade": -8.0, "haunt": -8.0,
	"plant": -14.0, "wilt": -12.0, "compost": -8.0, "chomp": -6.0, "flower_cast_1": -14.0, "flower_cast_2": -14.0, "flower_cast_3": -14.0,
	"axel": -8.0, "stuck": -7.0, "chime": -13.0,
	"riff_1": -9.0, "riff_2": -9.0, "riff_3": -9.0, "flop": -15.0, "feedback": -8.0, "power_chord": -6.0, "bass_drop": -6.0,
	"shield_up": -11.0, "shield_down": -14.0, "shield_catch": -9.0, "shield_throw": -7.0, "shield_bounce": -8.0, "shield_home": -10.0, "shield_call": -13.0, "shield_pour": -7.0,
	"fizz_2": -17.0, "fizz_3": -17.0, "fizz_4": -17.0, "hop_2": -12.0, "hop_3": -12.0, "land_2": -9.0, "land_3": -9.0, "reflect_2": -4.0, "reflect_3": -4.0,
	"friend_back": -9.0, "friend_out": -12.0, "line_lost": -9.0, "line_back": -9.0, "new_host": -7.0, "friend_ready": -13.0, "all_ready": -9.0, "rematch": -6.0, "chat_open": -16.0,
	"say_00": -8.0, "say_01": -8.0, "say_02": -8.0, "say_03": -8.0, "say_04": -8.0, "say_05": -8.0, "say_06": -8.0, "say_07": -8.0, "say_08": -8.0, "say_09": -8.0, "say_10": -8.0, "say_11": -8.0, "say_12": -8.0, "say_13": -8.0, "say_14": -8.0, "say_15": -8.0, "say_16": -8.0, "say_17": -8.0, "say_18": -8.0, "say_19": -8.0, "say_20": -8.0, "say_21": -8.0, "say_22": -8.0, "say_23": -8.0, "say_24": -8.0, "say_25": -8.0, "say_26": -8.0, "say_27": -8.0, "say_28": -8.0,
	"react_0": -8.0, "react_1": -8.0, "react_2": -8.0, "react_3": -9.0, "call_0": -8.0, "call_1": -8.0, "call_2": -8.0, "call_3": -6.0,
	"throw": -19.0, "bonk_0": -12.0, "bonk_1": -14.0, "bonk_2": -12.0, "rescue": -5.0, "rescue_tick": -8.0, "oop": -8.0, "zap": -11.0, "five": -8.0,
	"ball_in": -7.0, "ball_two": -5.0, "thump": -7.0, "thump_2": -7.0, "thump_3": -7.0, "splash": -5.0, "pot_shut": -4.0, "two_left": -6.0,
	"fame": -9.0, "owe": -10.0, "pay": -16.0, "steal": -7.0, "health_deal": -8.0, "pain": -15.0, "hug": -8.0, "picnic": -9.0, "picnic_up": -12.0, "rope": -20.0,
	"cast_4": -11.0, "cast_5": -11.0, "cast_6": -11.0, "cast_rapid_2": -12.0, "cast_rapid_3": -12.0, "cast_rapid_4": -12.0, "hit_4": -8.0, "hit_5": -8.0,
	"fuse_tick_2": -10.0, "fuse_tick_3": -10.0, "final_kill_2": 0.0, "final_kill_3": 0.0, "gasp": -7.0, "close_call": -9.0, "keg": -2.0, "keg_2": -2.0, "keg_back": -14.0, "door_rattle": -7.0, "door_shake": 0.0, "sheet_crack": -1.0, "sheet_fall": -5.0, "gun_fuse": -13.0, "gun": -5.0,
	"twist": -12.0, "twist_back": -4.0, "twist_table": -7.0, "twist_cold": -9.0, "twist_awake": -7.0, "twist_main": -9.0, "twist_again": -9.0, "twist_wanted": -13.0, "twist_first": -5.0, "twist_rescue": -10.0, "twist_slip": -10.0, "twist_hurry": -5.0, "twist_super": -3.0, "twist_thin": -3.0, "twist_all_in": -3.0, "bounty": -7.0,
	"cheer": -13.0, "cheer_2": -13.0, "crowd_ooh": -14.0, "crowd_hush": -13.0, "crowd_win": -8.0, "crowd_loop": -24.0,
	"bell_hit": -12.0, "door_up": -15.0, "door_down": -18.0, "tick_4": -20.0, "tick_5": -20.0, "bump_2": -19.0, "bump_3": -19.0, "wall_2": -5.0,
	"weight": -9.0, "ice_land": -11.0, "hit_shield": -5.0, "hit_stone": -4.0, "picnic_loop": -25.0,
	"ghost_loop": -23.0, "shield_loop": -19.0, "skate_loop": -24.0, "engine_loop": -26.0, "lava_loop": -14.0, "hole_loop": -14.0, "fire_loop": -8.0,
	"belt_loop": -24.0, "arm_loop": -22.0, "slide_loop": -24.0, "train_loop": -17.0, "planet_loop": -25.0, "fan_loop": -23.0, "turn_loop": -23.0, "hand_loop": -20.0,
	"cast_handful": -13.0, "cast_boomer": -13.0, "pan_bonk": -8.0, "hop_burst": -6.0, "potion": -5.0, "hug_big": -5.0, "shark": -5.0, "hat_tip": -9.0,
	"trophy_take": -7.0, "trophy_drop": -2.0, "trophy_back": -9.0, "ring_take": -7.0, "ring_tick": -3.0, "gem_take": -9.0, "gem_next": -11.0, "bell_point": -6.0, "goal_near": -2.0, "goal_won": -1.0,
	"couple": -9.0, "derail": -7.0, "runaway": -7.0, "dive": -8.0, "surface": -4.0, "torpedo": -8.0, "grab": -6.0, "whirlpool": -8.0, "rewind": -7.0, "cuckoo": -14.0, "bomb_tick": -3.0, "rule_out": -8.0,
	 "gust": -9.0, "tide": -3.0, "slurp": -10.0, "paint": -3.0, "star_take": -8.0, "gate_pass": -7.0, "race_won": -2.0, "pinata_hit": -4.0, "pinata_won": -3.0,
	"mode_teams": -4.0, "mode_chaos": -5.0, "mode_hat": -3.0, "mate_down": -5.0, "boss_weak": -4.0, "nibble": -11.0, "squish": -10.0,
}
## Each fusion's own sound and its loudness, by the fusion's name in Cards.FUSIONS. One without an entry only gets the big chord.
const FUSIONS := {
	"Ring of Ruin": ["fusion_00", -6.0], "Wasp Nest": ["fusion_01", -6.0], "Snow Globe": ["fusion_02", -6.0],
	"Hex Hose": ["fusion_03", -7.0], "Haunted Moon": ["fusion_04", -7.0], "Count Truckula": ["fusion_05", -6.0],
	"Pinball Wizard": ["fusion_06", -7.0], "Potion Stomp": ["fusion_07", -6.0], "Disco Tank": ["fusion_08", -5.0],
	"Angry Cactus": ["fusion_09", -7.0], "Wizard Council": ["fusion_10", -6.0], "Angry Hornet": ["fusion_11", -9.0],
	"Unholy Water": ["fusion_12", -6.0], "Pressure Cooker": ["fusion_13", -8.0], "Scorpion Tank": ["fusion_14", -6.0],
	"Broken Record": ["fusion_15", -6.0], "Bad Wallpaper": ["fusion_16", -6.0], "Freezer Burn": ["fusion_17", -6.0],
	"The Big One": ["fusion_18", -3.0], "Bad Trade": ["fusion_19", -6.0], "Snake Charmer": ["fusion_20", -7.0],
	"Bolt Buffet": ["fusion_21", -6.0], "Return Policy": ["fusion_22", -6.0], "Owl Parliament": ["fusion_23", -6.0],
	"Burning Rubber": ["fusion_24", -7.0], "Grand Finale": ["fusion_25", -5.0], "Nervous Wreck": ["fusion_26", -7.0],
	"Poltergeist": ["fusion_27", -7.0], "Trojan Tank": ["fusion_28", -5.0],
	"Tongue Twister": ["fusion_29", -7.0], "Overthinking": ["fusion_30", -7.0], "Brain Freeze": ["fusion_31", -7.0],
	"Pickpocket": ["fusion_32", -7.0], "Pop Quiz": ["fusion_33", -5.0], "Swift Kick": ["fusion_34", -5.0],
	"Double or Nothing": ["fusion_35", -6.0], "Leaf Blower": ["fusion_36", -7.0], "Encore": ["fusion_37", -6.0],
	"Full Kitchen": ["fusion_38", -8.0], "Smoke Bomb": ["fusion_39", -6.0], "Garden Party": ["fusion_40", -8.0],
	"Pop Star": ["fusion_41", -6.0], "Getaway Car": ["fusion_42", -7.0], "Sunday Sniper": ["fusion_43", -5.0],
	"Now You See Me": ["fusion_44", -6.0], "Speeding Ticket": ["fusion_45", -7.0], "Cold Front": ["fusion_46", -7.0],
	"Steamroller": ["fusion_47", -6.0], "Pocket Sand": ["fusion_48", -7.0], "Drumroll": ["fusion_49", -7.0],
	"Popcorn Machine": ["fusion_50", -7.0], "Second Helping": ["fusion_51", -7.0], "Get Lost": ["fusion_52", -6.0],
	"Revenge Season": ["fusion_53", -7.0], "Walk-In Freezer": ["fusion_54", -7.0], "Parting Gift": ["fusion_55", -6.0],
	"Mosquito Bite": ["fusion_56", -8.0], "Special Delivery": ["fusion_57", -6.0], "Bouncy Castle": ["fusion_58", -7.0], "Fridge Magnet": ["fusion_59", -6.0],
	"Talent Agent": ["fusion_60", -7.0], "Tank Robbery": ["fusion_61", -6.0], "Group Therapy": ["fusion_62", -6.0],
}
const UI := ["hover", "click", "back", "error", "deal", "flip", "pick", "fuse", "award", "score", "join", "leave", "clock",
	"letter_hit", "letter_fall", "wear_hat", "wear_paint", "wear_face", "wear_wand", "wear_all", "ready", "code", "achievement", "cast_1", "land",
	"quest_step", "quest_open", "quest_chest", "quest_heal", "quest_heart", "quest_won", "quest_over",
	"line_lost", "line_back", "new_host", "friend_ready", "all_ready", "rematch", "chat_open",
	"boss_enter", "boss_step", "boss_die", "hat_on", "hat_drop", "eat", "pop", "vanish", "council", "kick"]  # the last two lines: the title and the story
const MUSIC_DB := {"lobby": -7.0, "battle": -6.0, "showdown": -6.0, "boss": -6.0, "boss_quick": -6.0, "boss_haunt": -6.0, "boss_final": -5.0, "ball": -6.0, "romp": -6.0, "creep": -6.0, "duet": -6.0, "mayhem": -6.0, "swagger": -6.0, "trail": -6.0, "draft": -6.0, "quest": -6.0}
## Music in layers that play exactly in step. The first always sounds, and _mix_layers() fades the others.
const LAYERS := {"lobby": ["lobby_a", "lobby_band"], "battle": ["battle_base", "battle_mid", "battle_heat", "battle_peak", "moment_duel", "moment_pulse"],
	"romp": ["romp_base", "romp_mid", "romp_heat", "romp_peak", "moment_duel", "moment_pulse"], "creep": ["creep_base", "creep_mid", "creep_heat", "creep_peak", "moment_duel", "moment_pulse"],
	"duet": ["duet_base", "duet_mid", "duet_heat", "duet_peak", "moment_duel", "moment_pulse"], "mayhem": ["mayhem_base", "mayhem_mid", "mayhem_heat", "mayhem_peak", "moment_duel", "moment_pulse"],
	"swagger": ["swagger_base", "swagger_mid", "swagger_heat", "swagger_peak", "moment_duel", "moment_pulse"], "trail": ["trail_base", "trail_mid", "trail_heat", "trail_heat", "moment_duel", "moment_pulse"],
	"showdown": ["showdown_a", "showdown_decider", "showdown_crown"], "boss": ["boss_a", "boss_rage"],
	"boss_quick": ["boss_quick_a", "boss_quick_rage"], "boss_haunt": ["boss_haunt_a", "boss_haunt_rage"], "boss_final": ["boss_final_a", "boss_final_rage"]}
## How a round may open, never the same way twice in a row: with everything, with drums until the first hit, or with the tune alone
## until then. The numbers are the seconds after which the rest comes in anyway: four bars and two.
enum Opening { ALL, DRUMS, TUNE }
const OPENS := [0.0, 6.95, 3.48]
## Every boss in the order of the roster's "boss_kind": the end of its sounds' names, its music, and how high it roars.
const BOSSES := [["king", "boss", 1.0], ["frost", "boss_haunt", 1.15], ["baron", "boss", 0.95], ["gnome", "boss", 1.05],
	["bounce", "boss_quick", 1.1], ["pinwheel", "boss_quick", 1.3], ["vacuum", "boss_haunt", 0.9], ["recycler", "boss_final", 0.8]]
const STING_DB := -4.0
## The tunes of an ordinary round. They share one speed, so a Tour Van needn't know which one plays. These places have their own,
## the others take turns (TURNS), and none plays twice in a row.
const TUNES := ["battle", "romp", "creep", "duet", "mayhem", "swagger", "trail"]
const TURNS := ["battle", "romp", "creep"]
## A mode's own tune, by its id in Modes.LIST. It opens the match and then plays every other round.
const MODE_TUNE := {"teams": "duet", "chaos": "mayhem", "hat": "swagger"}
const TUNE_OF := {"rail": "romp", "fair": "romp", "space": "creep", "haunt": "creep"}
## What there is to hear around each kind of map, by Maps.scene() or Maps.place(): the loops around_NAME.ogg from around.py.
const AROUND := {"garden": "garden", "kitchen": "kitchen", "school": "school", "workshop": "workshop", "craft": "workshop",
	"rail": "rail", "space": "space", "haunt": "haunt", "fair": "fair"}
const AROUND_DB := -9.0
## Loops of the pieces of a map: heard from where they are, and better the closer they come.
const PIECES := ["belt_loop", "arm_loop", "slide_loop", "planet_loop", "fan_loop", "turn_loop", "train_loop", "hand_loop"]
## Events that simply play one sound where they happen.
const SIMPLE := {"CALL": "ready", "STICK": "stick", "LEAP": "leap", "EAT": "eat", "OWL": "owl", "SNACK": "snack", "POTATO": "potato", "POP": "pop",
	"FALL": "fall", "BUMP": "bump", "TUBE": "tube",
	"TRAIN": "train_hit", "SPRING": "spring", "BACK": "back_in",
	"MUDDLE": "muddle", "FUMBLE": "fumble", "SIGN": "sign", "KICK": "kick", "CLANG": "clang", "BUBBLE": "bubble", "VANISH": "vanish", "LAP": "lap",
	"STAR": "star", "LOAN": "loan", "BOULDER": "boulder", "SQUASH": "squash", "DOUBLE": "double_pop", "SWITCH": "switch",
	"GHOST": "ghost", "HAUNT": "haunt", "CHOMP": "chomp", "SHARK": "shark", "TIP": "hat_tip",
	"SQUEAK": "flop", "FEEDBACK": "feedback", "CHORD": "power_chord", "BASS": "bass_drop", "AXEL": "axel", "STUCK": "stuck",
	"THROW": "puff", "BONK": "fumble",
	"SOUL": "soul_out", "SEND": "soul_send", "BITE": "bite", "BOING": "castle_bounce", "CLING": "cling", "FLING": "fling",
	"DERAIL": "derail", "RUNAWAY": "runaway", "DIVE": "dive", "SURFACE": "surface", "TORPEDO": "torpedo", "GRAB": "grab", "CUCKOO": "cuckoo",
	"RESCUE": "rescue", "OOP": "oop", "ZAP": "zap", "FIVE": "five", "FAME": "fame", "OWE": "owe", "PAY": "pay", "STEAL": "steal", "DEAL": "health_deal", "PAIN": "pain", "HUG": "hug"}
## A deep thud under the heaviest moves of the classes: how loud and how high it is.
const WEIGHT := {"BOULDER": [0.0, 1.0], "HURL": [-5.0, 1.3], "SPILL": [-2.0, 1.1], "RISE": [-3.0, 0.9], "CHOMP": [-1.0, 1.15], "STUCK": [-4.0, 1.25],
	"CHORD": [-3.0, 1.1], "BASS": [2.0, 0.8], "FEEDBACK": [-3.0, 1.2], "SQUASH": [-5.0, 1.3]}
## A point on the way to a map's goal, and reaching it, by the goal's kind. Others use gem_take and goal_won.
const GOAL_POINT := {"bells": "bell_point", "paint": "paint", "tour": "star_take", "race": "gate_pass"}
const GOAL_WON := {"race": "race_won", "pinata": "pinata_won"}
## Treasures of the solo adventure that don't just use find.wav, by their id.
const FINDS := {"clock": "find_clock", "box": "find_box", "loaf": "snack"}
## Sounds with more takes: fizz.wav, fizz_2.wav and so on. Never the same one twice in a row.
const TAKES := {"fizz": 4, "hop": 3, "land": 3, "reflect": 3, "thump": 3, "bump": 3, "cast_rapid": 4, "wall": 2, "final_kill": 3, "keg": 2, "fuse_tick": 3, "cheer": 2}
## How far above D each cast in a row of a Tour Van is, in semitones.
const RIFF := [0, 3, 5, 7, 10, 12, 15, 17]
## Sounds that are heard so often that their pitch wavers a little each time.
const LOOSE := ["thump", "hit_", "hit_me", "boom_", "tick_", "fizz", "hop", "land", "reflect", "ward", "wall", "cast_handful", "cast_boomer", "hop_burst", "potion"]
const VOICES := 28
## The match grows round by round. These go by its stage, see scripts/stakes.gd.
const LIFT := [-2.0, -1.0, 0.0, 0.5, 1.5]             ## How loud the music of a fight is in each stage, in decibels,
const MURMUR := [-12.0, -8.0, -4.0, -1.0, 1.0]        ## the crowd,
const CHEER := [-8.0, -5.0, -3.0, 0.0, 2.0]           ## and its cheers.
const RISER := 3.2                                    ## Seconds in "sting_point" and "sting_decider" before the big chord, which falls on "go".
## Sounds that step back when a lot goes on, unless they are this player's own or right beside them. Dangers and knockouts never do.
const SMALL := ["cast_", "cast_rapid_", "cast_stream_", "cast_round", "cast_tiny", "cast_quick", "cast_slow", "cast", "flower_cast_", "tick_", "fizz", "hit_", "hop", "land", "ice_land", "cast_handful", "cast_boomer", "hop_burst", "ring_tick", "bump", "thump", "reflect", "ward", "shield_bounce", "shield_catch",
	"shield_home", "shield_call", "boom_", "plant", "wilt", "flop", "riff_", "gnome_cast", "gnome_plant", "pay", "throw", "bonk_"]
const CALM := 2.5             ## How much may go on before they do. See _bustle.
const NEAR := 170.0           ## What counts as right beside this player's tank.
const SAME_SOUND_GAP := 45    ## Milliseconds before the same sound may play again.
const FUSE_HIT := 0.72        ## Seconds into fuse.wav where the big chord lands.
const TAUNT_PITCH := [1.0, 0.8, 1.25, 0.92]  ## Every wizard has their own voice.
const SLOW := 0.5             ## Speed of sound and music during the final kill.

var _streams := {}
var _voices: Array[AudioStreamPlayer2D] = []
var _flat: Array[AudioStreamPlayer] = []      # not placed in the arena: menus, countdown, stings
var _engines: Array[AudioStreamPlayer2D] = []
var _loops := {}
var _tracks := {}
var _syncs := {}
var _stage := 0               # of the match, a Stakes.Stage
var _risen := false           # it has been heard in this countdown
var _rise: AudioStreamPlayer  # the last seconds before a round that can decide the match
var _bustle := 0.0            # how much was heard in the last half second
var _bustle_at := 0           # when that was worked out, in milliseconds
var _by_me := false           # the event being played is this player's own doing
var _amount := {}             # "track layer" -> 0..1
var _low_pass: AudioEffectLowPassFilter
var _dip: AudioEffectCompressor
var _sting: AudioStreamPlayer
var _last := {}               # sound -> when it last played, in milliseconds
var _crowd := {}              # sound -> how often it was heard just now
var _take := {}               # sound -> which take of it played last
var _guards := {}             # the slots of those who hold up a shield
var _swings := {}             # the id of a wrecking ball -> when it was last heard, in milliseconds

var _snap := {}
var _roster := {}
var _me := -1
var _ph := -2                # none yet, so the first follow() always counts as a change
var _tm := 0.0
var _was := {}                # the last frame, to notice what changed
var _track := ""              # which music should be playing
var _level := {}              # track -> 0..1
var _fight_t := 0.0
var _wait := 0.0              # hold the next track back while a sting plays
var _duck := 0.0              # seconds left of quieter music
var _speed := 1.0
var _cutoff := 20000.0
var _slow := false
var _replay := false
var _fuse_at := -9999
var _flavour_at := 0
var _stats := {}
var _tank_seen := {}
var _engine_pitch := {}
var _potato := -1            # who holds the hot potion
var _next_tick := 0.0
var _next_hat := 0.0
var _here := {}              # colour slot -> "in", "away" or "bot", to hear friends drop out and come back
var _ready_now := []          # the slots of the guests who are ready for the next match
var _waited := false          # _ready_now holds what the last frame showed
var _next_rescue := 0.0
var _people := -1            # players in the lobby, -1 when not there
var _cast_at := {}           # colour slot -> when it last cast, in milliseconds
var _streak := {}            # colour slot -> how many casts came close together
var _charged_at := {}        # colour slot -> when it last had something saved up, in milliseconds
var _kills := {}             # colour slot -> when it last got someone, in milliseconds
var _tempo := 1.0
var _winds := []              # how long each boss winds up, in seconds, if the game says
var _twists := []             # the ids in Twists.LIST, if the game has twists
var _twist := ""              # which one this round has
var _finds := []              # the ids in Treasures.LIST, if the game has treasures
var _entrance := 2            # what the boss of this round has played: 0 nothing, 1 the stomps, 2 its own sound too
var _since_count := 0.0
var _clock := 0.0             # the game clock, in seconds
var _clock_was := 0.0
var _clock_speed := 1.0       # how fast it runs: more than 1 when bots finish a round without you, 0 while paused
var _astray := 0.0            # seconds that the music has been far off the beat
var _steer := 1.0             # what brings the music back in step with the game clock
var _place := ""             # "quest" while the adventure map is up
var _map := -1
var _opening := Opening.ALL
var _blood := false           # someone has been hit this round
var _left := {}               # colour slot -> share of health left, 0 once out. Kept after the round, for its last tune
var _duel := false            # only two are left who fight each other
var _duel_in := -1.0          # seconds until the drums of the last two come in, after the fill. -1: they don't
var _gasping := false         # and both of them are nearly done for
var _scare := 0.0             # seconds that this player's tank has been nearly done for
var _scared := false          # ... and that it was heard. Again only once the tank has recovered
var _push := 0.0              # how much the end of a round speeds up the music, 0 to 1
var _first_out := -1          # who was knocked out first
var _fill: AudioStreamPlayer
var _tune := ""               # which of TUNES played last
var _turn := -1               # how many of the TURNS have been
var _told := {}               # who has been announced as close to the goal of this round's map
var _tides := 0               # how often lava has come in this round
var _gust := 0.0              # how far the clock was between two gusts of Windy Day, in seconds
var _potion_at := -9999       # when a starter's potion last went off, in milliseconds,
var _potions := 0             # and how many have gone off one after the other
var _landing := -1.0          # seconds that a track has been waiting to start, so that it reaches a new part on "go". -1: it isn't
var _go_at := 0               # when the countdown will end, in milliseconds
var _to_go := -1.0            # how long the countdown still takes, once that is known
var _around: AudioStreamPlayer
var _surroundings := {}       # name -> stream
var _where := ""              # which of them plays
var _has_scenes := (Maps as Script).get_script_method_list().any(func(m): return m.name == "scene")
var _kegs := {}               # position in the map's solids -> its middle
var _sheets := {}             # pieces of floor that drop out for good
var _rings := {}              # a bell's position -> those of its doors
var _armed := {}              # the bells that fire a gun, by their position
var _keg_at := -9999          # when one last blew up, in milliseconds
var _bell_doors := {}         # position in the map's solids -> its middle
var _doors := 0               # "broken" of the last frame, for the doors that a bell moves
var _doors_known := false
var _creak := {}              # a pair of tied tanks -> how far apart they were when their rope last creaked
var _timed := []              # the pieces of this map that come, go, open or shut by the clock
var _open := {}              # which of those were open or on their way a moment ago
var _pieces := {}            # which kinds of moving or pushing pieces this map has


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	if ResourceLoader.exists("res://scripts/treasures.gd"):
		_finds = load("res://scripts/treasures.gd").get_script_constant_map().LIST.map(func(f): return f.id)
	if ResourceLoader.exists("res://scripts/twists.gd"):
		_twists = load("res://scripts/twists.gd").get_script_constant_map().LIST.map(func(t): return t.id)
	if ResourceLoader.exists("res://scripts/bosses.gd"):
		_winds = load("res://scripts/bosses.gd").get_script_constant_map().LIST.map(func(b): return b.get("wind", 1.0))
	for s in SOUNDS:
		_streams[s] = _sound(s)
	for f in FUSIONS.values():
		_streams[f[0]] = _sound(f[0])
	for s in SOUNDS.keys().filter(func(k): return k.ends_with("_loop")):
		var w: AudioStreamWAV = _streams[s]
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = roundi(w.get_length() * w.mix_rate)
	for i in VOICES:
		_voices.append(_placed("Sfx"))
	for i in 10:
		_flat.append(_plain("Sfx"))
	for i in Sim.MAX_PLAYERS:
		var e := _placed("Sfx")
		e.stream = _streams.engine_loop
		_engines.append(e)
	for s in SOUNDS.keys().filter(func(k): return k.ends_with("_loop") and k != "engine_loop"):
		_loops[s] = _placed("Sfx") if s in PIECES else _plain("Sfx")
		_loops[s].stream = _streams[s]
	_around = _plain("Sfx")
	for s in AROUND.values():
		var o: AudioStreamOggVorbis = load("res://audio/sfx/around_%s.ogg" % s)
		o.loop = true
		_surroundings[s] = o
	_sting = _plain("Music")
	_sting.volume_db = STING_DB
	_rise = _plain("Music")
	_rise.volume_db = STING_DB
	_fill = _plain("Music")
	_fill.volume_db = STING_DB - 2.0
	_fill.stream = _song("sting_duel")
	for s in ["draft", "quest", "ball"]:
		_tracks[s] = _plain("Music")
		_tracks[s].stream = _song(s)
	for s in LAYERS:
		var sync := AudioStreamSynchronized.new()
		sync.stream_count = LAYERS[s].size()
		for i in LAYERS[s].size():
			sync.set_sync_stream(i, _song(LAYERS[s][i]))
			sync.set_sync_stream_volume(i, 0.0 if i == 0 else -80.0)
		_syncs[s] = sync
		_tracks[s] = _plain("Music")
		_tracks[s].stream = sync
	for s in _tracks:
		_level[s] = 0.0


func _make_buses() -> void:
	for b in ["Sfx", "Music"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var music := AudioServer.get_bus_index("Music")
	while AudioServer.get_bus_effect_count(music) > 0:
		AudioServer.remove_bus_effect(music, 0)
	_low_pass = AudioEffectLowPassFilter.new()
	_low_pass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(music, _low_pass)
	var dip := AudioEffectCompressor.new()  # the music steps back a little whenever the fight gets loud
	_dip = dip
	dip.sidechain = "Sfx"
	dip.threshold = -20.0
	dip.ratio = 2.5
	dip.attack_us = 3000.0
	dip.release_ms = 220.0
	AudioServer.add_bus_effect(music, dip)
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var limit := AudioEffectHardLimiter.new()  # ten explosions at once must not crackle
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limit)


func _plain(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _placed(bus: String) -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()  # only for left and right: distance changes nothing
	p.bus = bus
	p.max_distance = 1000000.0
	p.attenuation = 0.0001
	p.panning_strength = 1.2
	add_child(p)
	return p


## Long sounds are packed as .ogg, short ones and loops are .wav.
func _sound(sound: String) -> AudioStream:
	var path := "res://audio/sfx/%s." % sound
	return load(path + ("ogg" if ResourceLoader.exists(path + "ogg") else "wav"))


func _song(song: String) -> AudioStreamOggVorbis:
	var s: AudioStreamOggVorbis = load("res://audio/music/%s.ogg" % song)
	s.loop = not song.begins_with("sting")
	return s


# --- what the game calls ---

## Call every frame with the snapshot being drawn. `me` is this player's colour slot, or -1.
## `now` is the game clock in seconds that this player's own tank follows, if it differs from the snapshot's.
func follow(snap: Dictionary, roster: Dictionary, me: int, now := -1.0) -> void:
	_snap = snap
	_clock = now if now >= 0.0 else snap.get("t", 0) / 1000.0
	_me = me
	if roster != _roster:
		_roster = roster.duplicate(true)
		_stats.clear()
	var ph: int = snap.get("ph", -1)
	var tm: float = snap.get("tm", 0.0)
	var was_tm := _tm
	if ph != _ph:
		_phase_changed(ph)
	_ph = ph
	_look_again(ph)
	_slow = ph == Sim.Ph.OVER and tm > Sim.OVER_TIME - 1.0 and not _replay
	if ph == Sim.Ph.COUNT and _tm > 0.8 and tm <= 0.8:
		_play_flat("count")
	if ph == Sim.Ph.OVER and _tm > Sim.OVER_TIME - 1.0 and tm <= Sim.OVER_TIME - 1.0 and not _scored() and _won(_me, snap.winner):
		_play_flat("round_point")
	if _landing >= 0.0 and ph == Sim.Ph.COUNT and tm < _tm:  # from a host it comes in fifths of a second, rounded
		_to_go = tm + (0.1 if _tm - tm > 0.15 else 0.0)
	if ph == Sim.Ph.COUNT and _stage >= Stakes.Stage.POINT and _track == "showdown" and tm < was_tm and not _rise.playing and not _risen:
		_risen = true
		_rise.stream = _song("sting_decider" if _stage == Stakes.Stage.DECIDER else "sting_point")
		_rise.play(clampf(RISER - tm, 0.0, RISER))
		if _stage == Stakes.Stage.DECIDER:
			_play_flat("crowd_hush")
	_boss_enters(ph)
	_count_people(ph)
	_count_ready(ph)
	var choosing: bool = _roster.get("players", []).any(func(p): return p.offer and p.pick < 0)  # no hurry once all have picked
	if ph == Sim.Ph.DRAFT and choosing and tm < 5.5 and ceili(tm) < ceili(_tm):
		_play_flat("clock", 0.0, 1.0 + 0.06 * (5 - ceili(tm)))
	if _twist == "cold" and ph == Sim.Ph.FIGHT and _tm > 0.0 and tm <= 0.0 and _fight_t > 1.0:
		_play_flat("twist_awake")
	_tm = tm
	_watch(snap)


## `e` is one entry of snapshot.events: [id, type, x, y, a, b, c].
func play_event(e: Array) -> void:
	var at := Vector2(e[2], e[3])
	var a: int = e[4]
	var b: int = e[5]
	var kind: String = Sim.Ev.keys()[e[1]] if e[1] < Sim.Ev.size() else ""
	if kind in ["CAST", "HOP", "LAND"]:
		at = _heard_at(a, at)
	_by_me = a == _me and kind in ["CAST", "HIT", "TICK", "FIZZ", "HOP", "LAND"]
	_play_named(kind, at, a, b, e[6])
	if kind == "POTATO":
		_potato = a
	match int(e[1]):
		Sim.Ev.CAST:
			if b == 1:  # a flower did it
				_play(_one_of("flower_cast", 3), at, 1.5 if a == _me else 0.0, _cast_pitch(a))
			else:
				_play_cast(a, at)
		Sim.Ev.HIT:
			var soft := clampf(12.0 * log(_stat(a, "dmg") / Cards.BASE.dmg) / log(10.0), -7.0, 0.0) if a < Sim.MAX_PLAYERS else 0.0  # weak bolts come in crowds
			var victim := _tank_near(at, 60.0, a)
			if b > 0:  # 1 drove into it, 2 threw a shield, 3 threw or swung a boulder
				_play(["ram", "hit_shield", "hit_stone"][mini(b, 3) - 1], at, 2.0 if a == _me or e[6] == _me else 0.0, randf_range(0.94, 1.06))
			elif victim == _me and _me >= 0:
				_play("hit_me", at, soft)
			else:
				_play(_one_of("hit", 5), at, soft)
		Sim.Ev.TICK:
			if b == 1:  # a thrown shield
				_play("shield_bounce", at, 0.0, randf_range(0.93, 1.07))
			else:
				_play(_one_of("tick", 5), at)
		Sim.Ev.FIZZ:
			_play("fizz", at)
			if b == 1:  # two bolts met
				_play(_one_of("tick", 5), at, 2.0, 1.3)
		Sim.Ev.BOOM:
			if Time.get_ticks_msec() - _keg_at < 60:
				pass  # that was the keg, and it has a sound of its own
			elif b > 0:
				_play("boom_ice", at)
			elif e[6] > 0 and a == roundi(Sim.BREW) and _stat(e[6] - 1, "brew") > 0.0:  # one after the other climbs
				_potions = _potions + 1 if Time.get_ticks_msec() - _potion_at < 400 else 0
				_potion_at = Time.get_ticks_msec()
				_play("potion", at, 0.0, pow(2.0, mini(_potions, 7) * 2.0 / 12.0) * randf_range(0.97, 1.03))
			elif a >= 120:
				_play("boom_big", at)
			else:
				_play(_one_of("boom", 3), at, 0.0, clampf(1.0 + (70.0 - a) * 0.004, 0.85, 1.1))
		Sim.Ev.WARD:
			_play("ward", at, 1.0 if a == _me else -2.0)
		Sim.Ev.REFLECT:
			_play("reflect", at)
		Sim.Ev.HEAL:
			_play("heal", at)
		Sim.Ev.DIE:
			var big := a == _boss()
			_play("boss_die" if big else "die", at, 0.0, 1.0 if big else TAUNT_PITCH[a & 3])
			if big:
				_boss_falls(at)
			if b < Sim.MAX_PLAYERS and b != a:  # someone did this
				_play("kill_crack", at)
				var now := Time.get_ticks_msec()
				if not _replay and now - _kills.get(b, -9999) < 2500:
					_later("double_kill", 0.25)
				_kills[b] = now
			if not _replay and not _roster.has("quest"):  # the wizards around the arena jump for joy, see crowd.gd
				_later("cheer", 0.22, CHEER[_stage])
				if _ph != Sim.Ph.FIGHT:  # that ended the round
					_later("cheer", 1.25, CHEER[_stage] - 2.0)
		Sim.Ev.SPARE:
			_play("council" if b > 0 else "spare", at)
		Sim.Ev.WALL:
			_play("wall", at)
		Sim.Ev.HOP:
			_play("hop", at, 0.0, 1.15 if _stat(a, "r") < 17.0 else 1.0)
			if _stat(a, "popper") > 0.0:
				_play("hop_burst", at, 1.0 if a == _me else -2.0, randf_range(0.95, 1.05))
		Sim.Ev.LAND:
			_play("boss_step" if a == _boss() else "land", at, 3.0 if _stat(a, "stomp") > 20.0 else 0.0)
			if _stat(a, "truck") > 0.0:
				_play("ice_land", at, 2.0 if a == _me else -2.0, randf_range(0.94, 1.06))
		Sim.Ev.SWAP:
			if _stat(a, "blink") > 0.0:
				_play("blink", at)  # it comes from both ends at once, and only the first is heard
			else:
				_play("swap", Vector2(640, 360))
		Sim.Ev.TAUNT:
			_speak(a, b, at)
	if _replay:
		return
	match int(e[1]):
		Sim.Ev.GO:
			_play_flat("go")
		Sim.Ev.OVER:
			_play_flat("final_kill")
			_later("slow_beat", 0.55)
			var close: Array = _snap.get("tanks", []).filter(func(p): return p.alive and p.hp < p.max * 0.15)
			if close and _duel:  # that could have gone either way
				_later("gasp", 0.95)
		Sim.Ev.PICK:
			if b == 1:
				_play_flat("rule_out")
			else:
				_play_pick(a)
		Sim.Ev.FUSE:
			_play_fusion(b)


## Events known by name only, so that this script also runs in a game that does not have them yet.
func _play_named(kind: String, at: Vector2, a: int, b: int, c := 0) -> void:
	if WEIGHT.has(kind) and not (kind == "HURL" and b == 1):
		_play("weight", at, WEIGHT[kind][0] + (2.0 if a == _me else 0.0), WEIGHT[kind][1] * randf_range(0.95, 1.05))
	if kind == "RUBBLE":  # higher with every load
		_play("rubble", at, 2.0 if a == _me else -2.0, 0.85 + 0.12 * _tank(a).get("rubble", 1))
	elif kind == "RISE":
		_play("rites" if b == 1 else "rise", at, 1.0 if a == _me else 0.0)
	elif kind == "FADE":
		_play("fade", at, 1.0 if a == _me else 0.0, 1.0 if b == 1 else 0.85)
	elif kind == "PLANT":
		_play("plant", at, 2.0 if a == _me else -2.0, randf_range(0.94, 1.06) * (1.25 if b == 1 else 1.0))
	elif kind == "WILT":
		_play("compost" if b == 1 else "wilt", at, 0.0, randf_range(0.92, 1.08))
	elif kind == "SHOCK":
		if b != Sim.AROUND:
			_play("shock", at, 2.0 if a == _me else 0.0, randf_range(0.94, 1.06))
		else:  # a ward that shoves or chills whoever is near
			if _stat(a, "space") > 0.0:
				_play("ward_shove", at, 2.0 if _stat(a, "lost") > 0.0 else 0.0)
			if _stat(a, "snap") > 0.0:
				_play("ward_chill", at)
	elif kind == "FIND":
		var sound: String = FINDS.get(_finds[b], "find") if b >= 0 and b < _finds.size() else "find"
		_play(sound, at if at != Vector2.ZERO else Vector2(Sim.W, Sim.H) / 2.0)  # between battles it happens nowhere
	elif kind == "BOSS":
		if b == 3:
			_play("boss_blast", at)
		elif b == 2:
			_play("boss_angry", at, 0.0, BOSSES[_boss_kind()][2] if _boss_kind() >= 0 else 1.0)
		elif c >= 0 and _streams.has("boss_hit_" + BOSSES[mini(c, BOSSES.size() - 1)][0]):
			if b == 1:
				_play("boss_hit_" + BOSSES[c][0], at)
			else:  # these last a second at pitch 1, and have to peak as the attack goes off
				_play("boss_wind_" + BOSSES[c][0], at, 2.5, clampf(1.0 / _winds[c], 0.7, 1.5) if c < _winds.size() else 1.0)
	elif kind == "HUNT":  # a boss's parcels and crates, see sim_hunt.gd
		match b:
			0: _play("sign" if c == Sim.Team.PARCEL else "boss_wind_baron", at, 2.0)
			1: _play("fizz" if a == 255 else "squash", at, 2.0)
			2: _play("pop", at, 2.0)
			3: _play("wall", at, 2.0)
			4:
				_play("kick", at, 3.0)
				_play("boss_crack", at)
			5: _play("boss_blast", at)
			6: _play("kick", at, 3.0)
			7:
				_play("wall", at, 2.0)
				_play("boss_crack", at)
	elif kind == "GNOME":
		_play(["gnome_plant", "gnome_cast", "gnome_break"][clampi(b, 0, 2)], at, 0.0, randf_range(0.94, 1.08))
	elif kind == "PUFF":
		_play("puff", at, 0.0, 0.85 + 0.2 * _tank(a).get("puff", 0))
	elif kind == "QUAKE":
		_play_flat("quake")
	elif kind == "GOAL":
		_play_goal(at, a, b, c)
	elif kind == "HAT":
		_play(["hat_on", "hat_drop", "hat_back"][clampi(b, 0, 2)], at, 2.0 if a == _me and b == 0 else 0.0)
	elif kind == "GUARD":
		_guards[a] = true
		_play("shield_up", at, 2.0 if a == _me else -2.0, randf_range(0.96, 1.04))
	elif kind == "CATCH":  # a step up for every bolt it holds
		_play("shield_catch", at, 2.0 if a == _me else 0.0, pow(2.0, [0, 2, 3, 5, 7, 8, 11, 12][clampi(b - 1, 0, 7)] / 12.0) * 0.85)
		if b >= 8:
			_play("clang", at, 4.0, 1.5)  # full
	elif kind == "HURL":
		_guards.erase(a)
		_play("shield_call" if b == 1 else "shield_throw", at, 2.0 if a == _me else 0.0, randf_range(0.96, 1.04))
	elif kind == "HOME":
		_play("shield_home", at, 2.0 if a == _me else -2.0)
	elif kind == "BEAT":  # a run of casts climbs a scale that fits the music
		var step: int = RIFF[clampi(b - 1, 0, 7)]
		var from := 0 if step < 3 else (3 if step < 5 else 5)
		_play("riff_%d" % (1 if from == 0 else (2 if from == 3 else 3)), at, (2.0 if a == _me else -2.0) + 0.4 * (b - 1), pow(2.0, (step - from) / 12.0), 0.0, a == _me)
	elif kind == "CALL":  # a mark for teammates
		_play("call_%d" % clampi(b, 0, 3), at, 0.0 if a != _me else -4.0)
	elif kind == "THROW":  # from someone who is out of the round, so it stays in the background
		_play("throw", at, 4.0 if a == _me else 0.0, [1.1, 1.0, 0.85][clampi(b, 0, 2)] * randf_range(0.95, 1.05))
	elif kind == "BONK":
		_play("bonk_%d" % clampi(c, 0, 2), at, 5.0 if a == _me else 3.0 if b == _me else -3.0, randf_range(0.92, 1.08))
	elif kind == "NIBBLE":
		_play("nibble", at, 0.0 if a == _me else -8.0, randf_range(0.94, 1.1))
	elif kind == "SQUISH":
		_play("squish", at, 0.0 if _me in [a, b] else -8.0, randf_range(0.92, 1.1))
	elif kind == "BOWL":
		_play_flat("ball_two" if a > 1 and b == 1 else "ball_in")  # b is 0 when a ball returns after a spill
	elif kind == "THUMP":
		var hard := clampf(a / 100.0, 0.0, 1.0)
		_play("thump", at, lerpf(-11.0, 1.0, hard), lerpf(1.2, 0.9, hard))
	elif kind == "SPLASH":
		_play("pot_shut" if c >= 3 else "splash", at, 2.0 if _me in [a, b] else 0.0)
		var pots: Array = _snap.get("pots", [])
		if c >= 3 and pots.size() > 2 and pots.filter(func(p): return p[0] != a and p[2] < 3).size() == 2:
			_later("two_left", 1.2)
	elif kind == "BOUNTY":
		_play_flat("bounty")
	elif kind == "BELL":  # each bell of a map has its own note. The doors it moves are heard in _hear_doors()
		_play("bell_hit", at, 0.0, [1.0, 1.19, 0.89, 1.33][a & 3])
		var doors: Array = _rings.get(a, [])
		if doors:  # they shake for a moment, and then they move
			_play("door_rattle", doors.reduce(func(m, i): return m + _bell_doors[i], Vector2.ZERO) / doors.size())
		if _armed.has(a):
			_play("gun_fuse", at)  # a gun goes off as this ends
	elif kind == "KEG":
		_keg_at = Time.get_ticks_msec()
		_play("keg", at, 0.0, randf_range(0.93, 1.07))
	elif kind == "CRACK":  # several pieces go at the same moment, and one sound does for all
		if b == 2:  # a keg was lit
			_play("fuse_tick", at)
		elif b < 2 and _ready_for("crack", 200):
			_play("sheet_crack" if _sheets.has(a) else "door_shake", Vector2(Sim.W, Sim.H) / 2.0 if _sheets.has(a) else at)
	elif kind == "GUN":
		_play("gun", at, 0.0, randf_range(0.96, 1.04))
	elif kind == "PICNIC":
		_play("picnic_up" if a == 1 else "picnic", at)
	elif kind == "SPILL":
		_play("shield_pour", at)
	elif kind == "COUPLE":  # higher with every wagon
		_play("couple", at, 2.0 if a == _me else -2.0, 0.92 + 0.04 * b)
	elif kind == "REWIND":  # once, from where it arrives
		if b == 1:
			_play("rewind", at, 2.0 if a == _me else 0.0, randf_range(0.97, 1.03))
	elif kind == "HUG" and _stat(a, "daze") > 0.0:
		_play("hug_big", at, 2.0 if a == _me else 0.0)
	elif kind == "CLANG" and b == 1:  # it hit a tank, not a bolt
		_play("pan_bonk", at, 2.0 if a == _me else 0.0, randf_range(0.94, 1.06))
	elif SIMPLE.has(kind):
		var bolt := b == 1 and kind in ["BUMP", "TUBE"]  # smaller things sound higher and quieter
		_play(SIMPLE[kind], at, (2.0 if a == _me else 0.0) - (4.0 if bolt else 0.0), randf_range(0.94, 1.06) * (1.35 if bolt else 1.0))


## What this round's map can be won with besides fighting, {} on most of them. See "win" in maps.gd.
func _goal() -> Dictionary:
	var map: int = _snap.get("map", -1)
	return Maps.LIST[map].get("win", {}) if map >= 0 and map < Maps.LIST.size() else {}


## How close the closest one is to winning that way, 0 to 1. Whoever carries the trophy is well on the way.
func _goal_share() -> float:
	var goal: Array = _snap.get("goal", [])
	if goal.size() < 7:
		return 0.0
	var most := 0.65 if goal[2] > 0 and _goal().get("kind", "") == "trophy" else 0.0
	for p in goal[6]:
		most = maxf(most, p[1] / 200.0)
	return most


## Each kind of goal has a voice of its own. `what` is a SimGoal.Goal, and `points` how many that makes.
func _play_goal(at: Vector2, who: int, what: int, points: int) -> void:
	var kind: String = _goal().get("kind", "gems")
	var louder := 2.0 if who == _me else 0.0
	match what:
		SimGoal.Goal.TAKEN:
			_play("ring_take" if kind == "ring" else "trophy_take", at, louder, TAUNT_PITCH[who & 3] if kind == "ring" else 1.0)
		SimGoal.Goal.DROPPED:
			_play("trophy_drop", at)
		SimGoal.Goal.BACK:
			_play("trophy_back", at)
		SimGoal.Goal.SCORED:
			_play(GOAL_POINT.get(kind, "gem_take"), at, louder, pow(2.0, [0, 2, 4, 5, 7, 9, 11, 12][clampi(points - 1, 0, 7)] / 12.0))
		SimGoal.Goal.WON:
			_play_flat(GOAL_WON.get(kind, "goal_won"))
		SimGoal.Goal.NEXT:
			_play("gem_next", at)
		SimGoal.Goal.TICK:
			if kind == "pinata":  # thinner and thinner paper
				_play("pinata_hit", at, louder, 0.9 + 0.03 * points)
			else:
				_play("ring_tick", at, louder, 0.9 + 0.08 * points)
	if what in [SimGoal.Goal.SCORED, SimGoal.Goal.TICK] and not _told.has(who):
		var left: int = 10 - points if kind == "pinata" else SimGoal.goal_need(_snap.map, _roster.get("mode", 0), _roster.get("players", []).size()) - points if _goal() else 9
		if left <= (3 if kind == "ring" else 1):
			_told[who] = true
			_later("goal_near", 0.4)


## What a wizard says. 0 to 3 are the taunts, 144 to 147 what they think of someone's card, and from 160 on the quick chat's phrases.
func _speak(who: int, what: int, at: Vector2) -> void:
	var sound := "taunt_%d" % (what & 3)
	if what >= 160:
		sound = "say_%02d" % ((what - 160) % 29)
	elif what >= 144:
		sound = "react_%d" % (what & 3)
	_play(sound, at if at != Vector2.ZERO else Vector2(Sim.W, Sim.H) / 2.0, 0.0, TAUNT_PITCH[who & 3] * randf_range(0.96, 1.04))


## Online, a guest may hear who the boss is a moment after the countdown began, so this looks again every frame.
func _boss_enters(ph: int) -> void:
	if ph not in [Sim.Ph.COUNT, Sim.Ph.FIGHT]:
		return
	if _boss() >= 0 or _track.begins_with("boss"):
		var right := _fight_track()
		if right != _track and ph == Sim.Ph.COUNT and _landing < 0.0:
			_landing = 0.0
			_to_go = -1.0
		_track = right
	if ph != Sim.Ph.COUNT or _boss() < 0:
		return
	if _entrance == 0:
		_entrance = 1
		_play_flat("boss_enter", 0.0 if _boss_kind() < 0 else -5.0)
	if _entrance == 1 and _since_count > 0.25 and _boss_kind() >= 0:
		_entrance = 2
		_play_flat("boss_in_" + BOSSES[_boss_kind()][0])


## Cuts off whatever attack it was busy with, then its own last words.
func _boss_falls(at: Vector2) -> void:
	for b in BOSSES:
		for s in ["boss_wind_" + b[0], "boss_hit_" + b[0]]:
			for v in _voices:
				if _streams.has(s) and v.playing and v.stream == _streams[s]:
					v.stop()
	if _boss_kind() >= 0:
		_play("boss_out_" + BOSSES[_boss_kind()][0], at)


## Someone lost `lost` health at once. A layer on top of the HIT event, so big hits sound big. `at` is in the 3D scene.
func hurt(slot: int, lost: float, mine: bool, at: Vector3) -> void:
	if lost < 24.0:
		return
	var k := clampf((lost - 24.0) / 50.0, 0.0, 1.0)
	var place := Vector2(at.x / 0.05 + Sim.W / 2.0, at.z / 0.05 + Sim.H / 2.0)
	_play(_one_of("hit_heavy", 3), place, lerpf(-9.0, 0.0, k) + (2.0 if mine else 0.0), lerpf(1.2, 0.85, k) * (0.8 if slot == _boss() else 1.0))


## Sounds of menus, cards, the title and the tank screen: any name in UI.
func ui(sound: String) -> void:
	if not UI.has(sound):
		push_warning("No menu sound called '%s'" % sound)
	elif sound in ["quest_won", "quest_over"]:
		_play_sting("sting_" + sound, 8.6 if sound == "quest_won" else 4.6)
	elif sound == "fuse":
		if Time.get_ticks_msec() - _fuse_at > 6000:  # the fusion event has usually played it already
			_play_fuse_base()
	else:
		_play_flat(sound, 0.0, randf_range(0.97, 1.03) if sound in ["hover", "deal", "flip"] else 1.0)


## Where the player is when no fight is on: "quest" for the adventure map, "" for anywhere else.
func place(where: String) -> void:
	_place = where


func set_replay(on: bool) -> void:
	if on and not _replay:
		_play_flat("replay")
	_replay = on


func set_volume(bus: String, amount: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(clampf(amount, 0.0, 1.0)))
		AudioServer.set_bus_mute(i, amount <= 0.0)


func set_muted(muted: bool) -> void:
	AudioServer.set_bus_mute(0, muted)


# --- noticing things in the snapshot ---

func _phase_changed(ph: int) -> void:
	_was.clear()
	_swings.clear()
	_guards.clear()
	_tank_seen.clear()
	match ph:
		Sim.Ph.COUNT:
			_track = _fight_tune()
			_landing = 0.0
			_to_go = -1.0
			_new_round()
			if _twist:  # heard before anyone has read it
				_later("twist", 0.3, -6.0 if _mode_id() == "chaos" else 0.0)  # there nearly every round has one
				if SOUNDS.has("twist_" + _twist):
					_later("twist_" + _twist, 1.0)
			_tempo = 1.0 + (0.0 if _track not in TUNES else 0.06 * smoothstep(0.55, 1.0, _closeness()))
			_entrance = 0
			_since_count = 0.0
			_fight_t = 0.0
			_wait = 0.0
			_play_flat("rematch" if _ph == Sim.Ph.WIN else "count")
			if _roster.get("players", []).any(func(p): return _stat(p.c, "truck") > 0.0):
				_play_flat("chime")
		Sim.Ph.FIGHT, Sim.Ph.OVER:
			if _track in ["", "lobby", "draft"]:  # joined halfway through
				_track = _fight_tune()
		Sim.Ph.DRAFT:
			_track = "draft"
			var w: int = _snap.get("winner", -1)
			var sting := _last_word(w)
			_play_sting(sting, 2.6 if sting in ["sting_draw", "sting_win", "sting_lose"] else 3.1)
		Sim.Ph.WIN:
			if not _roster.has("quest"):
				_play_flat("crowd_win")
			_track = "lobby"
			_play_sting("sting_match", 7.6)
		_:
			_track = "lobby"
			_wait = 0.0


func _fight_track() -> String:
	return Beat.track(_roster.get("mode", 0), _boss(), _boss_kind(), _roster.get("target", 5), _roster.get("players", []), _snap.get("twist", -1))


## How far the match is, a Stakes.Stage. A boss doesn't count points, so there it stays in the middle.
func _stage_now() -> int:
	if _boss() >= 0:
		return Stakes.Stage.RISING
	return Stakes.stage(_roster.get("players", []), _roster.get("mode", 0), _roster.get("target", 5), _snap.get("twist", -1))


## Online, the scores can reach a guest a moment after the countdown began.
func _look_again(ph: int) -> void:
	if ph != Sim.Ph.COUNT or _stage == _stage_now():
		return
	_stage = _stage_now()
	if (_track == "showdown") != (_fight_track() == "showdown"):
		_track = _fight_tune()
		_landing = 0.0
		_to_go = -1.0


func _new_round() -> void:
	_stage = _stage_now()
	_risen = false
	_rise.stop()
	var fresh: bool = _roster.get("players", []).all(func(p): return p.wins == 0 and p.get("half", 0) == 0)
	_told.clear()
	_tides = 0
	var hello := "mode_" + _mode_id()
	if fresh and _ph not in [Sim.Ph.OVER, Sim.Ph.DRAFT] and SOUNDS.has(hello) and not _roster.has("quest"):
		_later(hello, 0.45)
	_opening = Opening.ALL if fresh else (_opening + randi_range(1, 2)) % 3 as Opening
	var twist: int = _snap.get("twist", -1)
	_twist = _twists[twist] if twist >= 0 and twist < _twists.size() else ""
	if _twist == "cold":
		_opening = Opening.DRUMS  # nobody can cast yet, see _asleep()
	_blood = false
	_duel = false
	_duel_in = -1.0
	_gasping = false
	_scare = 0.0
	_scared = false
	_first_out = -1
	_left = {}
	_fill.stop()


## The tune at the end of a round says how it went: `winner` had hardly a scratch, or hardly any health.
func _last_word(winner: int) -> String:
	if winner < 0:
		return "sting_draw"
	var mode: int = _roster.get("mode", 0)
	var best := 0.0
	for c in _left:
		if Modes.won(mode, c, winner):
			best = maxf(best, _left[c])
	var story: bool = not _left.is_empty() and Modes.back(mode) <= 0.0 and _boss() < 0  # elsewhere health doesn't tell
	if _me < 0 or Modes.won(mode, _me, winner):
		return "sting_win" if not story else "sting_win_close" if best < 0.25 else "sting_win_clean" if best > 0.75 else "sting_win"
	if story and best < 0.3 and _duel and _first_out != _me:
		return "sting_lose_close"
	return "sting_lose_flat" if story and (best > 0.75 or _first_out == _me and _left.size() > 2) else "sting_lose"


## The twist "Cold Wands": the first seconds of a fight in which nobody can cast.
func _asleep() -> bool:
	return _twist == "cold" and _ph == Sim.Ph.FIGHT and _snap.get("tm", 0.0) > 0.0


## Notices the turns a round takes. The music follows them in _mix_layers().
func _follow_round(dt: float) -> void:
	_push = move_toward(_push, (0.5 if _duel else 0.0) + (0.5 if _gasping else 0.0) if _ph == Sim.Ph.FIGHT else 0.0, dt)
	if _ph != Sim.Ph.FIGHT or _replay or _snap.is_empty():
		_duel_in = -1.0 if _duel_in > 0.0 else _duel_in
		return
	var mode: int = _roster.get("mode", 0)
	var sides := {}
	var up := []
	for p in _snap.tanks:
		var share: float = p.hp / maxf(1.0, p.max) if p.alive else 0.0
		_blood = _blood or share < 0.995
		if share <= 0.0 and _left.get(p.c, 0.0) > 0.0 and _first_out < 0:
			_first_out = p.c
		_left[p.c] = share
		if p.alive:
			up.append(share)
			var side := Modes.side(mode, p.c)
			sides[side if side >= 0 else 10 + p.c] = true
	var last_two: bool = up.size() == 2 and sides.size() == 2 and _boss() < 0 and Modes.back(mode) <= 0.0
	if last_two and not _duel and (_snap.tanks.size() > 2 or up.min() < 0.5):
		_duel = true
		_lead_in()
	elif _duel and up.size() > 2:  # someone was brought back
		_duel = false
		_duel_in = -1.0
	var hanging: bool = _duel and last_two and up.max() < 0.4
	if hanging and not _gasping and not _roster.has("quest") and _ready_for("ooh", 9000):
		_play_flat("crowd_ooh", CHEER[_stage])
	_gasping = hanging
	if _duel_in > 0.0:
		_duel_in = maxf(0.0, _duel_in - dt)
	var mine: float = _left.get(_me, 0.0)
	_scare = _scare + dt if mine > 0.0 and mine < 0.25 else 0.0
	if mine > 0.5:
		_scared = false
	elif mine > 0.0 and mine < 0.2 and not _scared:
		_scared = true
		_play_flat("close_call")


## Two beats of drums, from the next beat on, lead into the last two.
func _lead_in() -> void:
	_duel_in = 0.0
	if not Beat.BPM.has(_track) or _track not in TUNES and _track != "showdown":
		return
	var song: AudioStreamPlayer = _tracks[_track]
	var speed := maxf(0.1, song.pitch_scale)
	var beat: float = 60.0 / Beat.BPM[_track]
	var wait := (beat - fposmod(song.get_playback_position() + AudioServer.get_time_since_last_mix(), beat)) / speed
	_duel_in = wait + 2.0 * beat / speed
	_fill.pitch_scale = Beat.BPM[_track] / 138.0 * speed
	await get_tree().create_timer(wait).timeout
	if _duel and _ph == Sim.Ph.FIGHT:
		_fill.play()


## Which of the ordinary tunes this round gets, if it gets one of them.
func _fight_tune() -> String:
	var track := _fight_track()
	if track != "battle":
		return track
	var map: int = _snap.get("map", -1)
	var own: String = TUNE_OF.get(Maps.place(map), "") if map >= 0 and map < Maps.LIST.size() else ""
	var special: String = "trail" if _roster.has("quest") else MODE_TUNE.get(_mode_id(), "")
	if special and special != _tune:
		_tune = special
	elif own and own != _tune:
		_tune = own
	else:
		_turn += 1
		if TURNS[_turn % TURNS.size()] == _tune:
			_turn += 1
		_tune = TURNS[_turn % TURNS.size()]
	return _tune


func _mode_id() -> String:
	return Modes.LIST[clampi(_roster.get("mode", 0), 0, Modes.LIST.size() - 1)].id


## Where a track has to begin so that one of its parts, eight bars each, starts exactly on "go".
func _run_up(track: String, p: AudioStreamPlayer, speed: float) -> float:
	var part: float = (24 if track == "boss_haunt" else 32) * 60.0 / Beat.BPM[track]
	var next := ceilf((p.get_playback_position() - 1.0) / part) * part
	return fposmod(next - _to_go * speed + (1.0 - _speed) / 5.0, _length(track))  # the last bit: it may still be speeding up after a slow finish


## How long a track is. Some are half as long as the layers for special moments, and then only the first half of those is ever jumped to.
func _length(track: String) -> float:
	return (_syncs[track].get_sync_stream(0) if _syncs.has(track) else _tracks[track].stream).get_length()


## A jump in the music takes a moment to be carried out. This makes up for it before "go", by playing a touch faster or slower.
func _nudge(p: AudioStreamPlayer, track: String) -> float:
	var left := (_go_at - Time.get_ticks_msec()) / 1000.0
	if _ph != Sim.Ph.COUNT or left <= 0.0 or left > 3.0 or not Beat.BPM.has(track) or p.get_playback_position() < 0.1:
		return 1.0
	var speed := _tempo if track in TUNES else 1.0
	var part: float = (24 if track == "boss_haunt" else 32) * 60.0 / Beat.BPM[track]
	var early := Beat.off(p.get_playback_position() + AudioServer.get_time_since_last_mix() + left * speed, part)
	return clampf(1.0 - early / maxf(0.2, left * 0.5), 0.92, 1.08) if absf(early) < 0.4 else 1.0


## The boss's colour slot, or -1.
func _boss() -> int:
	return _roster.get("boss", -1)


## Which boss it is, as a position in BOSSES, or -1 if the game doesn't say.
func _boss_kind() -> int:
	return clampi(_roster.get("boss_kind", -1), -1, BOSSES.size() - 1)


func _won(slot: int, winner: int) -> bool:
	return slot >= 0 and Modes.won(_roster.get("mode", 0), slot, winner)


## Did the round that just ended make a point? Otherwise it goes straight on to the next one.
func _scored() -> bool:
	return _roster.get("players", []).any(func(p): return p.get("half", 0) >= Modes.need(_roster.get("mode", 0), _roster.get("players", []).size()))


## 0 at the start of a match, 1 at match point. Rounds that only made part of a point count too, and so does a close rival.
func _closeness() -> float:
	var scores := []
	for p in _roster.get("players", []):
		scores.append(p.wins + float(p.get("half", 0)) / Modes.need(_roster.get("mode", 0), _roster.get("players", []).size()))
	if scores.is_empty():
		return 0.0
	scores.sort()
	var rival: float = scores[-2] if scores.size() > 1 else 0.0
	return clampf((0.8 * scores[-1] + 0.2 * rival) / maxf(1.0, _roster.get("target", 5) - 1.0), 0.0, 1.0)


## A friend arrives in the lobby, or goes.
func _count_people(ph: int) -> void:
	var now: int = _roster.get("players", []).size() if ph == Sim.Ph.LOBBY else -1
	if _people > 0 and now > 0 and now != _people:
		_play_flat("join" if now > _people else "leave")
	_people = now
	if _roster.get("players", []).is_empty():
		_here.clear()
		return
	var here := {}
	for p in _roster.players:
		here[p.c] = "bot" if p.get("bot", false) and not p.get("away", false) else ("away" if p.get("away", false) else "in")
	if not _here.is_empty() and ph != Sim.Ph.LOBBY:
		for c in here:
			var before: String = _here.get(c, "bot")
			if c == _me or before == here[c]:
				continue
			if here[c] == "away" and Time.get_ticks_msec() - _last.get("line_lost", -9999) > 1000:  # that one says it for both
				_play_flat("friend_out")
			elif here[c] == "in":
				_play_flat("friend_back" if before == "away" else "join")
	_here = here


## In the lobby and after a match: a friend gets ready, and then everyone is. The host is the first player and only has to start.
func _count_ready(ph: int) -> void:
	if ph not in [Sim.Ph.LOBBY, Sim.Ph.WIN]:
		_ready_now = []
		_waited = false
		return
	var guests: Array = _roster.get("players", []).slice(1).filter(func(p): return not p.get("bot", false)).map(func(p): return p.c)
	var now: Array = guests.filter(func(c): return _tank(c).get("ready", false))
	if _waited and guests and now.size() == guests.size() and _ready_now.size() < now.size():
		_play_flat("all_ready")
	elif _waited and now.any(func(c): return c != _me and not _ready_now.has(c)):
		_play_flat("friend_ready")
	_ready_now = now
	_waited = true


func _watch(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var fresh := _was.is_empty()
	var fight: bool = snap.ph == Sim.Ph.FIGHT
	var now := {"lava": snap.lava, "swap": snap.swap, "quake": snap.get("quake", 0.0), "ice": {}, "ward": 0.0, "mines": {}, "rocks": {}, "odd": {}, "whole": 3, "weak": false, "down": {}, "soup": []}
	var boss := _tank(_boss())
	if boss:  # its headgear breaks at two thirds and one third of its health
		now.whole = clampi(ceili(3.0 * boss.hp / boss.max), 0, 3)
		if fight and not fresh and boss.alive and now.whole < _was.whole:
			_play("boss_crack", Vector2(boss.x, boss.y))
		now.weak = boss.hp < boss.max * 0.12
		if fight and not fresh and boss.alive and now.weak and not _was.weak and _boss() != _me:
			_play_flat("boss_weak")
	for i in range(0, snap.mines.size(), 3):
		var k := Vector2(snap.mines[i], snap.mines[i + 1])
		now.mines[k] = true
		if snap.mines[i + 2] / 8 == Sim.Thing.SOUP:
			now.soup.append(k)
		if fight and not fresh and not _was.mines.has(k):
			match snap.mines[i + 2] / 8:
				Sim.Thing.BOMB: _play("bomb_tick", k)
				Sim.Thing.WHIRL: _play("whirlpool", k)
		if fight and not fresh and not _was.mines.has(k) and snap.mines[i + 2] < 8:  # 8 and up are glue and sandwiches
			_play("mine_drop", k)
	for i in range(0, snap.meteors.size(), 3):
		var k := Vector2(snap.meteors[i], snap.meteors[i + 1])
		now.rocks[k] = true
		if fight and not fresh and not _was.rocks.has(k):
			_play("meteor_fall", k, 0.0, 1.0, (100 - snap.meteors[i + 2]) / 100.0 * 1.2)
	var odd: PackedInt32Array = snap.get("bolts", PackedInt32Array())
	for i in range(0, odd.size(), 5):  # id, x, y, whose or 4 + Sim.Kind, size
		var bolt: int = odd[i + 3] - 4
		var k := Vector2(odd[i + 1], odd[i + 2])
		if bolt in [Sim.Kind.BOULDER, Sim.Kind.RABBIT, Sim.Kind.BALL]:
			now.odd[odd[i]] = [bolt, k]
			if not fight:
				continue
			if bolt == Sim.Kind.RABBIT and not fresh and not _was.odd.has(odd[i]):
				_play("rabbit", k)
			elif bolt == Sim.Kind.BALL and Time.get_ticks_msec() - _swings.get(odd[i], -9999) > 520:  # twice a turn
				_swings[odd[i]] = Time.get_ticks_msec()
				_play("swing", k, 0.0, randf_range(0.93, 1.07))
	if fight and not fresh:
		for id in _was.odd:
			if _was.odd[id][0] == Sim.Kind.BOULDER and not now.odd.has(id):
				_play("stone_break", _was.odd[id][1], 0.0, randf_range(0.93, 1.07))
	for p in snap.tanks:
		now.ice[p.c] = p.ice
		now.down[p.c] = p.get("down", false)
		if fight and not fresh and now.down[p.c] and not _was.down.get(p.c, false) and p.c != _me and _me >= 0 and Modes.mates(_roster.get("mode", 0), _me, p.c):
			_later("mate_down", 0.5)
		if _guards.has(p.c) and not p.get("ward", false):
			_guards.erase(p.c)
			if fight and p.alive:
				_play("shield_down", Vector2(p.x, p.y), 0.0 if p.c == _me else -4.0)
		if p.get("charged", false):
			_charged_at[p.c] = Time.get_ticks_msec()
		if p.c == _me and p.alive:
			now.ward = p.ward_cd
		if fight and not fresh and p.ice and not _was.ice.get(p.c, false):
			_play("freeze", Vector2(p.x, p.y))
	if fight and not fresh:
		if _was.lava <= 0.0 and snap.lava > 0.0:
			_play_flat("tide" if _tides > 0 and _rule("lava") else "lava_warn")  # High Tide comes in again and again
			_tides += 1
		for k: Vector2 in _was.soup:
			if k not in now.soup and snap.tanks.any(func(p): return p.alive and k.distance_to(Vector2(p.x, p.y)) < _stat(p.c, "r") + 45.0):  # somebody had it
				_play("slurp", k, 0.0, randf_range(0.92, 1.08))
		if _was.swap >= 1.0 and snap.swap < 1.0 and snap.swap > 0.0:
			_play_flat("swap_warn")
		if _was.quake >= 1.0 and now.quake < 1.0 and now.quake > 0.0:  # quake_warn.wav lasts exactly that second
			_play_flat("quake_warn")
		if _was.ward > 0.0 and now.ward <= 0.0 and _tank(_me) and _tank(_me).alive:
			_play_flat("ward_ready")
	_was = now


## Where a tank's own noises come from. Someone else's Magic Show is heard from the middle of the tank and its doubles,
## or the ears would tell which one is real.
func _heard_at(c: int, at: Vector2) -> Vector2:
	if c == _me:
		return at
	var sum := at
	var n := 1
	for d in _snap.get("doubles", []):
		if d.c == c:
			sum += Vector2(d.x, d.y)
			n += 1
	return sum / n


func _tank(c: int) -> Dictionary:
	for p in _snap.get("tanks", []):
		if p.c == c:
			return p
	return {}


## The colour slot of the tank at `at`, preferring anyone but `not_c`. -1 if nobody is there.
func _tank_near(at: Vector2, reach: float, not_c: int) -> int:
	var best := -1
	var gap := reach
	for p in _snap.get("tanks", []):
		var d := Vector2(p.x, p.y).distance_to(at) + (30.0 if p.c == not_c else 0.0)
		if d < gap:
			gap = d
			best = p.c
	return best


func _player(c: int) -> Dictionary:
	for p in _roster.get("players", []):
		if p.c == c:
			return p
	return {}


func _stat(c: int, stat: String) -> float:
	if not _stats.has(c):
		var cards: Array = _player(c).get("cards", [])
		_stats[c] = Cards.stats(Cards.held(cards, _player(c).get("loan", -1)), _roster.get("rules", []), Custom.began(_roster.get("custom", Custom.plain()), cards))
	return float(_stats[c].get(stat, 0.0))


## A tank's shots sound like its build. Returns the sound and its pitch.
func _cast_sound(c: int) -> Array:
	var pitch := _cast_pitch(c)
	if _stat(c, "rate") < 0.3:
		return ["cast_rapid", pitch]
	if _stat(c, "boom") > 0.0:
		return ["cast_fire", pitch]
	if _stat(c, "slow") > 0.0:
		return ["cast_ice", pitch]
	if _stat(c, "ghost") > 0.0:
		return ["cast_ghost", pitch]
	if _stat(c, "through") > 0.0 or _stat(c, "ret") > 0.0:
		return ["cast_boomer", randf_range(0.95, 1.05) * (1.0 if _stat(c, "through") > 0.0 else 1.25)]
	if _stat(c, "shotgun") > 0.0:
		return ["cast_handful", randf_range(0.95, 1.05)]
	if _stat(c, "dmg") > 45.0 or _stat(c, "grow") > 0.0:
		return ["cast_heavy", pitch]
	return [_one_of("cast", 6), pitch * (1.15 if _stat(c, "r") < 17.0 else 1.0)]


func _play_cast(c: int, at: Vector2) -> void:
	var mine := (1.5 if c == _me else 0.0) - (7.0 if _stat(c, "van") > 0.0 else 0.0)  # the riff comes on top, see BEAT
	var now := Time.get_ticks_msec()
	var ago: float = (now - _cast_at.get(c, -9999)) / 1000.0
	_cast_at[c] = now
	_streak[c] = maxf(0.0, _streak.get(c, 0.0) - maxf(0.0, ago - 0.2) * 12.0) + 1.0  # casts in a row
	var stream := _stat(c, "rate") < 0.2
	if stream:  # so many casts that they have to step back: softer the longer it goes on, and higher as it speeds up
		var hurry := clampf((0.13 - ago) * 3.0, 0.0, 0.25)
		_play(_one_of("cast_stream", 4), at, mine - minf(6.0, _streak[c] * 0.4), _cast_pitch(c) * (1.0 + hurry), 0.0, c == _me)
	else:
		var s := _cast_sound(c)
		_play(s[0], at, mine, s[1], 0.0, c == _me)
	if now - _charged_at.get(c, -9999) < 200:
		_play("cast_pay", at, mine - (8.0 if stream else 0.0))
	elif not stream:
		var extra := _cast_extra(c)
		if extra:
			_play(extra, at, mine - (4.0 if _stat(c, "rate") < 0.3 else 0.0), randf_range(0.95, 1.05))


## Low for big or slow bolts, high for tiny or fast ones.
func _cast_pitch(c: int) -> float:
	return randf_range(0.95, 1.05) * clampf(pow(_bolt(c, "br"), -0.28) * pow(_bolt(c, "bs"), 0.22), 0.6, 1.5)


## How a tank's bolts compare to plain ones: "br" for size, "bs" for speed. 1 is plain.
func _bolt(c: int, stat: String) -> float:
	return maxf(0.1, _stat(c, stat) / Cards.BASE[stat])


## A quiet extra for bolts that are far from plain: whatever stands out most about them. "" for the rest.
func _cast_extra(c: int) -> String:
	if _stat(c, "rush") > 0.0:
		return "cast_late"
	if _stat(c, "through") > 0.0 or _stat(c, "shotgun") > 0.0:  # these say it all by themselves
		return ""
	var size := log(_bolt(c, "br")) / log(2.0)  # 1 is double, -1 is half
	var speed := log(_bolt(c, "bs")) / log(2.0)
	if maxf(absf(size), absf(speed)) < 0.5:
		return ""
	if absf(size) >= absf(speed):
		return "cast_round" if size > 0.0 else "cast_tiny"
	return "cast_quick" if speed > 0.0 else "cast_slow"


# --- playing sounds ---

## One of sound_1 to sound_n, never the same twice in a row.
func _one_of(sound: String, n: int) -> String:
	_take[sound] = (_take.get(sound, 0) + randi_range(1, n - 1)) % n
	return "%s_%d" % [sound, _take[sound] + 1]


## Another take of a sound that has more of them.
func _another(sound: String) -> String:
	if not TAKES.has(sound):
		return sound
	_take[sound] = (_take.get(sound, 0) + randi_range(1, TAKES[sound] - 1)) % TAKES[sound]
	return sound if _take[sound] == 0 else "%s_%d" % [sound, _take[sound] + 1]


## How much softer a sound plays because it has just been heard over and over, in decibels.
func _crowding(sound: String) -> float:
	var key := sound.rstrip("0123456789")
	var now := Time.get_ticks_msec()
	var was: Array = _crowd.get(key, [0.0, now])
	var heat: float = was[0] * exp(-(now - was[1]) / 700.0) + 1.0
	_crowd[key] = [heat, now]
	return minf(8.0, 3.0 * maxf(0.0, heat - 1.3)) if key == "boom_" else minf(8.0, 2.2 * maxf(0.0, heat - 2.5))


## How much softer a small sound plays because so much else is heard, in decibels. The more goes on, the more has to be left out to follow it.
func _step_back(sound: String, at: Vector2, mine: bool) -> float:
	var now := Time.get_ticks_msec()
	_bustle *= exp(-(now - _bustle_at) / 500.0)
	_bustle_at = now
	var far := not mine
	var me := _tank(_me)
	if me and me.alive:
		far = far and at.distance_to(Vector2(me.x, me.y)) > NEAR
	var less := 0.0
	if sound.rstrip("0123456789") in SMALL and not mine:
		less = clampf((_bustle - CALM) * (1.5 if far else 0.4), 0.0, 9.0 if far else 3.0)
	if less < 9.0:
		_bustle += 1.0
	return less


## Whether `sound` may play now. Numbered variations count as the same sound, but one's `own` don't wait for those of others.
func _ready_for(sound: String, gap := SAME_SOUND_GAP, own := false) -> bool:
	var key := ("own " if own else "") + sound.rstrip("0123456789")
	var now := Time.get_ticks_msec()
	if now - _last.get(key, -9999) < gap:
		return false
	_last[key] = now
	return true


## `own` is for this player's casts: they stay clear however much goes on around them.
func _play(sound: String, at: Vector2, db := 0.0, pitch := 1.0, from := 0.0, own := false) -> void:
	if not _ready_for(sound, SAME_SOUND_GAP, own):
		return
	var mine := own or _by_me
	if not own:
		db -= _crowding(sound)
	var less := _step_back(sound, at, mine)
	if less >= 9.0:
		return  # nobody could tell it from the rest
	db -= less
	if sound.rstrip("0123456789") in LOOSE:
		pitch *= randf_range(0.94, 1.06)
	sound = _another(sound)
	var v: AudioStreamPlayer2D = null
	for p in _voices:
		if not p.playing:
			v = p
			break
	if not v:  # all busy: cut off whichever is missed least, being soft or nearly over
		v = _voices[0]
		for p in _voices:
			if _worth(p) < _worth(v):
				v = p
	v.stream = _streams[sound]
	v.global_position = _on_screen(at)
	v.volume_db = SOUNDS[sound] + db - (5.0 if _replay else 0.0)
	v.set_meta("pitch", pitch * (0.8 if _replay else 1.0))
	v.pitch_scale = v.get_meta("pitch") * (SLOW if _slow else 1.0)
	v.play(from)


func _worth(v: AudioStreamPlayer2D) -> float:
	return v.volume_db - 20.0 * v.get_playback_position() / v.stream.get_length()


func _play_flat(sound: String, db := 0.0, pitch := 1.0) -> void:
	if not _ready_for(sound):
		return
	_start_flat(_streams[_another(sound)], SOUNDS[sound] + db, pitch)


func _start_flat(stream: AudioStream, db: float, pitch := 1.0) -> void:
	var v := _flat[0]
	for p in _flat:
		if not p.playing:
			v = p
			break
		if p.get_playback_position() > v.get_playback_position():
			v = p
	v.stream = stream
	v.volume_db = db
	v.pitch_scale = pitch
	v.play()


func _later(sound: String, seconds: float, db := 0.0) -> void:
	get_tree().create_timer(seconds).timeout.connect(_play_flat.bind(sound, db))


## Arena x becomes left and right. Kept a little narrow, so nothing is ever in one ear only.
func _on_screen(at: Vector2) -> Vector2:
	var size := get_viewport().get_visible_rect().size
	return get_viewport().get_canvas_transform().affine_inverse() * (size / 2.0 + Vector2((at.x / Sim.W - 0.5) * size.x * 0.75, 0.0))


func _play_pick(c: int) -> void:
	if Time.get_ticks_msec() - _fuse_at < 500:
		return
	var p := _player(c)
	var kind := "rule" if Modes.won(_roster.get("mode", 0), c, _snap.get("winner", -1)) else "spell"
	if p and p.pick >= 0 and p.pick < p.offer.size():
		kind = Cards.LIST[p.offer[p.pick]].kind
	var db := 0.0 if c == _me else -5.0
	if kind == "spell":
		if _ready_for("pick", 700 if c == _me else SAME_SOUND_GAP):  # the menus may have played it already
			_start_flat(_streams.pick, SOUNDS.pick + db)
	else:
		_play_flat("pick_" + kind, db if kind == "part" else 0.0)


func _play_fuse_base() -> void:
	var now := Time.get_ticks_msec()
	if now - _fuse_at < 1500:
		return
	_fuse_at = now
	_flavour_at = now + roundi(FUSE_HIT * 1000.0)
	_duck = 3.4
	_start_flat(_streams.fuse, SOUNDS.fuse)


## The big chord, then a sound of the fusion's own. Two fusions at once share the chord and take turns.
func _play_fusion(f: int) -> void:
	if f < 0 or f >= Cards.FUSIONS.size():
		return
	_play_fuse_base()
	var own: Array = FUSIONS.get(Cards.FUSIONS[f].name, [])
	if own.is_empty():
		return
	var wait := maxi(0, _flavour_at - Time.get_ticks_msec())
	_flavour_at += 1100
	get_tree().create_timer(wait / 1000.0).timeout.connect(_start_flat.bind(_streams[own[0]], own[1]))


func _play_sting(sting: String, wait: float) -> void:
	_sting.stream = _song(sting)
	_sting.play()
	_wait = wait


# --- every frame: music, engines and other steady sounds ---

func _process(dt: float) -> void:
	_by_me = false
	_wait = maxf(0.0, _wait - dt)
	_duck = maxf(0.0, _duck - dt)
	_since_count += dt
	var over := _ph == Sim.Ph.OVER
	_speed = lerpf(_speed, SLOW if _slow else 1.0, 1.0 - exp(-dt * (9.0 if _slow else 5.0)))
	var cutoff := 350.0 if _slow else (1400.0 if over else 20000.0)
	_cutoff = exp(lerpf(log(_cutoff), log(cutoff), 1.0 - exp(-dt * 8.0)))
	_low_pass.cutoff_hz = _cutoff
	var quiet := -9.0 if _duck > 0.0 else (-4.0 if over else 0.0)
	if _ph == Sim.Ph.FIGHT:
		_fight_t += dt
	if _landing >= 0.0:
		_landing += dt
		if _landing > 0.5 or _ph != Sim.Ph.COUNT:  # the countdown stands still
			_to_go = maxf(0.0, _to_go)
	var track := "quest" if _place == "quest" and _ph not in [Sim.Ph.COUNT, Sim.Ph.FIGHT, Sim.Ph.OVER] else _track
	var hush: float = {Stakes.Stage.POINT: -9.0, Stakes.Stage.DECIDER: -40.0}.get(_stage, 0.0) if _ph == Sim.Ph.COUNT and _risen else 0.0  # the riser has these seconds to itself
	for s in _tracks:
		var p: AudioStreamPlayer = _tracks[s]
		var want := 1.0 if s == track and _wait <= 0.0 and not (_landing >= 0.0 and _to_go < 0.0) else 0.0
		_level[s] = move_toward(_level[s], want, dt / (0.25 if want > 0.0 and s not in ["lobby", "quest"] else 0.7))
		if _level[s] <= 0.0:
			if p.playing and not p.stream_paused:
				p.stream_paused = true  # picks up from here next time, so rounds don't all start alike
			continue
		if not p.playing and not p.stream_paused:
			p.play()
		p.stream_paused = false
		if s == track and _landing >= 0.0:
			_landing = -1.0
			if _to_go > 0.0 and Beat.BPM.has(s) and not _on_the_beat():
				p.seek(_run_up(s, p, _tempo if s in TUNES else 1.0))
				_go_at = Time.get_ticks_msec() + roundi(_to_go * 1000.0)
				_level[s] = 0.01  # it may have been playing already
				p.volume_db = -50.0
		p.volume_db = lerpf(p.volume_db, linear_to_db(_level[s]) + MUSIC_DB[s] + quiet + (LIFT[_stage] + hush if s in TUNES or s == "showdown" else 0.0), 1.0 - exp(-dt * 12.0))
		var steered: bool = s == track and _on_the_beat()
		if steered:
			_keep_time(p, s, dt)
		var nudge := _nudge(p, s) if s == track and not steered else 1.0
		p.pitch_scale = maxf(0.1, _speed * nudge * (_steer if steered else _tempo * (1.0 + 0.04 * _push) if s in TUNES else 1.05 if s == "ball" and _snap.get("balls", []).size() > 1 else 1.0))
	if dt > 0.0 and absf(_clock - _clock_was) < 0.5:
		_clock_speed = lerpf(_clock_speed, clampf((_clock - _clock_was) / dt, 0.0, 4.0), 1.0 - exp(-dt * 6.0))
	_clock_was = _clock
	_dip.ratio = 1.5 if _on_the_beat() else [2.2, 2.2, 1.9, 1.6, 1.4][_stage]  # one has to hear the beat to play to it, and what is at stake
	_follow_round(dt)
	_mix_layers(dt)
	for v in _voices:
		if v.playing:
			v.pitch_scale = v.get_meta("pitch", 1.0) * (_speed if over and not _replay else 1.0)
	_steady("lava_loop", _snap.get("lava", 0.0) > 0.0 and _ph == Sim.Ph.FIGHT, dt)
	var crowd: float = MURMUR[_stage] + (4.0 if _gasping else 2.0 if _duel else 0.0) - (30.0 if _ph == Sim.Ph.COUNT and _stage == Stakes.Stage.DECIDER else 0.0)
	_steady("crowd_loop", _ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT, Sim.Ph.OVER] and not _roster.has("quest") and not _replay, dt, crowd)
	_steady("hole_loop", _roster.get("rules", []).has(Cards.at("hole")) and _ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT], dt)
	_run_engines(dt)
	_tick_potion(dt)
	_tick_hat(dt)
	_hear_wind()
	_hear_map(dt)


## Whether the music has to keep to the game clock: a Tour Van shoots in time with it. See scripts/beat.gd.
func _on_the_beat() -> bool:
	return _ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and not _replay and Beat.BPM.has(_track) \
		and _roster.get("players", []).any(func(p): return _stat(p.c, "van") > 0.0)


## Brings the music in step with the game clock: a jump if it is far off, else by playing a touch faster or slower.
func _keep_time(p: AudioStreamPlayer, track: String, dt: float) -> void:
	if absf(_clock_speed - 1.0) > 0.25:  # sped up or paused: leave the music alone
		_steer = 1.0
		return
	var beat: float = 60.0 / Beat.BPM[track]
	var heard := p.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	var late := Beat.off(_clock - heard, beat)
	_astray = _astray + dt if absf(late) > 0.06 else 0.0
	if _astray > 0.12:  # not at once: the position can be wrong for a frame, and a jump takes a moment to show
		_astray = 0.0
		var bar := beat * 4.0
		p.seek(fposmod(fposmod(_clock + AudioServer.get_output_latency(), bar) + bar * floorf(p.get_playback_position() / bar), _length(track)))
		_steer = 1.0
	else:
		_steer = lerpf(_steer, 1.0 + clampf(late * 1.5, -0.025, 0.025), 1.0 - exp(-dt * 3.0))


## The countdown has only bass and drums, and the tune enters on "go". From there it fills up:
##   heat      a long round, lava, only two tanks left, a match well under way, or someone on the way to the goal of this map
##   peak      the last stretch before match point, two tanks that are both nearly done for, or someone about to reach that goal
##   duel      drums for the last two
##   pulse     this player's tank is nearly done for: a heartbeat, and the tune steps back
##   decider   both sides need one more point, or only two tanks are left
##   rage      the boss is badly hurt, or the match is nearly over
##   band      the lobby: one more helping for each friend who joins
func _mix_layers(dt: float) -> void:
	var fighting := _ph == Sim.Ph.FIGHT
	var close := _closeness()
	var heat := 0.45 * close + _fight_t / 35.0
	if _snap.get("lava", 0.0) > 0.0:
		heat += 0.4
	if _duel_in == 0.0:
		heat += 0.5
	heat = minf(heat + [0.0, 0.1, 0.35, 0.5, 0.5][_stage], [0.55, 0.85, 1.0, 1.0, 1.0][_stage])  # the first rounds hold something back
	for p in _snap.get("tanks", []):
		if p.get("hat", false):  # and the longer it's worn, the more
			heat += 0.4 * smoothstep(0.2, 0.7, p.get("worn", 0.0))
	var goal := _goal_share() if fighting else 0.0
	heat += 0.6 * goal
	var waiting: bool = _asleep() or not _blood and _twist != "cold" and _fight_t < OPENS[_opening]
	var scare := smoothstep(0.0, 0.3, _scare) * lerpf(1.0, 0.5, smoothstep(5.0, 9.0, _scare))
	var rage := 0.6 * close
	var boss := _tank(_boss())
	if boss:
		rage += 1.0 - boss.hp / boss.max
	var on := 1.0 if fighting else 0.0
	for s in TUNES:
		_layer(s, 0, 0.12 if fighting and waiting and _opening == Opening.TUNE else 1.0, dt * 8.0)
		_layer(s, 1, 0.0 if waiting and _opening == Opening.DRUMS else on * (1.0 - 0.45 * scare) * (0.8 if _stage == Stakes.Stage.OPENING else 1.0), dt * (4.0 if fighting else 1.0))
		_layer(s, 2, heat * on, dt * 0.5)
		_layer(s, 3, maxf(0.75 if _stage >= Stakes.Stage.LATE else 0.0, 1.0 if _gasping or _twist == "main" or goal > 0.7 else 0.0) * on * (0.6 if s == "trail" else 1.0), dt * (2.0 if fighting else 1.0))
		_layer(s, 4, on if _duel_in == 0.0 else 0.0, dt * (12.0 if fighting else 1.0))
		_layer(s, 5, scare * on, dt * 3.0)
	_layer("showdown", 1, on if _stage == Stakes.Stage.DECIDER or _duel_in == 0.0 else 0.0, dt * (4.0 if fighting else 1.0))
	_layer("showdown", 2, on if _stage == Stakes.Stage.DECIDER else 0.0, dt * (4.0 if fighting else 1.0))
	for s in LAYERS:
		if s.begins_with("boss"):
			_layer(s, 1, smoothstep(0.45, 0.8, rage) * on, dt * 0.7)
	_layer("lobby", 1, clampf((_people - 1) / 3.0, 0.0, 1.0), dt * 0.7)


func _layer(track: String, i: int, want: float, step: float) -> void:
	var key := "%s %d" % [track, i]
	_amount[key] = move_toward(_amount.get(key, 0.0), clampf(want, 0.0, 1.0), step)
	_syncs[track].set_sync_stream_volume(i, linear_to_db(maxf(0.0001, _amount[key])))


func _steady(sound: String, on: bool, dt: float, db := 0.0) -> void:
	var p: AudioStreamPlayer = _loops[sound]
	if on and not p.playing:
		p.volume_db = -60.0
		p.play()
	if p.playing:
		p.volume_db = move_toward(p.volume_db, SOUNDS[sound] + db if on else -60.0, dt * 70.0)
		if not on and p.volume_db <= -59.0:
			p.stop()


func _run_engines(dt: float) -> void:
	for c in _engines.size():
		var e := _engines[c]
		var p := _tank(c)
		var unseen: bool = not p.is_empty() and p.get("hidden", false) and c != _me  # an engine would give it away
		if p.is_empty() or not p.alive or unseen or _ph in [-1, Sim.Ph.DRAFT, Sim.Ph.WIN] or dt <= 0.0:
			if e.playing:
				e.stop()
			_tank_seen.erase(c)
			continue
		var at := Vector2(p.x, p.y)
		var speed: float = _tank_seen.get(c, at).distance_to(at) / dt
		_tank_seen[c] = at
		if speed > 1500.0:  # swapped or wrapped, not driven
			speed = 0.0
		var small := 0.6 if c == _boss() else clampf(20.0 / _stat(c, "r"), 0.7, 1.4)
		var want := (0.8 + clampf(speed / 215.0, 0.0, 2.0) * 0.75 + (0.5 if p.air > 0.0 else 0.0)) * small
		_engine_pitch[c] = lerpf(_engine_pitch.get(c, want), want, 1.0 - exp(-dt * 7.0))
		var below: bool = _stat(c, "sub") > 0.0 and p.get("streak", 0) > 0  # a submarine sounds dull from up here
		e.pitch_scale = _engine_pitch[c] * _speed * (0.6 if below else 1.0)
		e.volume_db = SOUNDS.engine_loop + (4.0 if c == _me else 0.0) + clampf(speed / 215.0, 0.0, 1.0) * 4.0 - (5.0 if below else 0.0)
		e.global_position = _on_screen(_heard_at(c, at))
		if not e.playing:
			e.play(randf())


## The hot potion ticks faster and higher as its fuse runs out, from wherever its holder is.
func _tick_potion(dt: float) -> void:
	var left: float = _snap.get("fuse", 0.0)
	if left <= 0.0 or _ph != Sim.Ph.FIGHT:
		_next_tick = 0.0
		return
	_next_tick -= dt
	if _next_tick > 0.0:
		return
	_next_tick = clampf(left * 0.11, 0.07, 0.6)
	var p := _tank(_potato)
	_play("fuse_tick", Vector2(p.x, p.y) if p else Vector2(640, 360), 5.0 if _potato == _me and _me >= 0 else 0.0, clampf(1.5 - left * 0.06, 1.0, 1.5))


## Golden Hat: a quiet tick once someone has nearly worn it for long enough.
func _tick_hat(dt: float) -> void:
	_next_hat -= dt
	_next_rescue -= dt
	if _ph != Sim.Ph.FIGHT:
		return
	for p in _snap.get("tanks", []):
		if p.get("down", false) and p.get("worn", 0.0) > 0.0 and _next_rescue <= 0.0:  # a teammate is bringing them back
			_next_rescue = 0.3
			_play("rescue_tick", Vector2(p.x, p.y), 0.0, 1.0 + 0.6 * p.worn)
			return
	for p in _snap.get("tanks", []):
		var worn: float = p.get("worn", 0.0)
		if p.get("hat", false) and worn > 0.7 and _next_hat <= 0.0:
			_next_hat = 0.55 if worn > 0.9 else 1.0
			_play("hat_tick", Vector2(p.x, p.y), 3.0 if p.c == _me else 0.0, 1.2 if worn > 0.9 else 1.0)


func _rule(id: String) -> bool:
	return Cards.at(id) in _roster.get("rules", [])


## The gusts of Windy Day follow the game clock too. Each is heard a moment before it blows.
func _hear_wind() -> void:
	var was := _gust
	_gust = fposmod(_clock, Sim.GUST_EVERY)
	var from := Sim.GUST_EVERY - Sim.GUST - 0.15
	if was < from and _gust >= from and _ph == Sim.Ph.FIGHT and not _replay and _rule("wind"):
		_play_flat("gust")


## Trains, doors and trapdoors follow the game clock, see scripts/maps.gd. Blows a whistle 1.5 seconds before a train,
## when its track starts to flash, and creaks what opens or shuts. 
func _hear_timed(on: bool) -> void:
	var now := _clock
	for i in _timed.size():
		var e: Dictionary = _timed[i]
		var middle: Vector2 = e.box.get_center()
		var is_train := e.has("ride")
		var is_open: bool = _in_sight(e, now + 1.5) if is_train else _part(e, now) < float(e.open)
		if on and _open.has(i) and _open[i] != is_open:
			if is_train:
				if is_open:
					_play("train_whistle", middle.clamp(Vector2.ZERO, Vector2(Sim.W, Sim.H)))
			else:
				var door := "gate" if e.has("gate") else "trap"
				_play(door + ("_open" if is_open else ("_slam" if door == "gate" else "_shut")), middle)
		_open[i] = is_open


## Whether a tank slides over ice at some speed. main.gd says what each one stands on: 0 is bare floor.
func _skates(p: Dictionary) -> bool:
	return p.alive and p.get("ground", 0) > 0 and p.air <= 0.0 and Vector2(p.get("vx", 0.0), p.get("vy", 0.0)).length() > 90.0


## How far a timed piece is through its round, 0 to 1.
func _part(e: Dictionary, now: float) -> float:
	return fposmod(now / float(e.get("every", e.get("gate", 1.0))) + float(e.get("phase", 0.0)), 1.0)


func _in_sight(train: Dictionary, now: float) -> bool:
	var box: Rect2 = train.box
	box.position += train.ride * _part(train, now)
	return box.intersects(Rect2(0, 0, Sim.W, Sim.H))


## Where each kind of piece that keeps making a noise is right now: loop -> [[box, how fast it moves], ...]
func _spots(map: int) -> Dictionary:
	var out := {}
	for s in Maps.solids(map, _snap.get("broken", 0), _clock):
		if s.train and s.rect.intersects(Rect2(0, 0, Sim.W, Sim.H)):
			out.get_or_add("train_loop", []).append([s.rect, 1.0])
		elif s.pull > 0.0:
			out.get_or_add("planet_loop", []).append([Rect2(s.middle(), Vector2.ZERO), 1.0])
		elif s.moves and not s.train:
			var box := Rect2(s.a, Vector2.ZERO).expand(s.b) if s.is_round else s.rect
			if s.drift == Vector2.ZERO:
				var slow := absf(Maps.spec(map, s.i).get("spin", 1.0)) < 0.6  # a clock's hand
				out.get_or_add("hand_loop" if slow else "arm_loop", []).append([box, 1.0])
			else:  # scrapes along, and is silent where it turns around
				out.get_or_add("slide_loop", []).append([box, clampf(s.drift.length() / 90.0, 0.0, 1.3)])
	for f in Maps.LIST[map].get("floor", []):
		if f.kind in ["belt", "fan", "turn"]:
			out.get_or_add(f.kind + "_loop", []).append([f.box, 1.0])
	return out


## Plays a loop from the nearest of `spots`, louder close by. Whoever only watches hears them all from the middle.
func _from(sound: String, spots: Array, dt: float) -> void:
	var p: AudioStreamPlayer2D = _loops[sound]
	var ear := Vector2(Sim.W, Sim.H) / 2.0
	var mine := _tank(_me)
	if mine and mine.alive:
		ear = Vector2(mine.x, mine.y)
	var at := Vector2.ZERO
	var sum := 0.0
	var want := 0.0
	for s in spots:
		var near: Vector2 = ear.clamp(s[0].position, s[0].end)
		var far := near.distance_to(ear)
		var loud: float = s[1] * lerpf(1.9, 0.5, smoothstep(60.0, 520.0, far))
		want = maxf(want, loud)
		loud *= loud / (80.0 + far)
		at += near * loud
		sum += loud
	var on := want > 0.02
	if on:
		var place := _on_screen(at / sum)
		p.global_position = p.global_position.lerp(place, 1.0 - exp(-dt * 8.0)) if p.playing else place
	if on and not p.playing:
		p.volume_db = -60.0
		p.play(randf() * p.stream.get_length())
	if p.playing:
		p.volume_db = move_toward(p.volume_db, SOUNDS[sound] + linear_to_db(want) if on else -60.0, dt * 70.0)
		if not on and p.volume_db <= -59.0:
			p.stop()


## The place the map is in, far behind the fight. One hears it in the countdown, when it is quiet, and as a round ends.
func _hear_around(map: int, dt: float) -> void:
	var on := _ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT, Sim.Ph.OVER] and map >= 0 and map < Maps.LIST.size()
	var want := _where
	if on:
		want = AROUND.get(_scene(map), "workshop")
	if want != _where and (not _around.playing or _around.volume_db <= -50.0):
		_where = want
		_around.stream = _surroundings[want]
		_around.volume_db = -50.0
		_around.play(randf() * _around.stream.get_length())
	if on and not _around.playing:
		_around.play(randf() * _around.stream.get_length())
	_around.volume_db = move_toward(_around.volume_db, AROUND_DB if on and want == _where else -50.0, dt * 40.0)
	if not on and _around.volume_db <= -50.0 and _around.playing:
		_around.stop()


## garden, kitchen, school or workshop for most cardboard maps, otherwise the map's place.
func _scene(map: int) -> String:
	if _has_scenes:
		return (Maps as Script).call("scene", map)
	return Maps.place(map)


## The doors that a bell moves are up while their bit in "broken" is 0, and a keg is there. Doors going the same way make one sound, in their middle.
func _hear_doors(on: bool) -> void:
	var broken: int = _snap.get("broken", 0)
	var up := []
	var down := []
	for i in _bell_doors:
		if (broken ^ _doors) >> i & 1:
			(down if broken >> i & 1 else up).append(_bell_doors[i])
	if on and _ph == Sim.Ph.FIGHT and _doors_known:
		for i in _kegs:
			if _doors >> i & 1 and not broken >> i & 1:
				_play("keg_back", _kegs[i])
		if _sheets.keys().any(func(i): return (broken & ~_doors) >> i & 1):
			_play("sheet_fall", Vector2(Sim.W, Sim.H) / 2.0)
		for way in [["door_up", up], ["door_down", down]]:
			if way[1]:
				var middle: Vector2 = way[1].reduce(func(a, b): return a + b) / way[1].size()
				_play(way[0], middle)  # it shook before, see BELL and CRACK
	_doors = broken
	_doors_known = on


## Tied tanks that pull away from each other: the rope creaks with every bit it gives.
func _hear_ropes(on: bool) -> void:
	if not on or not _roster.get("rules", []).has(Cards.at("rope")):
		_creak.clear()
		return
	var alive := {}
	for p in _snap.get("tanks", []):
		if p.alive:
			alive[p.c] = Vector2(p.x, p.y)
	for pair in Sim.ropes(alive.keys()):
		var gap := Sim.along(alive[pair[0]], alive[pair[1]], _roster.rules.has(Cards.at("wrap")))
		var long := gap.length()
		if long < Sim.ROPE - 20.0:
			_creak.erase(pair)
		elif long > _creak.get(pair, Sim.ROPE - 40.0) + 50.0 and _ready_for("creak", 700):
			_creak[pair] = long
			_play("rope", alive[pair[0]] + gap / 2.0, 3.0 if _me in pair else -3.0, clampf(0.8 + (long - Sim.ROPE) / 260.0, 0.8, 1.5))


## Quiet sounds for the pieces of the map that move or push, and for anything burning on the floor.
func _hear_map(dt: float) -> void:
	var on := _ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and not _replay
	var map: int = _snap.get("map", -1)
	if map != _map:
		_map = map
		_pieces = {}
		_timed = []
		_bell_doors = {}
		_kegs = {}
		_armed = {}
		_rings = {}
		_sheets = {}
		_open = {}
		if map >= 0 and map < Maps.LIST.size():
			var solids: Array = Maps.LIST[map].get("solids", [])
			for i in solids.size():
				if solids[i] is Dictionary:
					_pieces.merge(solids[i])
					if solids[i].has("ride") or solids[i].has("gate"):
						_timed.append(solids[i])
					if solids[i].has("door"):
						_bell_doors[i] = solids[i].box.get_center()
					if solids[i].has("sheet"):
						_sheets[i] = true
					if solids[i].has("keg"):
						_kegs[i] = solids[i].at if solids[i].has("at") else solids[i].box.get_center()
					if solids[i].has("bell"):
						_rings[i] = solids[i].get("doors", [])
					if solids[i].has("guns"):
						_armed[i] = true
			_timed += Maps.LIST[map].get("traps", [])
			for f in Maps.LIST[map].get("floor", []):
				_pieces[f.kind] = true
	var spots := _spots(map) if on and _pieces else {}
	_hear_timed(on)
	for sound in PIECES:
		_from(sound, spots.get(sound, []), dt)
	_hear_around(map, dt)
	_hear_doors(on)
	_hear_ropes(on)
	_steady("ghost_loop", on and _snap.get("tanks", []).any(func(p): return p.get("ghost", false)), dt)
	_steady("skate_loop", on and _snap.get("tanks", []).any(_skates), dt)
	_steady("shield_loop", on and not _snap.get("shields", []).is_empty(), dt)
	var fire := false
	var things: Variant = _snap.get("mines", [])
	var picnic := false
	for i in range(2, things.size(), 3):
		picnic = picnic or things[i] == Sim.Thing.get("PICNIC", -1) * 8 + 1  # at least two sit on the blanket
		fire = fire or things[i] >> 3 == Sim.Thing.FIRE
	_steady("picnic_loop", picnic and _ph == Sim.Ph.FIGHT, dt)
	_steady("fire_loop", fire and _ph == Sim.Ph.FIGHT, dt)
