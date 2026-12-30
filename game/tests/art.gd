extends SceneTree
## Pictures of tanks, bolts, mines and effects, without playing a match.
##   godot --path . -s tests/art.gd -- <folder> [scene...]    scenes: bolts mixes paces parts states gear tricks teams mines events hats paint faces stacks crowd rivals

var arena: ArenaView
var spells: SpellsView
var cam := Camera3D.new()
var tanks: Array[TankView] = []
var show: FloorShow
var samples := BoltLooks.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	arena = ArenaView.new()
	root.add_child(arena)
	spells = SpellsView.new()
	root.add_child(spells)
	root.add_child(cam)
	root.add_child(samples)
	cam.far = 400.0
	cam.fov = 35.0
	var all := {
		"parts": [["magnet"], ["owl"], ["glue"], ["cannon"], ["mirror"], ["panic"], ["popper"], ["decoy"], ["charge"], ["owl", "rapid", "magnet", "mirror", "popper", "cannon", "glue", "panic", "plate"]],
		"states": [[], [], [], ["charge"], ["panic"], []],
		"rush": [["owl", "glue", "mirror"], ["magnet", "panic", "cannon"], ["popper", "decoy", "charge"], ["owl", "rapid"], ["wheels", "side", "plate"]],
		"boss": [[], ["wheels", "hat", "ram"], [], ["owl", "mirror", "plate"], []],
		"bosses": BossLooks.KINDS.map(func(_k): return []),
		"bosses-wind": BossLooks.KINDS.map(func(_k): return []),
		"hats": Looks.HATS.map(func(_h): return []),
		"paint": Looks.PAINTS.map(func(_h): return []),
		"faces": Looks.FACES.map(func(_h): return []),
		"rivals": Rivals.LIST.map(func(r): return r.cards.slice(0, 2)),
		"stacks": Looks.HATS.map(func(_h): return ["hat", "hat"]),
		"crowd": [["wheels", "owl"], ["ram", "side"], ["magnet", "plate"], ["mirror", "hat"]],
		"teams": [[], ["wheels"], ["ram"], []],
		"gear": [["jumpy"], ["gnome"], ["bubble"], ["lap"], ["chair"], ["vanish"], ["pan"], ["chair"], ["jumpy", "gnome", "bubble", "lap", "chair", "vanish", "pan"], ["lap", "wheels"]],
		"party": [["shark"], ["hug"], ["misery"], ["shark", "hug", "misery"], ["hug", "ram"], ["shark", "blink", "rocket"], ["hug"], ["misery", "mend", "snap"], ["hug", "space", "payback"], ["shark", "hug", "misery", "wheels"]],
		"wards": [["mend"], ["space"], ["payback"], ["snap"], ["blink"], ["payback"], ["mend", "space", "payback", "snap", "blink"], ["space", "ram"], ["mend", "space", "payback", "snap", "blink", "wheels"], ["blink", "snap", "hat"]],
		"classes": [["dozer"], ["dozer", "bump", "rouser", "wrecking"], ["show"], ["show", "misdirect", "rabbit", "house"], ["dozer", "ram", "wheels"], ["dozer", "plate", "rocket", "hook", "cannon"], ["show", "wheels", "decoy"], ["show", "vanish", "blink", "trade", "misdirect"]],
		"castle": [["castle"], ["castle", "edges", "dog"], ["castle", "umbrella", "change"], ["castle", "table", "mirror", "space"], ["castle", "wheels"], ["castle"], ["castle", "edges", "dog"], ["castle", "umbrella", "change"], ["castle", "table", "payback"], ["castle", "plate", "rocket"]],
		"hearse": [["hearse"], ["hearse", "haunting", "bearers", "rites"], ["hearse"], ["hearse", "hat", "haunting"], ["hearse", "bless", "spare", "magnet"], ["hearse", "wheels", "rites"], ["hearse", "bearers", "ram", "rocket"], ["hearse"], [], ["wheels"]],
		"shed": [["shed"], ["shed", "compost", "trap", "overgrown"], ["shed", "trap"], ["shed", "compost"], ["shed", "shrub", "quill", "gnome", "owl"], ["shed", "wheels", "overgrown"], ["shed", "plate", "mirror", "side"], ["shed", "hat"], [], ["wheels"]],
		"truck": [["truck"], ["truck", "scoops"], ["truck", "scoops", "axel", "hard"], ["truck", "wheels", "rapid"], ["truck", "plate", "owl", "hat"]],
		"van": [["van"], ["van", "feedback"], ["van", "feedback", "chord", "bass"], ["van", "wheels", "rapid"], ["van", "plate", "owl", "hat"]],
		"sub": [["sub"], ["sub", "splash", "tube"], ["sub", "whirl"], ["sub", "kraken"], ["sub"]],
		"clock": [["clock"], ["clock", "wind2"], ["clock", "cuckoo"], ["clock", "bomb"], ["clock", "twice"]],
		"train": [["train"], ["train", "dining", "runaway"], ["train", "powder"], ["train", "grand"], ["train", "wheels", "hat"]],
		"tricks": [["bubble"], [], [], [], [], ["lap"], ["vanish"], ["vanish", "hat"], ["pan", "plate"], []],
	}
	for scene in (a.slice(1) if a.size() > 1 else ["parts", "states", "gear", "tricks", "teams", "mines", "events", "tricks-events", "spin", "quake", "wind", "blood", "moon", "rush"]):
		for t in tanks:
			t.queue_free()
		tanks.clear()
		spells.clear()
		var rules := [Cards.at(scene)] if Cards.at(scene) >= 0 and scene in ["wind", "blood", "moon"] else []
		arena.setup(0 if rules.is_empty() else 3, rules, 255 if rules.is_empty() else 0)
		if show:
			show.free()
		show = FloorShow.new()  # on its own, so it can be seen before the rules exist
		root.add_child(show)
		show.build(arena.style.danger, scene == "spin", scene == "quake")
		var held: Array = all.get(scene, [])
		var near: bool = (all.has(scene) and scene != "rush") or scene in ["bolts", "mixes", "paces"]
		samples.begin()
		samples.finish()
		for i in held.size():
			var t := TankView.new([0, 1, 2, 3][i % 4], held[i].map(func(c): return Cards.at(c)), _look(scene, i))
			root.add_child(t)
			tanks.append(t)
			if scene == "boss":  # the fourth is dressed before it is built, the last is dressed and undressed
				t.set_boss(true)
				t.set_mine(i == 2)
				t.set_boss(i != 4)
			if scene in ["bosses", "bosses-wind"]:
				t.set_boss(true, i)
			if scene == "teams":
				t.set_team([0, 1, 1, 0][i])
				t.set_mine(i == 0)
		if scene == "states" :
			tanks[5].set_rules([Cards.at("bumper")])
		var back := Vector3(0, sin(deg_to_rad(56.0)), cos(deg_to_rad(56.0)))
		cam.position = back * (32.0 if near else 60.0)
		cam.look_at(Vector3.ZERO)
		var close: bool = scene in ["hats", "paint", "faces", "rivals"]
		if close:
			cam.position = back * 21.0 + Vector3(0, 0, 1.6)
		if scene == "boss":  # marks are rebuilt without losing the boss's own
			tanks[3].set_mine(true)
			tanks[3].set_mine(false)
		if scene in ["bosses", "bosses-wind"]:
			_line_up(scene == "bosses-wind")
		for f in (0 if scene in ["bosses", "bosses-wind"] else 14):
			var time := 2.0 + f * 0.07
			for i in tanks.size():
				var col := i % 5
				tanks[i].pose({"x": 640 + (col - 2) * (85 if close else 110) if held.size() > 5 else (360 if scene == "boss" else 400 if scene in ["truck", "van", "train", "sub", "clock"] else 560) + i * (140 if scene == "boss" else 120), "y": 300 + (i / 5) * (90 if close else 120), "h": 0.5 + (i * 1.7 if scene == "boss" else 0.0), "q": (1.35 if close else 0.9) + (i * 1.7 if scene == "boss" else 0.0), "air": 0.0,
					"ward": scene == "castle" and i > 4 or scene == "party" and i == 6, "ice": scene == "states" and i == 0, "slow": false, "potato": scene == "states" and i == 1, "fuse": 3.0,
					"itch": scene == "states" and i == 2, "charged": scene == "states" and i == 3 or scene == "wards" and i in [5, 6], "hp": 20.0, "max": 120.0,
					"seated": scene == "gear" and i > 6, "bubble": scene == "tricks" and i == 0, "muddle": scene == "tricks" and i == 1, "sign": scene == "tricks" and i in [2, 9], "puff": 3 if scene == "tricks" and i == 3 else 1 if scene == "tricks" and i == 4 else 0,
					"zoom": scene == "tricks" and i == 5, "ghost": scene == "hearse" and i in [2, 3, 7], "rubble": 3 if scene != "hearse" else mini(i, 3), "held": scene == "shed" and i in [8, 9]}.merged({"beat": [0.05, 0.4, 0.7, 0.9, 0.2][i], "streak": i * 2} if scene == "van" else {"streak": 8} if scene == "sub" and i == 4 else {}), 36.0 if scene == "boss" and i < 4 else 20.0, 0.07, time)
			var mines := PackedInt32Array()
			var bolts := []
			if scene == "shed":
				for k in 8:
					mines.append_array([400 + k * 70, 540, k % 4 + (Sim.Thing.FLOWER if k < 6 else Sim.Thing.ROOT) * 8])
			if scene == "mines":
				for k in 7:
					for c in 4:
						mines.append_array([340 + k * 100, 220 + c * 90, c + k * 8])
				for k in 6:
					bolts.append([k, 420 + k * 90 + f * 4, 590, k % 5, [6.5, 10.0, 14.0, 24.0, 40.0, 6.5][k]])
			if scene == "castle":
				spells.flying = [[0, "", Shapes.at(560, 470, 1.0)], [1, "spikes", Shapes.at(720, 470, 1.0)]]
			if scene == "hearse":
				spells.flying = [[0, "soul", Shapes.at(560, 470, 1.0)], [1, "soul", Shapes.at(640, 470, 1.0)], [3, "stuck", Shapes.at(720, 470, 1.0)]]
			if scene == "sub":
				spells.flying = [[1, "torpedo", Shapes.at(500, 470, 1.0), 0.4], [1, "torpedo", Shapes.at(560, 450, 1.0), 0.4]]
				mines = [700, 470, 2 + 8 * Sim.Thing.WHIRL]
			if scene == "clock":
				spells.flying = [[0, "past", Shapes.at(400, 480, 1.0), 0.0], [2, "cuckoo", Shapes.at(520, 460, 1.0), 0.3], [2, "cuckoo", Shapes.at(580, 500, 1.0), -0.5], [0, "shade", Shapes.at(680, 470, 1.0), 0.0]]
				mines = [800, 470, 3 + 8 * Sim.Thing.BOMB]
			if scene == "train":
				spells.flying = []
				for i in tanks.size():
					for k in 3:
						spells.flying.append([i % 4, "wagon " + [["coal", "coal", "coal"], ["dining", "coal", "rocket"], ["powder", "powder", "powder"], ["grand", "grand", "grand"], ["coal", "coal", "coal"]][i][k], Shapes.at(400 + i * 120 - cos(0.5) * (45 + k * 38), 300 - sin(0.5) * (45 + k * 38)), 0.5])
			if scene == "classes":
				bolts = [[1, 520 + f * 6, 450, 4 + Sim.Kind.BOULDER, 14.0], [2, 640 + f * 5, 450, 4 + Sim.Kind.RABBIT, 11.0], [3, 800, 450 + f * 3, 4 + Sim.Kind.BALL, 14.0]]
				spells.anchor = Shapes.at(740, 460)
			if scene == "van":
				spells.wear(1, [Cards.at("chord")])
				spells.wear(2, [Cards.at("scoops")])
				bolts = [[1, 420 + f * 9, 470, 1, 32.0], [2, 700 + f * 8, 470, 2, 6.5], [3, 760 + f * 8, 520, 2, 14.0], [4, 860 + f * 8, 470, 1, 6.5]]
			if scene == "paces":
				bolts = _show_paces(f)
			elif scene in ["bolts", "mixes"]:
				_show_bolts(MIXES if scene == "mixes" else SINGLES, f)
			if scene in ["gear", "tricks"]:
				for i in tanks.size():
					tanks[i].set_hidden([0.5, 0.8][i - 6] if scene == "tricks" and i in [6, 7] else 0.0)
			if scene in ["events", "tricks-events", "grave-events"] and f == 10:
				var n := 0
				spells.wear(2, PackedInt32Array([Cards.at("snap")]))  # the last SHOCK is a cold one
				for e in ["GHOST", "RISE", "FADE", "HAUNT", "PLANT", "WILT", "CHOMP"] if scene == "grave-events" else ["MUDDLE", "FUMBLE", "PUFF", "SIGN", "KICK", "CLANG", "GNOME", "BUBBLE", "VANISH", "LAP", "STAR", "LOAN"] if scene == "tricks-events" else ["BOOM", "STICK", "LEAP", "EAT", "OWL", "SNACK", "POTATO", "POP", "SHOCK", "DIE", "SHOCK"]:
					_play(e, Shapes.at(360 + (n % 5) * 140, 180 + n / 5 * 190, 1.35), n % 4, 2 if e == "GNOME" else 70 if e == "BOOM" else 130 if e == "SHOCK" else 1 if scene == "grave-events" else 0)
					n += 1
			arena.pose({"broken": 255 if rules.is_empty() else 0, "lava": 0.0, "swap": 0.0, "ph": Sim.Ph.FIGHT, "meteors": PackedInt32Array(), "t": 2000}, 0.07, time)
			spells.pose(bolts, mines, 0.05, time)
			show.pose(0.65 - f * 0.02, 0.02, time)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/art-%s.jpg" % [a[0], scene], 0.9)
	quit()


