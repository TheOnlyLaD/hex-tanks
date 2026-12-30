extends Node
## Ties everything together: controls, the simulation or the network, smoothing, replays and the pieces that draw.

const NOBODY := -2  ## Instead of who fizzled, when a round ends because a goal was reached.
const GOALS_DONE := {"trophy": "Trophy home!", "ring": "Ring held!", "gems": "Last gem!", "bells": "Last bell!", "paint": "Painted!", "tour": "Been everywhere!", "race": "Finish line!", "pinata": "Pinata popped!"}
const COUNTED: Array[String] = ["gems", "bells", "paint", "tour", "race", "pinata"]  ## Goals whose points stand over the tanks.
const ALWAYS_SAID: Array[Sim.Ev] = [Sim.Ev.DIE, Sim.Ev.HAT, Sim.Ev.GOAL, Sim.Ev.SPARE, Sim.Ev.RESCUE, Sim.Ev.BACK, Sim.Ev.SPLASH, Sim.Ev.BOUNTY, Sim.Ev.HUNT, Sim.Ev.BOSS]  ## Words that everyone should read, see Overlay.note()
const HURRY := 3.0           ## How fast the bots finish a round once the only person in it is out,
const HURRY_AFTER := 1.2     ## this many seconds after that.
const CLOCK_JUMP := 250.0    ## When a guest's idea of the host's clock is further off than this many ms, it jumps. Else it runs a little faster or slower.
const HERE := [90.0, 360.0]  ## How near an enemy's bolt has to be to show where it is for the guest's own tank: wholly, and at all.
const HOP_KEEPS := 150.0     ## A guest's hop pressed up to this many ms too early still happens, as soon as it can.
const PATIENT := 5.0         ## Seconds of silence after which a guest reads what is going on,
const LONG_GONE := 20.0      ## and after which they can host the match themselves.
const COME_BACK := 1800.0    ## How many seconds the way back to a friend's match waits for the friend to open it again.
const BREATH := 2.0          ## Seconds between the return of a friend and the moment a paused fight goes on.
const STILL := 6             ## This many updates without any news mean that the host's match is paused.
const DELAY := [80.0, 280.0] ## Guests see the game this many ms late, so packets can arrive out of step and still look smooth. More on a shaky connection.
const CLEAR_MOST := 30.0     ## How far at most another tank is drawn from where it was, to keep it out of a moving wall.

var mode := "menu"           # menu, host, guest or solo
var sim: Sim
var net := Net.new()
var nearby := Nearby.new()
var snap := {}               # newest snapshot
var roster := {}
var me := -1                 # my colour slot
var history: Array[Dictionary] = []
var _early: Array[Dictionary] = []  # guest: bolts that arrived before the snapshot they belong to
var pred: Sim.Tank           # a guest's own tank, moved at once instead of waiting for the host
var sent: Array[Dictionary] = []  # a guest's latest controls, to play again on top of what the host says
var pred_t := 0.0            # the host's clock, in ms, at the moment pred is at
var host_t := -1.0           # a guest's steady idea of the host's clock, in ms, at the moment anything pressed now gets there. See _keep_clock()
var slip := Vector2.ZERO     # how far the drawn tank still is from pred, fading out
var fix := 0.0               # size of the last correction, for tests
var ping := 0.0              # ms there and back

var camera := CameraRig.new()
var spells := SpellsView.new()
var party := PartyView.new()
var boss_view := BossView.new()
var team_view := TeamView.new()
var ball_view := BallView.new()
var ball_ahead := BallAhead.new()
var goal_view := GoalView.new()
var overlay := Overlay.new()
var show := BossShow.new(camera, spells)
var moves := ClassShow.new(camera, spells)
var knocks := KnockShow.new(camera, spells)
var pieces := MapShow.new(camera, spells)
var goals := GoalShow.new(camera, spells)
var firsts := StarterShow.new(camera, spells)
var crowd := Crowd.new()
var gallery := Gallery.new()   # what the fizzled throw in, and their crosshair
var mouse := MouseRun.new()    # what I drive once I have fizzled
var mice_view := MiceView.new()
var banner := NetBanner.new()
var arena: Node3D            # from arenas/, sound from audio/, ui from ui/
var audio: Node
var ui: CanvasLayer
var stand_ins := {}          # colour slot * 4 + which mirror -> TankView of a double
var tanks := {}              # colour slot -> TankView
var title: TitleStage        # the scene behind the title, only while the title shows
var podium: Podium           # the winners' podium, only while the awards show
var story: Story             # the solo adventure's intro or ending, only while it plays

var _acc := 0.0
var _seq := 0
var _press_t := 0.0        # when cast or ward was last pressed, by the clock that everything on this screen goes by
var rink := Rink.new()     # ice from an Ice Cream Truck, as this computer knows it
const FLIERS := {Sim.Flying.WAGON: "wagon rocket", Sim.Flying.TORPEDO: "torpedo", Sim.Flying.CUCKOO: "cuckoo", Sim.Flying.PAST: "past", Sim.Flying.SHADE: "shade"}  ## The looks of what flies, for BoltLooks.add_flying().
var _tracks := {}          # colour slot -> the Track of a Little Train, as it is seen here
var _headed := {}          # colour and kind of what flies -> which way the last one went
var _tracks_of := false    # and whether those are from a replay
var _shots := 0
var _wards := 0
var _hops := 0
var _taunts := 0
var _taunt_kind := 0
var _spot := Vector2i.ZERO   # what a mark or a face is about, see Chat
var _pick := -1
var _pick_round := -1
var _up := false            # guest: ready for the next match, in the lobby or on the awards
var _send_t := 0.0
var _roster_t := 0.0
var _roster_text := ""
var _room := ""             # guest: what the player typed to get in
var _carry := {}            # host: a saved match about to be opened again, see CarryOn
var _held := false           # host: the match waits, because every friend went quiet at once
var _gone := []              # host: the names of those friends
var _go_t := 0.0             # host: seconds until it goes on, once somebody is back
var _still := 0              # guest: how many updates in a row were the same, which means that the host's match waits
var _copied := false         # guest: this round or card pick is on file, see CarryOn.save_copy()
var _began := 0              # guest: when it began, by the host's clock
var _look_t := 0.0
var _look_sent: Array = []
var _looks := {}             # guest: colour slot -> look and mark, from the host
var _seen := 0
var _clock_off := INF
var _lead := INF             # guest: what to add to my clock for the host's at the moment that something I send now gets there
var _warded := -INF          # guest: when I last raised my shield, by my own clock
var _late := 0.0             # how unevenly snapshots have been arriving lately, in ms
var _delay := 95.0
var _go := [-INF, INF]       # guest: between which moments, by the host's clock, the round starts. Every update narrows it down
var _doubt := false          # the last update put my tank somewhere else entirely
var _slips := {}             # the same as `slip` for each of my doubles, by its mirror
var _near_t := -1            # of which update these are, see _bring_near()
var _near_n := 0
var _newest := {}            # bolt -> where it is in the newest update
var _was := {}               # and in the one before
var _touching := {}          # guest: bolt that reached my tank -> [when by the host's clock, where from its middle]
var _free := {}              # and how far it can fly before it meets a wall
var _through := {}           # guest: colour -> [cards, whether bolts fly on through tanks with them]
var _fizz := {}              # guest: kegs that are about to blow up, and 255 for a quake -> when, by the host's clock
var _flew := [-1, Vector2.ZERO]  # my last hop: its number, and how fast it flies
var _trade := 0               # whether my last hop swapped places with a double: 1 no, 2 yes. The host does the same, see Sim.stand_in()
var _lean := 0                # by which side it leaves a box, see _side_at()
var _hop_move := Vector2.ZERO  # and which way
var _hop_t := -INF           # when I pressed hop, until it happens
var _swap_t := -INF          # when I last hopped to swap places with a double, which does just that
var _dig_t := 0.0            # seconds my bulldozer has pushed against a wall
var _rise := {}              # guest: doors that a bell is about to move -> when, by the host's clock (mine can be behind by a pause), and whether they come up
var _dug := {}               # walls it got through that the host hasn't confirmed yet -> when
var _mine := 0               # all the walls it got through this round, as bits
var _sent_move := Vector2.ZERO
var _sent_presses := 0
var _twice := false          # what was just pressed goes out again right away, in case that packet gets lost
var _over_at := -1.0
var _view_t := 0.0           # the game clock of the moment on screen, in ms
var _kill := {}
var _replay_seen := 0
var _replaying := false
var _ahead := 0.0            # how much later than the other tanks the map's moving pieces are drawn, in ms
var _now := 0.0              # ms since start, not counting pauses
var _paused := 0.0           # ms spent paused
var _stick_aim := false
var _aim := 0.0
var _far := 0.0          # how far away the mouse pointer is, in arena units. 0 with a controller
var _out := 0.0              # seconds since I fizzled, in a game against bots
var _broke := -1             # the last round in which a flimsy wall was pointed out
var _quest_turn := -1        # the last step of the adventure that is on screen
var _hearts := 0
var _pulled := {}            # trigger axis -> held down
var _hp := 0.0               # my health last frame, to feel hits
var _felt := {}              # colour slot -> [health, speed] last frame, to show hits on every tank


func _ready() -> void:
	randomize()
	arena = _piece("res://arenas/arena_view.gd", Node3D)
	audio = _piece("res://audio/game_audio.gd", Node)
	add_child(spells)
	add_child(party)
	add_child(boss_view)
	add_child(team_view)
	add_child(ball_view)
	add_child(goal_view)
	add_child(camera)
	add_child(show)
	add_child(gallery)
	add_child(mice_view)
	add_child(crowd)
	gallery.landed.connect(_bonked)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	layer.add_child(overlay)
	overlay.camera = camera
	var top := CanvasLayer.new()
	top.layer = 60
	add_child(top)
	top.add_child(banner)
	add_child(net)
	ui = _piece("res://ui/ui.tscn", CanvasLayer)
	ui.options.restyled.connect(_restyle)
	_connect_ui()
	ui.menu.hide_name()
	if ui.get("options"):
		ui.options.changed.connect(_set_bots)
	if DisplayServer.get_name() != "headless":  # not in tests
		var newest := Newest.new()
		add_child(newest)
		newest.found.connect(_on_newer)
		newest.look()
	net.opened.connect(_on_opened)
	net.status_changed.connect(_on_net_status)
	net.stuck.connect(func(text): if snap.get("ph", 0) != Sim.Ph.LOBBY: banner.say(text.get_slice(". ", 0) + "."))  # the lobby shows all of it
	net.about = _about_game
	nearby.changed.connect(ui.show_nearby)
	ui.nearby = nearby
	if DisplayServer.get_name() == "headless":  # tests run side by side and shouldn't find each other
		nearby.local = false
	add_child(nearby)
	firsts.say = func(at: Vector3, words: String, whose: int):
		if whose == me and not _replaying: overlay.note(at, words, Color("9be37a"))
	net.failed.connect(func(m):
		_to_menu("")
		ui.join.open()
		ui.join.tell(m))
	net.lost.connect(_on_lost)
	net.waiting.connect(func(): _call(ui, "set_busy", ["The game isn't open yet. Stay here, and you're in as soon as it is. If the host has a new address, go back and paste it."]))
	net.went_quiet.connect(func(id): if sim: sim.set_away(id); _hold_if_alone())
	net.left.connect(func(id): if sim: sim.remove(id); _hold_if_alone())
	net.controls.connect(_on_controls)
	net.bolts.connect(func(m): if mode == "guest": _more_bolts(m))
	net.snapshot.connect(_on_snapshot)
	net.roster.connect(_on_roster)
	net.look.connect(_on_look)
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


## Another art style: tanks and bolts are made again on the next frame. The arena notices by itself.
func _restyle() -> void:
	goal_view.restyle()
	_drop_tanks()
	spells.queue_free()
	spells = SpellsView.new()
	add_child(spells)
	party.queue_free()
	party = PartyView.new()
	add_child(party)
	show.spells = spells
	moves.spells = spells
	knocks.spells = spells
	pieces.spells = spells
	goals.spells = spells
	firsts.spells = spells
	if story:
		story.restyle(spells)
		return
	if title:
		title.free()
		_show_title()
	if podium:
		_start_podium()
		podium.skip()
	elif mode != "menu" and snap and roster:
		_draw_game(0.0)  # at once, because nothing is drawn while the game is paused


func _connect_ui() -> void:
	var on := {
		"host_pressed": _host, "back_pressed": _go_back, "take_over_pressed": _take_over, "play_on_pressed": func(): _go_on(), "join_pressed": _join, "practice_pressed": _practice, "alone_pressed": _alone, "learn_pressed": _learn, "leave_pressed": func(): _to_menu(""),
		"start_pressed": func(): if sim and mode != "guest" and not sim is QuestSim and (sim.tanks.size() > 1 or Modes.seats(sim.mode) > 2): _start(),
		"ready_pressed": func(): _up = not _up, "remove_player_pressed": _remove_player,
		"add_bot_pressed": _add_bot, "remove_bot_pressed": _remove_bot,
		"mode_changed": func(n): if sim and mode != "guest": sim.set_mode(n),
		"custom_changed": func(c): if sim and mode != "guest": sim.set_custom(c),
		"mix_pressed": func(): if sim and mode != "guest": Modes.mix(sim),
		"keep_pressed": func(): if sim and mode != "guest": sim.keep_playing(),
		"lobby_pressed": func(): if sim and mode != "guest": sim.to_lobby(),
		"length_changed": func(n): if sim: sim.set_length(n),
		"card_picked": _choose, "quit_pressed": func(): get_tree().quit(),
		"quest_pressed": _quest, "quest_again": func(): _quest(sim.you.asked, true),
		"quest_chosen": func(k): if sim is QuestSim: sim.pick(k),
		"quest_reroll": func(): if sim is QuestSim: sim.reroll(),
		"router_pressed": func(): net.ask_again(),
		"address_typed": func(a): net.by_hand = a,
		"cancel_pressed": func(): net.close(); _call(ui, "set_busy", [""]),
		"said": _speak,
		"ui_sound": func(kind): _call(audio, "ui", [kind]),
	}
	ui.talk.crowd = func(): return overlay.bars.map(func(b): return camera.unproject_position(b.at))
	for s in on:
		if ui.has_signal(s):
			ui.connect(s, on[s])


# --- starting and leaving ---

func _reset(new_mode: String) -> void:
	nearby.stop()
	_end_story()
	ui.record.reset()
	mode = new_mode
	snap = {}
	roster = {}
	me = -1
	history.clear()
	_early.clear()
	rink.clear()
	_press_t = 0.0
	pred = null
	sent.clear()
	_shots = 0; _wards = 0; _hops = 0; _taunts = 0; _sent_presses = 0  # a new tank would do everything pressed in the last game
	_doubt = false
	_lead = INF
	_swap_t = -INF
	_hop_t = -INF
	_forget_dug()
	slip = Vector2.ZERO
	ping = 0.0
	_late = 0.0
	banner.clear()
	_seen = 0
	_clock_off = INF
	host_t = -1.0
	_warded = -INF
	_pick = -1
	_pick_round = -1
	_up = false
	_roster_text = ""
	_held = false
	_still = 0
	_copied = false
	_began = 0
	_look_sent = []
	_looks = {}
	_over_at = -1.0
	_kill = {}
	_felt.clear()
	gallery.new_game()
	mouse.new_game()
	mice_view.clear()
	_quest_turn = -1
	_call(ui, "show_quest", [{}])
	_call(audio, "place", [""])
	_set_replay(false)
	spells.clear()
	party.clear()
	overlay.notes.clear()
	overlay.bubbles.clear()
	overlay.marks.clear()
	overlay.bars.clear()
	overlay.saves.clear()
	overlay.mice.clear()
	overlay.points.clear()
	overlay.aim = PackedVector3Array()
	overlay.hint = ""
	overlay.corner = "Version %d.%d" % [Net.VERSION, Net.BUILD] if mode == "menu" else ""
	if title:
		remove_child(title)  # at once, or it takes the camera back this frame
		title.queue_free()
		title = null
	_end_podium()
	camera.let_go()
	camera.reset_follow()
	camera.look_wide()


func _to_menu(message: String) -> void:
	net.close()
	_reset("menu")
	sim = null
	_drop_tanks()
	_call(arena, "clear")
	_show_title()
	if ui.get("quest_saved") != null:
		var run := Quest.saved()
		ui.quest_saved = {"chapter": run.chapter, "hearts": run.hearts, "max_hearts": run.max_hearts, "level": run.level} if run else {}
	_call(ui, "show_menu", [message if message else _about_unfinished()])
	ui.show_way_back(_way_back(), _host_theirs())
	nearby.start()


## Whoever gets a new version in the middle of a match can't go on with it there, and should know that before, or at least after.
func _about_unfinished() -> String:
	if CarryOn.outdated():
		return "Your unfinished match was played in another version of the game, and only that one can go on with it."
	if int(ui.newer) > Net.VERSION and CarryOn.saved_match():
		return "Finish your match before you get version %s, which can't go on with it." % ui.newer
	return ""


func _on_newer(version: String) -> void:
	ui.show_newer(version)
	if mode == "menu" and not ui.menu.busy() and not ui.menu._note.visible:
		ui.menu.set_message(_about_unfinished())


