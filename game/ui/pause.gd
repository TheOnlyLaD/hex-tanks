class_name UiPause
extends Control
## Esc during a game. Alone, the match stops until it closes. Online play can't stop for one person, so it keeps going.

var ui: Ui
var _leave: Button
var _chat: Button


func _ready() -> void:
	var s := UiLook.shade(UiSheet.SHADE)
	add_child(s)
	var mid := CenterContainer.new()
	add_child(mid)
	UiLook.fill(mid)
	var panel := PanelContainer.new()
	mid.add_child(panel)
	UiLook.keep_inside(mid, panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 280
	panel.add_child(col)
	col.add_child(UiLook.shout("Menu", UiLook.TITLE, UiLook.HOT))
	col.add_child(UiLook.button(ui, "Keep playing", close, "MainButton", false))
	col.add_child(UiLook.button(ui, "Settings", func(): ui.settings.open(), "", false))
	col.add_child(UiLook.button(ui, "How to play", func(): ui.guide.open(), "", false))
	col.add_child(UiLook.button(ui, "Achievements", func(): ui.trophies.open(), "", false))
	_chat = UiLook.button(ui, "Players and chat", func(): ui.chat_sheet.open(), "", false)
	col.add_child(_chat)
	_leave = UiLook.button(ui, "", func(): close(); ui.leave_pressed.emit(), "", false)
	col.add_child(_leave)
	visibility_changed.connect(_names)
	_names()


func _names() -> void:
	_chat.visible = not ui.is_solo
	_leave.text = "End the game for everyone" if ui.is_host and not ui.is_solo else "Main menu"


func toggle() -> void:
	visible = not visible


func close() -> void:
	visible = false
