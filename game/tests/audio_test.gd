extends Node
## Every sound and music file is there and has a loudness, every event and menu sound plays something,
## and the music adds its layers when it should. Nobody listens here: that is for ears.

const GameAudio := preload("res://audio/game_audio.gd")
## Events that are quiet on purpose, or that make their sound another way.
const QUIET := ["WIN", "WHY", "REWIND"]
const NAMED := ["GNOME", "PUFF", "QUAKE", "HAT", "FIND", "RUBBLE", "RISE", "FADE", "PLANT", "WILT", "GUARD", "CATCH", "HURL", "HOME", "SPILL", "BEAT", "CALL", "THROW", "BONK", "BOWL", "THUMP", "SPLASH", "PICNIC", "HUNT", "BELL", "KEG", "GUN", "BOUNTY", "CRACK", "GOAL", "NIBBLE", "SQUISH"]

var audio: GameAudio
var bad := 0


func _ready() -> void:
	audio = GameAudio.new()
	add_child(audio)
	for s in audio._streams:
		_check(audio._streams[s] != null, "no file for the sound %s" % s)
	for f in Cards.FUSIONS:
		_check(GameAudio.FUSIONS.has(f.name), "the fusion %s has no sound" % f.name)
	for s in GameAudio.UI + GameAudio.SIMPLE.values():
		_check(GameAudio.SOUNDS.has(s) or s in ["quest_won", "quest_over"], "no loudness for %s" % s)
	_events()
	_music()
	_pieces()
	_friends()
	_tunes()
	_surroundings()
	_stories()
	_match_grows()
	for i in 6:  # the thousands of steps above went by without a single frame: let the sound catch up
		await get_tree().process_frame
	_weather()
	await _on_the_beat()
	await _on_the_beat("hat", 40.0)  # the short tunes, once their first time through is over
	await _on_go()
	await _whole_match()
	print("Audio: %s" % ("all good" if bad == 0 else "%d problems" % bad))
	get_tree().quit(mini(bad, 1))


func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("WRONG: ", what)


func _snapshot(ph: Sim.Ph) -> Dictionary:
	var tanks := []
	for c in 4:
		tanks.append({"c": c, "x": 200.0 + 250.0 * c, "y": 300.0, "hp": 100.0, "max": 100.0, "alive": true, "ice": false, "ward_cd": 0.0, "air": 0.0})
	return {"t": 0, "ph": ph, "tm": 2.0, "winner": 0, "lava": 0.0, "swap": 0.0, "map": 0, "mines": [], "meteors": [], "tanks": tanks}


func _roster(wins: Array, boss := -1) -> Dictionary:
	var players := []
	for c in 4:
		players.append({"c": c, "wins": wins[c], "half": int(wins[c] > 2), "cards": [], "offer": [], "pick": -1})
	return {"mode": 0, "target": 5, "boss": boss, "rules": [], "players": players}


func _heard() -> bool:
	return (audio._voices + audio._flat).any(func(v): return v.playing)


func _hush() -> void:
	for v in audio._voices + audio._flat:
		v.stop()
	audio._last.clear()
	audio._fuse_at = -9999


