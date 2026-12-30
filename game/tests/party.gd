extends SceneTree
## Whole online matches between separate copies of the game over a bad connection, with players who crash, leave, lose their line and
## come back. Everything any copy saw is compared with what the host saw. All of it takes about a quarter of an hour:
##   godot --headless -s res://tests/party.gd
## Or choose, with commas between several:
##   ... -- modes=solo,hat people=2,4 line=good|bad|awful plan=cut,crash host=1 at_once=2 keep=FOLDER cards=3 give=fingers stay=santa
## plan: what goes wrong, one thing in each round, see PLANS. host=1 lets the host crash too. cards: how many random ones everyone
## starts with. give: these cards for everyone. stay: house rules that are on all match. keep: puts every copy's diary and output there.
## hurry=0 lets every round take as long as it takes.
## maps: only these, by name, such as maps="Crossroads,High Striker".
## bots=1: the host fills the lobby with bots, and takes one out again.
## twist: this one in every round that can have it, see twists.gd. Then nothing goes wrong before the second round.
## finale=1: every round is on one of the stages that only a deciding round has.
## points=1: to as many points as a normal match has for that many tanks. Else it's 2, which is over sooner.
## length=0|1|2: a short, normal or long match, and the one after it must be the same without asking again. It has as many points as it should.
## starters=0: nobody has an upgrade to start with.
## outs=1: whoever may change the house rules mostly throws one out.
## mice=1: somebody fizzles early in every round, and the rounds are long enough to come back with cheese.
## wagons=1: every train always has all the wagons it can have.
## old=FOLDER plays no match but lets this version meet an older one, whose game/ folder that is (imported once): each must be told who
## needs the newer copy.
## Nothing leaves this computer: each guest talks to the host through a small stand-in for the internet (Line) in this program.

const LINES := {  ## ms there, ms of jitter, lost packets in 100, longest burst of them in ms
	"good": [15.0, 5.0, 0.2, 0.0], "bad": [45.0, 40.0, 4.0, 120.0], "awful": [90.0, 90.0, 9.0, 300.0]}
const PLANS := ["cut", "crash", "quit", "rebind", "draft_crash", "all_cut", "late", "throw_quit", "removed", "take_over", "draft_quit", "theft", "kept", "mute", "esc_removed", "dawdle", "point_crash", "point_take_over", "more_quit", "goal_take_over"]
const NAMES := ["Hosty", "Ann", "Bob", "Cat"]
const SLOW := 3.0            ## Seconds within which every guest must know what the host has shown for that long.
const AGAIN := 6.0           ## Seconds a player gets after coming back before their screen has to be right.
const BIGGEST := 1200        ## Bytes. Bigger packets get lost on some home networks.

var opts := {"modes": "solo,teams,chaos,boss,hat,ball", "people": "2,3,4", "line": "bad", "plan": "", "host": "", "at_once": "4", "keep": "", "cards": "", "give": "", "stay": "", "hurry": "1", "maps": "", "bots": "", "twist": "", "old": "", "finale": "", "points": "", "length": "", "starters": "1", "outs": "", "mice": "", "wagons": ""}
var folder := ""
var parties: Array[Party] = []
var todo: Array[Party] = []


## One guest's way to the host and back.
class Line:
	var near := PacketPeerUDP.new()   # the guest sends here
	var far := PacketPeerUDP.new()    # and this passes it on to the host
	var port := 0
	var host_port := 0
	var guest := ["", 0]
	var how: Array
	var cut := 0.0                    # nothing gets through until then
	var burst := [0.0, 0.0]
	var air := []                     # packets under way: [when, to the host?, bytes]
	var passed := 0
	var missing := 0
	var biggest := 0

	func _init(quality: Array) -> void:
		how = quality
		near.bind(0, "127.0.0.1", 1 << 20)
		port = near.get_local_port()
		rebind()

	## As when a router forgets who is behind it, or a laptop changes to another network.
	func rebind() -> void:
		far = PacketPeerUDP.new()
		far.bind(0, "127.0.0.1", 1 << 20)

	func work(now: float) -> void:
		while near.get_available_packet_count() > 0:
			var d := near.get_packet()
			guest = [near.get_packet_ip(), near.get_packet_port()]
			_send(d, now, 1)
		while far.get_available_packet_count() > 0:
			_send(far.get_packet(), now, 0)
		var later := []
		for a in air:
			if a[0] > now:
				later.append(a)
			elif a[1]:
				if host_port:
					far.set_dest_address("127.0.0.1", host_port)
					far.put_packet(a[2])
			elif guest[1]:
				near.set_dest_address(guest[0], guest[1])
				near.put_packet(a[2])
		air = later

	func _send(d: PackedByteArray, now: float, up: int) -> void:
		biggest = maxi(biggest, d.size())
		passed += 1
		if now < cut or now < burst[up] or d.size() > BIGGEST:
			missing += 1
			return
		if randf() * 100.0 < how[2]:
			missing += 1
			burst[up] = now + randf() * how[3] / 1000.0
			return
		for i in 2 if randf() < 0.005 else 1:  # now and then one arrives twice
			air.append([now + (how[0] + how[1] * (randf() * 0.4 if randf() < 0.9 else randf())) / 1000.0, up, d])


## One copy of the game.
class Copy:
	var name := ""
	var home := ""
	var game := ""            # the folder of its project
	var run := 0
	var pid := 0
	var pipes := {}
	var said := ""            # its output
	var reader: FileAccess
	var half := ""
	var ear := 0
	var line: Line            # null for the host
	var diary := []           # everything it wrote down, all runs one after another
	var latest := {}          # what -> the newest line of that kind
	var off := []             # [from, until]: when it can't be expected to know what goes on
	var mouth := PacketPeerUDP.new()

	func start(again := false) -> void:
		run += 1
		var free := PacketPeerUDP.new()
		free.bind(0, "127.0.0.1")
		ear = free.get_local_port()
		free.close()
		var path := "%s/diary%d.txt" % [home, run]
		DirAccess.make_dir_recursive_absolute(home)
		FileAccess.open(path, FileAccess.WRITE)
		OS.set_environment("HOME", home)
		OS.set_environment("XDG_DATA_HOME", home)
		OS.set_environment("APPDATA", home)
		latest = {}
		half = ""
		var args := ["--headless", "--path", game, "res://tests/party_player.tscn", "--", "--router=none", "--diary=" + path, "--name=" + name, "--ear=%d" % ear]
		if name == "Bob":
			args.append("--sticks")
		pipes = OS.execute_with_pipe(OS.get_executable_path(), args, false)
		pid = pipes.pid
		reader = FileAccess.open(path, FileAccess.READ)

	func stop() -> void:
		if pid:
			OS.kill(pid)
		pid = 0
		listen()

	func tell(order: Dictionary) -> void:
		mouth.set_dest_address("127.0.0.1", ear)
		mouth.put_packet(var_to_str(order).to_utf8_buffer())

	func listen() -> void:
		for p in ["stdio", "stderr"]:
			if pipes.has(p):
				said += (pipes[p] as FileAccess).get_buffer(65536).get_string_from_utf8()
		if not reader:
			return
		var more := reader.get_buffer(1 << 20).get_string_from_utf8()
		if more.is_empty():
			return
		var lines := (half + more).split("\n")
		half = lines[-1]
		for l in lines.slice(0, -1):
			var d: Dictionary = JSON.parse_string(l)
			d.run = run
			diary.append(d)
			latest[d.what] = d

	func ph() -> String:
		return latest.phase.ph if latest.has("phase") else ""

	func round_no() -> int:
		return int(latest.phase.round) if latest.has("phase") else 0

	func away(at: float, until: float) -> bool:
		return off.any(func(o): return o[0] <= until and at <= o[1])


