class_name UiAwards
extends Control
## The end of a match: the champion, the final scores, and one award each. podium/podium.gd puts everyone's tank above
## their card, so the middle of the screen stays free.

const COLUMN := 262.0
const STEP := COLUMN + 18.0   ## from one card to the next
const CARDS := 208.0          ## height of the cards
const FOOT := 326.0           ## from the bottom of the window to the podium's floor

var ui: Ui
var _title: Label
var _row: HBoxContainer
var _keep: Button
var _again: Button
var _wait: Label
var _ready_button: Button   # for guests
var _lobby: Button
var _change: Button         # shows and hides _starter
var _starter: UiStarter     # the upgrade to begin the next match with, so nobody has to go back to the lobby for that
var _age := 0.0
var spots := {}   ## colour slot -> that player's card
var _key := 0
var _shown := false


func _ready() -> void:
	_title = UiLook.shout("", 72)
	add_child(_title)
	_title.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_title.grow_horizontal = GROW_DIRECTION_BOTH
	_title.offset_top = 14
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	UiLook.fill(col)
	col.offset_bottom = -12
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", int(STEP - COLUMN))
	col.add_child(_row)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(foot)
	_wait = UiLook.shout("", UiLook.TEXT)
	foot.add_child(_wait)
	_again = UiLook.button(ui, "", func(): ui.start_pressed.emit(), "MainButton", false)
	foot.add_child(_again)
	_keep = UiLook.button(ui, "Keep playing", func(): ui.keep_pressed.emit(), "", false)
	foot.add_child(_keep)
	_lobby = UiLook.button(ui, "Lobby", func(): ui.lobby_pressed.emit(), "", false)
	foot.add_child(_lobby)
	_ready_button = UiLook.button(ui, "", ui.toggle_ready, "MainButton", false)
	foot.add_child(_ready_button)
	_change = UiLook.button(ui, "First upgrade", func(): _open(not _starter.get_parent().visible), "", false)
	foot.add_child(_change)
	foot.add_child(UiLook.button(ui, "Main menu", func(): ui.leave_pressed.emit(), "", false))
	var over := Control.new()  # above the row of buttons
	over.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(over)
	UiLook.fill(over)
	over.offset_bottom = -88
	_starter = UiStarter.new(ui)
	over.add_child(_starter)
	_starter.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_starter.grow_horizontal = GROW_DIRECTION_BOTH
	_starter.grow_vertical = GROW_DIRECTION_BEGIN
	_starter.chosen.connect(_open.bind(false))
	over.hide()
	visibility_changed.connect(func():
		_age = 0.0
		_open(false)
		if not visible:
			_key = 0
			_shown = false)


func _process(dt: float) -> void:
	_age += dt


func _open(on: bool) -> void:
	_starter.get_parent().visible = on
	_row.visible = not on  # they would stick out behind it
	_change.theme_type_variation = "OnButton" if on else ""
	if on:
		_starter.refresh()
		_starter.reset_size()


## Enter: the orange button, but not in the first moment, when somebody may still be pressing keys from the match.
func go_on() -> void:
	if _age < 1.0:
		return
	if _again.visible and not _again.disabled:
		ui.ui_sound.emit("click")
		ui.start_pressed.emit()
	elif _ready_button.visible:
		ui.toggle_ready()