func _events() -> void:
	audio.follow(_snapshot(Sim.Ph.FIGHT), _roster([0, 0, 0, 0]), 0)
	for i in Sim.Ev.size():
		if Sim.Ev.keys()[i] in QUIET:
			continue
		_hush()
		audio.play_event([1, i, 300.0, 300.0, 1, 0, 0])
		_check(_heard(), "the event %s is silent" % Sim.Ev.keys()[i])
	for kind in GameAudio.SIMPLE.keys() + NAMED:
		for b in 3:
			_hush()
			audio._play_named(kind, Vector2(300, 300), 1, b)
			_check(_heard(), "%s %d is silent" % [kind, b])
	for what in SimGoal.Goal.values():
		_hush()
		audio.play_event([1, Sim.Ev.GOAL, 300.0, 300.0, 1, what, 2])
		_check(_heard(), "a goal says nothing for %s" % SimGoal.Goal.keys()[what])
	for m in Maps.LIST.size():  # and each kind of goal has its own voice
		if Maps.LIST[m].has("win"):
			audio._snap.map = m
			for what in SimGoal.Goal.values():
				_hush()
				audio.play_event([1, Sim.Ev.GOAL, 300.0, 300.0, 1, what, 2])
				_check(_heard(), "a goal of %s says nothing for %s" % [Maps.LIST[m].name, SimGoal.Goal.keys()[what]])
	for e in [[Sim.Ev.REWIND, 1], [Sim.Ev.PICK, 1]]:  # the clock is only heard where it arrives, and a rule can be thrown out
		_hush()
		audio.play_event([1, e[0], 300.0, 300.0, 1, e[1], 0])
		_check(_heard(), "%s %d is silent" % [Sim.Ev.keys()[e[0]], e[1]])
	for s in GameAudio.UI:
		_hush()
		audio.ui(s)
		_check(_heard() or audio._sting.playing, "the menu sound %s is silent" % s)
		audio._sting.stop()
	var snap := _snapshot(Sim.Ph.FIGHT)
	audio.follow(snap, _roster([0, 0, 0, 0], 2), 0)
	for hp in [70.0, 60.0, 50.0, 30.0]:
		snap.tanks[2].hp = hp
		_hush()
		audio.follow(snap, _roster([0, 0, 0, 0], 2), 0)
		_check(_heard() == (hp in [60.0, 30.0]), "headgear at %d health is wrong" % hp)
	audio.follow({}, {}, -1)  # the round begins before a guest hears who the boss is
	audio.follow(_snapshot(Sim.Ph.COUNT), _roster([0, 0, 0, 0]), 0)
	var late := _roster([0, 0, 0, 0], 2)
	late.boss_kind = 7
	audio.follow(_snapshot(Sim.Ph.COUNT), late, 0)
	audio._since_count = 0.3
	audio.follow(_snapshot(Sim.Ph.COUNT), late, 0)
	_check(audio._track == "boss_final" and audio._flat.any(func(v): return v.playing and v.stream == audio._streams.boss_in_recycler), "a boss that is announced late has no entrance")
	var warded := _roster([0, 0, 0, 0])
	warded.players[1].cards = [Cards.at("space"), Cards.at("snap"), Cards.at("blink")]
	audio.follow(_snapshot(Sim.Ph.FIGHT), warded, 0)
	_hush()
	audio.play_event([1, Sim.Ev.SHOCK, 300.0, 300.0, 1, Sim.AROUND, 0])
	audio.play_event([2, Sim.Ev.SWAP, 300.0, 300.0, 1, 0, 0])
	for s in ["ward_shove", "ward_chill", "blink"]:
		_check(audio._voices.any(func(v): return v.playing and v.stream == audio._streams[s]), "%s is silent" % s)
	_check(not audio._voices.any(func(v): return v.playing and v.stream == audio._streams.shock), "a ward sounds like a cannonball")
	warded.players[1].cards = [Cards.at("sugar"), Cards.at("stream")]
	audio.follow(_snapshot(Sim.Ph.FIGHT), warded, 0)
	_hush()
	audio._streak[1] = 50.0
	audio._play_cast(1, Vector2(300, 300))
	_check(audio._voices.any(func(v): return v.playing and v.volume_db < -20.0), "a long stream of casts does not get softer")
	var pitches := {}
	for want in [["", ""], ["express", "cast_quick"], ["snail", "cast_slow"], ["huge", "cast_round"], ["speck", "cast_tiny"], ["late", "cast_late"]]:
		var armed := _roster([0, 0, 0, 0])
		if want[0]:
			armed.players[1].cards = [Cards.at(want[0])]
		audio.follow(_snapshot(Sim.Ph.FIGHT), armed, 0)
		_check(audio._cast_extra(1) == want[1], "bolts of the card '%s' get the extra sound '%s'" % [want[0], audio._cast_extra(1)])
		var sum := 0.0
		for i in 200:
			sum += audio._cast_sound(1)[1]
		pitches[want[0]] = sum / 200.0
	_check(pitches.huge < pitches[""] - 0.1 and pitches.snail < pitches[""] - 0.1 and pitches.speck > pitches[""] + 0.1 and pitches.express > pitches[""] + 0.05, "casting pitch does not follow the bolt: %s" % pitches)
	audio._finds = GameAudio.FINDS.keys()
	for i in audio._finds.size():
		_hush()
		audio._play_named("FIND", Vector2.ZERO, 0, i)
		_check(audio._voices.any(func(v): return v.playing and v.stream == audio._streams[GameAudio.FINDS[audio._finds[i]]]), "the treasure %s has the wrong sound" % audio._finds[i])
	for kind in GameAudio.BOSSES.size():
		var roster := _roster([0, 0, 0, 0], 2)
		roster.boss_kind = kind
		audio.follow(_snapshot(Sim.Ph.FIGHT), roster, 0)
		_check(audio._fight_track() == GameAudio.BOSSES[kind][1], "boss %d has the wrong music" % kind)
		for s in ["boss_in_", "boss_out_"]:
			_check(GameAudio.SOUNDS.has(s + GameAudio.BOSSES[kind][0]), "no sound %s for boss %d" % [s, kind])
		for b in 4:
			if kind < 7:  # the last one only borrows attacks
				_hush()
				audio._play_named("BOSS", Vector2(300, 300), 2, b, kind)
				_check(_heard(), "boss %d is silent at %d" % [kind, b])
	audio._play_named("BOSS", Vector2(300, 300), 2, 0, 7)
	audio._boss_falls(Vector2(300, 300))
	_hush()
	audio.hurt(1, 16.0, false, Vector3.ZERO)
	_check(not _heard(), "a small hit gets the heavy sound")
	audio.hurt(1, 40.0, false, Vector3.ZERO)
	_check(_heard(), "a big hit has no heavy sound")


