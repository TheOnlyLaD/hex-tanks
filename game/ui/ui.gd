class_name Ui
extends CanvasLayer
## Every screen of the game. It only shows things and reports what was clicked; it never changes the game itself.
##
## How to use it: call show_menu() at the start, set_session() when a game opens, then refresh() with
## Sim.snapshot() and Sim.roster() as often as you like, and game_event() once for each new event.
## The screen follows the phase in the snapshot.

signal host_pressed(player_name: String)
signal back_pressed(player_name: String)  ## to an unfinished match, see show_way_back()
signal take_over_pressed              ## open a friend's unfinished match on this computer, see show_way_back()
signal play_on_pressed               ## host: don't wait for friends whose connection is gone
signal join_pressed(player_name: String, address: String)
signal router_pressed                ## the host wants the router asked again
signal address_typed(address: String)  ## the host's internet address, or "", when the router doesn't say it
signal practice_pressed(player_name: String)  ## straight into a match with bots
signal alone_pressed(player_name: String)     ## a lobby with bots, to choose the mode first
signal learn_pressed(player_name: String)   ## the practice round for new players
signal cancel_pressed                ## stop waiting for a connection
signal leave_pressed                 ## back to the title from a game
signal quit_pressed
signal start_pressed                 ## also "play again"
signal add_bot_pressed
signal remove_bot_pressed(colour: int)
signal remove_player_pressed(colour: int)  ## the host sends someone away
signal ready_pressed                 ## a guest is ready for the next match, or isn't any more
signal mode_changed(mode: int)       ## a position in Modes.LIST
signal custom_changed(custom: Dictionary)  ## the host changed the rules of the match, see scripts/custom.gd
signal mix_pressed                   ## different teammates
signal keep_pressed                  ## from the awards: play on with the same tanks and scores
signal lobby_pressed                 ## from the awards back to the lobby
signal quest_pressed(player_name: String, fresh: bool)  ## the solo adventure: go on with the saved run, or a fresh one
signal quest_chosen(place: int)      ## a stop, a card or a treasure, by its place in what was offered
signal quest_reroll                  ## other cards or treasures, please
signal quest_again                   ## a new run, from the summary
signal length_changed(length: int)   ## one of Stakes.LENGTHS
signal card_picked(place: int)       ## 0, 1 or 2: a position in the player's offer
signal said(kind: int, spot: Vector2i)  ## quick chat, see scripts/chat.gd
signal ui_sound(kind: String)        ## hover, click, deal, pick, flip, fuse, award, achievement

const SETTINGS := "user://ui.cfg"

## What the controls are called on screen. Change these if the keys change. A controller has its own, see _name_keys().
const KEYS := {"drive": "WASD", "cast": "Mouse", "ward": "Space", "ward_too": "right click", "hop": "Shift", "taunt": "1 to 4", "talk": "Q", "mark": "E", "peek": "Tab"}
var key_names := KEYS

var in_menu := true
var last_match := {}       ## "host" or "solo" -> [mode id, length], see usual_match()
var my_colour := -1        ## -1 means watching
var is_host := false
var is_solo := false
var online := {}           ## host only: how friends can get in, see set_online()
var snap := {}
var roster := {}
var can_win := []          ## slots of those who win the match by winning this round
var all_can_win := false   ## whoever wins this round wins the match
var pointed_at := 0         ## the first round that could end this match, as in Sim
var _stakes := 0
var _stakes_of := []        # the round and scores that was worked out from
var player_name := ""
var look: Array[int] = Looks.PLAIN.duplicate()  ## hat, paint, face and wand tip, see scripts/looks.gd. The game sends it to everyone
var starter := -1          ## the upgrade this player starts matches with, as a position in Cards.STARTERS, or -1 for "Surprise me". The game sends it to the host
var learned := false       ## has finished the practice round, or skipped it
var quest_trouble := 0    ## how much extra trouble the next new run has, see UiTrouble
var quest_view := {}       ## the adventure screen that is showing, see show_quest()
var quest_saved := {}:     ## a run that can go on: chapter, hearts. The title offers it
	set(v):
		quest_saved = v
		if menu:
			menu.show_quest()
			quest_start.refresh()
