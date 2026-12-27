extends SceneTree
## Bots play the party presets, to see whether they make good matches. Not part of run_all.sh.
## godot --headless --path . -s res://tests/presets_play.gd -- <matches per number of players> [first letters of a name, or surprise]
## For each: seconds a round takes (one in ten is shorter, half, one in ten is longer), minutes a match takes, rounds nobody
## won, knockouts by another tank, and matches in which the winner was behind at some point.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var many := int(args[0]) if args else 4
	var only := args[1] if args.size() > 1 else ""
	var all: Array = [{"name": "Normal match"}] + Presets.LIST + [{"name": "surprise"}]
	for p in all:
		if only and not p.name.to_lower().begins_with(only.to_lower()):
			continue
		for players in [2, 3, 4]:
			_play(p, players, many)
	quit()


func _play(p: Dictionary, players: int, many: int) -> void:
	var rounds := []
	var minutes := []
	var draws := 0
	var fizzled := 0
	var by_tank := 0
	var behind := 0
	var stuck := 0
	for k in many:
		seed(100 * players + k)
		var s := Sim.new(3)
		s.skill = 2
		for i in players:
			s.add("bot%d" % i, "Bot %d" % i, true)
		var c := Presets.surprise() if p.name == "surprise" else Presets.make(p)
		s.set_custom(c)
		s.start_match()
		var was := s.ph
		var alive := {}
		var trailed := {}
		var i := 0
		while s.ph != Sim.Ph.WIN and i < 60 * 1800:
			s.step(1.0 / 60.0)
			i += 1
			for t in s.tanks:
				if alive.get(t.c, false) and not t.alive:
					fizzled += 1
					by_tank += int(t.killer != null)
				alive[t.c] = t.alive and s.ph != Sim.Ph.COUNT
				for q in s.tanks:
					if q.wins > t.wins:
						trailed[t.c] = true
			if s.ph == Sim.Ph.OVER and was == Sim.Ph.FIGHT:
				rounds.append(s.clock)
				draws += int(s.winner < 0)
			was = s.ph
		stuck += int(s.ph != Sim.Ph.WIN)
		minutes.append(i / 3600.0)
		behind += int(trailed.has(s.winner))
		if p.name == "surprise" and s.ph != Sim.Ph.WIN:
			print("stuck: ", Custom.changes(c))
	rounds.sort()
	minutes.sort()
	print("%-20s %d players  round %3d %3d %3d s  match %4.1f min  draws %2d%%  by a tank %3d%%  from behind %2d%%%s" % [p.name, players,
		rounds[rounds.size() / 10], rounds[rounds.size() / 2], rounds[rounds.size() * 9 / 10], minutes[minutes.size() / 2],
		100 * draws / rounds.size(), 100 * by_tank / maxi(1, fizzled), 100 * behind / many, "  STUCK %d" % stuck if stuck else ""])