## Five seconds of a fight, then which layers can be heard.
func _layers(snap: Dictionary, roster: Dictionary) -> Array:
	audio.follow({}, {}, 0)
	audio._tune = ""
	audio._turn = -1
	snap.ph = Sim.Ph.COUNT
	audio.follow(snap, roster, 0)
	var fight := snap.duplicate(true)
	fight.ph = Sim.Ph.FIGHT
	audio.follow(fight, roster, 0)
	audio._opening = GameAudio.Opening.ALL
	audio._amount.clear()
	for i in 100:
		audio._mix_layers(0.05)
	var on := [audio._track]
	for key in audio._amount:
		if key.begins_with(audio._track + " ") and audio._amount[key] > 0.3:
			on.append(int(key.get_slice(" ", 1)))
	on.erase(0)  # the first one always plays
	return on


func _weather() -> void:
	var snap := _snapshot(Sim.Ph.FIGHT)
	var players := _roster([0, 0, 0, 0])
	players.rules = [Cards.at("wind")]
	audio.follow({}, {}, 0)
	snap.t = 1000
	audio.follow(snap, players, 0)
	audio._process(0.016)
	_hush()
	snap.t = 1500
	audio.follow(snap, players, 0)
	audio._process(0.016)
	_check(_heard(), "nobody hears a gust")
	snap.mines = [210, 300, 1 + Sim.Thing.SOUP * 8]
	audio.follow(snap, players, 0)
	_hush()
	snap.mines = []
	audio.follow(snap, players, 0)
	_check(_heard(), "nobody hears the soup go")


