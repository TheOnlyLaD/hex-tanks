class_name UiPause
extends Control
## Esc during a game. Online play can't stop for one person, so the match keeps going behind it.

var ui: Ui
var _sound: Button
var _music: Button
var _leave: Button


func _ready() -> void:
	var s := UiLook.shade(0.6)
	add_child(s)
	var mid := CenterContainer.new()
	add_child(mid)
	UiLook.fill(mid)
	var panel := PanelContainer.new()
	mid.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 280
	panel.add_child(col)
	col.add_child(UiLook.shout("Menu", UiLook.TITLE, UiLook.HOT))
	col.add_child(UiLook.button(ui, "Keep playing", close, "MainButton", false))
	_sound = UiLook.button(ui, "", func(): ui.set_sound(not ui.sound_on); _names(), "", false)
	_music = UiLook.button(ui, "", func(): ui.set_music(not ui.music_on); _names(), "", false)
	col.add_child(_sound)
	col.add_child(_music)
	_leave = UiLook.button(ui, "", func(): close(); ui.leave_pressed.emit(), "", false)
	col.add_child(_leave)
	visibility_changed.connect(_names)
	_names()


func _names() -> void:
	_sound.text = "Sound: on" if ui.sound_on else "Sound: off"
	_music.text = "Music: on" if ui.music_on else "Music: off"
	_leave.text = "End the game for everyone" if ui.is_host and not ui.is_solo else "Main menu"


func toggle() -> void:
	visible = not visible


func close() -> void:
	visible = false
