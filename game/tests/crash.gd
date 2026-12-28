extends "res://tests/online.gd"
## One player of an online match that gets interrupted, for tests/crash.sh and tests/host_drop.sh:
##   host [MODE]          hosts, and starts once two guests are in. With --each=... as in online.gd everyone has cards from the start
##   join ADDRESS NAME
##                        with --leave=3 they press Leave in the fight of round 3
##   back NAME            what the button on the title does: back to the unfinished match. A host starts it once nobody is missing.
##   take NAME            the other button: hosts a friend's unfinished match, and starts it once one friend is there
## --cut=ROUND,SECONDS    pulls this host's cable once that round's fight has begun
## --play-on              the host doesn't wait for friends whose connection is gone
## --quit=ROUND           the host ends the game for everyone in that round's fight
## --again                a guest whose host left presses the button to go back
## Prints a line whenever the phase, the scores or the cards change, and what a match that stands still says.

var told := ""
var held := ""


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	game.net.failed.connect(func(m): _say("FAILED " + m); get_tree().quit(1))
	game.net.waiting.connect(func(): _say("WAITING"))
	game.net.lost.connect(_lost)
	await get_tree().create_timer(0.5).timeout
	if args[0] == "join":
		game._join(args[2], args[1])
		return
	if args[0] in ["back", "take"]:
		_say("BUTTON %s / %s" % [game.ui.way_back, game.ui.take_over])
	if args[0] == "back":
		game._go_back(args[1])
	elif args[0] == "take":
		game.ui.player_name = args[1]
		game.ui.take_over_pressed.emit()
	else:
		game._host("Hosty")
	if args.size() > 1 and args[0] == "host":
		while game.mode == "menu":
			await get_tree().process_frame
		for i in Modes.LIST.size():
			if Modes.LIST[i].id == args[1]:
				game.sim.set_mode(i)
	while game.mode == "menu":
		await get_tree().process_frame
	if game.mode != "host":
		return
	_say("PORT %d" % game.net._udp.get_local_port())
	while game.sim.tanks.size() < 3 or game.sim.tanks.filter(func(p): return p.away).size() > int(args[0] == "take"):
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	game._start()
	var each := Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--each="))
	if each and args[0] == "host":
		_hand_out(each[0].trim_prefix("--each="))
	_cut()
	while true:  # hurry each round along
		await get_tree().process_frame
		if game.sim and game.sim.ph == Sim.Ph.FIGHT and game.sim.clock > 3.0:
			if game.sim.round_no == int(_option("--quit=", "-1")):
				_say("QUIT")
				game.ui.leave_pressed.emit()
				_say("TITLE " + game.ui.way_back)
				await get_tree().create_timer(1.0).timeout
				get_tree().quit()
				return
			var alive: Array = game.sim.tanks.filter(func(p): return p.alive)
			if game._held:
				pass
			elif Modes.hat_mode(game.sim.mode):
				alive.pick_random().worn = Modes.HAT.hold
			elif Modes.ball_mode(game.sim.mode):
				for q in game.sim.tanks.slice(1):
					q.spills = Modes.BALL.spills
			elif alive.size() > 1:
				var p: Sim.Tank = alive.pick_random()
				p.risen = 99  # no ghosts
				game.sim._hurt(p, 9999.0, null)


func _process(dt: float) -> void:
	super(dt)
	if not game:
		return
	var why := "%s %s" % [game.ui.hold_view.title, game.ui.hold_view.buttons.map(func(b): return b[0])] if game.ui.hold_view else ""
	if why != held:
		held = why
		_say("HOLD " + why if why else "GOES ON")
		if why and "--play-on" in OS.get_cmdline_user_args():
			game.ui.play_on_pressed.emit()
	if not game.roster or not game.snap or game.mode == "menu":
		return
	var now := "%s round %d, first to %d, %s" % [Sim.Ph.keys()[game.snap.ph], game.snap.round, game.roster.target, game.roster.players.map(func(p): return "%s%s %d+%d %s" % [p.name, " (away)" if p.away else " (bot)" if p.bot else "", p.wins, p.half, p.cards])]
	if game.mode == "guest" and game.snap.ph == Sim.Ph.FIGHT and OS.get_cmdline_user_args().has("--leave=%d" % game.snap.round):
		game.ui.leave_pressed.emit()
		_say("BYE")
		get_tree().quit()
		return
	if now != told:
		told = now
		_say(now)


func _option(name: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name):
			return a.trim_prefix(name)
	return other


func _lost(m: String) -> void:
	_say("LOST " + m)
	if not "--again" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	await get_tree().create_timer(1.0).timeout
	_say("TITLE %s" % game.ui.menu._note_text.text)
	game._go_back(game.net.get_meta("name"))


func _cut() -> void:
	var n := _option("--cut=", "").split(",")
	if n.size() < 2:
		return
	while game.snap.ph != Sim.Ph.FIGHT or game.snap.round != int(n[0]):
		await get_tree().process_frame
	game.net.plugged = false
	_say("CABLE out")
	await get_tree().create_timer(float(n[1])).timeout
	game.net.plugged = true
	_say("CABLE in")
