class_name UiDraft
extends Control
## Between rounds. The winner picks a rule for everyone, or throws out one that holds now, and the others pick an upgrade.
## After picking you see the table: one card per player, face down until they choose.

const SAFE := 0.7   ## Seconds before a click counts, so shooting at the end of a round never picks a card.

## On the table: which button gives which face, and the shoulder buttons go from card to card.
const PAD := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_X]

var ui: Ui
var _title: Label
var _sub: Label
var _stake: Label          # who is about to win the match, once somebody is
var _hand: HBoxContainer
var _timer: Control
var _build: HFlowContainer
var _build_row: VBoxContainer
var _round := -1
var _mine := -1            # what I picked, known here before the host confirms it
var _open := 0.0
var _mode := ""
var _dealt := []           # the cards I can pick from
var _ruled := []           # the house rules shown below the table
var _held := []            # the house rules before anyone picked
var _line := ""            # what it says under the title while I point at nothing
var _full := 0.0           # what the timer started from
var _reading := 0.0        # how long everyone's cards have been face up
var _ready_sent := false
var _more_sent := false
var _seats := {}           # colour -> UiCard
var _faces := {}           # colour -> UiFaces
var _aimed := -1           # whose card the next face goes on
var _laid := 0.0           # seconds since the table was laid


func _ready() -> void:
	add_child(UiLook.shade(0.86))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(col)
	UiLook.fill(col)
	UiLook.keep_inside(col, col, Vector2(0.5, 1), Vector2(0, 660))
	col.offset_top = 56
	_title = UiLook.shout("", UiLook.TITLE)
	_sub = UiLook.label("", UiLook.TEXT)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 6 if UiLook.PAPERCRAFT else 0)
	head.add_child(_title)
	_stake = UiLook.shout("", 22, UiLook.HOT)
	head.add_child(_stake)
	head.add_child(_sub)
	col.add_child(head)
	_hand = HBoxContainer.new()
	_hand.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand.add_theme_constant_override("separation", 26)
	_hand.custom_minimum_size.y = UiCard.SIZE.y + 44
	col.add_child(_hand)
	_timer = Control.new()
	_timer.custom_minimum_size = Vector2(420, 18)
	_timer.size_flags_horizontal = SIZE_SHRINK_CENTER
	_timer.draw.connect(_draw_timer)
	col.add_child(_timer)
	_build_row = VBoxContainer.new()
	_build_row.add_theme_constant_override("separation", 4)
	_build_row.custom_minimum_size.y = 62
	col.add_child(_build_row)
	var l := UiLook.label("", UiLook.SMALL, UiLook.PAPER, UiLook.HEAVY)
	l.name = "What"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_row.add_child(l)
	_build = HFlowContainer.new()
	_build.alignment = FlowContainer.ALIGNMENT_CENTER
	_build.size_flags_horizontal = SIZE_SHRINK_CENTER
	_build.add_theme_constant_override("h_separation", 6)
	_build.add_theme_constant_override("v_separation", 4)
	_build_row.add_child(_build)


func reset() -> void:
	_round = -1
	_mode = ""


func _process(dt: float) -> void:
	if visible:
		_open += dt
		if _reading > 0.0:
			_reading += dt
		_laid += dt
		_aim_at_card()
		_timer.queue_redraw()
	elif _round != -1:
		reset()


func choosing() -> bool:
	return visible and _mode == "hand"


func refresh() -> void:
	if ui.snap.round != _round:
		_round = ui.snap.round
		_held = ui.roster.rules.duplicate()
		_mine = -1
		_open = 0.0
		_mode = ""
		_full = 0.0
		_reading = 0.0
		_ready_sent = false
		_more_sent = false
		_show_ready()
	if not ui.roster.players.any(func(p): return p.offer.size() > 0):
		return  # the cards haven't arrived yet
	_stake.text = _last_point()
	_stake.visible = _stake.text != ""
	UiLook.fit(_stake, size.x - 80.0, 22)
	var me := ui.me()
	var choose: bool = not me.is_empty() and me.offer.size() > 0 and me.pick < 0 and _mine < 0
	if choose and (_mode != "hand" or me.offer != _dealt):  # other cards if whoever they were for has left
		_mode = "hand"
		_dealt = me.offer.duplicate()
		_deal(me)
	elif choose and _last_one(me):
		_line = "Everyone else is ready." if ui.roster.players.all(func(p): return p.bot or p.c == me.c or ui.is_ready(p.c)) else "Everyone else has picked."
		if not _outs().any(func(b): return b.is_hovered() or b.has_focus()):
			_sub.text = _line
	elif not choose:
		if _mode != "table":
			_mode = "table"
			_lay_table()
		_update_table()


