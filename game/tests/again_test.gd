extends SceneTree
## A pick made in one match must not count, or get in the way, in the next match's draft with the same round number.
## Run: godot --headless --path . -s tests/again_test.gd

var bad := 0


func _init() -> void:
	_go.call_deferred()


func _ok(what: String, good: bool) -> void:
	print("ok   " if good else "FAIL ", what)
	bad += int(not good)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Straight to a draft that the person lost, in round 3.
func _draft(game: Node) -> void:
	var sim: Sim = game.sim
	sim.start_match()
	await _frames(3)
	sim.round_no = 3
	sim.winner = sim.tanks[1].c
	for p in sim.tanks.slice(1):
		p.bot_t = 99.0
	sim._start_draft()
	for p in sim.tanks.slice(1):
		p.bot_t = 99.0
	await _frames(5)


func _go() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await _frames(3)
	game._practice("Tester")
	await _draft(game)
	var me: Sim.Tank = game.sim.find("me")
	_ok("nothing is picked by itself", me.pick < 0)
	game._choose(1)
	await _frames(3)
	_ok("a pick counts", me.pick == 1)
	await _draft(game)
	_ok("the last match's pick is forgotten", me.pick < 0)
	game._choose(2)
	await _frames(3)
	_ok("picking works again", me.pick == 2)
	print("problems: ", bad)
	quit(1 if bad else 0)