func _show_title() -> void:
	title = TitleStage.new(camera, spells)
	title.sound.connect(func(kind): _call(audio, "ui", [kind]))
	add_child(title)


func _host(player_name: String) -> void:
	_call(ui, "set_busy", ["Opening a game..."])
	net.set_meta("name", player_name)
	_carry = {}
	net.host()


## Back to an unfinished match: the host's own, or a friend's.
func _go_back(player_name: String) -> void:
	var own := CarryOn.saved_match()
	var friend := CarryOn.saved_room()
	if own and own.at >= friend.get("at", 0.0):
		_call(ui, "set_busy", ["Opening your match again..."])
		net.set_meta("name", player_name)
		_carry = own
		net.host(own.key, own.match.tanks.map(func(p): return p.id), own.get("port", Net.PORT))
	elif friend:
		_join(player_name, friend.room, COME_BACK)


## What the title offers, if there is anything to go back to.
func _way_back() -> String:
	var own := CarryOn.saved_match()
	var friend := CarryOn.saved_room()
	if own and own.at >= friend.get("at", 0.0):
		return "Carry on your match"
	return "Back to %s's game" % friend.host if friend else ""


## What the title offers a guest whose host can't come back.
func _host_theirs() -> String:
	var own := CarryOn.saved_match()
	var copy := CarryOn.saved_copy()
	return "Host it myself" if copy and copy.at > own.get("at", 0.0) else ""


## Opens a friend's unfinished match on this computer. The others join with this one's address and get their tanks by name.
func _take_over() -> void:
	var copy := CarryOn.saved_copy()
	if copy.is_empty():
		return
	_to_menu("")  # the old game may still be open here
	_call(ui, "set_busy", ["Opening the match on your computer..."])
	_call(audio, "ui", ["new_host"])
	net.set_meta("name", ui.player_name)
	_carry = copy
	net.host()


## An unfinished match is kept until it is won or everyone is back in the lobby.
func _remember(was: int) -> void:
	if mode == "guest":
		net.in_match = snap.ph != Sim.Ph.LOBBY and snap.ph != Sim.Ph.WIN
		_copied = false
		_began = snap.t
		if not net.in_match:
			CarryOn.forget_copy()
	elif mode == "host":
		var won: bool = snap.ph == Sim.Ph.OVER and sim.scored() and sim.tanks.any(func(p): return p.wins >= sim.target + sim.extra)
		if snap.ph in [Sim.Ph.COUNT, Sim.Ph.DRAFT, Sim.Ph.OVER] and not won:
			if sim.tanks.any(func(p): return p.id != "me" and (p.away or not p.bot)):
				CarryOn.save_match(sim, net)
				CarryOn.forget_copy()  # if this was one, it goes on here now
		elif snap.ph == Sim.Ph.WIN or (snap.ph == Sim.Ph.LOBBY and was != -1):
			CarryOn.forget_match()


## `patience`: seconds to keep knocking.
func _join(player_name: String, address: String, patience := Net.JOIN_TIME) -> void:
	if Net.parse(address).is_empty():
		_call(ui, "show_menu", ["That is no address. The one the host sent you looks like 203.0.113.25:24642."])
		return
	var friend := Hosts.whose(address)
	_call(ui, "set_busy", ["Joining %s's game..." % friend if friend else "Joining..."])
	net.set_meta("name", player_name)
	_room = address
	net.join(address, patience)


## The same mode and length as in the last lobby.
func _as_usual(solo: bool) -> void:
	var was: Array = ui.usual_match(solo)
	sim.set_mode(was[0])
	sim.set_length(was[1])


func _practice(player_name: String) -> void:
	_alone(player_name)
	sim.start_match()


## A lobby without a network, to choose a mode and bots first.
func _alone(player_name: String) -> void:
	net.close()
	_reset("solo")
	sim = Sim.new()
	_as_usual(true)
	sim.gentle = ui.beginner()
	_set_bots()
	me = sim.add("me", player_name).c
	_add_bot()
	_add_bot()
	_call(ui, "set_session", [me, true, true])


## The practice round for new players, from lesson/.
func _learn(player_name: String) -> void:
	net.close()
	_reset("solo")
	var coach := LessonCoach.new(self, player_name)
	sim = coach.sim
	me = coach.sim.you.c
	_call(ui, "set_session", [me, true, true])
	add_child(coach)


## The solo adventure, from quest/. Goes on with the saved run unless a `fresh` one is asked for.
func _quest(player_name: String, fresh: bool) -> void:
	var run := {} if fresh else Quest.saved()
	if run:
		_start_quest(player_name, run)
	else:
		tell("intro", _start_quest.bind(player_name, {}))


func _start_quest(player_name: String, run: Dictionary) -> void:
	net.close()
	_reset("solo")
	var q := QuestSim.new()
	sim = q
	_set_bots()
	q.news.connect(func(what, facts): _call(ui.record, "quest", [what, facts]))
	q.begin(player_name, ui.options.bots, run, ui.quest_trouble, ui.record.count("quest_runs") > 0)
	me = q.you.c
	_call(ui, "set_session", [me, true, true])


## Brings up the right screen whenever the adventure moves on, and remembers how far it is.
func _follow_quest(q: QuestSim) -> void:
	if q.turn == _quest_turn:
		return
	var first := _quest_turn < 0
	_quest_turn = q.turn
	if q.run.hearts != _hearts and not first:
		_call(audio, "ui", ["quest_heal" if q.run.hearts > _hearts else "quest_heart"])
	_hearts = q.run.hearts
	if q.at in ["won", "lost"]:
		Quest.forget()
	elif q.at != "battle":  # leave in the middle of a battle, and it starts over
		Quest.save(q.run)
	_call(audio, "place", ["" if q.at == "battle" else "quest"])
	if q.at == "won":
		tell("ending", func(): _call(ui, "show_quest", [q.view()]))
	else:
		_call(ui, "show_quest", [q.view()])


func _on_opened() -> void:
	_reset("host" if net.hosting else "guest")
	if net.hosting:
		sim = Sim.new()
		_as_usual(false)
		sim.gallery = true
		sim.gentle = ui.beginner()
		_set_bots()
		if _carry:
			CarryOn.unpack(sim, _carry.match)
			_carry = {}
		me = (sim.find("me") if sim.find("me") else sim.add("me", net.get_meta("name"))).c
	else:
		sim = null
	_call(ui, "set_busy", [""])
	_call(ui, "set_session", [me, net.hosting])


## For friends who are looking for a game to join, see Nearby.
func _about_game() -> Dictionary:
	if mode != "host" or not sim or not sim.find("me"):
		return {}
	var people := sim.tanks.filter(func(p): return not p.bot or p.away).size()
	return {"name": sim.find("me").name, "players": people, "seats": Sim.MAX_PLAYERS, "full": people >= Sim.MAX_PLAYERS}


## Tells the host's lobby how friends can get in.
func _on_net_status() -> void:
	if mode == "host":
		_call(ui, "set_online", [net.status()])


## Bots take the empty seats of a mode that needs them.
func _start() -> void:
	while sim.tanks.size() < Modes.seats(sim.mode):
		_add_bot()
	sim.start_match()


func _add_bot() -> void:
	if not sim:
		return
	var free := Rivals.names().filter(func(n): return not sim.tanks.any(func(p): return p.name == n))
	sim.add("bot%d" % randi(), free.pick_random(), true)


## Bots are as good as the player set them. It works at once, also in the middle of a match.
func _set_bots() -> void:
	if sim and mode != "guest" and ui.get("options"):
		sim.skill = ui.options.bots


func _remove_bot(c: int) -> void:
	var p := sim.by_colour(c) if sim and mode != "guest" else null
	if p and p.bot and not p.away:  # someone whose connection dropped keeps their seat
		sim.remove(p.id)


## The host removes someone, from the lobby or in a match.
func _remove_player(c: int) -> void:
	var p := sim.by_colour(c) if sim and mode == "host" else null
	if p and p.id != "me":
		net.turn_away(p.id, Net.Kind.REMOVED)
		sim.kick(p.id)


func _on_controls(id: String, c: Dictionary) -> void:
	if mode != "host":
		return
	if not sim.find(id):
		for p in sim.tanks:  # back so fast after a crash that nobody had noticed they were gone
			if p.asked == Sim.clean_name(c.name) and net.quiet(p.id):
				sim.set_away(p.id)
		if not sim.add(id, c.name):
			net.turn_away(id)
			return
	sim.rename(id, c.name)
	sim.controls(id, c)


## Guest: in a match's first round nobody has points. After a rematch the news of that can come later than the round, and until then
## the music and the banner would go by how the last match ended.
func _from_zero() -> void:
	if mode == "guest" and snap.get("round", 0) == 1 and snap.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT]:
		for p in roster.get("players", []):
			p.wins = 0
			p.half = 0


func _on_roster(r: Dictionary) -> void:
	if mode != "guest" or r.stamp < roster.get("stamp", 0):
		return
	if r.you != me:
		me = r.you
		_call(ui, "set_session", [me, false])
	for p in r.players:
		p.merge(_looks.get(p.c, {"look": [], "mark": 0}), true)
	if roster.is_empty() and r.players:
		CarryOn.save_room(_room, r.players[0].name)
		Hosts.remember(r.players[0].name, _room, net.host_address())
	_who_changed(roster, r)
	roster = r
	_from_zero()
	if not _copied and snap and snap.ph in [Sim.Ph.COUNT, Sim.Ph.DRAFT] and r.stamp >= _began and r.players:  # not one from before this began
		_copied = true
		var own: Array = CarryOn.saved_match().get("match", {}).get("tanks", []).map(func(p): return p.name)
		own.sort()
		var here: Array = r.players.map(func(p): return p.name)
		here.sort()
		if own == here:  # my own match goes on over there
			CarryOn.forget_match()
		CarryOn.save_copy(CarryOn.saved_room().get("host", r.players[0].name), CarryOn.pack_copy(snap, r, me, ui.pointed_at))


func _on_snapshot(s: Dictionary) -> void:
	if mode != "guest":
		return
	if snap.is_empty() or s.t > snap.t:
		_still = 0
		_take(s)
	elif s.t == snap.t:
		_still += 1


# --- when the connection is gone ---

## Host: every friend went quiet at once. That is what it looks like when the host's own connection is gone, and with one friend
## there is nobody left to play with either. So the match waits, instead of letting bots play and pick cards for them.
func _hold_if_alone() -> void:
	if mode != "host" or _held or not sim.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT, Sim.Ph.OVER, Sim.Ph.DRAFT]:
		return
	if net.links.values().any(func(l): return l.away) and not sim.tanks.any(_here):
		_held = true
		_gone = sim.tanks.filter(func(p): return net.links.has(p.id)).map(func(p): return p.name)  # not those who left long ago
		_go_t = 0.0
		banner.hush()  # it may just have said that a bot drives for one of them
		_call(audio, "ui", ["line_lost"])


func _here(p: Sim.Tank) -> bool:
	return p.id != "me" and not p.bot


func _go_on() -> void:
	if _held:
		_held = false
		_call(audio, "ui", ["line_back"])


## Host: whether the match stands still this frame.
func _waits(dt: float) -> bool:
	if not _held:
		return false
	if sim.ph in [Sim.Ph.LOBBY, Sim.Ph.WIN]:
		_held = false
	elif sim.tanks.any(_here):
		_go_t += dt
		if _go_t >= (BREATH if sim.ph == Sim.Ph.FIGHT else 0.5):
			_go_on()
	else:
		_go_t = 0.0
	return _held


## Tells the player why nothing moves, and what they can do about it.
func _show_hold() -> void:
	var line := ""
	var view := {}
	if mode == "host" and _held:
		if _go_t > 0.0:
			line = "Somebody is back! The match goes on..."
		elif _gone.size() > 1:
			view = {"title": "Lost touch with everyone", "text": "All your friends went quiet at once, so it may be your internet connection. The match is paused, and all points and cards are safe. It goes on by itself when somebody is back."}
		else:
			view = {"title": "Lost touch with %s" % (_gone[0] if _gone else "your friend"), "text": "The match is paused, and all points and cards are safe. It goes on by itself when they are back."}
		if view:
			view.buttons = [["Play on with bots", "play_on_pressed"]]
	elif mode == "guest" and net.in_match and net.silence() > PATIENT:
		var host: String = CarryOn.saved_room().get("host", "The host")
		var late := net.silence() > LONG_GONE and not CarryOn.saved_copy().is_empty()
		view = {"title": "Lost touch with %s" % host, "text": "The match runs on their computer, and it isn't answering. Points and cards are saved. Stay here, and you're back in as soon as it answers." + _last_score()
			+ (" If they can't come back, you can host the rest of the match. Everyone else then joins with your address." if late else ""),
			"buttons": ([["Host it myself", "take_over_pressed"]] if late else []) + [["Main menu", "leave_pressed"]]}
	elif mode == "guest" and _still > STILL and net.silence() < 1.0:
		line = "The match is paused for a moment."
	if view and ui.hold_view.is_empty() and mode == "guest":
		_call(audio, "ui", ["line_lost"])
	elif view.is_empty() and ui.hold_view and mode == "guest":
		_call(audio, "ui", ["line_back"])
	ui.show_hold(view)
	banner.hold(line)


## Guest: the game is over for now, and `why`. If that was in the middle of a match, there is a way back.
func _on_lost(why: String) -> void:
	var host: String = CarryOn.saved_room().get("host", "")
	if not why in [Net.CLOSED, Net.SILENT]:  # sent away, so the match isn't theirs to go on with
		CarryOn.forget_copy()
	elif net.in_match and host:
		why = ("%s closed the game." % host if why == Net.CLOSED else "Lost the connection to %s." % host) + " Your points and cards are saved. \"Back to %s's game\" waits until they open it again." % host
	_to_menu(why + _last_score())


## Hats and paint, and the mark that tells friends apart. A guest sends the host its own, and the host sends everybody all of them.
func _on_look(id: String, data: PackedByteArray) -> void:
	if mode == "host":
		var p := sim.find(id)
		if p:
			p.look = Looks.clean(data)
			p.mark = Looks.mark_in(data)
	elif mode == "guest":
		_looks = Looks.unpack(data)
		for p in roster.get("players", []):
			p.merge(_looks.get(p.c, {"look": [], "mark": 0}), true)


## Tells everyone when a player drops out, comes back or leaves.
func _who_changed(old: Dictionary, new: Dictionary) -> void:
	if mode == "menu" or mode == "solo" or old.is_empty() or old.mode != new.mode:
		return
	var now := {}
	for p in new.players:
		now[p.name] = p
	for p in old.players:
		var q: Dictionary = now.get(p.name, {})
		if q.is_empty() or (q.bot and not q.away and (p.away or not p.bot)):
			if not p.bot or p.away:
				banner.say(p.name + " left the game." + ("" if q.is_empty() else " A bot has the tank now."))
		elif q.away and not p.away and _held:
			pass  # the match waits for them, see _show_hold()
		elif q.away and not p.away:
			banner.say(p.name + " dropped out. A bot is driving until they're back.")
		elif p.away and not q.away:
			banner.say(p.name + " is back!")
	for n in now:
		if not now[n].bot and not old.players.any(func(p): return p.name == n):
			banner.say(n + " joined.")


## For the title screen after a match was cut short.
func _last_score() -> String:
	if roster.is_empty() or snap.get("ph", 0) == Sim.Ph.LOBBY or roster.players.all(func(p): return p.wins == 0):
		return ""
	var by := {}
	for p in roster.players:
		by[p.name] = p.wins
	var names := by.keys()
	names.sort_custom(func(a, b): return by[a] > by[b])
	return " The score was: " + ", ".join(names.map(func(n): return "%s %d" % [n, by[n]])) + "."


# --- controls ---

func _typing() -> bool:
	return ui.has_method("wants_keyboard") and ui.wants_keyboard()


func _unhandled_input(e: InputEvent) -> void:
	if mode == "menu" or snap.is_empty():
		return
	if e is InputEventMouseMotion and not ui.pad.active:
		_stick_aim = false
	if e is InputEventJoypadMotion:
		_triggers(e)
	if not e.is_pressed() or e.is_echo():
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT: _press("_shots")
		elif e.button_index == MOUSE_BUTTON_RIGHT: _press("_wards")
		elif e.button_index == MOUSE_BUTTON_MIDDLE: _mark()
	elif e is InputEventJoypadButton and not _typing():
		if snap.ph == Sim.Ph.DRAFT and e.button_index in UiDraft.PAD:
			ui.draft.pressed(e.button_index)
			return
		match e.button_index:
			JOY_BUTTON_RIGHT_SHOULDER: _press("_shots")
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_B: _press("_wards")
			JOY_BUTTON_A: _hop()
			JOY_BUTTON_X: _mark()
			JOY_BUTTON_DPAD_UP: _taunt(0)
			JOY_BUTTON_DPAD_RIGHT: _taunt(1)
			JOY_BUTTON_DPAD_DOWN: _taunt(2)
			JOY_BUTTON_DPAD_LEFT: _taunt(3)
	elif e is InputEventKey and not _typing():
		match e.physical_keycode:
			KEY_SPACE: _press("_wards")
			KEY_SHIFT: _hop()
			KEY_E: _mark()
			KEY_1, KEY_2, KEY_3, KEY_4:
				if snap.ph == Sim.Ph.DRAFT:
					ui.draft.react(e.physical_keycode - KEY_1)
				else:
					_taunt(e.physical_keycode - KEY_1)


