extends Node
## All of the game's sound and music. Add one of these to the main scene, then:
##   follow(snapshot, roster, me)  every frame. Empty dictionaries mean "in the menus".
##   play_event(event)             for each game event, at the moment it is shown.
##   ui("click")                   for menu and card sounds. See UI below for the names.
##   set_replay(true / false)      around the final-kill replay.
##   set_volume("Music" or "Sfx", 0..1) and set_muted(true / false).
## The sounds and music are made by the scripts in audio/source/.

## How loud each sound is, in decibels. This is the place to rebalance the mix.
const SOUNDS := {
	"cast_1": -11.0, "cast_2": -11.0, "cast_3": -11.0, "cast_fire": -11.0, "cast_ice": -11.0, "cast_ghost": -13.0, "cast_rapid": -12.0, "cast_heavy": -9.0,
	"hit_1": -8.0, "hit_2": -8.0, "hit_3": -8.0, "hit_me": -5.0, "ram": -5.0, "tick_1": -20.0, "tick_2": -20.0, "tick_3": -20.0, "fizz": -17.0,
	"boom_1": -5.0, "boom_2": -5.0, "boom_3": -5.0, "boom_big": -2.0, "boom_ice": -5.0, "freeze": -8.0,
	"ward": -10.0, "ward_ready": -17.0, "reflect": -4.0, "heal": -9.0, "spare": -5.0, "council": -3.0, "die": -3.0,
	"wall": -6.0, "hop": -12.0, "land": -9.0, "swap": -9.0, "swap_warn": -13.0, "meteor_fall": -15.0, "mine_drop": -14.0, "lava_warn": -9.0,
	"count": -8.0, "go": -4.0, "final_kill": 0.0, "slow_beat": -4.0, "replay": -9.0,
	"deal": -10.0, "flip": -10.0, "hover": -20.0, "pick": -7.0, "pick_part": -6.0, "pick_rule": -5.0, "fuse": -3.0,
	"taunt_0": -5.0, "taunt_1": -5.0, "taunt_2": -5.0, "taunt_3": -5.0,
	"click": -11.0, "back": -12.0, "error": -16.0, "join": -9.0, "leave": -11.0, "clock": -12.0, "score": -10.0, "award": -6.0,
	"stick": -13.0, "leap": -11.0, "eat": -11.0, "owl": -13.0, "snack": -8.0, "potato": -7.0, "pop": -9.0, "shock": -4.0, "fuse_tick": -14.0, "fall": -9.0, "bump": -19.0, "tube": -14.0,
	"engine_loop": -26.0, "lava_loop": -14.0, "hole_loop": -14.0,
}
## Each fusion's own sound and its loudness, by the fusion's name in Cards.FUSIONS. One without an entry only gets the big chord.
const FUSIONS := {
	"Ring of Ruin": ["fusion_00", -6.0], "Wasp Nest": ["fusion_01", -6.0], "Snow Globe": ["fusion_02", -6.0],
	"Hex Hose": ["fusion_03", -7.0], "Haunted Moon": ["fusion_04", -7.0], "Count Truckula": ["fusion_05", -6.0],
	"Pinball Wizard": ["fusion_06", -7.0], "Potion Stomp": ["fusion_07", -6.0], "Disco Tank": ["fusion_08", -5.0],
	"Angry Cactus": ["fusion_09", -7.0], "Wizard Council": ["fusion_10", -6.0], "Angry Hornet": ["fusion_11", -9.0],
	"Unholy Water": ["fusion_12", -6.0], "Pressure Cooker": ["fusion_13", -8.0], "Scorpion Tank": ["fusion_14", -6.0],
	"Broken Record": ["fusion_15", -6.0], "Bad Wallpaper": ["fusion_16", -6.0], "Freezer Burn": ["fusion_17", -6.0],
	"The Big One": ["fusion_18", -3.0], "Bad Trade": ["fusion_19", -6.0], "Snake Charmer": ["fusion_20", -7.0],
	"Bolt Buffet": ["fusion_21", -6.0], "Return Policy": ["fusion_22", -6.0], "Owl Parliament": ["fusion_23", -6.0],
	"Burning Rubber": ["fusion_24", -7.0], "Grand Finale": ["fusion_25", -5.0], "Nervous Wreck": ["fusion_26", -7.0],
	"Poltergeist": ["fusion_27", -7.0], "Trojan Tank": ["fusion_28", -5.0],
}
const UI := ["hover", "click", "back", "error", "deal", "flip", "pick", "fuse", "award", "score", "join", "leave", "clock", "cast_1", "land"]
const MUSIC_DB := {"lobby": -7.0, "battle": -6.0, "showdown": -6.0, "draft": -6.0}
const STING_DB := -4.0
## Events that simply play one sound where they happen.
const SIMPLE := {"STICK": "stick", "LEAP": "leap", "EAT": "eat", "OWL": "owl", "SNACK": "snack", "POTATO": "potato", "POP": "pop", "SHOCK": "shock",
	"FALL": "fall", "BUMP": "bump", "TUBE": "tube"}
