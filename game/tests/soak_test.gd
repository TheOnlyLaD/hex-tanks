extends SceneTree
## Plays random matches with everything mixed: any cards, rules, maps and modes, very long matches, and players who join,
## drop out, come back and leave at any moment. Looks for broken numbers, stuck phases, bad packets and slow steps.
## Run: godot --headless --path . -s tests/soak_test.gd -- [matches] [seed] [most seconds] [trip]
## With `lobby` it plays only the lobby and the first seconds of each match, with rematches and a crashing host.
## With `trip` it plays solo adventures instead, with a bot at the wheel that is saved and loaded at every kind of stop.

const DT := 1.0 / 60.0
var bad := {}
var most := {"round": 0.0, "packet": 0, "parts": 0, "roster": 0, "bolts": 0, "unsent": 0, "step_ms": 0.0, "echoes": 0, "things": 0}
var hidden_steps := 0
var fight_steps := 0
var slow_steps := 0
var rounds := 0
var next_id := 0
var note := ""
var slowest := ""
var owed := {}                 # events a guest must not miss, until a packet carries them
var told := 0
var turn := 0
var in_wall := {}              # colour slot -> steps
var goal := 0
var most_s := INF              # stop after so many seconds, also in the middle of a match
var stages := [0, 0, 0, 0, 0]  # rounds by Stakes.Stage
var pressed := {}              # player -> number of their last controls
var kicked := false            # someone was sent away this round, perhaps with something they had stolen


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var matches := int(args[0]) if args else 12
	var from := int(args[1]) if args.size() > 1 else 1
	most_s = float(args[2]) if args.size() > 2 else INF
	for i in matches:
		if Time.get_ticks_msec() / 1000.0 > most_s:
			print("out of time after %d matches" % i)
			break
		seed(from + i)
		if args.has("trip"):
			_trip(from + i)
		elif args.has("lobby"):
			_lobbies()
		else:
			_match(from + i)
	print("rounds %d, most %s" % [rounds, most])
	print("rounds from the opening to the deciding one: ", stages)
	print("slowest step: ", slowest)
	print("steps with a bolt guests can't see: %d of %d; steps over 4 ms: %d" % [hidden_steps, fight_steps, slow_steps])
	for k in bad:
		print("FAIL %s: %d times, first in %s" % [k, bad[k][0], bad[k][1]])
	print("soak problems: ", bad.size())
	quit(1 if bad else 0)


func _fail(what: String) -> void:
	if not bad.has(what):
		bad[what] = [0, note]
	bad[what][0] += 1


func _person(s: Sim) -> void:
	next_id += 1
	s.add("net%d" % next_id, ["Sam", "Al", "Bo", "Cy"].pick_random())


