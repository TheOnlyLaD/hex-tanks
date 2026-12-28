extends Control
## Saves a picture of these cards as the game shows them:
##   TREADFUL_THEME=ink godot --path . res://tests/cards.tscn -- <file.png> <card id>...

func _ready() -> void:
	var words := OS.get_cmdline_user_args()
	var back := ColorRect.new()
	back.color = UiLook.PAPER.darkened(0.25)
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var n := words.size() - 1
	var across := 1
	while ceili(float(n) / across) * UiCard.SIZE.y * size.x / (across * (UiCard.SIZE.x + 8)) > size.y:
		across += 1
	for i in n:
		var card := UiCard.new(Cards.at(words[i + 1]))
		card.position = Vector2(i % across, i / across) * (UiCard.SIZE + Vector2(8, 8)) * size.x / (across * (UiCard.SIZE.x + 8))
		card.pivot_offset = Vector2.ZERO
		card.scale = Vector2.ONE * size.x / (across * (UiCard.SIZE.x + 8))
		add_child(card)
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(words[0])
	get_tree().quit()
