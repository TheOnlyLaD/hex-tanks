extends Node
## Saves a picture of every page of "How to play" and of the hints on the card screen.
## godot --path . res://tests/guide_shots.tscn -- <folder>

var ui: Ui
var folder := "user://"


func _ready() -> void:
	if OS.get_cmdline_user_args():
		folder = OS.get_cmdline_user_args()[0]
	ui = load("res://ui/ui.tscn").instantiate()
	add_child(ui)
	for i in UiGuide.TABS.size():
		ui.guide.open(i)
		await _shot("guide-%d" % i)
	ui.guide.close()
	var sim := Sim.new(5)
	sim.add("me", "Rosie")
	sim.add("dave", "Dave")
	ui.set_session(0, "", true, true)
	sim.start_match()
	ui.refresh(sim.snapshot(), sim.roster())
	ui.pause.toggle()
	await _shot("pause")
	ui.pause.close()
	sim.winner = 1
	for hand in [[], ["split", "plate", "wheels"]]:
		sim.tanks[0].cards = hand.map(func(c): return Cards.at(c))
		sim.round_no += 1
		sim.winner = 1
		sim._start_draft()
		sim.tanks[0].offer = [Cards.at("boom"), Cards.at("homing"), Cards.at("hat")]
		ui.refresh(sim.snapshot(), sim.roster())
		await get_tree().create_timer(1.0).timeout
		await _shot("draft-%d" % hand.size())
	get_tree().quit()


func _shot(shot_name: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(shot_name + ".png"))