func refresh() -> void:
	_show_ready()
	var key := hash([ui.roster, ui.snap.winner, ui.my_colour])
	if key == _key:
		return
	_key = key
	_again.visible = ui.is_host or ui.is_solo
	_again.disabled = ui.roster.players.size() < 2
	_keep.visible = _again.visible and ui.roster.has("step")
	_keep.disabled = _again.disabled
	_keep.text = "Keep playing to %d" % (ui.roster.target + ui.roster.get("step", 0))
	_lobby.visible = _again.visible
	_change.visible = _starter.offers()
	var champ := ui.player(ui.snap.winner)
	_title.text = "Match over" if champ.is_empty() else ("You win the match!" if champ.c == ui.my_colour else "%s wins the match!" % champ.name)
	var team := Modes.side(ui.mode(), ui.snap.winner)
	if team >= 0:
		_title.text = "Your team wins the match!" if ui.won(ui.my_colour) else "%s wins the match!" % Modes.TEAMS[team].name
	UiLook.fit(_title, size.x - 120.0, 72)
	UiLook.tint(_title, UiLook.HOT if champ.is_empty() else (UiLook.player(champ.c) if team < 0 else UiLook.side(team)))
	UiLook.clear(_row)
	spots.clear()
	var all := order(ui)
	for one in all:
		var c := _column(one.player)
		_row.add_child(c)
		spots[int(one.player.c)] = c
		UiLook.show_cards(c.find_child("Build", true, false), one.player.cards, COLUMN - 34.0, 2, 5, UiLook.ON_PANEL, 15)  # once it is on screen, or it can't measure
		if _shown:
			continue
		c.modulate.a = 0.0
		var t := c.create_tween()
		t.tween_interval(wait(one.place, all))
		t.tween_callback(func():
			c.pivot_offset = c.size / 2.0
			ui.ui_sound.emit("award"))
		t.tween_property(c, "modulate:a", 1.0, 0.1)
		t.parallel().tween_property(c, "scale", Vector2.ONE, 0.35).from(Vector2.ONE * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shown = not ui.roster.awards.is_empty()


## Who is up for another match. The host still decides, and can go on without the others.
func _show_ready() -> void:
	var friends := ui.friends()
	var missing := ui.missing()
	var mine := ui.is_ready(ui.my_colour)
	_ready_button.visible = not ui.is_host and not ui.is_solo and not ui.me().is_empty()
	_ready_button.text = ui.enter("Not ready" if mine else "Rematch")
	_again.text = ui.enter("Rematch")
	_ready_button.theme_type_variation = "" if mine else "MainButton"
	_wait.visible = not friends.is_empty()
	if missing.is_empty():
		_wait.text = "Everyone is ready" if ui.is_host else "Waiting for %s" % ui.roster.players[0].name
	elif missing.size() == friends.size():
		_wait.text = "Nobody is ready yet"
	else:
		_wait.text = "Waiting for %s" % missing[0].name if missing.size() == 1 and not ui.is_host else "%d of %d ready" % [friends.size() - missing.size(), friends.size()]


## Everyone from left to right, with the place they finished in: [{player, place}]. The winner stands in the middle of
## three or four, and winning partners stand side by side. Equal scores share a place.
static func order(of: Ui) -> Array:
	var all: Array = of.roster.get("players", []).duplicate()
	all.sort_custom(func(a, b):
		if of.won(a.c) != of.won(b.c):
			return of.won(a.c)
		return a.wins > b.wins or (a.wins == b.wins and a.c < b.c))
	var out := []
	for p in all:
		var better := all.filter(func(q): return q.wins > p.wins or (of.won(q.c) and not of.won(p.c))).size()
		out.append({"player": p, "place": 1 if of.won(p.c) else (2 if Modes.teams(of.mode()) else better + 1)})
	if out.size() > 2 and not Modes.teams(of.mode()):
		out.push_front(out.pop_at(1))
	return out


## Seconds until a tank and its card appear: last place first, the winner after a longer pause.
static func wait(place: int, all: Array) -> float:
	var after := {}
	for one in all:
		if one.place > place:
			after[one.place] = true
	return 0.7 + 0.55 * after.size() + (0.4 if place == 1 else 0.0)


func _column(p: Dictionary) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(COLUMN, CARDS)
	box.add_theme_stylebox_override("panel", UiLook.panel(Vector2(10, 6)))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	box.add_child(col)
	var who := UiLook.who(p.name + (" (you)" if p.c == ui.my_colour else ""), p.c, 22)
	UiLook.short(who.get_node("Text"), COLUMN - 60)
	col.add_child(who)
	var points := "%d %s%s won" % [p.wins, "point" if ui.need() > 1 else "round", "" if p.wins == 1 else "s"]
	if ui.roster.players.reduce(func(n, q): return n + q.get("won", 0), 0) > 1:  # not the first match these friends played
		points = points.trim_suffix(" won") + ", %d match win%s" % [p.get("won", 0), "" if p.get("won", 0) == 1 else "s"]
	var score := UiLook.label(points, UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	UiLook.fit(score, COLUMN - 24.0, UiLook.TEXT)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(score)
	var award := PanelContainer.new()
	award.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, Vector2(8, 3), 12))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	award.add_child(words)
	col.add_child(award)
	var title := "Just Happy to Be Here"
	var text := "did nothing worth counting"
	for a in ui.roster.awards:
		if a[1] == p.c:
			title = Cards.AWARDS[a[0]].name
			text = count_text(Cards.AWARDS[a[0]].text, a[2])
	for l in [UiLook.label(title, 21, UiLook.INK, UiLook.HEADING), UiLook.label(text, 15, UiLook.INK)]:
		UiLook.wrapped(l, COLUMN - 60)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(l)
	var build := HFlowContainer.new()
	build.name = "Build"
	build.alignment = FlowContainer.ALIGNMENT_CENTER
	build.add_theme_constant_override("h_separation", 5)
	build.add_theme_constant_override("v_separation", 5)
	col.add_child(build)
	return box


## "fizzled %d wizards" with 1 becomes "fizzled 1 wizard".
static func count_text(text: String, n: int) -> String:
	var words := (text % n).split(" ")
	if n == 1:
		var i := words.find("1")
		if i >= 0 and i + 1 < words.size():
			words[i + 1] = words[i + 1].trim_suffix("s")
	return " ".join(words)