## The eight bosses in two rows, from the front, or from behind while winding up, from the game's own angle.
func _line_up(winding: bool) -> void:
	cam.position = Vector3(0, sin(deg_to_rad(56.0)), cos(deg_to_rad(56.0))) * 34.0 + Vector3(0, 0, 0.6)
	for f in 14:
		for i in tanks.size():
			tanks[i].pose({"x": 640 + (i % 4 - 1.5) * 165, "y": 355 + (i / 4 - 0.5) * 185, "h": 0.7 + (i % 4) * 0.35 + (3.4 if winding else 0.0), "q": 0.7 + (i % 4) * 0.35 + (3.4 if winding else 0.0), "air": 0.0,
				"ward": false, "ice": false, "slow": false, "wind": 0.9 if winding else 0.0}, 37.0, 0.07, 2.0 + f * 0.07)


func _look(scene: String, i: int) -> Array:
	match scene:
		"hats", "stacks": return [i, 0, 0, i]
		"rivals": return Rivals.look(i)
		"paint": return [0, i, 0, i]
		"faces": return [4, 0, i, i]
		"crowd": return [[9, 4, 3, 3], [11, 3, 1, 1], [6, 9, 2, 4], [10, 7, 5, 5]][i]
		"boss": return [[0, 0, 0, 0], [7, 5, 1, 1], [9, 0, 3, 0], [6, 0, 0, 0], [1, 1, 1, 1]][i]
	return []


