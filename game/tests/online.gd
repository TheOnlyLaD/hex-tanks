extends Node
## One player of an automatic online match. Start several copies:
##   godot --headless --path . res://tests/online.tscn -- --router=none host
##   godot --headless --path . res://tests/online.tscn -- --router=none join 127.0.0.1
## A third word after `host 3` is a mode (teams, chaos), or rules and cards to force, such as opposite,moon,panic,glue.
## After `join 127.0.0.1` a third word is the player's name.
## --maps=3,7,12 on the host plays only those maps.
## --custom on the host changes every number and leaves out half the cards and maps.
## --preset on the host plays Bumper Derby, see scripts/presets.gd.
## --lobby on the host waits in the lobby and after the match until every guest is ready, plays a rematch, and then removes the last guest.
## --storm on the host keeps the arena full of harmless bolts, as many as the game allows.
## --gallery lets the fizzled throw things for ten seconds a round, and tells whether the host saw the same hits as the thrower.
## --dig drives at the nearest wall that a bulldozer can break, and tells how well the guest knew when it would.
## --each=truck+axel,van+bass,castle+dog on the host gives every player cards of their own, in the order they joined.
## --busy also casts and wards, sometimes holding the button, as people do.
## --hunt on the host, with the mode boss, has the boss use parcels and crates all the time. Guests tell what they saw of them.
## --stick drives with a controller's sticks, never quite still, instead of keys.
## --chat says something every second: phrases, faces for cards and marks for teammates. Give it to everyone, with the mode teams.
## Leave out --router=none on the host to have the router open a port.