## The left trigger hops, so both thumbs can stay on the sticks. The right one casts; it is also read in _controls().
func _triggers(e: InputEventJoypadMotion) -> void:
	if not e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		return
	var down: bool = e.axis_value > (0.35 if _pulled.get(e.axis, false) else 0.5)
	if down and not _pulled.get(e.axis, false) and not _typing():
		if e.axis == JOY_AXIS_TRIGGER_LEFT:
			_hop()
		else:
			_press("_shots")
	_pulled[e.axis] = down


func _stick(x: JoyAxis, y: JoyAxis) -> Vector2:
	return Vector2(Input.get_joy_axis(ui.pad.device, x), Input.get_joy_axis(ui.pad.device, y))


func _taunt(kind: int) -> void:
	_taunts += 1
	_taunt_kind = kind


## Quick chat: a phrase, a face or a mark, see Chat.
func _speak(kind: int, about := Vector2i.ZERO) -> void:
	_spot = about
	_taunt(kind)


## Marks the spot under the mouse for my teammates. With a controller, or no longer in the round, the nearest foe in that direction.
func _mark() -> void:
	if not snap.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] or not ui.has_mates():
		return
	var at := camera.aim_point(get_viewport().get_mouse_position())
	if ui.pad.active:
		var from := pred.pos if pred else Vector2(Sim.W, Sim.H) / 2.0
		var mine: Dictionary = ui.tank(me)
		if mine:
			from = Vector2(mine.x, mine.y)
		at = from + Vector2.from_angle(_my_aim()) * 260.0
		var least := INF
		for p in snap.tanks:
			var to := Vector2(p.x, p.y) - from
			if p.c == me or not p.alive or p.hidden or _mates(p.c, me):
				continue
			var off := absf(angle_difference(to.angle(), _my_aim())) * to.length()
			if off < least and off < 0.3 * to.length() + 40.0:
				least = off
				at = from + to
	_speak(Chat.MARK, Chat.pack_spot(at))


func _press(what: String) -> void:
	if gallery.out and what == "_shots":
		_throw()
		return
	set(what, get(what) + 1)
	_press_t = host_t if host_t >= 0.0 else float(snap.get("t", 0))
	if what == "_wards" and _may_ward():
		_warded = _now
		var e := [0, Sim.Ev.WARD, roundi(pred.pos.x), roundi(pred.pos.y), me, 0, 0]
		spells.event(e)
		_call(audio, "play_event", [e])


## Whether my shield will come up when I press now, as far as this computer knows. Some classes do something else with it.
func _may_ward() -> bool:
	if mode != "guest" or not pred or not snap.ph in [Sim.Ph.FIGHT, Sim.Ph.LOBBY] or pred.haunt > 0.0 or pred.s.dozer or pred.s.castle or pred.s.sub or pred.s.clock:
		return false
	return snap.tanks.any(func(p): return p.c == me and p.alive and not p.ward and not p.parcel and p.ward_cd * pred.s.ward_cd * 1000.0 <= maxf(0.0, host_t - snap.t))


## Guest: whether my shield is up. One I raised myself shows at once and not again when the host says so.
func _shielded() -> bool:
	var ago := _now - _warded
	if ago < pred.s.ward_t * 1000.0:
		return true
	return ago > pred.s.ward_t * 1000.0 + ping + 200.0 and snap.tanks.any(func(p): return p.c == me and p.ward)


## I am out, and throw something from the sidelines. The host hears of it at once, with the moment I was looking at.
func _throw() -> void:
	if not gallery.can_throw() or _typing():
		return
	_shots += 1
	_press_t = _view_t
	_send_t = 0.0
	gallery.throw_mine(me, Sim.toy(me, _shots & 0xffff))
	_call(audio, "play_event", [[0, Sim.Ev.THROW, roundi(gallery.spot.x), roundi(gallery.spot.y), me, 0, 0]])


## The cast button is held down.
func _firing() -> bool:
	var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null
	var pad: int = ui.pad.device
	return not _typing() and (held or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER) or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.5)


## What a fizzled player does meanwhile. `out` says whether I am one.
func _heckle(out: bool, dt: float) -> void:
	gallery.follow(out, _view_t)
	overlay.cross = {}
	ui.hud.set_bonks(gallery.bonks if out else -1, mouse.cheese, _toward(me))
	if not out:
		return
	if ui.get("talk") and ui.talk.open:  # the mouse or stick is picking a phrase
		pass
	elif ui.pad.active:
		var stick := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		gallery.aim(Vector2.INF, stick if stick.length() > 0.2 and not _typing() else Vector2.ZERO, dt)
	elif not _typing():
		gallery.aim(camera.aim_point(get_viewport().get_mouse_position()), Vector2.ZERO, dt)
	if _firing():
		_throw()
	overlay.cross = {"at": Shapes.at(gallery.spot.x, gallery.spot.y, 0.8), "ready": gallery.charge(), "slot": me}


## How many cheeses this player's mouse has toward coming back, or -1 if it has been back in this round.
func _toward(c: int) -> int:
	for q in snap.get("mice", []):
		if q[0] == c:
			return q[5] if q[5] <= Sim.ENOUGH else -1
	return 0


## Drives my mouse and draws all of them. `b` is the update on screen, `a` the one before and `k` how far it is from one to the other.
## `treads` are the tanks as drawn, see MouseRun.run(), and `mine` is where my tank is, if it still fights.
func _run_mice(on: bool, a: Dictionary, b: Dictionary, k: float, treads: Array, mine: Vector2, dt: float, time: float) -> void:
	var now := lerpf(a.t, b.t, k) / 1000.0
	var list := []
	gallery.mice.clear()
	overlay.mice.clear()
	if on:
		var old := {}
		for q in a.get("mice", []):
			old[q[0]] = Vector2(q[1], q[2])
		var secret: bool = mine.x >= 0.0 and b.tanks.any(func(p): return p.alive and p.hidden and _unseen(p, mine) >= 0.6 and p.c != me and not _mates(p.c, me))
		for q in b.get("mice", []):
			var at := Vector2(q[1], q[2])
			if old.has(q[0]) and old[q[0]].distance_to(at) < 150.0:
				at = old[q[0]].lerp(at, k)
			if q[0] != me and not secret and _in_sight_of(at, mine):  # one that runs after a hidden tank would give it away
				list.append({"c": q[0], "at": at, "flat": q[3] > 0, "air": q[4] > 0, "mine": false, "dazed": false})
				gallery.mice[q[0]] = at
	if gallery.out:
		var bolts := []
		for i in range(0, b.bolts.size(), 5):
			bolts.append([Vector2(b.bolts[i + 1], b.bolts[i + 2]), float(b.bolts[i + 4])])
		var world := {"map": b.map, "broken": b.broken, "lava": b.lava, "rules": roster.rules, "tanks": treads, "bolts": bolts, "cheeses": b.get("cheeses", [])}
		var wreck := gallery.spot
		for p in snap.tanks:
			if p.c == me:
				wreck = Vector2(p.x, p.y)
		for what in mouse.run(dt, now, wreck, _move_keys(), world):
			var at := mouse.body.pos
			if what == "pop":
				spells.puffs(Shapes.at(at.x, at.y, 0.6), 3, 0.5, 4.0, 0.3)
				continue
			_send_t = 0.0
			_show_mouse([0, Sim.Ev.SQUISH if what == "squish" else Sim.Ev.NIBBLE, roundi(at.x), roundi(at.y), me, mouse.squasher if what == "squish" else 0, 0])
		if mouse.body:
			list.append({"c": me, "at": mouse.body.pos, "flat": mouse.is_flat(), "air": mouse.body.air > 0.0, "mine": true, "dazed": mouse.dazed()})
			gallery.mice[me] = mouse.body.pos
	elif mouse.body:
		mouse.clear()
	for q in list:
		var n := _toward(q.c)
		if n >= 0 and (n or q.mine):
			overlay.mice.append({"at": Shapes.at(q.at.x, q.at.y, 3.2), "n": n})
	mice_view.pose(list, mouse.left(b.get("cheeses", [])) if gallery.out else [], dt, time)


func _in_sight_of(at: Vector2, mine: Vector2) -> bool:
	return mine.x < 0.0 or _in_sight(at)


## The host tells of a mouse. What mine did I have seen already.
func _mouse_news(e: Array) -> void:
	if e[4] == me:
		if e[1] == Sim.Ev.NIBBLE:
			mouse.cheese = e[5]
			mouse.ever += 1
			if mouse.missed(Vector2(e[2], e[3])):
				_show_mouse(e)
	elif not _gives_away(Vector2(e[2], e[3])):
		_show_mouse(e)


func _show_mouse(e: Array) -> void:
	var mine: bool = e[4] == me
	var near: bool = e[1] == Sim.Ev.NIBBLE and e[6] == Sim.ENOUGH - 1
	if e[1] == Sim.Ev.NIBBLE and not gallery.out and not near:
		return  # those who still fight don't see the cheese either
	overlay.heed = mine or near
	_call(audio, "play_event", [e])
	var at := Shapes.at(e[2], e[3], 1.0)
	if near and not mine:
		overlay.note(at, "%s is one cheese away!" % _player(e[4]).get("name", "A wizard"), Color("ffb03a"))
	if e[1] == Sim.Ev.NIBBLE:
		spells.puffs(at, 2, 0.35, 3.0, 0.25)
		if mine:
			overlay.note(at, "Yum!")
	else:
		spells.puffs(at, 4, 0.5, 5.0, 0.3)
		if mine or e[5] == me:  # whoever drove over it should notice
			overlay.note(at, "Squeak!")


## Whether showing something that lands here could give away a tank I can't see.
func _gives_away(at: Vector2) -> bool:
	var mine := Vector2(-1, -1)
	for p in snap.tanks:
		if p.c == me and p.alive:
			mine = Vector2(p.x, p.y)
	if mine.x < 0.0:
		return false
	return not _in_sight(at) or snap.tanks.any(func(p): return p.alive and p.hidden and _unseen(p, mine) >= 1.0 and at.distance_to(Vector2(p.x, p.y)) < Sim.NEAR)


## Something thrown from the sidelines hits a tank, as seen on this screen.
func _bonked(e: Array) -> void:
	if e[4] == me:
		gallery.bonks += 1
	if snap.is_empty() or not snap.ph in [Sim.Ph.FIGHT, Sim.Ph.OVER] or _replaying:
		return
	var at := Shapes.at(e[2], e[3], 2.6)
	_call(audio, "play_event", [e])
	spells.puffs(at, 3, 0.55, 4.0, 0.3)
	if e[4] == me:
		overlay.note(at, "Bonk!")
	var hit: TankView = null
	for view: TankView in tanks.values() + stand_ins.values():  # a double and the real one take it alike
		if view.visible and view.position.distance_to(at) < 4.0 and (not hit or view.position.distance_to(at) < hit.position.distance_to(at)):
			hit = view
	if hit:
		hit.land()


func _hop() -> void:
	if gallery.out:  # my mouse, which the host only watches
		if mouse.hop():
			_send_t = 0.0
		return
	if pred:
		_hop_t = _now
		_hop_now()
	else:
		_hops += 1
		_hop_move = _move_keys()


## A guest's tank hops here first, and the host is told only of hops that really happened. Otherwise the two computers would
## disagree about every hop pressed just before it is possible, and the tank would jump. One pressed a little too early waits.
func _hop_now() -> void:
	if not pred or _now - _hop_t > HOP_KEEPS or not _can_drive() or not Sim.can_hop(pred):
		return
	_hop_t = -INF
	_hops += 1
	_hop_move = _move_keys()
	_send_t = 0.0  # tell the host right away
	pred.move = _hop_move
	pred.used_hops = _hops & 255
	_trade = 2 if _will_switch() else 1
	if _trade == 2:
		_swap_t = _now
		slip = Vector2.ZERO
		_slips.clear()
		_switch()
		var e := [0, Sim.Ev.SWITCH, roundi(pred.pos.x), roundi(pred.pos.y), me, 0, 0]
		spells.event(e)
		moves.happen(e, tanks, me)
		_call(audio, "play_event", [e])
	else:
		_hop_all()
		_flew = [_hops & 255, pred.hop_vel]
		_lean = _side_at(pred.pos + pred.hop_vel * float(pred.s.hop_t), pred.s.hop_t)
		pred.lean = _lean


## By which side my tank leaves a box it comes to stand in at `at`, `wait` seconds from now. The host hears it before that happens
## and does the same. If each worked it out alone, the tank would often leave by opposite sides.
func _side_at(at: Vector2, wait: float) -> int:
	return Sim.side_out(Sim._keep_in(at, pred.s.r, roster.get("rules", []).has(Cards.at("wrap"))), pred.s.r, Sim.live_walls(snap.map, _doors_at(snap.broken, _now + wait * 1000.0), pred_t / 1000.0 + wait))


## Whether a hop now swaps places with a double.
func _will_switch() -> bool:
	return Sim.stand_in(pred.pos, _hop_way(), pred.doubles) != null


func _hop_way() -> Vector2:
	return -pred.move if pred.s.flip else pred.move


## The same as the host does in SimDrive and SimClass.
func _switch(trade := 0) -> void:
	var d: Sim.Tank = Sim.stand_in(pred.pos, _hop_way(), pred.doubles, trade)
	var was := [pred.pos, pred.vel, pred.h]
	pred.pos = d.pos; pred.vel = d.vel; pred.h = d.h
	d.pos = was[0]; d.vel = was[1]; d.h = was[2]
	pred.safe = pred.pos
	Sim.spend_hop(pred)


## An ordinary hop, which my doubles make too.
func _hop_all() -> void:
	Sim.start_hop(pred)
	Sim.spend_hop(pred)
	for d in pred.doubles:
		d.move = pred.move * d.mirror
		Sim.start_hop(d)


## My doubles, where the host says they are. They drive along with `pred`, see _drive().
func _my_doubles(s: Dictionary) -> void:
	pred.doubles = []
	for o in s.get("doubles", []):
		if o.c != me or o.mirror >= Sim.MIRRORS.size():
			continue
		var d := Sim.Tank.new()
		d.alive = true
		d.c = me
		d.s = pred.s
		d.mirror = Sim.MIRRORS[o.mirror]
		d.pos = Vector2(o.x, o.y)
		d.vel = Vector2(o.vx, o.vy)
		d.h = o.h
		d.aim = o.q
		d.air = o.air * pred.s.hop_t
		d.hop_vel = d.vel / 0.4
		pred.doubles.append(d)


## My doubles as they are drawn: where they are now, aiming where the host last had them aim.
func _doubles_now(told: Array) -> Array:
	return pred.doubles.map(func(d: Sim.Tank):
		var at: Vector2 = d.pos + _slips.get(d.mirror, Vector2.ZERO)
		var way := Sim.MIRRORS.find(d.mirror)
		var aim := d.aim
		for o in told:
			if o.c == me and o.mirror == way:
				aim = o.q
		return {"c": me, "mirror": way, "x": at.x, "y": at.y, "h": d.h, "q": aim, "air": d.air / pred.s.hop_t, "mine": true})


func _choose(k: int) -> void:
	var p := _player(me)
	if k in [Sim.READY, Sim.MORE]:
		if p and p.pick >= 0 and snap.get("ph", -1) == Sim.Ph.DRAFT:
			_pick = k
			_pick_round = snap.round
		return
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
	var stick := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	if stick.length() > 0.2:  # in small steps, so that a trembling thumb doesn't send a new packet every frame
		v = (stick.normalized() * smoothstep(0.1, 0.9, stick.length())).snapped(Vector2(0.05, 0.05))
	return v.limit_length(1.0)


func _my_aim() -> float:
	if _typing() or ui.talk.open:  # the mouse or the stick is choosing a phrase
		return _aim
	if gallery.out:  # from where my tank fizzled to where I threw
		for p in snap.tanks:
			if p.c == me:
				_aim = Vector2(p.x, p.y).angle_to_point(gallery.aimed)
				_far = clampf(Vector2(p.x, p.y).distance_to(gallery.aimed), 1.0, 1500.0)
		return _aim
	var stick := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	_far = 0.0
	if stick.length() > 0.4:
		_stick_aim = true
		_aim = stick.angle()
	elif ui.pad.active:
		if not _stick_aim and _move_keys():  # until the right stick is first used, aim where you drive
			_aim = _move_keys().angle()
	elif not _stick_aim:
		var at := Vector2(Sim.W, Sim.H) / 2.0
		if pred:
			at = pred.pos
		else:
			for p in snap.get("tanks", []):
				if p.c == me:
					at = Vector2(p.x, p.y)
		var spot := camera.aim_point(get_viewport().get_mouse_position())
		_aim = at.angle_to_point(spot)
		_far = clampf(at.distance_to(spot), 1.0, 1500.0)
	return _aim


