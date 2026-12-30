class_name Sim
extends SimMice
## The whole game. Runs only on the host's computer. Nothing here draws or touches the network.
## Distances are in arena units: the floor is 1280 x 720 and a normal tank has radius 20.


const TEAM_CARDS := 3.0      ## How much likelier a card for teammates is than others of its tier, in a mode that has them.
const CLASS_AGAIN := 0.34     ## How often a tank that turned down a class is offered one again.
const TABLE := [150.0, 130.0, 165.0]  ## How far from the middle three tanks may start on a tiny table. Further out, whoever is level with the middle is safest from the lava.
const TILTED := ["Bounce House", "Slamming Doors"]  ## Maps where that still isn't fair: one of the three wins nearly every other tiny table.


func _init(first_to := 5) -> void:
	target = first_to
	to_lobby()


## Two players called Sam become "Sam" and "Sam 2".
func _free_name(p: Tank) -> String:
	var out := p.asked
	var n := 2
	while tanks.any(func(q): return q != p and q.name == out):
		out = p.asked.left(10).strip_edges() + " %d" % n
		n += 1
	return out


func add(id: String, player_name: String, bot := false) -> Tank:
	if not bot and tanks.any(func(q): return q.away and q.asked == clean_name(player_name)):
		return _take_seat(id, player_name)  # they closed the game and joined again
	if tanks.size() >= MAX_PLAYERS:
		return null if bot else _take_seat(id, player_name)
	var fair := not scored()
	var p := Tank.new()
	p.id = id
	p.asked = clean_name(player_name)
	p.name = _free_name(p)
	p.bot = bot
	p.look = Looks.of_bot(p.asked) if bot else Looks.PLAIN.duplicate()
	p.rival = Rivals.find(p.asked) if bot else -1
	while by_colour(p.c):
		p.c += 1
	p.pos = Vector2(W, H) / 2.0
	_new_tally(p)
	tanks.append(p)
	if ph != Ph.LOBBY:
		_same_halves(fair)
	_give_starter(p)
	p.s = Modes.stats(p.cards, [], custom)
	if ph == Ph.LOBBY:
		if tanks.size() == 1:
			_place()
		else:  # the others are playing around already, and stay where they are
			var free := LOBBY_SPAWNS.duplicate()
			var room := func(at: Vector2): return tanks.filter(func(q): return q != p).map(func(q): return q.pos.distance_to(at)).min()
			free.sort_custom(func(a, b): return room.call(a) > room.call(b))
			_fresh(p, free[0])
			p.lives = p.s.lives
		_fit_length()
	elif balls and ph != Ph.DRAFT:
		_late_pot(p)
	return p


## The starters of this match, as positions in Cards.STARTERS. The practice round and the adventure have none, see Custom.plain().
func _starters() -> Array:
	return Custom.starters(custom)


## Puts the upgrade on a tank that it will have from the first round on. For now it is its only one.
func _give_starter(p: Tank) -> void:
	var k := _starter_for(p)
	p.cards = [Cards.at(Cards.STARTERS[k])] if k >= 0 else []


## Which of Cards.STARTERS this tank gets: the one its player asked for, or else any that nobody else has or asked for. -1 if there are none.
func _starter_for(p: Tank) -> int:
	var fit := _starters()
	if fit.has(p.starter) or fit.is_empty():
		return p.starter if fit else -1
	var free := fit.filter(func(k): return not tanks.any(func(q): return q != p and (q.starter == k or q.cards.has(Cards.at(Cards.STARTERS[k])))))
	if free and p.rival >= 0 and randf() < 0.85:  # rivals have their favourites
		for id: String in Rivals.LIST[p.rival].get("starters", []):
			if free.has(Cards.STARTERS.find(id)):
				return Cards.STARTERS.find(id)
	if free:
		return free.pick_random()
	var own := fit.filter(func(k): return p.cards == [Cards.at(Cards.STARTERS[k])])
	return (own if own else fit).pick_random()


## Whether a tank in the lobby has a starter that this match allows, the one its player asked for if that is allowed, and no other upgrade.
func _has_starter(p: Tank) -> bool:
	if _starters().has(p.starter):
		return p.cards == [Cards.at(Cards.STARTERS[p.starter])]
	return p.cards.size() == mini(1, _starters().size()) and (p.cards.is_empty() or _starters().any(func(k): return Cards.at(Cards.STARTERS[k]) == p.cards[0]))


## A player in the lobby asks for another starter. A bot that has it already looks for something else.
func _ask_starter(p: Tank, k: int) -> void:
	p.starter = k
	_give_starter(p)
	_fresh_parts(p)
	_spread_starters()


## A bot with the same starter as someone else takes another, if there is one left that nobody has or asked for.
func _spread_starters() -> void:
	for q in tanks:
		if q.bot and q.starter < 0 and q.cards and tanks.any(func(o): return o != q and o.cards == q.cards):
			var had := q.cards
			_give_starter(q)
			if q.cards != had:
				_fresh_parts(q)


## New upgrades in the lobby, without moving the tank.
func _fresh_parts(p: Tank) -> void:
	var was := [p.h, p.aim, p.vel, p.used_shots, p.used_wards, p.used_hops, p.used_taunts]
	_fresh(p, p.pos)
	p.h = was[0]; p.aim = was[1]; p.vel = was[2]
	p.used_shots = was[3]; p.used_wards = was[4]; p.used_hops = was[5]; p.used_taunts = was[6]
	mines = mines.filter(func(m): return m.o != p)


## A bot with a character, by name or id, see Rivals. null if the game is full.
func add_rival(who: String) -> Tank:
	return add("bot%d" % randi(), Rivals.LIST[Rivals.find(who)].name, true)


## A full game still has room for a person if a bot is playing. Someone who dropped out gets their own tank back.
func _take_seat(id: String, player_name: String) -> Tank:
	var bots := tanks.filter(func(p): return p.bot and (not p.away or p.asked == clean_name(player_name)))
	if bots.is_empty():  # then one of someone who has been gone for minutes, see remove()
		bots = tanks.filter(func(p): return p.bot and p.id.begins_with("bot"))
	if bots.is_empty():
		return null
	var p: Tank = bots[-1]
	for q in bots:
		if q.asked == clean_name(player_name):
			p = q
	p.id = id
	p.asked = clean_name(player_name)
	p.name = _free_name(p)
	p.bot = false
	p.rival = -1
	p.away = false
	p.look = Looks.PLAIN.duplicate()  # until theirs arrives
	p.mark = 0
	p.move = Vector2.ZERO
	p.fire = false
	p.ack = 0
	p.shots = 0; p.wards = 0; p.hops = 0; p.taunts = 0
	p.used_shots = 0; p.used_wards = 0; p.used_hops = 0; p.used_taunts = 0
	return p


## Someone leaves, or has been silent for minutes. During a match a bot takes over a person's tank with its cards and points, and
## add() gives it back if they join again with the same name.
func remove(id: String) -> void:
	var p := find(id)
	if not p:
		return
	if (carry or ph != Ph.LOBBY) and (p.away or not p.bot):
		set_away(id)  # they can still come back, for as long as the match goes on
		p.id = "bot%d" % randi()
		return
	_take_out(p)


