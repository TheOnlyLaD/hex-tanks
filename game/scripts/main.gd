extends Node
## Ties everything together: controls, the simulation or the network, smoothing, replays and the pieces that draw.

const BOT_NAMES: Array[String] = ["Gandolf", "Merlin-ish", "Hexy", "Wandalf", "Spellma", "Abra", "Mort", "Prestor"]
const DELAY := 95.0          ## Guests see the game this many ms late, so packets can arrive out of step and still look smooth.
const SETTINGS := "user://settings.cfg"

var mode := "menu"           # menu, host, guest or solo
var sim: Sim
var net := Net.new()
var snap := {}               # newest snapshot
var roster := {}
var me := -1                 # my colour slot
var history: Array[Dictionary] = []
var pred: Sim.Tank           # a guest's own tank, moved at once instead of waiting for the host
var trail := {}              # control number -> where pred was when it was sent

var camera := CameraRig.new()
var spells := SpellsView.new()
var overlay := Overlay.new()
var arena: Node3D            # from arenas/, sound from audio/, ui from ui/
var audio: Node
var ui: CanvasLayer
var tanks := {}              # colour slot -> TankView

var _acc := 0.0
var _seq := 0
var _shots := 0
var _wards := 0
var _hops := 0
var _taunts := 0
var _taunt_kind := 0
var _pick := -1
var _pick_round := -1
var _send_t := 0.0
var _roster_t := 0.0
var _roster_text := ""
var _seen := 0
var _clock_off := INF
var _over_at := -1.0
var _kill := {}
var _replay_seen := 0
var _replaying := false
var _now := 0.0              # ms since start
var _stick_aim := false
var _aim := 0.0


func _ready() -> void:
	randomize()
	arena = _piece("res://arenas/arena_view.gd", Node3D)
	audio = _piece("res://audio/game_audio.gd", Node)
	add_child(spells)
	add_child(camera)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	layer.add_child(overlay)
	overlay.camera = camera
	add_child(net)
	ui = _piece("res://ui/ui.tscn", CanvasLayer)
	_connect_ui()
	if "sound_on" in ui:
		AudioServer.set_bus_mute(0, not ui.sound_on)
		_set_music(ui.music_on)
	net.opened.connect(_on_opened)
	net.status_changed.connect(_on_net_status)
	net.failed.connect(func(m): _to_menu(m))
	net.lost.connect(func(m): _to_menu(m))
	net.left.connect(func(id): if sim: sim.remove(id))
	net.controls.connect(_on_controls)
	net.snapshot.connect(func(s): if mode == "guest" and (snap.is_empty() or s.t > snap.t): _take(s))
	net.roster.connect(_on_roster)
	_to_menu("")


## Loads one of the pieces, or an empty node where it isn't there yet.
func _piece(path: String, fallback: Variant) -> Node:
	var node: Node
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		node = res.instantiate() if res is PackedScene else res.new()
	else:
		push_warning("Missing piece: " + path)
		node = fallback.new()
	add_child(node)
	return node


func _call(node: Node, method: String, args: Array = []) -> void:
	if node and node.has_method(method):
		node.callv(method, args)


func _connect_ui() -> void:
	var on := {
		"host_pressed": _host, "join_pressed": _join, "practice_pressed": _practice, "leave_pressed": func(): _to_menu(""),
		"start_pressed": func(): if sim and mode != "guest" and (sim.tanks.size() > 1 or Modes.seats(sim.mode) > 2): _start(),
		"add_bot_pressed": _add_bot, "remove_bot_pressed": _remove_bot,
		"mode_changed": func(n): if sim and mode != "guest": sim.set_mode(n),
		"mix_pressed": func(): if sim and mode != "guest": Modes.mix(sim),
		"lobby_pressed": func(): if sim and mode != "guest": sim.to_lobby(),
		"target_changed": func(n): if sim: sim.target = n,
		"card_picked": _choose, "quit_pressed": func(): get_tree().quit(),
		"sound_toggled": func(is_on): AudioServer.set_bus_mute(0, not is_on),
		"music_toggled": _set_music,
		"cancel_pressed": func(): net.close(); _call(ui, "set_busy", [""]),
		"ui_sound": func(kind): _call(audio, "ui", [kind]),
	}
	for s in on:
		if ui.has_signal(s):
			ui.connect(s, on[s])


# --- starting and leaving ---

func _set_music(on: bool) -> void:
	_call(audio, "set_volume", ["Music", 1.0 if on else 0.0])