func _controls() -> Dictionary:
	_seq += 1
	var drafting: bool = snap.get("ph", 0) == Sim.Ph.DRAFT
	var pad: int = ui.pad.device
	var ward := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER) or Input.is_joy_button_pressed(pad, JOY_BUTTON_B)
	return {
		"hold": ward and not drafting and not _typing(), "up": _up,
		"k": _seq, "move": _move_keys(), "hop_way": _hop_move, "aim": _my_aim(), "far": _far, "fire": not drafting and _firing(),
		"shots": _shots & 0xffff, "wards": _wards & 0xffff, "hops": _hops & 0xffff, "lean": _lean, "trade": _trade, "taunts": _taunts & 0xffff, "taunt_kind": _taunt_kind, "spot": _spot,
		"pick": _pick, "pick_round": maxi(0, _pick_round), "starter": ui.starter, "press": roundi(_press_t) & 0xffff, "name": net.get_meta("name", ""),
	}.merged(mouse.news())


# --- every frame ---

func _process(dt: float) -> void:
	var clock := Time.get_ticks_usec() / 1000.0 - _paused
	if mode == "menu" or ui.stopped() or story:
		Crosshair.point(-1)
	if mode == "solo" and ui.stopped():  # nobody else is waiting, so everything stands still
		_paused += clock - _now
		return
	if story:  # it takes the place of everything, and the game behind it waits
		_paused += clock - _now
		_call(audio, "follow", [{}, {}, -1])
		return
	_now = clock
	if sim:
		var waits := _waits(dt)
		if not waits:
			sim.controls("me", _controls())
			_acc += minf(dt, 0.25) * _speed_up(dt)
		while _acc >= 1.0 / 60.0:
			_acc -= 1.0 / 60.0
			var from := Time.get_ticks_usec()
			sim.step(1.0 / 60.0)
			sim.keep_up((Time.get_ticks_usec() - from) / 1000.0)
		var mine := sim.find("me")
		if mine:
			mine.look = ui.look
			mine.mark = ui.record.mark
		var r := sim.roster()
		_who_changed(roster, r)
		roster = r
		if mine and mine.c != me:  # mixing the teams changes colours
			me = mine.c
			_call(ui, "set_session", [me, true, mode == "solo"])
		_take(sim.snapshot())
		if sim is QuestSim:
			_follow_quest(sim)
		if mode == "host":
			_broadcast()
	elif mode == "guest":
		_hop_now()
		if _now - _look_t > 500.0 or _look_sent != ui.look:
			_look_t = _now
			_look_sent = ui.look
			net.send_all(Net.Kind.LOOK, Looks.pack_mine(ui.look, ui.record.mark))
		if _now - _send_t > (33.0 if _move_keys() == _sent_move and not _twice else 12.0):
			_send_t = _now
			var c := _controls()
			_sent_move = c.move
			net.send_all(Net.Kind.CONTROLS, Codec.pack_controls(c))
			sent.append({"k": c.k, "t": _now, "move": Vector2(roundi(c.move.x * 100.0), roundi(c.move.y * 100.0)) / 100.0, "hops": c.hops, "hold": c.hold, "aim": c.aim, "fire": c.fire, "shots": c.shots, "press": _press_t})
			_twice = _shots + _wards + _hops != _sent_presses
			_sent_presses = _shots + _wards + _hops
			if sent.size() > 120:
				sent.pop_front()
		banner.show_link(ping, 0.0 if ui.hold_view else _late, 0.0 if ui.hold_view else net.silence(), net.give_up())
	if mode == "host" or mode == "guest":
		_show_hold()
	if mode == "menu":
		_call(audio, "follow", [{}, {}, -1])  # the lobby tune
	elif snap and roster:
		_draw_game(dt)


## Against bots alone there is nothing left to do once you are out, so the rest goes by faster. Not where you come back, or
## where the fizzled still drop rocks.
func _speed_up(dt: float) -> float:
	var mine := sim.find("me")
	var idle: bool = mode == "solo" and mine != null and not mine.bot and not mine.alive and sim.ph == Sim.Ph.FIGHT \
		and Modes.back(sim.mode) == 0.0 and not mine.down and not sim.has("sore") and not sim is LessonSim
	_out = _out + dt if idle else 0.0
	ui.hud.set_hurry(_out > HURRY_AFTER)
	return HURRY if _out > HURRY_AFTER else 1.0


## Hats of fizzled tanks that a teammate can still rescue, and the wires between teammates.
func _show_team(b: Dictionary, list: Array, fight: bool, mine: Vector2, dark: bool, time: float) -> void:
	var fallen: Array = b.tanks.filter(func(p): return fight and not p.alive and p.get("down", false) and not (dark and mine.distance_to(Vector2(p.x, p.y)) > 260.0))
	for p in fallen:
		overlay.saves.append({"at": Shapes.at(p.x, p.y, 2.6), "k": p.worn, "team": Modes.side(roster.mode, p.c)})
	var wires := []
	var real := list.filter(func(q): return not q.has("double") and not q.ghost and tanks.has(q.c) and tanks[q.c].visible)
	for i in real.size():
		for j in range(i + 1, real.size()):
			var from := Vector2(real[i].x, real[i].y)
			var to := Vector2(real[j].x, real[j].y)
			if fight and _mates(real[i].c, real[j].c) and from.distance_to(to) < SimTeam.WIRE and [i, j].any(func(n): return tanks[real[n].c].cards.has(Cards.at("cables"))):
				wires.append([from, to])
	team_view.show()
	team_view.pose(fallen, spells.looks, wires, time)


## Before the first two rounds of a match: where the golden hat is, or which cauldron is one's own.
func _point_out(b: Dictionary, time: float) -> void:
	overlay.points.clear()
	if b.ph != Sim.Ph.COUNT or b.round > 2 or me < 0:
		return
	var spot := {"c": me, "tank": -1, "t": fmod(time, PI / 5.0)}
	var things: PackedInt32Array = b.mines
	if Modes.hat_mode(roster.mode) and things.size() > 2 and things[2] >> 3 == Sim.Thing.HAT:
		overlay.points.append(spot.merged({"words": "Get this!", "colour": Color("ffd23f"), "at": Shapes.at(things[0], things[1], 1.6)}))
	for q in b.get("pots", []):
		if q[0] == me:
			var at := SimBall.corner(q[1]).move_toward(Vector2(Sim.W, Sim.H) / 2.0, 75.0)
			overlay.points.append(spot.merged({"words": "Guard this!", "colour": Style.team(me), "at": Shapes.at(at.x, at.y, 0.6)}))


## What to do about a fizzled teammate, or that one may be on the way. And how things stand in Cauldron Ball.
func _hint(b: Dictionary) -> String:
	if b.get("pots", []):
		if b.tm <= 0.0:
			return "Level! One spill and a cauldron is closed"
		return "Your cauldron is closed, but you can still spill the others" if b.pots.any(func(q): return q[0] == me and q[2] >= Modes.BALL.spills) else ""
	for p in b.tanks:
		if p.alive or not p.get("down", false):
			continue
		if p.c == me:
			var near: Array = b.tanks.filter(func(q): return q.alive and _mates(me, q.c))
			return "%s can bring you back" % _player(near[0].c).get("name", "Your teammate") if near else ""
		if me >= 0 and _mates(me, p.c):
			return "Stay by %s's hat to bring them back" % _player(p.c).get("name", "your teammate")
	return ""


## Someone who switches to another window in a game against bots finds it as they left it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "solo" and not story and snap.get("ph", -1) in [Sim.Ph.COUNT, Sim.Ph.FIGHT] \
			and not ui.stopped() and not ui.quest.visible:
		ui.pause.toggle()


func _broadcast() -> void:
	if _now - _send_t > 33.0:
		_send_t = _now
		var parts := Codec.pack_parts(snap)
		net.send_all(Net.Kind.SNAPSHOT, parts[0])
		for i in range(1, parts.size()):
			net.send_all(Net.Kind.BOLTS, parts[i])
	var text := str(roster)
	if text != _roster_text or _now - _roster_t > 400.0:
		_roster_t = _now if text == _roster_text else _now - 300.0  # news is said twice, in case it gets lost
		_roster_text = text
		net.send_all(Net.Kind.LOOK, Looks.pack(roster.players))
		for key in net.links:
			var p := sim.find(key)
			if p:
				net.send_to(key, Net.Kind.ROSTER, Codec.pack_roster(roster, p.c, roundi(sim.t * 1000.0)))


# --- snapshots in ---

func _take(s: Dictionary) -> void:
	var first := snap.is_empty()
	var was: int = snap.get("ph", -1)
	var gap: float = 0.0 if first else s.t - snap.t - 40.0  # updates that went missing
	var gone: int = snap.get("broken", 0)
	snap = s
	_from_zero()
	var off: float = _now - s.t
	if _clock_off == INF or off < _clock_off or off > _clock_off + 1000.0:
		_clock_off = off
	else:
		_clock_off += (off - _clock_off) * 0.01
	_late = maxf(_late - 0.5, clampf(maxf(off - _clock_off, gap), 0.0, 300.0) if gap < 500.0 else 0.0)  # a longer gap is a lost connection, not a shaky one
	for m in _early:
		if m.t == s.t and s.get("more", 0) > 0:
			s.bolts.append_array(m.bolts)
			s.more -= 1
	if history.is_empty() or s.t - history[-1].t > 12:
		history.append(s)
	while history.size() > 2 and s.t - history[0].t > 6000:
		history.pop_front()
	if first:
		for e in s.events:
			_seen = maxi(_seen, e[0])
	if s.ph != was:
		_go = [-INF, INF]
	if s.ph == Sim.Ph.COUNT:  # a guest hears what is left in fifths of a second
		_go = [maxf(_go[0], s.t + s.tm * 1000.0 - 100.0), minf(_go[1], s.t + s.tm * 1000.0 + 100.0)]
	if s.ph != was:
		_phase_changed(s.ph)
		_remember(was)
	if not s.ph in [Sim.Ph.FIGHT, Sim.Ph.OVER]:
		rink.clear()
	rink.add(s.get("rink_row", 0), s.get("rink", PackedByteArray()))
	for e in s.events:
		if e[0] > _seen:
			_seen = e[0]
			_happen(e, false)
			if mode == "guest" and e[1] == Sim.Ev.BELL:
				_rung(e[4], gone)
			if mode == "guest" and e[1] == Sim.Ev.CRACK and _lead != INF:
				if e[5] >= 2:  # a keg or a quake, and in which sixtieth of a second it comes, in 8 bits
					var now := roundi(s.t * 0.06)
					_fizz[e[4]] = (now + wrapi(e[6] - now, -128, 128)) / 0.06
					if e[5] == 2:
						_rise[e[4]] = [_fizz[e[4]], false]
				else:
					_rise[e[4]] = [s.t - 20.0 + Sim.CRACK_WARN * 1000.0, e[5] > 0]
	if mode != "menu" and not sim is LessonSim:
		ui.record.follow(s, roster, me)
	if mode == "guest":
		_correct(s)


## Bolts that didn't fit in the snapshot of that moment. They can overtake it on the way.
func _more_bolts(m: Dictionary) -> void:
	for i in range(history.size() - 1, maxi(-1, history.size() - 12), -1):
		var s := history[i]
		if s.t == m.t:
			if s.get("more", 0) > 0:
				s.bolts.append_array(m.bolts)
				s.more -= 1
			return
	_early = _early.filter(func(e): return absi(e.t - m.t) < 500)
	_early.append(m)


## The bolts in `b` are about to be drawn, but some of its packets are still missing. So the ones that may be in there fly on
## as they did before, instead of blinking.
func _fly_on(b: Dictionary, a: Dictionary, before: Dictionary) -> void:
	b.more = 0  # too late now
	b.torn = true
	var here := {}
	for i in range(0, b.bolts.size(), 5):
		here[b.bolts[i]] = true
	var was := {}
	for i in range(0, before.bolts.size(), 5):
		was[before.bolts[i]] = i
	var k: float = 0.0 if a.t == before.t else float(b.t - a.t) / (a.t - before.t)
	for i in range(0, a.bolts.size(), 5):
		var id: int = a.bolts[i]
		if id <= b.last or here.has(id):
			continue
		var at := Vector2(a.bolts[i + 1], a.bolts[i + 2])
		if was.has(id):
			at += (at - Vector2(before.bolts[was[id] + 1], before.bolts[was[id] + 2])) * k
		b.bolts.append_array([id, roundi(at.x), roundi(at.y), a.bolts[i + 3], a.bolts[i + 4]])


## The last kill with the winner in the picture too: the farther apart they are, the less it moves in.
func _look_at_end() -> void:
	var see: Vector3 = _kill.at
	var apart := 0.0
	for p in snap.tanks:
		if p.c == snap.winner and p.alive:
			var at := Shapes.at(p.x, p.y, 1.0)
			apart = at.distance_to(see)
			see = see.lerp(at, 0.5)
	camera.look_near(see, clampf(0.55 - apart * 0.014, 0.0, 0.45))
	if snap.t - _kill.t < KnockShow.LATE:
		_finish(true)


## The last word of the round, after what ended it. `loud` the first time, not in the replay.
func _finish(loud: bool) -> void:
	var last := _match_won()
	if _kill.who == roster.get("boss", -1):  # that has an ending of its own
		if last:
			_celebrate(_kill.at, loud)
		return
	var left := []
	for p in snap.tanks:
		if p.alive and tanks.has(p.c):
			left.append(tanks[p.c])
	if _kill.has("goal"):
		var glad := left.filter(func(t): return t == tanks.get(_kill.by))
		if last:
			_celebrate(_kill.at, loud)
		else:
			goals.finish(_kill.goal, _kill.at, glad, Shapes.COLOURS[mini(_kill.by, 4)])
		if loud:
			overlay.stamp(_kill.at, GOALS_DONE.get(_kill.goal, "Match won!"), Color("ffd23f"), last)
		return
	knocks.finish(_kill.at, _kill.who, left)
	if last:
		_celebrate(_kill.at, loud)
	var word := Why.stamp(knocks.why(_kill.who))
	if loud and (word or last):
		overlay.stamp(_kill.at, word if word else "Match won!", knocks.tint(_kill.who), last)


## Whether the round that has just ended also ended the match. The scores can still be on their way here, but who could win was
## known before the round.
func _match_won() -> bool:
	return snap.ph == Sim.Ph.OVER and snap.winner >= 0 and ui.can_win.has(snap.winner)


## Gold and confetti for whoever won the match, at the spot where it was won.
func _celebrate(at: Vector3, loud: bool) -> void:
	var on := []
	var colours := []
	for p in roster.players:
		if p.c == snap.winner or _mates(p.c, snap.winner):
			colours.append(Shapes.COLOURS[mini(p.c, 4)])
			if tanks.has(p.c) and snap.tanks.any(func(q): return q.c == p.c and q.alive):
				on.append(tanks[p.c])
	knocks.champion(at, on, colours)
	if loud:
		crowd.cheer(Sim.OVER_TIME + Sim.LAST_REPLAY, snap.winner)


## Who began this match with which starter, for its effects.
func _know_starters() -> void:
	firsts.of.clear()
	for p in roster.get("players", []):
		if Custom.began(roster.get("custom", Custom.plain()), p.get("cards", [])):
			firsts.of[p.c] = Cards.LIST[p.cards[0]].id


func _phase_changed(ph: int) -> void:
	_up = false
	if ph == Sim.Ph.OVER:
		_over_at = _now
		if Modes.back(roster.get("mode", 0)) > 0.0:  # won by staying alive: look at the winner, not at some earlier kill
			_kill = {}
			for p in snap.tanks:
				if p.c == snap.winner and p.alive:
					camera.look_near(Shapes.at(p.x, p.y, 1.0), 0.45)
					if _match_won():
						_celebrate(Shapes.at(p.x, p.y, 1.0), true)
		elif _kill:
			_look_at_end()
	else:
		_set_replay(false)
		camera.look_wide()
	if ph == Sim.Ph.WIN:
		_start_podium()
	else:
		_end_podium()
	moves.clear()
	pieces.clear()
	firsts.clear()
	if snap.ph != Sim.Ph.OVER or _replaying:
		goals.clear()
	if ph != Sim.Ph.OVER:
		knocks.clear()
	show.enter(ph == Sim.Ph.COUNT and roster.get("boss", -1) >= 0 and snap.tm > BossShow.LOOK)
	if ph == Sim.Ph.COUNT:
		_forget_dug()
		gallery.clear()
		mouse.clear()
		if snap.round <= 1:
			gallery.bonks = 0
			mouse.cheese = 0
		camera.reset_follow()
		_pick = -1  # the next match counts its rounds from one again
		_pick_round = -1
		_kill = {}
		spells.clear()
		party.clear()


func _can_drive() -> bool:
	return snap.ph == Sim.Ph.LOBBY or snap.ph == Sim.Ph.FIGHT or snap.ph == Sim.Ph.OVER or snap.ph == Sim.Ph.COUNT and pred and pred_t >= _starts()


## Guest: when the round starts by the host's clock. Its tank sets off when its controls get there at that moment. If it waited
## for the news, it would have to catch up with a jump.
func _starts() -> float:
	return (_go[0] + _go[1]) / 2.0 if mode == "guest" and _go[1] < INF else INF


## The round's last moment plays in slow motion.
func _pace() -> float:
	return 0.22 if snap.ph == Sim.Ph.OVER and snap.tm > Sim.OVER_TIME - 1.0 else 1.0


