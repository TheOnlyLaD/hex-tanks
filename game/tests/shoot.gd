extends Node
## Plays a scripted solo match and saves screenshots.
## godot --path . res://tests/shoot.tscn -- <folder> [scene...]    scenes: menu lobby parts fight new loud party cauldron newer late reworked grave replay draft win

var game: Node
var folder := "user://"
var wanted: Array = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args:
		folder = args[0]
		wanted = args.slice(1)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	if not ResourceLoader.exists("res://arenas/arena_view.gd"):
		_plain_light()
	await _wait(0.5)
	if _want("menu"):
		await _wait(2.5)
		await _shot("menu")
	if _want("lobby"):  # trying a starter out before the match
		game._alone("Tester")
		game._add_bot()
		game.set_process_unhandled_input(false)
		for id in Cards.STARTERS:
			game.ui.starter = Cards.STARTERS.find(id)
			await _wait(1.0)
			for i in 3:
				game._press("_wards" if id == "hug" else "_hops" if id == "popper" else "_shots")
				await _wait(0.35 if id != "mines" else 2.5)
			await _shot("lobby_" + id)
		game._to_menu("")
	game._practice("Tester")
	game.set_process_unhandled_input(false)
	var sim: Sim = game.sim
	for p in sim.tanks:
		p.bot = true
	sim.add("bot9", "Morticia", true)
	if _want("parts"):  # a parade of every part
		sim.start_round()
		_cards(sim, [["wheels", "ram", "hat", "hat", "split"], ["plate", "side", "rear", "shrub"], ["rocket", "mines", "quill", "spare"], ["tiny"]])
		for i in 4:
			sim.tanks[i].pos = Vector2(400 + i * 160, 300 + (i % 2) * 120)
			sim.tanks[i].aim = 0.9
			sim.tanks[i].h = 0.5
		sim.map = 0
		sim.broken = 255
		sim.tm = 99.0
		game.camera.look_near(Vector3(0, 0, 0), 0.62)
		await _wait(1.2)
		await _shot("parts")
	sim.start_round()
	await _until(func(): return sim.ph == Sim.Ph.FIGHT)
	if _want("aim"):  # the pointer itself is never in a picture, so it is drawn in where it would be
		var me: Sim.Tank = sim.find("me")
		me.bot = false
		me.cards = []
		var cross := TextureRect.new()
		cross.z_index = 100
		game.ui.add_child(cross)
		for i in 5:
			sim.map = [0, 0, 2, 1, 4][i]
			sim.broken = Maps.doors_down(sim.map)
			for p in sim.tanks:
				p.hp = p.s.hp
			var at: Vector2 = [Vector2(820, 200), Vector2(640, 420), Vector2(330, 420), Vector2(900, 360), Vector2(700, 300)][i]
			for f in 25:
				var spot: Vector2 = game.camera.unproject_position(Shapes.at(at.x, at.y, Crosshair.HIGH))
				get_viewport().warp_mouse(spot)
				var img := Crosshair.picture(46, Style.team(me.c))
				cross.texture = ImageTexture.create_from_image(img)
				cross.position = spot - Vector2.ONE * 23.0
				await _wait(0.05)
			await _shot("aim_%d" % i)
		cross.queue_free()
	if _want("fight"):
		_tough(sim)
		await _wait(2.0)
		await _shot("fight")
	if _want("new"):
		var looks := [["snack", "potato"], ["wind", "moon"], ["blood", "bumper"]]
		var hands := [[["glue", "wheels", "owl"], ["decoy", "itch", "charge"], ["magnet", "mirror", "sticky"], ["cannon", "popper", "echo"]],
			[["owl", "rapid"], ["sticky", "boom"], ["wiggle", "homing"], ["glue", "decoy", "mines"]],
			[["charge", "grow"], ["panic", "plate"], ["hungry", "vamp"], ["steer", "ghost", "twin"]]]
		for i in 3:
			sim.rules = looks[i].map(func(r): return Cards.at(r))
			sim.map_bag = [[10, 15, 16][i]]
			sim.start_round()
			await _until(func(): return sim.ph == Sim.Ph.FIGHT)
			_cards(sim, hands[i])
			_tough(sim)
			await _wait(4.5)
			await _shot("new-%d" % i)
		sim.rules = []
	if _want("loud"):  # cards with an effect you should notice: doors, hats, sugar, springs, a shark, a sign
		sim.rules = []
		sim.map_bag = [0]
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		_cards(sim, [["hat", "hat", "sugar"], ["plate", "plate"], ["plate", "rocket", "jumpy"], ["shark", "wiggle", "kick"]])
		sim.broken = 0xffff
		for i in 4:
			var p := sim.tanks[i]
			p.bot = false
			p.pos = Vector2([430, 700, 860, 560][i], [250, 230, 480, 500][i])
			p.h = [0.4, -1.2, 0.9, -0.5][i]
			p.want_aim = 0.6 + i
			p.hats = p.s.hats
		sim.tanks[0].move = Vector2(0.3, 0.1)
		sim.tanks[0].zoom = 9.0
		sim.tanks[1].owe = 9.0
		sim.tanks[1].owe_to = sim.tanks[3]
		sim.tanks[3].shots += 1
		await _wait(0.35)
		sim.tanks[0].ward_cd = 1.0
		sim._tip_hat(sim.tanks[0])
		sim._hurt(sim.tanks[2], 10.0, sim.tanks[3])
		await _wait(0.2)
		await _shot("loud-0")
		sim.tanks[1].owe = 0.01
		await _wait(0.15)
		await _shot("loud-1")
	if _want("party"):  # what sim_party.gd does, tank 0 is the one at the keyboard
		sim.rules = ["rope", "picnic"].map(func(r): return Cards.at(r))
		sim.map_bag = [0]
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		_cards(sim, [["fingers", "shark"], ["hug", "wheels"], ["misery", "plate"], ["fame", "deal"]])
		sim.broken = 0xffff
		sim.picnic_t = 0.0
		for i in 4:
			sim.tanks[i].bot = false
			sim.tanks[i].hp = 60.0
			sim.tanks[i].pos = Vector2([420, 700, 860, 540][i], [250, 230, 480, 500][i])
			sim.tanks[i].want_aim = 0.6 + i
		await _wait(0.4)
		sim.picnic = Vector2(700, 300)
		sim.tanks[2].fame = 9.0
		sim.tanks[1].fame = 9.0
		sim.tanks[1].owe = 9.0
		sim.tanks[1].owe_to = sim.tanks[0]
		sim.tanks[0].pos = Vector2(620, 330)
		await _wait(1.0)
		await _shot("party")
		sim._steal(sim.tanks[0], sim.tanks[1])
		sim.tanks[3].hp = 20.0
		sim._swap_health(sim.tanks[3], sim.tanks[2])
		sim.tanks[1].wards += 1
		await _wait(0.25)
		await _shot("party-mischief")
		for p in sim.tanks:
			p.bot = true
		sim.rules = []
	if wanted.has("goals"):  # maps with a goal of their own: before the round, and in the middle of it
		sim.rules = []
		for m in Maps.LIST.size():
			if not Maps.LIST[m].has("win") or Maps.LIST[m].has("solo"):
				continue
			var kind: String = Maps.LIST[m].win.kind
			for p in sim.tanks:
				p.bot = false
			sim.map_bag = [m]
			sim.start_round()
			await _wait(0.9)
			await _shot("goal-%s-0" % kind)
			await _until(func(): return sim.ph == Sim.Ph.FIGHT)
			_tough(sim)
			await _wait(1.2)
			for i in 4:
				sim.tanks[i].got = [2.0, 1.0, 0.0, 3.0][i] if kind in ["bells", "ring"] else [2.0, 1.0, 0.0, 1.0][i] if kind == "gems" else 0.0
			if kind == "paint":
				for i in 6:
					sim.goal_rang.append([sim.goal.bumpers[i], sim.tanks[[0, 0, 1, 3, 0, 2][i]], 10.0])
			elif kind in ["tour", "race"]:
				for i in [0, 3]:
					sim.tanks[i].pos = sim.goal_spot(sim.tanks[i].seen if kind == "race" else i)
			elif kind == "pinata":
				for i in 4:
					sim.goal_rang.append([sim.goal.piece, sim.tanks[i], [40.0, 20.0, 0.0, 30.0][i]])
			if kind in ["trophy", "ring"]:
				sim.tanks[0].pos = sim.goal_at
				await _wait(0.2)
				sim.tanks[0].pos = Vector2(620, 262) if kind == "trophy" else Vector2(640, 250)
				sim.tanks[2].pos = Vector2(900, 270)
			await _wait(0.9)
			await _shot("goal-%s-1" % kind)
		for p in sim.tanks:
			p.bot = true
	if wanted.has("tide"):  # High Tide coming in and rolling back, bolts that crawl near Wrong Magnet, and bowls of soup
		sim.rules = [Cards.at("lava")]
		sim.map_bag = [0]
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		_cards(sim, [["magnet"], ["split", "rapid"], ["mend"], ["rapid", "magnet", "magnet"]])
		_tough(sim)
		for shot in [["in", 4.3], ["out", 6.7]]:
			await _until(func(): return sim.clock >= shot[1])
			for i in 3:
				sim.bowls.append({"pos": Vector2(500 + i * 130, 330), "o": sim.tanks[i + 1], "t": 6.0, "heal": 1.0})
			await _wait(0.4)
			await _shot("tide-" + shot[0])
		sim.rules = []
	if wanted.has("cauldron"):  # Cauldron Ball, with one pot fresh, one spilling, one nearly out and one shut
		sim.mode = Modes.LIST.find_custom(func(m): return m.id == "ball")
		sim.map_bag = [0]
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		await _wait(0.8)
		await _shot("cauldron")
		for i in 3:
			sim.tanks[i + 1].spills = i + 1
		await _wait(0.2)
		await _shot("cauldron-splash")
		await _wait(1.0)
		await _shot("cauldron-late")
	if _want("newer"):
		var looks := [["spin", "star"], ["quake", "glass"], ["hide", "grab"]]
		var hands := [[["pan", "jumpy", "second"], ["gnome", "shrub"], ["bubble", "puff"], ["chair", "rocks"]],
			[["pan", "plate", "kick"], ["lap", "muddle"], ["gnome", "bubble"], ["jumpy", "shotgun"]],
			[["vanish", "stutter"], ["vanish", "decoy"], ["pan"], ["dice", "twin"]]]
		for i in 3:
			sim.rules = looks[i].map(func(r): return Cards.at(r))
			sim.start_round()
			await _until(func(): return sim.ph == Sim.Ph.FIGHT)
			_cards(sim, hands[i])
			_tough(sim)
			await _wait(4.5)
			if i == 1:
				await _until(func(): return sim.quake_t < 0.8 and sim.quake_t > 0.55)
			await _shot("newer-%d" % i)
		sim.rules = []
	if wanted.has("classes"):  # a bulldozer and its wrecking ball against a magic show
		sim.rules = []
		for i in 4:
			sim.map_bag = [0]
			var hands: Array = [[["dozer"], ["show"], [], []], [["show", "house"], ["dozer", "bump", "rouser"], [], []], [["dozer", "wrecking"], ["show", "rabbit", "misdirect", "house"], [], []], [["dozer"], ["castle", "table", "edges"], [], []]][i]
			for k in 4:
				sim.tanks[k].cards = hands[k].map(func(id): return Cards.at(id))
			sim.start_round()
			await _until(func(): return sim.ph == Sim.Ph.FIGHT)
			_tough(sim)
			if i == 2:
				sim.tanks[0].bot = false
				sim._throw(sim.tanks[0])
			for k in 40:
				sim.tanks[0].hold = i == 2
				await _wait(0.08)
			if i == 3:  # one shield in the air and one held up
				var castle: Sim.Tank = sim.tanks[1]
				castle.bot = false
				castle.want_aim = castle.pos.angle_to_point(sim.tanks[2].pos)
				castle.hold = true
				await _wait(0.4)
				castle.shots += 1
				await _wait(0.35)
			await _shot("classes-%d" % i)
	if wanted.has("gallery"):  # out of an online match, throwing things at the rest
		sim.rules = []
		sim.map_bag = [0]
		sim.gallery = true
		game.mode = "host"
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		_tough(sim)
		sim.tanks[0].bot = false
		sim._fizzle(sim.tanks[0], null)
		await _wait(1.6)
		for i in 9:
			for p in sim.tanks.slice(1):
				p.bot = false  # they stand still, or most would miss
				p.move = Vector2.ZERO
			game.gallery.spot = sim.tanks[1 + i % 3].pos
			game._throw()
			await _wait([0.45, 0.8, 0.95][i % 3])
			if i > 2 and i < 7:
				await _shot("gallery-%d" % i)
			await _wait(0.5)
		sim._fizzle(sim.tanks[1], null)
		await _wait(1.8)
		game.mouse.body.pos = Vector2(560, 400)
		sim.tanks[2].pos = Vector2(640, 330)
		sim.tanks[3].pos = Vector2(820, 420)
		sim.mice[sim.tanks[1].c] = {"at": Vector2(700, 420), "from": Vector2(700, 420), "air": false, "squashed": 0, "flat": -9.0}
		await _wait(0.6)
		await _shot("gallery-mice-0")
		sim.mice[sim.tanks[1].c].flat = sim.t + 1.0
		game.gallery.spot = sim.tanks[3].pos
		game._throw()
		await _wait(0.25)
		await _shot("gallery-mice-1")
		for i in 2:
			sim.bites[sim.tanks[i].c] = 4 - i * 2
		sim.mice[sim.tanks[1].c].flat = -9.0
		game.mouse._flat = 0.0
		game.mouse.body.pos = Vector2(560, 400)
		await _wait(0.4)
		await _shot("gallery-cheese-0")
		sim.cheeses.assign([game.mouse.body.pos])
		await _wait(0.35)
		await _shot("gallery-cheese-1")
		game.mode = "solo"
	if wanted.has("partners"):  # a hearse with passengers, which then go after someone, and bolts on a Fridge Magnet
		sim.rules = []
		sim.map_bag = [0]
		var hands := [["puff", "jumpy"], ["hearse"], ["magnet", "pan"], []]
		for k in 4:
			sim.tanks[k].cards = hands[k].map(func(id): return Cards.at(id))
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		_tough(sim)
		sim.tanks[1].bot = false
		sim.tanks[1].souls = 3
		sim.tanks[2].stuck_on = [20.0, 20.0, 20.0, 20.0]
		sim.tanks[3].puff = 2
		await _wait(0.5)
		await _shot("partners-0")
		sim.tanks[1].wards += 1
		await _wait(0.45)
		await _shot("partners-1")
	if wanted.has("masters"):  # a full garden, a floor frozen by a ward, two shields at once, and the bass
		sim.rules = []
		sim.map_bag = [0]
		var best := [["truck", "scoops", "hard"], ["shed", "overgrown"], ["castle", "table", "umbrella"], ["van", "bass"]]
		for k in 4:
			sim.tanks[k].cards = best[k].map(func(id): return Cards.at(id))
		sim.custom.twists = 0
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		_tough(sim)
		for k in [1, 2]:
			sim.tanks[k].bot = false
		await _wait(0.2)
		await _shot("masters-0")
		sim._ward_extras(sim.tanks[0])
		sim.tanks[2].want_aim = sim.tanks[2].pos.angle_to_point(sim.tanks[1].pos)
		sim.tanks[2].hold = true
		await _wait(0.4)
		sim.tanks[2].shots += 1
		await _wait(0.3)
		await _shot("masters-1")
	if wanted.has("trains"):  # each kind of wagon, on a map with walls to drive around
		sim.rules = []
		sim.map_bag = [10]
		var lines := [["train", "grand"], ["train", "dining", "runaway"], ["train", "powder"], ["wheels"]]
		for k in 4:
			sim.tanks[k].cards = lines[k].map(func(id): return Cards.at(id))
		sim.custom.twists = 0
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		_tough(sim)
		await _wait(3.0)
		await _shot("trains-0")
		sim._let_roll(sim.tanks[1])
		await _wait(0.35)
		await _shot("trains-1")
	if wanted.has("depths"):  # a submarine below and coming up, a clock going back
		sim.rules = []
		sim.map_bag = [0]
		var kit := [["clock", "cuckoo"], ["clock", "twice", "bomb"], ["sub", "tube"], ["sub", "kraken", "splash"]]
		for k in 4:
			sim.tanks[k].cards = kit[k].map(func(id): return Cards.at(id))
		sim.custom.twists = 0
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		_tough(sim)
		await _wait(3.2)
		await _shot("depths-0")
		for k in 4:
			sim.tanks[k].bot = false
		sim.tanks[3].pos = Vector2(560, 380)
		sim.tanks[1].pos = Vector2(690, 330)
		sim.tanks[2].pos = Vector2(760, 480)
		sim.tanks[3].ward_cd = 0.0; sim.tanks[2].ward_cd = 0.0
		for k in [3, 2]:
			sim.tanks[k].hold = true
			sim.tanks[k].wards += 1
		await _wait(0.6)
		await _shot("depths-1")
		sim.tanks[3].hold = false
		await _wait(0.22)
		await _shot("depths-2")
		sim.tanks[1].ward_cd = 0.0
		sim.tanks[1].wards += 1
		await _wait(0.3)
		await _shot("depths-3")
	if wanted.has("grave"):  # a ghost on its way back, flowers that cast, and a tank caught by one
		sim.rules = []
		sim.map_bag = [0]
		var hands := [["hearse", "haunting", "bearers", "rites"], ["shed", "trap", "compost", "overgrown"], [], []]
		for k in 4:
			sim.tanks[k].cards = hands[k].map(func(id): return Cards.at(id))
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		_tough(sim)
		await _wait(6.0)
		await _shot("grave-flowers")
		for t in sim.tanks:  # or somebody pops the ghost before its picture is taken
			t.bot = false
		sim.bolts.clear()
		sim.tanks[0].pos = Vector2(560, 380)
		sim.tanks[1].pos = Vector2(700, 380)
		sim._hurt(sim.tanks[0], 9999.0, sim.tanks[1])
		await _wait(0.25)
		await _shot("grave-ghost")
		await _wait(1.0)
		await _shot("grave-haunting")
		sim._rise(sim.tanks[0], sim.tanks[2])
		await _wait(0.2)
		await _shot("grave-rise")
		sim.tanks[2].held = 1.2
		await _wait(0.4)
		await _shot("grave-held")
	if wanted.has("rink"):  # an ice cream truck that has been busy, against a tour van, in every theme
		sim.rules = []
		for i in Style.OFFERED.size():
			game.ui.options.set_theme(Style.OFFERED[i])
			sim.map_bag = [[0, 10, 16, 15, 5][i % 5]]
			var hands := [["truck", "scoops", "axel", "hard"], ["van", "chord", "bass"], ["wheels"], []]
			for k in 4:
				sim.tanks[k ^ (i & 1) if k < 2 else k].cards = hands[k].map(func(id): return Cards.at(id))
			sim.start_round()
			await _until(func(): return sim.ph == Sim.Ph.FIGHT)
			_tough(sim)
			await _wait(7.0)
			_tough(sim)
			await _shot("rink-%s" % Style.OFFERED[i])
	if wanted.has("paces"):  # fast, slow, huge and tiny bolts in a real fight
		sim.rules = []
		for i in 2:
			sim.map_bag = [0]
			sim.start_round()
			await _until(func(): return sim.ph == Sim.Ph.FIGHT)
			_cards(sim, [[["express"], ["snail"], ["huge"], ["speck"]], [["late"], ["huge", "huge"], ["speck", "speck"], []]][i])
			_tough(sim)
			for k in 2:
				await _wait(2.5)
				await _shot("paces-%d-%d" % [i, k])
	if wanted.has("bosses"):  # each boss halfway through its warning, and in the middle of its attack
		sim.mode = Modes.LIST.find_custom(func(m): return m.id == "boss")
		sim.rules = []
		for kind in Bosses.LIST.size():
			while true:  # they are drawn at random
				sim.map_bag = [0]
				sim.start_round()
				if sim.boss_kind == kind:
					break
			await _until(func(): return sim.ph == Sim.Ph.FIGHT)
			_tough(sim)
			await _until(func(): return sim.boss_winding() > 0.5)
			await _shot("boss-%d-wind" % kind)
			await _until(func(): return sim.boss_winding() >= 1.0 or sim.boss_winding() <= 0.0)
			await _wait(0.5)
			await _shot("boss-%d" % kind)
		sim.mode = 0
	if _want("late"):
		for look in [["meteor", "ice", "hole"], ["wrap", "rubber", "burst"], ["fog"], ["lava", "big"]]:
			sim.rules = look.map(func(r): return Cards.at(r))
			sim.start_round()
			await _until(func(): return sim.ph == Sim.Ph.FIGHT)
			_cards(sim, [["boomer", "boom", "twin"], ["split", "homing", "rapid", "wheels"], ["ghost", "grow", "side", "rear"], ["frost", "boom", "mines", "rocket"]])
			_tough(sim)
			if look.has("lava"):
				sim.clock = 14.0
			await _wait(3.0)
			await _shot("late-" + look[0])
		sim.rules = []
	if _want("reworked"):  # soup, side wands, the magnet, pans and doors, then each of the three house rules
		for i in 4:
			sim.rules = [[], [Cards.at("lava")], [Cards.at("wind")], [Cards.at("big")]][i]
			sim.map_bag = [0]
			sim.start_round()
			await _until(func(): return sim.ph == Sim.Ph.FIGHT)
			_cards(sim, [["mend", "mend"], ["side", "side"], ["magnet", "plate"], ["pan", "plate"]] if i == 0 else [["rapid"], ["split"], ["twin"], ["homing"]])
			_tough(sim)
			for k in 3:
				await _wait(1.6)
				if i == 0:
					sim.tanks[0].pos = Vector2(330, 480)
					sim.tanks[0].aim = 0.0
					sim.tanks[0].ward_cd = 0.0
					sim.tanks[0].wards += 1
					await _wait(0.4)
				await _shot("reworked-%d-%d" % [i, k])
		sim.rules = []
	if _want("replay"):
		sim.start_round()
		await _until(func(): return sim.ph == Sim.Ph.FIGHT)
		await _wait(1.6)
		for i in [1, 2]:
			sim._hurt(sim.tanks[i], 9999, sim.tanks[0])
		sim._hurt(sim.tanks[3], 9999, sim.tanks[0])
		await _wait(0.45)
		await _shot("slowmo")
		await _wait(1.9)
		await _shot("replay")
	if _want("draft"):
		if sim.ph != Sim.Ph.OVER:
			for i in [1, 2, 3]:
				sim._hurt(sim.tanks[i], 9999, sim.tanks[0])
		for p in sim.tanks:
			p.bot = false
		sim.winner = 1
		sim.tanks[0].cards = [Cards.at("boomer"), Cards.at("hat")]
		await _until(func(): return sim.ph == Sim.Ph.DRAFT)
		sim.tanks[0].offer = [Cards.at("boom"), Cards.at("spare"), Cards.at("grow")]
		await _wait(1.2)
		await _shot("draft")
		sim.choose(sim.tanks[0], 0)
		await _wait(0.9)
		await _shot("fusion")
	if _want("win"):
		sim.tanks[0].wins = 5
		sim.winner = 0
		for p in sim.tanks:
			for key in p.tally:
				p.tally[key] = randi() % 40
		sim.ph = Sim.Ph.OVER
		sim.tm = 0.0
		await _wait(1.5)
		await _shot("win")
	get_tree().quit()


func _want(what: String) -> bool:
	return wanted.is_empty() or wanted.has(what)


func _cards(sim: Sim, hands: Array) -> void:
	for i in hands.size():
		sim.tanks[i].cards = hands[i].map(func(c): return Cards.at(c))
		sim.tanks[i].s = Cards.stats(sim.tanks[i].cards, sim.rules)


func _tough(sim: Sim) -> void:
	for p in sim.tanks:
		p.s.hp = 2000.0
		p.hp = 1500.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(done: Callable) -> void:
	while not done.call():
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(shot_name + ".png"))
	print("saved ", shot_name)


func _plain_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("14404a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9cc4d0")
	env.ambient_light_energy = 0.6
	env.glow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = load("res://arenas/floor.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(64, 36)
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = floor_mat
	add_child(ground)