func _reset(new_mode: String) -> void:
	mode = new_mode
	snap = {}
	roster = {}
	me = -1
	history.clear()
	pred = null
	trail.clear()
	_seen = 0
	_clock_off = INF
	_pick = -1
	_pick_round = -1
	_roster_text = ""
	_over_at = -1.0
	_kill = {}
	_set_replay(false)
	spells.clear()
	overlay.notes.clear()
	overlay.bubbles.clear()
	camera.look_wide()


func _to_menu(message: String) -> void:
	net.close()
	_reset("menu")
	sim = Sim.new(99)
	for i in 4:
		_add_bot()
	sim.start_match()
	_call(ui, "show_menu", [message])


func _host(player_name: String) -> void:
	_call(ui, "set_busy", ["Opening a game..."])
	net.set_meta("name", player_name)
	net.host()


func _join(player_name: String, code: String) -> void:
	if code.length() != 4 and Net.parse_address(code).is_empty():
		_call(ui, "show_menu", ["Type the host's four-letter code, or their address, like 203.0.113.25:24642."])
		return
	_call(ui, "set_busy", ["Joining..."])
	net.set_meta("name", player_name)
	net.join(code)


func _practice(player_name: String) -> void:
	net.close()
	_reset("solo")
	sim = Sim.new(5)
	me = sim.add("me", player_name).c
	_add_bot()
	_add_bot()
	sim.start_match()
	_call(ui, "set_session", [me, "", true, true])


func _on_opened() -> void:
	_reset("host" if net.hosting else "guest")
	if net.hosting:
		sim = Sim.new(5)
		me = sim.add("me", net.get_meta("name")).c
		print("room ", net.code)
	else:
		sim = null
	_call(ui, "set_busy", [""])
	_call(ui, "set_session", [me, net.code, net.hosting, false])


## Tells the host's lobby which ways in are working.
func _on_net_status() -> void:
	if mode != "host":
		return
	var now := net.status()
	print("room ", net.code)
	_call(ui, "set_session", [me, net.code, true, false])
	_call(ui, "set_online", [now])


## Bots take the empty seats of a mode that needs them.
func _start() -> void:
	while sim.tanks.size() < Modes.seats(sim.mode):
		_add_bot()
	sim.start_match()


func _add_bot() -> void:
	if not sim:
		return
	var free := BOT_NAMES.filter(func(n): return not sim.tanks.any(func(p): return p.name == n))
	sim.add("bot%d" % randi(), free.pick_random(), true)


func _remove_bot() -> void:
	if not sim:
		return
	for i in range(sim.tanks.size() - 1, -1, -1):
		if sim.tanks[i].bot:
			sim.remove(sim.tanks[i].id)
			return


func _on_controls(id: String, c: Dictionary) -> void:
	if mode != "host":
		return
	if not sim.find(id) and not sim.add(id, c.name):
		net.turn_away(id)
		return
	sim.rename(id, c.name)
	sim.controls(id, c)


func _on_roster(r: Dictionary) -> void:
	if mode != "guest":
		return
	if r.you != me:
		me = r.you
		_call(ui, "set_session", [me, net.code, false, false])
	roster = r


# --- controls ---

func _typing() -> bool:
	return ui.has_method("wants_keyboard") and ui.wants_keyboard()


func _unhandled_input(e: InputEvent) -> void:
	if mode == "menu" or snap.is_empty():
		return
	if e is InputEventMouseMotion:
		_stick_aim = false
	if not e.is_pressed() or e.is_echo():
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT: _shots += 1
		elif e.button_index == MOUSE_BUTTON_RIGHT: _wards += 1
	elif e is InputEventJoypadButton:
		match e.button_index:
			JOY_BUTTON_RIGHT_SHOULDER: _shots += 1
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_B: _wards += 1
			JOY_BUTTON_A: _hop()
			JOY_BUTTON_DPAD_UP: _taunt(0)
			JOY_BUTTON_DPAD_RIGHT: _taunt(1)
			JOY_BUTTON_DPAD_DOWN: _taunt(2)
			JOY_BUTTON_DPAD_LEFT: _taunt(3)
	elif e is InputEventKey and not _typing():
		match e.physical_keycode:
			KEY_SPACE: _wards += 1
			KEY_SHIFT: _hop()
			KEY_1, KEY_2, KEY_3, KEY_4:
				if snap.ph != Sim.Ph.DRAFT:
					_taunt(e.physical_keycode - KEY_1)


func _taunt(kind: int) -> void:
	_taunts += 1
	_taunt_kind = kind


func _hop() -> void:
	_hops += 1
	if pred and _can_drive() and pred.air <= 0.0 and pred.hop_cd <= 0.0 and pred.ice <= 0.0:
		pred.move = _move_keys()
		Sim.start_hop(pred)
		pred.hop_cd = pred.s.hop_cd