## On a slow connection the others are drawn where they were, but the map's moving walls where they are now. A tank that a wall
## has pushed since then would stand inside it, so it is drawn beside it.
func _clear_walls(list: Array, clock: float) -> void:
	var moving := Maps.solids(snap.map, snap.broken, clock).filter(func(w): return w.moves and not w.train)
	for q in list:
		if q.c != me and q.air <= 0.0 and not q.get("ghost", false):
			for w in moving:
				var at := Vector2(q.x, q.y)
				at += w.push(at, 20.0).limit_length(CLEAR_MOST)
				q.x = at.x
				q.y = at.y


## `when` is the time of this step on my own clock, which is in the past when controls are played again.
func _drive(dt: float, when: float) -> void:
	var step := dt * 1000.0
	pred_t += dt * 1000.0
	if snap.ph == Sim.Ph.COUNT and pred_t < _starts():
		return
	dt *= _pace()
	Sim.rest_hop(pred, dt)
	pred.ground = _ground(me, pred.pos) if pred.grounded() else Rink.BARE
	pred.tug = _tug()
	var shaken := -1
	for i in _fizz:
		if i == 255 and pred_t >= _fizz[i] - 1.0 and pred_t - _fizz[i] + 1.0 < step:
			shaken = roundi(_fizz[i] * 0.06) & 255
		elif i < 255 and pred_t >= _fizz[i] - 1.0 and pred_t - _fizz[i] + 1.0 < step and me != roster.boss and not _shielded():
			Sim.keg_throw(pred, Maps.spec(snap.map, i).at)
	Sim.move_tank(pred, dt, _solids(when), roster.get("rules", []), snap.map)
	pred.landed = false
	if roster.get("rules", []).has(Cards.at("hole")) and snap.ph == Sim.Ph.FIGHT:
		Sim.hole_toss(pred, pred_t / 1000.0)
	if shaken >= 0 and pred.grounded() and not _shielded():
		Sim._toss(pred, Sim.toss_way(shaken, me) * Sim.QUAKE_TOSS)
	for d: Sim.Tank in pred.doubles:  # as in SimClass._lead()
		d.slow = pred.slow; d.ice = pred.ice; d.muddle = pred.muddle; d.zoom = pred.zoom; d.hat = pred.hat; d.hp = pred.hp
		d.move = pred.move * d.mirror
		d.ground = _ground(me, d.pos) if d.grounded() else Rink.BARE
		Sim.move_tank(d, dt, _solids(when), roster.get("rules", []), snap.map)
	if pred.grounded() and Maps.gaps(snap.map):
		if Maps.over_gap(snap.map, pred.pos, -4.0, pred_t / 1000.0, _doors_at(snap.broken, when)):  # the host will put it back on solid ground
			pred.pos = Sim.floor_near(pred.safe, pred.s.r, snap.map, _doors_at(snap.broken, when), pred_t / 1000.0)
			pred.vel = Vector2.ZERO
		else:
			_on_ground()


## My own casts throw my tank back under Big Recoil, and it shouldn't wait to hear that from the host. The same as in Sim._fight().
func _recoil(c: Dictionary, dt: float) -> void:
	if snap.ph != Sim.Ph.FIGHT or pred.cd == INF:
		return
	pred.idle += dt
	pred.cd -= dt * (1.0 + 0.5 * pred.s.chair if pred.sit > Sim.SIT else 1.0)
	var cold: bool = snap.get("twist", -1) == Twists.at("cold") and snap.tm - (pred_t - snap.t) / 1000.0 > 0.0
	var due: int = (c.shots - pred.used_shots) & 0xffff
	if cold:
		pred.used_shots = c.shots
	elif pred.s.van:  # as in SimBeat._play()
		if due == 0 or due >= 0x8000:
			return
		pred.used_shots = c.shots
		var beat := Sim.beat_of(Beat.track(roster.mode, roster.boss, roster.get("boss_kind", -1), roster.target, roster.players, snap.get("twist", -1)), pred.s.rate)
		var number := roundi(c.press / 1000.0 / beat) & 255
		if pred.cd > 0.0:
			return
		if absf(Beat.off(c.press / 1000.0, beat)) > Sim.leeway(beat):
			pred.cd = Sim.SQUEAKED
		elif number != pred.beat:
			pred.beat = number
			pred.aim = c.aim
			Sim.recoil(pred, roster.rules.has(Cards.at("ice")))
	elif (c.fire or due > 0 and due < 0x8000) and pred.cd <= 0.0:
		pred.used_shots = c.shots
		pred.aim = c.aim
		if pred.guard:  # throws its shield instead
			pred.cd = maxf(pred.s.rate, 0.6)
			return
		Sim.wand_rests(pred)
		pred.idle = 0.0
		Sim.recoil(pred, roster.rules.has(Cards.at("ice")))


## What an Ice Cream Truck has made of the floor at `at`, for the tank of colour `c`. The same as SimFloor._ground().
func _ground(c: int, at: Vector2) -> int:
	if not rink.has(at):
		return Rink.BARE
	for p in roster.get("players", []):
		if Cards.held_by(p).has(Cards.at("truck")):
			return Rink.SKATES if p.c == c else Rink.BARE if _mates(p.c, c) else Rink.SLIPS
	return Rink.SLIPS  # the truck has left


## How a gust and the ropes of a Three-Legged Race pull at my tank, the ropes from where the others were last seen.
func _tug() -> Vector2:
	var rules: Array = roster.get("rules", [])
	if rules.has(Cards.at("wind")) and snap.ph == Sim.Ph.FIGHT and pred.haunt <= 0.0 and me != roster.get("boss", -1):
		return _rope_tug(rules) + Sim.gust_at(pred.pos, pred.s.r, snap.map, pred_t / 1000.0)
	return _rope_tug(rules)


func _rope_tug(rules: Array) -> Vector2:
	if not rules.has(Cards.at("rope")) or snap.ph == Sim.Ph.LOBBY or pred.haunt > 0.0:
		return Vector2.ZERO
	var spots := {}
	for p in snap.tanks:
		if p.alive and not p.ghost:
			spots[p.c] = Vector2(p.x, p.y) + Vector2(p.vx, p.vy) * clampf((pred_t - snap.t) / 1000.0, 0.0, 0.4)  # about where they are by now
	spots[me] = pred.pos
	return Sim.tug_at(me, spots, pred.s.r, rules.has(Cards.at("wrap")), snap.map, roster.get("boss", -1))


func _mates(a: int, b: int) -> bool:
	var boss: int = roster.get("boss", -1)
	return a != boss and b != boss if boss >= 0 else Modes.mates(roster.get("mode", 0), a, b)


func _solids(when: float) -> Array:
	var gone: int = snap.broken
	for i in _dug:
		if when >= _dug[i]:
			gone |= 1 << i
	return Sim.live_walls(snap.map, _doors_at(gone, when), pred_t / 1000.0)


## A bell rang. Its doors move in a moment, and for my tank that should happen when it does for the host's, not when I am told.
func _rung(bell: int, gone: int) -> void:
	for i: int in Maps.spec(snap.map, bell).get("doors", []):
		if _rise.has(i):
			_rise.erase(i)
		elif _lead != INF:
			_rise[i] = [snap.t - 20.0 + Sim.DOOR_WARN * 1000.0, gone >> i & 1 > 0]
	if pred and pred.air <= 0.0:
		var wait := Sim.DOOR_WARN - maxf(0.0, (host_t - snap.t) / 1000.0)
		if wait > 0.0:
			var side := _side_at(pred.pos + pred.vel * wait, wait + 0.01)
			_lean = side if side else _lean


## `gone` with the doors that will have moved by `when`, though the host hasn't said so yet.
func _doors_at(gone: int, when: float) -> int:
	for i in _rise:
		if when + _lead < _rise[i][0]:
			continue
		if not _rise[i][1]:
			gone |= 1 << i
		elif not _on_door(i):
			gone &= ~(1 << i)
	return gone


## Whether my tank stands on this door, so that it waits before it comes up.
func _on_door(i: int) -> bool:
	return pred != null and pred.air <= 0.0 and Maps.solid(snap.map, i).touches(pred.pos, pred.s.r + 6.0)


## A guest's bulldozer breaks its wall right away. Waiting for the host would stop it at every wall for as long as the ping.
func _dig(dt: float) -> void:
	var w: Maps.Solid = Sim.digging(pred, _solids(_now), snap.broken) if pred.s.dozer and snap.ph == Sim.Ph.FIGHT else null
	_dig_t = _dig_t + dt if w else 0.0
	if _dig_t < Sim.DIG:
		return
	_dig_t = 0.0
	_dug[w.i] = _now
	_mine |= 1 << w.i
	_happen([0, Sim.Ev.WALL, roundi(w.middle().x), roundi(w.middle().y), w.i, 1, 0], false)


## What the host says about the walls I broke. If it doesn't agree in time, they are back.
func _check_dug(broken: int) -> void:
	for i in _dug.keys():
		if broken >> i & 1:
			_dug.erase(i)
		elif _now - _dug[i] > ping * 2.0 + 400.0:
			_dug.erase(i)
			_mine &= ~(1 << i)


func _forget_dug() -> void:
	_dig_t = 0.0
	_fizz.clear()
	_dug.clear()
	_rise.clear()
	_mine = 0


## Remembers the last solid ground, like the host does.
func _on_ground() -> void:
	if not Maps.over_gap(snap.map, pred.pos, pred.s.r + 4.0, -1.0, snap.broken):
		pred.safe = pred.pos


## Puts the predicted tank where the host says it was, then plays every control the host hadn't seen yet on top of
## that. Hops, shoves and slow puddles come out the same on both computers this way. What is left is faded out by `slip`.
func _correct(s: Dictionary) -> void:
	var mine := {}
	for p in s.tanks:
		if p.c == me and p.alive:
			mine = p
	while sent.size() > 1 and sent[0].k < mine.get("ack", 0):
		sent.pop_front()
	_check_dug(s.broken)
	for i in _rise.keys():
		if (s.broken >> i & 1 == 0) == _rise[i][1] or _now + _lead - _rise[i][0] > ping + 400.0 and not (_rise[i][1] and _on_door(i)):
			_rise.erase(i)
	if mine.is_empty():
		pred = null
		slip = Vector2.ZERO
		return
	var known: bool = not sent.is_empty() and sent[0].k == mine.ack
	var from := _now
	if known:
		from = sent[0].t + mine.age * 1000.0
		ping = lerpf(ping if ping > 0.0 else _now - from, maxf(0.0, _now - from), 0.1)
		var lead: float = s.t - mine.age * 1000.0 - sent[0].t  # when it got there by the host's clock, less when it left by mine
		_lead = lead if _lead == INF or absf(lead - _lead) > 1000.0 else lerpf(_lead, lead, 0.05)
		if host_t >= 0.0:  # single packets come early or late, and the tank would twitch with each of them
			from = _now - (host_t - s.t)
	var was: Vector2 = pred.pos if pred else Vector2.INF
	var old := [pred.pos, pred.vel, pred.h, pred.air, pred.hop_vel, pred.hop_cd, pred_t, pred.hop_late, pred.hop_was] if pred else []
	var others: Array = pred.doubles if pred else []
	var heading: float = pred.h if pred else mine.h
	if not pred:
		pred = Sim.Tank.new()
		pred.c = me
		pred.alive = true
	var p := _player(me)
	pred.s = Modes.stats(Cards.held_by(p), roster.get("rules", []), roster.get("custom", Custom.normal()), me == roster.get("boss", -1), 1, roster.get("boss_kind", 0))
	pred.s.r = Sim.puffed(pred.s.r, mine.puff)
	pred_t = s.t
	pred.pos = Vector2(mine.x, mine.y)
	pred.vel = Vector2(mine.vx, mine.vy)
	pred.h = mine.h
	if s.safes.size() == s.tanks.size():  # not where it only got to in my guess
		var safe: Array = s.safes[s.tanks.find(mine)]
		pred.safe = Vector2(safe[0], safe[1]) / 20.0
	pred.rubble = mine.rubble
	pred.slow = 1.0 if mine.slow else 0.0
	pred.hp = mine.hp
	pred.ice = 1.0 if mine.ice else 0.0
	pred.hat = mine.hat
	pred.haunt = 1.0 if mine.ghost else 0.0
	pred.deep = 1.0 if pred.s.sub and mine.streak else 0.0
	pred.held = 1.0 if mine.held else 0.0
	pred.stuck = mine.stuck
	pred.muddle = 1.0 if mine.muddle else 0.0
	pred.zoom = 1.0 if mine.zoom else 0.0
	pred.air = mine.air * pred.s.hop_t
	pred.hop_vel = _leap(mine)
	pred.hop_cd = mine.hop_cd * pred.s.hop_cd
	pred.hop_late = mine.get("hop_late", 0.0)
	pred.hop_was = mine.get("hop_was", 0.0)
	pred.used_hops = mine.hopped
	pred.lean = _lean
	pred.s.hp = maxf(1.0, mine.max)  # a round can change it, and some tanks hurry when little is left
	pred.hop_wait = 0.0
	var wand: Array = s.wands[s.tanks.find(mine)] if s.wands.size() == s.tanks.size() else []
	pred.cd = wand[0] / 1000.0 if wand else INF
	pred.used_shots = wand[1] if wand else 0
	pred.rev = wand[2] / 200.0 if wand else 0.0
	pred.beat = wand[3] if wand else -1
	pred.idle = 0.0
	pred.sit = 1.0 + Sim.SIT if mine.seated else 0.0
	_my_doubles(s)
	if known and (_can_drive() or s.ph == Sim.Ph.COUNT) and _now - from < 1500.0:
		_play_again(from)
	if was == Vector2.INF or not _can_drive():
		slip = Vector2.ZERO
		return
	var off := pred.pos - was
	var thrown := Vector2(mine.vx, mine.vy)
	var most := clampf(thrown.length() * 0.4, 400.0, 650.0)  # on ice a throw carries a tank far before the news of it is here
	var flung := thrown.length() > 500.0 and off.length() < most and off.normalized().dot(thrown.normalized()) > 0.8  # a hard hit: it slides there as fast as a kick wears off
	var far := off.length() > 170.0 and not flung  # swapped, fell, or went through a tunnel or round the edge
	if far and not _doubt and _now - _swap_t > ping + 400.0:
		# Right at the mouth of a tunnel the two computers can disagree for a moment, so wait for the next update to say the same.
		_doubt = true
		pred.pos = old[0]; pred.vel = old[1]; pred.h = old[2]; pred.air = old[3]; pred.hop_vel = old[4]; pred.hop_cd = old[5]; pred_t = old[6]; pred.hop_late = old[7]; pred.hop_was = old[8]
		pred.doubles = others
		return
	_doubt = false
	if absf(angle_difference(heading, pred.h)) < 0.4:
		pred.h = lerp_angle(heading, pred.h, 0.25)
	for d in pred.doubles:
		for o in others:
			if o.mirror == d.mirror:
				var left: Vector2 = _slips.get(d.mirror, Vector2.ZERO) + o.pos - d.pos
				_slips[d.mirror] = left if left.length() < 170.0 else Vector2.ZERO
				if absf(angle_difference(o.h, d.h)) < 0.4:
					d.h = lerp_angle(o.h, d.h, 0.25)
	fix = was.distance_to(pred.pos)
	slip = Vector2.ZERO if far else (slip - off).limit_length(most if flung else 170.0)


## How fast my tank flies. move_tank sets its speed from that, but a cast's recoil or a hit adds to it for a moment and changes
## nothing about the hop. Then how far it came since the last update tells.
func _leap(mine: Dictionary) -> Vector2:
	var told := Vector2(mine.vx, mine.vy) / 0.4
	if mine.air <= 0.0 or history.size() < 2:
		return told
	var hop_left: float = mine.hop_cd * pred.s.hop_cd - pred.s.hop_cd + pred.s.hop_t  # if it is in the air because of my last hop
	if mine.hopped == _flew[0] and absf(told.length() - _flew[1].length()) < 10.0:  # nothing pushes it, so that is the hop. After a cut it can go another way than mine did
		return told
	if mine.hopped == _flew[0] and absf(mine.air * pred.s.hop_t - hop_left) < 0.03:  # it is, and I know how that one went
		return _flew[1]
	var before: Dictionary = history[-2]
	var dt: float = (snap.t - before.t) / 1000.0
	for p in before.tanks:
		if p.c == me and p.air > mine.air and dt > 0.0 and dt < 0.3:
			var flown := Vector2(mine.x - p.x, mine.y - p.y) / dt
			if flown.distance_to(told) > 150.0 and flown.length() < told.length():
				return flown
	return told


## `from` is when, by my clock, the host's update was.
func _play_again(from: float) -> void:
	for i in sent.size():
		var c := sent[i]
		pred.move = c.move
		pred.guard = _guards(c.hold)
		var till: float = sent[i + 1].t if i + 1 < sent.size() else _now
		var left: float = (till - (maxf(c.t, from) if i > 0 else from)) / 1000.0
		while left > 0.0:
			_hop_again(c.hops, minf(left, 1.0 / 60.0))
			_drive(minf(left, 1.0 / 60.0), till - left * 1000.0)
			_recoil(c, minf(left, 1.0 / 60.0))
			left -= 1.0 / 60.0
	_hop_again(_hops, 0.0)
	pred.move = _move_keys()
	pred.guard = _guards(sent[-1].hold if sent else false)


