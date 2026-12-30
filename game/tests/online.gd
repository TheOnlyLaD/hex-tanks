extends Node
## One player of an automatic online match. Start several copies:
##   godot --headless --path . res://tests/online.tscn -- --router=none host
##   godot --headless --path . res://tests/online.tscn -- --router=none join 127.0.0.1
## --onto hops onto walls all the time, --doors drives where doors come up, and --ring for the host rings the bells of the map.
## A third word after `host 3` is a mode (teams, chaos), or rules and cards to force, such as opposite,moon,panic,glue.
## After `join 127.0.0.1` a third word is the player's name.
## --maps=3,7,12 on the host plays only those maps.
## --custom on the host changes every number and leaves out half the cards and maps.
## --preset on the host plays Bumper Derby, see scripts/presets.gd.
## --lobby on the host waits in the lobby and after the match until every guest is ready, plays a rematch in which the guests start with something else, and then removes the last guest.
## --storm on the host keeps the arena full of harmless bolts, as many as the game allows.
## --gallery lets the fizzled throw things for ten seconds a round and chase cheese as mice, and tells whether the host saw the same hits and bites.
## --dig drives at the nearest wall that a bulldozer can break, and tells how well the guest knew when it would.
## --beat casts exactly on the beat of the music, as a perfect player in a Tour Van would, and counts how often the host agrees.
## --duel aims at the nearest tank and casts all the time, and tells how far away a bullet looked when it hit.
## --class on the host offers everyone a class card, which they take. Every player tells when a new class is announced, and for how long.
## --each=truck+axel,van+bass,castle+dog on the host gives every player cards of their own, in the order they joined.
## --busy also casts and wards, sometimes holding the button, as people do.
## --hunt on the host, with the mode boss, has the boss use parcels and crates all the time. Guests tell what they saw of them.
## --stick drives with a controller's sticks, never quite still, instead of keys.
## --chat says something every second: phrases, faces for cards and marks for teammates. Give it to everyone, with the mode teams.
## --starters asks for a random starter in the lobby, changes its mind every half second, and tells whether this copy has in round 1 what it asked for
## last, or before that if the host pressed Start in that moment. Give it to everyone, and no cards to force.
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
var tube := -9999  # or went through a tunnel
var fell := -9999  # when this tank last fell into a gap
var health := []  # [when, hit points] of the last moments
var ping := 0.0
var slow := 0.0
var phases := {}
var minds := 0.5   # --starters: seconds until it wants another one, or -1 once the match runs
var before := -1   # and what it wanted last
var picks := {}
var last := ""
var most_bolts := 0
var counted := -1
var whole := 0
var torn := 0
var chat := {"wait": 1.0, "said": 0, "heard": {}, "marks": {}, "faces": 0, "seen": 0}
var throws := {"n": 0, "seen": 0, "told": 0, "due": [], "mice": {}, "ate": [0, 0, 0], "backs": {}}
var hunts := {"marks": 0, "was": false, "wrapped": 0, "events": {}, "in": false, "fixes": []}
var walls := {"mine": 0, "gone": 0, "round": -1, "at": -9999, "broke": 0, "wrong": 0, "ahead": [], "fixes": [], "since": {}}

var ear := -1.0                # --beat: what the music plays, in seconds, see _keep_time() in game_audio.gd
var astray := 0.0
var tapped := 0
var beats := {"tried": 0, "good": 0, "bad": 0, "jumps": 0, "seen": 0}
var hits := {"hp": 0.0, "ids": {}, "far": [], "seen": 0, "round": -1}
var shot := 0.0
var shown := -1.0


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
			game.sim.length = -1  # or the target would follow the number of tanks again
			game.sim.target = 1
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
					game.sim.bites[out.c] = Sim.ENOUGH - 2  # a round of this test is too short for all of them
			if "--hunt" in OS.get_cmdline_user_args() and game.sim.ph == Sim.Ph.FIGHT and game.sim.clock < 25.0:
				game.sim._hunt_turn = int(game.sim.clock) / 5  # in turns with the giant snowball or the gnomes
				game.sim.boss_kind = Bosses.at(["frost", "gnome"][game.sim.round_no % 2])
				game.sim.rules = []
				game.sim._boss_rest = minf(game.sim._boss_rest, 0.5)
				for p in game.sim.tanks:
					if p.s.hp < 2000.0:  # nobody fizzles, but a hit still shows
						p.s.hp = 2000.0
						p.hp = 2000.0
				continue
			if game.sim.ph == Sim.Ph.FIGHT and game.sim.clock > (10.0 if "--duel" in OS.get_cmdline_user_args() else 4.0) and Modes.last_standing(game.sim.mode, game.sim.tanks.filter(func(p): return p.alive)) == -2:  # hurry the round along
				var alive: Array = game.sim.tanks.filter(func(p): return p.alive)
				if alive.size() > 1:  # it may take a frame before the round is called
					game.sim._hurt(alive[-1 if game.sim.round_no % 2 else 0], 999.0, alive[1] if alive.size() > 2 else null)
		_say("match over in phase %d after %d rounds, awards %d" % [game.sim.ph, game.sim.round_no, game.sim.awards.size()])
		await get_tree().create_timer(1.5).timeout
		if lobby:
			_say("match wins %s" % [game.sim.tonight])
			await _all_ready("for another")
			game.ui.start_pressed.emit()
			await get_tree().create_timer(1.0).timeout
			_say("rematch in phase %d, round %d, starting with %s" % [game.sim.ph, game.sim.round_no, game.sim.tanks.map(func(p): return Cards.LIST[p.cards[0]].id)])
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