func _choose(k: int) -> void:
	var p := _player(me)
	if p and p.offer.size() > k and p.pick < 0 and snap.get("round", -1) != _pick_round:
		_pick = k
		_pick_round = snap.round


func _move_keys() -> Vector2:
	if _typing():
		return Vector2.ZERO
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): v.x += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): v.y += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): v.y -= 1
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.3:
		v = stick
	return v.limit_length(1.0)


func _my_aim() -> float:
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.4:
		_stick_aim = true
		_aim = stick.angle()
	elif not _stick_aim:
		var at := Vector2(Sim.W, Sim.H) / 2.0
		if pred:
			at = pred.pos
		else:
			for p in snap.get("tanks", []):
				if p.c == me:
					at = Vector2(p.x, p.y)
		_aim = at.angle_to_point(camera.aim_point(get_viewport().get_mouse_position()))
	return _aim


func _controls() -> Dictionary:
	_seq += 1
	var drafting: bool = snap.get("ph", 0) == Sim.Ph.DRAFT
	var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null
	return {
		"k": _seq, "move": _move_keys(), "aim": _my_aim(), "fire": not drafting and (held or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.5),
		"shots": _shots & 0xffff, "wards": _wards & 0xffff, "hops": _hops & 0xffff, "taunts": _taunts & 0xffff, "taunt_kind": _taunt_kind,
		"pick": _pick, "pick_round": maxi(0, _pick_round), "name": net.get_meta("name", ""),
	}


# --- every frame ---

func _process(dt: float) -> void:
	_now = Time.get_ticks_usec() / 1000.0
	if sim:
		if mode == "menu" and sim.ph == Sim.Ph.DRAFT:
			sim.tm = -1.0
		elif mode != "menu":
			sim.controls("me", _controls())
		_acc += minf(dt, 0.25)
		while _acc >= 1.0 / 60.0:
			_acc -= 1.0 / 60.0
			sim.step(1.0 / 60.0)
		roster = sim.roster()
		var mine := sim.find("me")
		if mine and mine.c != me:  # mixing the teams changes colours
			me = mine.c
			_call(ui, "set_session", [me, net.code if mode == "host" else "", true, mode == "solo"])
		_take(sim.snapshot())
		if mode == "host":
			_broadcast()
	elif mode == "guest" and _now - _send_t > 33.0:
		_send_t = _now
		var c := _controls()
		net.send_all(Net.Kind.CONTROLS, Codec.pack_controls(c))
		if pred:
			trail[c.k] = pred.pos
			if trail.size() > 90:
				trail.erase(trail.keys()[0])
	if snap and roster:
		_draw_game(dt)


func _broadcast() -> void:
	if _now - _send_t > 33.0:
		_send_t = _now
		net.send_all(Net.Kind.SNAPSHOT, Codec.pack_snapshot(snap))
	var text := str(roster)
	if text != _roster_text or _now - _roster_t > 400.0:
		_roster_text = text
		_roster_t = _now
		for key in net.links:
			var p := sim.find(key)
			if p:
				net.send_to(key, Net.Kind.ROSTER, Codec.pack_roster(roster, p.c))


# --- snapshots in ---

func _take(s: Dictionary) -> void:
	var first := snap.is_empty()
	var was: int = snap.get("ph", -1)
	snap = s
	var off: float = _now - s.t
	if _clock_off == INF or off < _clock_off or off > _clock_off + 1000.0:
		_clock_off = off
	else:
		_clock_off += (off - _clock_off) * 0.01
	if history.is_empty() or s.t - history[-1].t > 12:
		history.append(s)
	while history.size() > 2 and s.t - history[0].t > 6000:
		history.pop_front()
	if first:
		for e in s.events:
			_seen = maxi(_seen, e[0])
	if s.ph != was:
		_phase_changed(s.ph)
	for e in s.events:
		if e[0] > _seen:
			_seen = e[0]
			_happen(e, false)
	if mode == "guest":
		_correct(s)


func _phase_changed(ph: int) -> void:
	if ph == Sim.Ph.OVER:
		_over_at = _now
		if mode != "menu" and _kill:
			camera.look_near(_kill.at, 0.45)
	else:
		_set_replay(false)
		camera.look_wide()
	if ph == Sim.Ph.COUNT:
		_kill = {}
		spells.clear()


func _can_drive() -> bool:
	return snap.ph == Sim.Ph.LOBBY or snap.ph == Sim.Ph.FIGHT or snap.ph == Sim.Ph.OVER


