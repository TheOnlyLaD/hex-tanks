extends SceneTree
## Rounds that decide a match, on the stages made for them: people who drive into the gaps, a last knockout by a fall, a winner who
## falls as well, and people who leave or are sent away while the ending plays.
## Run: godot --headless --path . -s res://tests/finale_test.gd -- [matches] [seed]

const DT := 1.0 / 60.0
var bad := {}
var seen := {"won": 0, "knocked out by a fall": 0, "winner fell too": 0, "left": 0, "played on": 0}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var first := int(a[1]) if a.size() > 1 else 1
	for k in range(first, first + (int(a[0]) if a else 40)):
		seed(k)
		_match(k)
	print("deciding rounds: ", seen)
	if not a and (seen.won < 10 or seen["winner fell too"] == 0):
		_fail("hardly anything happened", seen)
	for what in bad:
		print("FAIL %s: %d times, first %s" % [what, bad[what][0], bad[what][1]])
	quit(1 if bad else 0)


func _fail(what: String, where: Variant) -> void:
	bad[what] = [bad.get(what, [0])[0] + 1, bad.get(what, [0, where])[1]]


func _match(k: int) -> void:
	var s := Sim.new([3, 5, 7].pick_random())
	s.add("me", "Host")
	s.set_mode([0, 0, 1, 2].pick_random())
	for i in range(1, 4 if s.mode == 1 else randi_range(2, 4)):
		s.add("p%d" % i, "P%d" % i, randf() < 0.3)
	s.start_match()
	var laws := Cards.laws()
	laws.shuffle()
	s.rules = laws.slice(0, Cards.MAX_RULES)
	for p in s.tanks:
		p.wins = s.target - 1
		p.half = randi() % Modes.need(s.mode, s.tanks.size())
	s.map_bag = [range(Maps.LIST.size()).filter(func(m): return Maps.LIST[m].has("finale")).pick_random()]
	s.start_round()
	for p in s.tanks:
		if s._over_gap(p.pos, p.s.r, s.t):
			_fail("a tank starts at a gap", [k, Maps.LIST[s.map].name])
	var last := 0       # the newest event
	var ending := 0.0   # seconds since the last knockout
	var champ := -1
	var alive := {}
	var ways := {}
	for step in roundi(200.0 / DT):
		for p in s.tanks:
			if not p.bot:
				if not ways.has(p.c) or randf() < 0.02:
					ways[p.c] = Vector2.from_angle(randf() * TAU)
				p.move = ways[p.c]
				p.want_aim += randf() * 0.1
				p.fire = randf() < 0.7
				p.hops += int(randf() < 0.01)
		s.step(DT)
		var fell := []
		for e in s.events:
			if e[0] > last:
				last = e[0]
				if e[1] == Sim.Ev.FALL:
					fell.append(e[4])
		if s.ph == Sim.Ph.OVER:
			if ending == 0.0:
				champ = s.winner
				for p in s.tanks:
					alive[p.c] = p.alive
					seen["knocked out by a fall"] += int(not p.alive and fell.has(p.c))
			ending += DT
			seen["winner fell too"] += int(fell.has(champ))
			if s.winner != champ or s.tanks.any(func(p): return p.alive != alive[p.c]):
				_fail("the ending changes how it ended", k)
			if ending > 9.0:
				return _fail("the ending never ends", k)
			if randf() < 0.006:
				var p: Sim.Tank = s.tanks.pick_random()
				if not p.bot and p.id != "me":
					seen.left += 1
					if randf() < 0.3 and p.c != champ:
						s.kick(p.id)
					else:
						s.remove(p.id)
			if s.tanks.size() < 2:
				return
		elif s.ph == Sim.Ph.WIN:
			seen.won += 1
			if s.winner != champ or not s.by_colour(champ):
				_fail("the wrong winner", k)
			if randf() < 0.4:
				_play_on(s, k)
			return
		elif ending > 0.0:  # only half a point, or a draw
			if s.by_colour(champ) and s.by_colour(champ).wins >= s.target + s.extra:
				_fail("somebody has won, but the match goes on", k)
			return
	_fail("the round lasts too long", k)


func _play_on(s: Sim, k: int) -> void:
	seen["played on"] += 1
	s.keep_playing()
	for i in roundi(60.0 / DT):
		for p in s.tanks:
			if p.offer and p.pick < 0 and randf() < 0.05:
				s.choose(p, 0)
		s.step(DT)
		if s.ph == Sim.Ph.FIGHT:
			if Maps.LIST[s.map].has("finale") and s.stakes != Stakes.Stage.DECIDER:
				_fail("a stage for the last round, long before it", k)
			return
	_fail("playing on never starts", k)
