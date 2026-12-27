extends SceneTree
## Bolts of enemies hit each other in the air. godot --headless --path . -s tests/clash_test.gd

const DT := 1.0 / 60.0
var bad := 0


func _init() -> void:
	var s := _two()
	_shoot(s, 0, 26.0)
	_shoot(s, 1, 26.0)
	_run(s, 1.0)
	_ok("equal bolts stop each other", s.bolts.is_empty() and _hurt(s) == [0.0, 0.0], _hurt(s))
	s = _two()
	_shoot(s, 0, 60.0)
	_shoot(s, 1, 20.0)
	_run(s, 0.6)
	_ok("a strong one flies on, weaker", s.bolts.size() == 1 and s.bolts[0].o == s.tanks[0] and is_equal_approx(s.bolts[0].d, 40.0))
	_run(s, 1.0)
	_ok("and still hits", _hurt(s)[0] == 0.0 and _hurt(s)[1] > 35.0, _hurt(s))
	s = _two()
	_shoot(s, 0, 26.0).r = 18.0
	_shoot(s, 1, 26.0)
	_run(s, 1.4)
	_ok("a big one beats a small one", _hurt(s)[0] == 0.0 and _hurt(s)[1] > 0.0, _hurt(s))
	s = _two()
	s.tanks[0].s.plough = 1
	_shoot(s, 0, 10.0)
	_shoot(s, 1, 60.0)
	_run(s, 1.4)
	_ok("a plough loses nothing, even to a stronger one", _hurt(s) == [0.0, 10.0], _hurt(s))
	s = _two()
	for i in 2:
		var b := _shoot(s, i, 26.0)
		b.vel *= 4.0
	_run(s, 1.0)
	_ok("very fast ones don't jump past each other", _hurt(s) == [0.0, 0.0], _hurt(s))
	s = _two([["ghost"], []])
	_shoot(s, 0, 26.0)
	_shoot(s, 1, 26.0)
	_run(s, 1.5)
	_ok("ghosts pass through", _hurt(s)[0] > 0.0 and _hurt(s)[1] > 0.0, _hurt(s))
	s = _two([["boom"], []])
	_shoot(s, 0, 26.0)
	_shoot(s, 1, 26.0)
	_ok("exploding ones go off", _saw(s, Sim.Ev.BOOM), "")
	s = _two()
	_shoot(s, 0, 26.0)
	var own := _shoot(s, 1, 26.0)
	own.o = s.tanks[0]
	_run(s, 0.6)
	_ok("your own pass each other", s.bolts.size() == 2, s.bolts.size())
	s = _two([[], [], [], []], 1)
	var foe := -1
	var mate := -1
	for i in [1, 2, 3]:
		if s.mates(s.tanks[0], s.tanks[i]):
			mate = i
		else:
			foe = i
	for pair in [[mate, 2], [foe, 0]]:
		s.bolts.clear()
		_shoot(s, 0, 26.0)
		_shoot(s, 1, 26.0).o = s.tanks[pair[0]]
		s._clash(DT, true)
		for i in 60:
			s._move_bolts(DT)
		_ok("teammates' bolts pass, enemies' don't", s.bolts.size() == pair[1], s.bolts.size())
	_speed()
	print("clash problems: ", bad)
	quit(1 if bad else 0)


func _ok(what: String, good: bool, detail: Variant = "") -> void:
	bad += int(not good)
	print("%s %s %s" % ["ok  " if good else "FAIL", what, detail])


## Two tanks far apart on an empty floor. In 2v2 the other two stand aside.
func _two(hands := [[], []], mode := 0) -> Sim:
	var s := Sim.new(99)
	s.mode = mode
	for i in hands.size():
		s.add("p%d" % i, "P%d" % i)
	s.start_match()
	s.rules = []
	for i in hands.size():
		s.tanks[i].cards = hands[i].map(func(c): return Cards.at(c))
	s.start_round()
	s.map = 0
	s.broken = 255
	s.ph = Sim.Ph.FIGHT
	for i in hands.size():
		s.tanks[i].pos = [Vector2(300, 360), Vector2(900, 360), Vector2(300, 60), Vector2(900, 60)][i]
	return s


func _shoot(s: Sim, i: int, damage: float) -> Sim.Bolt:
	var left := i == 0
	var b := s._bolt(s.tanks[i], Vector2(340 if left else 860, 360), 0.0 if left else PI, s.tanks[i].s)
	b.d = damage
	s.bolts.append(b)
	return b


func _run(s: Sim, seconds: float) -> void:
	for i in roundi(seconds / DT):
		s.step(DT)


func _saw(s: Sim, type: int) -> bool:
	for i in 60:
		s.step(DT)
		if s.events.any(func(e): return e[1] == type):
			return true
	return false


func _hurt(s: Sim) -> Array:
	return s.tanks.map(func(p): return p.tally.taken)


## The worst case, a full arena in which nothing touches, has to stay far below the 16 ms of a frame.
func _speed() -> void:
	var s := _two()
	for i in Sim.MAX_BOLTS:
		_shoot(s, i % 2, 26.0).pos = Vector2(60 + i % 25 * 48, 40 + i / 25 * 40)
	var each := INF
	for k in 20:  # the quickest of them, because other programs hold up the rest
		var from := Time.get_ticks_usec()
		for i in 10:
			s._clash(DT, true)
		each = minf(each, (Time.get_ticks_usec() - from) / 10000.0)
	_ok("a full arena is quick", s.bolts.size() == Sim.MAX_BOLTS and each < 12.0, "%.2f ms" % each)