## "Ann needs one more point to win the match", while there is time to think of a card against that.
func _last_point() -> String:
	var close := Stakes.last_point(ui.roster.players, ui.roster.target)
	if close.is_empty():
		return ""
	var who := []
	for p in ui.roster.players:
		if not int(p.c) in close:
			continue
		var team := Modes.side(ui.mode(), p.c)
		var name_ := "you" if p.c == ui.my_colour else str(p.name)
		if team >= 0:
			name_ = "your team" if team == Modes.side(ui.mode(), ui.my_colour) else str(Modes.TEAMS[team].name)
		if not name_ in who:
			who.append(name_)
	who.sort_custom(func(a, b): return a in ["you", "your team"] and not b in ["you", "your team"])
	if close.size() == ui.roster.players.size():
		return "Everyone needs just one more point to win the match!"
	var all: String = ", ".join(who.slice(0, -1)) + " and " + who[-1] if who.size() > 1 else who[0]
	return "%s %s one more point to win the match!" % [all[0].to_upper() + all.substr(1) if who[0] in ["you", "your team"] else all, "each need" if who.size() > 1 else "need" if who[0] == "you" else "needs"]


## Are people waiting for me alone? Bots don't mind.
func _last_one(me: Dictionary) -> bool:
	var others: Array = ui.roster.players.filter(func(p): return p.c != me.c and p.offer)
	return others.all(func(p): return p.pick >= 0) and others.any(func(p): return not p.bot)


