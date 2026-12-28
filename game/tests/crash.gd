extends "res://tests/online.gd"
## One player of an online match that gets interrupted, for tests/crash.sh:
##   host [MODE]          hosts, and starts once two guests are in. With --each=... as in online.gd everyone has cards from the start
##   join ADDRESS NAME
##                        with --leave=3 they press Leave in the fight of round 3
##   back NAME            what the button on the title does: back to the unfinished match. A host starts it once nobody is missing.
## Prints a line whenever the phase, the scores or the cards change.

var told := ""


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	game.net.failed.connect(func(m): _say("FAILED " + m); get_tree().quit(1))
	game.net.lost.connect(func(m): _say("LOST " + m); get_tree().quit())
	await get_tree().create_timer(0.5).timeout
	if args[0] == "join":
		game._join(args[2], args[1])
		return
	if args[0] == "back":
		_say("BUTTON " + game.ui.way_back)
		game._go_back(args[1])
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
	while game.sim.tanks.size() < 3 or game.sim.tanks.any(func(p): return p.away):
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	game._start()
	var each := Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--each="))
	if each and args[0] == "host":
		_hand_out(each[0].trim_prefix("--each="))
	while true:  # hurry each round along
		await get_tree().process_frame
		if game.sim and game.sim.ph == Sim.Ph.FIGHT and game.sim.clock > 3.0:
			var alive: Array = game.sim.tanks.filter(func(p): return p.alive)
			if Modes.hat_mode(game.sim.mode):
				alive.pick_random().worn = Modes.HAT.hold
			elif alive.size() > 1:
				var p: Sim.Tank = alive.pick_random()
				p.risen = 99  # no ghosts
				game.sim._hurt(p, 9999.0, null)


func _process(dt: float) -> void:
	super(dt)
	if not game or not game.roster or not game.snap or game.mode == "menu":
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
