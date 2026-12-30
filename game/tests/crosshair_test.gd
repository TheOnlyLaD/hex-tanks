extends SceneTree
## Checks that the dots in front of a tank show where its shot really goes, on every map and with the cards that change that.
## Run: godot --headless --path . -s tests/crosshair_test.gd

const DT := 1.0 / 60.0
var bad := 0


func _init() -> void:
	seed(7)
	for cards in [[], ["bouncy"], ["ghost"], ["express"], ["huge"], ["shotgun"], ["sticky"]]:
		var off := 0
		var far := 0
		var turned := 0
		for map in Maps.LIST.size():
			if Maps.LIST[map].has("floor") or Maps.every_solid(map).any(func(w): return w.moves or w.timed or w.train or w.tunnel):  # nobody can say what is in the way by then
				continue
			for i in 6:
				var got := _shot(cards, map, i * 1.05 + 0.2)
				off += int(got[0] > 14.0)
				if got[0] > 14.0: print("   ", Maps.LIST[map].name, " ", i, " ", got)
				far += 1
				turned += int(got[1])
		print("      %s: %d shots, %d bounced, %d went elsewhere" % [cards, far, turned, off])
		_ok("%s: the dots tell where the shot goes" % [cards], far > 20 and off <= far / 25)
	var s := Cards.stats([], [])
	_ok("no dots for bolts that circle the tank", Crosshair.path(Vector2(300, 300), 0.0, s.merged({"orbit": 1}, true), 0, 0xffff, 0.0)[0].is_empty())
	_ok("dots stop at the edge under No Edges", Crosshair.path(Vector2(1200, 60), 0.0, s, 0, 0xffff, 0.0, true)[0].all(func(p): return p.x <= Sim.W))
	var from := Time.get_ticks_usec()
	for i in 200:
		Crosshair.path(Vector2(130, 130), i * 0.0314, s, i % Maps.LIST.size(), 0, 0.0)
	print("      %.2f ms each" % ((Time.get_ticks_usec() - from) / 200000.0))
	var img := Crosshair.picture(50, Color.RED)
	_ok("the crosshair has a dark edge, a light ring and a gap between", img.get_pixel(38, 25).v > 0.9 and img.get_pixel(0, 0).a == 0.0 and img.get_pixel(25, 25).r > 0.8 and img.get_pixel(25, 25).g < 0.4)
	print("crosshair problems: ", bad)
	quit(1 if bad else 0)


func _ok(what: String, good: bool) -> void:
	if not good:
		bad += 1
	print("ok    " if good else "FAIL  ", what)


## Casts once and follows the bolt: [how far the worst dot is from its way, whether the dots bounce].
func _shot(ids: Array, map: int, aim: float) -> Array:
	var s := Sim.new(99)
	s.set_custom(Custom.plain())
	s.custom.twists = 0
	s.add("a", "A")
	s.add("b", "B")
	s.start_match()
	var me := s.tanks[0]
	me.cards = ids.map(func(id): return Cards.at(id))
	s.start_round()
	s.map = map
	s.goal = {}
	s.broken = Maps.doors_down(map)
	s.ph = Sim.Ph.FIGHT
	me.pos = Maps.corners(map)[0]
	me.s.spread = 0.0
	me.aim = aim
	me.want_aim = aim
	me.cd = 0.0
	s.tanks[1].pos = me.pos - Vector2.from_angle(aim) * 90.0
	var way := Crosshair.path(me.pos, aim, me.s, map, s.broken, s.t)
	s._flags = {}
	me.shots = 1
	var mid: Sim.Bolt
	var trace := []
	for i in 150:
		s.step(DT)
		me.used_shots = me.shots
		if s.bolts:  # both tanks keep out of the way
			var at: Vector2 = s.bolts[0].pos
			me.pos = Vector2(40.0 if at.x > Sim.W / 2.0 else Sim.W - 40.0, 40.0 if at.y > Sim.H / 2.0 else Sim.H - 40.0)
			s.tanks[1].pos = me.pos
		if s.bolts.is_empty():
			if trace:
				break
			continue
		if trace.is_empty():
			mid = s.bolts[s.bolts.size() / 2]
		elif not s.bolts.has(mid):
			break
		trace.append(mid.pos)
	var worst := 0.0
	for p: Vector2 in way[0]:
		var least := INF
		for i in trace.size() - 1:
			least = minf(least, Geometry2D.get_closest_point_to_segment(p, trace[i], trace[i + 1]).distance_to(p))
		if least < INF:
			worst = maxf(worst, least)
	return [worst if trace.size() > 1 else INF, way[1] < way[0].size()]