func _match(number: int) -> void:
	var s := Sim.new([2, 3, 5, 7].pick_random())
	s.skill = randi() % SimBots.SKILLS.size()
	s.gallery = randf() < 0.7
	s.add("me", "Host")
	if randf() < 0.7:
		s.set_length(randi() % Stakes.LENGTHS.size())
	s.set_mode(randi() % Modes.LIST.size())
	_customise(s)
	for i in randi_range(1, 3):
		if randf() < 0.5:
			_person(s)
		else:
			s.add("bot%d" % randi(), "Bot", true)
	while s.tanks.size() < Modes.seats(s.mode):
		s.add("bot%d" % randi(), "Bot", true)
	_lobby(s)
	var wild := randf() < 0.6      # hands nobody would get in a normal match
	var restless := randf() < 0.7  # players come and go
	owed.clear()
	told = 0
	var ph := -1
	var in_ph := 0.0
	var round_t := 0.0
	var played := 0
	while played < 25 and Time.get_ticks_msec() / 1000.0 < most_s:
		note = "match %d%s, mode %s, map %s, rules %s, twist %s, cards %s" % [number, "" if Custom.is_normal(s.custom) else " (custom)", Modes.LIST[s.mode].id, Maps.LIST[s.map].name, s.rules.map(func(c): return Cards.LIST[c].id), Twists.LIST[s.twist].id if s.twist >= 0 else "none", s.tanks.map(func(p): return p.cards.map(func(c): return Cards.LIST[c].id))] if ph != s.ph else note
		if s.ph != ph:
			if s.ph == Sim.Ph.COUNT:
				kicked = false
				played += 1
				rounds += 1
				round_t = 0.0
				_check_stakes(s)
				if wild:
					_wild(s)
			elif s.ph == Sim.Ph.WIN and not wild and s.stakes < Stakes.Stage.POINT:
				_fail("a match ends out of the blue")
			ph = s.ph
			in_ph = 0.0
		in_ph += DT
		if s.ph == Sim.Ph.LOBBY:
			while s.tanks.size() < Modes.seats(s.mode):
				s.add("bot%d" % randi(), "Bot", true)
			_lobby(s)
		if s.ph == Sim.Ph.WIN and in_ph > 1.0:
			var next := randf()
			if next < 0.6:
				var had := s.tanks.map(func(p): return p.cards.duplicate())
				s.keep_playing()
				if s.tanks.map(func(p): return p.cards) != had:
					_fail("playing on changes a hand")
			elif next < 0.8:
				for p in s.tanks:  # some want another starter this time
					if not p.bot and randf() < 0.5:
						_press(s, p, randi_range(-1, Cards.STARTERS.size() - 1))
				_start(s)
				ph = -1
			else:
				s.to_lobby()
				s.set_mode(randi() % Modes.LIST.size())
				_customise(s)
			continue
		if restless and randf() < 0.004:
			_come_and_go(s)
		if restless and in_ph == DT and randf() < 0.04:
			s = _crash(s)
			ph = -1
			owed.clear()
			told = 0
			continue
		for p in s.tanks:
			if not p.bot and randf() < 0.3:
				_press(s, p)
		if s.ph == Sim.Ph.FIGHT and randf() < 0.02 and s.tanks:
			for w in Sim.live_walls(s.map, s.broken, s.t):
				if w.bell and randf() < 0.5 or w.keg and randf() < 0.1:
					s._chip(w, s.tanks.pick_random())
		var at := Time.get_ticks_usec()
		s.step(DT)
		var ms := (Time.get_ticks_usec() - at) / 1000.0
		slow_steps += int(ms > 4.0)
		if ms > most.step_ms:
			most.step_ms = ms
			slowest = "%d bolts, %s" % [s.bolts.size(), note]
		if s.ph == Sim.Ph.FIGHT:
			round_t += DT
			most.round = maxf(most.round, round_t)
			if round_t > 120.0:
				_fail("round never ends")
				s._hurt(s.tanks[0], 9999, s.tanks[1])
				round_t = 60.0
		if s.ph == ph and (s.ph in [Sim.Ph.COUNT, Sim.Ph.OVER] and in_ph > 8.0) or (s.ph == Sim.Ph.DRAFT and in_ph > 110.0):
			_fail("stuck in phase %d" % s.ph)
			return
		_check(s)


## A whole adventure. Every third one starts with a hand and a rule nobody would have that early.
func _trip(number: int) -> void:
	var level := randi() % Quest.LEVELS.size()
	var s := _traveller(level, {})
	if randf() < 0.35:
		var ups := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind != "rule")
		ups.shuffle()
		s.run.cards = s._ids(ups.slice(0, randi_range(4, Cards.MAX_UPGRADES)))
		s.run.rule = Cards.LIST[Cards.laws().filter(func(c): return Cards.LIST[c].get("min", 0) <= 2).pick_random()].id
		s._load_out()
	var stops := 0
	var time := 0.0
	owed.clear()
	told = 0
	while not s.at in ["won", "lost"]:
		if s.at == "battle":
			if time == 0.0:
				rounds += 1
				in_wall.clear()
			time += DT
			s.step(DT)
			_check(s)
			if time > 240.0:
				_fail("a battle never ends")
				return
			continue
		time = 0.0
		stops += 1
		note = "adventure %d, chapter %d, %s, map %s, rule %s, cards %s, finds %s" % [number, s.run.chapter, s.at, Maps.LIST[s.map].name, s.run.rule, s.run.cards, s.run.finds]
		if stops > 400:
			_fail("an adventure goes round in circles")
			return
		if randf() < 0.2:
			s.reroll()
		if randf() < 0.15:
			var saved: Dictionary = str_to_var(var_to_str(s.run))
			if not QuestSim.fits(saved):
				_fail("a saved adventure doesn't fit")
				return
			s = _traveller(level, saved)
			owed.clear()
			told = 0
			if s.at in ["won", "lost"]:
				break
		if s.offer.is_empty():
			_fail("nothing to pick from")
			return
		if not s.pick(s.bot_choice() if randf() < 0.7 else randi() % s.offer.size()):
			_fail("a pick isn't possible")
			return
		if s.at == "battle":
			note += ", then " + s.stop + " on " + Maps.LIST[s.map].name


