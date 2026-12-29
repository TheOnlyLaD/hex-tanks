extends SceneTree
## Tries three-player starting spots on a map without editing it. Everyone has two random upgrades.
## godot --headless -s tests/balance/spots.gd -- <seed> <rounds> <map>:<x,y,x,y,x,y> ...
## BOTS=easy|normal|hard says how good the bots are. Normal ones if not set.

const Fighter := preload("fighter_sim.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]))
	for job in a.slice(2):
		var map := int(job.get_slice(":", 0))
		var n := Array(job.get_slice(":", 1).split(",")).map(func(x): return float(x))
		var trio := [Vector2(n[0], n[1]), Vector2(n[2], n[3]), Vector2(n[4], n[5])]
		var wins := [0, 0, 0]
		for g in int(a[1]):
			var sim := Fighter.new(5)
			if OS.get_environment("BOTS"):
				sim.skill = Sim.SKILLS.find_custom(func(k): return k.name.to_lower() == OS.get_environment("BOTS"))
			for i in 3:
				sim.add("bot%d" % i, "P%d" % i, true)
				sim.tanks[i].cards = sim._draw(["spell", "part"], [])
			sim.map_bag = [map]
			sim.start_round()
			assert(sim.map == map)
			var flip := randf() < 0.5
			var order := [0, 1, 2]
			order.shuffle()
			for i in 3:
				var p := sim.tanks[i]
				p.pos = trio[order[i]]
				if flip:
					p.pos = Maps.over(map, p.pos)
				p.h = p.pos.angle_to_point(Vector2(Sim.W, Sim.H) / 2.0)
				p.aim = p.h
			sim.tm = 0.0
			while sim.ph in [Sim.Ph.COUNT, Sim.Ph.FIGHT] and sim.clock < 90.0:
				sim.step(1.0 / 60.0)
			for i in 3:
				if sim.tanks[i].c == sim.winner:
					wins[order[i]] += 1
		print("SPOT %s|%s|%s" % [Maps.LIST[map].name, job, wins])
	quit()