func _deal(me: Dictionary) -> void:
	var won := ui.won(me.c)
	var mate := ui.mate()
	var to := ui.gets(me)  # someone else under Secret Santa
	var whose: String = to.name if to != me else ""
	_hand.custom_minimum_size.y = UiCard.SIZE.y + 10
	_title.text = "You won. Make a rule." if won else "Pick an upgrade"
	if won and not mate.is_empty():
		_title.text = "Your team won. Vote for a rule."
	if whose:
		_title.text = "Pick an upgrade for %s" % whose
	UiLook.tint(_title, UiLook.player(to.c))
	_sub.text = "It changes the game for everyone, you included." if won else _tip(me, to)
	if won and not mate.is_empty() and not mate.bot:
		_sub.text = "%s sees the same choice. If you disagree, a coin toss decides." % mate.name
	var leaves := -1
	if won and ui.roster.rules.size() >= Custom.most_rules(_custom(), ui.mode()):
		leaves = Custom.oldest(_custom(), ui.roster.rules)
		_sub.text += " A new one pushes out %s." % Cards.LIST[leaves].name
	_line = _sub.text
	var fusing: Array = [] if won or whose else me.offer.filter(func(c): return Cards.fusion_with(me.cards, c) >= 0)
	var partners := []
	UiLook.clear(_hand)
	for i in me.offer.size() - me.outs:
		var card := UiCard.new(me.offer[i])
		card.key = "" if ui.pad.active else str(i + 1)
		if not won:
			card.compare(to.cards, ui.roster.rules, _custom(), [], whose)
			if fusing == [me.offer[i]]:  # the line above says with which
				var f: Dictionary = Cards.FUSIONS[Cards.fusion_with(me.cards, me.offer[i])]
				card.note = "%s: %s" % [f.name, f.text]
			if card.partner >= 0:
				partners.append(Cards.LIST[card.partner].name)
		card.tries = [to.cards, _custom(), to.c]
		card.pressed.connect(pick.bind(i))
		card.mouse_entered.connect(func(): ui.ui_sound.emit("hover"))
		if leaves >= 0:
			for on in [card.mouse_entered, card.focus_entered]:
				on.connect(_makes_way.bind(leaves, true))
			for off in [card.mouse_exited, card.focus_exited]:
				off.connect(_makes_way.bind(leaves, false))
		card.modulate.a = 0.0
		card.focus_mode = FOCUS_NONE
		_hand.add_child(_seat(card))
		var t := card.create_tween()
		t.tween_interval(0.12 * i)
		t.tween_callback(func(): ui.ui_sound.emit("deal"))
		t.tween_property(card, "modulate:a", 1.0, 0.08)
		t.parallel().tween_property(card, "position:y", 0.0, 0.3).from(90.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if me.outs:
		_show_outs(me)
	else:
		_show_build("House rules now" if won else "On %s's tank" % whose if whose else "On your tank", ui.roster.rules if won else to.cards)
	_mark(partners)


## The number keys on the cards make no sense with a controller.
func show_keys() -> void:
	if choosing():
		for hold in _hand.get_children():
			var card: UiCard = hold.get_child(-1).get_child(0)
			card.key = "" if ui.pad.active else str(hold.get_index() + 1)
			card.build()
		for b in _outs():
			_name_out(b)
	_show_ready()


## One line about the cards on offer: what the marks mean the first time, and what a fusion is when there is one to take.
func _tip(me: Dictionary, to: Dictionary) -> String:
	if to != me:
		if Modes.mates(ui.mode(), me.c, to.c):
			return "Someone else picks yours. %s is on your team, so be nice." % to.name
		return "Someone else picks yours. %s will shoot at you with this one, so choose well." % to.name
	var fusing: Array = me.offer.filter(func(c): return Cards.fusion_with(me.cards, c) >= 0)
	if fusing.size() == 1:
		var need: Array = Cards.FUSIONS[Cards.fusion_with(me.cards, fusing[0])].need
		return "%s fuses with your %s." % [Cards.LIST[fusing[0]].name, Cards.LIST[Cards.at(need[0] if Cards.at(need[1]) == fusing[0] else need[1])].name]
	if fusing:
		return "%s of these fuse with cards you have." % ("All" if fusing.size() == me.offer.size() else str(fusing.size()))
	if me.offer.any(func(c): return Cards.LIST[c].has("becomes")):
		return "A class changes how your whole tank plays, for the rest of the match."
	if me.cards.is_empty():
		return "Green is what you gain, red is what it costs. The numbers are your tank before and after."
	return "It stays on your tank for the whole match." if ui.pad.active else "Point at a card to see it in action."


## A holder, so cards can move without the row fighting them.
func _seat(card: UiCard, above: Control = null) -> Control:
	var hold := VBoxContainer.new()
	hold.alignment = BoxContainer.ALIGNMENT_CENTER
	hold.add_theme_constant_override("separation", 8)
	if above:
		above.size_flags_horizontal = SIZE_SHRINK_CENTER
		hold.add_child(above)
	var spot := Control.new()
	spot.custom_minimum_size = UiCard.SIZE
	spot.add_child(card)
	hold.add_child(spot)
	return hold


func _show_build(what: String, cards: Array, look_up := true) -> void:
	_build_row.get_node("What").text = ("%s  (hold %s: what every card does)" % [what, ui.key_names.peek] if look_up else what) if cards else ""
	_build_row.get_node("What").show()
	_build.add_theme_constant_override("h_separation", 6)
	UiLook.show_cards(_build, cards, 990.0, 2)


## Among the cards below the hand: a bright ring around those a card on offer would fuse with.
func _mark(partners: Array) -> void:
	for t in _build.get_children():
		var l: Label = t.get_node_or_null("Text")
		if l and l.text.get_slice(" x", 0) in partners:
			UiLook.rim(t.get_theme_stylebox("panel"), UiLook.HOT)


## The house rules that hold now, for the winner: each is a button that throws it out, in place of a new rule.
func _show_outs(me: Dictionary) -> void:
	_build_row.get_node("What").hide()  # it goes beside them, because buttons are higher than tags
	UiLook.clear(_build)
	_build.custom_minimum_size.x = 1100.0
	_build.add_theme_constant_override("h_separation", 10)
	var l := UiLook.label("Or throw one out instead:" if me.outs < 3 else "Or throw out:", UiLook.TEXT, UiLook.PAPER, UiLook.HEAVY)
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	_build.add_child(l)
	for i in range(me.offer.size() - me.outs, me.offer.size()):
		var b := Button.new()
		var c: Dictionary = Cards.LIST[me.offer[i]]
		b.theme_type_variation = "OutButton"
		b.focus_mode = FOCUS_NONE
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.set_meta("place", i)
		_name_out(b)
		b.draw.connect(func(): UiLook.cross(b, Vector2(19, (b.size.y - UiLook.LIP) / 2.0), 5.5, 4.0))
		b.pressed.connect(pick.bind(i))
		b.mouse_entered.connect(func(): ui.ui_sound.emit("hover"))
		for on in [b.mouse_entered, b.focus_entered]:
			on.connect(func(): _sub.text = "Throw out %s: %s" % [c.name, c.text])
		for off in [b.mouse_exited, b.focus_exited]:
			off.connect(func(): _sub.text = _line)
		_build.add_child(b)
	for r in ui.roster.rules:
		if _custom().stay.has(r):
			_build.add_child(UiLook.tag(Cards.LIST[r].name + " stays", UiLook.KINDS.rule, UiLook.SMALL, Color.WHITE))


func _outs() -> Array:
	return _build.get_children().filter(func(b): return b.has_meta("place"))


func _name_out(b: Button) -> void:
	var place: int = b.get_meta("place")
	b.text = Cards.LIST[_dealt[place]].name + ("" if ui.pad.active else " (%d)" % (place + 1))


## While I point at a new rule: which of the old ones would drop out for it.
func _makes_way(rule: int, now: bool) -> void:
	for b in _outs():
		if _dealt[b.get_meta("place")] == rule:
			b.modulate.a = 0.45 if now else 1.0


func pick(place: int) -> void:
	if not choosing() or _open < SAFE or ui.peek.visible:
		return
	var me := ui.me()
	if me.is_empty() or place >= me.offer.size():
		return
	_mine = place
	ui.ui_sound.emit("pick")
	ui.card_picked.emit(place)
	refresh()


func _lay_table() -> void:
	UiLook.clear(_hand)
	_hand.custom_minimum_size.y = UiCard.SIZE.y + 44  # names above the cards
	_seats.clear()
	_faces.clear()
	_aimed = -1
	_laid = 0.0
	for p in ui.roster.players:
		if p.offer.is_empty():
			continue
		var picked := _picked(p)
		var card := UiCard.new(picked).locked()
		_news(card, p)
		_seats[p.c] = card
		_hand.add_child(_seat(card, _names(p)))
		_faces[p.c] = _add_faces(card, p.c)
	_show_rules()


func _show_rules() -> void:
	_ruled = ui.roster.rules.duplicate()
	_show_build("House rules now", _ruled, false)  # the Ready button needs the room


func _name(p: Dictionary, size_of: int, width: float) -> Control:
	var tag := UiLook.who(p.name, p.c, size_of)
	UiLook.short(tag.get_node("Text"), width)
	return tag


## Who picked this card, and for whom if that is someone else.
func _names(p: Dictionary) -> Control:
	var to := ui.gets(p)
	if to == p:
		return _name(p, 20, UiCard.SIZE.x - 174.0)  # with room for the faces on both sides
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_name(p, UiLook.SMALL, 92.0))
	row.add_child(UiLook.label("for", UiLook.SMALL, UiLook.PAPER, UiLook.HEAVY))
	row.add_child(_name(to, UiLook.SMALL, 92.0))
	return row