func _traveller(level: int, saved: Dictionary) -> QuestSim:
	var s := QuestSim.new()
	s.begin("Me", level, saved, 0 if saved else randi() % 6, randf() < 0.5)
	s.you.bot = true
	s.you.skill = 2
	return s


## The same people in the lobby again and again, each time after another sort of ending.
func _lobbies() -> void:
	var s := Sim.new(randi_range(2, 5))
	s.set_length(randi() % Stakes.LENGTHS.size())
	s.add("me", "Host")
	for visit in 6:
		_lobby(s)
		for i in randi_range(1, 400):  # the countdown, and the start of the fight
			if s.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT]:
				for p in s.tanks:
					if not p.bot and randf() < 0.3:
						_press(s, p, randi_range(-1, Cards.STARTERS.size() - 1) if randf() < 0.1 else p.starter)
				s.step(DT)
				_check(s)
		rounds += 1
		if randf() < 0.3:
			s = _crash(s, true)
		if s.ph != Sim.Ph.LOBBY:
			for p in s.tanks:
				if randf() < 0.3:
					p.cards = [Cards.at(Cards.STARTERS.pick_random()), Cards.at(Cards.STARTERS.pick_random())]
			if randf() < 0.4:
				_start(s)
		s.to_lobby()


## Nobody waits in the lobby: everybody casts, hops and changes their starter while people and bots come and go and the host changes
## the match. Then it starts, and nothing of all that may be left.
func _lobby(s: Sim) -> void:
	note = "the lobby"
	owed.clear()
	told = s._ev_id
	var restless := randf() < 0.7
	var often := [0.002, 0.02, 0.5].pick_random() as float  # how often they change their mind
	for i in randi_range(1, 900):
		if restless and randf() < 0.01:
			_come_and_go(s)
		if randf() < 0.004:
			s.set_mode(randi() % Modes.LIST.size())
		if randf() < 0.01:
			_customise(s)
		if randf() < 0.004:
			s.add("bot%d" % randi(), "Bot", true)
		for p in s.tanks:
			if not p.bot and randf() < 0.3:
				_press(s, p, randi_range(-1, Cards.STARTERS.size() - 1) if randf() < often else p.starter)
		s.step(DT)
		_check(s)
		_check_starters(s, false)
		if s.tanks.any(func(p): return not p.alive or p.hp != p.s.hp):
			_fail("someone is hurt in the lobby")
	while s.tanks.size() < Modes.seats(s.mode):
		s.add("bot%d" % randi(), "Bot", true)
	_start(s)
	owed.clear()
	told = s._ev_id


## The match begins, the first one or a rematch.
func _start(s: Sim) -> void:
	while s.tanks.size() < maxi(2, Modes.seats(s.mode)):  # somebody left while the winner was celebrated
		s.add("bot%d" % randi(), "Bot", true)
	s.start_match()
	_check_starters(s, true)
	if s.bolts or s.mines or s.puddles or s.flowers or s.shields or s.twins or s.echoes or s.thrown or s.meteors or s.balls and not Modes.ball_mode(s.mode):
		_fail("something of the lobby is left in the match")


func _check_starters(s: Sim, begun: bool) -> void:
	var open := Custom.starters(s.custom).map(func(k): return Cards.at(Cards.STARTERS[k]))
	for p in s.tanks:
		var first: int = p.cards[0] if p.cards else -1
		if not begun and p.cards.size() != mini(1, open.size()):
			_fail("not one starter in the lobby")
		if open and not first in open:
			_fail("no starter")
		var asked := Cards.at(Cards.STARTERS[p.starter]) if p.starter >= 0 else -1
		if begun and asked in open and first != asked:
			_fail("not the starter that was asked for")
		if begun and open.size() >= s.tanks.size() and p.bot and not p.away and p.starter < 0 and s.tanks.any(func(q): return q != p and q.cards and q.cards[0] == first):
			_fail("a bot starts with the same as someone else")
		if begun and p.cards.any(func(c): return p.cards.count(c) > (1 if Cards.LIST[c].get("once", false) else Cards.MAX_COPIES)):
			_fail("too many of one card")


