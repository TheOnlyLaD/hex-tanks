extends Node
## One copy of the game in a whole online match, started and watched by tests/party.gd. It plays like a person: drives, aims at
## others, casts, wards, hops, picks cards. What it sees goes line by line into a file that tests/party.gd compares between copies.
##   --diary=FILE  --name=Ann  --ear=PORT (orders come in here)  --sticks (plays with a controller)

const LONGEST := 110.0       ## Seconds without anything new from the host, or in one phase, before something must be wrong. Cauldron Ball takes up to 100.
const GOAL_FOR := 24.0       ## And on a map with a goal of its own, so that some rounds are won that way.
const FIGHT_FOR := 9.0       ## The host hurries a round along after this many seconds, so that a whole match fits in a minute or two.

const THROWN := 500.0        ## No tank drives this fast by itself.
var game: Node
var my_name := "Ann"
var diary: FileAccess
var ear := PacketPeerUDP.new()
var sticks := false
var room := ""
var told := ""               # the last roster written down
var phase := []              # mode, phase and round, as last written down
var since := 0.0             # seconds in this phase
var looked := false          # what is on screen in this phase has been written down
var turn := 0.0
var drive := Vector2.ZERO
var act := 0.0
var wait := 0.0
var choice := -1
var stuck := false
var lost := ""               # what was wrong with my tank in the last frame
var lost_for := 0.0
var fixes := []
var big := []                # the biggest of them in this round
var hurried := 0.0
var hp := {}
var hit_at := -9999          # when something moved my tank that it couldn't know of, by the host's clock
var heard_t := -9999         # of when the last update was
var noted := -1              # the last event seen
var events := {}
var joined := false  # has had an update of this match
var stakes := []             # what this screen says is at stake, as last written down
var ending := ["", false, false]  # who is celebrated, whether a replay runs, whether the podium is up
var ahead := -1              # whoever wins from now on
var cut_short := 0           # the round in which the points to win changed
var dawdles := false         # doesn't pick a card
var reads := false           # asks for more time with the cards, and never says Ready
var goal := []               # who has what of this map's goal, as last written down
var after := false           # goes for the goal just now
var mice := [-1]              # whose wind-up mice drive around, as last written down
var living := []             # who is alive, and how much health each tank and boss can have, as last written down
var ward_for := 0.0          # seconds that I keep the ward button down
var no_mouse := 0.0          # seconds that mine has been missing here or in the updates, or that somebody has one who shouldn't
var hops := 0                # of my tank in this round
var flying := false
var landed_at := -9999       # by the host's clock
var alone := 0.0            # seconds since tests/party.gd was last heard
var up := []                 # who is ready, as last written down
var walls := []              # map and which walls and doors are gone or down, as last written down
var moved_at := -9999        # when that last changed, by the host's clock
var words := {}              # what is being said on screen, colour -> seconds so far
var undrawn := 0.0           # seconds that the arena has shown other walls than these


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--diary": diary = FileAccess.open(v, FileAccess.WRITE)
			"--name": my_name = v
			"--ear": ear.bind(int(v), "127.0.0.1")
			"--sticks": sticks = true
	Engine.max_fps = 60  # like most screens, and several copies share this computer
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	game.net.failed.connect(func(m): _tell("failed", {"why": m}))
	game.net.lost.connect(func(m): _tell("lost", {"why": m}))
	game.net.stuck.connect(func(m): _tell("stuck", {"why": m}))
	game.net.snapshot.connect(_note_events)
	game.banner.told.connect(func(text): _tell("banner", {"text": text}))
	game.ui.player_name = my_name
	game.ui.look = Looks.surprise()
	_tell("up", {"back": game.ui.way_back})


func _tell(what: String, d := {}) -> void:
	d.what = what
	d.at = Time.get_unix_time_from_system()
	diary.store_line(JSON.stringify(d))
	diary.flush()