func _take_out(p: Tank) -> void:
	if p.alive and ph == Ph.FIGHT:
		_event(Ev.BOOM, p.pos, 60)
	if ph == Ph.DRAFT and p.gift >= 0 and p.pick < 0 and p.offer:  # nobody goes without because their Santa left
		_give(gets(p), p.offer.pick_random())
	p.alive = false  # for bolts and gnomes that still belong to it
	var fair := not scored()
	tanks.erase(p)
	if ph != Ph.LOBBY:
		_same_halves(fair)
	_fit_length()
	if ph == Ph.LOBBY and not carry:
		_spread_starters()  # theirs is free now
	for q in tanks:
		if q.gift == p.c:  # their Santa picks for themselves instead
			q.gift = -1
			if ph == Ph.DRAFT and q.pick < 0 and q.offer:
				q.offer = _deal(q)
	if ph != Ph.LOBBY and tanks.size() < 2:
		to_lobby()


## The host sends this player away. Unlike someone whose connection dropped, their seat isn't kept, though a bot takes the tank
## where a team or a match that is carried on needs one.
func kick(id: String) -> void:
	var p := find(id)
	if not p:
		return
	p.bot = false
	p.away = false
	if carry or (ph != Ph.LOBBY and Modes.teams(mode)):
		remove(id)
		p.away = false
	else:
		_take_out(p)


## The connection to this player went quiet. A bot looks after the tank until controls() brings them back.
func set_away(id: String) -> void:
	var p := find(id)
	if p and not p.bot:
		p.away = true
		p.bot = true
		p.fire = false
		p.ready = false
		p.more = false
		p.hold = false
		p.mind = null  # a bot that drove it before knows nothing of what happened since


## Controls from a player. `c` may come from another computer; Codec has already checked the types.
func controls(id: String, c: Dictionary) -> void:
	var p := find(id)
	if not p or c.k < p.ack:
		return
	if p.away:
		p.away = false
		p.bot = false
		p.used_shots = c.shots; p.used_wards = c.wards; p.used_hops = c.hops; p.used_taunts = c.taunts  # what they pressed meanwhile doesn't count
	if c.k > p.ack:
		p.ack_t = 0.0
	p.ack = c.k
	p.move = c.move.limit_length(1.0)
	p.want_aim = c.aim
	p.far = c.get("far", 0.0)
	p.fire = c.fire
	p.hold = c.get("hold", false)
	if c.shots != p.shots or c.wards != p.wards:  # when they pressed, by the clock they saw. It is sent in 16 bits
		var ago := wrapi(roundi(t * 1000.0) - int(c.get("press", roundi(t * 1000.0))), -32768, 32768) / 1000.0
		p.pressed = t - ago if ago > -0.1 and ago < 0.6 else t
	p.shots = c.shots
	p.wards = c.wards
	p.hops = c.hops
	p.hop_way = c.get("hop_way", c.move).limit_length(1.0) if c.hops != p.used_hops else Vector2.INF
	p.lean = c.get("lean", 0)
	p.trade = c.get("trade", 0)
	p.taunts = c.taunts
	if ph == Ph.LOBBY or ph == Ph.WIN:
		p.ready = c.get("up", false)
	if c.get("starter", p.starter) != p.starter:
		if ph == Ph.LOBBY and not carry:
			_ask_starter(p, c.starter)
		else:
			p.starter = c.starter  # for the next match
	p.taunt_kind = c.taunt_kind if Chat.allowed(c.taunt_kind) else 0
	p.spot = c.get("spot", Vector2i.ZERO)
	_hear_mouse(p, c)
	if c.pick >= 0 and c.pick_round == round_no:
		if c.pick == READY:
			p.ready = p.ready or (ph == Ph.DRAFT and (reveal > 0.0 or p.pick >= 0))
		elif c.pick == MORE:
			p.more = p.more or (ph == Ph.DRAFT and p.pick >= 0)
		else:
			choose(p, c.pick)


func rename(id: String, player_name: String) -> void:
	var p := find(id)
	if p and ph == Ph.LOBBY:
		p.asked = clean_name(player_name)
		p.name = _free_name(p)


## Both only work in the lobby.
func set_mode(n: int) -> void:
	if ph == Ph.LOBBY and not carry:
		n = clampi(n, 0, Modes.LIST.size() - 1)
		if n != mode:
			map_bag = []  # Cauldron Ball has maps that are not in turn elsewhere
		mode = n
		_fit_length()


## Short, normal or long, see Stakes.LENGTHS.
func set_length(n: int) -> void:
	if ph == Ph.LOBBY and not carry:
		length = clampi(n, 0, Stakes.LENGTHS.size() - 1)
		_fit_length()


## Sets the points to win for as many tanks as there are now. Not once a match has begun, but again for the next one.
func _fit_length(again := false) -> void:
	if length >= 0 and (ph == Ph.LOBBY or again) and not carry:
		target = Stakes.goal(mode, tanks.size(), length)


## What the host changed from the normal rules, see Custom.
func set_custom(c: Dictionary) -> void:
	if ph != Ph.LOBBY or carry:
		return
	custom = Custom.clean(c)
	map_bag = []
	for p in tanks:
		if not _has_starter(p):
			_give_starter(p)
		_fresh_parts(p)
	_spread_starters()


func to_lobby() -> void:
	ph = Ph.LOBBY
	map = 0
	_clear()
	rules = []
	round_no = 0
	twist = -1
	wanted = -1
	extra = 0
	boss = -1
	boss_kind = -1
	carry = {}
	tanks = tanks.filter(func(p): return not (p.away and p.id.begins_with("bot")))  # the match is over, and whoever left it isn't coming to the next one
	_fit_length()
	for p in tanks:
		p.wins = 0
		p.half = 0
		p.ready = false
		p.cards = []
		p.loan = -1
		p.gift = -1
		_give_back(p)
	for p in tanks:  # once nobody has any left, so that no two get the same
		_give_starter(p)
	_place()


## Pieces that come or go once, some seconds into the round.
## Doors with `goes` open sooner once someone is out, so that nobody has to wait in an empty room.
func _follow_plan() -> void:
	if _first_out == INF and tanks.any(func(p): return not p.alive):
		_first_out = clock
	for i: int in Maps.plan(map):
		var e := Maps.spec(map, i)
		var when: float = e.get("goes", e.get("comes", 0.0))
		if e.has("door") and e.has("goes"):
			when = minf(when, _first_out + CRACK_WARN)
		if clock >= when - CRACK_WARN and not _rattled.has(i):
			_rattled[i] = false
			_event(Ev.CRACK, e.box.get_center(), i, int(e.has("comes")))
		if clock >= when and not _rattled[i]:
			_rattled[i] = true
			if e.has("goes"):
				broken |= 1 << i
			else:
				rising[i] = t


func _clear() -> void:
	puddles.clear(); snacks.clear(); twins.clear(); echoes.clear()
	whirls.clear(); bombs.clear(); repeats.clear()
	flowers.clear(); gnomes.clear(); bowls.clear(); stars.clear(); star_t = 2.0; quake_t = QUAKE_EVERY; _quake_no = 0
	snack_t = 2.0; potato = null; potato_by = null; potato_t = 1.0
	_near = PackedByteArray()
	rink.clear()
	bolts.clear(); mines.clear(); meteors.clear(); _pending.clear(); wall_hp.clear(); rising.clear(); fuses.clear(); map_harm = 0.0; map_kills = 0; _rattled.clear(); _first_out = INF
	goal = {}; goal_at = Vector2.INF; goal_by = null; goal_rang.clear()
	balls.clear(); broken = 0; lava = 0.0; tm = 0.0; clock = 0.0; hat_at = Vector2.INF; picnic = Vector2.INF; picnic_t = 3.0; picnic_on = false; swap_t = 7.0; meteor_t = 1.0; potato_wait = 0.0; winner = -1


