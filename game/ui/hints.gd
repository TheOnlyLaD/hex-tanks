class_name UiHints
extends Control
## One short line at the moment something first matters, near the bottom of the screen. Each is shown once on this computer.
##
## From anywhere: ui.hint("id"). An id without a line below does nothing. Hints about fights notice their moment by themselves in
## refresh(). A new boss needs a line in BOSSES; {ward} and {hop} become the right key or button.

const LINES := {
	# the adventure's screens
	"map": "Pick your next stop. A boss waits at the end of each chapter.",
	"tough": "Tough battles are risky, but winning one earns a treasure.",
	"treasure": "A treasure works for the whole run.",
	"heart": "You lost a heart. Lose them all and the run is over.",
	# in a fight against the computer
	"fight": "Fizzle every foe to win the battle.",
	"ward": "You keep getting hit. {ward} just before a bolt lands sends it back.",
	"hop": "{hop} jumps over bolts, walls and gaps.",
	"low": "Nearly fizzled! Keep moving and stay behind walls.",
	"angry": "Under half health a boss gets angry: faster and stronger.",
	"lava": "The lava is closing in. Head for the middle.",
}
## How to beat each boss, by its id in Bosses.LIST. "How to play" shows these too.
const BOSSES := {
	"king": "His bolts spread out as they fly. Keep your distance and drive between them.",
	"frost": "Snowballs are slow. Drive aside, or ward them back.",
	"baron": "Rocks fall where you stand. Never stop moving.",
	"gnome": "Shoot the gnomes first, before there are too many.",
	"bounce": "Hop as he lands and the shockwave can't touch you.",
	"pinwheel": "She can't move while she spins. Circle the same way as her bolts.",
	"vacuum": "Drive away as soon as he pulls. Only those close by get blasted.",
	"recycler": "It borrows every other boss's attack. Watch which one is coming.",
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
var _hearts := 0          # when the map was last open


func add(id: String) -> void:
	if off or ui.hinted.has(id) or _waiting.has(id) or text(id) == "":
		return
	_waiting.append(id)
	visible = true


func text(id: String) -> String:
	var line: String = BOSSES.get(id.trim_prefix("boss_"), "") if id.begins_with("boss_") else LINES.get(id, "")
	return line.format({"ward": ui.key_names.ward, "hop": ui.key_names.hop})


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


func _process(dt: float) -> void:
	if ui.stopped():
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
	_box.offset_top = -58
	_box.offset_bottom = -58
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
	var mine := ui.tank(ui.my_colour)
	if off or ph != Sim.Ph.FIGHT or mine.is_empty() or not mine.alive or not ui.is_solo:
		return
	if mine.ward:
		_warded = true
		_hits = 0
	if mine.air > 0.0:
		_hopped = true
	if _hp - mine.hp >= 4.0:  # not the slow burn of fire or lava
		_hits += 1
	_hp = mine.hp
	if _hits >= HITS and not _warded:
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


func _against_boss() -> bool:
	return ui.boss() >= 0 and ui.boss() != ui.my_colour and ui.my_colour >= 0 and ui.roster.get("boss_kind", -1) >= 0


## The adventure's screens, from Ui.show_quest(). `view` is described there.
func quest(view: Dictionary) -> void:
	_waiting.clear()
	_drop()
	if view.is_empty():
		return
	var hearts: int = view.get("hearts", 0)
	match view.at:
		"map":
			if hearts < _hearts:
				add("heart")
			add("map")
			var stops: Array = view.get("stops", [])
			var column: int = view.get("taken", []).size()
			if column < stops.size() and stops[column].has("tough"):
				add("tough")
		"treasure":
			add("treasure")
	_hearts = hearts


func _begin() -> void:
	if _against_boss():
		add("boss_" + Bosses.LIST[ui.roster.boss_kind].id)
	elif ui.roster.get("solo", false):
		add("fight")
