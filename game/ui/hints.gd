class_name UiHints
extends Control
## One short line at the moment something first matters, near the bottom of the screen. Each is shown once on this computer.
##
## From anywhere: ui.hint("id"). An id without a line below does nothing. Hints about fights notice their moment by themselves in
## refresh(). A new boss needs a line in BOSSES and a new class one in CLASSES and JOBS; {ward} and {hop} become the right key or button.

const LINES := {
	# the adventure's screens
	"map": "Pick your next stop. A boss waits at the end of each chapter.",
	"tough": "A tough fight is risky, but winning it earns a treasure.",
	"contest": "In a contest only the goal counts, because fizzled enemies come back. It earns a special upgrade.",
	"rest": "Repairs bring back a lost heart. With none lost, you get an upgrade.",
	"event": "A surprise can help or cost you. Each choice says what it does.",
	"treasure": "A treasure works for the whole run.",
	# in a fight against the computer
	"tired": "The boss is getting tired. Your hits hurt it more and more.",
	"fight": "Fizzle every foe to win the battle.",
	"ward": "You keep getting hit. {ward} just before a bolt lands sends it back.",
	"hop": "{hop} jumps over bolts, walls and gaps.",
	"low": "Nearly fizzled! Keep moving and stay behind walls.",
	"angry": "Under half health a boss gets angry: faster and stronger.",
	# online
	"talk": "Hold {talk} to talk to your friends.",
	"mark": "{mark} marks a spot that only your teammates see.",
	"lava": "The lava is closing in. Head for the middle.",
}
## How to beat each boss, by its id in Bosses.LIST. "How to play" shows these too.
const BOSSES := {
	"king": "His rings open up as they spread. Keep your distance and slip through.",
	"frost": "Snowballs are slow. Drive aside, or ward them back.",
	"baron": "Rocks fall where you are and where you're heading. Keep turning.",
	"gnome": "Drive over his gnomes to break them, before there are too many.",
	"bounce": "Hop as he lands and the shockwave can't touch you.",
	"pinwheel": "She barely moves while she spins. Circle with her bolts, or use a wall.",
	"vacuum": "Get behind a wall or drive away hard. A ward stops the blast too.",
	"recycler": "It borrows every other boss's attack. Watch which one is coming.",
}
## The same for Boss Fight, where a few do something else, see sim_hunt.gd.
const HUNTS := {
	"frost": "Everyone shoot his giant snowball: it stops, then rolls back at him.",
	"gnome": "Split up! Break all his gnomes in time and it hurts him.",
}
## How to use a class, in its first fight, by what its card "becomes".
const CLASSES := {
	"dozer": "Drive into walls to scoop up rubble. {ward} throws it.",
	"show": "{hop} swaps you with your double. Keep them guessing.",
	"castle": "Hold {ward} to catch bolts with your shield, then cast to throw it.",
	"hearse": "Your hits pull ghosts out of tanks. {ward} sends them after someone, through walls.",
	"shed": "{hop} plants a flower. Flowers cast at the spot you aim at.",
	"truck": "Your trail is ice. Drive back over it to go really fast.",
	"van": "Cast just as the ring closes on your van. Don't hold the button.",
	"train": "Hurt tanks to pull more wagons. Drive so that they shield you.",
	"sub": "Hold {ward} to dive, drive under someone, and let go.",
	"clock": "Badly hit? {ward} takes you back to where your shade is, with the health you had.",
}
## What a class can do for its friends in a boss fight, see sim_hunt.gd.
const JOBS := {
	"dozer": "You can catch a boss's crate alone, and friends behind your blade are safe from blasts.",
	"show": "Your double counts as a friend: you two can catch a boss's crate alone.",
	"castle": "Hold {ward} in front of a friend and the boss's blasts can't hurt either of you.",
	"hearse": "You bring fizzled friends back twice as fast: stay next to their hat.",
	"shed": "Your flowers cut friends out of parcels nearby.",
	"truck": "Friends on your ice get their health back. Free ice cream!",
	"van": "Three hits on the beat, and friends near you cast faster.",
	"train": "Your wagons stop the boss's bolts for whoever is behind them.",
	"sub": "Dive to wrapped-up friends, straight below walls and blasts.",
	"clock": "Go back near friends, and they get some health back too.",
}
const FIRST := 1.2        ## Seconds into a fight before the first line, so it isn't lost in the start.
const HITS := 3           ## Hits taken in a row without a ward before the ward is explained.
const LONELY := 14.0      ## Seconds of fighting without a hop before the hop is explained.
const LOW := 0.3          ## Share of health left that counts as nearly fizzled.

var ui: Ui
var off := false          ## The practice round teaches in its own way.
var _waiting: Array[String] = []
var _box: PanelContainer
var _left := 0.0
var _ph := -1
var _fought := 0.0        # seconds of this fight
var _hits := 0
var _hp := 0.0
var _warded := false
var _hopped := false


func add(id: String) -> void:
	if off or ui.hinted.has(id) or _waiting.has(id) or text(id) == "":
		return
	_waiting.append(id)
	visible = true


func text(id: String) -> String:
	var line: String = LINES.get(id, "")
	if id.begins_with("boss_"):
		var who := id.trim_prefix("boss_")
		line = HUNTS.get(who, BOSSES.get(who, "")) if Modes.boss_mode(ui.mode()) else BOSSES.get(who, "")
	elif id.begins_with("class_"):
		line = CLASSES.get(id.trim_prefix("class_"), "")
	elif id.begins_with("job_"):
		line = JOBS.get(id.trim_prefix("job_"), "")
	return line.format({"ward": ui.key_names.ward, "hop": ui.key_names.hop, "talk": ui.key_names.talk, "mark": ui.key_names.mark})