const VOICES := 28
const SAME_SOUND_GAP := 45    ## Milliseconds before the same sound may play again.
const FUSE_HIT := 0.72        ## Seconds into fuse.wav where the big chord lands.
const TAUNT_PITCH := [1.0, 0.8, 1.25, 0.92]  ## Every wizard has their own voice.
const SLOW := 0.5             ## Speed of sound and music during the final kill.

var _streams := {}
var _voices: Array[AudioStreamPlayer2D] = []
var _flat: Array[AudioStreamPlayer] = []      # not placed in the arena: menus, countdown, stings
var _engines: Array[AudioStreamPlayer2D] = []
var _loops := {}
var _tracks := {}
var _layers: AudioStreamSynchronized
var _low_pass: AudioEffectLowPassFilter
var _sting: AudioStreamPlayer
var _last := {}               # sound -> when it last played, in milliseconds

var _snap := {}
var _roster := {}
var _me := -1
var _ph := -2                # none yet, so the first follow() always counts as a change
var _tm := 0.0
var _was := {}                # the last frame, to notice what changed
var _track := ""              # which music should be playing
var _level := {}              # track -> 0..1
var _mid := 0.0
var _heat := 0.0
var _fight_t := 0.0
var _wait := 0.0              # hold the next track back while a sting plays
var _duck := 0.0              # seconds left of quieter music
var _speed := 1.0
var _cutoff := 20000.0
var _slow := false
var _replay := false
var _fuse_at := -9999
var _flavour_at := 0
var _stats := {}
var _tank_seen := {}
var _engine_pitch := {}
var _potato := -1            # who holds the hot potion
var _next_tick := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	for s in SOUNDS:
		_streams[s] = load("res://audio/sfx/%s.wav" % s)
	for f in FUSIONS.values():
		_streams[f[0]] = load("res://audio/sfx/%s.wav" % f[0])
	for s in ["engine_loop", "lava_loop", "hole_loop"]:
		var w: AudioStreamWAV = _streams[s]
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = roundi(w.get_length() * w.mix_rate)
	for i in VOICES:
		_voices.append(_placed("Sfx"))
	for i in 10:
		_flat.append(_plain("Sfx"))
	for i in Sim.MAX_PLAYERS:
		var e := _placed("Sfx")
		e.stream = _streams.engine_loop
		_engines.append(e)
	for s in ["lava_loop", "hole_loop"]:
		_loops[s] = _plain("Sfx")
		_loops[s].stream = _streams[s]
	_sting = _plain("Music")
	_sting.volume_db = STING_DB
	for s in ["lobby", "showdown", "draft"]:
		_tracks[s] = _plain("Music")
		_tracks[s].stream = _song(s)
	_layers = AudioStreamSynchronized.new()  # keeps the three layers of the fight music exactly in step
	_layers.stream_count = 3
	for i in 3:
		_layers.set_sync_stream(i, _song(["battle_base", "battle_mid", "battle_heat"][i]))
	_tracks.battle = _plain("Music")
	_tracks.battle.stream = _layers
	for s in _tracks:
		_level[s] = 0.0