func _music() -> void:
	var snap := _snapshot(Sim.Ph.COUNT)
	_expect(_layers(snap, _roster([0, 0, 0, 0])), ["battle", 1], "the first round")
	_expect(_layers(snap, _roster([3, 3, 0, 0])), ["battle", 1, 2, 3], "nearly match point")
	_expect(_layers(snap, _roster([4, 1, 0, 0])), ["showdown"], "match point")
	_expect(_layers(snap, _roster([4, 4, 0, 0])), ["showdown", 1, 2], "match point for two of four")
	_expect(_layers(snap, _roster([4, 4, 4, 4])), ["showdown", 1, 2], "the round that decides it")
	var near: Array = [{"c": 0, "wins": 4, "half": 1}, {"c": 1, "wins": 0, "half": 0}]  # one more round win makes only two thirds of a point, except in the main event
	_check(Beat.track(0, -1, -1, 5, near) == "battle" and Beat.track(0, -1, -1, 5, near, Twists.at("main")) == "showdown", "the tune changes at the wrong round")
	_expect(_layers(snap, _roster([0, 0, 0, 0], 2)), ["boss"], "a fresh boss")
	snap.tanks[2].hp = 20.0
	_expect(_layers(snap, _roster([0, 0, 0, 0], 2)), ["boss", 1], "a hurt boss")
	audio.follow({}, {}, -1)
	for where in ["quest", ""]:
		audio.place(where)
		audio._wait = 0.0
		for i in 40:
			audio._process(0.05)
		_check((audio._level.quest > 0.9) == (where == "quest"), "the adventure tune does not follow place(\"%s\")" % where)


func _expect(got: Array, want: Array, when: String) -> void:
	_check(got == want, "music for %s is %s, not %s" % [when, got, want])


## Every map, so that a piece of a new kind can't trip up the script.
func _pieces() -> void:
	for m in Maps.LIST.size():
		var snap := _snapshot(Sim.Ph.FIGHT)
		snap.map = m
		_hush()
		audio._map = -1
		for i in 200:  # ten seconds, in which every train, door and trapdoor does something
			snap.t = i * 50
			audio.follow(snap, _roster([0, 0, 0, 0]), 0)
			audio._process(0.05)
		_check(audio._timed.is_empty() or _heard(), "the moving pieces of map %s are silent" % Maps.LIST[m].name)


## No tune twice in a row, and trains, ghosts and the rest get their own when they can.
func _tunes() -> void:
	audio._tune = ""
	audio._snap = _snapshot(Sim.Ph.COUNT)
	audio._roster = _roster([0, 0, 0, 0])
	audio._roster.quest = {}
	_check(audio._fight_tune() == "trail", "the adventure has no tune of its own")
	for mode in Modes.LIST.size():  # a mode's own tune comes first, and then every other round
		var own: String = GameAudio.MODE_TUNE.get(Modes.LIST[mode].id, "")
		audio._tune = ""
		audio._turn = -1
		var heard := []
		for i in 6:
			audio._roster = _roster([0, 0, 0, 0])
			audio._roster.mode = mode
			audio._snap = _snapshot(Sim.Ph.COUNT)
			heard.append(audio._fight_tune())
		if own:
			_check(heard[0] == own and heard.count(own) == 3 and heard[1] != own and heard[1] != heard[3], "%s plays %s" % [Modes.LIST[mode].name, heard])
		elif Modes.LIST[mode].id == "solo":
			_check(heard.slice(0, 3) == GameAudio.TURNS and heard.all(func(t): return t in GameAudio.TURNS), "a free for all plays %s" % [heard])
	audio._tune = ""
	var last := ""
	for m in Maps.LIST.size():
		var snap := _snapshot(Sim.Ph.COUNT)
		snap.map = m
		audio.follow({}, {}, -1)
		audio.follow(snap, _roster([0, 0, 0, 0]), 0)
		var own: String = GameAudio.TUNE_OF.get(Maps.place(m), "")
		_check(audio._track in GameAudio.TUNES and audio._track != last and (not own or audio._track == own or last == own), "map %d gets %s after %s" % [m, audio._track, last])
		last = audio._track
	audio.follow({}, {}, -1)