func _process(dt: float) -> void:
	alone += dt
	if alone > 20.0:  # nobody is watching any more
		get_tree().quit()
	while ear.get_available_packet_count() > 0:
		alone = 0.0
		var order: Dictionary = str_to_var(ear.get_packet().get_string_from_utf8())
		if order.is_empty():
			continue
		_tell("order", order)
		_obey(order)
	if game.mode == "menu" or game.snap.is_empty() or game.roster.is_empty():
		phase = []
		told = ""
		walls = []
		joined = false
		return
	_write(dt)
	if game.mode == "host":
		if OS.get_environment("TREADFUL_FINALE"):
			_finales()
		_hurry(dt)
	_play(dt)


## What a person would click, through the signals of the screens.
func _obey(o: Dictionary) -> void:
	var ui: Node = game.ui
	match o["do"]:
		"host": ui.host_pressed.emit(my_name)
		"join":
			room = o.room
			ui.join_pressed.emit(my_name, room)
		"back": ui.back_pressed.emit(my_name)
		"take_over": ui.take_over_pressed.emit()
		"play_on": ui.play_on_pressed.emit()
		"leave": ui.leave_pressed.emit()
		"mode": ui.mode_changed.emit(o.mode)
		"custom": ui.custom_changed.emit(o.custom)
		"mix": ui.mix_pressed.emit()
		"target":  # any number, unlike in the lobby
			game.sim.length = -1
			game.sim.target = o.target
		"length": ui.length_changed.emit(o.length)
		"starter":  # a click on its tile
			var tiles: Dictionary = ui.lobby._starter._tiles
			if ui.lobby._starter.is_visible_in_tree() and tiles.has(o.starter):
				tiles[o.starter].pressed.emit()
			else:
				_tell("wrong", {"why": "no starter %d to click on, only %s" % [o.starter, tiles.keys()]})
		"start":
			ui.start_pressed.emit()
			if OS.get_environment("TREADFUL_TWIST") and game.sim:
				game.sim.gentle = false  # or a new player's second round has none
		"keep": ui.keep_pressed.emit()
		"lobby": ui.lobby_pressed.emit()
		"ready": ui.ready_pressed.emit()
		"say": ui.said.emit(_chat().at(o.line), Vector2i.ZERO)
		"throw_and_leave":  # everything in one frame
			game._press("_shots")
			ui.said.emit(_chat().at("Revenge!"), Vector2i.ZERO)
			ui.leave_pressed.emit()
		"remove":
			for p in game.roster.players:
				if p.name == o.name:
					ui.remove_player_pressed.emit(p.c)
		"give":  # everybody has these from the start
			for p in game.sim.tanks:
				p.cards = o.cards.map(Cards.at)
			game.sim.round_no = 0
			game.sim.start_round()
			phase = []  # the first round again, perhaps on the same map, but from other spots
		"menu":  # Esc, or away with it again
			ui.pause.visible = o.open
			if not o.open:
				ui.chat_sheet.close()
		"press": _press_button(ui.get(o.on), o.text, o.get("row", ""))
		"slowly": hurried = INF
		"dawdle": dawdles = o.on
		"read": reads = o.on
		"finish":  # the next point wins the match
			if game._match_won():
				return  # it has just been won
			var best: Sim.Tank = game.sim.tanks.reduce(func(a, b): return b if b.wins > a.wins else a)
			game.sim.target = best.wins + 1
			game.sim.extra = 0
			ahead = best.c
			cut_short = game.sim.round_no
		"port": _tell("port", {"port": game.net._udp.get_local_port()})


# --- writing down ---

## Everything in the roster that a guest needs, in a shape that is the same on every computer.
func _roster() -> Dictionary:
	var r: Dictionary = game.roster
	return {"mode": Modes.LIST[r.mode].id, "target": r.target, "rules": r.rules.map(_card), "boss": r.boss, "boss_kind": r.boss_kind,
		"custom": Custom.pack(r.custom), "counts": r.counts, "awards": r.awards.map(func(a): return a.map(func(n): return int(n))),
		"players": r.players.map(func(p): return {"name": p.name, "c": p.c, "bot": p.bot, "away": p.away, "wins": p.wins, "won": p.won, "half": p.half, "cards": p.cards.map(_card),
			"loan": p.loan, "loot": p.loot.map(_card), "lost": p.lost.map(_card), "gift": p.gift, "offer": p.offer.map(_card), "outs": p.get("outs", 0), "pick": p.pick})}


## The phrases, also in versions that don't have them yet.
func _chat() -> GDScript:
	return load("res://scripts/chat.gd")