## One packet of controls, with anything in it.
func _press(s: Sim, p: Sim.Tank, starter := -2) -> void:
	pressed[p.id] = maxi(pressed.get(p.id, 0), p.ack) + 1
	var c := {"k": pressed[p.id], "move": Vector2.from_angle(randf() * TAU) if randf() < 0.1 else p.move, "aim": randf() * TAU, "fire": randf() < 0.7, "shots": p.shots, "wards": p.wards + int(randf() < 0.05),
		"hops": p.hops + int(randf() < 0.05), "taunts": p.taunts + int(randf() < 0.01), "taunt_kind": randi() % 40, "spot": Vector2i(randi() % 256, randi() % 256), "up": randf() < 0.3, "far": randf() * 1500.0, "hold": p.hold if randf() < 0.95 else not p.hold, "pick": [-1, 0, 1, 2, 9].pick_random(), "pick_round": s.round_no, "name": "x",
		"starter": p.starter if starter == -2 else starter, "trade": randi() % 3}
	if not p.alive or randf() < 0.02:  # the wind-up mouse, now and then from someone who still fights
		var was: Vector2 = s.mice[p.c].at if s.mice.has(p.c) else p.pos
		c.merge({"mouse": was + Vector2(randf_range(-60.0, 60.0), randf_range(-60.0, 60.0)), "mouse_air": randf() < 0.2, "squashed": randi() % 32 if randf() < 0.05 else 0, "squasher": randi() % 8})
	s.controls(p.id, Codec.unpack_controls(Codec.pack_controls(c)))


## Half of all matches are custom ones, some with hardly any cards or maps left.
func _customise(s: Sim) -> void:
	var c := Custom.normal()
	if randf() < 0.5:
		for r in Custom.ROWS:
			c[r.id] = r.values.pick_random()
		var most_off := randf()
		var gone := randf() * most_off
		c.off = range(Cards.LIST.size()).filter(func(_i): return randf() < gone)
		c.maps = Custom.all_maps().filter(func(_i): return randf() < most_off)
	s.set_custom(c)


func _wild(s: Sim) -> void:
	var ups := range(Cards.LIST.size()).filter(func(i): return Cards.LIST[i].kind != "rule")
	var laws := Cards.laws()
	laws.shuffle()
	s.rules = laws.slice(0, Custom.most_rules(s.custom, s.mode))
	for p in s.tanks:
		p.cards = []
		for i in randi_range(4, Cards.MAX_UPGRADES):
			var c: int = ups.pick_random()
			if p.cards.count(c) < (1 if Cards.LIST[c].get("once", false) else Cards.MAX_COPIES):
				p.cards.append(c)
	var bells := Custom.maps(Custom.normal(), s.tanks.size()).filter(func(m): return (Maps.rings(m) or Maps.explosive(m) or Maps.plan(m)) and (not Modes.ball_mode(s.mode) or Maps.has_room(m)))
	if bells and randf() < 0.4:
		s.map = bells.pick_random()
		s.broken = Maps.doors_down(s.map)
	s._set_twist(-1)
	var twists := Twists.fitting(s.mode, s.tanks.size()).filter(s._can_twist)
	if twists and randf() < 0.6 and s.stakes != Stakes.Stage.DECIDER:  # those have none, also when the round begins again after a crash
		s._set_twist(twists.pick_random())
	s._place()
	s._seat()
	s._start_twist()
	var walls := Sim.live_walls(s.map, s.broken, s.t)
	for p in s.tanks:
		p.safe = p.pos
		if s._over_gap(p.pos, 0.0, s.t):
			_fail("a tank starts over a gap, %s" % Maps.LIST[s.map].name)
		if walls.any(func(w): return w.touches(p.pos, p.s.r * 0.6) and not w.moves and not w.train):
			_fail("a tank starts in a wall, %s" % Maps.LIST[s.map].name)
	s._set_out_hat()
	s._set_out_balls()


## A round begins: does everybody work out the same about it?
func _check_stakes(s: Sim) -> void:
	stages[s.stakes] += 1
	if s.round_no == 1:
		goal = s.target
		if s.length >= 0 and goal != Stakes.goal(s.mode, s.tanks.size(), s.length):
			_fail("the points to win don't fit the number of tanks")
	elif s.target != goal:
		_fail("the points to win change in the middle of a match")
	var r := Codec.unpack_roster(Codec.pack_roster(s.roster(), 0, 1))
	if Stakes.stage(r.players, r.mode, r.target, s.twist) != s.stakes:
		_fail("a guest thinks the match has come further, or less far")
	var best := 0
	for p in s.tanks:
		best = maxi(best, p.wins)
	if best >= s.target + s.extra:
		_fail("a round of a match that is already won")
	if s.rules.size() > Custom.most_rules(s.custom, s.mode):
		_fail("too many house rules")
	if s.stakes == Stakes.Stage.DECIDER and s.twist >= 0 and OS.get_environment("TREADFUL_TWIST") == "":
		_fail("a twist in a deciding round")