var game: Node
var gap := 0.0
var worst_gap := 0.0
var last_t := -1
var worst_miss := 0.0
var turn := 0.0
var beat := 0
var fixes := []
var big := []
var fell := -9999  # when this tank last fell into a gap
var health := []  # [when, hit points] of the last moments
var ping := 0.0
var slow := 0.0
var phases := {}
var picks := {}
var last := ""
var most_bolts := 0
var counted := -1
var whole := 0
var torn := 0
var chat := {"wait": 1.0, "said": 0, "heard": {}, "marks": {}, "faces": 0, "seen": 0}
var throws := {"n": 0, "seen": 0, "told": 0, "due": []}
var hunts := {"marks": 0, "was": false, "wrapped": 0, "events": {}, "in": false, "fixes": []}
var walls := {"mine": 0, "gone": 0, "round": -1, "at": -9999, "broke": 0, "wrong": 0, "ahead": [], "fixes": [], "since": {}}


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	game.net.failed.connect(func(m): _say("FAILED " + m); get_tree().quit(1))
	game.net.lost.connect(func(m): _say("LOST " + m); _report(); get_tree().quit())
	await get_tree().create_timer(0.5).timeout
	game.banner.told.connect(func(text): _say("NOTICE " + text))
	game.ui.look = Looks.surprise()
	_say("LOOK %s" % [game.ui.look])
	if args[0] == "host":
		game._host("Hosty")
		while game.mode != "host":
			await get_tree().process_frame
		_say("PORT %d" % game.net._udp.get_local_port())
		game.net.status_changed.connect(func(): if game.net.status().door != Net.Door.ASKING: _say("INVITE " + game.net.status().invite))
		var began := Time.get_ticks_msec()
		while game.sim.tanks.size() < int(args[1]) and Time.get_ticks_msec() - began < 30000:
			await get_tree().process_frame
		_say("players %s" % [game.sim.tanks.map(func(p): return p.name)])
		await get_tree().create_timer(1.0).timeout
		game.sim.target = 2
		var lobby := "--lobby" in OS.get_cmdline_user_args()
		if lobby:
			await _all_ready("in the lobby")
		var kind := -1
		for i in Modes.LIST.size():
			if args.size() > 2 and Modes.LIST[i].id == args[2]:
				kind = i
				game.sim.set_mode(i)
		if Modes.teams(game.sim.mode):  # a guest whose colour changes must still steer the right tank
			Modes.mix(game.sim)
			await get_tree().create_timer(1.5).timeout
		var bag := Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--maps="))
		if bag:  # play only these, by position in Maps.LIST
			game.sim.map_bag = Array(bag[0].trim_prefix("--maps=").split(",")).map(func(m): return int(m))
		if "--preset" in OS.get_cmdline_user_args():
			game.ui.custom_changed.emit(Presets.make(Presets.LIST[1]))
			await get_tree().create_timer(1.5).timeout
		if "--custom" in OS.get_cmdline_user_args():
			game.ui.custom_changed.emit({"health": 150, "damage": 200, "speed": 160, "cards": 3, "rules": 2, "off": range(0, Cards.LIST.size(), 2), "maps": range(0, 18, 2)})
			await get_tree().create_timer(1.5).timeout
		game._start()
		_say("%s with %s" % [Modes.LIST[game.sim.mode].name, game.sim.tanks.map(func(p): return [p.c, p.name, p.cards.size()])])
		if args.size() > 2 and kind < 0:
			var ids := Array(args[2].split(",")).map(func(c): return Cards.at(c))
			if ids.has(-1):
				_say("FAILED no such mode, rule or card in %s" % args[2])
				get_tree().quit(1)
				return
			game.sim.rules = ids.filter(func(c): return Cards.LIST[c].kind == "rule")
			for p in game.sim.tanks:
				p.cards = ids.filter(func(c): return Cards.LIST[c].kind != "rule")
			game.sim.start_round()
		var each := Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--each="))
		if each:
			_hand_out(each[0].trim_prefix("--each="))
		while game.sim.ph != Sim.Ph.WIN and Time.get_ticks_msec() - began < 95000:
			await get_tree().process_frame
			if Modes.hat_mode(game.sim.mode):  # a few fizzles and comebacks, then it is over
				if game.sim.ph == Sim.Ph.FIGHT and game.sim.clock > 4.0 and game.sim.tanks.all(func(p): return p.alive and p.tally.hat == 0.0):
					game.sim.tanks[1].tally.hat = 0.1
					game.sim._hurt(game.sim.tanks[1], 999.0, null)
				if game.sim.ph == Sim.Ph.FIGHT and game.sim.clock > 12.0:
					game.sim.tanks[game.sim.round_no % 2].worn = Modes.HAT.hold
				continue
			if Modes.ball_mode(game.sim.mode):  # a fizzle and a comeback, spills now and then, until everyone else's cauldron is closed
				var s: Sim = game.sim
				if s.ph == Sim.Ph.FIGHT and s.clock > 3.0 and s.tanks.all(func(p): return p.alive and p.gone == 0.0) and s.clock < 3.1:
					s._hurt(s.tanks[1], 999.0, s.tanks[0])
				var best: Sim.Tank = s.tanks[s.round_no % 2]
				if s.ph == Sim.Ph.FIGHT and s.clock > 5.0 + s.tanks.reduce(func(n, p): return n + p.spills, 0) * 1.5:
					for p in s.tanks:
						if p != best and p.spills < Modes.BALL.spills:
							s.balls[0].wait = 0.0
							s.balls[0].last = best
							s.balls[0].vel = Vector2.ZERO
							s.balls[0].pos = SimBall.corner(p.pot).move_toward(Vector2(640, 360), 60.0)
							break
				continue
			if "--gallery" in OS.get_cmdline_user_args() and game.sim.ph == Sim.Ph.FIGHT and game.sim.clock < 14.0:
				for p in game.sim.tanks:
					p.hp = p.s.hp
				var out: Sim.Tank = game.sim.tanks[game.sim.round_no % game.sim.tanks.size()]
				if game.sim.clock > 2.0 and out.alive:
					game.sim._fizzle(out, null)
			if "--hunt" in OS.get_cmdline_user_args() and game.sim.ph == Sim.Ph.FIGHT and game.sim.clock < 25.0:
				game.sim._hunt_turn = 1
				game.sim.rules = []
				game.sim._boss_rest = minf(game.sim._boss_rest, 0.5)
				for p in game.sim.tanks:
					if p.s.hp < 2000.0:  # nobody fizzles, but a hit still shows
						p.s.hp = 2000.0
						p.hp = 2000.0
				continue
			if game.sim.ph == Sim.Ph.FIGHT and game.sim.clock > 4.0 and Modes.last_standing(game.sim.mode, game.sim.tanks.filter(func(p): return p.alive)) == -2:  # hurry the round along
				var alive: Array = game.sim.tanks.filter(func(p): return p.alive)
				if alive.size() > 1:  # it may take a frame before the round is called
					game.sim._hurt(alive[-1 if game.sim.round_no % 2 else 0], 999.0, alive[1] if alive.size() > 2 else null)
		_say("match over in phase %d after %d rounds, awards %d" % [game.sim.ph, game.sim.round_no, game.sim.awards.size()])
		await get_tree().create_timer(1.5).timeout
		if lobby:
			_say("match wins %s" % [game.sim.tonight])
			await _all_ready("for another")
			game.ui.lobby_pressed.emit()
			await _all_ready("back in the lobby")
			game._start()
			var last_one: Sim.Tank = game.sim.tanks[-1]
			game.ui.remove_player_pressed.emit(last_one.c)
			await get_tree().create_timer(1.0).timeout
			_say("removed %s, left: %s" % [last_one.name, game.sim.tanks.map(func(p): return p.name)])
		game.sim.keep_playing()  # play on: the guests must follow into the next round
		while game.sim.ph != Sim.Ph.FIGHT and Time.get_ticks_msec() - began < 115000:
			await get_tree().process_frame
		await get_tree().create_timer(1.0).timeout
		_report()
		game.net.close()
		get_tree().quit()
	else:
		game._join(args[2] if args.size() > 2 else "Guest" + str(randi() % 90), args[1])