func _card(i: int) -> String:
	return Cards.LIST[i].id


func _screens() -> Array:
	var out := []
	for s in ["menu", "lobby", "hud", "draft", "awards", "quest", "pause"]:
		if game.ui.get(s) and game.ui.get(s).visible:
			out.append(s)
	return out


func _write(dt: float) -> void:
	var s: Dictionary = game.snap
	var r := _roster()
	var text := JSON.stringify(r)
	if text != told:
		told = text
		_tell("roster", {"t": game.roster.get("stamp", s.t), "roster": r, "me": game.me})
	var now := [r.mode, s.ph, s.round, s.map]
	if now != phase:
		_sum_up()
		phase = now
		since = 0.0
		stuck = false
		looked = false
		choice = -1
		wait = randf_range(0.6, 2.5)
		_tell("phase", {"t": s.t, "ph": Sim.Ph.keys()[s.ph], "round": s.round, "map": Maps.LIST[s.map].name, "winner": s.winner, "mode": r.mode,
			"twist": load("res://scripts/twists.gd").LIST[s.twist].id if s.get("twist", -1) >= 0 else ""})
		if s.ph == Sim.Ph.COUNT:
			_tell("starts", {"t": s.t, "round": s.round, "map": Maps.LIST[s.map].name, "spots": s.tanks.map(func(p): return [p.c, roundi(p.x), roundi(p.y)])})
	var ready: Array = s.tanks.filter(func(p): return p.ready).map(func(p): return game._player(p.c).get("name", ""))
	if ready != up:
		up = ready
		_tell("ready", {"who": ready})
	_note_stakes()
	since += dt
	if not looked and since > 0.7:
		looked = true
		_tell("sees", {"ph": Sim.Ph.keys()[s.ph], "round": s.round, "screens": _screens(), "podium": game.podium != null, "me": game.me, "name": game._player(game.me).get("name", "nobody"),
			"stakes": stakes, "tanks": s.tanks.map(func(p): return p.c), "alive": s.tanks.filter(func(p): return p.alive).map(func(p): return p.c)})
	if since > LONGEST and not stuck and s.ph != Sim.Ph.LOBBY and s.ph != Sim.Ph.WIN:
		stuck = true
		_tell("wrong", {"why": "stuck for %d s in %s, round %d, screens %s" % [LONGEST, Sim.Ph.keys()[s.ph], s.round, _screens()]})
	if game.mode == "host":
		_note_events(s)
	_watch_walls(dt)
	_note_goal()
	_note_mice(dt)
	_note_living()
	_note_words()
	_watch_my_tank(dt)


## What is at stake in this round, and what this screen makes of the end of the match.
func _note_stakes() -> void:
	if game.ui.has_method("stakes"):
		var can: Array = game.ui.can_win.map(func(c): return int(c))
		can.sort()
		if stakes != [game.ui.stakes(), can, game.ui.all_can_win]:
			stakes = [game.ui.stakes(), can, game.ui.all_can_win]
			_tell("stakes", {"t": game.snap.t, "is": stakes, "round": game.snap.round, "pointed": game.ui.pointed_at})
		if game.mode == "host" and game.sim.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and game.snap.round == game.sim.round_no and since > 0.7 and since < 0.8 and cut_short != game.sim.round_no and game.sim.stakes != stakes[0]:
			_tell("wrong", {"why": "the rules say stage %d in round %d, the host's screen says %d" % [game.sim.stakes, game.snap.round, stakes[0]]})
	var now := [str(game.snap.winner) if game.has_method("_match_won") and game._match_won() else "", game._replaying, game.podium != null]
	for i in 3:
		if now[i] != ending[i]:
			_tell("ending", {"of": ["party", "replay", "podium"][i], "is": now[i], "round": game.snap.round})
	ending = now


