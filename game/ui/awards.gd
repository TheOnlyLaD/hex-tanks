class_name UiAwards
extends Control
## The end of a match: the champion, the final scores, and one award each.

const COLUMN := 262.0

var ui: Ui
var _title: Label
var _row: HBoxContainer
var _keep: Button
var _again: Button
var _wait: Label
var _lobby: Button
var _key := 0
var _shown := false


func _ready() -> void:
	add_child(UiLook.shade(0.72))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 20)
	add_child(col)
	UiLook.fill(col)
	_title = UiLook.shout("", 80)
	col.add_child(_title)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 18)
	col.add_child(_row)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(foot)
	_keep = UiLook.button(ui, "Keep playing", func(): ui.keep_pressed.emit(), "MainButton", false)
	foot.add_child(_keep)
	_again = UiLook.button(ui, "New match", func(): ui.start_pressed.emit(), "", false)
	foot.add_child(_again)
	_lobby = UiLook.button(ui, "Back to lobby", func(): ui.lobby_pressed.emit(), "", false)
	foot.add_child(_lobby)
	_wait = UiLook.label("The host can keep this match going or start a new one. You can leave any time.")
	foot.add_child(_wait)
	foot.add_child(UiLook.button(ui, "Main menu", func(): ui.leave_pressed.emit(), "", false))
	visibility_changed.connect(func():
		if not visible:
			_key = 0
			_shown = false)


func refresh() -> void:
	var key := hash([ui.roster, ui.snap.winner, ui.my_colour])
	if key == _key:
		return
	_key = key
	_again.visible = ui.is_host or ui.is_solo
	_again.disabled = ui.roster.players.size() < 2
	_keep.visible = _again.visible and ui.roster.has("step")
	_keep.disabled = _again.disabled
	_keep.text = "Keep playing to %d" % (ui.roster.target + ui.roster.get("step", 0))
	_wait.visible = not _again.visible
	_lobby.visible = _again.visible
	var champ := ui.player(ui.snap.winner)
	_title.text = "Match over" if champ.is_empty() else ("You win the match!" if champ.c == ui.my_colour else "%s wins the match!" % champ.name)
	var team := Modes.side(ui.mode(), ui.snap.winner)
	if team >= 0:
		_title.text = "Your team wins the match!" if ui.won(ui.my_colour) else "%s wins the match!" % Modes.TEAMS[team].name
	UiLook.fit(_title, size.x - 120.0, 80)
	UiLook.tint(_title, UiLook.HOT if champ.is_empty() else (UiLook.player(champ.c) if team < 0 else UiLook.side(team)))
	var order: Array = ui.roster.players.duplicate()
	order.sort_custom(func(a, b): return a.wins > b.wins or (a.wins == b.wins and a.c < b.c))
	UiLook.clear(_row)
	for i in order.size():
		var c := _column(order[i], i + 1 if team < 0 else (1 if ui.won(order[i].c) else 2))
		_row.add_child(c)
		if _shown:
			continue
		c.modulate.a = 0.0
		var t := c.create_tween()
		t.tween_interval(0.5 + 0.45 * (order.size() - 1 - i))  # last place first
		t.tween_callback(func():
			c.pivot_offset = c.size / 2.0
			ui.ui_sound.emit("award"))
		t.tween_property(c, "modulate:a", 1.0, 0.1)
		t.parallel().tween_property(c, "scale", Vector2.ONE, 0.35).from(Vector2.ONE * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shown = not ui.roster.awards.is_empty()


func _column(p: Dictionary, place: int) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(COLUMN, 320)
	box.add_theme_stylebox_override("panel", UiLook.panel(Vector2(12, 12)))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	box.add_child(col)
	var who := UiLook.tag(p.name + (" (you)" if p.c == ui.my_colour else ""), UiLook.player(p.c), 22)
	UiLook.short(who.get_node("Text"), COLUMN - 60)
	col.add_child(who)
	var score := UiLook.label("%d %s%s won" % [p.wins, "point" if ui.need() > 1 else "round", "" if p.wins == 1 else "s"], UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(score)
	col.add_child(UiRosette.new(place, UiLook.player(p.c)))
	var award := PanelContainer.new()
	award.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 0, Vector2(8, 6), 12))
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
	for l in [UiLook.label(title, 24, UiLook.INK, UiLook.HEADING), UiLook.label(text, 16, UiLook.INK)]:
		UiLook.wrapped(l, COLUMN - 60)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(l)
	var build := HFlowContainer.new()
	build.alignment = FlowContainer.ALIGNMENT_CENTER
	build.add_theme_constant_override("h_separation", 5)
	build.add_theme_constant_override("v_separation", 5)
	col.add_child(build)
	UiLook.show_cards(build, p.cards, COLUMN - 34.0, 4, 6, UiLook.ON_PANEL, 15)
	return box


## "fizzled %d wizards" with 1 becomes "fizzled 1 wizard".
static func count_text(text: String, n: int) -> String:
	var words := (text % n).split(" ")
	if n == 1:
		var i := words.find("1")
		if i >= 0 and i + 1 < words.size():
			words[i + 1] = words[i + 1].trim_suffix("s")
	return " ".join(words)