## A round in which `falls` says who goes when: [[seconds, slot, health left], ...]. Then who won. Returns the tune at its end.
func _story(falls: Array, winner: int, me := 0) -> String:
	audio.follow({}, {}, -1)
	var snap := _snapshot(Sim.Ph.COUNT)
	var players := _roster([0, 0, 0, 0])
	audio.follow(snap, players, me)
	snap = snap.duplicate(true)
	snap.ph = Sim.Ph.FIGHT
	audio._landing = -1.0
	for i in 80:
		for f in falls:
			if i == roundi(f[0] / 0.1):
				snap = snap.duplicate(true)
				snap.tanks[f[1]].hp = f[2]
				snap.tanks[f[1]].alive = f[2] > 0.0
		audio.follow(snap, players, me)
		audio._process(0.1)
	return audio._last_word(winner)


func _match_grows() -> void:
	for step in [[[0, 0, 0, 0], ""], [[4, 1, 0, 0], "sting_point"], [[4, 4, 4, 4], "sting_decider"]]:
		audio.follow({}, {}, -1)
		var snap := _snapshot(Sim.Ph.COUNT)
		for tm in [3.0, 2.9, 2.8]:
			snap = snap.duplicate(true)
			snap.tm = tm
			audio.follow(snap, _roster(step[0]), 0)
			audio._process(0.1)
		_check(audio._rise.playing == (step[1] != "") and (step[1] == "" or audio._rise.stream == audio._song(step[1])), "%s: the last seconds before go are wrong" % [step[0]])
	var fight := _snapshot(Sim.Ph.FIGHT)
	audio.follow(fight, _roster([0, 0, 0, 0]), 0)
	audio._bustle = 0.0
	audio._bustle_at = Time.get_ticks_msec()
	_check(audio._step_back("tick_1", Vector2(1100, 600), false) == 0.0, "a calm fight has lost its small sounds")
	audio._bustle = 14.0
	_check(audio._step_back("tick_1", Vector2(1100, 600), false) >= 9.0, "small sounds don't step back")
	_check(audio._step_back("tick_1", Vector2(1100, 600), true) == 0.0 and audio._step_back("sheet_crack", Vector2(1100, 600), false) == 0.0, "my own sounds or a danger step back")
	_check(audio._step_back("tick_1", Vector2(210, 310), false) <= 3.0, "what is right beside me steps back too far")
	audio.follow({}, {}, -1)


func _stories() -> void:
	_expect([_story([[1, 3, 0.0], [2, 2, 0.0], [3, 0, 15.0], [5, 1, 0.0]], 0)], ["sting_win_close"], "a win by a whisker")
	_check(audio._scared, "nobody hears that my tank is nearly done for")
	_expect([_story([[1, 3, 0.0], [2, 2, 0.0], [5, 1, 0.0]], 0)], ["sting_win_clean"], "a win without a scratch")
	_expect([_story([[1, 3, 0.0], [2, 2, 0.0], [3, 1, 20.0], [5, 0, 0.0]], 1)], ["sting_lose_close"], "a near miss")
	_expect([_story([[1, 0, 0.0], [2, 2, 0.0], [3, 1, 50.0], [5, 3, 0.0]], 1)], ["sting_lose_flat"], "being the first one out")
	_expect([_story([[1, 3, 0.0], [2, 2, 0.0]], 0)], ["sting_win_clean"], "two left")
	_check(audio._duel and audio._amount["%s 4" % audio._track] > 0.9 and audio._amount["%s 3" % audio._track] < 0.1, "the last two have no drums of their own")
	_story([[1, 3, 0.0], [2, 2, 0.0], [3, 0, 30.0], [3, 1, 30.0]], 0)
	_check(audio._gasping and audio._amount["%s 3" % audio._track] > 0.9, "the end is not the peak")
	_check(audio._amount["%s 0" % audio._track] > 0.9 and audio._amount["%s 1" % audio._track] > 0.5, "a part of the music got lost")
	audio.follow({}, {}, -1)
	audio._opening = GameAudio.Opening.ALL