## Back to the title: nothing may linger.
func clear() -> void:
	off = false
	_waiting.clear()
	_drop()
	_ph = -1


func _drop() -> void:
	if _box:
		_box.queue_free()
		_box = null
		_cover_own(false)


## In the adventure a hint shows where your own cards are, so they make way.
func _cover_own(on: bool) -> void:
	if is_instance_valid(ui.quest.own):
		ui.quest.own.modulate.a = 0.0 if on else 1.0


func _process(dt: float) -> void:
	var over := ui.sheet() != null or ui.pause.visible or ui.lobby.visible and ui.lobby.full()  # it waits underneath, and isn't on their buttons
	if _box:
		_box.visible = not over
	if over or ui.stopped():
		return
	if _ph == Sim.Ph.FIGHT:
		_fought += dt
	if _box:
		_left -= dt
		if _left <= 0.0:
			_drop()
	elif _waiting and (_ph != Sim.Ph.FIGHT or _fought > FIRST):
		_show(_waiting.pop_front())


func _show(id: String) -> void:
	ui.hinted.append(id)
	ui.save_settings()
	var line := text(id)
	_left = 1.8 + line.split(" ").size() * Reading.WORD
	_box = PanelContainer.new()
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", UiLook.box(UiLook.HOT, 2, Vector2(14, 4)))
	_box.add_child(UiLook.label(line, 22, UiLook.INK, UiLook.HEADING))
	add_child(_box)
	_box.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_box.grow_horizontal = GROW_DIRECTION_BOTH
	_box.grow_vertical = GROW_DIRECTION_BEGIN
	var up := 14.0 if ui.quest.visible else 58.0  # there, your own cards are above it
	_box.offset_top = -up
	_box.offset_bottom = -up
	if ui.lobby.visible:  # between the lobby and the right edge, above the keys
		var mid := (ui.lobby.edge() + size.x) / 2.0 - size.x / 2.0
		_box.offset_left = mid
		_box.offset_right = mid
		_box.offset_top = -92.0
		_box.offset_bottom = -92.0
	_cover_own(true)
	_box.modulate.a = 0.0
	_box.create_tween().tween_property(_box, "modulate:a", 1.0, 0.2)
	ui.ui_sound.emit("hover")


## Watches the player's own fight and explains what they seem to be missing.
func refresh() -> void:
	var ph := ui.phase()
	if ph != _ph:
		if _ph == Sim.Ph.FIGHT or ph == Sim.Ph.FIGHT:  # whatever it was about is over
			_waiting.clear()
			_drop()
		_ph = ph
		_fought = 0.0
		_hits = 0
		_hp = 0.0
		if ph == Sim.Ph.FIGHT:
			_begin()
	if ph == Sim.Ph.LOBBY and _friends():
		add("talk")
	var mine := ui.tank(ui.my_colour)
	if off or ph != Sim.Ph.FIGHT or mine.is_empty() or not mine.alive or not ui.is_solo:
		return
	if mine.ward:
		_warded = true
		_hits = 0
	if mine.air > 0.0:
		_hopped = true
	if mine.ghost:  # that isn't health
		_hp = 0.0
		return
	if _hp - mine.hp >= 4.0:  # not the slow burn of fire or lava
		_hits += 1
	_hp = mine.hp
	if _hits >= HITS and not _warded and not Cards.class_of(ui.player(ui.my_colour).get("cards", [])) in ["dozer", "castle"]:  # their wards do something else
		add("ward")
	if mine.hp < mine.max * LOW:
		add("low")
	if _fought > LONELY and not _hopped:
		add("hop")
	if ui.snap.lava > 0.0:
		add("lava")
	if _against_boss():
		var boss := ui.tank(ui.boss())
		if boss.alive and boss.hp < boss.max * 0.5:
			add("angry")
		if boss.alive and _fought > Quest.LONG and not Modes.boss_mode(ui.mode()):
			add("tired")


## Is another person here, not just bots?
func _friends() -> bool:
	return not ui.is_solo and ui.roster.players.any(func(p): return p.c != ui.my_colour and not p.bot)


func _against_boss() -> bool:
	return ui.boss() >= 0 and ui.boss() != ui.my_colour and ui.my_colour >= 0 and ui.roster.get("boss_kind", -1) >= 0


## The adventure's screens, from Ui.show_quest(). `view` is described there.
func quest(view: Dictionary) -> void:
	_waiting.clear()
	_drop()
	if view.is_empty():
		return
	match view.at:
		"map":
			add("map")
			var stops: Array = view.get("stops", [])
			var column: int = view.get("taken", []).size()
			for stop in ["contest", "tough", "rest"]:
				if column < stops.size() and stops[column].has(stop):
					add(stop)
		"treasure", "event":
			add(view.at)


func _begin() -> void:
	add("class_" + Cards.class_of(ui.player(ui.my_colour).get("cards", [])))
	if _against_boss():
		add("boss_" + Bosses.LIST[ui.roster.boss_kind].id)
		if Modes.boss_mode(ui.mode()):
			add("job_" + Cards.class_of(ui.player(ui.my_colour).get("cards", [])))
	elif ui.roster.get("solo", false):
		add("contest" if ui.snap.get("goal", []) else "fight")
	if _friends() and ui.has_mates():
		add("mark")