var hinted: Array = []     ## hints this player has seen
var nearby: Nearby         ## games that are open now, if the game is looking for them
var lag := 0.0             ## guest: seconds between what is on screen and the host hearing of a press
var way_back := ""         ## what the button to an unfinished match says, "" without one
var take_over := ""        ## the same for the button to host a friend's unfinished match here
var hold_view := {}        ## why an online match stands still, see show_hold()
var newer := ""            ## the newest version, if it is newer than this copy

var menu: UiMenu
var lobby: UiLobby
var hud: UiHud
var draft: UiDraft
var fusion: UiFusion
var awards: UiAwards
var quest: UiQuest         ## the solo adventure between battles
var hold: UiHold           ## an online match that waits for someone
var pause: UiPause
var settings: UiSettings
var garage: UiGarage       ## "Your tank": hats and paint
var trophies: UiTrophies   ## achievements, statistics and the fusion book
var guide: UiGuide         ## "How to play"
var match_rules: UiMatchRules  ## what the host changed for this match
var quest_start: UiQuestStart  ## before the solo adventure
var join: UiJoin           ## "Join a friend"
var let_in: UiLetIn        ## what a host can do when friends can't get in
var sheets: Array[UiSheet] = []  ## whatever opens over another screen, the lowest first
var hints: UiHints         ## one line at the right moment, see hint()
var talk: UiTalk           ## quick chat: the wheel, and words from players whose tank can't be seen
var chat_sheet: UiChatSheet  ## whom to mute or remove
var muted: Array[String] = []  ## names, until the game is closed
var peek: UiPeek           ## what everyone's cards do, while Tab is held
var toast: UiToast         ## "achievement unlocked"
var keys: UiPadKeys        ## letters to pick with a controller
var options := Options.new()
var record := Record.new() ## what this player has done so far, kept on this computer
var pad := UiPad.new()     ## the controller, if there is one
var menu_button: Button
var ready_button: Button
var more_button: Button    ## beside it: more time to read what the others picked
var corner: Control        ## the Menu button, there from the first moment of a game


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		player_name = (Options.read(cfg, "player", "name", "") as String).left(12)
		look = Looks.clean(cfg.get_value("player", "look", []))
		starter = Cards.STARTERS.find(Options.read(cfg, "player", "starter", ""))  # by its card, as places can change
		learned = Options.read(cfg, "player", "learned", false)
		last_match = Options.read(cfg, "player", "last_match", {})
		hinted = Options.read(cfg, "player", "hinted", [])
	add_child(options)
	add_child(record)
	record.earned.connect(func(feat): toast.add(feat))
	record.rivalry.connect(func(title, text): toast.say(title, text))
	mode_changed.connect(func(n): _keep_match(n, roster.get("length", 1)))
	length_changed.connect(func(n): _keep_match(mode(), n))
	options.restyled.connect(_restyle.call_deferred)  # after the button that asked for it is done
	_make_screens()
	pad.ui = self
	pad.changed.connect(_name_keys)
	add_child(pad)
	show_menu()


func _make_screens() -> void:
	hud = UiHud.new()
	lobby = UiLobby.new()
	draft = UiDraft.new()
	awards = UiAwards.new()
	quest = UiQuest.new()
	fusion = UiFusion.new()
	menu = UiMenu.new()
	hold = UiHold.new()
	pause = UiPause.new()
	_make_sheets()
	hints = UiHints.new()
	peek = UiPeek.new()
	var crowd: Variant = talk.crowd if talk else null  # after a change of theme
	talk = UiTalk.new()
	if crowd:
		talk.crowd = crowd
	toast = UiToast.new()
	keys = UiPadKeys.new()
	corner = _corner()
	for s in _screens():
		if s != corner:
			s.set("ui", self)
		s.theme = UiLook.theme()
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.visible = false
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # paper grain tiles
		add_child(s)
		UiLook.fill(s)


## A new sheet gets a line here, and the rest of the game knows about it.
func _make_sheets() -> void:
	settings = UiSettings.new()
	garage = UiGarage.new()
	trophies = UiTrophies.new()
	guide = UiGuide.new()
	match_rules = UiMatchRules.new()
	quest_start = UiQuestStart.new()
	join = UiJoin.new()
	let_in = UiLetIn.new()
	chat_sheet = UiChatSheet.new()
	sheets = [settings, garage, trophies, guide, match_rules, quest_start, join, let_in, chat_sheet]