## Every map has surroundings, a belt is louder close by and on its own side, and a stretched rope creaks.
func _surroundings() -> void:
	for m in Maps.LIST.size():
		_check(GameAudio.AROUND.has(audio._scene(m)), "nothing to hear around map %d" % m)
	var snap := _snapshot(Sim.Ph.FIGHT)
	snap.map = 32  # a belt in the middle of the upper edge, another at the lower one
	snap.tanks[0].y = 75.0
	var loud := []
	var side := []
	for x in [60.0, 1220.0, 640.0]:
		snap.tanks[0].x = x
		for i in 60:
			audio.follow(snap, _roster([0, 0, 0, 0]), 0)
			audio._process(0.05)
		loud.append(audio._loops.belt_loop.volume_db)
		side.append(audio._loops.belt_loop.global_position.x)
	_check(audio._loops.belt_loop.playing and loud[2] > loud[0] + 3.0 and side[0] < side[1], "belts are not heard from where they are: %s %s" % [loud, side])
	_check(audio._around.playing and audio._around.volume_db > -12.0, "no surroundings")
	audio._bell_doors = {0: Vector2(200, 300), 1: Vector2(900, 300)}  # as if a bell moved them
	for way in [[0, ""], [3, "door_down"], [0, "door_up"], [0, ""]]:
		_hush()
		snap.broken = way[0]
		audio.follow(snap, _roster([0, 0, 0, 0]), 0)
		audio._process(0.05)
		for s in ["door_up", "door_down"]:
			_check(audio._voices.any(func(v): return v.playing and v.stream == audio._streams[s]) == (s == way[1]), "a bell's doors play %s wrongly" % s)
	audio._rings = {2: [0, 1]}
	_hush()
	audio.play_event([1, Sim.Ev.BELL, 500.0, 300.0, 2, 0, 0])
	_check(audio._voices.any(func(v): return v.playing and v.stream == audio._streams["door_rattle"]), "a bell's doors don't shake first")
	snap.broken = 0
	snap.tanks[0].y = 300.0
	var tied := _roster([0, 0, 0, 0])
	tied.rules = [Cards.at("rope")]
	for step in [[200.0, false], [Sim.ROPE + 60.0, true]]:
		for i in 4:
			snap.tanks[i].x = 100.0 + i * step[0] / 3.0
		_hush()
		audio.follow(snap, tied, 0)
		audio._process(0.05)
		_check(audio._voices.any(func(v): return v.playing and v.stream == audio._streams.rope) == step[1], "a rope of %d creaks or doesn't" % step[0])
	audio.follow({}, {}, -1)


## The music reaches a new part exactly when the round starts, also when the countdown comes from a host in fifths of a second.
func _on_go() -> void:
	for step in [0.0, 0.2]:
		audio.follow({}, {}, -1)
		await get_tree().create_timer(0.8).timeout
		var snap := _snapshot(Sim.Ph.COUNT)
		var ends := Time.get_ticks_msec() + 1600
		while Time.get_ticks_msec() < ends:
			var left := (ends - Time.get_ticks_msec()) / 1000.0
			snap.tm = snappedf(left, step) if step else left
			snap.t = roundi((9.0 - left) * 1000.0)
			audio.follow(snap, _roster([0, 0, 0, 0]), 0)
			await get_tree().process_frame
		var song: AudioStreamPlayer = audio._tracks[audio._track]
		var heard := song.get_playback_position() + AudioServer.get_time_since_last_mix() - (Time.get_ticks_msec() - ends) / 1000.0
		var off := Beat.off(heard, 32 * 60.0 / Beat.BPM[audio._track])
		print("On go, the music is %d ms from a new part" % roundi(off * 1000.0))
		_check(absf(off) < 0.15 and audio._level[audio._track] > 0.9, "the music does not start a new part on go")
	audio.follow({}, {}, -1)