## Which place on offer this player picked, or -1.
func _place(p: Dictionary) -> int:
	return p.pick if p.pick >= 0 else _mine if p.c == ui.my_colour else -1


func _picked(p: Dictionary) -> int:
	var place := _place(p)
	return p.offer[place] if place >= 0 and place < p.offer.size() else -1


## The cards on the tank this player picks for, as they were before the pick. It is added to them as soon as it counts.
func _before(p: Dictionary) -> Array:
	var cards: Array = ui.gets(p).cards
	return cards.slice(0, -1) if p.pick >= 0 else cards


## What a card did to the tank that got it, with what became of that tank.
func _news(card: UiCard, p: Dictionary) -> void:
	var before := _before(p)
	card.on(before, ui.roster.rules, _custom())
	if card.index < 0:
		return
	if Sim.throws_out(p, _place(p)):
		card.gone = true
		card.note = "Thrown out"
		card.note_hot = true
		return
	var f := Cards.fusion_with(before, card.index)
	if f >= 0:
		card.note = "Fused into %s! %s" % [Cards.FUSIONS[f].name, Cards.FUSIONS[f].text]
	elif Cards.LIST[card.index].has("becomes"):
		card.note = "%s is now the %s!" % [ui.gets(p).name, Cards.LIST[card.index].name]
	card.note_hot = card.note != ""