## The goal of this map: who has it, which bell glows, where it lies, and how many points or whole seconds everybody has.
func _note_goal() -> void:
	var s: Dictionary = game.snap
	var g: Array = s.get("goal", [])
	var now := []
	if g:
		var need: int = load("res://scripts/sim_goal.gd").goal_need(s.map, game.roster.mode, game.roster.players.size())
		var kind: String = Maps.LIST[s.map].win.kind
		now = [Maps.LIST[s.map].name, g[2], g[3], [] if kind == "trophy" and g[2] else [g[0], g[1]], g[6].map(func(d): return [d[0], floori(d[1] * need / 200.0 + 0.01), d[2], d[3] if d.size() > 3 else 0])]
	if now != goal:
		goal = now
		_tell("goal", {"t": s.t, "is": now})


## The mice of those who have fizzled: every copy knows the same ones, and nobody has one who still fights, left or is a bot.
func _note_mice(dt: float) -> void:
	var s: Dictionary = game.snap
	if not s.has("mice"):
		return
	var now: Array = s.mice.map(func(m): return int(m[0]))
	now.sort()
	var full: Array = s.mice.map(func(m): return [int(m[0]), int(m[5]) if m.size() > 5 else 0])  # and how much cheese each has had
	full.sort()
	if full != mice:
		mice = full
		_tell("mice", {"t": s.t, "is": full})
	var bad := ""
	if s.ph == Sim.Ph.FIGHT and game.net.silence() < 0.5 and not game._replaying:
		if game.gallery.out and not game.mouse.body:
			bad = "I have fizzled and get no mouse"
		elif game.gallery.out and not now.has(game.me):
			bad = "the host doesn't know my mouse"
		for c in now:
			var p: Dictionary = game._player(c)
			if p.is_empty() or p.bot or s.tanks.any(func(q): return q.c == c and q.alive):
				bad = "tank %d has a mouse, and is %s" % [c, "not there" if p.is_empty() else "a bot" if p.bot else "still fighting"]
	no_mouse = no_mouse + dt if bad else 0.0
	if no_mouse > 2.5:
		_tell("wrong", {"why": "%s, for 2.5 s in round %d" % [bad, s.round]})
		no_mouse = -INF


func _note_living() -> void:
	var s: Dictionary = game.snap
	if not s.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT, Sim.Ph.OVER]:  # a guest often hears of the last one together with the end of the round
		return
	var now: Array = s.tanks.map(func(p): return [int(p.c), p.alive, int(p.max)])
	now.sort()
	if now != living:
		living = now
		_tell("living", {"t": s.t, "is": now})


## Where my mouse runs: to the nearest cheese.
func _way_to_cheese() -> Vector2:
	var best := Vector2.INF
	for at: Vector2 in game.mouse.left(game.snap.get("cheeses", [])):
		if game.mouse.body.pos.distance_to(at) < game.mouse.body.pos.distance_to(best):
			best = at
	return best


## Where to drive for the goal of this map, or INF.
func _way_to_goal(at: Vector2) -> Vector2:
	var g: Array = game.snap.get("goal", [])
	if not g or Maps.LIST[game.snap.map].win.kind in ["bells", "paint", "pinata"]:  # those are for shooting at
		return Vector2.INF
	for d in g[6] if Maps.LIST[game.snap.map].win.has("spots") else []:
		for i in Maps.LIST[game.snap.map].win.spots.size():
			if d[0] == game.me and d[3] >> i & 1:
				return Maps.LIST[game.snap.map].win.spots[i]
	if Maps.LIST[game.snap.map].win.kind == "trophy" and g[2] == game.me + 1:
		for d in g[6]:
			if d[0] == game.me:
				return Maps.corners(game.snap.map)[d[2]]
	return Vector2(g[0], g[1])


## Every round is on a stage that otherwise only a deciding round has.
func _finales() -> void:
	var sim: Sim = game.sim
	if sim.ph == Sim.Ph.FIGHT or sim.ph == Sim.Ph.COUNT or (sim.map_bag and Maps.LIST[sim.map_bag[0]].has("finale")):
		return
	var fit := range(Maps.LIST.size()).filter(func(m): return Maps.LIST[m].has("finale") and m != sim.map and (sim.tanks.size() != 3 or not Maps.trio(m).is_empty()))
	if fit:
		sim.map_bag.push_front(fit.pick_random())


## What others say, once it can be read here.
func _note_words() -> void:
	var now := {}
	for from: Dictionary in [game.overlay.bubbles, game.ui.talk.said]:
		for c in from:
			now[c] = minf(now.get(c, INF), from[c].t)
	for c in now:
		if c != game.me and now[c] < words.get(c, INF):
			_tell("reads", {"of": game._player(c).get("name", "")})
	words = now