func _place() -> void:
	_plain = Cards.stats([], rules)
	_specials = {}
	shields = []
	thrown.clear()
	_clear_mice()
	for i in tanks.size():
		var p := tanks[i]
		_fresh(p, (LOBBY_SPAWNS if ph == Ph.LOBBY else Maps.corners(map, Modes.teams(mode)))[p.c if ph != Ph.LOBBY and Modes.teams(mode) else i])  # teammates start on the same side
		p.lives = p.s.lives
		p.worn = 0.0
		p.offer = []; p.outs = 0; p.pick = -1


func _new_tally(p: Tank) -> void:
	p.tally = {}
	for a in Cards.AWARDS:
		p.tally[a.key] = 0.0


func start_match() -> void:
	_feud = {}
	awards = []
	if carry:
		_carry_on()
		return
	_fit_length(true)  # after a match, some may have left
	rules = custom.stay.duplicate()
	for i in mini(custom.rules, Custom.most_rules(custom, mode) - rules.size()):
		rules.append_array(_draw(["rule"], _no_rules()))
	round_no = 0
	_mood = {}
	_mood_of = -1
	twist_bag = []
	plain = 0
	pointed_at = 0
	goals_seen = 0
	extra = 0
	winner = -1
	if ph != Ph.LOBBY:  # a rematch: the old hands go first, so that no two get the same
		for p in tanks:
			p.cards = []
	for p in tanks:
		if not _has_starter(p):
			_give_starter(p)
	for p in tanks:
		p.wins = 0
		p.half = 0
		var kinds := []
		for i in Modes.LIST[mode].cards + custom.cards:
			kinds.append(["spell", "part", "spell" if randf() < 0.5 else "part"][i % 3])
		p.cards.append_array(_draw(kinds, p.cards, p.cards))
		_new_tally(p)
	start_round()


## Goes on with a match that was cut short, see CarryOn.
func _carry_on() -> void:
	_clear()  # what was cast while everybody waited
	rules = carry.rules.filter(func(r): return Cards.laws().has(r))
	round_no = carry.round
	extra = carry.extra
	pointed_at = carry.get("pointed_at", 0)
	_twist_again = carry.get("twist", -1)
	map_bag = carry.bag.duplicate()
	winner = carry.winner
	boss = carry.boss
	boss_kind = carry.boss_kind
	var draft: bool = carry.draft
	carry = {}
	if draft:
		_start_draft()
	else:
		start_round()


## After a match is won: same tanks, rules and scores, and the finish line moves on by as many wins again.
func keep_playing() -> void:
	if ph != Ph.WIN or tanks.size() < 2:
		return
	extra += target
	pointed_at = 0
	awards = []
	_start_draft()


func start_round() -> void:
	boss = _next_boss()
	boss_kind = _next_kind() if boss >= 0 else -1
	_ready_boss()
	boss_harm = {}
	_clear()
	round_no += 1
	stakes = Stakes.stage(tanks, mode, target + extra)
	if pointed_at == round_no:  # this round begins again, after the host was gone
		pointed_at = 0
	map = _next_map()
	broken = Maps.doors_down(map)
	goal = _goal_here() if _twist_again < 0 else {}  # a round begun again keeps its twist instead
	_set_twist(_twist_again if _twist_again >= 0 and _twist_again < Twists.LIST.size() and _can_twist(_twist_again) else _next_twist())
	_twist_again = -1
	var news: bool = stakes == Stakes.Stage.DECIDER or stakes == Stakes.Stage.POINT and not pointed_at
	if stakes >= Stakes.Stage.POINT and not pointed_at:
		pointed_at = round_no
	stakes = Stakes.stage(tanks, mode, target + extra, twist)
	tm = FIRST_COUNT if round_no == 1 else 2.6 if ph == Ph.DRAFT else 1.6  # a new rule is on the banner
	if twist >= 0:
		tm = maxf(tm, Twists.COUNT)
	if news:
		tm = maxf(tm, Stakes.COUNT)
	if goal:  # time to read what it is, a little less once everyone has seen one of its kind
		var bit := 1 << KINDS.find(goal.kind)
		tm = maxf(tm, GOAL_COUNT if goals_seen & bit else GOAL_FIRST)
		goals_seen |= bit
	ph = Ph.COUNT
	for p in tanks:
		p.loan = _lend(p) if has("grab") else -1
		_give_back(p)
	_place()
	_seat()
	_start_twist()
	_sow()
	for p in tanks:
		p.safe = p.pos
		if p.loan >= 0:
			_event(Ev.LOAN, p.pos, p.c, p.loan)
	if has("hole"):  # the hole eats any wall in the middle
		for w in live_walls(map, 0).filter(func(w): return not w.gate):
			if not w.train and (w.touches(Vector2(W, H) / 2.0, 80.0) or w.moves and w.middle().distance_to(Vector2(W, H) / 2.0) < 260.0):
				broken |= 1 << w.i
	_set_out_hat()
	_set_out_balls()
	_set_out_goal()


## Grab Bag: any upgrade the tank could still use, or -1 if a custom match has none.
func _lend(p: Tank) -> int:
	var from := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind != "rule" and not custom.off.has(i) and _fits(i, p.cards) and not (Cards.LIST[i].get("once", false) and p.cards.has(i)))
	return from.pick_random() if from else -1


## Every map comes up once, in a random order, before any comes back.
func _next_map() -> int:
	if map_bag and Maps.LIST[map_bag[0]].has("finale"):  # a test asks for it
		return map_bag.pop_front()
	var fit := Custom.maps(custom, tanks.size())
	if Modes.ball_mode(mode):
		var all := range(Maps.LIST.size()).filter(Maps.has_room)
		fit = all if custom.maps == Maps.spares() else all.filter(func(m): return not custom.maps.has(m))
		if fit.is_empty():
			fit = all
	elif Modes.hat_mode(mode) or Modes.boss_mode(mode):
		var wide := fit.filter(func(m): return not Maps.tight(m) and not Maps.islands(m) and (Maps.even(m) or Modes.boss_mode(mode)))
		if wide:
			fit = wide
	elif stakes == Stakes.Stage.DECIDER:
		var stage := range(Maps.LIST.size()).filter(func(m): return Maps.LIST[m].get("finale", false) and not custom.maps.has(m) and (tanks.size() != 3 or not Maps.trio(m).is_empty()))
		if stage:
			return stage.pick_random()
	map_bag = map_bag.filter(func(m): return fit.has(m) or Maps.spare(m) and Maps.fitting(tanks.size()).has(m))  # a test may ask for a spare one
	if map_bag.is_empty():
		map_bag = fit.filter(func(m): return m != map or fit.size() == 1)
		map_bag.shuffle()
		var made := Maps.crowd(tanks.size(), Modes.teams(mode)).filter(func(m): return map_bag.has(m))
		made.shuffle()
		for i in mini(2, made.size()):  # two maps made for this many come up in the first five rounds
			map_bag.erase(made[i])
			map_bag.insert(maxi(0, map_bag.size() - i * 2 - randi_range(0, 2)), made[i])
	if gentle and round_no <= 2:
		var calm := map_bag.filter(Maps.calm)
		if calm:
			map_bag.erase(calm[0])
			return calm[0]
	return map_bag.pop_back()