## Hops if the host hasn't done all of the first `hops` yet. The same as in SimDrive._drive().
func _hop_again(hops: int, dt: float) -> void:
	var due := (hops - pred.used_hops) & 255
	if due > 0 and due < 128:
		var can := Sim.can_hop(pred, Sim.HOP_EARLY)
		var steer := pred.move
		if can:
			pred.move = _hop_move
		if can and Sim.stand_in(pred.pos, _hop_way(), pred.doubles, _trade) != null:
			_switch(_trade)
		elif can:
			_hop_all()
		pred.move = steer
		pred.hop_wait = pred.hop_wait + dt if not can and pred.hop_wait < Sim.HOP_EARLY else 0.0
		if pred.hop_wait == 0.0:
			pred.used_hops = hops & 255


## Whether my castle has its shield up, which slows it down.
func _guards(hold: bool) -> bool:
	return hold and pred.s.castle > 0 and pred.rubble > 0


func _player(c: int) -> Dictionary:
	for p in roster.get("players", []):
		if p.c == c:
			return p
	return {}


# --- things that happen ---

func _happen(e: Array, again: bool) -> void:
	if e[1] == Sim.Ev.SWITCH and e[4] != me:
		return  # nobody else may know
	if e[1] == Sim.Ev.SWITCH and not again and mode == "guest" and _now - _swap_t < ping + 600.0:
		return  # shown when I pressed, see _hop()
	if e[1] == Sim.Ev.WARD and e[4] == me and not again and mode == "guest" and _now - _warded < ping + 600.0:
		return  # shown when I pressed, see _press()
	if e[1] == Sim.Ev.THROW or e[1] == Sim.Ev.BONK:
		var behind := _delay / 1000.0 if mode == "guest" else 0.0
		if again or _gives_away(Vector2(e[2], e[3])):
			return
		if e[1] == Sim.Ev.BONK:
			gallery.bonk(e, behind)
		elif e[4] != me:  # mine is in the air already
			gallery.throw_theirs(e, behind)
			_call(audio, "play_event", [e])
		return
	if e[1] == Sim.Ev.NIBBLE or e[1] == Sim.Ev.SQUISH:
		if not again:
			_mouse_news(e)
		return
	if e[1] == Sim.Ev.WALL and not again and e[0] > 0 and _mine >> e[4] & 1:
		return  # I broke it, and saw and heard that already
	if e[1] in [Sim.Ev.TAUNT, Sim.Ev.CALL] and not ui.hears(e[4]):
		return
	if e[1] == Sim.Ev.CALL and e[4] != me and not _mates(e[4], me):
		return  # not for the other side
	var at := Shapes.at(e[2], e[3], 2.0)
	spells.me = me
	spells.event(e)
	party.event(e)
	moves.happen(e, tanks, me)
	knocks.happen(e, tanks, me)
	pieces.happen(e, tanks, me)
	if e[1] in [Sim.Ev.CAST, Sim.Ev.HIT, Sim.Ev.CLANG, Sim.Ev.POP, Sim.Ev.BOOM, Sim.Ev.HUG]:
		_know_starters()
		firsts.happen(e, tanks, me)
	elif e[1] == Sim.Ev.GOAL and (e[5] == SimGoal.Goal.WON or _in_sight(Vector2(e[2], e[3]))):  # in the dark nobody sees who has it
		var goal: Dictionary = Maps.LIST[snap.map].get("win", {})
		goals.goal_event(e, tanks, me, goal, SimGoal.goal_need(snap.map, roster.mode, roster.players.size()) if goal else 1)
	if again and e[1] in [Sim.Ev.DIE, Sim.Ev.GOAL] and e[0] == _kill.get("event", -1):
		_finish(false)
	if not again:
		_call(arena, "on_event", [e])
	_call(audio, "play_event", [e])
	match e[1]:
		Sim.Ev.CAST:
			if tanks.has(e[4]) and e[5] == 0: tanks[e[4]].kick()
			for key in stand_ins:
				if key / 4 == e[4]: stand_ins[key].kick()
		Sim.Ev.LAND:
			if tanks.has(e[4]): tanks[e[4]].land()
			camera.shake(0.12)
		Sim.Ev.HIT:
			camera.shake(0.16 if e[4] == me else 0.08)
		Sim.Ev.BOOM:
			camera.shake(clampf(0.1 + e[4] / 320.0, 0.2, 0.6))
		Sim.Ev.HUNT:
			if e[5] == 4:
				boss_view.fling(Vector2(e[2], e[3]))
			if e[5] in [4, 5, 7]:
				camera.shake(0.6)
		Sim.Ev.WALL:
			camera.shake(0.3)
		Sim.Ev.SQUASH:
			if tanks.has(e[4]): tanks[e[4]].land()
		Sim.Ev.AXEL:
			if tanks.has(e[4]): tanks[e[4]].kit.truck.twirl = 1.0
		Sim.Ev.BASS:
			camera.shake(0.5)
		Sim.Ev.QUAKE:
			camera.shake(0.6)
		Sim.Ev.DIE:
			camera.shake(1.0 if e[4] == me else 0.7)
			camera.punch(1.8 if e[4] == me or e[5] == me else 1.0)
	if e[4] == roster.get("boss", -1) and e[4] >= 0:
		_boss_did(e, at)
	if again:
		return
	_call(ui, "game_event", [e])
	overlay.heed = me in [e[4], e[5], e[6]] if e[1] in [Sim.Ev.STEAL, Sim.Ev.OWE, Sim.Ev.DEAL, Sim.Ev.PAIN] else e[4] == me or e[1] in ALWAYS_SAID
	_say_what(e, at)
	overlay.heed = true


## The words for an event.
func _say_what(e: Array, at: Vector3) -> void:
	match e[1]:
		Sim.Ev.TAUNT:
			if Chat.is_face(e[5]):
				if not ui.draft.give(e[6], e[5], e[4]):
					ui.talk.say(e[4], Chat.words(e[5]), e[5])
			elif snap.ph in [Sim.Ph.DRAFT, Sim.Ph.WIN] or not overlay.bars.any(func(b): return b.c == e[4]):
				ui.talk.say(e[4], Chat.words(e[5]))
			else:
				overlay.say(e[4], Chat.words(e[5]))
		Sim.Ev.CALL:
			overlay.mark(e[4], Chat.call_words(e[5], _player(e[6]).get("name", "")), Shapes.at(e[2], e[3]), e[6] if e[6] < Sim.MAX_PLAYERS else -1)
		Sim.Ev.HAT:
			var news := ""  # when it is dropped, the note about the fizzle is in the same place
			if e[5] == 0:
				news = "You have the hat!" if e[4] == me else "%s has the hat!" % _player(e[4]).get("name", "Someone")
			elif e[5] == 2:
				news = "The hat is back here"
			if news and _in_sight(Vector2(e[2], e[3])):
				overlay.note(at, news, Color("ffd23f"))
		Sim.Ev.GOAL:  # the last one, and a trophy or ring that changes hands. The rest can be seen
			var sort: String = Maps.LIST[snap.map].get("win", {}).get("kind", "")
			var who: String = "You" if e[4] == me else _player(e[4]).get("name", "Someone")
			if e[5] == SimGoal.Goal.TAKEN and sort == "trophy":
				overlay.note(at, "You have the trophy! Take it home" if e[4] == me else "%s has the trophy!" % who, Color("ffd23f"))
			elif e[5] == SimGoal.Goal.TAKEN and e[4] == me:
				overlay.note(at, "The ring is yours!", Color("ffd23f"))
			elif e[5] == SimGoal.Goal.SCORED and sort in COUNTED and sort != "paint" and e[6] == SimGoal.goal_need(snap.map, roster.mode, roster.players.size()) - 1:
				overlay.note(at, "You need one more!" if e[4] == me else "%s needs one more!" % who, Color("ffd23f"))
			elif e[5] == SimGoal.Goal.WON:  # this is what ended the round, not whoever fizzled before
				_kill = {"t": snap.t, "at": Shapes.at(e[2], e[3], 1.0), "event": e[0], "by": e[4], "who": NOBODY, "goal": sort}
				if snap.ph == Sim.Ph.OVER:
					_look_at_end()
				crowd.cheer(Crowd.LONG, e[4])
		Sim.Ev.SPARE:
			overlay.note(at, "One more go!" if e[5] == 0 and snap.get("twist", -1) == Twists.at("again") else "Spare wizard!" if e[5] == 0 else "The council objects!")
		Sim.Ev.MUDDLE:
			overlay.note(at, "Wrong way!")
		Sim.Ev.FUMBLE:
			overlay.note(at, "Oops!")
		Sim.Ev.KICK:
			overlay.note(at, "Kicked!")
		Sim.Ev.WALL:
			if e[5] == 0 and _broke != snap.round:  # once is enough. e[5] is 1 if a bulldozer did it
				_broke = snap.round
				overlay.note(at, "Flimsy wall!")
		Sim.Ev.SQUASH:
			overlay.note(at, "Flattened!")
		Sim.Ev.HUNT:
			match e[5]:
				1:
					if e[4] < 4: overlay.note(at, "Wrapped up!")
				2: overlay.note(at, "Freed by %s!" % ("you" if e[6] == me else _player(e[6]).get("name", "a friend")), Color("9be37a"))
				3: overlay.note(at, "Burst!")
				4: overlay.note(at, "Return to sender!", Color("9be37a"))
				5: overlay.note(at, "Too heavy for one!" if e[4] < 4 else "Nobody caught it!")
				6: overlay.note(at, "Right back at him!" if e[6] == roster.get("boss", -1) else "Here it comes again!", Color("9be37a") if e[6] == roster.get("boss", -1) else Color("ffd23f"))
				7: overlay.note(at, "No more gnomes!", Color("9be37a"))
		Sim.Ev.STUCK:
			overlay.note(at, "Stuck! Hop!" if e[4] == me else "Stuck!")
		Sim.Ev.SQUEAK:
			if e[4] == me:
				overlay.note(at, "Off the beat")
		Sim.Ev.BASS:
			overlay.note(at, "Bass drop!")
		Sim.Ev.DOUBLE:
			overlay.note(at, "Fake!")
		Sim.Ev.GHOST:
			overlay.note(at, "Now you're a ghost!" if e[4] == me else "Boo!", GraveLooks.PALE)
		Sim.Ev.RISE:
			overlay.note(at, "Back from the grave!")
		Sim.Ev.RESCUE:
			overlay.note(at, "You're back!" if e[4] == me else "%s is back!" % _player(e[4]).get("name", "A wizard"))
		Sim.Ev.BACK:
			if e[5] == 1:  # by cheese
				overlay.note(at, "You're back!" if e[4] == me else "%s is back!" % _player(e[4]).get("name", "A wizard"), Color("ffd23f"))
		Sim.Ev.BOWL:
			camera.shake(0.12)
			if e[4] > 1 and e[5]:
				overlay.note(at, "Another ball!" if e[4] == 2 else "%d balls!" % e[4], Color("ffd23f"))
		Sim.Ev.SPLASH:
			camera.shake(0.4 if e[4] == me else 0.25)
			var whose: String = "Your" if e[4] == me else _player(e[4]).get("name", "Someone") + "'s"
			overlay.note(at, "%s cauldron is closed!" % whose if e[6] >= Modes.BALL.spills else "%s soup!" % whose, Color("ffe36a"))
		Sim.Ev.OOP:
			overlay.note(at, "Alley-oop!")
		Sim.Ev.BOUNTY:
			overlay.note(at, "Got them! Full health", Color("ffd23f"))
		Sim.Ev.FIVE:
			overlay.note(at, "High five!")
		Sim.Ev.CHOMP:
			overlay.note(at, "Chomp!")
		Sim.Ev.STEAL:
			var what: String = Cards.LIST[clampi(e[5], 0, Cards.LIST.size() - 1)].name
			overlay.note(at, "You stole %s!" % what if e[4] == me else "%s stole your %s!" % [_player(e[4]).get("name", "Someone"), what] if e[6] == me else "Stole %s!" % what)
		Sim.Ev.DEAL:
			overlay.note(at, "You swapped health!" if me in [e[4], e[5]] else "Health swapped!")
		Sim.Ev.FAME:
			overlay.note(at, "You're famous! Bolts love you!" if e[4] == me else "Famous!", Color("ffd23f"))
		Sim.Ev.OWE:
			if me in [e[4], e[5]]:
				overlay.note(at, "You owe %s! Hit someone!" % _player(e[5]).get("name", "someone") if e[4] == me else "Owes you!", Color("ffd23f"))
		Sim.Ev.SHARK:
			overlay.note(at, "Chomp! Time's up!" if e[4] == me else "Chomp!", Color("ffd23f"))
		Sim.Ev.TIP:
			if tanks.has(e[4]): tanks[e[4]].tip()
			if e[4] == me:
				overlay.note(at, "Ward ready!")
		Sim.Ev.PAIN:
			if me in [e[4], e[5]]:
				overlay.note(at, "Ow! Shared pain!")
		Sim.Ev.PICNIC:
			if _in_sight(Vector2(e[2], e[3])):
				overlay.note(at, "Picnic! Bring an enemy" if e[5] == 0 else "Picnic's over")
		Sim.Ev.LOAN:
			overlay.note(at, "Borrowed: %s" % Cards.LIST[mini(e[5], Cards.LIST.size() - 1)].name)
		Sim.Ev.FIND:
			if e[2] or e[3]:  # the ones between battles have no place
				overlay.note(at, Treasures.LIST[mini(e[5], Treasures.LIST.size() - 1)].name + "!", Color("ffd23f"))
		Sim.Ev.DIE:
			if not _kill.has("goal") and (snap.ph != Sim.Ph.OVER or Modes.back(roster.get("mode", 0)) == 0.0):  # where tanks come back, the last one to fizzle didn't end the round
				_kill = {"t": snap.t, "at": Shapes.at(e[2], e[3], 1.0), "event": e[0], "by": e[5], "who": e[4]}
			if snap.ph == Sim.Ph.OVER and _kill:
				_look_at_end()
			crowd.cheer(Crowd.LONG if snap.ph == Sim.Ph.FIGHT else 3.0, e[5])
			var gone: String = _player(e[4]).get("name", "Someone")
			var by: String = _player(e[5]).get("name", "") if e[5] < 4 else ""
			var text := Why.words(knocks.why(e[4]), gone, by)
			if by and e[6] == 2: text += " again"
			elif by and e[6] > 2: text += " again (%d times!)" % e[6]
			overlay.note(at, text)


## A boss's parcel or crate on its way (see sim_hunt.gd), and one line on what to do about it.
func _draw_hunt(h: Array, giant: Dictionary, list: Array, dt: float, time: float) -> void:
	overlay.crate = {}
	overlay.order = ""
	var on := Vector2.ZERO
	var wrapped: Array = []
	for q in list:
		if h and q.c == h[1] and not q.has("double"):
			on = Vector2(q.x, q.y)
		if q.alive and q.get("parcel", false) and not q.has("double"):
			wrapped.append(q.c)
	boss_view.pose_hunt(h, on, Vector2(giant.get("x", 640.0), giant.get("y", 360.0)), dt, time)
	if roster.boss < 0 or _replaying:
		return
	var alive: bool = snap.tanks.any(func(p): return p.c == me and p.alive)
	var crate: bool = h and h[0] == Sim.Team.CRATE
	if crate:
		overlay.crate = {"at": boss_view.mark_at(), "text": "%d of 2" % mini(2, h[3]), "colour": Color("9be37a") if h[3] >= 2 else Color("ffd23f")}
	var gang: bool = h and h[0] == Sim.Team.GANG
	if gang and giant:
		overlay.crate = {"at": Shapes.at(giant.x, giant.y, 0.0), "text": "%d left" % h[3], "colour": Color("ffd23f")}
	if not alive:
		return
	if me == roster.boss:
		overlay.order = "Keep them away from your crate!" if crate else "Guard your gnomes!" if gang else ""
	elif wrapped.has(me):
		overlay.order = "Wrapped up! Tap any button to wriggle out, or wait for a friend"
	elif wrapped:
		overlay.order = "Free %s: shoot the parcel or drive into it" % _player(wrapped[0]).get("name", "your friend")
	elif crate:
		overlay.order = "Two of you under the crate throw it back at the boss"
	elif gang:
		overlay.order = "Split up and break all his gnomes in time"
	elif _giant_snow():
		overlay.order = "Everyone shoot the giant snowball: it rolls back at the boss"
	elif h and h[1] == me:
		overlay.order = "The boss wants to wrap you up. Turn away or hop!"


## Whether a giant snowball is rolling at the hunters.
func _giant_snow() -> bool:
	for i in range(0, snap.bolts.size(), 5):
		if snap.bolts[i + 3] == roster.boss and snap.bolts[i + 4] >= BossView.SNOW:
			return true
	return false


