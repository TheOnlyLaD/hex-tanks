extends SceneTree
## How often fizzled players come back by cheese, and what that does to rounds. Bots drive the tanks; whoever fizzles is a person with a
## mouse that runs for the nearest cheese, the way scripts/mouse_run.gd drives it, and dawdles a little after each.
## godot --headless --path . -s tests/balance/mice.gd -- players=4 mode=0 seconds=60 seed=1 need=6 dawdle=0.3
##   need     cheeses to come back, or 14 for never
##   dawdle   seconds a person needs to pick the next cheese
##   mice     how many of the players are people. The others are bots, which never have a mouse

const DT := 1.0 / 60.0

const Lab := preload("fighter_sim.gd")

var how := {"players": 4, "mode": 0, "seconds": 60, "seed": 1, "need": 6, "dawdle": 0.3, "mice": 4}


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		how[a.split("=")[0]] = float(a.split("=")[1])
	seed(int(how.seed))
	var end: float = Time.get_ticks_msec() + how.seconds * 1000.0
	var n := {"rounds": 0, "long": 0.0, "lava": 0, "outs": 0, "backs": 0, "wins": 0, "wait": 0.0, "bites": 0, "squash": 0, "late": 0}
	var lengths: Array[float] = []
	while Time.get_ticks_msec() < end:
		var s := Lab.new(5)
		s.enough = int(how.need)
		s.skill = 1
		s.gallery = true
		for i in int(how.players):
			s.add("bot%d" % i, "P%d" % i, true)
		s.set_mode(int(how.mode))
		s.set_length(1)
		s.start_match()
		while s.ph != Sim.Ph.WIN:
			if s.ph == Sim.Ph.FIGHT:
				_round(s, n, lengths)
			s.step(DT)
	lengths.sort()
	print("players %d mode %d need %d: %d rounds of %.1f s (9 in 10 under %.0f), lava in %d%%, knocked out %d, back %d%%, waited %.1f s each, comebacks won %d%%, cheese %.1f and squashed %.2f times a knockout" % [how.players, how.mode, how.need,
		n.rounds, n.long / n.rounds, lengths[lengths.size() * 9 / 10], 100 * n.lava / n.rounds, n.outs, 100 * n.backs / maxi(1, n.outs), n.wait / maxi(1, n.outs), 100 * n.wins / maxi(1, n.backs), float(n.bites) / maxi(1, n.outs), float(n.squash) / maxi(1, n.outs)])
	quit()


func _round(s: Sim, n: Dictionary, lengths: Array[float]) -> void:
	var runs := {}
	var back := {}
	var lazy := {}
	var target := {}
	while s.ph == Sim.Ph.FIGHT:
		for p in s.tanks:
			if p.alive:
				if runs.has(p.c):
					runs.erase(p.c)
					if s.bites.get(p.c, 0) == SimMice.DONE and not back.has(p.c):
						back[p.c] = true
				p.bot = true
				continue
			if p.c >= how.mice or p.c == s.boss:
				continue
			p.bot = false
			n.wait += DT
			if not runs.has(p.c):
				runs[p.c] = MouseRun.new()
				lazy[p.c] = 0.5
				n.outs += 1
			var m: MouseRun = runs[p.c]
			var move := Vector2.ZERO
			lazy[p.c] -= DT
			if m.body and lazy[p.c] <= 0.0:
				var at: Vector2 = target.get(p.c, Vector2.INF)
				var left := m.left(s.cheeses)
				if not left.has(at):
					left.sort_custom(func(a, b): return a.distance_to(m.body.pos) < b.distance_to(m.body.pos))
					at = left[0] if left else Vector2.INF
					target[p.c] = at
				if at != Vector2.INF:
					move = (at - m.body.pos).normalized()
			var world := {"map": s.map, "broken": s.broken, "lava": s.lava, "rules": s.rules, "cheeses": s.cheeses,
				"tanks": s.tanks.filter(func(q): return q.grounded()).map(func(q): return [q.pos, q.s.r, q.c, q.vel.length()]), "bolts": s.bolts.map(func(o): return [o.pos, o.r])}
			var news := m.run(DT, s.t, p.pos, move, world)
			n.squash += int(news.has("squish"))
			s._hear_mouse(p, m.news())
		var had := {}
		for c in runs:
			had[c] = s.by_colour(c).tally.get("cheese", 0.0)
		s.step(DT)
		for c in runs:
			if s.by_colour(c).tally.get("cheese", 0.0) > had[c]:
				lazy[c] = how.dawdle
				n.bites += 1
	for p in s.tanks:
		p.bot = true
	for c in back:
		n.backs += 1
		n.wins += int(Modes.won(s.mode, c, s.winner))
	n.rounds += 1
	n.long += s.clock
	n.lava += int(s.lava > 0.0)
	lengths.append(s.clock)