## Presses a button like somebody with a mouse: only one that can be seen and works. `row`: the name that stands next to it.
func _press_button(where: Node, text: String, row: String) -> void:
	for b: Button in where.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.disabled \
				and (not row or b.get_parent().find_children("*", "Label", true, false).any(func(l): return l.text == row)):
			b.pressed.emit()
			return
	var seen := where.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree()).map(func(b): return b.text)
	_tell("wrong", {"why": "no button '%s' for '%s', only %s" % [text, row, seen]})


## Which walls and doors are gone or down, and whether they are drawn like that.
func _watch_walls(dt: float) -> void:
	var s: Dictionary = game.snap
	if walls != [s.map, s.broken]:
		if walls and walls[0] == s.map:
			moved_at = s.t
		walls = [s.map, s.broken]
		_tell("walls", {"t": s.t, "map": Maps.LIST[s.map].name, "gone": s.broken})
	var same: bool = game.net.silence() > 0.5 or game.podium != null or game._replaying or game.arena.get("_broken") == s.broken | game._mine
	undrawn = 0.0 if same else undrawn + dt
	if undrawn > 1.5:
		undrawn = -INF
		_tell("wrong", {"why": "walls %s are drawn on %s, but %d are gone" % [game.arena.get("_broken"), Maps.LIST[s.map].name, s.broken]})


func _note_events(s: Dictionary) -> void:
	var first := not joined  # the game takes what is in its first update as seen, and shows none of it
	joined = true
	for e in s.events:
		if e[0] > noted and e[4] == game.me and e[1] in [Sim.Ev.FALL, Sim.Ev.SWAP]:
			hit_at = s.t
		if not events.has(e[0]) and e[1] in Sim.VITAL:
			events[e[0]] = true
			_tell("event", {"id": e[0], "kind": Sim.Ev.keys()[e[1]], "t": s.t, "a": e[4], "b": e[5], "c": e[6]})
			if e[1] == Sim.Ev.DIE and not first and game.get("knocks") and e[0] <= game._seen:  # what it is shown as
				_tell("cause", {"id": e[0], "why": game.knocks.why(e[4])})
	for e in s.events:
		noted = maxi(noted, e[0])


## My own tank: is it there, where the host says, and does it do what I press.
func _watch_my_tank(dt: float) -> void:
	var s: Dictionary = game.snap
	var bad := ""
	var mine := {}
	for p in s.tanks:
		if p.c == game.me:
			mine = p
		if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.hp)):
			bad = "a tank is nowhere: %s" % p
	if game._player(game.me).is_empty():
		bad = "I have no tank in the roster (colour %d)" % game.me
	elif mine.is_empty():
		bad = "my tank is missing from the updates (colour %d)" % game.me
	elif not game.podium and not game._replaying:
		if mine.alive and not game.tanks.has(game.me):
			bad = "my tank is not drawn"
		elif mine.alive and game.mode == "guest" and not game.pred and game.get("_still") in [null, 0]:  # not while the host's match is paused
			bad = "nothing drives my tank"
		elif s.tanks.any(func(p): return not p.alive and game.tanks.has(p.c)) and s.ph == Sim.Ph.FIGHT:
			bad = "a fizzled tank is still drawn"
	lost_for = lost_for + dt if bad and bad == lost else 0.0
	lost = bad
	if lost_for > 1.0:
		_tell("wrong", {"why": "%s, for a second in %s, round %d" % [bad, Sim.Ph.keys()[s.ph], s.round]})
		lost_for = -INF
	if game.mode != "guest" or mine.is_empty() or s.ph != Sim.Ph.FIGHT:
		game.fix = 0.0
		return
	# What moves a tank so that no guest can know it in time: a hit, a throw without damage such as Personal Space, a fall, swapped
	# places, and a line that was silent.
	if mine.hp < hp.get("hp", 0.0) or Vector2(mine.vx, mine.vy).length() > THROWN:
		hit_at = maxi(hit_at, s.t)
	if s.t - heard_t > 400:
		hit_at = s.t + 500
	heard_t = s.t
	hp = mine
	if game.pred and flying != (game.pred.air > 0.0):
		flying = not flying
		hops += int(flying)
		if not flying:
			landed_at = s.t
	if game.fix > 40.0 and (flying or s.t - landed_at < 300):  # my hop went somewhere else than I saw
		_tell("hop_off", {"by": roundi(game.fix), "x": roundi(mine.x), "y": roundi(mine.y), "air": snappedf(mine.air, 0.01), "here": snappedf(game.pred.air, 0.01) if game.pred else -1.0, "hit": s.t - hit_at < 400,
			"walls": s.t - moved_at < 700, "map": Maps.LIST[s.map].name, "round": s.round, "twist": s.twist, "rules": _roster().rules, "cards": game._player(game.me).get("cards", []).map(_card), "quiet": roundi(game.net.silence() * 1000.0)})
	if game.fix > 0.0:
		fixes.append([game.fix, s.t - hit_at < 400, s.t - moved_at < 700])
		if game.fix > 25.0 and big.size() < 40:  # where and how, to find out why
			big.append([s.t, roundi(game.fix), roundi(mine.x), roundi(mine.y), roundi(mine.vx), roundi(mine.vy), snappedf(mine.air, 0.01), int(s.t - hit_at < 400), roundi(game.net.silence() * 1000.0)])
		game.fix = 0.0


