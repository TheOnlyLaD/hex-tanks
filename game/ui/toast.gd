class_name UiToast
extends Control
## A small note in the top right corner for each achievement as it is earned, and for news about a friend. Several wait for each other.

const SHOW := 3.5
const WIDTH := 326.0
const TOP := 84.0         ## below the scores and the ping
const UNDER_WINNER := 128.0  ## below who won the match

var ui: Ui
var _waiting: Array[Dictionary] = []
var _busy := false


## `feat` is a position in Feats.LIST.
func add(feat: int) -> void:
	var f := Feats.LIST[feat]
	_add({"head": "Achievement", "title": f.name, "text": f.text, "prize": Looks.earned_by(f.id)})


## Something about a friend, see Record.rivalry.
func say(title: String, text: String) -> void:
	_add({"head": "", "title": title, "text": text, "prize": ""})


func _add(note: Dictionary) -> void:
	_waiting.append(note)
	visible = true
	if not _busy:
		_next()


## A notice from the end of a battle would lie on the cards of the adventure's next screen: it moves over to the left.
## One from the end of a round would lie on the cards to pick from: it moves down into the empty corner.
func _process(_dt: float) -> void:
	if _busy and get_child_count() and ui.phase() == Sim.Ph.DRAFT and not ui.quest.visible and get_child(-1).position.x > size.x / 2.0:
		var box: Control = get_child(-1)
		box.position = Vector2(16.0, size.y - box.size.y - 12.0)
	if _busy and ui.quest.visible and get_child_count() and get_child(-1).position.x > size.x / 2.0:
		get_child(-1).position.x = 16.0


func _next() -> void:
	_busy = not _waiting.is_empty()
	if not _busy:
		return
	var note: Dictionary = _waiting.pop_front()
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiLook.box(UiLook.PAPER, 2, Vector2(8, 6)))
	box.mouse_filter = MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(row)
	if note.head:
		row.add_child(UiBadge.new(1.0))
	var words := VBoxContainer.new()
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var width := WIDTH - (100.0 if note.head else 36.0)
	if note.head:
		words.add_child(UiLook.label(note.head, UiLook.SMALL, UiLook.INK, UiLook.HEAVY))
	words.add_child(UiLook.wrapped(UiLook.label(note.title, 22, UiLook.INK, UiLook.HEADING), width))
	words.add_child(UiLook.wrapped(UiLook.label(note.text, UiLook.SMALL, UiLook.INK), width))
	if note.prize:
		words.add_child(UiLook.wrapped(UiLook.label("New for your tank: " + note.prize, UiLook.SMALL, UiLook.GOOD, UiLook.HEAVY), width))
	add_child(box)
	box.custom_minimum_size.x = WIDTH
	box.position = Vector2(size.x, UNDER_WINNER if ui.awards.visible else TOP)
	var to := size.x - WIDTH - 16.0
	var ended: bool = ui.quest.visible and ui.quest_view.get("at", "") in ["won", "lost"]
	var picking := ui.phase() == Sim.Ph.DRAFT
	if picking or ui.quest.visible:  # on the left there, clear of the big button and the cards
		box.position.x = -WIDTH
		to = 16.0
	if picking or ui.quest.visible or ui.roster.get("solo", false):  # below the cards of the adventure, which may come while it shows
		box.position.y = size.y - box.get_combined_minimum_size().y - (12.0 if ended or picking else 64.0)  # beside the buttons under the results, not over them
	if note.head:
		ui.ui_sound.emit("achievement")
	var t := box.create_tween()
	t.tween_property(box, "position:x", to, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(SHOW)
	t.tween_property(box, "modulate:a", 0.0, 0.25)
	t.tween_callback(func():
		box.queue_free()
		_next())