## Which twist this round has, or -1. Never the first round of a match, its first match point or a deciding round, and all of them come up before one comes back.
func _next_twist() -> int:
	if goal:  # special enough by itself
		plain = 0
		return -1
	var no := 2 if gentle else 1
	var fit := Twists.fitting(mode, tanks.size()) if custom.twists and round_no > no else []
	fit = fit.filter(_can_twist)
	var forced := Twists.at(OS.get_environment("TREADFUL_TWIST"))  # for testing: that one whenever it fits
	if forced >= 0:
		return forced if fit.has(forced) else -1
	var always: bool = Modes.LIST[mode].get("twists", false)
	if not always and (stakes == Stakes.Stage.DECIDER or (stakes == Stakes.Stage.POINT and not pointed_at)):
		return -1  # the round is special enough
	plain = mini(plain + 1, Twists.CHANCE.size() - 1)
	if fit.is_empty() or not always and randf() >= (Twists.LONG if Modes.back(mode) > 0.0 else Twists.CHANCE[plain]):
		return -1
	twist_bag = twist_bag.filter(func(i): return fit.has(i))
	if twist_bag.is_empty():
		twist_bag = fit
		twist_bag.shuffle()
	plain = 0
	return twist_bag.pop_back()


## Whether the map, the rules and the scores leave room for it.
func _can_twist(i: int) -> bool:
	if Twists.LIST[i].get("moves", false) and (Maps.LIST[map].has("starts") or Maps.LIST[map].solids.any(func(w): return w is Dictionary and w.has("sheet"))):
		return false  # the map has a start, or a floor, of its own
	match Twists.LIST[i].id:
		"back":
			return not has("hole") and not _ring_spots().is_empty()
		"table":
			return not has("lava") and (tanks.size() != 3 or not Maps.LIST[map].name in TILTED and not _ring_spots(TABLE).is_empty())
		"main":  # it must not turn a match point into a deciding round nobody saw coming
			return stakes == Stakes.Stage.DECIDER or Stakes.stage(tanks, mode, target + extra, i) != Stakes.Stage.DECIDER
		"wanted":
			return Twists.ahead(tanks, mode) >= 0
	return true


func _set_twist(i: int) -> void:
	twist = i
	wanted = Twists.ahead(tanks, mode) if twisted("wanted") else -1


## What a twist changes about the start, once everyone is on their spot.
func _start_twist() -> void:
	var middle := Vector2(W, H) / 2.0
	if twisted("back"):  # everyone toward the side they would have started on
		_to_ring(_ring_spots())
		for p in tanks:
			p.h = middle.angle_to_point(p.pos)
			p.aim = p.h
	elif twisted("table"):
		lava = Twists.EDGE
		var spots := _ring_spots(TABLE) if tanks.size() == 3 else []  # pushed in from the edge, the one at the top is closest to both others
		_to_ring(spots)
		for p in tanks:
			if spots.is_empty():
				p.pos = _inside(p.pos, Twists.EDGE + p.s.r + 30.0)
			p.h = p.pos.angle_to_point(middle)
			p.aim = p.h
	for p in tanks:
		p.trail_at = p.pos
		p.lives += int(twisted("again"))
		p.star = twisted("first")


## Everyone to one of these, toward the side they are on.
func _to_ring(spots: Array) -> void:
	var middle := Vector2(W, H) / 2.0
	var order := tanks.duplicate()
	order.sort_custom(func(a, b): return (a.pos - middle).angle() < (b.pos - middle).angle())
	for i in spots.size():
		order[i].pos = spots[i]


## Spots around the middle, one for each tank and equally far apart, or none if this map has no room for them. By angle.
func _ring_spots(sizes: Array = [95.0, 120.0, 145.0, 170.0]) -> Array:
	var n := tanks.size()
	var walls := live_walls(map, broken, 0.0)
	for r in sizes:
		for turn in 6:
			var out := []
			for i in n:
				out.append(Vector2(W, H) / 2.0 + Vector2.from_angle(-PI + (i + 0.5 + turn / 6.0 - 0.5) * TAU / n) * r)
			if out.all(func(at): return _roomy(at, walls) and absf(at.y - H / 2.0) < H / 2.0 - Twists.EDGE - 30.0):
				return out
	return []


func _roomy(at: Vector2, walls: Array) -> bool:
	return not walls.any(func(w): return w.touches(at, 70.0 if w.moves or w.train else 32.0)) and not Maps.over_gap(map, at, 24.0) and not (has("hole") and at.distance_to(Vector2(W, H) / 2.0) < 130.0)


## The nearest good spot to `at` that is at least `edge` away from the arena's edges.
func _inside(at: Vector2, edge: float) -> Vector2:
	var walls := live_walls(map, broken, 0.0)
	var from := at.clamp(Vector2(edge, edge), Vector2(W - edge, H - edge))
	var best := from
	var near := INF
	for x in range(-8, 9):
		for y in range(-8, 9):
			var q := from + Vector2(x, y) * 20.0
			var d := q.distance_squared_to(from)
			if d < near and q == q.clamp(Vector2(edge, edge), Vector2(W - edge, H - edge)) and _roomy(q, walls):
				best = q
				near = d
	return best


## Everyone gets a random starting spot each round.
func _seat() -> void:
	var spots := Maps.corners(map).slice(0, tanks.size())
	if Modes.teams(mode):  # partners share a side, but swap sides and corners
		var over := randf() < 0.5
		var turn := randf() < 0.5
		for p in tanks:
			p.pos = Maps.corners(map, true)[p.c]
			if over:
				if Maps.LIST[map].has("lopsided"):
					p.pos.y = H - p.pos.y
				else:
					p.pos.x = W - p.pos.x
			if turn:
				p.pos.y = H - p.pos.y
			p.h = p.pos.angle_to_point(Vector2(W, H) / 2.0)
			p.aim = p.h
		return
	if tanks.size() == 3 and Modes.back(mode) > 0.0:  # three of the corners, all equally far from what everyone is after
		spots = Maps.corners(map)
		spots.shuffle()
		spots = spots.slice(0, 3)
	elif tanks.size() == 3:
		spots.assign(Maps.trio(map))
		var flip := randf() < 0.5
		for i in 3:
			if flip:
				spots[i] = Maps.over(map, spots[i])
	spots.shuffle()
	for i in tanks.size():
		var p := tanks[i]
		p.pos = spots[i]
		p.h = p.pos.angle_to_point(Vector2(W, H) / 2.0)
		p.aim = p.h


## Two tanks need more round wins for a point than three do, so somebody who comes or goes must not make or undo one. `fair`: nobody
## had a point yet.
func _same_halves(fair: bool) -> void:
	var need := Modes.need(mode, tanks.size())
	for p in tanks:
		p.half = mini(p.half, need - 1) if fair else need if p.half >= 2 and Modes.won(mode, p.c, winner) else p.half


## Whether the round just won earned a point, which means cards are picked. The full marks stay up until the draft.
func scored() -> bool:
	return tanks.any(func(p): return p.half >= Modes.need(mode, tanks.size()))