func _choose_starter(dt: float) -> void:
	if game.snap.ph == Sim.Ph.LOBBY and minds >= 0.0:
		minds -= dt
		if minds < 0.0:
			minds = 0.5
			before = game.ui.starter
			game.ui.starter = randi_range(-1, Cards.STARTERS.size() - 1)
	elif game.snap.ph == Sim.Ph.FIGHT and minds >= 0.0:
		minds = -1.0
		var got: Array = game._player(game.me).get("cards", [])
		var asked: int = game.ui.starter
		var fits := func(k: int) -> bool: return got.size() == 1 and (k < 0 or got[0] == Cards.at(Cards.STARTERS[k]))
		var ok: bool = (fits.call(asked) or fits.call(before)) and game.tanks.has(game.me) and game.tanks[game.me].cards == got
		_say("%s: asked for %d, before that for %d, and has %s in round %d" % ["starter ok" if ok else "WRONG STARTER", asked, before, got.map(func(c): return Cards.LIST[c].id), game.snap.round])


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
		_say("ate %d cheeses as a mouse, the host counted %d, squashed %d times, saw the mice of %s and heard of these coming back: %s" % (throws.ate + [throws.mice.keys(), throws.backs.values()]))
	if hunts.marks:
		hunts.fixes.sort()
		_say("saw %d marks and was wrapped up %d times, news %s. Corrections in a parcel: %s" % [hunts.marks, hunts.wrapped, hunts.events.values(), "9 in 10 under %.1f, worst %.1f" % [hunts.fixes[hunts.fixes.size() * 9 / 10], hunts.fixes[-1]] if hunts.fixes else "none"])
	if walls.broke:
		walls.fixes.sort()
		_say("broke %d walls, %d of them not according to the host, seen %s ms ahead of it. Corrections around that time: 9 in 10 under %.1f, worst %.1f" % [walls.broke, walls.wrong, walls.ahead, walls.fixes[walls.fixes.size() * 9 / 10], walls.fixes[-1]] if walls.fixes else "broke %d walls" % walls.broke)
	if beats.tried:
		_say("cast on %d beats: %d good, %d squeaks. The music jumped %d times" % [beats.tried, beats.good, beats.bad, beats.jumps])
	if hits.far:
		hits.far.sort()
		_say("hit by %d bullets, that looked %d units away from my tank's edge (half of them), 9 in 10 under %d" % [hits.far.size(), hits.far[hits.far.size() / 2], hits.far[hits.far.size() * 9 / 10]])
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
	if "--starters" in OS.get_cmdline_user_args():
		_choose_starter(dt)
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
	if ("--onto" in OS.get_cmdline_user_args() or "--doors" in OS.get_cmdline_user_args()) and game.pred and game.snap.ph == Sim.Ph.FIGHT:
		beat = _onto_walls(beat)
	if game.sim and "--ring" in OS.get_cmdline_user_args() and game.sim.ph == Sim.Ph.FIGHT:
		for w: Maps.Solid in Maps.every_solid(game.sim.map):
			if w.bell and randf() < dt / 1.5:
				game.sim._chip(w, game.sim.tanks[0])
	if "--stick" in OS.get_cmdline_user_args():
		_sticks()
	else:
		_keys()
	if randf() < 0.01:
		game._hop()
	if "--beat" in OS.get_cmdline_user_args():
		_to_the_beat(dt)
	if "--duel" in OS.get_cmdline_user_args():
		_duel(dt)
	if "--busy" in OS.get_cmdline_user_args():
		if randf() < 0.05:
			game._press("_shots")
		if turn < 0.3 and Input.is_physical_key_pressed(KEY_SPACE) or randf() < 0.01:
			_key(KEY_SPACE, not Input.is_physical_key_pressed(KEY_SPACE))
	if game.snap.ph == Sim.Ph.DRAFT and game.me >= 0:
		var p: Dictionary = game._player(game.me)
		if p and p.offer and p.pick < 0:
			var out: bool = p.outs > 0 and randf() < 0.5
			game._choose(p.offer.size() - 1 if out else 1)
			if out:
				_say("THROWS OUT %s in round %d" % [Cards.LIST[p.offer[-1]].name, game.snap.round])
			picks[game.snap.round] = true
	if game.ui.fusion._busy != (shown >= 0.0):
		if shown < 0.0:
			_say("ANNOUNCING round %d" % game.snap.round)
			shown = game._now
		else:
			_say("announced for %.1f s, in %s" % [(game._now - shown) / 1000.0, Sim.Ph.keys()[game.snap.ph]])
			shown = -1.0
	if game.sim and "--class" in OS.get_cmdline_user_args() and game.sim.ph == Sim.Ph.DRAFT:
		for t: Sim.Tank in game.sim.tanks:
			if t.offer.size() > 1 and t.pick < 0 and Cards.LIST[t.offer[1]].kind != "rule" and Cards.class_of(t.cards) == "":
				t.offer[1] = Cards.at(["dozer", "show", "van", "hearse"][t.c])
	if game.mode == "guest" and not game._up and game.snap.ph in [Sim.Ph.LOBBY, Sim.Ph.WIN]:
		game.ui.ready_pressed.emit()
		if game.snap.ph == Sim.Ph.WIN:
			game.ui.starter = 2  # changed on the awards, for the rematch
	if "--chat" in OS.get_cmdline_user_args():
		_chat(dt)
	if game.ui.ready_button.visible and not "--class" in OS.get_cmdline_user_args():
		game.ui.draft.say_ready()
	if "--gallery" in OS.get_cmdline_user_args():
		_heckle()
	var marked: bool = game.snap.get("hunt", []) != []
	hunts.marks += int(marked and not hunts.was)
	hunts.was = marked
	for e in game.snap.get("events", []):
		if e[1] == Sim.Ev.HUNT and e[5] > 0:
			hunts.events[e[0]] = ["", "wrapped", "freed", "burst", "thrown back", "crashed", "snow turned", "gang gone"][e[5]]
		if e[1] == Sim.Ev.FALL and e[4] == game.me and game.snap.ph == Sim.Ph.FIGHT:
			fell = game.snap.t
		if e[1] == Sim.Ev.TUBE and e[4] == game.me:
			tube = game.snap.t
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
				if game.fix > 150.0:
					_say("JUMP %d to %s on %s, cards %s, rules %s, events %s" % [game.fix, Vector2i(game.pred.pos), Maps.LIST[game.snap.map].name, game._player(game.me).cards.map(func(c): return Cards.LIST[c].id), game.roster.rules.map(func(c): return Cards.LIST[c].id), game.snap.events.filter(func(e): return e[4] == game.me).map(func(e): return Sim.Ev.find_key(e[1]))])
				if game.fix > 30.0:
					var hit: bool = health.any(func(h): return h[1] > t.hp)  # only the host knows about a hit, so its knock always comes as a surprise
					big.append("%d on %s%s" % [game.fix, Maps.LIST[game.snap.map].name, ", tube" if tube > game.snap.t - 400 else ", fell" if fell > game.snap.t - 400 else ", in a parcel" if t.get("parcel", false) else ", hit" if hit else ", NOT HIT" + _state(t)])
				game.fix = 0.0