## Everything there is, from back to front.
func _screens() -> Array[Control]:
	var all: Array[Control] = [lobby, draft, hud, awards, quest, fusion, corner, peek, talk, menu, hold, pause]
	all.append_array(sheets)
	all.append_array([hints, keys, toast])
	return all


## The sheet in front, or nothing.
func sheet() -> UiSheet:
	for i in range(sheets.size() - 1, -1, -1):
		if sheets[i].visible:
			return sheets[i]
	return null


## Achievements, Your tank and Settings: the same row at the top right of the title and the lobby.
func links(focusable := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_child(UiLook.button(self, "Achievements", func(): trophies.open(), "", focusable))
	row.add_child(UiLook.button(self, "Your tank", func(): garage.open(), "", focusable))
	row.add_child(UiLook.button(self, "Settings", func(): settings.open(), "", focusable))
	return row


## Buttons to an unfinished match: `text` goes back to it, `host_it` opens a friend's on this computer. "" leaves one out.
func show_way_back(text: String, host_it := "") -> void:
	way_back = text
	take_over = host_it
	menu.show_way_back()


## Other games are open now, or other friends are remembered.
func show_nearby() -> void:
	join.refresh()
	menu.show_open()


func show_newer(version: String) -> void:
	newer = version
	menu.show_newer()


## Another art style: makes every screen again and carries on where the player was.
func _restyle() -> void:
	var typed := menu.typed()
	var named := menu._title.visible  # not while the title scene shows the name
	var paused := pause.visible
	var setting := settings.visible
	var tab := settings._tab
	for s in _screens():
		remove_child(s)
		s.queue_free()
	_make_screens()
	_name_keys()
	menu.type(typed)
	show_nearby()
	menu._title.visible = named
	if not in_menu:
		hud.reset()
	_show_screens()
	refresh(snap, roster)
	if quest.visible:
		quest.show_view()
	pause.visible = paused
	settings.visible = setting
	settings.turn_to(tab)
	settings.refresh()
	pad.keep_place()


# --- called by the game ---

## Back to the title. `message` explains why, such as a lost connection.
func show_menu(message := "") -> void:
	in_menu = true
	options.suggest_bots(0 if beginner() else 1)
	snap = {}
	roster = {}
	quest_view = {}
	hold_view = {}
	my_colour = -1
	online = {}
	lobby.reset()
	hints.clear()
	talk.clear()
	pause.close()
	for s in sheets:
		s.close()
	keys.close()
	fusion.stop()
	menu.set_busy("")
	menu.set_message(message)
	show_nearby()
	_show_screens()


## Shown while a game is being opened or joined. "" goes back to the normal title.
func set_busy(text: String) -> void:
	menu.set_busy(text)


## A game is open. `solo` is one on this computer alone.
func set_session(colour: int, host: bool, solo := false) -> void:
	if in_menu:
		guide.close()
		join.close()
		fusion.reset()
		hud.reset()
		draft.reset()
	in_menu = false
	my_colour = colour
	is_host = host
	is_solo = solo
	hints.off = false
	_stakes_of = []  # whoever was sent away and comes back in the same round can have another score
	menu.set_busy("")
	_show_screens()


func refresh(snapshot: Dictionary, new_roster: Dictionary) -> void:
	if in_menu or snapshot.is_empty() or new_roster.is_empty():
		return
	snap = snapshot
	roster = new_roster
	var scores := [snap.get("round", 0), roster.players.map(func(p): return [p.wins, p.get("half", 0)])]
	var won: bool = roster.players.any(func(p): return p.wins >= roster.target)  # online, the scores of the match before can still be there when a new one begins
	if phase() in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and not roster.has("quest") and not won:
		# Nobody scores before the round is over, but online the news of it can be here before its end is.
		if phase() == Sim.Ph.COUNT or not _stakes_of or _stakes_of[0] != scores[0] or _stakes_of == scores or _stakes_of[1].size() != scores[1].size():
			_stakes_of = scores
			_stakes = Stakes.stage(roster.players, mode(), roster.target, snap.get("twist", -1))
			can_win = Stakes.could_win(roster.players, mode(), roster.target, snap.get("twist", -1))
			all_can_win = can_win.size() == roster.players.size()
			if scores[0] <= 1 or pointed_at > scores[0]:
				pointed_at = 0
			if _stakes >= Stakes.Stage.POINT and pointed_at == 0:
				pointed_at = scores[0]
	elif phase() in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and won and _stakes_of and _stakes_of[0] == scores[0]:
		pass  # that round was the last, and its end isn't here yet
	elif phase() != Sim.Ph.OVER:
		_stakes = 0
		_stakes_of = []
		can_win = []
		all_can_win = false
		if phase() in [Sim.Ph.LOBBY, Sim.Ph.WIN]:
			pointed_at = 0
	_show_screens()
	hints.refresh()
	for s in [hud, lobby, draft, awards, match_rules, chat_sheet]:
		if s.visible:
			s.refresh()


## A screen of the solo adventure over everything else, or {} to go back to the game. What it holds: UiQuest.show_view().
func show_quest(view: Dictionary) -> void:
	var goes_on := not quest_view.is_empty()  # from one screen to the next, where a fusion or class may be announced
	quest_view = view
	if view:
		if in_menu:
			set_session(maxi(0, view.get("colour", 0)), true, true)
		if not goes_on:
			fusion.stop()
	_show_screens()
	if view:
		quest.show_view()
	hints.quest(view)


## `e` is one entry of snapshot.events: [id, type, x, y, a, b, c].
func game_event(e: Array) -> void:
	if not in_menu and e[1] == Sim.Ev.FUSE:
		fusion.add(e[4], e[5])


## How friends can reach this host, see Net.status(). It may come before or after set_session().
func set_online(info: Dictionary) -> void:
	online = info.duplicate()
	if lobby.visible:
		lobby.refresh()
	if let_in.visible:
		let_in.refresh()


## An online match stands still: {title, text, buttons}, see UiHold. {} when it goes on.
func show_hold(view: Dictionary) -> void:
	if view == hold_view:
		return
	hold_view = view
	hold.refresh()
	_show_screens()


## Marks the picture as a replay of the final kill.
func set_replay(on: bool) -> void:
	hud.set_replay(on)


## True while keys belong to a text box, the pause menu or the settings and shouldn't drive the tank.
func wants_keyboard() -> bool:
	return pause.visible or hold.visible or quest.visible or sheet() != null or keys.visible or get_viewport().gui_get_focus_owner() is LineEdit


## True while a game on this computer alone should stand still. A lobby or finished match has nothing to stop.
func stopped() -> bool:
	return is_solo and (pause.visible or sheet() != null or peek.visible) and not lobby.visible and not awards.visible


# --- for the screens ---

## True for someone who has neither done the practice round nor finished a match, such as a friend who was just sent an address.
func new_here() -> bool:
	return not learned and record.count("matches") == 0


## True until this player has won a match: their games start on calm maps, and with easy bots unless they pick others.
func beginner() -> bool:
	return record.count("wins") == 0


## Is there a match going on, with nothing open over it, in which to look up cards?
func can_peek() -> bool:
	return not in_menu and phase() in [Sim.Ph.COUNT, Sim.Ph.FIGHT, Sim.Ph.OVER, Sim.Ph.DRAFT] and not pause.visible and sheet() == null and not keys.visible


## How far the match is, a Stakes.Stage: that of the round on screen until it is over, though the scores have moved on by then.
func stakes() -> int:
	return _stakes


func phase() -> int:
	return snap.get("ph", -1)


func player(c: int) -> Dictionary:
	for p in roster.get("players", []):
		if p.c == c:
			return p
	return {}


func me() -> Dictionary:
	return player(my_colour)


## Does anyone fight on my side? They see the spots I mark.
func has_mates() -> bool:
	if my_colour < 0 or roster.has("quest"):
		return false
	if boss() >= 0:
		return my_colour != boss() and roster.players.size() > 2
	return not mate().is_empty()


## Whether what this player says is shown and heard here. A game played alone has nobody to mute.
func hears(c: int) -> bool:
	return c == my_colour or is_solo or (options.chat and not muted.has(player(c).get("name", "")))


func mute(who: String, on: bool) -> void:
	muted.erase(who)
	if on:
		muted.append(who)


## Where a player's name is on the screen, for words from a tank that can't be seen.
func spot(c: int) -> Rect2:
	var at: Variant = awards.spots.get(c) if awards.visible else hud.spots.get(c) if hud.visible else null
	return at.get_global_rect() if is_instance_valid(at) and at.is_visible_in_tree() else Rect2()


## Colour slot of the boss, or -1.
func boss() -> int:
	return roster.get("boss", -1)


## Which boss it is, see Bosses.LIST.
func boss_entry() -> Dictionary:
	return Bosses.who(roster.get("boss_kind", 0))


func mode() -> int:
	return roster.get("mode", 0)


## Round wins it takes to score a point. Cards are only picked after a point.
func need() -> int:
	return Modes.need(mode(), roster.players.size())


## How far a player is toward their next point, from 0 to 1. A point just scored is already in their wins.
func toward(p: Dictionary) -> float:
	var half: int = p.get("half", 0)
	return float(half) / need() if half < need() else 0.0


## Did the round that just ended earn anyone a point?
func scored() -> bool:
	return roster.players.any(func(p): return p.get("half", 0) >= need())


## Whoever this player picks an upgrade for: someone else under Secret Santa.
func gets(p: Dictionary) -> Dictionary:
	var q := player(p.gift) if p.gift >= 0 else {}
	return q if q else p


## Did this player win the round or match, alone or with a teammate?
func won(c: int) -> bool:
	return Modes.won(mode(), c, snap.get("winner", -1))


## The other player on my team, or nothing.
func mate() -> Dictionary:
	for p in roster.get("players", []):
		if Modes.mates(mode(), my_colour, p.c):
			return p
	return {}


func tank(c: int) -> Dictionary:
	for p in snap.get("tanks", []):
		if p.c == c:
			return p
	return {}


## Is this player ready? In the lobby and on the awards for the next match, during the card picks for the next round.
func is_ready(c: int) -> bool:
	return tank(c).get("ready", false)


## The friends playing along with the host, who comes first in the list. Bots don't count, nor do bots driving for someone.
func friends() -> Array:
	return roster.get("players", []).slice(1).filter(func(p): return not p.bot)


## "Sam", "Sam and Ann" or "Sam, Ann and Joe".
static func names(players: Array) -> String:
	var all := players.map(func(p): return p.name)
	return ", ".join(all.slice(0, -1)) + " and " + all[-1] if all.size() > 1 else "".join(all)


## A guest's button for the next match, on or off.
func toggle_ready() -> void:
	if not is_ready(my_colour):
		ui_sound.emit("ready")
	ready_pressed.emit()


## Mode and length of the last lobby, for the next one of the same sort. The match rules start out normal every time.
func _keep_match(mode_now: int, length: int) -> void:
	if roster.is_empty() or in_menu or not (is_host or is_solo):
		return
	last_match[_sort()] = [Modes.LIST[mode_now].id, length]
	save_settings()


func _sort() -> String:
	return "solo" if is_solo else "host"


## [mode, length] to open a lobby with.
func usual_match(solo: bool) -> Array:
	var was: Variant = last_match.get("solo" if solo else "host")
	if not (was is Array and was.size() == 2 and was[1] is int):
		return [0, 1]
	return [maxi(0, range(Modes.LIST.size()).filter(func(i): return Modes.LIST[i].id == was[0]).reduce(func(_a, i): return i, 0)), clampi(was[1], 0, Stakes.LENGTHS.size() - 1)]


## What a button says that Enter presses too. On a controller it is reached like any other.
func enter(text: String) -> String:
	return text if pad.active else text + " (Enter)"


## The friends who aren't ready yet.
func missing() -> Array:
	return friends().filter(func(p): return not is_ready(p.c))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", player_name)
	cfg.set_value("player", "look", look)
	cfg.set_value("player", "starter", Cards.STARTERS[starter] if starter >= 0 else "")
	cfg.set_value("player", "learned", learned)
	cfg.set_value("player", "last_match", last_match)
	cfg.set_value("player", "hinted", hinted)
	cfg.save(SETTINGS)


## Explains something the first time it matters. The lines are in ui/hints.gd.
func hint(id: String) -> void:
	hints.add(id)


## The title stops pointing out the practice round.
func set_learned() -> void:
	if not learned:
		learned = true
		save_settings()
		menu.show_learn()


## The controls in three short lines, for whatever the player is holding.
func controls_text() -> String:
	var k := key_names
	return "%s to drive.  %s to aim and cast.  %s to hop.\n%s or %s to ward shots back.\n%s to taunt, or hold %s to talk." % [k.drive, k.cast, k.hop, k.ward, k.ward_too, k.taunt, k.talk]


## The player picked up a controller or went back to the keyboard.
func _name_keys() -> void:
	key_names = KEYS
	if pad.active:
		key_names = {"drive": "Left stick", "cast": "Right stick and %s" % pad.label("rt"), "ward": pad.label("b"), "ward_too": pad.label("lb"),
			"hop": pad.label("a"), "taunt": "D-pad", "talk": pad.label("y"), "mark": pad.label("x"), "peek": pad.label("back")}
	menu_button.text = "Menu (%s)" % pad.label("start") if pad.active else "Menu (Esc)"
	ready_button.offset_right = -(menu_button.get_combined_minimum_size().x + 34.0)
	settings.refresh()
	if hud.visible:
		hud.draw_rules()
	if draft.visible:
		draft.show_keys()
	if quest.visible:
		quest.show_keys()


func _corner() -> Control:
	var all := Control.new()
	var b := UiLook.button(self, "Menu (Esc)", func(): pause.toggle(), "SmallButton", false)
	all.add_child(b)
	menu_button = b
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	b.offset_right = -16
	b.offset_bottom = -14
	ready_button = UiLook.button(self, "", draft.say_ready, "MainButton", false)
	all.add_child(ready_button)  # here so that it stays on top of a fusion
	ready_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ready_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ready_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ready_button.offset_right = -150
	ready_button.offset_bottom = -14
	more_button = UiLook.button(self, "", draft.say_more, "SmallButton", false)
	all.add_child(more_button)
	more_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	more_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	more_button.offset_left = 16
	more_button.offset_bottom = -14
	more_button.visible = false
	return all


func _show_screens() -> void:
	var ph := phase()
	var playing := not in_menu and ph >= 0
	menu.visible = in_menu
	lobby.visible = playing and ph == Sim.Ph.LOBBY
	draft.visible = playing and ph == Sim.Ph.DRAFT and not roster.get("solo", false)  # the adventure has screens of its own
	if playing and not lobby.visible:
		garage.close()  # the match has started
		match_rules.close()
		let_in.close()
	corner.visible = not in_menu and ph != Sim.Ph.LOBBY and ph != Sim.Ph.WIN  # those two have their own way out
	awards.visible = playing and ph == Sim.Ph.WIN
	if not draft.visible:
		ready_button.visible = false
		more_button.visible = false
	hud.visible = playing and ph != Sim.Ph.WIN
	hold.visible = playing and not hold_view.is_empty()
	quest.visible = not in_menu and not quest_view.is_empty()
	if quest.visible:  # instead of all of those
		for s: Control in [lobby, draft, awards, hud, ready_button]:
			s.visible = false
		corner.visible = not quest_view.get("at", "") in ["won", "lost"]


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo() or not e is InputEventKey:
		return
	if e.keycode == KEY_F11:
		options.set_fullscreen(not options.fullscreen)
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_ESCAPE and keys.visible:
		keys.close()
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_ESCAPE and sheet():
		sheet().close()
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_ESCAPE and in_menu and menu.busy():
		cancel_pressed.emit()
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_ESCAPE and not in_menu:
		pause.toggle()
		get_viewport().set_input_as_handled()
	elif quest.visible and not pause.visible and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_5:
		quest.pick(e.physical_keycode - KEY_1)
		get_viewport().set_input_as_handled()
	elif quest.visible and not pause.visible and e.physical_keycode in [KEY_SPACE, KEY_ENTER]:
		quest.go_on()
		get_viewport().set_input_as_handled()
	elif (lobby.visible or awards.visible) and not pause.visible and not hold.visible and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		(lobby if lobby.visible else awards).go_on()
		get_viewport().set_input_as_handled()
	elif draft.choosing() and not pause.visible and not hold.visible and e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_3:
		draft.pick(e.physical_keycode - KEY_1)
		get_viewport().set_input_as_handled()
	elif ready_button.visible and not pause.visible and not hold.visible and e.physical_keycode in [KEY_SPACE, KEY_ENTER]:
		draft.say_ready()
		get_viewport().set_input_as_handled()
	elif more_button.visible and not pause.visible and not hold.visible and e.physical_keycode == KEY_T:
		draft.say_more()
		get_viewport().set_input_as_handled()
