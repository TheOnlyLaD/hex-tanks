extends Node
## The one-line hints: the right one at the right moment, once each, and none in the practice round.
## With a folder it also saves a picture of three of them.
## godot --headless --path . res://tests/hints_test.tscn [-- <folder>]

var ui: Ui
var bad := 0
var folder := ""


func check(what: String, good: bool) -> void:
	print("good   " if good else "WRONG  ", what)
	bad += 0 if good else 1


func _ready() -> void:
	if OS.get_cmdline_user_args():
		folder = OS.get_cmdline_user_args()[0]
	ui = load("res://ui/ui.tscn").instantiate()
	add_child(ui)
	ui.hinted = []
	for b in Bosses.LIST:
		check("%s has a hint" % b.name, ui.hints.text("boss_" + b.id) != "")
	for id in UiHints.LINES:
		check("the line for %s has its key names in" % id, not "{" in ui.hints.text(id))

	ui.set_session(0, true, true)
	await _fight({"solo": true, "boss": -1})
	check("a first battle says what to do", _shown() == ui.hints.text("fight"))
	await _picture("hint-fight")
	for i in UiHints.HITS + 1:
		_step({"hp": 90.0 - i * 10.0})
	await _next()
	check("hit again and again: the ward", _shown() == ui.hints.text("ward"))
	_step({"hp": 10.0})
	await _next()
	check("nearly out: be careful", _shown() == ui.hints.text("low"))
	_step({"hp": 10.0}, 20.0)
	await _next()
	check("never hopped: the hop", _shown() == ui.hints.text("hop"))
	await _fight({"solo": true, "boss": -1})
	check("the second battle is quiet", _shown() == "")

	for id in Cards.CLASSES:
		check("%s has a job against bosses" % id, ui.hints.text("job_" + id) != "" and not "{" in ui.hints.text("job_" + id))
		check("%s has a hint" % id, ui.hints.text("class_" + id) != "" and not "{" in ui.hints.text("class_" + id))
	await _fight({"solo": true, "boss": -1}, [Cards.at("dozer")])
	check("a first fight as a class says how", _shown() == ui.hints.text("class_dozer"))
	await _fight({"solo": true, "boss": 1, "boss_kind": 1})
	check("a new boss gets its own hint", _shown() == ui.hints.text("boss_" + Bosses.LIST[1].id))
	await _picture("hint-boss")
	await _fight({"solo": true, "boss": 1, "boss_kind": 2})
	check("the next boss another", _shown() == ui.hints.text("boss_" + Bosses.LIST[2].id))

	var run := QuestSim.new(5)
	run.begin("Rosie")
	ui.show_quest(run.view())
	ui.hints._process(0.0)
	check("a run's first treasure", _shown() == ui.hints.text("treasure"))
	await _picture("hint-treasure")
	run.pick(0)
	run.run.path[0][0] = ["fight", "tough"]
	ui.show_quest(run.view())
	ui.hints._process(0.0)
	check("the map", _shown() == ui.hints.text("map"))
	await _picture("hint-map")
	await _next()
	check("a tough battle to choose", _shown() == ui.hints.text("tough"))
	run.run.path[0][0] = ["fight", "rest"]
	ui.show_quest(run.view())
	ui.hints._process(0.0)
	check("a rest to choose", _shown() == ui.hints.text("rest"))
	ui.show_quest({})
	check("gone with the map", _shown() == "")

	var again: Ui = load("res://ui/ui.tscn").instantiate()
	add_child(again)
	check("the next start remembers them", again.hinted.has("ward") and not again.hinted.has("lava"))
	ui.hints.off = true
	ui.hint("lava")
	await get_tree().process_frame
	check("none in the practice round", _shown() == "")
	ui.show_menu()
	check("back on afterwards", not ui.hints.off)
	print("hints: ", "all good" if bad == 0 else "%d WRONG" % bad)
	get_tree().quit(bad)


var _snap := {}
var _roster := {}


## Starts a new fight and waits past the first quiet moment.
func _fight(extra: Dictionary, cards: Array = []) -> void:
	var sim := Sim.new(5)
	sim.add("me", "Rosie")
	sim.add("foe", "Dave")
	sim.start_match()
	sim.tanks[0].cards = cards
	_snap = sim.snapshot()
	_snap.goal = []  # whichever map came up
	_roster = sim.roster()
	_roster.merge(extra, true)
	_snap.ph = Sim.Ph.COUNT
	ui.refresh(_snap, _roster)
	_step({"hp": 100.0})
	ui.hints._process(UiHints.FIRST + 0.1)
	await get_tree().process_frame


func _step(change: Dictionary, seconds := 0.0) -> void:
	_snap.ph = Sim.Ph.FIGHT
	_snap.tanks[0].merge(change, true)
	ui.hints._process(seconds)
	ui.refresh(_snap, _roster)


## Lets the line that is up run out, so the one behind it shows.
func _next() -> void:
	ui.hints._process(ui.hints._left)
	ui.hints._process(0.0)
	await get_tree().process_frame


func _shown() -> String:
	return ui.hints._box.get_child(0).text if ui.hints._box else ""


func _picture(shot_name: String) -> void:
	if folder == "":
		return
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(shot_name + ".png"))