## The rules that make no sense with this few tanks, or do nothing in this mode: Cauldron Ball never has lava.
func _unfit() -> Array:
	return range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].get("min", 0) > tanks.size() or Cards.LIST[i].id == "lava" and Modes.ball_mode(mode))


## The rules that can't be next: those already in play, and what doesn't go with the ones that stay.
func _no_rules() -> Array:
	var stay := rules.duplicate()
	if stay.size() >= Custom.most_rules(custom, mode):
		stay.erase(Custom.oldest(custom, rules))
	return rules + _unfit() + Cards.apart(stay)


func _start_draft() -> void:
	for p in tanks:
		p.half = 0
		_give_back(p)
	ph = Ph.DRAFT
	reveal = 0.0
	fused.clear()
	for p in tanks:
		p.pick = -1
		p.ready = false
		p.offer = []
		p.outs = 0
		p.more = false
		p.bot_t = randf_range(1.0, 2.5)
	var turns := tanks.duplicate()
	turns.shuffle()  # there may be fewer classes left than tanks that want one
	_draw_names(turns)
	for p: Tank in turns:
		p.offer = _deal(gets(p))
	var voters := tanks.filter(func(p): return Modes.won(mode, p.c, winner))
	var three: Array = voters[0].offer if voters else []
	var old := rules.filter(func(r): return not custom.stay.has(r)) if three else []
	for p in voters:  # teammates vote on the same three rules, or to throw out one that holds now
		p.offer = three + old
		p.outs = old.size()
	if tanks.all(func(p): return p.offer.is_empty()):  # a custom match with no cards left to give
		start_round()
		return
	tm = 0.0
	for p in tanks:
		tm = maxf(tm, minf(Reading.hand(p.offer.slice(0, p.offer.size() - p.outs)), DRAFT_MOST))  # they know the rules that hold now


## The round's winner picks a house rule for everyone, or throws one out, see _start_draft(). Everyone else picks an upgrade.
## Only a round that earned a point gets here, see scored(). In 2v2 the winning pair votes, see Modes.vote.
func _deal(p: Tank) -> Array:
	if Modes.won(mode, p.c, winner):
		var three := _draw(["rule", "rule", "rule"], _no_rules())
		while three.size() < 3:  # a custom match with few rules left: rather two that drag together than nothing to choose from
			var more := _draw(["rule"], rules + _unfit() + three)
			if more.is_empty():
				break
			three.append_array(more)
		return three
	var no := []
	for c in p.cards:
		if p.cards.count(c) >= Cards.MAX_COPIES or Cards.LIST[c].get("once", false):
			no.append(c)
	var pace := Cards.DUEL_FUSION_AT if tanks.size() == 2 and Modes.need(mode, 2) == Modes.DUEL_NEED else Cards.FUSION_AT
	if p.cards.size() + 1 < pace * (Cards.fusions(p.cards).size() + 1):  # fusions are a payoff for a grown build
		no.append_array(range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind != "rule" and Cards.fusion_with(p.cards, i) >= 0))
	var out := _draw(["spell", "part", "spell" if randf() < 0.5 else "part"], no, p.cards)
	# Later on, lean toward them a little, and more if you are behind.
	var near := []
	for i in Cards.LIST.size():
		if Cards.LIST[i].kind != "rule" and not no.has(i) and not custom.off.has(i) and _fits(i, p.cards) and Cards.fusion_with(p.cards, i) >= 0:
			near.append(i)
	var lead := 0
	for q in tanks:
		lead = maxi(lead, q.wins)
	if near and randf() < 0.21 + 0.12 * (lead - p.wins) and not out.any(func(i): return near.has(i)):
		var c: int = near.pick_random()
		for i in out.size():
			if Cards.LIST[out[i]].kind == Cards.LIST[c].kind:
				out[i] = c
				break
	_deal_class(p, out, no)
	return out


## Puts a class on the table for a tank without one, always in its first hand and now and then after that. A tank that has a class
## finds one of its cards in every hand, and that is the masterpiece as soon as it may have it.
func _deal_class(p: Tank, out: Array, no: Array) -> void:
	if custom.classes == 0 or out.is_empty():
		return
	var mine := Cards.class_of(p.cards)
	var from := []
	var taken := []
	for q in tanks:
		taken.append_array(q.cards + q.offer)
	if mine:
		from = range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].get("class", "") == mine and not no.has(i) and not custom.off.has(i) and _fits(i, p.cards))
		var best := from.filter(func(i): return Cards.LIST[i].get("master", false))
		if best:  # earned with another card of the class, so it is in every hand until it is taken
			from = best
		if out.any(func(i): return from.has(i)):
			return
	else:
		if p.cards.size() > Modes.LIST[mode].cards + custom.cards + mini(1, _starters().size()) and randf() > CLASS_AGAIN:
			return
		from = range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].has("becomes") and not custom.off.has(i) and not taken.has(i))
	if from.is_empty():
		return
	var spare := range(out.size()).filter(func(k): return Cards.fusion_with(p.cards, out[k]) < 0)  # rather not instead of a fusion
	out[(spare if spare else range(out.size())).pick_random()] = _pick(from)


## Whether the rules of this match let a tank holding `cards` have this one, as far as classes and teams go.
func _fits(card: int, cards: Array) -> bool:
	return Cards.fits(card, cards, Custom.locked(custom, card)) and (Modes.teams(mode) or not Cards.LIST[card].get("team", false))


## One of these cards, common ones more often. `own` as in _draw().
func _pick(from: Array, own := []) -> int:
	var weight := func(i: int) -> float: return Cards.TIERS[Cards.tier(i)] * (OWNED if own.has(i) else 1.0) * (TEAM_CARDS if Cards.LIST[i].get("team", false) else 1.0)
	var total := 0.0
	for i in from:
		total += weight.call(i)
	var at := randf() * total
	for i in from:
		at -= weight.call(i)
		if at <= 0.0:
			return i
	return from[-1]


## `own` are the cards of whoever it is for: they come up more often, so that a big deck still lets builds grow second and third
## copies, and they decide which class cards are allowed.
func _draw(kinds: Array, no: Array, own := []) -> Array:
	var out := []
	for kind in kinds:
		var from := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind == kind and not no.has(i) and not out.has(i) and not custom.off.has(i) and _fits(i, own))
		if from.is_empty():  # this kind has run out: anything of the same sort will do
			from = range(Cards.LIST.size()).filter(func(i): return (Cards.LIST[i].kind == "rule") == (kind == "rule") and not no.has(i) and not out.has(i) and not custom.off.has(i) and _fits(i, own))
		if from.is_empty():  # a custom match can leave fewer cards than places
			continue
		out.append(_pick(from, own))
	return out


func choose(p: Tank, k: int) -> void:
	if ph != Ph.DRAFT or p.pick >= 0 or k < 0 or k >= p.offer.size():
		return
	var c: int = p.offer[k]
	p.pick = k
	if Cards.LIST[c].kind == "rule":
		var who := Modes.voted(self)
		c = who.offer[who.pick] if who else -1
		if who and throws_out(who, who.pick):
			rules.erase(c)
		elif c >= 0 and not rules.has(c):
			rules.append(c)
			if rules.size() > Custom.most_rules(custom, mode):
				rules.erase(Custom.oldest(custom, rules))
	else:
		_give(gets(p), c)
	_event(Ev.PICK, Vector2.ZERO, p.c, int(throws_out(p, k)))