func _make_buses() -> void:
	for b in ["Sfx", "Music"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var music := AudioServer.get_bus_index("Music")
	while AudioServer.get_bus_effect_count(music) > 0:
		AudioServer.remove_bus_effect(music, 0)
	_low_pass = AudioEffectLowPassFilter.new()
	_low_pass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(music, _low_pass)
	var dip := AudioEffectCompressor.new()  # the music steps back a little whenever the fight gets loud
	dip.sidechain = "Sfx"
	dip.threshold = -20.0
	dip.ratio = 2.5
	dip.attack_us = 3000.0
	dip.release_ms = 220.0
	AudioServer.add_bus_effect(music, dip)
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var limit := AudioEffectHardLimiter.new()  # ten explosions at once must not crackle
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limit)


func _plain(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _placed(bus: String) -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()  # only for left and right: distance changes nothing
	p.bus = bus
	p.max_distance = 1000000.0
	p.attenuation = 0.0001
	p.panning_strength = 1.2
	add_child(p)
	return p


func _song(song: String) -> AudioStreamOggVorbis:
	var s: AudioStreamOggVorbis = load("res://audio/music/%s.ogg" % song)
	s.loop = not song.begins_with("sting")
	return s


# --- what the game calls ---

## Call every frame with the snapshot being drawn. `me` is this player's colour slot, or -1.
func follow(snap: Dictionary, roster: Dictionary, me: int) -> void:
	_snap = snap
	_me = me
	if roster != _roster:
		_roster = roster.duplicate(true)
		_stats.clear()
	var ph: int = snap.get("ph", -1)
	var tm: float = snap.get("tm", 0.0)
	if ph != _ph:
		_phase_changed(ph)
	_ph = ph
	_slow = ph == Sim.Ph.OVER and tm > Sim.OVER_TIME - 1.0 and not _replay
	if ph == Sim.Ph.COUNT and _tm > 0.8 and tm <= 0.8:
		_play_flat("count")
	var choosing: bool = _roster.get("players", []).any(func(p): return p.offer and p.pick < 0)  # no hurry once all have picked
	if ph == Sim.Ph.DRAFT and choosing and tm < 5.5 and ceili(tm) < ceili(_tm):
		_play_flat("clock", 0.0, 1.0 + 0.06 * (5 - ceili(tm)))
	_tm = tm
	_watch(snap)


## `e` is one entry of snapshot.events: [id, type, x, y, a, b, c].
func play_event(e: Array) -> void:
	var at := Vector2(e[2], e[3])
	var a: int = e[4]
	var b: int = e[5]
	var kind: String = Sim.Ev.keys()[e[1]] if e[1] < Sim.Ev.size() else ""
	if SIMPLE.has(kind):
		var bolt := b == 1 and kind in ["BUMP", "TUBE"]  # smaller things sound higher and quieter
		_play(SIMPLE[kind], at, (2.0 if a == _me else 0.0) - (4.0 if bolt else 0.0), randf_range(0.94, 1.06) * (1.35 if bolt else 1.0))
	if kind == "POTATO":
		_potato = a
	match int(e[1]):
		Sim.Ev.CAST:
			var c := _cast_sound(a)
			_play(c[0], at, 1.5 if a == _me else 0.0, c[1])
		Sim.Ev.HIT:
			var victim := _tank_near(at, 60.0, a)
			if _stat(a, "ram") > 0.0 and _tank(a) and Vector2(_tank(a).x, _tank(a).y).distance_to(at) < 90.0:
				_play("ram", at)
			elif victim == _me and _me >= 0:
				_play("hit_me", at)
			else:
				_play(_one_of("hit", 3), at)
		Sim.Ev.TICK:
			_play(_one_of("tick", 3), at)
		Sim.Ev.FIZZ:
			_play("fizz", at)
		Sim.Ev.BOOM:
			if b > 0:
				_play("boom_ice", at)
			elif a >= 120:
				_play("boom_big", at)
			else:
				_play(_one_of("boom", 3), at, 0.0, clampf(1.0 + (70.0 - a) * 0.004, 0.85, 1.1))
		Sim.Ev.WARD:
			_play("ward", at, 1.0 if a == _me else -2.0)
		Sim.Ev.REFLECT:
			_play("reflect", at)
		Sim.Ev.HEAL:
			_play("heal", at)
		Sim.Ev.DIE:
			_play("die", at, 0.0, TAUNT_PITCH[a & 3])
		Sim.Ev.SPARE:
			_play("council" if b > 0 else "spare", at)
		Sim.Ev.WALL:
			_play("wall", at)
		Sim.Ev.HOP:
			_play("hop", at, 0.0, 1.15 if _stat(a, "r") < 17.0 else 1.0)
		Sim.Ev.LAND:
			_play("land", at, 3.0 if _stat(a, "stomp") > 20.0 else 0.0)
		Sim.Ev.SWAP:
			_play("swap", Vector2(640, 360))
		Sim.Ev.TAUNT:
			_play("taunt_%d" % (b & 3), at, 0.0, TAUNT_PITCH[a & 3] * randf_range(0.96, 1.04))
	if _replay:
		return
	match int(e[1]):
		Sim.Ev.GO:
			_play_flat("go")
		Sim.Ev.OVER:
			_play_flat("final_kill")
			_later("slow_beat", 0.55)
		Sim.Ev.PICK:
			_play_pick(a)
		Sim.Ev.FUSE:
			_play_fusion(b)


## Menu and card sounds: hover, click, back, error, deal, flip, pick, fuse, award, score, join, leave, clock.
## The title scene also uses cast_1 and land.
func ui(sound: String) -> void:
	if not UI.has(sound):
		push_warning("No menu sound called '%s'" % sound)
	elif sound == "fuse":
		if Time.get_ticks_msec() - _fuse_at > 6000:  # the fusion event has usually played it already
			_play_fuse_base()
	else:
		_play_flat(sound, 0.0, randf_range(0.97, 1.03) if sound in ["hover", "deal", "flip"] else 1.0)


func set_replay(on: bool) -> void:
	if on and not _replay:
		_play_flat("replay")
	_replay = on


func set_volume(bus: String, amount: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(clampf(amount, 0.0, 1.0)))
		AudioServer.set_bus_mute(i, amount <= 0.0)


func set_muted(muted: bool) -> void:
	AudioServer.set_bus_mute(0, muted)


# --- noticing things in the snapshot ---

func _phase_changed(ph: int) -> void:
	_was.clear()
	_tank_seen.clear()
	match ph:
		Sim.Ph.COUNT:
			_track = "showdown" if _match_point() else "battle"
			_fight_t = 0.0
			_wait = 0.0
			_play_flat("count")
		Sim.Ph.FIGHT, Sim.Ph.OVER:
			if _track != "battle" and _track != "showdown":  # joined halfway through
				_track = "showdown" if _match_point() else "battle"
		Sim.Ph.DRAFT:
			_track = "draft"
			var w: int = _snap.get("winner", -1)
			_play_sting("sting_draw" if w < 0 else ("sting_win" if _me < 0 or Modes.won(_roster.get("mode", 0), _me, w) else "sting_lose"), 2.6)
		Sim.Ph.WIN:
			_track = "lobby"
			_play_sting("sting_match", 7.6)
		_:
			_track = "lobby"
			_wait = 0.0


func _match_point() -> bool:
	var target: int = _roster.get("target", 5)
	return target > 1 and _roster.get("players", []).any(func(p): return p.wins >= target - 1)


func _watch(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var fresh := _was.is_empty()
	var fight: bool = snap.ph == Sim.Ph.FIGHT
	var now := {"lava": snap.lava, "swap": snap.swap, "ice": {}, "ward": 0.0, "mines": {}, "rocks": {}}
	for i in range(0, snap.mines.size(), 3):
		var k := Vector2(snap.mines[i], snap.mines[i + 1])
		now.mines[k] = true
		if fight and not fresh and not _was.mines.has(k) and snap.mines[i + 2] < 8:  # 8 and up are glue and sandwiches
			_play("mine_drop", k)
	for i in range(0, snap.meteors.size(), 3):
		var k := Vector2(snap.meteors[i], snap.meteors[i + 1])
		now.rocks[k] = true
		if fight and not fresh and not _was.rocks.has(k):
			_play("meteor_fall", k, 0.0, 1.0, (100 - snap.meteors[i + 2]) / 100.0 * 1.2)
	for p in snap.tanks:
		now.ice[p.c] = p.ice
		if p.c == _me and p.alive:
			now.ward = p.ward_cd
		if fight and not fresh and p.ice and not _was.ice.get(p.c, false):
			_play("freeze", Vector2(p.x, p.y))
	if fight and not fresh:
		if _was.lava <= 0.0 and snap.lava > 0.0:
			_play_flat("lava_warn")
		if _was.swap >= 1.0 and snap.swap < 1.0 and snap.swap > 0.0:
			_play_flat("swap_warn")
		if _was.ward > 0.0 and now.ward <= 0.0 and _tank(_me) and _tank(_me).alive:
			_play_flat("ward_ready")
	_was = now


func _tank(c: int) -> Dictionary:
	for p in _snap.get("tanks", []):
		if p.c == c:
			return p
	return {}


## The colour slot of the tank at `at`, preferring anyone but `not_c`. -1 if nobody is there.
func _tank_near(at: Vector2, reach: float, not_c: int) -> int:
	var best := -1
	var gap := reach
	for p in _snap.get("tanks", []):
		var d := Vector2(p.x, p.y).distance_to(at) + (30.0 if p.c == not_c else 0.0)
		if d < gap:
			gap = d
			best = p.c
	return best


func _player(c: int) -> Dictionary:
	for p in _roster.get("players", []):
		if p.c == c:
			return p
	return {}


func _stat(c: int, stat: String) -> float:
	if not _stats.has(c):
		_stats[c] = Cards.stats(Cards.held(_player(c).get("cards", []), _player(c).get("loan", -1)), _roster.get("rules", []))
	return float(_stats[c].get(stat, 0.0))


## A tank's shots sound like its build. Returns the sound and its pitch.
func _cast_sound(c: int) -> Array:
	var wobble := randf_range(0.95, 1.05)
	if _stat(c, "rate") < 0.3:
		return ["cast_rapid", wobble]
	if _stat(c, "boom") > 0.0:
		return ["cast_fire", wobble]
	if _stat(c, "slow") > 0.0:
		return ["cast_ice", wobble]
	if _stat(c, "ghost") > 0.0:
		return ["cast_ghost", wobble]
	if _stat(c, "dmg") > 45.0 or _stat(c, "grow") > 0.0:
		return ["cast_heavy", wobble]
	return [_one_of("cast", 3), wobble * (1.15 if _stat(c, "r") < 17.0 else 1.0)]


# --- playing sounds ---

func _one_of(sound: String, n: int) -> String:
	return "%s_%d" % [sound, randi_range(1, n)]


## Whether `sound` may play now. Numbered variations count as the same sound.
func _ready_for(sound: String, gap := SAME_SOUND_GAP) -> bool:
	var key := sound.rstrip("0123456789")
	var now := Time.get_ticks_msec()
	if now - _last.get(key, -9999) < gap:
		return false
	_last[key] = now
	return true


func _play(sound: String, at: Vector2, db := 0.0, pitch := 1.0, from := 0.0) -> void:
	if not _ready_for(sound):
		return
	var v: AudioStreamPlayer2D = null
	for p in _voices:
		if not p.playing:
			v = p
			break
	if not v:  # all busy: cut off whichever is furthest along
		v = _voices[0]
		for p in _voices:
			if p.get_playback_position() > v.get_playback_position():
				v = p
	v.stream = _streams[sound]
	v.global_position = _on_screen(at)
	v.volume_db = SOUNDS[sound] + db - (5.0 if _replay else 0.0)
	v.set_meta("pitch", pitch * (0.8 if _replay else 1.0))
	v.pitch_scale = v.get_meta("pitch") * (SLOW if _slow else 1.0)
	v.play(from)


func _play_flat(sound: String, db := 0.0, pitch := 1.0) -> void:
	if not _ready_for(sound):
		return
	_start_flat(_streams[sound], SOUNDS[sound] + db, pitch)


func _start_flat(stream: AudioStream, db: float, pitch := 1.0) -> void:
	var v := _flat[0]
	for p in _flat:
		if not p.playing:
			v = p
			break
		if p.get_playback_position() > v.get_playback_position():
			v = p
	v.stream = stream
	v.volume_db = db
	v.pitch_scale = pitch
	v.play()


func _later(sound: String, seconds: float) -> void:
	get_tree().create_timer(seconds).timeout.connect(_play_flat.bind(sound))


## Arena x becomes left and right. Kept a little narrow, so nothing is ever in one ear only.
func _on_screen(at: Vector2) -> Vector2:
	var size := get_viewport().get_visible_rect().size
	return get_viewport().get_canvas_transform().affine_inverse() * (size / 2.0 + Vector2((at.x / Sim.W - 0.5) * size.x * 0.75, 0.0))


func _play_pick(c: int) -> void:
	if Time.get_ticks_msec() - _fuse_at < 500:
		return
	var p := _player(c)
	var kind := "rule" if Modes.won(_roster.get("mode", 0), c, _snap.get("winner", -1)) else "spell"
	if p and p.pick >= 0 and p.pick < p.offer.size():
		kind = Cards.LIST[p.offer[p.pick]].kind
	var db := 0.0 if c == _me else -5.0
	if kind == "spell":
		if _ready_for("pick", 700 if c == _me else SAME_SOUND_GAP):  # the menus may have played it already
			_start_flat(_streams.pick, SOUNDS.pick + db)
	else:
		_play_flat("pick_" + kind, db if kind == "part" else 0.0)


func _play_fuse_base() -> void:
	var now := Time.get_ticks_msec()
	if now - _fuse_at < 1500:
		return
	_fuse_at = now
	_flavour_at = now + roundi(FUSE_HIT * 1000.0)
	_duck = 3.4
	_start_flat(_streams.fuse, SOUNDS.fuse)


## The big chord, then a sound of the fusion's own. Two fusions at once share the chord and take turns.
func _play_fusion(f: int) -> void:
	if f < 0 or f >= Cards.FUSIONS.size():
		return
	_play_fuse_base()
	var own: Array = FUSIONS.get(Cards.FUSIONS[f].name, [])
	if own.is_empty():
		return
	var wait := maxi(0, _flavour_at - Time.get_ticks_msec())
	_flavour_at += 1100
	get_tree().create_timer(wait / 1000.0).timeout.connect(_start_flat.bind(_streams[own[0]], own[1]))


func _play_sting(sting: String, wait: float) -> void:
	_sting.stream = _song(sting)
	_sting.play()
	_wait = wait


# --- every frame: music, engines and other steady sounds ---

func _process(dt: float) -> void:
	_wait = maxf(0.0, _wait - dt)
	_duck = maxf(0.0, _duck - dt)
	var over := _ph == Sim.Ph.OVER
	_speed = lerpf(_speed, SLOW if _slow else 1.0, 1.0 - exp(-dt * (9.0 if _slow else 5.0)))
	var cutoff := 350.0 if _slow else (1400.0 if over else 20000.0)
	_cutoff = exp(lerpf(log(_cutoff), log(cutoff), 1.0 - exp(-dt * 8.0)))
	_low_pass.cutoff_hz = _cutoff
	var quiet := -9.0 if _duck > 0.0 else (-4.0 if over else 0.0)
	if _ph == Sim.Ph.FIGHT:
		_fight_t += dt
	for s in _tracks:
		var p: AudioStreamPlayer = _tracks[s]
		var want := 1.0 if s == _track and _wait <= 0.0 else 0.0
		_level[s] = move_toward(_level[s], want, dt / (0.25 if want > 0.0 and s != "lobby" else 0.7))
		if _level[s] <= 0.0:
			if p.playing and not p.stream_paused:
				p.stream_paused = true  # picks up from here next time, so rounds don't all start alike
			continue
		if not p.playing and not p.stream_paused:
			p.play()
		p.stream_paused = false
		p.volume_db = lerpf(p.volume_db, linear_to_db(_level[s]) + MUSIC_DB[s] + quiet, 1.0 - exp(-dt * 12.0))
		p.pitch_scale = maxf(0.1, _speed)
	_mix_layers(dt)
	for v in _voices:
		if v.playing:
			v.pitch_scale = v.get_meta("pitch", 1.0) * (_speed if over and not _replay else 1.0)
	_steady("lava_loop", _snap.get("lava", 0.0) > 0.0 and _ph == Sim.Ph.FIGHT, dt)
	_steady("hole_loop", _roster.get("rules", []).has(Cards.at("hole")) and _ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT], dt)
	_run_engines(dt)
	_tick_potion(dt)


## The countdown has only bass and drums. The tune enters on "go". The third layer builds
## as the match goes on, as a round drags on, and when lava or low health make things tense.
func _mix_layers(dt: float) -> void:
	var fighting := _ph == Sim.Ph.FIGHT
	var top := 0
	for p in _roster.get("players", []):
		top = maxi(top, p.wins)
	var heat := 0.7 * top / maxf(1.0, _roster.get("target", 5) - 1.0) + _fight_t / 45.0
	if _snap.get("lava", 0.0) > 0.0:
		heat += 0.4
	var mine := _tank(_me)
	if mine and mine.alive and mine.hp < mine.max * 0.35:
		heat += 0.3
	_mid = move_toward(_mid, 1.0 if fighting else 0.0, dt * (4.0 if fighting else 1.0))
	_heat = move_toward(_heat, clampf(heat, 0.0, 1.0) if fighting else 0.0, dt * 0.5)
	_layers.set_sync_stream_volume(1, linear_to_db(maxf(0.0001, _mid)))
	_layers.set_sync_stream_volume(2, linear_to_db(maxf(0.0001, _heat)))


func _steady(sound: String, on: bool, dt: float) -> void:
	var p: AudioStreamPlayer = _loops[sound]
	if on and not p.playing:
		p.volume_db = -60.0
		p.play()
	if p.playing:
		p.volume_db = move_toward(p.volume_db, SOUNDS[sound] if on else -60.0, dt * 70.0)
		if not on and p.volume_db <= -59.0:
			p.stop()


func _run_engines(dt: float) -> void:
	for c in _engines.size():
		var e := _engines[c]
		var p := _tank(c)
		if p.is_empty() or not p.alive or _ph in [-1, Sim.Ph.DRAFT, Sim.Ph.WIN] or dt <= 0.0:
			if e.playing:
				e.stop()
			_tank_seen.erase(c)
			continue
		var at := Vector2(p.x, p.y)
		var speed: float = _tank_seen.get(c, at).distance_to(at) / dt
		_tank_seen[c] = at
		if speed > 1500.0:  # swapped or wrapped, not driven
			speed = 0.0
		var small := clampf(20.0 / _stat(c, "r"), 0.7, 1.4)
		var want := (0.8 + clampf(speed / 215.0, 0.0, 2.0) * 0.75 + (0.5 if p.air > 0.0 else 0.0)) * small
		_engine_pitch[c] = lerpf(_engine_pitch.get(c, want), want, 1.0 - exp(-dt * 7.0))
		e.pitch_scale = _engine_pitch[c] * _speed
		e.volume_db = SOUNDS.engine_loop + (4.0 if c == _me else 0.0) + clampf(speed / 215.0, 0.0, 1.0) * 4.0
		e.global_position = _on_screen(at)
		if not e.playing:
			e.play(randf())


## The hot potion ticks faster and higher as its fuse runs out, from wherever its holder is.
func _tick_potion(dt: float) -> void:
	var left: float = _snap.get("fuse", 0.0)
	if left <= 0.0 or _ph != Sim.Ph.FIGHT:
		_next_tick = 0.0
		return
	_next_tick -= dt
	if _next_tick > 0.0:
		return
	_next_tick = clampf(left * 0.11, 0.07, 0.6)
	var p := _tank(_potato)
	_play("fuse_tick", Vector2(p.x, p.y) if p else Vector2(640, 360), 5.0 if _potato == _me and _me >= 0 else 0.0, clampf(1.5 - left * 0.06, 1.0, 1.5))