## How well my tank did what I pressed, at the end of a round.
func _sum_up() -> void:
	if phase and phase[1] == Sim.Ph.FIGHT:
		if hops:
			_tell("hops", {"n": hops})
		if game.get("mouse") and game.mouse.ever + game.mouse.bites > 0:
			_tell("cheese", {"seen": game.mouse.bites, "counted": game.mouse.ever})
	hops = 0
	if phase.is_empty() or phase[1] != Sim.Ph.FIGHT or fixes.is_empty():
		return
	var all := fixes.map(func(f): return f[0])
	all.sort()
	var jumps := fixes.filter(func(f): return f[0] > 40.0 and not f[1] and not f[2]).size()  # nothing explains it
	_tell("feel", {"round": phase[2], "map": Maps.LIST[game.snap.map].name, "updates": all.size(), "most_under": snappedf(all[all.size() * 9 / 10], 0.1), "worst": snappedf(all[-1], 0.1), "jumps": jumps,
		"by_walls": fixes.filter(func(f): return f[0] > 40.0 and not f[1] and f[2]).map(func(f): return snappedf(f[0], 0.1)),
		"ping": roundi(game.ping), "delay": roundi(game._delay), "rules": _roster().rules, "cards": game._player(game.me).get("cards", []).map(_card)})
	if big.size() > 7:
		_tell("big", {"map": Maps.LIST[game.snap.map].name, "round": phase[2], "t_fix_x_y_vx_vy_air_hit_quiet": big})
	fixes.clear()
	big = []


# --- playing ---

func _play(dt: float) -> void:
	var s: Dictionary = game.snap
	act -= dt
	if s.ph == Sim.Ph.DRAFT:
		_pick(dt)
		if act < 0.0:
			act = randf_range(0.8, 2.0)
			_say_something()
		_hold(Vector2.ZERO)
		return
	if s.ph == Sim.Ph.WIN:
		if act < 0.0:
			act = randf_range(0.8, 2.0)
			_say_something()
		_hold(Vector2.ZERO)
		return
	if ward_for > 0.0:
		ward_for -= dt
		if ward_for <= 0.0:
			_ward_key(false)
	turn -= dt
	if turn < 0.0:
		turn = randf_range(0.3, 1.4)
		drive = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2.ZERO].pick_random()
		after = randf() < 0.7
	var here: Array = s.tanks.filter(func(p): return p.c == game.me)
	var to := _way_to_goal(Vector2(here[0].x, here[0].y)) if after and here else Vector2.INF
	var from := Vector2(here[0].x, here[0].y) if here else Vector2.ZERO
	if after and here and here[0].alive and not Modes.rescue(game.roster.mode).is_empty():  # to the hat of a friend who has fizzled
		for p in s.tanks:
			if not p.alive and p.c != game.me and (Modes.boss_mode(game.roster.mode) and game.me != game.roster.boss and p.c != game.roster.boss or Modes.mates(game.roster.mode, p.c, game.me)):
				to = Vector2(p.x, p.y)
	if game.get("mouse") and game.mouse.body:
		from = game.mouse.body.pos
		to = _way_to_cheese() if after or OS.get_environment("TREADFUL_MICE") else Vector2.INF
	if to != Vector2.INF:
		var way := from.direction_to(to)
		_hold(way.snapped(Vector2.ONE) if not sticks else way)
	else:
		_hold(drive)
	_aim()
	if act < 0.0 and s.ph != Sim.Ph.COUNT:
		act = randf_range(0.15, 0.6)
		var what := randf()
		if what < 0.6: _click(MOUSE_BUTTON_LEFT, JOY_BUTTON_RIGHT_SHOULDER)
		elif what < 0.68 and not sticks and ward_for <= 0.0:  # some wards are held
			ward_for = randf_range(0.3, 1.9)
			_ward_key(true)
		elif what < 0.75: _click(MOUSE_BUTTON_RIGHT, JOY_BUTTON_LEFT_SHOULDER)
		elif what < 0.97: game._hop()
		else: _say_something()