func _custom() -> Dictionary:
	return ui.roster.get("custom", Custom.normal())


func _update_table() -> void:
	var waiting := []
	var there := {}
	for p in ui.roster.players:
		there[p.c] = true
		if p.offer.is_empty() or not _seats.has(p.c):
			continue
		var got := _picked(p)
		if got < 0:
			waiting.append(p)
		elif _seats[p.c].index < 0:
			_seats[p.c].index = got
			_news(_seats[p.c], p)
			_seats[p.c].flip_to(got)
			if p.c != ui.my_colour:
				_aimed = p.c
			ui.ui_sound.emit("flip")
	for c in _seats.keys():
		if not there.has(c):  # they left
			_seats[c].get_parent().get_parent().queue_free()
			_seats.erase(c)
			_faces.erase(c)
	UiLook.tint(_title, Color.WHITE)
	if waiting:
		_title.text = "Waiting for " + Ui.names(waiting)
	else:
		_title.text = "Everyone has picked"
		if _reading == 0.0:
			_reading = 0.001
			_full = 0.0
	UiLook.fit(_title, size.x - 80.0, UiLook.TITLE)
	_show_ready()
	_sub.text = _verdict()
	if _ruled != ui.roster.rules:
		_show_rules()


## What the winning side did to the house rules, once that is known.
func _verdict() -> String:
	var voters: Array = ui.roster.players.filter(func(p): return ui.won(p.c) and not p.offer.is_empty())
	var votes := voters.map(_place)
	if votes.is_empty() or votes.has(-1):
		return ""
	var split: bool = votes.any(func(v): return v != votes[0])
	var said: int = -1 if split else votes[0]
	var offer: Array = voters[0].offer
	if split:  # the host's computer tosses the coin, and the rules that hold now tell which it was. A new one may have pushed out the very one the other voted against
		for v in votes:
			var out := Sim.throws_out(voters[0], v)
			if ui.roster.rules.has(offer[v]) != out and (said < 0 or not out):
				said = v
	if said < 0 or said >= offer.size():
		return ""
	var what: String = "%s is gone. No new rule this time." if Sim.throws_out(voters[0], said) else "New rule for everyone: %s"
	var gone := _held.filter(func(r): return not ui.roster.rules.has(r))
	if gone and not Sim.throws_out(voters[0], said):
		what += ". " + UiHud.pushed_out(gone[0], ui.roster)
	return ("Coin toss! " if split else "") + what % Cards.LIST[offer[said]].name


# --- faces: what everyone thinks of a pick, see ui/faces.gd ---

func _add_faces(card: UiCard, c: int) -> UiFaces:
	var f := UiFaces.new()
	card.get_parent().add_child(f)
	f.position.y = -f.size.y - 4.0  # beside the name
	f.pressed.connect(func(face): ui.said.emit(face, Vector2i(c, 0)))
	return f


## Cards that can get a face from me: face up, and not my own.
func _open_cards() -> Array:
	return _seats.keys().filter(func(c): return c != ui.my_colour and _seats[c].index >= 0)