## The boss is heavier than everyone else, and falls harder.
func _boss_did(e: Array, at: Vector3) -> void:
	if Sim.Ev.find_key(e[1]) == "BOSS" and e[5] == 2:
		show.enrage(tanks.get(e[4]))
	match e[1]:
		Sim.Ev.CAST, Sim.Ev.HIT:
			spells.boss_shot(at, e[4], e[1] == Sim.Ev.HIT)
			if e[1] == Sim.Ev.HIT:
				camera.shake(0.3)
		Sim.Ev.LAND:
			spells.slam(at, 1.2, e[4])
			camera.shake(0.45)
		Sim.Ev.DIE:
			show.beaten(at, e[4], tanks.get(e[4]))


## Under Lights Out, news about the golden hat must not give away where it is.
func _in_sight(at: Vector2) -> bool:
	if not roster.get("rules", []).has(Cards.at("fog")):
		return true
	return snap.tanks.any(func(p): return p.c == me and p.alive and at.distance_to(Vector2(p.x, p.y)) < 260.0)


# --- replay of the last kill ---

func _set_replay(on: bool) -> void:
	if on == _replaying:
		return
	_replaying = on
	_felt.clear()  # health jumps back to what it was
	show.clear()
	moves.clear()
	knocks.clear()
	pieces.clear()
	firsts.clear()
	if snap.get("ph", -1) != Sim.Ph.OVER or _replaying:  # there is no snapshot any more for somebody who goes to the menu during a replay
		goals.clear()
	_call(ui, "set_replay", [on])
	_call(audio, "set_replay", [on])
	if on:
		spells.clear()
		party.clear()
		gallery.clear()


## Returns the time to draw while replaying, or -1.
func _replay_time() -> float:
	if snap.ph != Sim.Ph.OVER or _kill.is_empty():
		return -1.0
	if roster.players.all(func(p): return p.half < Modes.need(roster.mode, roster.players.size())):  # no point yet: straight on to the next round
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
	var at := from + since * 0.62
	if _match_won() and at > _kill.t - 300.0:  # the winning one goes slower from just before the knockout
		at = _kill.t - 300.0 + (since - 950.0 / 0.62) * 0.3
	return minf(at, _kill.t + 420.0)


# --- drawing ---

func _mix(a: float, b: float, k: float) -> float:
	return b if absf(b - a) > 150.0 else lerpf(a, b, k)  # don't smooth a jump across the arena


## Puts `q` where a tank is between two updates, `k` of the way from `o` to `p`. A jump isn't smoothed.
static func _between(q: Dictionary, o: Dictionary, p: Dictionary, k: float) -> void:
	if Vector2(o.x, o.y).distance_to(Vector2(p.x, p.y)) >= Sim.SWAP_FROM:
		k = 1.0
	q.x = lerpf(o.x, p.x, k)
	q.y = lerpf(o.y, p.y, k)
	q.h = lerp_angle(o.h, p.h, k)
	q.q = lerp_angle(o.q, p.q, k)
	q.air = lerpf(o.air, p.air, k) if absf(o.air - p.air) < 0.5 else p.air


## Shakes the controller when my tank is hurt or destroyed.
func _feel(alive: bool, fight: bool) -> void:
	var hp := 0.0
	var fading := false  # a ghost's health is the time it has left
	if alive:
		for p in snap.tanks:
			if p.c == me and p.alive:
				hp = p.hp
				fading = p.ghost
	if fight and hp < _hp - 1.0 and not fading:
		if hp <= 0.0:
			ui.pad.shake(0.8, 1.0, 0.45)
		else:
			ui.pad.shake(0.4, 0.35, 0.16)
	_hp = hp


## Shows every hit on the tank that took it: a flinch, a flash and flying chips, more for a harder hit. It goes by the
## health in the updates, so it works the same for the host, for guests and in replays, and nothing extra is sent.
func _show_hits(from: Array, on: bool) -> void:
	for p in from:
		if not p.alive or not on or p.ghost:
			_felt.erase(p.c)
			continue
		var speed := Vector2(p.vx, p.vy)
		var was: Array = _felt.get(p.c, [p.hp, speed])
		_felt[p.c] = [p.hp, speed]
		var lost: float = was[0] - p.hp
		var view: TankView = tanks.get(p.c)
		if lost < 2.5 or not view or not view.visible:
			continue
		var way: Vector2 = speed - was[1]
		way = way.normalized() if way.length() > 25.0 else Vector2.ZERO
		view.hurt(lost, way)
		spells.hurt(view.position + Vector3(0, 1.2 * view.scale.x, 0), p.c, lost * (1.5 if p.c == roster.boss else 1.0), way)
		if p.c == me:
			var hard := clampf(lost / 40.0, 0.2, 1.0)
			camera.shake(0.12 + 0.3 * hard)
			camera.kick(Vector3(way.x, 0, way.y), 0.5 * hard)
			overlay.sting(hard)
		_call(audio, "hurt", [p.c, lost, p.c == me, view.position])


## Dots show where the shot will go, and the mouse pointer is a crosshair. `from` is where my tank is, if it still fights, and `clock`
## the time at which the walls are drawn.
func _help_aim(on: bool, from: Vector2, clock: float) -> void:
	overlay.aim = PackedVector3Array()
	var mouse_on: bool = on and not ui.pad.active and not ui.stopped() and not ui.pause.visible and ui.sheet() == null
	Crosshair.point(me if mouse_on else -1, get_window().size.y)
	if not on or not ui.options.aim_line:
		return
	var p := _player(me)
	var stats := Modes.shown_stats(Cards.held_by(p), roster.rules, roster.custom, me == roster.boss)
	if stats.shed and _flowers(me):  # they cast, and not from where the tank is
		return
	var way := Crosshair.path(from, _aim, stats, snap.map, snap.broken, clock, roster.rules.has(Cards.at("wrap")))
	for at: Vector2 in way[0]:
		overlay.aim.append(Shapes.at(at.x, at.y, Crosshair.HIGH))
	overlay.aim_turn = way[1]


func _flowers(c: int) -> bool:
	for i in range(2, snap.mines.size(), 3):
		if snap.mines[i] == c + Sim.Thing.FLOWER * 8:
			return true
	return false


## How far an invisible tank fades for this player: 1 is gone. You see yourself, your teammate and whoever is right next to you.
## So does anyone who is only watching.
func _unseen(q: Dictionary, mine: Vector2) -> float:
	if q.c == me or mine.x < 0.0 or Modes.mates(roster.mode, me, q.c) or (roster.boss >= 0 and me != roster.boss and q.c != roster.boss):
		return 0.5
	return clampf(mine.distance_to(Vector2(q.x, q.y)) / Sim.NEAR, 0.6, 1.0)


## Where the camera should look during a fight. The whole arena shows in the dark, or it would give away who is hiding,
## without edges, where a tank can be on both sides at once, and in the practice round, which points at things all over.
## `mine` is where this player's tank is. While a tank hides from it, the arena shows whole too.
func _in_view(list: Array, fight: bool, mine: Vector2) -> PackedVector3Array:
	var out := PackedVector3Array()
	if fight and ui.options.close_up and not sim is LessonSim and not ["wrap", "fog", "hide"].any(func(id): return roster.rules.has(Cards.at(id))):
		if list.any(func(q): return q.hidden and _unseen(q, mine) >= 1.0):
			return out
		for q in list:
			out.append(Shapes.at(q.x, q.y))
		for p in snap.tanks:
			if p.get("down", false):
				out.append(Shapes.at(p.x, p.y))
		for q in snap.get("balls", []):
			out.append(Shapes.at(q[0], q[1]))
		if gallery.out and mouse.body:
			out.append(Shapes.at(mouse.body.pos.x, mouse.body.pos.y))
		for q in snap.get("pots", []):
			if q[0] == me:  # one's own cauldron stays in sight
				var at := SimBall.corner(q[1])
				out.append(Shapes.at(at.x, at.y))
		var things: PackedInt32Array = snap.mines
		var goal: Array = snap.get("goal", [])
		if goal:  # and what this map is about
			out.append(Shapes.at(goal[0], goal[1]))
			if Maps.LIST[snap.map].win.kind == "bells":
				var bell: Vector2 = Maps.spec(snap.map, goal[3]).at
				out[-1] = Shapes.at(bell.x, bell.y)
			elif goal[2] == me + 1 and Maps.LIST[snap.map].win.kind == "trophy":  # and the way home, clear of the buttons in that corner
				out.append_array([Shapes.at(0, 0), Shapes.at(0, Sim.H)])
			for q in goal[6]:  # my next gate, or the stars I still need
				if q[0] == me and Maps.LIST[snap.map].win.has("spots"):
					for i in Maps.LIST[snap.map].win.spots.size():
						if q[3] >> i & 1:
							var spot := SimGoal.goal_dry(Maps.LIST[snap.map].win.spots[i], snap.lava)
							out.append(Shapes.at(spot.x, spot.y))
		if out and things.size() > 2 and things[2] >> 3 == Sim.Thing.HAT:  # everyone wants to see where the golden hat lies
			out.append(Shapes.at(things[0], things[1]))
	return out


## Spectators around the arena, more and more of them toward the end of a match. None in the lobby and the solo adventure.
func _show_crowd(dt: float, time: float) -> void:
	if snap.ph == Sim.Ph.LOBBY or roster.has("quest"):
		crowd.clear()
		return
	if snap.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT]:
		crowd.seat(ui.stakes(), roster.players, maxf(arena.ground(), -0.4), ui.boss() >= 0)
	crowd.pose(dt, time)


## The podium takes the arena's place until the next round, the lobby or the title.
func _start_podium() -> void:
	_end_podium()
	_clear_view()
	podium = Podium.new(camera, spells, ui)
	add_child(podium)


## Takes the arena, the tanks and everything drawn over them away. _draw_game() brings them back.
func _clear_view() -> void:
	boss_view.hide()
	team_view.hide()
	ball_view.hide()
	goal_view.hide()
	overlay.bars.clear()
	overlay.saves.clear()
	overlay.mice.clear()
	overlay.aim = PackedVector3Array()
	overlay.hint = ""
	gallery.clear()
	mouse.clear()
	mice_view.clear()
	overlay.cross = {}
	ui.hud.set_bonks(-1)
	overlay.order = ""
	overlay.crate = {}
	boss_view.pose_snow([], 0.0)
	spells.clear()
	party.clear()
	spells.pose([], PackedInt32Array(), 0.0, 0.0)
	_drop_tanks()
	_call(arena, "clear")
	crowd.clear()


func _drop_tanks() -> void:
	for views: Dictionary in [tanks, stand_ins]:
		for c in views:
			views[c].queue_free()
		views.clear()


func _end_podium() -> void:
	if podium:
		remove_child(podium)  # at once, or it takes the camera back this frame
		podium.queue_free()
		podium = null
		camera.let_go()


## Plays the solo adventure's story, "intro" or "ending", and calls `after` once it is over or skipped.
## The intro only plays the first time on a computer, unless `again`. Nothing of the game itself changes meanwhile.
func tell(kind: String, after: Callable, again := false) -> void:
	if story:
		story.skip()
	if kind == "intro" and not again and Story.seen():
		after.call()
		return
	if title:
		remove_child(title)
		title.queue_free()
		title = null
	_end_podium()
	_clear_view()
	overlay.hide()
	ui.hide()
	story = Story.new(camera, spells, ui, kind)
	story.sound.connect(func(noise): _call(audio, "ui", [noise]))
	story.finished.connect(func():
		_end_story()
		after.call())
	add_child(story)


func _end_story() -> void:
	if not story:
		return
	remove_child(story)
	story.queue_free()
	story = null
	spells.clear()
	party.clear()
	overlay.show()
	ui.show()
	camera.let_go()
	if mode == "menu" and not title:
		_show_title()


## Keeps `host_t` going evenly. Single updates come early or late, and the music, the ring of a Tour Van and what counts as
## on the beat may not jump about with them.
func _keep_clock(dt: float) -> void:
	if mode != "guest" or _lead == INF:
		host_t = -1.0
		return
	var want := _now + _lead
	host_t += dt * 1000.0
	if absf(want - host_t) > CLOCK_JUMP:
		host_t = want
	else:
		var most := maxf(20.0, absf(want - host_t) * 3.0 - 120.0) * dt  # hurries only when far off, which is just after joining
		host_t += clampf(want - host_t, -most, most)


## Moves the bolts that come at a guest's own tank to where they will be when anything it does now reaches the host. Everything
## else on a guest's screen is a little old, and by that its tank would be hit by bolts that still look far away. The nearer a
## bolt, the closer to its true place. One that has reached my tank stays on it, even if the tank drives on, until the host has
## got to that moment too and says what became of it.
## `bolts` holds [id, x, y, colour, radius] of each.
func _bring_near(bolts: Array, mine: Vector2) -> Array:
	var lead := clampf(host_t - snap.t, 0.0, 400.0) / 1000.0
	var before: Dictionary = history[-2]
	if _near_t != snap.t or _near_n != snap.bolts.size() + before.bolts.size():  # the same for every frame until there is news
		_near_t = snap.t
		_near_n = snap.bolts.size() + before.bolts.size()
		_free.clear()
		_newest.clear()
		for i in range(0, snap.bolts.size(), 5):
			_newest[snap.bolts[i]] = i
		_was.clear()
		for i in range(0, before.bolts.size(), 5):
			_was[before.bolts[i]] = i
		for id in _touching.keys():
			if not _newest.has(id) and not _was.has(id):
				_touching.erase(id)
	var since: float = (snap.t - before.t) / 1000.0
	if since <= 0.0 or since > 0.25:
		return bolts
	var whole: bool = snap.get("more", 0) == 0 and not snap.get("torn", false)
	var walls := _solids(_now).filter(func(w): return w.touches(mine, HERE[1]))
	var blown := Sim.blown(snap.t / 1000.0, since, lead) if roster.get("rules", []).has(Cards.at("wind")) else Vector2.ZERO
	var out := []
	for b in bolts:
		var at := Vector2(b[1], b[2])
		var far := at.distance_to(mine)
		if b[3] == me or b[3] - 4 == Sim.Kind.BALL or b[3] == 4 or _mates(b[3], me) or far > 700.0:
			out.append(b)
			continue
		if _touching.has(b[0]) and snap.t < _touching[b[0]][0] + 50.0 and (_newest.has(b[0]) or not whole):
			var on: Vector2 = mine + _touching[b[0]][1]
			out.append([b[0], on.x, on.y, b[3], b[4]])
			continue
		if not _newest.has(b[0]):
			if not whole or far > HERE[0]:  # it has hit something, and right here that shows at once
				out.append(b)
			continue
		var i: int = _newest[b[0]]
		var now := Vector2(snap.bolts[i + 1], snap.bolts[i + 2])
		if not _was.has(b[0]):
			out.append(b)
			continue
		var step := now - Vector2(before.bolts[_was[b[0]] + 1], before.bolts[_was[b[0]] + 2])
		if step.length() > 150.0:  # round the edge of the arena
			out.append(b)
			continue
		var to := _flown(b[0], now, step / since + blown, lead, float(b[4]), walls, mine, b[3] < 4 and _flies_on(b[3]))
		var k := 1.0 - smoothstep(HERE[0], HERE[1], to.distance_to(mine))
		at = at.lerp(to, k)
		out.append([b[0], at.x, at.y, b[3], b[4]])
	return out


## Whether this player's bolts fly on through tanks, so that mine must not hold them up.
func _flies_on(c: int) -> bool:
	var cards := Cards.held_by(_player(c))
	if not _through.has(c) or _through[c][0] != cards:
		var s := Modes.stats(cards, [], roster.get("custom", Custom.normal()))
		_through[c] = [cards, s.wave > 0 or s.through > 0]
	return _through[c][1]


## Where a bolt gets to that flies on for `lead` seconds: no further than the first wall, or the edge of my tank.
func _flown(id: int, from: Vector2, vel: Vector2, lead: float, r: float, walls: Array, mine: Vector2, on := false) -> Vector2:
	var far := vel.length() * lead
	if far < 1.0:
		return from
	var dir := vel.normalized()
	var along := (mine - from).dot(dir)
	var beside := (mine - from - dir * along).length()
	var touch: float = pred.s.r + r
	if along > 0.0 and beside < touch and not pred.out_of_reach() and not on:
		var edge := maxf(0.0, along - sqrt(touch * touch - beside * beside))
		if far >= edge and not _touching.has(id) and (not _free.has(id) or _free[id] >= edge):
			_touching[id] = [host_t, from + dir * edge - mine]
		far = minf(far, edge)
	if (from + dir * far - mine).length() < HERE[1]:
		if not _free.has(id):
			_free[id] = _way_free(from, dir, vel.length() * 0.4, walls)
		far = minf(far, _free[id])
	return from + dir * far


## How far a bolt can fly before it meets a wall. One that is inside a wall already flies through them.
func _way_free(from: Vector2, dir: Vector2, far: float, walls: Array) -> float:
	var gone := 0.0
	while gone < far:
		for w: Maps.Solid in walls:
			if w.touches(from + dir * gone, 1.0):
				return INF if gone == 0.0 else gone - 16.0
		gone += 16.0
	return INF