## One match, with everybody in it.
class Party:
	var title := ""
	var mode := 0
	var people := 2
	var plan := []
	var quality: Array
	var host_crash := false
	var home := ""
	var extra := 0
	var give := []
	var stay := []
	var rematch := false      # straight from the awards, or by the lobby and in another mode
	var host: Copy
	var guests: Array[Copy] = []
	var wrong := {}           # what -> how often
	var facts := []
	var done := false
	var tree: SceneTree
	var saved := {}
	var hurry := true
	var bots := false
	var starters := true
	var no_maps := []        # maps that are switched off
	var length := 1         # one of Stakes.LENGTHS
	var points := false      # as many as a normal match has
	var wish := {}           # name -> the last starters asked for, as places in Cards.STARTERS
	var old := ""             # another version's project, see _meet()
	var old_hosts := false
	var next_nod := 0.0

	func now() -> float:
		return Time.get_unix_time_from_system()

	func oops(what: String) -> void:
		wrong[what] = wrong.get(what, 0) + 1

	func work() -> void:
		if now() > next_nod:
			next_nod = now() + 2.0
			for c: Copy in [host] + guests:
				if c and c.pid:
					c.tell({})  # still here
		for g in guests:
			g.line.work(now())
			g.listen()
		if host:
			var seen := host.diary.size()
			host.listen()
			for d in host.diary.slice(seen):
				if d.what == "phase" and d.ph in ["COUNT", "DRAFT"]:
					saved = _build(host.latest.roster.roster)
					saved.round = d.round
					saved.ph = d.ph

	func until(what: String, seconds: float, test: Callable) -> bool:
		var end := now() + seconds
		while now() < end:
			if test.call():
				return true
			await tree.process_frame
		if what:
			oops(what)
		return false

	func pause(seconds: float) -> void:
		await until("", seconds, func(): return false)

	func copy(name: String) -> Copy:
		var c := Copy.new()
		c.name = name
		c.home = home.path_join(name)
		c.game = old if old and (name == "Hosty") == old_hosts else ProjectSettings.globalize_path("res://")
		if name != "Hosty":
			c.line = Line.new(quality)
			c.line.host_port = int(host.latest.port.port)
			guests.append(c)
		return c

	func open(c: Copy) -> bool:
		c.start()
		return await until("%s's game never started" % c.name, 40.0, func(): return c.latest.has("up"))

	func in_roster(name: String) -> Dictionary:
		for p in host.latest.get("roster", {}).get("roster", {}).get("players", []):
			if p.name == name:
				return p
		return {}

	func _build(r: Dictionary) -> Dictionary:
		var by := {}
		for p in r.players:
			by[p.name] = [p.wins, p.half, p.cards]
		return {"rules": r.rules, "players": by}

	func play() -> void:
		host = copy("Hosty")
		if await open(host):
			if old:
				await _meet()
			else:
				await _whole_evening()
				_compare()
		for c in [host] + guests:
			c.stop()
		done = true

	func _open_game() -> bool:
		host.tell({"do": "host"})
		if not await until("the host's game never opened", 15.0, func(): return host.ph() == "LOBBY"):
			return false
		host.tell({"do": "port"})
		return await until("the host has no port", 5.0, func(): return host.latest.has("port"))

	func _meet() -> void:
		if not await _open_game():
			return
		var g := copy("Ann")
		if not await open(g):
			return
		g.tell({"do": "join", "room": "127.0.0.1:%d" % g.line.port})
		await until("the guest wasn't told why they can't join", 20.0, func(): return g.latest.has("failed"))
		await until("the host wasn't told why a friend can't join", 5.0, func(): return host.latest.has("stuck"))
		var theirs: String = g.latest.get("failed", {}).get("why", "")
		var ours: String = host.latest.get("stuck", {}).get("why", "")
		facts.append("the guest reads: " + theirs)
		facts.append("the host reads: " + ours)
		if not ("You need the newest" if not old_hosts else "The host needs the newest") in theirs:
			oops("the guest isn't told who needs the newer copy")
		if not ("a newer" if old_hosts else "an older") in ours:
			oops("the host isn't told who needs the newer copy")
		if in_roster("Ann"):
			oops("the other version got in")

	func _whole_evening() -> void:
		if not await _open_game():
			return
		for i in people - 1:
			var g := copy(NAMES[i + 1])
			if not await open(g):
				return
			g.off.append([0.0, now() + AGAIN])
			g.tell({"do": "join", "room": "127.0.0.1:%d" % g.line.port})
		for g in guests:
			if not await until("%s couldn't join" % g.name, 20.0, func(): return in_roster(g.name) and g.ph() == "LOBBY"):
				return
		host.tell({"do": "mode", "mode": mode})
		if not points:
			host.tell({"do": "target", "target": 2})
		elif length != 1:
			host.tell({"do": "length", "length": length})
		if Modes.teams(mode):
			host.tell({"do": "mix"})
		if extra or stay or no_maps or not starters:
			host.tell({"do": "custom", "custom": {"cards": extra, "rules": 2 if extra else 0, "stay": stay, "maps": no_maps, "starters": int(starters)}})
		await pause(1.5)
		if bots:
			await _seat_bots()
		for g in guests:
			g.tell({"do": "say", "line": "Ready?"})
		await _all_ready()
		for g in guests:
			var c := int(in_roster(g.name).get("c", -1))
			await until("the host never heard %s in the lobby" % g.name, 3.0, func(): return host.diary.any(func(d): return d.what == "event" and d.kind == "TAUNT" and d.a == c))
		await _choose_starters()
		host.tell({"do": "start"})
		if not await until("the match never started", 10.0, func(): return host.ph() in ["COUNT", "FIGHT"]):
			return
		_check_start(mode, length if points else -1)
		if give:
			host.tell({"do": "give", "cards": give})
			await pause(0.5)
		if not hurry:
			host.tell({"do": "slowly"})
		var busy := plan.duplicate()
		if host_crash:
			busy.append("host")
		if OS.get_environment("TREADFUL_TWIST") and not await _next_fight():  # the first round never has one
			return
		for what in busy:
			if not await _next_fight():
				return
			if not await _twisted():
				return
			await pause(randf_range(0.5, 2.5))
			facts.append("round %d%s %s" % [host.round_no(), " (%s)" % host.latest.phase.twist if host.latest.phase.get("twist") else "", what])
			await call("_" + what)
		if not await until("", 600.0 if OS.get_environment("TREADFUL_OUTS") else 90.0, func(): return host.ph() == "WIN"):
			host.tell({"do": "finish"})  # four players can take turns for a long time
			if not await until("the match never ended", 240.0 if hurry else 500.0, func(): return host.ph() == "WIN"):
				return
		await pause(5.0)
		await _second_match()

	## Waits for the next round. Keeps playing if the match is over before everything has gone wrong that should.
	func _next_fight() -> bool:
		var was := host.round_no() if host.ph() != "COUNT" else -1
		for i in 3:
			await until("", 100.0, func(): return host.ph() == "WIN" or (host.ph() == "FIGHT" and host.round_no() != was))
			if host.ph() != "WIN":
				break
			await pause(3.0)
			host.tell({"do": "keep"})
			await until("the host couldn't keep playing", 10.0, func(): return host.ph() != "WIN")
		if host.ph() != "FIGHT":
			oops("no next round after round %d" % was)
		return host.ph() == "FIGHT"

	## Waits for a round with the twist that was asked for. Not every map and score leaves room for it.
	func _twisted() -> bool:
		var twist := OS.get_environment("TREADFUL_TWIST")
		for i in 6:
			if twist and host.latest.phase.twist != twist and not await _next_fight():
				return false
		return true

	## Everyone picks what to start with, some change their mind, and one just as the host presses Start.
	func _choose_starters() -> void:
		if not starters:
			return
		var here: Array = ([host] + guests).filter(func(c): return c.pid and in_roster(c.name) and not in_roster(c.name).bot)
		for i in 3:
			for c in here:
				if i == 0 or randf() < 0.6:
					wish[c.name] = [randi_range(-1, Cards.STARTERS.size() - 1)]
					c.tell({"do": "starter", "starter": wish[c.name][0]})
			await pause([0.3, 0.1, 1.5][i])
		for c in here:
			var p := in_roster(c.name)
			if wish[c.name][0] >= 0 and p.cards != [Cards.STARTERS[wish[c.name][0]]]:
				oops("%s asked for %s in the lobby and has %s" % [c.name, Cards.STARTERS[wish[c.name][0]], p.cards])
		var late: Copy = here.pick_random()
		wish[late.name].append(randi_range(0, Cards.STARTERS.size() - 1))
		late.tell({"do": "starter", "starter": wish[late.name][1]})
		await pause(randf_range(0.0, 0.2))

	## Whether a match begins with the starters that were asked for, each just once, and with as many points to win as it should.
	func _check_start(in_mode: int, length: int) -> void:
		var r: Dictionary = host.latest.roster.roster
		var each: int = int(starters) + Modes.LIST[in_mode].cards + extra
		var fine := 0
		for p in r.players:
			var asked: Array = wish.get(p.name, [-1])
			if not starters:
				if p.cards.size() != each:
					oops("%s starts with %s, and without starters" % [p.name, p.cards])
				continue
			if p.cards.size() != each or p.cards.count(p.cards[0]) != 1 or not p.cards[0] in Cards.STARTERS:
				oops("%s starts with %s" % [p.name, p.cards])
			elif p.bot and r.players.any(func(q): return q.c != p.c and q.cards and q.cards[0] == p.cards[0]):  # there are enough for four
				oops("the bot %s starts with %s, and so does someone else" % [p.name, p.cards[0]])
			elif not p.bot and not -1 in asked and not asked.any(func(k): return p.cards[0] == Cards.STARTERS[k]):
				oops("%s asked for starter %s and got %s" % [p.name, asked, p.cards[0]])
			else:
				fine += 1
			if wish.has(p.name):
				wish[p.name] = [asked[-1]]
		facts.append("%d starters as asked for" % fine)
		if length >= 0:
			var goal := Stakes.goal(in_mode, r.players.size(), length)
			facts.append("%d tanks play to %d" % [r.players.size(), r.target])
			if r.target != goal:
				oops("%d tanks play to %d points and not %d" % [r.players.size(), r.target, goal])

	## The points to win only change when somebody asks for it.
	func _goals() -> void:
		var was := {}
		var asked := -99.0
		for d in host.diary:
			if d.what == "order" and d.get("do", "") in ["finish", "keep", "target", "start", "lobby", "length", "mode", "take_over", "back", "play_on"]:
				asked = d.at
			elif d.what == "roster":
				if was and was.roster.target != d.roster.target and d.at - asked > 2.0 and not _phase_at(d.at).begins_with("LOBBY"):
					oops("the points to win went from %d to %d in %s" % [was.roster.target, d.roster.target, _phase_at(d.at)])
				was = d

	## A round that begins again with another host has the twist it had.
	func _same_twist(was: Dictionary, how: String) -> void:
		if was.ph == "DRAFT" or not was.get("twist"):
			return
		if not await until("no round after %s" % how, 15.0, func(): return host.ph() in ["COUNT", "FIGHT"]):
			return
		var now_: String = host.latest.phase.twist
		facts.append("the round after %s was %s and is %s" % [how, was.twist, now_ if now_ else "plain"])
		if now_ != was.twist and not was.twist in ["table", "first"]:  # not every map has room for these
			oops("twist %s became '%s' after %s" % [was.twist, now_, how])

	func _all_ready() -> void:
		var here := guests.filter(func(g): return g.pid and in_roster(g.name) and not in_roster(g.name).bot)
		for g in here:
			g.tell({"do": "ready"})
		await until("not everyone's ready button reached the host in %s" % host.ph(), 6.0, func(): return here.all(func(g): return g.name in host.latest.get("ready", {}).get("who", [])))

	func _second_match() -> void:
		var won := {}
		for p in host.latest.roster.roster.players:
			won[p.name] = p.won
		if won.values().max() < 1:
			oops("nobody's match win was counted: %s" % won)
		await _all_ready()
		if rematch:
			if not points:
				host.tell({"do": "target", "target": 1})
			host.tell({"do": "start"})
			if not await until("no rematch", 10.0, func(): return host.ph() in ["COUNT", "FIGHT"]):
				return
			_check_start(mode, length if points else -1)
		else:
			host.tell({"do": "lobby"})
			if not await until("no way back to the lobby", 10.0, func(): return host.ph() == "LOBBY"):
				return
			await pause(1.5)
			var next := (mode + 1) % Modes.LIST.size()
			host.tell({"do": "mode", "mode": next})
			if not points:
				length = 0
				host.tell({"do": "length", "length": length})
			await pause(1.0)
			await _all_ready()
			await _choose_starters()
			host.tell({"do": "start"})
			if await until("the second match never started", 10.0, func(): return host.ph() == "COUNT"):
				_check_start(next, length)
		for p in host.latest.roster.roster.players:
			if p.wins != 0 or p.won != won.get(p.name, 0):
				oops("%s starts the second match with %d points and %d match wins, but had %d" % [p.name, p.wins, p.won, won.get(p.name, 0)])
		if host.latest.roster.roster.target > 1:
			await _next_fight()
			await until("", 60.0, func(): return host.ph() != "FIGHT")
			await until("", 60.0, func(): return host.ph() in ["FIGHT", "WIN"])
			host.tell({"do": "finish"})
		if not await until("the second match never ended", 300.0, func(): return host.ph() == "WIN"):
			return
		await pause(3.5)
		host.tell({"do": "leave"})
		for g in guests:
			if g.pid and not g.away(now(), now()):
				await until("%s didn't hear that the host left" % g.name, 5.0, func(): return g.latest.has("lost") and g.latest.lost.run == g.run)
		await pause(0.5)

	# --- what goes wrong ---

	func _someone() -> Copy:
		return guests[randi() % (people - 1)]

	func _gone(g: Copy) -> void:
		g.off.append([now() - 0.3, INF])

	func _here_again(g: Copy) -> void:
		g.off[-1][1] = now() + AGAIN

	## Back with the same tank, driven by the player and not by a bot, and nobody twice.
	func _same_tank(g: Copy, was: Dictionary, how: String) -> void:
		if not await until("%s never got the tank back after %s" % [g.name, how], 20.0, func(): return in_roster(g.name) and not in_roster(g.name).bot and g.ph() != "" and g.latest.phase.run == g.run):
			return
		var p := in_roster(g.name)
		if was and (p.wins < was.wins or p.cards.slice(0, was.cards.size()) != was.cards):
			oops("%s came back after %s with %s, but had %s" % [g.name, how, [p.wins, p.cards], [was.wins, was.cards]])
		var names: Array = host.latest.roster.roster.players.map(func(q): return q.name)
		if names.any(func(n): return names.count(n) > 1 or n == g.name + " 2"):
			oops("someone is there twice after %s: %s" % [how, names])

	func _cut() -> void:
		await _cut_line([_someone()], 5.0)

	func _all_cut() -> void:
		await _cut_line(guests, 4.0)

	func _cut_line(who: Array, seconds: float) -> void:
		var was := {}
		for g in who:
			_gone(g)
			g.line.cut = now() + seconds
			was[g] = in_roster(g.name)
		await until("nobody noticed the cut", seconds, func(): return who.all(func(g): return in_roster(g.name).get("away", false)))
		await until("", seconds, func(): return who.all(func(g): return now() > g.line.cut))
		for g in who:
			_here_again(g)
			await _same_tank(g, was[g], "a cut")

	func _rebind() -> void:
		var g := _someone()
		_gone(g)
		var was := in_roster(g.name)
		g.line.rebind()
		_here_again(g)
		await _same_tank(g, was, "a new address")

	func _crash(g := _someone()) -> void:
		var was := in_roster(g.name)
		_gone(g)
		g.stop()
		if randf() < 0.5:  # else they are back before anyone has noticed
			await until("the host never noticed that %s crashed" % g.name, 8.0, func(): return in_roster(g.name).get("away", false))
		g.off.append(g.off[-1])
		if not await open(g):
			return
		if not g.latest.up.back.begins_with("Back to"):
			oops("no way back on the title after a crash, but '%s'" % g.latest.up.back)
		g.tell({"do": "back"})
		await _same_tank(g, was, "a crash")
		_here_again(g)

	## Waits for a round that can end the match.
	func _at_point() -> bool:
		for i in 8:
			if host.latest.has("stakes") and host.latest.stakes.is[0] >= Stakes.Stage.POINT:
				return true
			if not await _next_fight():
				return false
		return false

	func _point_crash() -> void:
		if await _at_point():
			facts.append("crashes in round %d, stage %d" % [host.round_no(), host.latest.stakes.is[0]])
			await _crash()

	func _point_take_over() -> void:
		if await _at_point():
			var was: int = host.latest.stakes.is[0]
			facts.append("takes over in round %d, stage %d" % [host.round_no(), was])
			await _take_over()
			var again := await until("", 15.0, func(): return host.ph() == "FIGHT")
			if again and host.latest.stakes.is[0] != was:
				oops("stage %d before the change of host, %d after it" % [was, host.latest.stakes.is[0]])

	## One guest doesn't choose a card, while everybody else has and is ready.
	func _dawdle() -> void:
		var g := _someone()
		g.tell({"do": "dawdle", "on": true})
		for i in 3:  # there may be no cards after this round
			await until("", 150.0, func(): return host.ph() in ["DRAFT", "WIN"])
			if host.ph() == "DRAFT" or not await _next_fight():
				break
		if host.ph() == "DRAFT" and in_roster(g.name).offer:
			var others: Array = ([host] + guests).filter(func(c): return c != g and c.pid and not in_roster(c.name).get("away", true)).map(func(c): return c.name)
			var ready := func(): return host.ph() != "DRAFT" or others.all(func(n): return n in host.latest.get("ready", {}).get("who", []))
			if await until("the others couldn't be ready before %s had chosen" % g.name, 25.0, ready) and host.ph() == "DRAFT":
				var from := now()
				await until("%s was still waited for after 25 s" % g.name, 25.0, func(): return in_roster(g.name).pick >= 0)
				facts.append("%s didn't choose, and got a card %.1f s after everyone else was ready" % [g.name, now() - from])
				if now() - from < 17.0:
					oops("%s only got %.1f s to choose" % [g.name, now() - from])
				await until("no round after %s was too slow" % g.name, 30.0, func(): return host.ph() != "DRAFT")
		g.tell({"do": "dawdle", "on": false})

	## One guest asks for more time to read the cards. The others wait for them, but not once they have left.
	func _more_quit() -> void:
		var g := _someone()
		g.tell({"do": "read", "on": true})
		for leaves in [false, true]:
			await until("", 150.0, func(): return host.ph() in ["DRAFT", "WIN"])
			if host.ph() != "DRAFT":
				break
			var from := now()
			var others := func() -> Array: return ([host] + guests).filter(func(c): return c != g and c.pid and in_roster(c.name) and not in_roster(c.name).away and not in_roster(c.name).bot).map(func(c): return c.name)
			var asked := await until("", 50.0, func(): return host.ph() != "DRAFT" or g.latest.has("more") and g.latest.more.at > from)
			if not asked or host.ph() != "DRAFT":
				facts.append("%s couldn't ask for more time" % g.name)
				break
			await until("", 30.0, func(): return host.ph() != "DRAFT" or others.call().all(func(n): return n in host.latest.get("ready", {}).get("who", [])))
			var all_ready := now()
			if leaves:
				var was := in_roster(g.name)
				_gone(g)
				if randf() < 0.5:
					g.tell({"do": "leave"})
				else:
					g.stop()
				await until("%s asked for more time and left, and the others still waited 14 s later" % g.name, 14.0, func(): return host.ph() != "DRAFT")
				facts.append("%s asked for more time and %s: next round after %.1f s" % [g.name, "left" if g.pid else "crashed", now() - all_ready])
				if not g.pid and not await open(g):
					return
				g.tell({"do": "read", "on": false})
				await _back_in(g, was, "asking for more time")
			else:
				await until("no round 47 s after %s asked for more time" % g.name, 47.0, func(): return host.ph() != "DRAFT")
				facts.append("%s asked for more time: the others were ready after %.1f s and the round began after %.1f s" % [g.name, all_ready - from, now() - from])
				if now() - g.latest.more.at < 12.0:
					oops("%s asked for more time and only got %.1f s" % [g.name, now() - g.latest.more.at])
		g.tell({"do": "read", "on": false})

	## The host is gone for good while somebody has part of this map's goal.
	func _goal_take_over() -> void:
		await until("", 20.0, func(): return host.ph() != "FIGHT" or host.latest.get("goal", {}).get("is", []) and (host.latest.goal.is[1] or host.latest.goal.is[4].any(func(d): return d[1] > 0)))
		facts.append("goal when the host went: %s" % [host.latest.get("goal", {}).get("is", [])])
		await _take_over()

	func _draft_crash() -> void:
		if await until("", 150.0, func(): return host.ph() in ["DRAFT", "WIN"]) and host.ph() == "DRAFT":
			await _crash()

	func _draft_quit() -> void:
		if await until("", 150.0, func(): return host.ph() in ["DRAFT", "WIN"]) and host.ph() == "DRAFT":
			await pause(randf_range(0.0, 1.5))
			await _quit()

	## The host crashes just after someone fizzled, when a teammate may be on the way to rescue them.
	func _host_after_fizzle() -> void:
		var before := host.diary.size()
		await until("", 15.0, func(): return host.diary.slice(before).any(func(d): return d.what == "event" and d.kind == "DIE"))
		await pause(0.4)
		if host.ph() == "FIGHT":
			await _host()

	## Whoever stole an upgrade, or was robbed of it, crashes or leaves before it is given back.
	func _theft() -> void:
		var them := func(): return guests.filter(func(g):
			var p := in_roster(g.name)
			return p and p.loot.size() + p.lost.size() > 0)
		await until("", 40.0, func(): return host.ph() != "FIGHT" or them.call())
		var who: Array = them.call()
		if who.is_empty() or host.ph() != "FIGHT":
			facts.append("no guest was in a theft")
			return
		var g: Copy = who.pick_random()
		facts.append("%s drops out as a %s" % [g.name, "thief" if in_roster(g.name).loot else "victim"])
		if randf() < 0.5:
			await _crash(g)
		else:
			await _quit_by(g, "leave")

	func _quit_by(g: Copy, order: String) -> void:
		var was := in_roster(g.name)
		_gone(g)
		g.tell({"do": order})
		await until("%s left, but the host still waits for them" % g.name, 5.0, func(): return in_roster(g.name).get("bot", true))
		g.latest.erase("phase")
		await _back_in(g, was, "leaving")

	func _back_in(g: Copy, was: Dictionary, how: String) -> void:
		if host.ph() == "LOBBY":  # nobody was left to play with
			facts.append("alone, so back in the lobby")
			was = {}
		g.tell({"do": "join", "room": "127.0.0.1:%d" % g.line.port})
		await _same_tank(g, was, how)
		_here_again(g)
		if host.ph() == "LOBBY":
			host.tell({"do": "start"})
			await until("couldn't start again", 10.0, func(): return host.ph() == "COUNT")

	## Knocked out, throwing something, talking and leaving, all in one frame.
	func _throw_quit() -> void:
		var g := _someone()
		await until("", 15.0, func(): return host.ph() != "FIGHT" or (g.latest.has("event") and g.diary.slice(-12).any(func(d): return d.what == "event" and d.kind == "DIE" and d.a == in_roster(g.name).get("c", -1))))
		await pause(0.5)
		await _quit_by(g, "throw_and_leave")

	func _quit() -> void:
		await _quit_by(_someone(), "leave")

	## Sent away by the host, and back again.
	func _removed(g := _someone(), how := Callable()) -> void:
		_gone(g)
		g.latest.erase("lost")
		g.latest.erase("phase")
		if how:
			how.call()
		else:
			host.tell({"do": "remove", "name": g.name})
		if await until("%s wasn't told about being removed" % g.name, 6.0, func(): return g.latest.has("lost")) and not "removed you" in g.latest.lost.why:
			oops("%s was removed, but reads: %s" % [g.name, g.latest.lost.why])
		await until("%s was removed but still has a seat" % g.name, 5.0, func(): return in_roster(g.name).is_empty() or in_roster(g.name).bot)
		await pause(1.0)
		await _back_in(g, {}, "being removed")

	## The same with the buttons under Esc.
	func _esc_removed() -> void:
		var g := _someone()
		await _open_players(host)
		host.tell({"do": "press", "on": "chat_sheet", "text": "Remove", "row": g.name})
		await pause(0.3)
		await _removed(g, func():
			host.tell({"do": "press", "on": "chat_sheet", "text": "Sure?", "row": g.name}))
		host.tell({"do": "menu", "open": false})

	func _open_players(c: Copy) -> void:
		c.tell({"do": "menu", "open": true})
		await pause(0.2)
		c.tell({"do": "press", "on": "pause", "text": "Players and chat"})
		await pause(0.3)

	## A guest mutes the host for a while. Only this guest must stop reading the host.
	func _mute() -> void:
		var g := _someone()
		await _open_players(g)
		g.tell({"do": "press", "on": "chat_sheet", "text": "Mute", "row": host.name})
		await pause(3.5)  # what was said just before may still be on its way, or on screen
		var from := now()
		var reads := func(c: Copy, since: float) -> bool: return c.diary.any(func(d): return d.what == "reads" and d.of == host.name and d.at > since)
		for i in 3:
			host.tell({"do": "say", "line": "Ready?"})
			await pause(1.5)
		if reads.call(g, from):
			oops("%s muted the host but still reads them" % g.name)
		for other in guests:
			if other != g and other.pid and not other.away(from, now()) and not reads.call(other, from):
				oops("%s doesn't read the host, whom %s muted" % [other.name, g.name])
		from = now()
		g.tell({"do": "press", "on": "chat_sheet", "text": "Unmute", "row": host.name})
		g.tell({"do": "menu", "open": false})
		await pause(0.5)
		host.tell({"do": "say", "line": "Ready?"})  # not heard if it says something by itself just before, so that counts too
		await until("%s unmuted the host but can't read them" % g.name, 4.0, func(): return reads.call(g, from))
		facts.append("%s muted the host for a while" % g.name)

	## Bots in every free seat, one of them out, and in again.
	func _seat_bots() -> void:
		for what in ["Add bot", "Add bot", "Add bot", "Remove", "Add bot"]:
			var before: Array = host.latest.roster.roster.players
			if what == "Add bot" and before.size() == Sim.MAX_PLAYERS:
				continue
			var free: int = range(Sim.MAX_PLAYERS).filter(func(c): return not before.any(func(p): return p.c == c))[0] if what == "Add bot" else -1
			var out: Dictionary = {} if what == "Add bot" else before.filter(func(p): return p.bot)[0]
			host.tell({"do": "press", "on": "lobby", "text": what, "row": out.get("name", "")})
			var as_it_should := func(c: Copy) -> bool:
				var p: Array = c.latest.roster.roster.players
				return p.any(func(q): return q.c == free and q.bot) if free >= 0 else not p.any(func(q): return q.c == out.c)
			for c in [host] + guests:
				await until("%s: '%s' in the lobby did nothing for seat %d" % [c.name, what, free if free >= 0 else out.c], 3.0, func(): return as_it_should.call(c))
			await pause(0.6)
		facts.append("lobby: %s" % ", ".join(host.latest.roster.roster.players.map(func(p): return p.name + (" (bot)" if p.bot else ""))))

	func _late() -> void:
		if guests.any(func(g): return g.name == "Dan"):
			return
		var g := copy("Dan")
		g.off.append([0.0, INF])
		if not await open(g):
			return
		if OS.get_environment("TREADFUL_TWIST") and (host.ph() != "FIGHT" or not host.latest.phase.twist) and not (await _next_fight() and await _twisted()):  # starting the game took too long
			return
		facts.append("joins in %s, round %d %s" % [host.ph(), host.round_no(), host.latest.phase.get("twist", "")])
		g.tell({"do": "join", "room": "127.0.0.1:%d" % g.line.port})
		if people == 4:
			await until("a fifth player wasn't told that the game is full", 15.0, func(): return g.latest.has("lost") or g.latest.has("failed"))
			if in_roster("Dan"):
				oops("a fifth player got in")
			g.stop()
			guests.erase(g)  # nobody to cut off or to compare later
			return
		await _same_tank(g, {}, "joining late")
		_here_again(g)

	## The host keeps playing after the match was won, and then crashes.
	func _kept() -> void:
		host.tell({"do": "finish"})
		if not await until("the match never ended", 100.0, func(): return host.ph() == "WIN"):
			return
		await pause(3.0)
		if await _next_fight():
			await _host()

	func _host() -> void:
		var was := saved
		var round_was: Dictionary = host.latest.phase
		var target: int = host.latest.roster.roster.target
		for g in guests:
			_gone(g)
		host.stop()
		for g in guests:
			g.line.host_port = 0  # another match in this test may get that port
		await pause(randf_range(3.0, 9.0))
		if not await open(host):
			return
		if host.latest.up.back != "Carry on your match":
			oops("the host can't carry on after a crash, the title says '%s'" % host.latest.up.back)
			return
		host.tell({"do": "back"})
		host.tell({"do": "port"})
		await until("", 5.0, func(): return host.latest.has("port"))
		host.tell({"do": "port"})
		await pause(0.5)
		var there := guests.filter(func(g): return g.pid != 0)
		for g in there:
			g.line.host_port = int(host.latest.port.port)
		await until("not everyone came back to the host's saved match", 25.0, func(): return host.ph() == "LOBBY" and there.all(func(g): return in_roster(g.name) and not in_roster(g.name).away))
		for g in [host] + there:
			await until("%s's lobby has another target than %d" % [g.name, target], 3.0, func(): return g.latest.roster.roster.target == target)
		host.tell({"do": "start"})
		if not await until("the saved match never went on", 10.0, func(): return host.ph() in ["COUNT", "DRAFT"]):
			return
		if not _same_match(saved, was):
			oops("not the same match after the host crashed: %s, and before %s" % [saved, was])
		if host.latest.roster.roster.target != target:
			oops("the target went from %d to %d" % [target, host.latest.roster.roster.target])
		if round_was.ph in ["COUNT", "FIGHT"]:
			await _same_twist(round_was, "the host's crash")
		facts.append("played on to %d points after the crash" % target)
		for g in there:
			_here_again(g)

	## Someone who joined after the match was last saved comes back as a new player, so only the others count.
	func _same_match(after: Dictionary, before: Dictionary) -> bool:
		var them := after.duplicate(true)
		for n in after.players:
			if not before.players.has(n):
				them.players.erase(n)
		return JSON.stringify(them) == JSON.stringify(before)

	## The host is gone for good, and one of the guests opens the match. The others join there, and then the old host as well.
	func _take_over() -> void:
		var was := saved
		var round_was: Dictionary = host.latest.phase
		for g in guests:
			_gone(g)
		var old := host
		old.stop()
		for g in guests:
			g.line.host_port = 0  # another match in this test may get that port
		await pause(21.0)
		_compare()
		var heir := _someone()
		facts.append("%s takes over" % heir.name)
		guests.erase(heir)
		for c: Copy in guests + [heir, old]:  # from here on, everything is compared with the new host
			c.diary = []
			c.said = ""
			c.off = [[0.0, INF]]
			c.latest = {}
		host = heir
		host.line = null
		host.tell({"do": "take_over"})
		if not await until("%s couldn't open the match" % host.name, 10.0, func(): return host.ph() == "LOBBY"):
			return
		host.tell({"do": "port"})
		await until("the new host has no port", 5.0, func(): return host.latest.has("port"))
		old.line = Line.new(quality)
		for g in guests:
			g.tell({"do": "leave"})
		guests.append(old)
		if not await open(old):
			return
		for g in guests:
			g.line.host_port = int(host.latest.port.port)
			g.tell({"do": "join", "room": "127.0.0.1:%d" % g.line.port})
		for g in guests:
			await _same_tank(g, {}, "a change of host")
		host.tell({"do": "start"})
		if not await until("the match never went on with a new host", 10.0, func(): return host.ph() in ["COUNT", "DRAFT"]):
			return
		if not _same_match(saved, was):
			oops("not the same match with a new host: %s, and before %s" % [saved, was])
		if round_was.ph in ["COUNT", "FIGHT"]:
			await _same_twist(round_was, "a change of host")
		for g in guests:
			_here_again(g)

	# --- afterwards ---

	func _compare() -> void:
		_goals()
		_picks()
		for c: Copy in [host] + guests:
			c.listen()
			for d in c.diary:
				if d.what == "wrong":
					oops("%s: %s" % [c.name, d.why])
				elif d.what == "failed" and c.name != "Dan":
					oops("%s: %s" % [c.name, d.why])
				elif d.what == "lost" and not c.away(d.at, d.at) and not "host closed" in d.why and not "host left" in d.why:
					oops("%s was thrown out: %s" % [c.name, d.why])
			_errors(c)
		for g in guests:
			_versions(g, "roster", func(d): return JSON.stringify(d.roster))
			_versions(g, "phase", func(d): return JSON.stringify([d.ph, d.round, d.map, d.winner, d.mode, d.get("twist", "")]))
			_versions(g, "walls", func(d): return JSON.stringify([d.map, d.gone]), 1.2)
			_walls(g)
			_starts(g)
			_causes(g)
			_screens(g)
			_versions(g, "goal", func(d): return JSON.stringify(d.is), 1.2)
			_versions(g, "mice", func(d): return JSON.stringify(d.is), 1.2)
			_versions(g, "living", func(d): return JSON.stringify(d.is), 1.2)
			facts.append("%s's biggest packet had %d bytes" % [g.name, g.line.biggest])
			_wins(g)
			_hops(g)
			_versions(g, "stakes", func(d): return JSON.stringify(d.is))
			_endings(g)
			_events(g)
			if g.line.biggest > BIGGEST:
				oops("a packet of %d bytes" % g.line.biggest)
		facts.append("lines lost %s%%" % [guests.map(func(g): return roundi(100.0 * g.line.missing / maxi(1, g.line.passed)))])

	func _errors(c: Copy) -> void:
		var lines := c.said.split("\n")
		for i in lines.size():
			if lines[i].contains("ERROR:") and not lines[i].contains("leaked") and not lines[i].contains("still in use"):
				oops("%s: %s %s" % [c.name.replace("Ann", "guest").replace("Bob", "guest").replace("Cat", "guest").replace("Dan", "guest"), lines[i].strip_edges(), lines[i + 1].strip_edges() if i + 1 < lines.size() else ""])

	## Whatever the host showed for a while, a guest must have had too, soon after.
	func _versions(g: Copy, what: String, text: Callable, slow := SLOW) -> void:
		var his := host.diary.filter(func(d): return d.what == what)
		var ours := g.diary.filter(func(d): return d.what == what)
		var slowest := 0.0
		if what == "roster" and quality == LINES.awful:
			slow *= 2.0  # sent only now and then, and a third gets lost
		for i in his.size():
			var from: float = his[i].at
			var till: float = his[i + 1].at if i + 1 < his.size() else host.diary[-1].at
			if till - from < slow or g.away(from, from + slow) or his[i].run != (his[i + 1].run if i + 1 < his.size() else his[i].run):
				continue
			var want: String = text.call(his[i])
			var before := ours.filter(func(d): return d.at < minf(from + slow, till - 0.5))  # a host busy with the next map writes it down late
			var same := before.filter(func(d): return d.at > from - 1.0 and text.call(d) == want)
			if same:
				slowest = maxf(slowest, same[0].at - from)
			if not before or text.call(before[-1]) != want:
				oops("%s of %s is not the host's in %s: %s" % [what, g.name, _phase_at(from), _difference(text.call(before[-1]), want) if before else "nothing yet"])
		facts.append("%s got each %s within %d ms" % [g.name, what, slowest * 1000])

	## Never other walls or doors than the host had at that moment of the match.
	func _walls(g: Copy) -> void:
		var his := host.diary.filter(func(d): return d.what == "walls")
		var changes := 0
		for d in g.diary:
			if d.what != "walls":
				continue
			changes += 1
			var then := his.filter(func(h): return h.t <= d.t)
			if then and then[-1].map == d.map and then[-1].gone != d.gone and not his.any(func(h): return absf(h.t - d.t) < 40.0 and h.gone == d.gone):
				oops("%s has walls %d on %s at %d ms, the host had %d" % [g.name, d.gone, d.map, d.t, then[-1].gone])
		var pushed := g.diary.filter(func(d): return d.what == "feel" and d.by_walls).map(func(d): return "%s %s" % [d.map, d.by_walls])
		facts.append("%s saw %d changes of walls and doors, the host made %d. Own tank jumped by them: %s" % [g.name, changes, his.size(), pushed if pushed else "never"])

	## Everyone begins a round on the same spots everywhere.
	func _starts(g: Copy) -> void:
		var same := 0
		for d in g.diary:
			if d.what != "starts" or g.away(d.at, d.at):
				continue
			var his := host.diary.filter(func(h): return h.what == "starts" and h.round == d.round and h.map == d.map and absf(h.at - d.at) < 3.0)
			if his.is_empty():
				continue
			for p in d.spots:
				var there := his.map(func(h): return h.spots.filter(func(q): return q[0] == p[0])).filter(func(q): return q).map(func(q): return q[0])
				if there and there.all(func(q): return Vector2(p[1], p[2]).distance_to(Vector2(q[1], q[2])) > 3.0):
					oops("%s has tank %d start at %s on %s in round %d, the host at %s" % [g.name, p[0], p.slice(1), d.map, d.round, there[-1].slice(1)])
				same += 1
		facts.append("%s compared %d starting spots" % [g.name, same])

	## Whoever reaches the goal of a map wins the round, on every screen.
	func _wins(g: Copy) -> void:
		var won := []
		for c: Copy in [host, g]:
			for d in c.diary:
				if d.what == "event" and d.kind == "GOAL" and d.b == SimGoal.Goal.WON and not (c == g and g.away(d.at, d.at + 1.5)):
					var over := c.diary.filter(func(o): return o.what == "phase" and o.ph == "OVER" and absf(o.at - d.at) < 1.5)
					if over.is_empty() or over[0].winner != d.a and not Modes.mates(Modes.LIST.find_custom(func(m): return m.id == over[0].mode), over[0].winner, d.a):
						oops("%s: tank %d reached the goal, but the round's winner is %s" % [c.name, d.a, over.map(func(o): return o.winner)])
					if c == host:
						won.append("%s by %d" % [over[0].map if over else "?", d.a])
		facts.append("%d rounds on maps with a goal, won by reaching it: %s" % [host.diary.filter(func(d): return d.what == "phase" and d.ph == "FIGHT" and Maps.LIST.any(func(m): return m.name == d.map and m.has("win"))).size(), ", ".join(won) if won else "none"])

	## After every pick, the house rules are what the round's winners chose: one more, or one of the old ones less.
	func _picks() -> void:
		var is_rule := func(p: Dictionary) -> bool: return p.offer and Cards.LIST[Cards.at(p.offer[0])].kind == "rule"
		var before := {}
		var after := {}
		var made := 0
		var thrown := 0
		var tossed := 0
		var saved_by := 0
		var back := 0
		for d in host.diary + [{"what": "phase", "ph": "", "at": 0.0}]:
			if d.what == "event" and d.kind == "RESCUE":
				saved_by += 1
			elif d.what == "event" and d.kind == "BACK" and d.b == 1:
				back += 1
			elif d.what == "roster":
				if d.roster.players.any(is_rule):
					before = before if before else d.roster
					after = d.roster
			elif d.what == "phase" and d.ph != "DRAFT" and after:
				var votes := {}
				for p in after.players.filter(is_rule):
					if p.pick >= 0:
						votes[int(p.pick)] = p
				var fits := func(k: int) -> bool:
					var p: Dictionary = votes[k]
					var card: String = p.offer[k]
					if k >= p.offer.size() - int(p.outs):
						return after.rules == before.rules.filter(func(r): return r != card)
					var rest: Array = after.rules.filter(func(r): return r != card)
					return after.rules.has(card) and rest.all(func(r): return r in before.rules) and before.rules.size() - rest.size() <= 1
				if votes and before.players.any(is_rule) and not votes.keys().any(fits):
					oops("house rules %s became %s with votes %s" % [before.rules, after.rules, votes.keys().map(func(k): return [k, votes[k].offer, votes[k].outs])])
				tossed += int(votes.size() > 1)
				if after.rules.size() < before.rules.size():
					thrown += 1
				elif votes:
					made += 1
				before = {}
				after = {}
		facts.append("house rules: %d made, %d thrown out, %d of them by a coin toss. %d rescues, %d came back with cheese" % [made, thrown, tossed, saved_by, back])

	## How often a hop went somewhere else than the guest's own screen first showed.
	func _hops(g: Copy) -> void:
		var all := 0
		var cheese := [0, 0]
		for d in g.diary:
			if d.what == "hops":
				all += int(d.n)
			elif d.what == "cheese":
				cheese[0] = maxi(cheese[0], d.seen)
				cheese[1] = maxi(cheese[1], d.counted)
		var off := g.diary.filter(func(d): return d.what == "hop_off" and not g.away(d.at, d.at))
		var odd := off.filter(func(d): return not d.hit and not d.walls)
		facts.append("%s hopped %d times. Off by 40 to 100: %d, by more: %d, after a hit, a throw or a moving wall: %d. Cheese on screen %d, by the host %d" % [g.name, all,
			odd.filter(func(d): return d.by <= 100).size(), odd.filter(func(d): return d.by > 100).size(), off.size() - odd.size(), cheese[0], cheese[1]])

	## The same cause for every knockout. A guest that never heard it shows a plain one.
	func _causes(g: Copy) -> void:
		var his := {}
		for d in host.diary:
			if d.what == "cause":
				his[d.id] = d.why
		var all := 0
		var plain := 0
		for d in g.diary:
			if d.what == "cause" and his.has(d.id):
				all += 1
				if d.why != his[d.id]:
					if d.why == Why.BOLT:
						plain += 1
					else:
						oops("%s shows knockout %d as %d, the host as %d" % [g.name, d.id, d.why, his[d.id]])
		facts.append("%s showed %d knockouts, %d without their cause" % [g.name, all, plain])

	func _phase_at(at: float) -> String:
		var out := ""
		for d in host.diary:
			if d.what == "phase" and d.at <= at + 0.01:
				out = "%s, round %d" % [d.ph, d.round]
		return out

	## Only the parts that aren't the same.
	func _difference(a: String, b: String) -> String:
		var x: Variant = JSON.parse_string(a)
		var y: Variant = JSON.parse_string(b)
		if not (x is Dictionary and y is Dictionary):
			return "%s, the host has %s" % [a, b]
		var out := PackedStringArray()
		for k in y:
			if x.get(k) != y[k] and k != "players":
				out.append("%s %s, the host has %s" % [k, x.get(k), y[k]])
		if x.players.size() != y.players.size():
			out.append("%d players, the host has %d" % [x.players.size(), y.players.size()])
		else:
			for i in y.players.size():
				for k in y.players[i]:
					if x.players[i].get(k) != y.players[i][k]:
						out.append("%s's %s is %s, the host has %s" % [y.players[i].name, k, x.players[i].get(k), y.players[i][k]])
		return "; ".join(out)

	func _screens(g: Copy) -> void:
		var his := host.diary.filter(func(d): return d.what == "sees")
		var cut := host.diary.filter(func(d): return d.what == "order" and d.get("do", "") == "finish").map(func(d): return d.at)  # guests hear of the new points to win a little later
		for d in g.diary.filter(func(d): return d.what == "sees"):
			if d.name != g.name and not g.away(d.at, d.at):
				oops("%s drives the tank of %s" % [g.name, d.name])
			for h in his:
				if h.ph == d.ph and h.round == d.round and absf(h.at - d.at) < 2.0 and not g.away(d.at, d.at):
					if h.screens.filter(func(s): return s != "pause") != d.screens.filter(func(s): return s != "pause") or h.podium != d.podium:
						oops("in %s, guests see %s and the host %s" % [d.ph, d.screens, h.screens])
					if h.get("stakes") != d.get("stakes") and d.ph != "DRAFT" and not cut.any(func(at): return h.at > at - 1.0 and h.at < at + SLOW):
						oops("in %s, round %d, %s says %s is at stake, the host %s" % [d.ph, d.round, g.name, d.stakes, h.stakes])
					var joined := host.diary.any(func(r): return r.what == "banner" and (r.text.ends_with(" joined.") or r.text.ends_with(" left the game.")) and absf(r.at - h.at) < 1.0)
					if h.tanks != d.tanks and not joined:
						oops("in %s, guests have tanks %s and the host %s" % [d.ph, d.tanks, h.tanks])

	## A won match is celebrated by everyone and only then, and the podium follows the replay at once.
	func _endings(g: Copy) -> void:
		var all := {}
		for c: Copy in [host, g]:
			all[c] = c.diary.filter(func(d): return d.what == "ending" and d.of == "party" and d.is)
		var ends := host.diary.filter(func(d): return d.what == "phase" and d.ph == "WIN")
		for d in all[g]:
			if not all[host].any(func(h): return h.is == d.is and absf(h.at - d.at) < 2.0) and not g.away(d.at, d.at):
				oops("%s celebrates tank %s in round %d and the host doesn't" % [g.name, d.is, d.round])
		for h in all[host]:
			if not ends.any(func(e): return e.at > h.at and e.at < h.at + 8.0) and h.at < host.diary[-1].at - 8.0:
				oops("tank %s is celebrated in round %d, but the match goes on" % [h.is, h.round])
			if not g.away(h.at - 0.5, h.at + 1.0) and not all[g].any(func(d): return h.is == d.is and absf(h.at - d.at) < 2.0):
				oops("%s doesn't celebrate tank %s in round %d" % [g.name, h.is, h.round])
		var plain := ends.filter(func(e): return not all[host].any(func(h): return e.at > h.at and e.at < h.at + 8.0)).size()
		var waits := []
		for e in ends:
			for c: Copy in [host, g]:
				if c == g and g.away(e.at - 6.0, e.at + 1.0):
					continue
				var up := c.diary.filter(func(d): return d.what == "ending" and d.of == "podium" and d.is and absf(d.at - e.at) < 3.0)
				if up.is_empty():
					oops("%s sees no podium at the end of round %d" % [c.name, e.round])
					continue
				var over := c.diary.filter(func(d): return d.what == "ending" and d.of == "replay" and not d.is and d.at > e.at - 6.0 and d.at < up[0].at + 0.1)
				waits.append("%s %.2f s%s" % [c.name, up[0].at - e.at, ", %.2f s after the replay" % (up[0].at - over[-1].at) if over else ", no replay"])
		facts.append("%d matches won, %d of them without a celebration. Podium after the host's end: %s" % [ends.size(), plain, "; ".join(waits)])

	func _events(g: Copy) -> void:
		var ours := {}
		for d in g.diary:
			if d.what == "event":
				ours[[d.id, d.kind]] = true
		var all := 0
		var missed := {}
		for d in host.diary:
			if d.what == "event" and not g.away(d.at - 0.5, d.at + 1.0) and d.at < host.diary[-1].at - 3.0:
				all += 1
				if not ours.has([d.id, d.kind]):
					missed[d.kind] = missed.get(d.kind, 0) + 1
		var feel := g.diary.filter(func(d): return d.what == "feel")
		var updates := 0
		var jumps := 0
		var under := 0.0
		for d in feel:
			updates += d.updates
			jumps += d.jumps
			under = maxf(under, d.most_under)
		facts.append("%s missed %s of %d big events, own tank jumped %d times in %d updates (worst round: 9 in 10 under %s)" % [g.name, missed if missed else "none", all, jumps, updates, under])
		if missed.values().reduce(func(a, b): return a + b, 0) > maxi(1, all / 50):
			oops("%s missed too many events: %s of %d" % [g.name, missed, all])


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if opts.twist:
		OS.set_environment("TREADFUL_TWIST", opts.twist)  # for all copies
	if opts.mice:
		OS.set_environment("TREADFUL_MICE", "1")
	if opts.wagons:
		OS.set_environment("TREADFUL_WAGONS", "1")
	if opts.outs:
		OS.set_environment("TREADFUL_OUTS", "1")
	if opts.finale:
		OS.set_environment("TREADFUL_FINALE", "1")
	folder = opts.keep if opts.keep else OS.get_temp_dir().path_join("party%d" % OS.get_process_id())
	if opts.old:
		for file in ["party_player.gd", "party_player.tscn"]:
			DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/" + file), opts.old.path_join("tests").path_join(file))
		for hosts in [false, true]:
			var p := Party.new()
			p.tree = self
			p.quality = LINES[opts.line]
			p.hurry = opts.hurry != "0"
			p.old = opts.old
			p.old_hosts = hosts
			p.title = "%s hosts, %s joins" % (["the old version", "this one"] if hosts else ["this version", "the old one"])
			p.home = folder.path_join("old%d" % int(hosts))
			todo.append(p)
		return
	var i := 0
	for m in opts.modes.split(","):
		for n in opts.people.split(","):
			var p := Party.new()
			p.tree = self
			p.mode = range(Modes.LIST.size()).filter(func(k): return Modes.LIST[k].id == m)[0]
			p.people = int(n)
			p.quality = LINES[opts.line]
			p.hurry = opts.hurry != "0"
			p.plan = Array(opts.plan.split(",", false)) if opts.plan else [PLANS[i % PLANS.size()], PLANS[(i + 3) % PLANS.size()], PLANS[(i + 5) % PLANS.size()]]
			p.host_crash = opts.host == "1" or (opts.host == "" and i % 3 == 1)
			p.extra = int(opts.cards) if opts.cards else [0, 3][i % 2]
			p.rematch = i % 2 == 1
			p.give = Array(opts.give.split(",", false))
			p.bots = opts.bots == "1"
			p.starters = opts.starters != "0"
			if opts.maps:
				p.no_maps = Maps.fitting(2).filter(func(k): return not Maps.LIST[k].name in opts.maps.split(","))
			else:
				p.no_maps = Maps.spares()
			p.points = opts.points == "1" or opts.length != ""
			if opts.length:
				p.length = int(opts.length)
			p.stay = Array(opts.stay.split(",", false)).map(Cards.at)
			p.title = "%s, %d people, %s line, %s%s%s%s" % [m, p.people, opts.line, "+".join(p.plan), "+host" if p.host_crash else "", ", %d cards each" % p.extra if p.extra else "", ", rematch" if p.rematch else ""]
			p.home = folder.path_join("%s%d" % [m, p.people])
			todo.append(p)
			i += 1


func _process(_dt: float) -> bool:
	while todo and parties.filter(func(p): return not p.done).size() < int(opts.at_once):
		var p: Party = todo.pop_front()
		parties.append(p)
		p.play()
	for p in parties:
		if not p.done:
			p.work()
		elif p.home:
			_report(p)
	OS.delay_usec(500)
	if todo or parties.any(func(p): return not p.done):
		return false
	var bad := parties.filter(func(p): return p.wrong).size()
	print("\n%d of %d matches went well" % [parties.size() - bad, parties.size()])
	quit(1 if bad else 0)
	return true


func _report(p: Party) -> void:
	print("\n%s  %s" % ["WRONG " if p.wrong else "passed", p.title])
	for f in p.facts:
		print("        ", f)
	for w in p.wrong:
		print("  WRONG %s%s" % [w.left(700), " (%d times)" % p.wrong[w] if p.wrong[w] > 1 else ""])
	if opts.keep:
		for c in [p.host] + p.guests:
			var f := FileAccess.open(c.home.path_join("output.txt"), FileAccess.WRITE)
			if f:
				f.store_string(c.said)
	else:
		_clear(p.home)
	p.home = ""


func _clear(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_clear(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
