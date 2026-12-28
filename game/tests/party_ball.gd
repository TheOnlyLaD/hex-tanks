## Ends a round of Cauldron Ball for party_player.gd. Its own file, so that party_player.gd still works in versions without that mode.


## The ball lands in one cauldron after another.
static func drop(sim: Sim) -> void:
	var open := sim.tanks.filter(func(p): return p.spills < Modes.BALL.spills)
	if open.size() < 2:
		return
	var b: Sim.Ball = sim.balls[0]
	b.wait = 0.0
	b.vel = Vector2.ZERO
	b.last = open.pop_at(randi() % open.size())
	b.pos = SimBall.corner(open.pick_random().pot).move_toward(Vector2(Sim.W, Sim.H) / 2.0, 60.0)
