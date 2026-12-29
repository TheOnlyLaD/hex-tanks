extends SceneTree
## Where the time in a match goes: bots fight whole matches in real time, and "people" among them take as long over their cards as you say.
## godot --headless --path . -s tests/balance/minutes.gd -- players=4 people=4 pick=15 ready=-1 mode=0 seconds=60 seed=1
##   pick   seconds each person takes to choose a card
##   ready  seconds each person looks at everybody's cards before pressing Ready, or -1 for never

const FighterSim := preload("fighter_sim.gd")
const DT := 1.0 / 60.0
const PARTS := ["countdown", "fight", "after a round", "after a point", "choosing", "the table"]

var how := {"players": 4, "people": 4, "pick": 15.0, "ready": -1.0, "mode": 0, "seconds": 60, "seed": 1}
var spent := {}
var rounds := 0
var drafts := 0
var out := 0.0          # of an average tank, while others still fight
var table := 0.0        # how long the tables would stay, all added up


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var two := a.split("=")
		how[two[0]] = float(two[1])
	seed(int(how.seed))
	for part in PARTS:
		spent[part] = 0.0
	var end: float = Time.get_ticks_msec() + how.seconds * 1000.0
	var matches := 0
	while Time.get_ticks_msec() < end:  # the last one is played out
		_match()
		matches += 1
	var all := 0.0
	for part in PARTS:
		all += spent[part]
	print("%d matches of %.1f minutes, %.0f rounds, cards %.1f times" % [matches, all / 60.0 / matches, float(rounds) / matches, float(drafts) / matches])
	for part in PARTS:
		print("  %-14s %5.0f s  %2.0f%%" % [part, spent[part] / matches, 100.0 * spent[part] / all])
	print("  out while others fight %.0f%%, a table stays %.1f s if nobody presses Ready" % [100.0 * out / all, table / maxi(1, drafts)])
	quit()


func _match() -> void:
	var s := FighterSim.new(5)
	s.skill = 1
	for i in int(how.players):
		s.add("bot%d" % i, "P%d" % i, true)
	s.set_mode(int(how.mode))
	s.set_length(1)
	s.start_match()
	var people := s.tanks.slice(0, int(how.people))
	var was := -1
	var since := 0.0
	var laid := false
	while s.ph != Sim.Ph.WIN:
		if s.ph != was:
			was = s.ph
			since = s.t
			laid = false
			rounds += int(was == Sim.Ph.COUNT)
			drafts += int(was == Sim.Ph.DRAFT)
		for p in people:
			p.bot = s.ph != Sim.Ph.DRAFT
		if s.ph == Sim.Ph.DRAFT and s.reveal == 0.0 and s.t - since >= how.pick:
			for p in people:
				if p.offer and p.pick < 0:
					s.choose(p, s._bot_pick(p))
		elif s.ph == Sim.Ph.DRAFT and s.reveal > 0.0:
			if not laid:
				laid = true
				table += s.read_t
			if how.ready >= 0.0 and s.reveal >= how.ready:
				for p in people:
					p.ready = true
		spent[_part(s)] += DT
		if s.ph == Sim.Ph.FIGHT:
			out += DT * s.tanks.filter(func(p): return not p.alive).size() / s.tanks.size()
		s.step(DT)


func _part(s: Sim) -> String:
	match s.ph:
		Sim.Ph.COUNT:
			return "countdown"
		Sim.Ph.FIGHT:
			return "fight"
		Sim.Ph.OVER:
			return "after a point" if s.scored() else "after a round"
	return "the table" if s.reveal > 0.0 else "choosing"