## Quick chat: a phrase that fits, a face on a card somebody picked, or a mark.
func _say_something() -> void:
	var s: Dictionary = game.snap
	var picked: Array = game.roster.players.filter(func(p): return p.pick >= 0)
	if s.ph == Sim.Ph.DRAFT and picked and randf() < 0.5:
		game.ui.said.emit(_chat().FACE + randi() % _chat().FACES.size(), Vector2i(picked.pick_random().c, 0))
	elif s.ph == Sim.Ph.FIGHT and randf() < 0.4:
		game._mark()
	else:
		game.ui.said.emit(_chat().at(_chat().wheel(s.ph, false).pick_random()), Vector2i.ZERO)


func _pick(dt: float) -> void:
	var p: Dictionary = game._player(game.me)
	wait -= dt
	if wait > 0.0 or p.is_empty() or game.net.silence() > 1.0:
		return
	if dawdles and p.pick < 0:
		return
	if p.pick >= 0:
		if choice >= 0 and choice != p.pick:
			_tell("wrong", {"why": "picked card %d in round %d but got %d" % [choice, game.snap.round, p.pick]})
			choice = p.pick
		if reads:
			if game.ui.more_button.visible:
				game.ui.draft.say_more()
				_tell("more", {"round": game.snap.round})
		elif game.ui.more_button.visible and randf() < 0.15:  # some read slowly, and press Ready a while later
			game.ui.draft.say_more()
			wait = randf_range(1.0, 6.0)
		elif game.ui.ready_button.visible:
			game.ui.draft.say_ready()
	elif choice < 0 and p.offer:
		choice = randi() % p.offer.size()
		var outs: int = p.get("outs", 0)
		if outs and OS.get_environment("TREADFUL_OUTS") and randf() < 0.75:  # throws a house rule out
			choice = p.offer.size() - 1 - randi() % outs
		game.ui.card_picked.emit(choice)
	elif wait < -12.0 and p.offer:
		_tell("wrong", {"why": "picked card %d in round %d, and the host never heard" % [choice, game.snap.round]})
		wait = INF


func _hold(v: Vector2) -> void:
	if sticks:
		_axis(JOY_AXIS_LEFT_X, v.x)
		_axis(JOY_AXIS_LEFT_Y, v.y)
		return
	for k in [[KEY_W, v.y < -0.1], [KEY_S, v.y > 0.1], [KEY_A, v.x < -0.1], [KEY_D, v.x > 0.1]]:
		if Input.is_physical_key_pressed(k[0]) == k[1]:
			continue
		var e := InputEventKey.new()
		e.physical_keycode = k[0]
		e.pressed = k[1]
		Input.parse_input_event(e)