## Nudges the predicted tank toward where the host says it was.
func _correct(s: Dictionary) -> void:
	var mine := {}
	for p in s.tanks:
		if p.c == me and p.alive:
			mine = p
	if mine.is_empty():
		pred = null
		trail.clear()
		return
	var real := Vector2(mine.x, mine.y)
	if not pred or not _can_drive():
		pred = Sim.Tank.new()
		pred.pos = real
		pred.h = mine.h
		trail.clear()
	var p := _player(me)
	pred.s = Modes.stats(p.cards if p else [], roster.get("rules", []), me == roster.get("boss", -1))
	pred.slow = 1.0 if mine.slow else 0.0
	pred.hp = mine.hp
	pred.ice = 1.0 if mine.ice else 0.0
	if pred.air <= 0.0 and mine.hop_cd < 0.02:
		pred.hop_cd = 0.0
	if not trail.has(mine.ack):
		return
	var miss: Vector2 = real - trail[mine.ack]
	if miss.length() > 130.0:
		pred.pos = real
		pred.air = 0.0
		trail.clear()
		return
	pred.pos += miss * 0.2
	for k in trail:
		trail[k] += miss * 0.2


func _player(c: int) -> Dictionary:
	for p in roster.get("players", []):
		if p.c == c:
			return p
	return {}


# --- things that happen ---

func _happen(e: Array, again: bool) -> void:
	var at := Shapes.at(e[2], e[3], 2.0)
	spells.event(e)
	if not again:
		_call(arena, "on_event", [e])
	if mode != "menu":
		_call(audio, "play_event", [e])
	match e[1]:
		Sim.Ev.CAST:
			if tanks.has(e[4]): tanks[e[4]].kick()
		Sim.Ev.LAND:
			if tanks.has(e[4]): tanks[e[4]].land()
			camera.shake(0.12)
		Sim.Ev.HIT:
			camera.shake(0.16)
		Sim.Ev.BOOM:
			camera.shake(0.35)
		Sim.Ev.WALL:
			camera.shake(0.3)
		Sim.Ev.DIE:
			camera.shake(0.7)
	if again or mode == "menu":
		return
	_call(ui, "game_event", [e])
	match e[1]:
		Sim.Ev.TAUNT:
			overlay.say(e[4], Cards.TAUNTS[mini(e[5], Cards.TAUNTS.size() - 1)])
		Sim.Ev.SPARE:
			overlay.note(at, "Spare wizard!" if e[5] == 0 else "The council objects!")
		Sim.Ev.DIE:
			_kill = {"t": snap.t, "at": Shapes.at(e[2], e[3], 1.0), "event": e[0]}
			if snap.ph == Sim.Ph.OVER:
				camera.look_near(_kill.at, 0.45)
			var gone: String = _player(e[4]).get("name", "Someone")
			var by: String = _player(e[5]).get("name", "") if e[5] < 4 else ""
			var text := gone + " fizzled out"
			if by != "":
				text = "%s fizzled %s" % [by, gone]
				if e[6] == 2: text += " again"
				elif e[6] > 2: text += " again (%d times!)" % e[6]
			overlay.note(at, text)


# --- replay of the last kill ---

func _set_replay(on: bool) -> void:
	if on == _replaying:
		return
	_replaying = on
	_call(ui, "set_replay", [on])
	_call(audio, "set_replay", [on])
	if on:
		spells.clear()


## Returns the time to draw while replaying, or -1.
func _replay_time() -> float:
	if snap.ph != Sim.Ph.OVER or _kill.is_empty() or mode == "menu":
		return -1.0
	var since := _now - _over_at - 1050.0
	if since < 0.0:
		return -1.0
	var from: float = _kill.t - 1250.0
	if not _replaying:
		if history[0].t > from:
			return -1.0
		_set_replay(true)
		_replay_seen = 0
	return minf(from + since * 0.62, _kill.t + 420.0)


# --- drawing ---

func _mix(a: float, b: float, k: float) -> float:
	return b if absf(b - a) > 150.0 else lerpf(a, b, k)  # don't smooth a jump across the arena