## Every spell alone, then what happens when they mix. "mixes" shows each at three sizes.
const SINGLES := [[], ["split"], ["bouncy"], ["twin"], ["homing"], ["boom"], ["grow"], ["vamp"], ["rapid"], ["frost"], ["boomer"], ["bless"], ["ghost"], ["shove"], ["hook"], ["echo"], ["sticky"], ["itch"], ["charge"],
	["trade"], ["wiggle"], ["hungry"], ["steer"], ["stutter"], ["second"], ["muddle"], ["fumble"], ["puff"], ["kick"], ["dice"], ["shotgun"], ["rocks"], ["express"], ["snail"], ["huge"], ["speck"], ["late"], ["sugar"], ["volley"], ["stream"], ["fame"], ["fingers"], ["deal"]]
const MIXES := [["ghost", "grow"], ["split", "homing"], ["rapid", "twin"], ["dice", "twin"], ["wiggle", "homing"], ["boom", "homing", "rapid"], ["frost", "hungry", "bless"], ["vamp", "hungry", "wiggle"], ["puff", "second", "shove"], ["rocks", "bless", "echo"],
	["ghost", "steer", "charge"], ["dice", "fumble", "stutter"], ["boomer", "muddle", "hook"], ["sticky", "itch", "grow"], ["bouncy", "kick", "shove"], ["boom", "charge", "homing", "twin"]]