func _ward_key(down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_SPACE
	e.pressed = down
	Input.parse_input_event(e)


func _axis(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)


## At the nearest other tank, a little off.
func _aim() -> void:
	var at := Vector2.INF
	var to := Vector2.INF
	for p in game.snap.tanks:
		if p.c == game.me:
			at = Vector2(p.x, p.y)
	for p in game.snap.tanks:
		if p.c != game.me and p.alive and at.distance_to(Vector2(p.x, p.y)) < at.distance_to(to):
			to = Vector2(p.x, p.y)
	if at == Vector2.INF or to == Vector2.INF:
		return
	var bells := Maps.solids(game.snap.map, game.snap.broken, 0.0).filter(func(w): return w.bell or w.get("keg"))
	if game.snap.get("goal", []) and Maps.LIST[game.snap.map].win.kind == "bells" and after:
		to = Maps.every_solid(game.snap.map)[game.snap.goal[3]].a
	elif game.snap.get("goal", []) and Maps.LIST[game.snap.map].win.kind == "pinata" and after:
		to = Maps.every_solid(game.snap.map)[Maps.LIST[game.snap.map].win.piece].middle()
	elif game.snap.get("goal", []) and Maps.LIST[game.snap.map].win.kind == "paint" and after:
		for d in game.snap.goal[6]:
			var bumpers: Array = Maps.LIST[game.snap.map].win.bumpers
			for i in bumpers.size() if d[0] == game.me else 0:
				var bumper: Vector2 = Maps.every_solid(game.snap.map)[bumpers[i]].a
				if not d[3] >> i & 1 and (at.distance_to(bumper) < at.distance_to(to) or i == 0):
					to = bumper
	elif bells and fmod(since, 3.0) < 1.2:
		to = bells[int(since / 3.0) % bells.size()].a
	if sticks:
		var way := at.direction_to(to).rotated(randf_range(-0.1, 0.1))
		_axis(JOY_AXIS_RIGHT_X, way.x)
		_axis(JOY_AXIS_RIGHT_Y, way.y)
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		var e := InputEventMouseMotion.new()
		e.position = cam.unproject_position(Shapes.at(to.x, to.y, 1.0))
		e.global_position = e.position
		Input.parse_input_event(e)


func _click(mouse: MouseButton, button: JoyButton) -> void:
	for down in [true, false]:
		if sticks:
			var e := InputEventJoypadButton.new()
			e.button_index = button
			e.pressed = down
			Input.parse_input_event(e)
		else:  # not a real click, which could land on a button
			if down:
				game._press("_shots" if mouse == MOUSE_BUTTON_LEFT else "_wards")


## The host makes sure that no round takes long.
func _hurry(dt: float) -> void:
	var sim: Sim = game.sim
	hurried -= dt
	if OS.get_environment("TREADFUL_WAGONS"):  # trains as long as they get
		for p in sim.tanks:
			while p.alive and p.s.train and p.track and p.wagons.size() < p.s.wagons:
				p.wagons.append(20.0)
	if OS.get_environment("TREADFUL_MICE") and sim.ph == Sim.Ph.FIGHT and sim.clock < 45.0:  # one fizzles early, and has time to come back
		var up := sim.tanks.filter(func(p): return p.alive)
		if sim.clock > 3.0 and up.size() == sim.tanks.size() and up.size() > 2 and hurried <= 0.0 and sim.bites.is_empty():
			var people := up.filter(func(p): return not p.bot and p.c != sim.boss)
			if people:
				sim._hurt(people.pick_random(), 9999.0, null)
			hurried = 0.6
		return
	if sim.ph != Sim.Ph.FIGHT or sim.clock < (GOAL_FOR if sim.get("goal") else FIGHT_FOR) or hurried > 0.0:
		return
	hurried = 0.6
	var alive := sim.tanks.filter(func(p): return p.alive)
	if Modes.hat_mode(sim.mode) and sim.clock > FIGHT_FOR + 5.0:
		sim.tanks.pick_random().worn = Modes.HAT.hold
	elif Modes.LIST[sim.mode].id == "ball" and sim.clock > FIGHT_FOR + 3.0:
		load("res://tests/party_ball.gd").drop(sim)
	elif alive.size() > 1:
		var rest := alive.filter(func(p): return p.c != ahead and not Modes.mates(sim.mode, p.c, ahead)) if ahead >= 0 else []
		var who: Sim.Tank = (rest if rest else alive).pick_random()
		var others := alive.filter(func(p): return p != who)
		sim._hurt(who, 9999.0, others.pick_random())