func _draw_game(dt: float) -> void:
	var time := _now / 1000.0
	var replay := _replay_time()
	var a := snap
	var b := snap
	var k := 1.0
	if replay >= 0.0 or (mode == "guest" and history.size() > 1):
		var t := replay if replay >= 0.0 else _now - _clock_off - DELAY
		var i := history.size() - 1
		while i > 0 and history[i - 1].t > t:
			i -= 1
		b = history[i]
		a = history[maxi(0, i - 1)]
		k = 1.0 if a.t == b.t else clampf((t - a.t) / float(b.t - a.t), 0.0, 1.25)
		if replay >= 0.0:
			for e in b.events:
				if _replay_seen == 0:
					_replay_seen = e[0]
				if e[0] > _replay_seen:
					_replay_seen = e[0]
					_happen(e, true)
			camera.look_near(_kill.at, 0.8, 0.45)

	var rules: Array = roster.rules
	var fight: bool = snap.ph == Sim.Ph.FIGHT
	if pred and _can_drive():
		pred.hop_cd -= dt
		pred.move = _move_keys()
		Sim.move_tank(pred, dt, Sim.live_walls(snap.map, snap.broken), rules)
		pred.landed = false

	var mine := Vector2(-1, -1)
	var list := []
	var old := {}
	for p in a.tanks:
		if p.alive:
			old[p.c] = p
	for p in b.tanks:
		if not p.alive:
			continue
		var o: Dictionary = old.get(p.c, p)
		var q: Dictionary = p.duplicate()
		q.x = _mix(o.x, p.x, k)
		q.y = _mix(o.y, p.y, k)
		q.h = lerp_angle(o.h, p.h, k)
		q.q = lerp_angle(o.q, p.q, k)
		q.air = lerpf(o.air, p.air, k) if absf(o.air - p.air) < 0.5 else p.air
		if p.c == me and replay < 0.0:
			if pred:
				q.x = pred.pos.x
				q.y = pred.pos.y
				q.h = pred.h
				q.air = pred.air / Sim.HOP_TIME
			q.q = _aim
			mine = Vector2(q.x, q.y)
		list.append(q)

	var dark: bool = rules.has(Cards.at("fog")) and fight and mine.x >= 0.0
	overlay.bars.clear()
	var here := {}
	for q in list:
		here[q.c] = true
		var info := _player(q.c)
		var cards: Array = info.get("cards", [])
		var r: float = Modes.stats(cards, rules, q.c == roster.boss).r
		var view: TankView = tanks.get(q.c)
		if not view or view.cards != cards:
			if view:
				view.queue_free()
			view = TankView.new(q.c, cards)
			view.last_pos = Shapes.at(q.x, q.y)
			add_child(view)
			tanks[q.c] = view
		view.set_team(Modes.side(roster.mode, q.c))
		_call(view, "set_boss", [q.c == roster.boss])
		view.set_mine(q.c == me and mode != "menu")
		view.set_rules(rules)
		q.fuse = b.fuse
		view.pose(q, r, dt, time)
		view.visible = not dark or q.c == me or mine.distance_to(Vector2(q.x, q.y)) < 260.0
		if view.visible and mode != "menu" and replay < 0.0:
			overlay.bars.append({"c": q.c, "at": Shapes.at(q.x, q.y + r + 12.0, 0.0), "hp": q.hp, "max": q.max, "ward_cd": q.ward_cd, "hop_cd": q.hop_cd,
				"wide": q.c == roster.boss, "team": Modes.side(roster.mode, q.c), "mine": q.c == me and fight, "name": "" if fight else info.get("name", "")})
	var sulking: bool = fight and replay < 0.0 and mode != "menu" and me >= 0 and not here.has(me) and rules.has(Cards.at("sore"))
	overlay.corner = "Version %d.%d" % [Net.VERSION, Net.BUILD] if mode == "menu" else ""
	overlay.hint = "Hold fire to drop rocks on whoever got you" if sulking else ""
	for c in tanks.keys():
		if not here.has(c):
			tanks[c].queue_free()
			tanks.erase(c)

	var before := {}
	for i in range(0, a.bolts.size(), 5):
		before[a.bolts[i]] = i
	var bolts := []
	for i in range(0, b.bolts.size(), 5):
		var x: float = b.bolts[i + 1]
		var y: float = b.bolts[i + 2]
		if before.has(b.bolts[i]):
			var j: int = before[b.bolts[i]]
			x = _mix(a.bolts[j + 1], x, k)
			y = _mix(a.bolts[j + 2], y, k)
		bolts.append([b.bolts[i], x, y, b.bolts[i + 3], b.bolts[i + 4]])
	spells.pose(bolts, b.mines, dt, time)
	_call(arena, "setup", [b.map, rules, b.broken])
	_call(arena, "pose", [b, dt, time, mine])
	if mode == "menu":  # quiet bots behind the menu, with the lobby tune
		_call(audio, "follow", [{}, {}, -1])
	else:
		_call(audio, "follow", [b, roster, me])
	if mode != "menu":
		_call(ui, "refresh", [snap, roster])