## Bots play for a few seconds, with everything going the way it does online.
func _whole_match() -> void:
	audio.follow({}, {}, -1)
	var sim := Sim.new(1)
	for i in 4:
		sim.add("bot%d" % i, "B%d" % i, true)
	sim.start_match()
	for r in ["lava", "meteor", "swap", "hole"]:
		sim.rules.append(Cards.at(r))
	var seen := 0
	for i in 300:
		for j in 6:
			sim.step(1.0 / 30.0)
		var s := Codec.unpack_snapshot(Codec.pack_snapshot(sim.snapshot()))
		audio.follow(s, Codec.unpack_roster(Codec.pack_roster(sim.roster(), 0)), 0)
		for e in s.events:
			if e[0] > seen:
				seen = e[0]
				audio.play_event(e)
		await get_tree().process_frame


## With a Tour Van in the match, the music finds the beat of the game clock and stays on it.
func _on_the_beat(mode := "solo", from := 0.0) -> void:
	var snap := _snapshot(Sim.Ph.COUNT)
	var players := _roster([0, 0, 0, 0])
	players.mode = Modes.LIST.find_custom(func(m): return m.id == mode)
	audio.follow({}, {}, -1)
	audio._tune = ""
	audio._tracks[GameAudio.MODE_TUNE.get(mode, "battle")].seek(from)
	var began := Time.get_ticks_msec()
	var off := []
	while Time.get_ticks_msec() - began < 4000:
		var t := 100.2 + (Time.get_ticks_msec() - began) / 1000.0
		snap.t = roundi(t * 1000.0)
		audio.follow(snap, players, 0, t)
		audio._stats = {0: {"van": 1}, 1: {}, 2: {}, 3: {}}
		await get_tree().process_frame
		var song: AudioStreamPlayer = audio._tracks[audio._track]
		if Time.get_ticks_msec() - began > 1500:
			var now := 100.2 + (Time.get_ticks_msec() - began) / 1000.0
			var heard := song.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
			off.append(absf(Beat.off(now - heard, 60.0 / Beat.BPM[audio._track])))
	audio._stats.clear()
	off.sort()
	var worst: float = off[off.size() * 9 / 10]  # the position is wrong for a frame now and then
	_check(worst < 0.13, "the music is %d ms off the beat" % roundi(worst * 1000.0))
	print("%s kept within %d ms of the beat nine times out of ten" % [audio._track, roundi(worst * 1000.0)])


## A friend who drops out, one who comes back and one who joins halfway are all heard, and so is everything they say.
func _friends() -> void:
	var snap := _snapshot(Sim.Ph.FIGHT)
	var players := _roster([0, 0, 0, 0])
	players.players[3].bot = true
	audio.follow(snap, players, 0)
	for step in [[1, "away", true, "friend_out"], [1, "away", false, "friend_back"], [3, "bot", false, "join"]]:
		_hush()
		players = players.duplicate(true)
		players.players[step[0]][step[1]] = step[2]
		audio.follow(snap, players, 0)
		_check(audio._flat.any(func(v): return v.playing and v.stream == audio._streams[step[3]]), "nobody hears %s" % step[3])
	snap = _snapshot(Sim.Ph.LOBBY)
	audio.follow(snap, players, 0)
	for step in [[1, "friend_ready"], [2, "friend_ready"], [3, "all_ready"]]:
		_hush()
		snap = snap.duplicate(true)
		snap.tanks[step[0]].ready = true
		audio.follow(snap, players, 0)
		_check(audio._flat.any(func(v): return v.playing and v.stream == audio._streams[step[1]]), "nobody hears %s" % step[1])
	for b in [0, 3, 144, 147] + range(160, 190):
		_hush()
		audio.play_event([1, Sim.Ev.TAUNT, 0.0, 0.0, 1, b, 0])
		_check(_heard(), "nothing is said for %d" % b)
	audio.follow({}, {}, -1)