func _give(p: Tank, c: int) -> void:
	var f := Cards.fusion_with(p.cards, c)
	p.cards.append(c)
	Cards.trim(p.cards)
	if f >= 0:
		_event(Ev.FUSE, Vector2.ZERO, p.c, f)
		fused.append(f)


## Secret Santa: who picks an upgrade for whom, all in one ring. Whoever makes the rule has no part in it.
func _draw_names(all: Array) -> void:
	for p in all:
		p.gift = -1
	var ring := all.filter(func(p): return not Modes.won(mode, p.c, winner)) if has("santa") else []
	for i in ring.size() if ring.size() > 1 else 0:
		ring[i].gift = ring[(i + 1) % ring.size()].c


## Whatever a player wants to say, see Chat. People can also talk once they are out, over the cards and in the lobby.
func _speak(p: Tank) -> void:
	if t < p.taunt_t or p.breath < 1.0 or (p.bot and not p.alive):
		return
	if p.taunt_kind == Chat.MARK:
		if not _call_out(p):
			return
	elif Chat.is_face(p.taunt_kind):
		var to := by_colour(p.spot.x)
		if ph != Ph.DRAFT or not to or to.pick < 0:
			return
		_event(Ev.TAUNT, p.pos, p.c, p.taunt_kind, to.c)
	else:
		if ph == Ph.FIGHT:
			p.tally.taunts += 1
		_event(Ev.TAUNT, p.pos, p.c, p.taunt_kind)
	p.breath -= 1.0
	p.taunt_t = t + Chat.GAP


## Marks a spot for teammates. Close to a tank it means that tank, but never one that is hiding or has a double: the mark would
## give away where the real one is.
func _call_out(p: Tank) -> bool:
	if not ph in [Ph.COUNT, Ph.FIGHT] or not tanks.any(func(q): return mates(p, q)):
		return false
	var at := Chat.spot(p.spot)
	var near: Tank = null
	for q in tanks:
		if q.alive and not hidden(q) and q.doubles.is_empty() and not has("fog") and q.pos.distance_to(at) < Chat.NEAR + q.s.r and (not near or q.pos.distance_to(at) < near.pos.distance_to(at)):
			near = q
	var what := Chat.Call.HERE if not near else Chat.Call.HELP if near == p else Chat.Call.MATE if mates(p, near) else Chat.Call.FOE
	_event(Ev.CALL, near.pos if near else at, p.c, what, near.c if near else 255)
	return true


func step(dt: float) -> void:
	t += dt
	events = newest(events.filter(func(e): return t - e[7] < 0.6), 24)
	for p in tanks:
		p.ack_t += dt
		p.breath = minf(Chat.MOST, p.breath + dt / Chat.AGAIN)
		if p.taunts > p.used_taunts:
			_speak(p)
			p.used_taunts = p.taunts
	match ph:
		Ph.LOBBY:
			_play_around(dt)
		Ph.COUNT:
			for p in tanks:
				if not p.bot:
					p.aim = p.want_aim
			tm -= dt
			if tm <= 0.0:
				ph = Ph.FIGHT
				_event(Ev.GO, Vector2.ZERO)
				var chatty := tanks.filter(func(p): return p.rival >= 0 and p.bot)
				if chatty:  # one of them says hello
					_say(chatty.pick_random(), Rivals.Say.HELLO, 1.0 if round_no == 1 else 0.25)
		Ph.FIGHT:
			_fight(dt)
		Ph.OVER:
			var slow := dt * 0.22 if tm > OVER_TIME - 1.0 else dt  # the last kill plays out in slow motion
			_move_bolts(slow)
			_drive(slow, false)
			tm -= dt
			_after_round()
		Ph.DRAFT:
			tm -= dt
			if _all_but_one_ready():
				tm = minf(tm, LAST_CHOOSER)
			var all := true
			for p in tanks:
				if p.offer and p.pick < 0:
					p.bot_t -= dt
					var lead := Modes.follow(self, p)
					if p.away and tanks.any(func(q): return not q.bot and q.offer and q.pick < 0):  # perhaps they are back in time to pick for themselves
						lead = -1
					if tm < 0.0 or (p.bot and p.bot_t < 0.0 and lead != -1):
						choose(p, lead if lead >= 0 else _bot_pick(p))
					else:
						all = false
			if all:
				if reveal == 0.0:
					read_t = _reading_time()
					slow_t = minf(DRAFT_MOST, maxf(read_t + 10.0, Reading.slowly(_picks())))
				reveal += dt
				var people := tanks.filter(func(p): return not p.bot)
				if people.filter(func(p): return p.ready).size() * 2 >= maxi(1, people.size()):  # one who has gone for a drink doesn't hold up the rest
					read_t = minf(read_t, reveal + LAST_READER)
				var stay := maxf(read_t, slow_t) if people.any(func(p): return p.more and not p.ready) else read_t
				tm = stay - reveal
				if reveal > stay or (people and reveal > 0.6 and people.all(func(p): return p.ready)):
					start_round()


## Whether a single person is still choosing while all other people have picked, read and pressed Ready.
func _all_but_one_ready() -> bool:
	var people := tanks.filter(func(p): return not p.bot and p.offer)
	var slow := people.filter(func(p): return p.pick < 0)
	return people.size() > 1 and slow.size() == 1 and people.all(func(p): return p.ready or p == slow[0])


## What comes next, asked all the while a finished round is still showing. `tm` counts down from OVER_TIME.
func _after_round() -> void:
	if not scored() and tm <= OVER_TIME - QUICK_OVER:
		start_round()
		return
	var champ := by_colour(winner)
	var won := champ != null and champ.wins >= target + extra
	if tm <= (OVER_TIME - HAT_OVER if Modes.back(mode) > 0.0 else -LAST_REPLAY if won else 0.0):
		if won:
			ph = Ph.WIN
			tm = 0.0
			awards = _judge()
			for p in tanks:
				p.ready = false
				if Modes.won(mode, p.c, winner):
					tonight[p.name] = tonight.get(p.name, 0) + 1
			_event(Ev.WIN, Vector2.ZERO)
		else:
			_start_draft()


## The slot that has won the round, -1 for a draw, or -2 while the fight goes on. The adventure has its own answer.
func _result() -> int:
	return Modes.result(self)


## How long everyone's picks stay on the table. Ends early once every person is ready.
func _reading_time() -> float:
	if not tanks.any(func(p): return not p.bot):
		return 4.4 if fused else 2.4
	var time := Reading.table(_picks(), fused)
	var longest := 0.0  # everyone sees what became of their own tank on the whole screen, and that of the others on the table
	for f in fused:
		longest = maxf(longest, Reading.fusion(f))
	for c in _picks():
		if Cards.LIST[c].has("becomes"):
			longest = maxf(longest, Reading.class_shown(c))
	time += longest
	return minf(time, DRAFT_MOST)


## The cards on the table.
func _picks() -> Array:
	return tanks.filter(func(p): return p.pick >= 0 and p.pick < p.offer.size()).map(func(p): return p.offer[p.pick])


## One award each, best fit first.
func _judge() -> Array:
	var out := []
	var left := tanks.duplicate()
	for i in Cards.AWARDS.size():
		var key: String = Cards.AWARDS[i].key
		var top: Tank = tanks[0]
		for p in tanks:
			if p.tally[key] > top.tally[key]:
				top = p
		if roundi(top.tally[key]) > 0 and left.has(top):
			left.erase(top)
			out.append([i, top.c, mini(roundi(top.tally[key]), 60000)])
	return out