## Every size and speed from the cards, next to the plain bolt of the theme (first in each row), drawn the way the game does it.
const PACES := [[[], 6.5, 1.0], [["speck"], 3.6, 1.0], [["speck", "speck"], 2.9, 1.0], [["huge"], 13.0, 0.94], [["huge", "huge"], 18.2, 0.91], [["huge", "huge", "grow"], 26.0, 0.9],
	[[], 6.5, 1.0], [["express"], 6.5, 1.5], [["express", "express"], 6.5, 1.9], [["snail"], 9.75, 0.65], [["late"], 6.5, 0.55], [["late"], 6.5, 1.3], [["late"], 6.5, 2.3],
	[["speck", "express"], 3.6, 1.5], [["huge", "snail"], 19.5, 0.6], [["huge", "homing"], 13.0, 0.9], [["speck", "homing"], 3.6, 0.9]]


func _show_paces(f: int) -> Array:
	var plain := []
	samples.begin()
	for i in PACES.size():
		var row := 0 if i < 6 else 1 if i < 13 else 2
		var k: int = i - [0, 6, 13][row]
		var x: float = 460 + k * [80, 75, 120][row]
		var y := 240.0 + row * 110
		if PACES[i][0].is_empty():
			plain.append([i, x + (f - 13) * 0.07 * Cards.BASE.bs, y, i % 4, PACES[i][1]])
		else:
			samples.add(BoltLooks.of(PACES[i][0].map(func(id): return Cards.at(id))), i, i % 4, Shapes.at(x, y, SpellsView.BOLT_HEIGHT), PACES[i][1] * Shapes.U, Vector3.RIGHT, 2.0 + f * 0.07, PACES[i][2])
	samples.finish()
	return plain


func _show_bolts(rows: Array, f: int) -> void:
	samples.begin()
	for i in rows.size():
		var look := BoltLooks.of(rows[i].map(func(id): return Cards.at(id)))
		for size in ([1] if rows == SINGLES else [0, 1, 2]):
			var y: int = 200 + i / 8 * 70 if rows == SINGLES else 210 + (i / 8) * 160 + size * 50
			samples.add(look, i, i % 4, Shapes.at(370 + (i % 8) * 80 + f, y, SpellsView.BOLT_HEIGHT), [5.0, 7.0, 16.0][size] * Shapes.U, Vector3.RIGHT, 2.0 + f * 0.07)
	samples.finish()


func _play(kind: String, at: Vector3, slot: int, r: int) -> void:
	if not spells.play(kind, at, slot, r):
		spells.event([0, Sim.Ev[kind], int(at.x / Shapes.U + 640), int(at.z / Shapes.U + 360), r if kind == "BOOM" else slot, 0, 0])