func _to_the_beat(dt: float) -> void:
	if not game.snap.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] or not game.roster:
		return
	var music := Beat.track(game.roster.mode, game.roster.boss, game.roster.get("boss_kind", -1), game.roster.target, game.roster.players, game.snap.get("twist", -1))
	var late := Beat.off(game.audio._clock - ear, 60.0 / Beat.BPM[music]) if ear >= 0.0 else 9.0
	astray = astray + dt if absf(late) > 0.06 else 0.0
	if ear < 0.0 or astray > 0.12:
		beats.jumps += int(ear >= 0.0)
		ear = game.audio._clock
		astray = 0.0
	ear += dt * (1.0 + clampf(late * 1.5, -0.025, 0.025))
	for e in game.snap.events:
		if e[0] > beats.seen and e[4] == game.me and e[1] in [Sim.Ev.BEAT, Sim.Ev.SQUEAK]:
			beats.seen = e[0]
			beats.good += int(e[1] == Sim.Ev.BEAT)
			beats.bad += int(e[1] == Sim.Ev.SQUEAK)
	if game.snap.ph != Sim.Ph.FIGHT or not game.snap.tanks.any(func(t): return t.c == game.me and t.alive):
		return
	var step := Sim.beat_of(music, Modes.stats(game._player(game.me).cards, game.roster.rules, game.roster.custom).rate)
	if floori(ear / step) != tapped:
		tapped = floori(ear / step)
		beats.tried += 1
		game._press("_shots")