## Everything about a tank that wears off or grows back.
func _ease(p: Tank, dt: float) -> void:
	p.sit = p.sit + dt if p.move == Vector2.ZERO and p.air <= 0.0 and p.vel.length_squared() < 1600.0 else 0.0
	if p.s.sniper and p.sit > SIT:
		p.idle += dt
	p.vanish -= dt
	p.shown -= dt
	p.fumble -= dt
	p.fame -= dt
	if p.owe > 0.0:
		p.owe -= dt
		if p.owe <= 0.0:
			_bite(p)
	if p.hats < p.s.hats:
		p.hats_t -= dt
		if p.hats_t <= 0.0:
			p.hats = p.s.hats
	if p.puff and not has("big"):
		p.puff_t -= dt
		if p.puff_t <= 0.0:
			_resize(p, 0)
	if p.s.bubble and not p.bubble:
		p.bubble_t -= dt
		p.bubble = p.bubble_t <= 0.0


## Wand, ward and potions of one tank. With Cold Feet nobody casts while it is `cold`.
func _use(p: Tank, dt: float, cold: bool) -> void:
	p.cd -= dt * (1.0 + 0.5 * p.s.chair if p.sit > SIT else 1.0)
	p.ward_cd -= dt; p.ward -= dt; p.ram_t -= dt; p.pay -= dt
	p.hp = minf(p.s.hp, p.hp + p.s.regen * dt)
	if p.parcel > 0.0:  # no ward in there, see _mind_parcels()
		p.guard = false
	elif p.s.castle:
		_tend(p, dt)
	elif p.s.sub:
		_sail(p, dt)
	elif p.wards > p.used_wards:
		if p.ward_cd <= 0.0 and p.s.dozer:
			_throw(p)
		elif p.ward_cd <= 0.0 and p.s.clock and p.haunt <= 0.0:
			_turn_back(p)
		elif p.ward_cd <= 0.0:
			p.ward = p.s.ward_t
			p.ward_cd = p.s.ward_cd
			_event(Ev.WARD, p.pos, p.c)
			_ward_extras(p)
		p.used_wards = p.wards
	if cold:
		p.used_shots = p.shots
	elif p.deep > 0.0:
		if p.s.tube and (p.fire or p.shots > p.used_shots) and p.cd <= 0.0:
			_torpedo(p)
		p.used_shots = p.shots
	elif p.s.van:
		_play(p)
	elif (p.fire or p.shots > p.used_shots) and p.cd <= 0.0:
		p.used_shots = p.shots
		if p.guard:
			_hurl(p)
		else:
			_cast(p)
	if p.s.mine:
		p.mine_t -= dt
		if p.mine_t < 0.0 and not (p.s.brew and mines.any(func(m): return m.o == p and m.pos.distance_to(p.pos) < HEAP)):
			p.mine_t = potion_wait(p.s)
			_drop_mine(p, p.pos, 0.9)


## In the lobby everyone can try their tank out. Whatever hits there shoves and slows, but never hurts, see _hurt().
func _play_around(dt: float) -> void:
	_drive(dt, true)
	_haul()
	_mind_whirls(dt)
	_mind_clocks(dt)
	_floor_things(dt)
	for p in tanks:
		if not p.bot:
			_ease(p, dt)
			_use(p, dt, false)
	_move_shields(dt)
	_move_bolts(dt)
	_mind_mines(dt)


func _fight(dt: float) -> void:
	clock += dt
	for i in rising.keys():
		if t < rising[i]:
			continue
		if broken >> i & 1:
			var w := Maps.solid(map, i)
			if tanks.any(func(p): return p.alive and p.air <= 0.0 and w.touches(p.pos, p.s.r + 6.0)):
				rising[i] = t + 0.1  # it doesn't come up under a tank
				continue
		rising.erase(i)
		broken ^= 1 << i
	_follow_plan()
	_burn_fuses()
	_drive(dt, true)
	_haul()
	_mind_whirls(dt)
	_mind_clocks(dt)
	_freeze(dt)
	_floor_things(dt)
	var cold := twisted("cold") and clock < Twists.COLD
	if twisted("cold"):
		tm = maxf(0.0, Twists.COLD - clock)
	for p in tanks:
		if not p.alive:
			if _flags.get("sore"):
				_sulk(p)
			elif gallery:
				_heckle(p)
			continue
		p.idle += dt
		if p.itch > 0.0:
			p.itch -= dt
			p.itch_t -= dt
			if p.itch_t <= 0.0:
				p.itch_t = 0.5
				var had := p.hp
				_hurt(p, p.itch_by.s.itch, p.itch_by, Why.with(Why.ITCH, "Freezer Burn") if p.itch_by.s.itch_deep else Why.with(Why.ITCH, "Mosquito Bite") if p.itch_by.s.mosquito else Why.ITCH)
				if p.itch_by.s.mosquito and p.itch_by.alive and p.itch_by.haunt <= 0.0 and p.hp < had:
					p.itch_by.hp = minf(p.itch_by.s.hp, p.itch_by.hp + had - p.hp)
					_event(Ev.BITE, p.pos, p.itch_by.c, p.c)
				if not p.alive:
					continue
		if p.s.owl:
			p.owl_t -= dt
			if p.owl_t <= 0.0:
				p.owl_t = 1.5 / p.s.owl
				_hoot(p)
		_ease(p, dt)
		if not p.alive:  # bitten
			continue
		_use(p, dt, cold)
	_move_shields(dt)
	_move_bolts(dt)
	_land_thrown()
	_hazards(dt)
	_tick_hat(dt)
	_tick_balls(dt)
	_tick_team(dt)
	_tick_goal(dt)
	_tick_mice(dt)  # after rescues
	if boss >= 0:
		_tick_boss(dt)
	var last := _result()
	if last != -2:
		winner = last
		for p in tanks:
			if Modes.won(mode, p.c, winner):
				var worth := 2 if twisted("main") else 1
				p.half += worth
				if p.half >= Modes.need(mode, tanks.size()):
					p.wins += worth if Modes.need(mode, tanks.size()) == 1 else 1
		ph = Ph.OVER
		tm = OVER_TIME
		_event(Ev.OVER, Vector2.ZERO)