func _all_ready(where: String) -> void:
	while game.sim.tanks.slice(1).any(func(p): return not p.ready and not p.bot):
		await get_tree().process_frame
	_say("everyone is ready " + where)


## Gives each player their own cards and starts a round with them.
func _hand_out(text: String) -> void:
	var hands := Array(text.split(","))
	for i in mini(hands.size(), game.sim.tanks.size()):
		game.sim.tanks[i].cards = Array(hands[i].split("+")).map(func(c): return Cards.at(c))
	game.sim.start_round()


func _say(s: String) -> void:
	print("[%s] %s" % [game.mode, s])


func _report() -> void:
	_say(last)
	_say("phases seen %s, picks %s, longest wait between updates %d ms, worst prediction miss %d units, 9 in 10 under %.1f, ping %d ms, delay %d ms" % [phases.keys(), picks.keys(), worst_gap * 1000, worst_miss, _most(), ping, slow])
	_say("%d updates checked, big corrections: %s" % [fixes.size(), big])
	if chat.said:
		_say("tried to talk %d times, heard from others %s, %d of those faces, marks on screen %s" % [chat.said, chat.heard, chat.faces, chat.marks])
	if throws.n:
		_say("threw %d times, saw %d bonks, the host counted %d" % [throws.n, throws.seen, throws.told])
	if hunts.marks:
		hunts.fixes.sort()
		_say("saw %d marks and was wrapped up %d times, news %s. Corrections in a parcel: %s" % [hunts.marks, hunts.wrapped, hunts.events.values(), "9 in 10 under %.1f, worst %.1f" % [hunts.fixes[hunts.fixes.size() * 9 / 10], hunts.fixes[-1]] if hunts.fixes else "none"])
	if walls.broke:
		walls.fixes.sort()
		_say("broke %d walls, %d of them not according to the host, seen %s ms ahead of it. Corrections around that time: 9 in 10 under %.1f, worst %.1f" % [walls.broke, walls.wrong, walls.ahead, walls.fixes[walls.fixes.size() * 9 / 10], walls.fixes[-1]] if walls.fixes else "broke %d walls" % walls.broke)
	_say("at most %d bolts at once, %d of %d updates never got all their bolts" % [most_bolts, torn, whole])


func _chat(dt: float) -> void:
	for e in game.snap.events:
		if e[0] <= chat.seen:
			continue
		chat.seen = e[0]
		if e[1] == Sim.Ev.TAUNT and e[4] != game.me:
			var who: String = game._player(e[4]).get("name", "?")
			chat.heard[who] = chat.heard.get(who, 0) + 1
			chat.faces += int(Chat.is_face(e[5]))
	for m in game.overlay.marks:
		if m.t < dt * 1.5:
			var who: String = game._player(m.c).get("name", "?")
			chat.marks[who] = chat.marks.get(who, 0) + 1
	chat.wait -= dt
	if chat.wait > 0.0:
		return
	chat.wait = 1.0
	chat.said += 1
	if game.snap.ph == Sim.Ph.DRAFT and game.ui.draft._aimed >= 0:
		game.ui.draft.react(randi() % 4)
	elif chat.said % 2:
		game._mark()
	else:
		game.ui.said.emit(Chat.at(Chat.wheel(game.snap.ph, game.ui.has_mates()).pick_random()), Vector2i.ZERO)


## Nine in ten corrections were smaller than this.
func _most() -> float:
	fixes.sort()
	return fixes[fixes.size() * 9 / 10] if fixes else 0.0