func _come_and_go(s: Sim) -> void:
	var people := s.tanks.filter(func(p): return p.id.begins_with("net"))
	match randi() % 6:
		0: _person(s)
		1: if people: s.remove(people.pick_random().id)
		2, 3: if people: s.set_away(people.pick_random().id)
		4:
			var bots := s.tanks.filter(func(p): return p.bot and not p.away)
			if bots and not Modes.teams(s.mode):
				kicked = true
				s.remove(bots.pick_random().id)
		5: if people:
			kicked = true
			s.kick(people.pick_random().id)


## The host's computer crashes, and the match goes on from what was on file.
func _crash(s: Sim, wait := false) -> Sim:
	if not s.ph in [Sim.Ph.COUNT, Sim.Ph.DRAFT, Sim.Ph.OVER] or s.tanks.any(func(p): return p.wins >= s.target + s.extra):
		return s
	var new := Sim.new(1)
	new.skill = s.skill
	new.gallery = s.gallery
	CarryOn.unpack(new, str_to_var(var_to_str(CarryOn.pack(s))))
	var is_same := func(a, b): return a.wins == b.wins and a.cards == b.cards and a.c == b.c and a.name == b.name
	if new.target + new.extra != s.target + s.extra or new.length != s.length or range(s.tanks.size()).any(func(i): return not is_same.call(s.tanks[i], new.tanks[i])):
		_fail("a crash changes the match")
	for p in new.tanks.duplicate():
		if p.away and randf() < 0.7:
			next_id += 1
			if new.add("net%d" % next_id, p.asked) != p and new.tanks.filter(func(q): return q.asked == p.asked).size() < 2:
				_fail("a friend gets another tank after a crash")
	var hands := new.tanks.map(func(p): return p.cards.duplicate())
	for i in (randi() % 200 if wait else 0):  # they play around until the host goes on
		for p in new.tanks:
			if not p.bot and randf() < 0.3:
				_press(new, p, randi_range(-1, Cards.STARTERS.size() - 1))
		new.step(DT)
	if new.tanks.map(func(p): return p.cards) != hands:
		_fail("waiting to go on changes a hand")
	new.start_match()
	if new.tanks.map(func(p): return p.cards) != hands:
		_fail("going on changes a hand")
	if new.bolts or new.mines:
		_fail("something of the lobby is left when the match goes on")
	return new