func _aim_at_card() -> void:
	if _mode != "table" or ui.my_colour < 0:
		return
	var open := _open_cards()
	if not ui.pad.active:
		for c in open:
			if _seats[c].get_global_rect().merge(_faces[c].get_global_rect()).has_point(get_global_mouse_position()):
				_aimed = c
	if not _aimed in open:
		_aimed = open[0] if open else -1
	for c in _faces:
		_faces[c].aimed = c == _aimed
		_faces[c].pad = ui.pad.active


## A face for the card I am aiming at. Not in the first moment: a second press of the key that picked my card isn't meant for this.
func react(face: int) -> void:
	if _mode == "table" and _aimed >= 0 and _laid > SAFE:
		ui.said.emit(Chat.FACE + face, Vector2i(_aimed, 0))


## One of the buttons in PAD, while the table is out.
func pressed(b: JoyButton) -> void:
	if b == JOY_BUTTON_X:
		say_more()
		return
	var i := PAD.find(b)
	if i < 4:
		react(i)
		return
	var open := _open_cards()
	if open:
		_aimed = open[posmod(open.find(_aimed) + (1 if b == JOY_BUTTON_RIGHT_SHOULDER else -1), open.size())]
		ui.ui_sound.emit("hover")


## Someone's face for a card, seen by everyone. False if the table isn't out here, because this player is still choosing.
func give(to: int, face: int, by: int) -> bool:
	if not visible or _mode != "table" or not _faces.has(to):
		return false
	_faces[to].give(face, by)
	return true


## Whether I can say that I am ready: when all cards are open, or already while another person is still choosing.
func _may_be_ready() -> bool:
	if _reading >= SAFE:
		return true
	return _mode == "table" and _laid >= SAFE and ui.me().get("pick", -1) >= 0 and ui.roster.players.any(func(p): return not p.bot and not p.get("away", false) and p.offer and _picked(p) < 0)


## I have read enough. The next round starts once every person says so, or when the time is up.
func say_ready() -> void:
	if _ready_sent or not _may_be_ready():
		return
	_ready_sent = true
	ui.card_picked.emit(Sim.READY)
	ui.ui_sound.emit("ready")
	ui.fusion.stop()
	_show_ready()


## I am still reading. The cards stay longer then, unless I press Ready after all.
func say_more() -> void:
	if _more_sent or _ready_sent or not _may_be_ready() or not _in_time():
		return
	_more_sent = true
	ui.card_picked.emit(Sim.MORE)
	ui.ui_sound.emit("click")
	_show_ready()


## Whether a press can still reach the host before the table ends there.
func _in_time() -> bool:
	return ui.snap.get("tm", 0.0) > ui.lag + 0.1


## The button in the corner: "Ready", then how many others are.
func _show_ready() -> void:
	var b := ui.ready_button
	b.visible = (_ready_sent or _may_be_ready()) and ui.snap.get("tm", 0.0) > 0.0 and not ui.me().is_empty()
	b.disabled = _ready_sent
	ui.more_button.visible = b.visible and not _ready_sent and not _more_sent and _in_time() and ui.roster.players.all(func(p): return p.offer.is_empty() or _picked(p) >= 0)
	ui.more_button.text = "More time (%s)" % (ui.pad.label("x") if ui.pad.active else "T")
	b.text = "Ready (%s)" % (ui.pad.label("a") if ui.pad.active else "Space")
	if _ready_sent:
		var people: Array = ui.roster.players.filter(func(p): return not p.bot)
		var slow := people.filter(func(p): return p.c != ui.my_colour and not ui.is_ready(p.c))
		b.text = "Waiting for %s" % slow[0].name if slow.size() == 1 else "%d of %d ready" % [people.size() - slow.size(), people.size()]


func _draw_timer() -> void:
	var left: float = ui.snap.get("tm", 0.0)
	_full = maxf(_full, left)
	if left <= 0.0:
		return
	var k := left / _full
	var full := Rect2(Vector2.ZERO, _timer.size)
	_timer.draw_style_box(UiLook.box(UiLook.PANEL_LOW, 0, Vector2.ZERO, 9), full)
	var inside := full.grow(-4)
	inside.size.x *= k
	_timer.draw_rect(inside, UiLook.HOT if k > 0.25 else UiLook.MAIN)