func _duel(dt: float) -> void:
	if game.snap.ph != Sim.Ph.FIGHT or not game.tanks.has(game.me):
		hits.ids = {}
		return
	var at: Vector3 = game.tanks[game.me].position
	var best := INF
	for c in game.tanks:
		var to: Vector3 = game.tanks[c].position - at
		if c != game.me and to.length() < best:
			best = to.length()
			game._stick_aim = true
			game._aim = Vector2(to.x, to.z).angle()
	shot -= dt
	if shot < 0.0:
		shot = 0.15
		game._press("_shots")
	if game.mode != "guest":
		return
	# hits.ids: every enemy bullet in the newest update -> how far from my tank's edge it was last drawn
	var now := {}
	for i in range(0, game.snap.bolts.size(), 5):
		if game.snap.bolts[i + 3] < 4 and game.snap.bolts[i + 3] != game.me:
			now[game.snap.bolts[i]] = game.snap.bolts[i + 4]
	var hp := 0.0
	for t in game.snap.tanks:
		if t.c == game.me and t.alive:
			hp = t.hp
	if game.snap.round == hits.round and hp > 0.0 and hp < hits.hp - 4.0:
		var gone: Array = hits.ids.keys().filter(func(i): return not now.has(i)).map(func(i): return hits.ids[i])
		if gone:
			hits.far.append(gone.min())
	hits.hp = hp
	hits.round = game.snap.round
	var was: Dictionary = hits.ids
	hits.ids = {}
	for i in now:
		if game.spells._was.has(i):
			var far: Vector3 = game.spells._was[i][0] - at
			hits.ids[i] = maxf(0.0, Vector2(far.x, far.z).length() / Shapes.U - 20.0 - now[i])
		elif was.has(i):
			hits.ids[i] = was[i]


## Throws at where a tank will be, and checks what it looked like on this screen when it came down.
func _heckle() -> void:
	throws.told = game.gallery.bonks
	throws.ate = [game.mouse.bites, game.mouse.ever, game.mouse.squashed]
	for e in game.snap.get("events", []):
		if e[1] == Sim.Ev.BACK:
			throws.backs[e[0]] = e[4]
	for c in game.mice_view._mice:
		throws.mice[c] = true
	if game.mouse.body:
		var left: Array = game.mouse.left(game.snap.get("cheeses", []))
		var at: Vector2 = game.mouse.body.pos
		left.sort_custom(func(a, b): return a.distance_to(at) < b.distance_to(at))
		var way: Vector2 = left[0] - at if left else Vector2.ZERO
		_key(KEY_D, way.x > 8.0); _key(KEY_A, way.x < -8.0); _key(KEY_S, way.y > 8.0); _key(KEY_W, way.y < -8.0)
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


## Where to drive to land a hop on the nearest wall, and whether to hop now.
func _onto_walls(old: int) -> int:
	var at: Vector2 = game.pred.pos
	var solids: Array = game._solids(game._now)
	var doors: Array = Array(Maps.every_solid(game.snap.map)).filter(func(w): return w.gate)
	var by_doors: bool = "--doors" in OS.get_cmdline_user_args() and doors
	var near := INF
	var to := Vector2.ZERO
	for w: Maps.Solid in doors if by_doors else solids:
		if not w.is_round and at.distance_to(w.middle()) < near:
			near = at.distance_to(w.middle())
			to = w.middle() - at
	for i in 4 if not by_doors else 0:
		var way: Vector2 = [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT][i]
		var down: Vector2 = at + way * float(game.pred.s.hop_v * game.pred.s.hop_t)
		if Sim.can_hop(game.pred) and solids.any(func(w): return not w.is_round and w.rect.grow(-6.0).has_point(down)):
			if old == i and game.pred.move.dot(way) > 0.9:
				game._hop()
			return i
	if to == Vector2.ZERO or fmod(game._now, 1700.0) < 700.0:
		return old
	return (3 if to.x > 0.0 else 1) if absf(to.x) > absf(to.y) else (2 if to.y > 0.0 else 0)