func _check(s: Sim) -> void:
	var colours := {}
	var walls := Sim.live_walls(s.map, s.broken, s.t) if s.ph == Sim.Ph.FIGHT else []
	for p in s.tanks:
		colours[p.c] = true
		if not p.pos.is_finite() or not p.vel.is_finite() or not is_finite(p.hp):
			_fail("tank numbers broken")
		elif not Rect2(-60, -60, Sim.W + 120, Sim.H + 120).has_point(p.pos):  # two tanks pushing each other apart may stick out for one step
			_fail("tank outside the arena")
		in_wall[p.c] = in_wall.get(p.c, 0) + 1 if p.grounded() and s.ph == Sim.Ph.FIGHT and walls.any(func(w): return w.touches(p.pos, p.s.r * 0.6)) else 0
		if in_wall[p.c] == 300:
			_fail("a tank is stuck in a wall")
			print("stuck: %s at %s, radius %.0f, in %s" % [p.name, p.pos, p.s.r, walls.filter(func(w): return w.touches(p.pos, p.s.r * 0.6)).map(func(w): return [w.i, w.rect, w.a])])
		if s.ph == Sim.Ph.FIGHT and s.mice.has(p.c) and (p.alive or p.bot):
			_fail("a mouse without a fizzled player")
		if p.alive and p.hp > p.s.hp + 9.0:
			_fail("more health than the most")
		if s.ph == Sim.Ph.DRAFT and s.reveal > 0.0 and (p.pick < 0) != p.offer.is_empty():
			_fail("somebody has not picked")
		if (p.loot or p.lost) and not s.ph in [Sim.Ph.FIGHT, Sim.Ph.OVER, Sim.Ph.WIN]:
			_fail("stolen upgrades outlast the round")
		if p.alive and s.ph == Sim.Ph.FIGHT and (p.saved < 0.0 or p.down or p.lives < 0):
			_fail("odd numbers after a rescue")
		if p.cards.size() > Cards.MAX_UPGRADES:
			_fail("too many cards")
	if s.ph == Sim.Ph.FIGHT:
		var lying := s.snacks + s.stars
		if s.picnic != Vector2.INF:
			lying.append(s.picnic)
		for at: Vector2 in lying:
			if walls.any(func(w): return w.touches(at, 4.0) and not w.moves and not w.train):
				_fail("something lies in a wall")
			if s._over_gap(at, 0.0, s.t):
				_fail("something lies over a gap")
	if colours.size() != s.tanks.size():
		_fail("two tanks share a colour")
	for b in s.bolts:
		if not b.pos.is_finite() or not b.vel.is_finite():
			_fail("bolt numbers broken")
		elif not b.orbiting and not Rect2(-90, -90, Sim.W + 180, Sim.H + 180).has_point(b.pos):  # a ring may stick out
			_fail("bolt outside the arena")
	for b in s.balls:
		if not b.pos.is_finite() or not Rect2(0, 0, Sim.W, Sim.H).grow(5.0).has_point(b.pos):
			_fail("ball outside the arena")
	if s.ph == Sim.Ph.FIGHT and s.balls.is_empty() == Modes.ball_mode(s.mode):
		_fail("a ball too few or too many")
	var stolen := []
	var missing := []
	for p in s.tanks:
		stolen.append_array(p.loot)
		missing.append_array(p.lost)
	stolen.sort()
	missing.sort()
	if s.ph == Sim.Ph.FIGHT and stolen != missing and not kicked:
		_fail("a stolen upgrade is lost or doubled")
	if s.bolts.size() > Sim.MAX_BOLTS + 40:
		_fail("too many bolts")
	if Modes.teams(s.mode) and s.ph != Sim.Ph.LOBBY and s.tanks.size() != 4:
		_fail("2v2 without four tanks")
	for e in s.events:
		if e[0] > told and e[1] in [Sim.Ev.DIE, Sim.Ev.SPARE, Sim.Ev.FUSE, Sim.Ev.OVER, Sim.Ev.WIN, Sim.Ev.GO, Sim.Ev.QUAKE, Sim.Ev.LOAN, Sim.Ev.HAT]:
			owed[e[0]] = e[1]
		told = maxi(told, e[0])
	most.bolts = maxi(most.bolts, s.bolts.size())
	most.echoes = maxi(most.echoes, s.echoes.size())
	most.things = maxi(most.things, s.mines.size() + s.puddles.size() + s.snacks.size() + s.twins.size() + s.gnomes.size() + s.stars.size() + s.bowls.size())
	turn += 1
	if turn % 4:  # a guest hears from the host about every fourth step, allowing for a lost packet now and then
		return
	var snap := s.snapshot()
	var parts := Codec.pack_parts(snap)
	var back := Codec.unpack_snapshot(parts[0])
	for part in parts:
		most.packet = maxi(most.packet, part.size())
		if part.size() > Codec.MTU:
			_fail("packet too big")
	if back.get("more", 0) != parts.size() - 1:
		_fail("the number of parts is wrong")
	for i in range(1, parts.size()):
		back.bolts.append_array(Codec.unpack_bolts(parts[i]).bolts)
	if back.is_empty():
		_fail("packet unreadable")
	for e in back.get("events", []):
		owed.erase(e[0])
	for id in owed.keys():
		if id < s._ev_id - 400 or not s.events.any(func(e): return e[0] == id):
			owed.erase(id)
			_fail("guests never hear about something important")
	if s.ph == Sim.Ph.FIGHT and not back.is_empty():
		fight_steps += 1
		var lost: int = (snap.bolts.size() - back.bolts.size()) / 5
		most.unsent = maxi(most.unsent, lost)
		hidden_steps += int(lost > 0)
		most.parts = maxi(most.parts, parts.size())
	var list := Codec.pack_roster(s.roster(), 0, 1)
	most.roster = maxi(most.roster, list.size())
	if Codec.unpack_roster(list).is_empty():
		_fail("roster unreadable")