func _process(dt: float) -> void:
	if not game or not game.snap or game.mode == "menu":
		return
	if game.sim and game.sim.ph == Sim.Ph.FIGHT and "--storm" in OS.get_cmdline_user_args():
		while game.sim.bolts.size() < Sim.MAX_BOLTS:
			var o: Sim.Tank = game.sim.tanks[0]  # all from one tank, or they would knock each other out
			var b: Sim.Bolt = game.sim._bolt(o, Vector2(randf_range(40, 1240), randf_range(40, 680)), randf() * TAU, o.s)
			b.d = 0.0
			game.sim.bolts.append(b)
	if game.mode == "guest" and game.snap.ph == Sim.Ph.FIGHT:
		most_bolts = maxi(most_bolts, game.snap.bolts.size() / 5)
		if game.history.size() > 14:  # what is drawn now has all its packets, or it never will
			var old: Dictionary = game.history[-14]
			if old.t != counted:
				counted = old.t
				whole += 1
				torn += int(old.get("torn", false))
	phases[int(game.snap.ph)] = true
	if game.roster:
		var mine: Dictionary = game._player(game.me)
		last = "custom %s, counts %s, colour %d, playing as %s, phase %d, first to %d, mode %s, wins %s, looks %s" % [Custom.changes(game.roster.custom), game.roster.counts, game.me, mine.get("name", "nobody"), int(game.snap.ph), game.roster.target, Modes.LIST[game.roster.mode].id, game.roster.players.map(func(p): return [p.c, p.wins]), game.roster.players.map(func(p): return [p.name, p.get("look", [])])]
	gap += dt
	ping = maxf(ping, game.ping)
	slow = maxf(slow, game._delay)
	if game.snap.t != last_t:
		last_t = game.snap.t
		worst_gap = maxf(worst_gap, gap)
		gap = 0.0
	# drive about, hop, and pick cards like a person would
	turn -= dt
	if turn < 0.0:
		turn = randf_range(0.3, 1.6)
		beat = randi() % 4
	if "--dig" in OS.get_cmdline_user_args() and game.pred and game.snap.ph == Sim.Ph.FIGHT:
		beat = _to_a_wall(beat)
	if "--stick" in OS.get_cmdline_user_args():
		_sticks()
	else:
		_keys()
	if randf() < 0.01:
		game._hop()
	if "--busy" in OS.get_cmdline_user_args():
		if randf() < 0.05:
			game._press("_shots")
		if turn < 0.3 and Input.is_physical_key_pressed(KEY_SPACE) or randf() < 0.01:
			_key(KEY_SPACE, not Input.is_physical_key_pressed(KEY_SPACE))
	if game.snap.ph == Sim.Ph.DRAFT and game.me >= 0:
		var p: Dictionary = game._player(game.me)
		if p and p.offer and p.pick < 0:
			game._choose(1)
			picks[game.snap.round] = true
	if game.mode == "guest" and not game._up and game.snap.ph in [Sim.Ph.LOBBY, Sim.Ph.WIN]:
		game.ui.ready_pressed.emit()
	if "--chat" in OS.get_cmdline_user_args():
		_chat(dt)
	if game.ui.ready_button.visible:
		game.ui.draft.say_ready()
	if "--gallery" in OS.get_cmdline_user_args():
		_heckle()
	var marked: bool = game.snap.get("hunt", []) != []
	hunts.marks += int(marked and not hunts.was)
	hunts.was = marked
	for e in game.snap.get("events", []):
		if e[1] == Sim.Ev.HUNT and e[5] > 0:
			hunts.events[e[0]] = ["", "wrapped", "freed", "burst", "thrown back", "crashed"][e[5]]
		if e[1] == Sim.Ev.FALL and e[4] == game.me and game.snap.ph == Sim.Ph.FIGHT:
			fell = game.snap.t
	if game.mode == "guest" and game.pred and game.snap.ph == Sim.Ph.FIGHT:
		for t in game.snap.tanks:
			if t.c != game.me:
				continue
			health = health.filter(func(h): return h[0] > game.snap.t - 300)
			health.append([game.snap.t, t.hp])
			_watch_walls()
			if t.get("parcel", false):
				hunts.wrapped += int(not hunts.in)
				hunts.fixes.append(game.fix)
			hunts.in = t.get("parcel", false)
			if game.fix > 0.0:
				worst_miss = maxf(worst_miss, game.fix)
				fixes.append(game.fix)
				if game.fix > 30.0:
					var hit: bool = health.any(func(h): return h[1] > t.hp)  # only the host knows about a hit, so its knock always comes as a surprise
					big.append("%d on %s%s" % [game.fix, Maps.LIST[game.snap.map].name, ", fell" if fell > game.snap.t - 400 else ", in a parcel" if t.get("parcel", false) else ", hit" if hit else ", NOT HIT" + _state(t)])
				game.fix = 0.0


