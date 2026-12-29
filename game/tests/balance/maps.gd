extends SceneTree
## Plays bot rounds on every match map, to find the weak ones. See README.md here.
##   godot --headless -s tests/balance/maps.gd -- <two|three|four|teams|hat|boss|ball> <rounds per map> <first map> <last map> <seed>
## Without TREADFUL_TWIST=table, which gives every round that twist, or TWISTS=on there are no twists. LAVA=late has the lava come in as early as in a deciding round.
## Every other round everyone has three random upgrades. One line of JSON per map.

const SQUARE := 40.0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var kind := a[0]
	var rounds := int(a[1])
	seed(int(a[4]) if a.size() > 4 else 1)
	var mode := 0
	for i in Modes.LIST.size():
		if Modes.LIST[i].id == kind:
			mode = i
	var n: int = {"two": 2, "three": 3}.get(kind, 4)
	for m in range(int(a[2]), int(a[3]) + 1):
		if not Maps.fitting(n).has(m) and not Maps.LIST[m].has("finale") or kind == "ball" and not Maps.has_room(m):
			continue
		print(JSON.stringify(_play(m, mode, n, rounds, kind)))
	quit()


func _play(m: int, mode: int, n: int, rounds: int, kind: String) -> Dictionary:
	var out := {"map": m, "name": Maps.LIST[m].name, "kind": kind, "rounds": rounds, "secs": [], "first": [], "pairs": 0, "behind": 0, "far": 0.0,
		"near_wall": 0, "ticks": 0, "on": 0, "near_move": 0, "wins": {}, "starts": {}, "falls": 0, "bumps": 0, "tubes": 0, "trains": 0, "springs": 0, "bells": 0, "kegs": 0, "guns": 0, "map_harm": 0.0, "map_kills": 0, "deaths": 0, "draws": 0, "goals": 0}
	var visits := {}
	for g in rounds:
		var s := Sim.new()
		for i in n:
			s.add("b%d" % i, "B%d" % i, true).skill = 1 + g / 2 % 2
		s.custom.twists = int(OS.get_environment("TREADFUL_TWIST") != "" or OS.get_environment("TWISTS") == "on")
		s.set_mode(mode)
		s.t = randf() * 100.0  # moving pieces are somewhere else each time
		s.start_match()
		s.rules = []
		if g % 2:
			for p in s.tanks:
				var hand := []
				while hand.size() < 3:
					var c := randi() % Cards.LIST.size()
					if Cards.LIST[c].kind != "rule" and s._fits(c, hand):
						hand.append(c)
				p.cards = hand
		s.map_bag = [m]
		s.start_round()
		if OS.get_environment("LAVA"):  # LAVA=late has it come in as early as in a deciding round
			s.stakes = Stakes.Stage.DECIDER
		if s.map != m:  # it doesn't fit this mode, and other maps in its place would only confuse the counts
			out.rounds = 0
			break
		var spots := {}
		for p in s.tanks:
			spots[p.id] = _fold(p.pos, s.tanks, m)
			out.starts[spots[p.id]] = out.starts.get(spots[p.id], 0) + 1
		var seen := 0
		var time := 0.0
		var first := -1.0
		var steps := 0
		while s.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and time < 130.0:
			s.step(1.0 / 60.0)
			for e in s.events:
				if e[0] > seen:
					seen = e[0]
					match e[1]:
						Sim.Ev.FALL: out.falls += 1
						Sim.Ev.BUMP: out.bumps += 1
						Sim.Ev.TUBE: out.tubes += 1
						Sim.Ev.TRAIN: out.trains += 1
						Sim.Ev.SPRING: out.springs += 1
						Sim.Ev.BELL: out.bells += 1
						Sim.Ev.KEG: out.kegs += 1
						Sim.Ev.GUN: out.guns += 1
						Sim.Ev.DIE: out.deaths += 1
			if s.ph != Sim.Ph.FIGHT:
				continue
			time += 1.0 / 60.0
			if first < 0.0 and s.tanks.any(func(p): return p.hp < p.s.hp - 0.5):
				first = time
			steps += 1
			if steps % 6:
				continue
			var live := s.tanks.filter(func(p): return p.alive)
			var walls := s.live_walls(m, s.broken, s.t)
			for p in live:
				out.ticks += 1
				var c := Vector2i(p.pos / SQUARE)
				visits[c] = visits.get(c, 0) + 1
				out.on += int(not Maps.patch_at(m, p.pos).is_empty())
				out.near_wall += int(walls.any(func(w): return w.touches(p.pos, 50.0)))
				out.near_move += int(walls.any(func(w): return (w.moves or w.gate or w.bumper or w.reach > 0.0) and w.touches(p.pos, maxf(60.0, w.reach * 0.6))) or Maps.over_gap(m, p.pos, 50.0))
			for i in live.size():
				for j in i:
					out.pairs += 1
					out.behind += int(not s._open(live[i].pos, live[j].pos, 8.0, walls))
					out.far += live[i].pos.distance_to(live[j].pos)
		out.map_harm += s.map_harm
		out.map_kills += s.map_kills
		out.secs.append(snappedf(time, 0.1))
		out.first.append(snappedf(first, 0.1))
		var won := false
		for p in s.tanks:
			if Modes.won(mode, p.c, s.winner):
				won = true
				out.wins[spots[p.id]] = out.wins.get(spots[p.id], 0) + 1
		out.draws += int(not won)
		out.goals += int(s.goal_winner() >= 0)
	# Floor that nobody uses: squares that a tank can stand on and hardly ever does.
	var free := 0
	var dead := 0
	var still := Maps.solids(m, 0, 0.0).filter(func(w): return not w.moves)
	for x in range(1, 31):
		for y in range(1, 17):
			var at := (Vector2(x, y) + Vector2(0.5, 0.5)) * SQUARE
			if Maps.over_gap(m, at, 10.0) or still.any(func(w): return w.touches(at, 18.0)):
				continue
			free += 1
			# half a turn makes no difference, so count both squares together
			var here: int = visits.get(Vector2i(x, y), 0) + visits.get(Vector2i(31 - x, 17 - y), 0)
			dead += int(here / 2.0 < 0.15 * out.ticks / 480.0)
	out.free = free
	out.dead = dead
	return out


## A triangle is turned upside down half the time: both ways are one spot.
func _fold(at: Vector2, tanks: Array, map: int) -> String:
	if tanks.size() == 3 and tanks.filter(func(q): return q.pos.y > Sim.H / 2.0).size() == 1:
		at = Maps.over(map, at)
	return "%d,%d" % [at.x, at.y]