## Fast-changing state, sent about 30 times a second.
func snapshot() -> Dictionary:
	var list := []
	for p in tanks:
		list.append({
			"c": p.c, "alive": p.alive, "x": p.pos.x, "y": p.pos.y, "vx": p.vel.x, "vy": p.vel.y, "h": p.h, "q": p.aim, "hp": ceilf(p.hp) if p.haunt <= 0.0 else ceilf(p.s.hp * p.haunt / p.haunt_all), "max": p.s.hp,
			"ward": p.ward > 0.0 or p.guard, "slow": p.slow > 0.0, "ice": p.ice > 0.0, "potato": p == potato, "itch": p.itch > 0.0, "ready": p.ready, "hat": p.hat, "worn": p.saved if p.down else worn(p),
			"muddle": p.muddle > 0.0, "sign": p.sign > 0.0, "bubble": p.bubble, "zoom": p.zoom > 0.0, "seated": p.s.chair > 0 and p.sit > SIT, "hidden": hidden(p), "puff": p.puff,
			"charged": p.alive and (p.star or p.pay > 0.0 or p.caught > 3 or _wound(p) >= 1.0), "air": maxf(0.0, p.air / p.s.get("hop_t", HOP_TIME)),
			"ghost": p.haunt > 0.0, "held": p.held > 0.0, "famous": p.fame > 0.0, "owing": p.owe > 0.0, "down": p.down, "parcel": p.parcel > 0.0,
			"rubble": p.shields if p.s.castle else p.souls if p.s.hearse else p.rubble, "stuck": p.stuck, "streak": p.wagons.size() if p.s.train else clampi(ceili(p.deep * 8.0), 0, 15) if p.s.sub else p.streak, "ward_cd": float(not p.shields) if p.s.castle else 1.0 if p.s.dozer and not p.rubble else clampf(p.ward_cd / p.s.ward_cd, 0.0, 1.0), "hop_cd": clampf(p.hop_cd / p.s.hop_cd, 0.0, Codec.LONGEST), "hop_late": maxf(0.0, p.hop_late), "hop_was": maxf(0.0, p.hop_was), "ack": p.ack, "age": p.ack_t, "hopped": p.used_hops & 255,
		})
	var doubles := []
	for p in tanks:
		if p.alive:
			for d: Tank in p.doubles:
				doubles.append({"c": p.c, "mirror": MIRRORS.find(d.mirror), "x": d.pos.x, "y": d.pos.y, "h": d.h, "q": d.aim, "air": maxf(0.0, d.air / p.s.hop_t), "vx": d.vel.x, "vy": d.vel.y})
	var b := PackedInt32Array()
	for o in bolts:
		if o.kind >= Kind.SOUL:
			continue
		b.append_array([o.id, roundi(o.pos.x), roundi(o.pos.y), 4 + o.kind if o.kind else 4 if o.heal else o.o.c, mini(63, roundi(o.r))])
	var m := PackedInt32Array()
	if hat_at != Vector2.INF:
		m.append_array([roundi(hat_at.x), roundi(hat_at.y), Thing.HAT * 8])
	if picnic != Vector2.INF:
		m.append_array([roundi(picnic.x), roundi(picnic.y), Thing.PICNIC * 8 + int(picnic_on)])
	for o in mines:
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c])
	for at in snacks:
		m.append_array([roundi(at.x), roundi(at.y), Thing.SANDWICH * 8])
	for at in stars:
		m.append_array([roundi(at.x), roundi(at.y), Thing.STAR * 8])
	for o in bowls:
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c + Thing.SOUP * 8])
	for o in flowers:
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c + (Thing.FLOWER if o.up else Thing.ROOT) * 8])
	for o in gnomes:
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c + Thing.GNOME * 8])
	for o in whirls:
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c + Thing.WHIRL * 8])
	for o in bombs:
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c + Thing.BOMB * 8])
	for o in twins:
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c + Thing.TWIN * 8])
	for i in range(puddles.size() - 1, -1, -1):  # newest first: if there are too many, the oldest go missing
		var o := puddles[i]
		m.append_array([roundi(o.pos.x), roundi(o.pos.y), o.o.c + (Thing.FIRE if o.o.s.burn else Thing.GLUE) * 8])
	m = m.slice(0, MAX_THINGS * 3)
	var rocks := PackedInt32Array()
	for o in meteors:
		rocks.append_array([roundi(o.pos.x), roundi(o.pos.y), roundi(o.t / 1.2 * 100.0)])
	return {
		"t": roundi(t * 1000.0), "ph": ph, "tm": tm, "round": round_no, "twist": twist, "map": map, "broken": broken, "lava": lava, "winner": winner,
		"swap": swap_t if has("swap") else 0.0, "fuse": maxf(0.0, potato_t) if potato else 0.0, "quake": maxf(0.1, quake_t) if has("quake") else 0.0, "tanks": list, "doubles": doubles, "shields": _flying(), "bolts": b, "mines": m, "meteors": rocks,
		"balls": balls.map(func(o): return [roundi(o.pos.x), roundi(o.pos.y), int(o.wait > 0.0), roundi(o.vel.x), roundi(o.vel.y)]), "pots": tanks.filter(func(p): return p.pot >= 0).map(func(p): return [p.c, p.pot, p.spills]) if balls else [],
		"goal": _goal_news(),
		"mice": _mice_news() if ph == Ph.FIGHT else [], "cheeses": cheeses.duplicate() if ph == Ph.FIGHT else [],
		"wind": boss_winding() if boss >= 0 and ph == Ph.FIGHT else 0.0, "wind_kind": _boss_trick,
		"hunt": [hunt.kind, hunt.on.c, int(hunt.locked), mini(3, hunt.under), roundi(hunt.pos.x), roundi(hunt.pos.y), clampf(hunt.t / hunt.all, 0.0, 1.0)] if hunt and ph == Ph.FIGHT else _gang_news(),
		"rink_row": 0, "rink": rink.bits,
		"safes": tanks.map(func(p): return [roundi(p.safe.x * 20.0), roundi(p.safe.y * 20.0)]) if Maps.gaps(map) else [],
		"wands": tanks.map(func(p): return [clampi(roundi(p.cd * 1000.0), 0, 65535), p.used_shots & 0xffff, roundi(p.rev * 200.0), p.beat & 255]) if has("recoil") else [],
		"events": events.map(func(e): return e.slice(0, 7)),
	}


## What else flies or is carried around: [colour + kind * 8, x, y], the kinds of Flying.
func _flying() -> Array:
	var out := shields.map(func(o): return [o.o.c, roundi(o.pos.x), roundi(o.pos.y)])
	for b in bolts:
		if b.kind >= Kind.SOUL:
			out.append([b.o.c + KIND_FLIES[b.kind] * 8, roundi(b.pos.x), roundi(b.pos.y)])
	for r in repeats:
		out.append([r.o.c + Flying.SHADE * 8, roundi(r.pos.x), roundi(r.pos.y)])
	for p in tanks:
		if p.alive and p.past:
			out.append([p.c + Flying.PAST * 8, roundi(p.past[0][1].x), roundi(p.past[0][1].y)])
		for i in p.stuck_on.size() if p.alive else 0:
			var at := _on_pan(p, i)
			out.append([p.c + Flying.STUCK * 8, roundi(at.x), roundi(at.y)])
	return out


## Slow-changing state: names, scores, cards ("step" and "skill" are only for the host, and are not sent). Sent when it changes, and repeated in case it gets lost.
func roster() -> Dictionary:
	return {
		"mode": mode, "boss": boss, "boss_kind": boss_kind, "target": target + extra, "step": target, "length": length, "skill": skill, "rules": rules.duplicate(), "custom": custom, "counts": Custom.counts(custom), "carry": not carry.is_empty(), "awards": awards.duplicate(true),
		"players": tanks.map(func(p): return {"c": p.c, "name": p.name, "bot": p.bot, "away": p.away, "wins": p.wins, "won": tonight.get(p.name, 0), "half": p.half, "look": p.look, "mark": p.mark, "cards": p.cards.duplicate(), "loan": p.loan, "loot": p.loot.duplicate(), "lost": p.lost.duplicate(), "gift": p.gift, "offer": p.offer.duplicate(), "outs": p.outs, "pick": p.pick}),
	}