## Throws at where a tank will be, and checks what it looked like on this screen when it came down.
func _heckle() -> void:
	throws.told = game.gallery.bonks
	for at in throws.due.filter(func(d): return game._view_t >= d.when):
		throws.due.erase(at)
		if game.snap.ph == Sim.Ph.FIGHT and _shown().any(func(p): return at.spot.distance_to(p[0]) < 20.0 + Sim.BONK_REACH):
			throws.seen += 1
	var foes := _shown()
	if game.gallery.can_throw() and foes:
		game.gallery.spot = (foes[0][0] + foes[0][1] * Sim.FLIGHT).clamp(Vector2.ZERO, Vector2(Sim.W, Sim.H))
		throws.n += 1
		throws.due.append({"when": game._view_t + Sim.FLIGHT * 1000.0, "spot": game.gallery.spot})
		game._throw()


## [where, speed] of everyone else's tank as drawn right now.
func _shown() -> Array:
	var out := []
	for c in game.tanks:
		var at: Vector3 = game.tanks[c].position
		var v := Vector2.ZERO
		for p in game.snap.tanks:
			if p.c == c:
				v = Vector2(p.vx, p.vy)
		if c != game.me:
			out.append([Vector2(at.x / Shapes.U + Sim.W / 2.0, at.z / Shapes.U + Sim.H / 2.0), v])
	return out


## What was going on with this tank when the two computers disagreed.
func _state(t: Dictionary) -> String:
	var out := " " + Cards.class_of(game._player(game.me).get("cards", []))
	for k in ["ward", "slow", "ice", "hat", "muddle", "zoom", "ghost", "held", "stuck", "potato"]:
		if t[k]:
			out += " " + k
	if t.air > 0.0:
		out += " hop"
	return out + [""," slips", " skates"][game.pred.ground if game.pred else 0]


## Which of W, A, S and D leads to the nearest wall that breaks.
func _to_a_wall(old: int) -> int:
	var at: Vector2 = game.pred.pos
	var best := INF
	var to := Vector2.ZERO
	for w: Maps.Solid in game._solids(game._now):
		if Sim.breakable(w, 0) and at.distance_to(w.middle()) < best:
			best = at.distance_to(w.middle())
			to = w.middle() - at
	if to == Vector2.ZERO or fmod(game._now, 1500.0) < 300.0:  # not forever stuck behind something else
		return old
	return (3 if to.x > 0.0 else 1) if absf(to.x) > absf(to.y) else (2 if to.y > 0.0 else 0)


func _watch_walls() -> void:
	if walls.round != game.snap.round:
		walls.mine = 0; walls.gone = 0; walls.round = game.snap.round; walls.since = {}
	var now: float = game._now
	for i in 16:
		if (game._mine & ~walls.mine) >> i & 1:
			walls.broke += 1
			walls.at = now
			walls.since[i] = now
		if (walls.mine & ~game._mine) >> i & 1:
			walls.wrong += 1
		if (game.snap.broken & ~walls.gone) >> i & 1 and walls.since.has(i):
			walls.ahead.append(roundi(now - walls.since[i]))
	walls.mine = game._mine
	walls.gone = game.snap.broken
	if now - walls.at < 600.0 and game.fix > 0.0:
		walls.fixes.append(game.fix)


func _keys() -> void:
	for k in [KEY_W, KEY_A, KEY_S, KEY_D]:
		_key(k, [KEY_W, KEY_A, KEY_S, KEY_D][beat] == k)


func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _sticks() -> void:
	var drive := Vector2.from_angle(beat * TAU / 4.0 + turn * 0.8) * (0.5 + 0.5 * sin(turn * 4.0))
	var aim := Vector2.from_angle(turn * 3.0)
	for a in [[JOY_AXIS_LEFT_X, drive.x], [JOY_AXIS_LEFT_Y, drive.y], [JOY_AXIS_RIGHT_X, aim.x], [JOY_AXIS_RIGHT_Y, aim.y]]:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = clampf(a[1] + randf_range(-0.03, 0.03), -1.0, 1.0)
		Input.parse_input_event(e)