func _draw_game(dt: float) -> void:
	var time := _now / 1000.0
	if podium:
		_call(audio, "follow", [snap, roster, me])
		_call(ui, "refresh", [snap, roster])
		return
	var replay := _replay_time()
	var a := snap
	var b := snap
	var k := 1.0
	_view_t = _now - _clock_off - _delay if mode == "guest" else float(snap.t)
	if replay >= 0.0 or (mode == "guest" and history.size() > 1):
		var t := replay if replay >= 0.0 else _view_t
		var i := history.size() - 1
		while i > 0 and history[i - 1].t > t:
			i -= 1
		b = history[i]
		a = history[maxi(0, i - 1)]
		if b.get("more", 0) > 0:
			_fly_on(b, a, history[maxi(0, i - 2)])
		k = 1.0 if a.t == b.t else clampf((t - a.t) / float(b.t - a.t), 0.0, 1.25)
		if replay >= 0.0:
			for e in b.events:
				if _replay_seen == 0:
					_replay_seen = e[0]
				if e[0] > _replay_seen:
					_replay_seen = e[0]
					_happen(e, true)
			var see: Vector3 = _kill.at
			for p in b.tanks:
				if p.c == _kill.by and p.alive and _kill.who != roster.boss:  # whoever did it belongs in the picture too, but a falling boss needs all of it
					see = see.lerp(Shapes.at(p.x, p.y, 1.0), 0.4)
			camera.look_near(see + Vector3(0, 0, 2.0), clampf(1.0 - _kill.at.distance_to(see) * 0.045, 0.45, 0.8), 0.45)  # a little higher in the picture, clear of the banner

	var rules: Array = roster.rules
	var fight: bool = snap.ph == Sim.Ph.FIGHT
	var wanted := Twists.ahead(roster.players, roster.mode) if fight and snap.get("twist", -1) == Twists.at("wanted") else -1
	_keep_clock(dt)
	_delay = move_toward(_delay, clampf(70.0 + _late, DELAY[0], DELAY[1]), dt * 60.0)
	ui.lag = (ping + _delay) / 1000.0
	slip *= exp(-(12.0 if _pace() == 1.0 else 1.5) * dt)  # in slow motion, sliding back at full speed would look like a jump
	for way in _slips:
		_slips[way] *= exp(-12.0 * dt)
	if pred and (_can_drive() or snap.ph == Sim.Ph.COUNT) and net.silence() < 1.0 and _still <= STILL and not _held:  # without the host there is nobody to play with
		pred.move = _move_keys()
		_drive(dt, _now)
		if sent:
			_recoil(sent[-1], dt)
		_dig(dt)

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
		_between(q, o, p, k)
		if p.c == me and replay < 0.0:
			if pred:
				q.x = pred.pos.x + slip.x
				q.y = pred.pos.y + slip.y
				q.h = pred.h
				q.air = pred.air / pred.s.hop_t
				q.ward = q.ward or pred.guard
				if mode == "guest" and not pred.s.castle and not pred.s.sub and not pred.s.clock:
					q.ward = _shielded()
			q.q = _aim
			mine = Vector2(q.x, q.y)
		list.append(q)
	var fakes: Array = b.get("doubles", [])
	if mode == "guest" and pred and replay < 0.0:  # mine move with me, so they can't be as late as the rest
		fakes = fakes.filter(func(d): return d.c != me)
		fakes.append_array(_doubles_now(b.get("doubles", [])))
	for d in fakes:  # like the real one in everything but where it is
		var real := list.filter(func(q): return q.c == d.c and not q.has("double"))
		if real.is_empty() or Vector2(real[0].x, real[0].y).distance_to(Vector2(d.x, d.y)) < 9.0:
			continue
		var q: Dictionary = real[0].duplicate()
		var was: Array = a.get("doubles", []).filter(func(o): return o.c == d.c and o.mirror == d.mirror)
		_between(q, was[0] if was and not d.has("mine") else d, d, k)
		q.double = d.c * 4 + d.mirror
		list.append(q)

	var dark: bool = rules.has(Cards.at("fog")) and fight and mine.x >= 0.0
	var goal: Array = b.get("goal", [])
	var most := SimGoal.goal_need(b.map, roster.mode, roster.players.size()) if goal else 0
	var sort: String = Maps.LIST[b.map].win.kind if goal else ""
	if sort == "pinata":  # nobody counts a hundred and sixty
		most = 5
	var reached := {}  # colour slot -> how far it is, 0 to 1
	for q in goal[6] if goal else []:
		reached[q[0]] = q[1] / 200.0
	overlay.bars.clear()
	overlay.saves.clear()
	overlay.mice.clear()
	if snap.ph != Sim.Ph.OVER:  # the end of a round is shown from where it happened
		camera.follow(_in_view(list, fight, mine))
	var swinging := false
	for i in range(3, b.bolts.size(), 5):
		swinging = swinging or b.bolts[i] == 4 + Sim.Kind.BALL
	spells.anchor = Vector3.INF
	spells.flying = []
	var flown: Array = a.get("shields", [])
	var flying: Array = b.get("shields", [])
	for i in flying.size():
		var at := Vector2(flying[i][1], flying[i][2])
		if flown.size() == flying.size() and flown[i][0] == flying[i][0]:
			var from := Vector2(flown[i][1], flown[i][2])
			at = from.lerp(at, k) if from.distance_to(at) < Sim.SWAP_FROM else at
		var slot: int = flying[i][0] & 7
		var what: int = flying[i][0] >> 3
		var look: String = "stuck" if what == Sim.Flying.STUCK else "soul" if what == Sim.Flying.SOUL else FLIERS[what] if FLIERS.has(what) else "spikes" if _player(slot).get("cards", []).has(Cards.at("edges")) else ""
		var way := _heads(flying[i], flown) if FLIERS.has(what) else 0.0
		spells.flying.append([slot, look, Shapes.at(at.x, at.y, 1.0), way])
	# The map's moving pieces are drawn at the time of my own tank, which is ahead of the other tanks, or else of those tanks.
	var theirs := lerpf(a.t, b.t, minf(k, 1.0))
	if replay < 0.0:
		_ahead = pred_t - theirs if pred else _ahead * exp(-4.0 * dt)
	var clock := (replay if replay >= 0.0 else theirs + _ahead) / 1000.0
	var beat_clock := host_t / 1000.0 if host_t >= 0.0 and replay < 0.0 else clock
	if mode == "guest" and replay < 0.0 and pred:
		_clear_walls(list, clock)
	var here := {}
	var guests := []  # for party_view.gd
	if _tracks_of != (replay >= 0.0):
		_tracks_of = replay >= 0.0
		_tracks.clear()
	var treads := []  # for the mice
	var giant := {}
	var giant_r := 0.0
	for q in list:
		var fake: bool = q.has("double")
		var views := stand_ins if fake else tanks
		var key: int = q.double if fake else q.c
		here[Vector2i(int(fake), key)] = true
		var info := _player(q.c)
		var cards: Array = Cards.held_by(info)
		var stats := Modes.shown_stats(cards, rules, roster.custom, q.c == roster.boss)
		var r: float = Sim.puffed(stats.r, q.puff)
		q.ground = _ground(q.c, Vector2(q.x, q.y)) if q.air <= 0.0 and not q.get("ghost", false) else Rink.BARE
		if stats.truck and fight and replay < 0.0 and q.air <= 0.0:
			rink.follow(Vector2(q.x, q.y), snap.map)
		if stats.van:  # how far its ring has closed
			q.beat = Beat.through(beat_clock, Sim.beat_of(Beat.track(roster.mode, roster.boss, roster.get("boss_kind", -1), roster.target, roster.players, snap.get("twist", -1)), stats.rate))
		var view: TankView = views.get(key)
		var look := Looks.clean(ui.look if q.c == me and mode != "menu" else info.get("look", []))  # mine at once, without asking the host
		if not view or view.cards != cards or view.look != look:
			if view:
				view.queue_free()
			view = TankView.new(q.c, cards, look)
			view.last_pos = Shapes.at(q.x, q.y)
			add_child(view)
			views[key] = view
			spells.wear(q.c, cards)
			spells.looks[q.c] = look
		view.set_team(Modes.side(roster.mode, q.c))
		_call(view, "set_boss", [q.c == roster.boss, roster.get("boss_kind", 0)])
		q.wind = b.get("wind", 0.0) if q.c == roster.boss else 0.0
		view.set_mine(q.c == me and not fake)
		view.set_rules(rules)
		q.fuse = b.fuse
		q.clock = lerpf(a.t, b.t, k) / 1000.0  # what Sim.pans() needs
		q.pans = stats.pan
		q.swinging = swinging
		if swinging and cards.has(Cards.at("wrecking")):
			spells.anchor = Shapes.at(q.x, q.y)
		view.pose(q, r, dt, time)
		var gone := _unseen(q, mine) if q.hidden and replay < 0.0 else 0.0
		_call(view, "set_hidden", [gone])
		view.visible = gone < 1.0 and (not dark or q.c == me or mine.distance_to(Vector2(q.x, q.y)) < 260.0)
		if stats.train and not fake:
			_draw_train(q, stats, r, view.visible and not q.ghost)
		if q.air <= 0.0 and not q.ghost and not q.hidden:
			treads.append([Vector2(q.x, q.y), r, q.c, Vector2(q.vx, q.vy).length()])
		if not fake:
			guests.append({"c": q.c, "at": Vector2(q.x, q.y), "up": view.position.y, "seen": view.visible, "famous": q.famous, "owing": q.owing, "ghost": q.ghost})
		if view.visible and q.c == roster.boss:
			giant = q
			giant_r = r
		var below: bool = stats.sub > 0.0 and q.streak > 0
		if view.visible and replay < 0.0 and not (below and q.c != me) and not (q.c == roster.boss and show.arriving()):
			overlay.bars.append({"c": q.c, "at": Shapes.at(q.x, q.y + r + 12.0, 0.0), "hp": q.hp, "max": q.max, "ward_cd": q.ward_cd, "hop_cd": q.hop_cd,
				"left": ceili((1.0 - q.worn) * Modes.hold(snap.get("twist", -1))) if q.hat else ceili((1.0 - reached.get(q.c, 0.0)) * most) if sort == "ring" and goal[2] == q.c + 1 else 0,
				"gems": roundi(reached.get(q.c, 0.0) * most) if sort in COUNTED else 0, "gems_of": most if sort in COUNTED else 0, "wide": q.c == roster.boss, "wanted": q.c == wanted, "team": Modes.side(roster.mode, q.c), "mine": q.c == me and fight and not fake, "you": q.c == me and snap.ph == Sim.Ph.COUNT and not fake, "ghost": q.ghost, "name": "" if fight else info.get("name", "")})
	var sulking: bool = fight and replay < 0.0 and me >= 0 and not here.has(Vector2i(0, me)) and rules.has(Cards.at("sore"))
	_feel(here.has(Vector2i(0, me)) and replay < 0.0, fight)
	_help_aim(fight and replay < 0.0 and mine.x >= 0.0, mine, clock)
	var haunting: bool = fight and replay < 0.0 and b.tanks.any(func(q): return q.c == me and q.alive and q.ghost)
	var waiting: bool = fight and replay < 0.0 and me >= 0 and Modes.back(roster.mode) > 0.0 and not here.has(Vector2i(0, me))  # it happens several times a round, so it is said quietly
	overlay.hint = ("You're back in a moment. Until then, hold fire to drop rocks" if waiting else "Hold fire to drop rocks on whoever got you") if sulking else "You're back in a moment" if waiting else "Hit anyone to come back to life. One hit ends you!" if haunting else "The floor is about to jump. Hop!" if fight and b.quake > 0.0 and b.quake < 1.3 else _hint(b) if fight and replay < 0.0 and _hint(b) else ("D-pad picks a button, %s presses it, %s goes back to driving" % [ui.pad.label("a"), ui.pad.label("b")] if ui.pad.active and snap.ph == Sim.Ph.LOBBY and not _typing() else "")
	_heckle(fight and replay < 0.0 and mode != "solo" and me >= 0 and not here.has(Vector2i(0, me)) and Sim.gallery_open(roster.mode, rules) and snap.tanks.any(func(q): return q.c == me and not q.alive), dt)
	_run_mice(fight and replay < 0.0, a, b, k, treads, mine, dt, time)
	if gallery.out and overlay.hint == "" and mouse.ever < 8 and _toward(me) >= 0:
		overlay.hint = "You're a mouse now! Eat %d cheeses to come back to life. Getting squashed costs you one." % Sim.ENOUGH
	for i in 2:
		var views: Dictionary = [tanks, stand_ins][i]
		for c in views.keys():
			if not here.has(Vector2i(i, c)):
				views[c].queue_free()
				views.erase(c)

	if roster.boss >= 0:
		var boss := {}
		var others := []
		for q in list:
			if q.c == roster.boss:
				boss = q
			elif not q.has("double"):
				others.append(tanks[q.c])
		show.pose(boss, tanks.get(roster.boss), others, fight, ui.options.close_up, dt)
	boss_view.pose(giant, b, giant_r, time)
	moves.pose(dt)
	knocks.pose(dt)
	_draw_hunt(b.get("hunt", []) if fight else [], giant, list, dt, time)
	_show_team(b, list, fight, mine, dark, time)
	var rolling := []
	var rolled: Array = a.get("balls", [])
	for i in b.get("balls", []).size():
		var to: Array = b.balls[i]
		var at := Vector2(to[0], to[1])
		if i < rolled.size() and rolled[i][2] == to[2]:
			var from := Vector2(rolled[i][0], rolled[i][1])
			at = from.lerp(at, k) if from.distance_to(at) < Sim.SWAP_FROM else at
		rolling.append([at, to[2] > 0])  # in the dark it carries a light, see arena_view.gd
	if rolling and mode == "guest" and fight and replay < 0.0 and pred and mine.x >= 0.0 and history.size() > 1 and net.silence() < 0.5:
		rolling = ball_ahead.pose(rolling, snap, pred, roster.get("rules", []), _solids(_now), clampf(host_t - snap.t, 0.0, 400.0) / 1000.0, dt)
	ball_view.pose(rolling, b.get("pots", []), dt, time)
	_point_out(b, time)

	goal_view.pose(b.get("goal", []), b.map, list, me, b.ph == Sim.Ph.COUNT, b.lava, func(at: Vector2): return dark and mine.distance_to(at) > 260.0, dt, time)
	overlay.tips.clear()
	if fight and replay < 0.0 or b.ph == Sim.Ph.COUNT:
		overlay.tips.append_array(goal_view.tips)
	overlay.low_top = ui.hud.objective.bottom()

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
	if mode == "guest" and fight and replay < 0.0 and pred and mine.x >= 0.0 and history.size() > 1 and net.silence() < 0.5:
		bolts = _bring_near(bolts, mine)
	_show_hits(b.tanks if replay >= 0.0 else snap.tanks, fight or snap.ph == Sim.Ph.OVER)
	var things: PackedInt32Array = b.mines
	if dark and things.size() > 2 and things[2] >> 3 == Sim.Thing.HAT and mine.distance_to(Vector2(things[0], things[1])) > 260.0:
		things = things.slice(3)
	spells.pose(bolts, things, dt, time)
	boss_view.pose_snow(bolts.filter(func(o): return o[4] >= BossView.SNOW) if roster.boss >= 0 and Modes.boss_mode(roster.mode) else [], dt)
	party.pose(guests, rules.has(Cards.at("rope")) and snap.ph != Sim.Ph.LOBBY, rules.has(Cards.at("wrap")), things, mine if dark else Vector2.INF, dt, time)
	var walls := b
	if replay < 0.0 and (_mine or _rise):  # what I broke myself is gone at once, though all I see of the others is a little old
		walls = b.duplicate()
		walls.broken = _doors_at(walls.broken | _mine, _now)
	_call(arena, "setup", [b.map, rules, walls.broken])
	_call(arena, "set_ice", [rink.bits, dt])
	_call(arena, "pose", [walls, dt, time, mine, clock])
	_show_crowd(dt, time)
	pieces.follow(b.map, walls.broken, clock, mine, dt)
	goals.pose(dt)
	firsts.pose(dt)
	goals.trail(tanks.get(goal[2] - 1) if goal and sort == "trophy" and goal[2] else null, dt)
	_call(audio, "follow", [b, roster, me, beat_clock])
	_call(ui, "refresh", [snap, roster])


## A Little Train's wagons roll where it was seen to drive, so its own player's never lag behind the engine.
func _draw_train(q: Dictionary, stats: Dictionary, r: float, seen: bool) -> void:
	var at := Vector2(q.x, q.y)
	if not _tracks.has(q.c):
		_tracks[q.c] = Track.new()
	var track: Track = _tracks[q.c]
	if snap.ph == Sim.Ph.COUNT and not _tracks_of:
		track.begin(at, q.h)
	track.follow(at, q.h)
	if not seen:
		return
	var line := track.wagons(q.streak, at, r)
	for i in line.size():
		spells.flying.append([q.c, "wagon " + TrainLooks.kind(i, line.size(), stats), Shapes.at(line[i].x, line[i].y), line[i].z])


## Which way something flies, going by where the closest one like it was a moment ago.
func _heads(it: Array, before: Array) -> float:
	var best := 60.0
	var at := Vector2(it[1], it[2])
	var from := at
	for o in before:
		var was := Vector2(o[1], o[2])
		if o[0] == it[0] and was.distance_to(at) < best and was != at:
			best = was.distance_to(at)
			from = was
	if from != at:
		_headed[it[0]] = from.angle_to_point(at)
	return _headed.get(it[0], 0.0)
