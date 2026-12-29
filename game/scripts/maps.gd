class_name Maps
## Every map, and how its pieces behave. Distances are in arena units, like sim.gd: 1280 x 720, a normal tank has radius 20.
##
## Nothing here is remembered between frames. Moving pieces are worked out from the game clock (Sim.t, in seconds), so every
## computer agrees about them without sending anything. Online play sends a position in LIST: add new maps at the end.
##
## A map is a Dictionary. Only "name" is required.
##   solids   what tanks and bolts hit, at most 16 ("broken" online is 16 bits). One of:
##              {box}                       a wall. A plain Rect2 means the same.
##              {box, soft}                 breaks after that many hits, in any round
##              {box, "pinata": true}       a wall that looks like one, see "win"
##              {box, slide, every, phase}  slides `slide` to either side of its place and back, once in `every` seconds
##              {box, tunnel}               the solid part of a tunnel mouth or a fan, which draw themselves. Never breaks.
##              {box, ride, every, phase}   a train: once in `every` seconds it goes from its place to `ride` further on, at an even
##                                          speed. Give it a place and a ride that begin and end outside the arena. Hurts. Never breaks.
##              {box, gate, open, phase}    a door: gone for the first `open` part of every `gate` seconds, there for the rest
##              {box, "door": true, down}   a door that a bell moves. With `down` it begins in the floor. At most four with the sliding ones.
##              {box, door, goes}           a door that sinks once, `goes` seconds into the round. With `down` and `comes` it rises then instead.
##              {box, "sheet": true, goes}  a piece of floor that drops out `goes` seconds into the round, for good. At most 8 with the trapdoors.
##              {at, bell, doors}           a bell of that radius, first in the list. A bolt rings it, and the doors with those numbers change: up ones go
##                                          down, the others come up. Their bits in "broken" say which are down.
##                                          With `guns` it also fires those, or only those.
##              {box, gun}                  a cannon that a bell fires: one heavy ball toward `gun`, a direction. Its line is marked on the floor.
##              {at, keg}                   a keg of that radius. Any bolt sets it off: it hurts, throws tanks and lights other kegs. Back after Sim.KEG_BACK.
##              {at, planet, reach, pull}   a round rock that bends bolts toward it, from `reach` away. With {orbit, every} it circles `at`.
##              {at, bumper}                a round bumper of that radius: throws tanks and speeds bolts up
##              {at, arm, thick, spin}      a bar turning around its middle, `arm` long each way, `spin` radians a second
##   gaps     holes in the floor. Hop over them. Tanks fall in, bolts fly across.
##   traps    trapdoors: {box, every, open, phase}. A gap for the first `open` part of every `every` seconds, floor for the rest.
##   floor    patches: {box, kind, push}. "belt" carries tanks along at `push`, "glue" slows them, "slick" makes them slide,
##            "fan" blows tanks a little and bolts a lot, "spring" throws tanks through the air at `push`, for HOP_TIME.
##            {box, "turn", spin} is a round floor filling a square box, turning `spin` radians a second.
##   goal     where something everyone wants can lie, if the middle won't do. Use goals(), which adds the spot opposite.
##   place    which look it gets: "craft" if left out, "rail", "space", "haunt" or "fair".
##   scene    looks only: "garden", "kitchen", "school" or "workshop" instead of the craft table. Use scene(), which knows both.
##   tubes    pairs of tunnel mouths: {at, out}, ... Whatever goes into one comes out of its partner, heading `out`.
##   corner   where the first of four starting spots is. The others mirror it. Default (130, 130).
##   starts   four starting spots of its own instead of the corners. The first two are for two players. Teammates get two on one side.
##   apart    with `starts` in 2v2: list order instead, 1 and 4 are a team. For maps in two halves, so each half gets one of either team.
##   solo     "fight" or "boss": only for one player against bots, never in a normal match. `seats` are its starting spots: the
##            player, then up to three foes. The first foe is the boss, so leave it room. These maps needn't be fair or symmetric.
##   In `solids`, "tall": true on a box: too high to hop over. It has spikes on top.
##   finale   true: only for a round that decides the match, see stakes.gd. For testing, put it in map_bag.
##   lopsided true: everyone starts on one side, so only top and bottom mirror each other, and there is one goal.
##   islands  true: some of the floor can only be reached by hopping. Not for Boss Fight and Golden Hat.
##   win      a second way to win a round here, see sim_goal.gd. `need` points do. One of:
##              {kind = "trophy", at, need = 1}   carry it back to where you started
##              {kind = "ring", at, r, need}      seconds that circle has to be yours
##              {kind = "gems", spots, need}      pick up that many, one at a time
##              {kind = "bells", bells, need}     ring the one that glows. The numbers are those in `solids`.
##              {kind = "paint", bumpers, need}   that many bumpers in your colour at the same time, at most 8
##              {kind = "tour", spots, need}      drive over all of them, at most 8
##              {kind = "race", spots, need}      pass that many of them in turn. They go clockwise.
##              {kind = "pinata", piece, need}    that much harm to the piece with this number
##            `team` is what it takes in 2v2, if that is different, and `two` whatever is different for two tanks alone.
##            `"trio": false` leaves the goal out with three, where nobody found three starts that are fair with it.
##   crowded  true: too narrow for Cauldron Ball, though nothing else is in its way.
##   retired  true: never comes up any more. It keeps its position, because online play sends that.
##   spare    true: not in turn unless the host switches it on in Match rules, or for Cauldron Ball. A map in turn needs one strong idea.
##   lesson   true: only for the practice round, never in a match.
##   crowd    true: made for three or four. One comes up early in a match with that many. With `teams` too, only early in a team match.
##   ball     true: made for Cauldron Ball: the corners and the middle are clear, and a ball fits through everywhere. Other maps
##            with room for it are used there too, see has_room().
##   trio     three spots for a three-player game, [] if the map doesn't suit three. Turned upside down half the time.
## Maps must look the same after half a turn, and be fair when mirrored, because starting spots are. tests/maps_test.gd checks.

const TRIO := [Vector2(640, 60), Vector2(290, 650), Vector2(990, 650)]
const MAX_SOLIDS := 16
const SIDE_SLACK := 40.0   ## How much further out of a box than the nearest side a tank may leave by the side it chose.
const TUBE := 26.0         ## Reach of a tunnel mouth.
const BUMP := 620.0        ## Speed a bumper gives a tank.
const TRAIN_HURT := 30.0
const GUN_BALL := 22.0     ## Radius of a cannon's ball.
const KEG_REACH := 125.0   ## Of the splash when a keg bursts.
const FAN_BOLT := 7.0      ## How much harder a fan pushes bolts than tanks.

const LIST: Array[Dictionary] = [
	{"name": "The Cutting Mat", "solids": [Rect2(590, 120, 100, 140), Rect2(590, 460, 100, 140), Rect2(300, 310, 150, 100), Rect2(830, 310, 150, 100)], "trio": [Vector2(640, 60), Vector2(250, 650), Vector2(1030, 650)]},
	{"name": "Conveyor Lanes", "win": {"kind": "trophy", "at": Vector2(1050, 360), "need": 1, "two": {"at": Vector2(905, 360)}}, "scene": "workshop", "crowded": true, "lopsided": true, "goal": Vector2(1050, 360), "starts": [Vector2(70, 262), Vector2(70, 458), Vector2(290, 67), Vector2(290, 653)],
		"solids": [{"box": Rect2(0, 134, 300, 62), "tall": true}, {"box": Rect2(300, 134, 300, 62), "tall": true}, {"box": Rect2(0, 329, 300, 62), "tall": true}, {"box": Rect2(300, 329, 300, 62), "tall": true}, {"box": Rect2(0, 524, 300, 62), "tall": true}, {"box": Rect2(300, 524, 300, 62), "tall": true}, {"box": Rect2(600, 329, 260, 62), "tall": true},
			Rect2(740, 122, 60, 85), Rect2(740, 513, 60, 85), Rect2(1020, 120, 60, 100), Rect2(1020, 500, 60, 100), {"at": Vector2(823, 164), "keg": 21.0}, {"at": Vector2(823, 556), "keg": 21.0}],
		"floor": [{"box": Rect2(320, 22, 280, 90), "kind": "belt", "push": Vector2(110, 0)}, {"box": Rect2(130, 217, 470, 90), "kind": "belt", "push": Vector2(110, 0)},
			{"box": Rect2(130, 413, 470, 90), "kind": "belt", "push": Vector2(110, 0)}, {"box": Rect2(320, 608, 280, 90), "kind": "belt", "push": Vector2(110, 0)}],
		"trio": []},
	{"name": "Crossroads", "scene": "garden", "crowded": true, "goal": Vector2(640, 108),
		"solids": [{"at": Vector2(640, 360), "bell": 26.0, "doors": [1, 2, 3, 4]}, {"box": Rect2(440, 264, 36, 192), "door": true, "down": true}, {"box": Rect2(804, 264, 36, 192), "door": true, "down": true},
			{"box": Rect2(544, 160, 192, 36), "door": true}, {"box": Rect2(544, 524, 192, 36), "door": true},
			Rect2(420, 170, 120, 90), Rect2(740, 170, 120, 90), Rect2(420, 460, 120, 90), Rect2(740, 460, 120, 90),
			Rect2(210, 325, 80, 70), Rect2(990, 325, 80, 70), Rect2(610, 0, 60, 50), Rect2(610, 670, 60, 50)],
		"trio": [Vector2(640, 110), Vector2(212, 622), Vector2(1068, 622)]},
	{"name": "Bounce House", "spare": true, "goal": Vector2(525, 360),
		"solids": [Rect2(330, 190, 110, 110), Rect2(840, 190, 110, 110), Rect2(330, 420, 110, 110), Rect2(840, 420, 110, 110),
			{"at": Vector2(640, 360), "bumper": 46.0}, {"at": Vector2(640, 185), "bumper": 28.0}, {"at": Vector2(640, 535), "bumper": 28.0}, {"at": Vector2(305, 245), "keg": 21.0}, {"at": Vector2(385, 552), "keg": 21.0}, {"at": Vector2(975, 475), "keg": 21.0}, {"at": Vector2(895, 168), "keg": 21.0}]},
	{"name": "Paper Pinwheel", "win": {"kind": "pinata", "need": 160, "team": 220, "piece": 0}, "scene": "school", "goal": Vector2(480, 230), "starts": [Vector2(560, 280), Vector2(720, 440), Vector2(720, 280), Vector2(560, 440)],
		"solids": [{"box": Rect2(605, 325, 70, 70), "pinata": true}, {"box": Rect2(405, 342, 100, 36), "soft": 3}, {"box": Rect2(505, 342, 100, 36), "soft": 3}, {"box": Rect2(675, 342, 100, 36), "soft": 3}, {"box": Rect2(775, 342, 100, 36), "soft": 3},
			{"box": Rect2(622, 125, 36, 100), "soft": 3}, {"box": Rect2(622, 225, 36, 100), "soft": 3}, {"box": Rect2(622, 395, 36, 100), "soft": 3}, {"box": Rect2(622, 495, 36, 100), "soft": 3},
			Rect2(310, 170, 90, 60), Rect2(880, 170, 90, 60), Rect2(310, 490, 90, 60), Rect2(880, 490, 90, 60)],
		"trio": [Vector2(640, 50), Vector2(230, 600), Vector2(1050, 600)]},
	{"name": "Storage Room", "scene": "school", "crowded": true, "goal": Vector2(640, 240), "starts": [Vector2(90, 90), Vector2(1190, 630), Vector2(1190, 90), Vector2(90, 630)],
		"solids": [Rect2(0, 225, 230, 50), Rect2(230, 225, 230, 50), Rect2(820, 445, 230, 50), Rect2(1050, 445, 230, 50), Rect2(840, 0, 50, 150), Rect2(840, 150, 50, 150), Rect2(390, 420, 50, 150), Rect2(390, 570, 50, 150),
			Rect2(600, 320, 80, 80), Rect2(300, 70, 60, 70), Rect2(920, 580, 60, 70), Rect2(1040, 230, 70, 60), Rect2(170, 430, 70, 60)],
		"trio": [Vector2(300, 350), Vector2(1190, 630), Vector2(1190, 90)]},
	{"name": "The Drawer", "spare": true, "scene": "kitchen", "goal": Vector2(640, 245),
		"solids": [{"box": Rect2(275, 210, 210, 50), "slide": Vector2(100, 0), "every": 7.0}, {"box": Rect2(795, 210, 210, 50), "slide": Vector2(-100, 0), "every": 7.0},
			{"box": Rect2(275, 460, 210, 50), "slide": Vector2(100, 0), "every": 7.0}, {"box": Rect2(795, 460, 210, 50), "slide": Vector2(-100, 0), "every": 7.0},
			Rect2(590, 315, 100, 90), Rect2(180, 335, 100, 50), Rect2(1000, 335, 100, 50), Rect2(605, 100, 70, 60), Rect2(605, 560, 70, 60)],
		"trio": [Vector2(640, 245), Vector2(310, 612), Vector2(970, 612)]},
	{"name": "Propeller", "retired": true, "scene": "workshop", "goal": Vector2(322, 360),
		"solids": [Rect2(520, 130, 240, 44), Rect2(520, 546, 240, 44), Rect2(380, 210, 44, 110), Rect2(380, 400, 44, 110), Rect2(856, 210, 44, 110), Rect2(856, 400, 44, 110), Rect2(180, 338, 90, 44), Rect2(1010, 338, 90, 44),
			{"at": Vector2(640, 360), "arm": 105.0, "thick": 13.0, "spin": 1.3}], "trio": [Vector2(640, 60), Vector2(240, 650), Vector2(1040, 650)]},
	{"name": "Mail Tubes", "spare": true,
		"solids": [Rect2(300, 180, 90, 90), Rect2(440, 310, 90, 90), Rect2(890, 450, 90, 90), Rect2(750, 320, 90, 90), Rect2(600, 90, 50, 170), Rect2(630, 460, 50, 170),
			{"at": Vector2(345, 295), "keg": 21.0}, {"at": Vector2(555, 355), "keg": 21.0}, {"at": Vector2(935, 425), "keg": 21.0}, {"at": Vector2(725, 365), "keg": 21.0}, {"box": Rect2(0, 330, 42, 60), "tunnel": true}, {"box": Rect2(1238, 330, 42, 60), "tunnel": true}],
		"tubes": [{"at": Vector2(62, 360), "out": Vector2.RIGHT}, {"at": Vector2(1218, 360), "out": Vector2.LEFT}],
		"trio": [Vector2(540, 60), Vector2(230, 650), Vector2(900, 650)]},
	{"name": "Two Bridges", "spare": true, "scene": "garden", "goal": Vector2(640, 175),
		"solids": [Rect2(425, 230, 55, 90), Rect2(800, 230, 55, 90), Rect2(425, 400, 55, 90), Rect2(800, 400, 55, 90), Rect2(400, 60, 60, 50), Rect2(400, 610, 60, 50), Rect2(820, 60, 60, 50), Rect2(820, 610, 60, 50),
			Rect2(240, 320, 70, 80), Rect2(970, 320, 70, 80), {"at": Vector2(528, 278), "keg": 21.0}, {"at": Vector2(752, 442), "keg": 21.0}, {"at": Vector2(752, 278), "keg": 21.0}, {"at": Vector2(528, 442), "keg": 21.0}],
		"gaps": [Rect2(575, 0, 130, 120), Rect2(575, 230, 130, 260), Rect2(575, 600, 130, 120)], "trio": []},
	{"name": "The Record", "goal": Vector2(530, 360),
		"solids": [{"at": Vector2(640, 360), "bumper": 44.0}, Rect2(560, 175, 160, 40), Rect2(560, 505, 160, 40), {"at": Vector2(535, 195), "keg": 21.0}, {"at": Vector2(745, 195), "keg": 21.0}, {"at": Vector2(535, 525), "keg": 21.0}, {"at": Vector2(745, 525), "keg": 21.0}],
		"gaps": [Rect2(0, 0, 1280, 60), Rect2(0, 660, 1280, 60), Rect2(0, 60, 110, 600), Rect2(1170, 60, 110, 600),
			Rect2(110, 60, 160, 60), Rect2(110, 120, 70, 90), Rect2(1010, 60, 160, 60), Rect2(1100, 120, 70, 90),
			Rect2(110, 600, 160, 60), Rect2(110, 510, 70, 90), Rect2(1010, 600, 160, 60), Rect2(1100, 510, 70, 90)],
		"floor": [{"box": Rect2(345, 65, 590, 590), "kind": "turn", "spin": 0.6}],
		"corner": Vector2(280, 200), "trio": [Vector2(640, 118), Vector2(330, 560), Vector2(950, 560)]},
	{"name": "The Factory", "spare": true, "scene": "workshop", "goal": Vector2(640, 110),
		"solids": [{"at": Vector2(640, 360), "bell": 26.0, "guns": [1, 2]}, {"box": Rect2(315, 0, 60, 70), "gun": Vector2.DOWN}, {"box": Rect2(905, 650, 60, 70), "gun": Vector2.UP}, Rect2(470, 180, 340, 40), Rect2(470, 500, 340, 40), {"box": Rect2(480, 320, 80, 80), "soft": 4}, {"box": Rect2(720, 320, 80, 80), "soft": 4}, Rect2(200, 335, 50, 50), Rect2(1030, 335, 50, 50)],
		"floor": [{"box": Rect2(290, 0, 110, 720), "kind": "belt", "push": Vector2(0, -150)}, {"box": Rect2(880, 0, 110, 720), "kind": "belt", "push": Vector2(0, 150)}, {"box": Rect2(400, 235, 480, 60), "kind": "belt", "push": Vector2(110, 0)}, {"box": Rect2(400, 425, 480, 60), "kind": "belt", "push": Vector2(-110, 0)}],
		"trio": [Vector2(640, 60), Vector2(225, 650), Vector2(1030, 650)]},
	{"name": "Clockwork", "scene": "workshop", "crowded": true, "goal": Vector2(200, 220),
		"solids": [{"at": Vector2(640, 360), "arm": 320.0, "thick": 18.0, "spin": 0.6}, Rect2(240, 60, 110, 60), Rect2(930, 60, 110, 60), Rect2(240, 600, 110, 60), Rect2(930, 600, 110, 60), Rect2(120, 310, 50, 100), Rect2(1110, 310, 50, 100)],
		"trio": [Vector2(1020, 360), Vector2(435, 45), Vector2(435, 675)]},
	{"name": "Sliding Doors", "apart": true, "scene": "kitchen", "goal": Vector2(440, 360), "starts": [Vector2(140, 120), Vector2(140, 600), Vector2(1140, 120), Vector2(1140, 600)],
		"solids": [{"box": Rect2(617, 60, 46, 170), "door": true, "tall": true, "goes": 7.0}, {"box": Rect2(617, 490, 46, 170), "door": true, "tall": true, "goes": 7.0},
			{"box": Rect2(615, 0, 50, 60), "tall": true}, {"box": Rect2(615, 230, 50, 260), "tall": true}, {"box": Rect2(615, 660, 50, 60), "tall": true},
			{"box": Rect2(290, 270, 50, 180), "slide": Vector2(0, 150), "every": 8.0}, {"box": Rect2(940, 270, 50, 180), "slide": Vector2(0, -150), "every": 8.0},
			Rect2(420, 130, 90, 60), Rect2(770, 130, 90, 60), Rect2(420, 530, 90, 60), Rect2(770, 530, 90, 60), Rect2(110, 330, 70, 60), Rect2(1100, 330, 70, 60)],
		"trio": []},
	{"name": "Four Classrooms", "win": {"kind": "tour", "need": 4, "trio": false, "spots": [Vector2(250, 270), Vector2(1030, 270), Vector2(1030, 450), Vector2(250, 450)]}, "scene": "school",
		"solids": [{"box": Rect2(615, 0, 50, 240), "tall": true}, {"box": Rect2(615, 480, 50, 240), "tall": true}, {"box": Rect2(0, 335, 400, 50), "tall": true}, {"box": Rect2(880, 335, 400, 50), "tall": true}, Rect2(330, 170, 70, 70), Rect2(880, 170, 70, 70), Rect2(330, 480, 70, 70), Rect2(880, 480, 70, 70),
			{"box": Rect2(576, 30, 39, 60), "tunnel": true}, {"box": Rect2(665, 630, 39, 60), "tunnel": true}, {"box": Rect2(665, 30, 39, 60), "tunnel": true}, {"box": Rect2(576, 630, 39, 60), "tunnel": true}, Rect2(576, 0, 39, 30), Rect2(665, 690, 39, 30), Rect2(665, 0, 39, 30), Rect2(576, 690, 39, 30)],
		"tubes": [{"at": Vector2(556, 60), "out": Vector2.LEFT}, {"at": Vector2(724, 660), "out": Vector2.RIGHT}, {"at": Vector2(724, 60), "out": Vector2.RIGHT}, {"at": Vector2(556, 660), "out": Vector2.LEFT}], "trio": [Vector2(360, 290), Vector2(1150, 590), Vector2(1150, 130)]},
	{"name": "Pinball", "win": {"kind": "paint", "need": 6, "team": 8, "two": {"need": 7}, "bumpers": [0, 1, 2, 3, 4, 5, 6, 7]},
		"solids": [{"at": Vector2(640, 190), "bumper": 36.0}, {"at": Vector2(640, 530), "bumper": 36.0}, {"at": Vector2(450, 360), "bumper": 36.0}, {"at": Vector2(830, 360), "bumper": 36.0},
			{"at": Vector2(290, 230), "bumper": 24.0}, {"at": Vector2(990, 230), "bumper": 24.0}, {"at": Vector2(290, 490), "bumper": 24.0}, {"at": Vector2(990, 490), "bumper": 24.0}],
		"floor": [{"box": Rect2(530, 270, 220, 180), "kind": "slick"}]},
	{"name": "Paper Town", "spare": true, "scene": "garden", "goal": Vector2(640, 280),
		"solids": [{"box": Rect2(270, 160, 110, 80), "soft": 2}, {"box": Rect2(480, 160, 110, 80), "soft": 2}, {"box": Rect2(690, 160, 110, 80), "soft": 2}, {"box": Rect2(900, 160, 110, 80), "soft": 2},
			{"box": Rect2(270, 320, 110, 80), "soft": 2}, {"box": Rect2(480, 320, 110, 80), "soft": 2}, {"box": Rect2(690, 320, 110, 80), "soft": 2}, {"box": Rect2(900, 320, 110, 80), "soft": 2},
			{"box": Rect2(270, 480, 110, 80), "soft": 2}, {"box": Rect2(480, 480, 110, 80), "soft": 2}, {"box": Rect2(690, 480, 110, 80), "soft": 2}, {"box": Rect2(900, 480, 110, 80), "soft": 2}]},
	{"name": "Twin Ponds", "scene": "garden", "starts": [Vector2(110, 270), Vector2(1170, 450), Vector2(1170, 270), Vector2(110, 450)],
		"solids": [Rect2(255, 245, 60, 60), Rect2(965, 245, 60, 60), Rect2(255, 415, 60, 60), Rect2(965, 415, 60, 60), Rect2(610, 180, 60, 70), Rect2(610, 470, 60, 70),
			{"at": Vector2(465, 215), "keg": 21.0}, {"at": Vector2(815, 505), "keg": 21.0}, {"at": Vector2(815, 215), "keg": 21.0}, {"at": Vector2(465, 505), "keg": 21.0}],
		"gaps": [Rect2(180, 0, 920, 170), Rect2(180, 550, 920, 170), Rect2(0, 0, 180, 110), Rect2(1100, 610, 180, 110), Rect2(1100, 0, 180, 110), Rect2(0, 610, 180, 110)],
		"floor": [{"box": Rect2(400, 280, 130, 160), "kind": "glue"}, {"box": Rect2(750, 280, 130, 160), "kind": "glue"}],
		"trio": []},
	{"name": "Practice Room", "lesson": true, "solids": [Rect2(260, 220, 60, 280), Rect2(960, 220, 60, 280), Rect2(480, 140, 320, 50), Rect2(480, 530, 320, 50)]},
	# --- toy railway
	{"name": "Level Crossing", "spare": true, "place": "rail", "goal": Vector2(500, 360),
		"solids": [{"box": Rect2(605, -300, 70, 300), "ride": Vector2(0, 2600), "every": 6.5},
			Rect2(370, 170, 130, 80), Rect2(780, 170, 130, 80), Rect2(370, 470, 130, 80), Rect2(780, 470, 130, 80), Rect2(210, 320, 80, 80), Rect2(990, 320, 80, 80)],
		"trio": [Vector2(485, 60), Vector2(175, 650), Vector2(840, 650)]},
	{"name": "Double Track", "win": {"kind": "gems", "need": 3, "team": 4, "spots": [Vector2(640, 240), Vector2(640, 480), Vector2(300, 240), Vector2(980, 480), Vector2(980, 240), Vector2(300, 480)]}, "place": "rail",
		"goal": Vector2(640, 90), "solids": [{"at": Vector2(640, 360), "bell": 26.0, "guns": [1, 2]}, {"box": Rect2(420, 320, 100, 80), "gun": Vector2.LEFT}, {"box": Rect2(760, 320, 100, 80), "gun": Vector2.RIGHT},
			{"box": Rect2(-520, 205, 520, 70), "ride": Vector2(3000, 0), "every": 5.5}, {"box": Rect2(1280, 445, 520, 70), "ride": Vector2(-3000, 0), "every": 5.5, "phase": 0.5},
			Rect2(330, 90, 150, 60), Rect2(800, 90, 150, 60), Rect2(330, 570, 150, 60), Rect2(800, 570, 150, 60)],
		"trio": [Vector2(640, 60), Vector2(220, 600), Vector2(1060, 600)]},
	{"name": "Grand Junction", "place": "rail", "starts": [Vector2(520, 445), Vector2(760, 275), Vector2(520, 275), Vector2(760, 445)], "goal": Vector2(500, 260),
		"solids": [{"box": Rect2(605, -300, 70, 300), "ride": Vector2(0, 3200), "every": 8.0}, {"box": Rect2(1280, 325, 300, 70), "ride": Vector2(-3200, 0), "every": 8.0, "phase": 0.5},
			Rect2(300, 140, 120, 60), Rect2(860, 140, 120, 60), Rect2(300, 520, 120, 60), Rect2(860, 520, 120, 60),
			{"at": Vector2(390, 245), "keg": 21.0}, {"at": Vector2(890, 475), "keg": 21.0}, {"at": Vector2(890, 245), "keg": 21.0}, {"at": Vector2(390, 475), "keg": 21.0}],
		"trio": [Vector2(520, 60), Vector2(190, 650), Vector2(840, 650)]},
	# --- outer space
	{"name": "Twin Planets", "place": "space",
		"solids": [{"at": Vector2(410, 360), "planet": 100.0, "reach": 330.0, "pull": 1700.0}, {"at": Vector2(870, 360), "planet": 100.0, "reach": 330.0, "pull": 1700.0},
			Rect2(600, 110, 80, 60), Rect2(600, 550, 80, 60)],
		"trio": [Vector2(640, 60), Vector2(252, 612), Vector2(1028, 612)]},
	{"name": "Asteroid Belt", "win": {"kind": "ring", "at": Vector2(640, 360), "r": 80.0, "need": 5, "team": 6}, "place": "space", "islands": true,
		"solids": [{"box": Rect2(520, 78, 70, 70), "soft": 3}, {"box": Rect2(690, 78, 70, 70), "soft": 3}, {"box": Rect2(520, 572, 70, 70), "soft": 3}, {"box": Rect2(690, 572, 70, 70), "soft": 3},
			{"at": Vector2(505, 360), "keg": 21.0}, {"at": Vector2(775, 360), "keg": 21.0}, Rect2(200, 325, 70, 70), Rect2(1010, 325, 70, 70)],
		"gaps": [Rect2(330, 0, 110, 720), Rect2(840, 0, 110, 720)],
		"floor": [{"box": Rect2(270, 170, 56, 60), "kind": "spring", "push": Vector2(540, 0)}, {"box": Rect2(954, 490, 56, 60), "kind": "spring", "push": Vector2(-540, 0)},
			{"box": Rect2(954, 170, 56, 60), "kind": "spring", "push": Vector2(-540, 0)}, {"box": Rect2(270, 490, 56, 60), "kind": "spring", "push": Vector2(540, 0)}],
		"trio": [Vector2(640, 46), Vector2(240, 660), Vector2(1040, 660)]},
	{"name": "Moonrise", "place": "space", "goal": Vector2(570, 360),
		"solids": [{"at": Vector2(640, 360), "planet": 36.0, "reach": 230.0, "pull": 900.0, "orbit": 170.0, "every": 9.0},
			{"at": Vector2(640, 360), "planet": 36.0, "reach": 230.0, "pull": 900.0, "orbit": 170.0, "every": 9.0, "phase": 0.5},
			{"at": Vector2(640, 360), "keg": 21.0}, Rect2(290, 325, 60, 70), Rect2(930, 325, 60, 70),
			{"box": Rect2(0, 0, 200, 360), "sheet": true, "goes": 5.0}, {"box": Rect2(1080, 360, 200, 360), "sheet": true, "goes": 5.0}, {"box": Rect2(1080, 0, 200, 360), "sheet": true, "goes": 5.0}, {"box": Rect2(0, 360, 200, 360), "sheet": true, "goes": 5.0},
			{"box": Rect2(200, 0, 440, 115), "sheet": true, "goes": 10.0}, {"box": Rect2(640, 605, 440, 115), "sheet": true, "goes": 10.0}, {"box": Rect2(640, 0, 440, 115), "sheet": true, "goes": 10.0}, {"box": Rect2(200, 605, 440, 115), "sheet": true, "goes": 10.0}],
		"trio": [Vector2(640, 50), Vector2(290, 650), Vector2(990, 650)]},
	# --- haunted house
	{"name": "Trapdoor Hall", "place": "haunt",
		"solids": [Rect2(510, 335, 60, 50), Rect2(710, 335, 60, 50), Rect2(210, 325, 80, 70), Rect2(990, 325, 80, 70), Rect2(610, 0, 60, 50), Rect2(610, 670, 60, 50)],
		"traps": [{"box": Rect2(320, 60, 270, 210), "every": 7.0, "open": 0.42}, {"box": Rect2(690, 450, 270, 210), "every": 7.0, "open": 0.42},
			{"box": Rect2(690, 60, 270, 210), "every": 7.0, "open": 0.42, "phase": 0.5}, {"box": Rect2(320, 450, 270, 210), "every": 7.0, "open": 0.42, "phase": 0.5}],
		"trio": [Vector2(160, 360), Vector2(640, 90), Vector2(640, 630)]},
	{"name": "Slamming Doors", "place": "haunt",
		"solids": [{"box": Rect2(385, 0, 50, 150), "tall": true}, {"box": Rect2(385, 270, 50, 180), "tall": true}, {"box": Rect2(385, 570, 50, 150), "tall": true}, {"box": Rect2(845, 0, 50, 150), "tall": true}, {"box": Rect2(845, 270, 50, 180), "tall": true}, {"box": Rect2(845, 570, 50, 150), "tall": true},
			{"box": Rect2(395, 150, 30, 120), "tall": true, "gate": 7.0, "open": 0.6}, {"box": Rect2(395, 450, 30, 120), "tall": true, "gate": 7.0, "open": 0.6},
			{"box": Rect2(855, 450, 30, 120), "tall": true, "gate": 7.0, "open": 0.6}, {"box": Rect2(855, 150, 30, 120), "tall": true, "gate": 7.0, "open": 0.6},
			{"box": Rect2(0, 335, 385, 50), "tall": true}, {"box": Rect2(895, 335, 385, 50), "tall": true},
			Rect2(590, 180, 100, 60), Rect2(590, 480, 100, 60)],
		"trio": [Vector2(130, 130), Vector2(1150, 590), Vector2(1150, 130)]},
	{"name": "Secret Passage", "spare": true, "place": "haunt",
		"solids": [{"at": Vector2(640, 90), "bell": 26.0, "doors": [2, 3, 4, 5]}, {"at": Vector2(640, 630), "bell": 26.0, "doors": [2, 3, 4, 5]},
			{"box": Rect2(430, 265, 36, 190), "door": true}, {"box": Rect2(814, 265, 36, 190), "door": true}, {"box": Rect2(545, 160, 190, 36), "door": true, "down": true}, {"box": Rect2(545, 524, 190, 36), "door": true, "down": true},
			{"box": Rect2(0, 330, 42, 60), "tunnel": true}, {"box": Rect2(1238, 330, 42, 60), "tunnel": true},
			Rect2(320, 140, 60, 120), Rect2(900, 140, 60, 120), Rect2(320, 460, 60, 120), Rect2(900, 460, 60, 120)],
		"tubes": [{"at": Vector2(62, 360), "out": Vector2.RIGHT}, {"at": Vector2(1218, 360), "out": Vector2.LEFT}],
		"floor": [{"box": Rect2(490, 210, 300, 300), "kind": "turn", "spin": 1.1}],
		"traps": [{"box": Rect2(200, 300, 130, 120), "every": 5.0, "open": 0.35}, {"box": Rect2(950, 300, 130, 120), "every": 5.0, "open": 0.35, "phase": 0.5}], "trio": [Vector2(640, 160), Vector2(250, 650), Vector2(1030, 650)]},
	# --- fairground
	{"name": "Carousel", "spare": true, "place": "fair", "starts": [Vector2(545, 235), Vector2(735, 485), Vector2(735, 235), Vector2(545, 485)],
		"goal": Vector2(640, 215), "solids": [{"at": Vector2(640, 360), "bell": 26.0, "guns": [1, 2]}, {"box": Rect2(495, 320, 60, 80), "gun": Vector2.UP}, {"box": Rect2(725, 320, 60, 80), "gun": Vector2.DOWN}, {"at": Vector2(370, 130), "bumper": 30.0}, {"at": Vector2(910, 130), "bumper": 30.0}, {"at": Vector2(370, 590), "bumper": 30.0}, {"at": Vector2(910, 590), "bumper": 30.0},
			Rect2(240, 300, 70, 120), Rect2(970, 300, 70, 120)],
		"floor": [{"box": Rect2(380, 100, 520, 520), "kind": "turn", "spin": 0.75}],
		"trio": [Vector2(640, 60), Vector2(480, 650), Vector2(1080, 650)]},
	{"name": "Bouncy Castle", "crowded": true, "place": "fair", "starts": [Vector2(520, 290), Vector2(760, 430), Vector2(760, 290), Vector2(520, 430)],
		"solids": [Rect2(430, 200, 420, 45), Rect2(430, 475, 420, 45), Rect2(430, 245, 45, 55), Rect2(805, 245, 45, 55), Rect2(430, 420, 45, 55), Rect2(805, 420, 45, 55),
			{"at": Vector2(270, 200), "bumper": 28.0}, {"at": Vector2(1010, 200), "bumper": 28.0}, {"at": Vector2(270, 520), "bumper": 28.0}, {"at": Vector2(1010, 520), "bumper": 28.0},
			{"at": Vector2(330, 360), "keg": 21.0}, {"at": Vector2(950, 360), "keg": 21.0}],
		"floor": [{"box": Rect2(600, 125, 80, 60), "kind": "spring", "push": Vector2(0, 440)}, {"box": Rect2(600, 535, 80, 60), "kind": "spring", "push": Vector2(0, -440)}], "trio": []},
	{"name": "Wind Tunnel", "win": {"kind": "race", "need": 6, "spots": [Vector2(130, 140), Vector2(1150, 140), Vector2(1150, 580), Vector2(130, 580)]}, "place": "fair", "goal": Vector2(480, 140),
		"solids": [{"box": Rect2(260, 250, 165, 220), "tall": true}, {"box": Rect2(425, 250, 165, 220), "tall": true}, {"box": Rect2(690, 250, 165, 220), "tall": true}, {"box": Rect2(855, 250, 165, 220), "tall": true}, {"box": Rect2(590, 250, 100, 110), "soft": 3}, {"box": Rect2(590, 360, 100, 110), "soft": 3},
			{"box": Rect2(605, 105, 70, 70), "soft": 3}, {"box": Rect2(605, 545, 70, 70), "soft": 3}, {"box": Rect2(200, 92, 40, 96), "tunnel": true}, {"box": Rect2(1040, 532, 40, 96), "tunnel": true}],
		"floor": [{"box": Rect2(240, 85, 800, 110), "kind": "fan", "push": Vector2(190, 0)}, {"box": Rect2(240, 525, 800, 110), "kind": "fan", "push": Vector2(-190, 0)}],
		"trio": [Vector2(500, 60), Vector2(198, 664), Vector2(1082, 664)]},
	# --- for one player against bots: a fight and a boss in each place
	{"name": "Fort Cardboard", "solo": "fight", "seats": [Vector2(110, 360), Vector2(1160, 360), Vector2(1130, 70), Vector2(1130, 650)],
		"solids": [{"box": Rect2(240, 150, 50, 140), "soft": 5}, {"box": Rect2(240, 430, 50, 140), "soft": 5}, {"at": Vector2(640, 360), "bumper": 36.0},
			Rect2(500, 90, 50, 160), Rect2(500, 470, 50, 160), Rect2(780, 270, 50, 180), Rect2(940, 130, 130, 50), Rect2(940, 540, 130, 50)],
		"floor": [{"box": Rect2(330, 250, 110, 220), "kind": "glue"}]},
	{"name": "The Big Desk", "scene": "school", "solo": "boss", "seats": [Vector2(140, 360), Vector2(1100, 360), Vector2(1160, 100), Vector2(1160, 620)],
		"solids": [Rect2(290, 170, 90, 90), Rect2(900, 170, 90, 90), Rect2(290, 460, 90, 90), Rect2(900, 460, 90, 90), {"at": Vector2(640, 360), "bumper": 40.0},
			{"box": Rect2(560, 130, 160, 50), "slide": Vector2(110, 0), "every": 6.0}, {"box": Rect2(560, 540, 160, 50), "slide": Vector2(-110, 0), "every": 6.0}],
		"floor": [{"box": Rect2(440, 0, 400, 70), "kind": "belt", "push": Vector2(110, 0)}, {"box": Rect2(440, 650, 400, 70), "kind": "belt", "push": Vector2(-110, 0)}]},
	{"name": "Train Robbery", "place": "rail", "solo": "fight", "seats": [Vector2(130, 360), Vector2(1160, 360), Vector2(1160, 90), Vector2(1160, 630)],
		"solids": [{"box": Rect2(520, -300, 70, 300), "ride": Vector2(0, 2600), "every": 6.0}, {"box": Rect2(730, 720, 70, 300), "ride": Vector2(0, -2600), "every": 6.0, "phase": 0.5},
			Rect2(320, 180, 60, 120), Rect2(320, 420, 60, 120), Rect2(930, 130, 120, 60), Rect2(930, 530, 120, 60), Rect2(940, 310, 60, 100),
			{"box": Rect2(630, 150, 60, 60), "soft": 3}, {"box": Rect2(630, 330, 60, 60), "soft": 3}, {"box": Rect2(630, 510, 60, 60), "soft": 3}]},
	{"name": "The Roundhouse", "place": "rail", "solo": "boss", "seats": [Vector2(140, 360), Vector2(1100, 360), Vector2(1170, 210), Vector2(1170, 510)],
		"solids": [{"box": Rect2(-300, 60, 300, 70), "ride": Vector2(3400, 0), "every": 9.0}, {"box": Rect2(1280, 590, 300, 70), "ride": Vector2(-3400, 0), "every": 9.0, "phase": 0.5},
			Rect2(290, 210, 80, 80), Rect2(910, 210, 80, 80), Rect2(290, 430, 80, 80), Rect2(910, 430, 80, 80)],
		"floor": [{"box": Rect2(460, 180, 360, 360), "kind": "turn", "spin": 0.9}]},
	{"name": "Bridge of Moons", "place": "space", "solo": "fight", "seats": [Vector2(130, 360), Vector2(1150, 360), Vector2(1150, 90), Vector2(1150, 630)],
		"solids": [{"at": Vector2(640, 360), "planet": 42.0, "reach": 260.0, "pull": 1000.0}, Rect2(290, 190, 90, 70), Rect2(290, 460, 90, 70), Rect2(900, 190, 90, 70), Rect2(900, 460, 90, 70),
			{"box": Rect2(430, 325, 70, 70), "soft": 3}, {"box": Rect2(780, 325, 70, 70), "soft": 3}],
		"gaps": [Rect2(560, 0, 160, 110), Rect2(560, 270, 160, 180), Rect2(560, 610, 160, 110)]},
	{"name": "The Black Hole", "place": "space", "solo": "boss", "seats": [Vector2(140, 360), Vector2(1120, 360), Vector2(1170, 100), Vector2(1170, 620)],
		"solids": [{"at": Vector2(640, 360), "planet": 34.0, "reach": 210.0, "pull": 900.0, "orbit": 225.0, "every": 12.0},
			{"at": Vector2(640, 360), "planet": 34.0, "reach": 210.0, "pull": 900.0, "orbit": 225.0, "every": 12.0, "phase": 0.5},
			Rect2(210, 120, 90, 70), Rect2(980, 120, 90, 70), Rect2(210, 530, 90, 70), Rect2(980, 530, 90, 70)],
		"gaps": [Rect2(555, 275, 170, 170)]},
	{"name": "Haunted Library", "place": "haunt", "solo": "fight", "seats": [Vector2(130, 360), Vector2(1160, 360), Vector2(1160, 90), Vector2(1160, 630)],
		"solids": [Rect2(400, 0, 50, 190), Rect2(400, 290, 50, 140), Rect2(400, 530, 50, 190), {"box": Rect2(410, 190, 30, 100), "gate": 6.0, "open": 0.65}, {"box": Rect2(410, 430, 30, 100), "gate": 6.0, "open": 0.65, "phase": 0.5},
			Rect2(720, 130, 50, 160), Rect2(720, 430, 50, 160), Rect2(940, 270, 50, 180), Rect2(220, 180, 60, 60), Rect2(220, 480, 60, 60)],
		"traps": [{"box": Rect2(520, 290, 130, 140), "every": 6.0, "open": 0.4}, {"box": Rect2(850, 90, 120, 120), "every": 6.0, "open": 0.35, "phase": 0.5}, {"box": Rect2(850, 510, 120, 120), "every": 6.0, "open": 0.35, "phase": 0.25}]},
	{"name": "The Crypt", "place": "haunt", "solo": "boss", "seats": [Vector2(140, 360), Vector2(1100, 360), Vector2(1170, 100), Vector2(1170, 620)],
		"solids": [{"box": Rect2(610, 0, 60, 42), "tunnel": true}, {"box": Rect2(610, 678, 60, 42), "tunnel": true},
			Rect2(480, 180, 70, 90), Rect2(730, 180, 70, 90), Rect2(480, 450, 70, 90), Rect2(730, 450, 70, 90)],
		"tubes": [{"at": Vector2(640, 62), "out": Vector2.DOWN}, {"at": Vector2(640, 658), "out": Vector2.UP}],
		"traps": [{"box": Rect2(270, 110, 140, 130), "every": 8.0, "open": 0.35}, {"box": Rect2(870, 480, 140, 130), "every": 8.0, "open": 0.35, "phase": 0.25},
			{"box": Rect2(870, 110, 140, 130), "every": 8.0, "open": 0.35, "phase": 0.5}, {"box": Rect2(270, 480, 140, 130), "every": 8.0, "open": 0.35, "phase": 0.75}]},
	{"name": "Shooting Gallery", "place": "fair", "solo": "fight", "seats": [Vector2(130, 360), Vector2(1160, 360), Vector2(1160, 90), Vector2(1160, 630)],
		"solids": [Rect2(260, 290, 50, 140), {"box": Rect2(540, 310, 60, 100), "slide": Vector2(0, 200), "every": 7.0}, {"box": Rect2(740, 310, 60, 100), "slide": Vector2(0, -200), "every": 5.0},
			{"at": Vector2(400, 150), "bumper": 30.0}, {"at": Vector2(400, 570), "bumper": 30.0}, Rect2(940, 160, 60, 130), Rect2(940, 430, 60, 130)]},
	{"name": "Ringmaster's Ring", "place": "fair", "solo": "boss", "seats": [Vector2(120, 360), Vector2(1130, 360), Vector2(1170, 100), Vector2(1170, 620)],
		"solids": [{"at": Vector2(300, 160), "bumper": 32.0}, {"at": Vector2(980, 160), "bumper": 32.0}, {"at": Vector2(300, 560), "bumper": 32.0}, {"at": Vector2(980, 560), "bumper": 32.0},
			Rect2(590, 0, 100, 60), Rect2(590, 660, 100, 60)],
		"floor": [{"box": Rect2(400, 120, 480, 480), "kind": "turn", "spin": -0.7}, {"box": Rect2(240, 330, 56, 60), "kind": "spring", "push": Vector2(540, 0)}, {"box": Rect2(984, 330, 56, 60), "kind": "spring", "push": Vector2(-540, 0)}]},
	{"name": "Cardboard City", "solo": "fight", "seats": [Vector2(120, 360), Vector2(1160, 360), Vector2(1150, 80), Vector2(1150, 640)],
		"solids": [{"box": Rect2(300, 60, 80, 80), "soft": 3}, {"box": Rect2(300, 220, 80, 80), "soft": 3}, {"box": Rect2(300, 420, 80, 80), "soft": 3}, {"box": Rect2(300, 580, 80, 80), "soft": 3},
			{"box": Rect2(500, 140, 80, 80), "soft": 3}, Rect2(500, 320, 80, 80), {"box": Rect2(500, 500, 80, 80), "soft": 3},
			{"box": Rect2(710, 60, 80, 80), "soft": 3}, {"box": Rect2(710, 220, 80, 80), "soft": 3}, {"box": Rect2(710, 420, 80, 80), "soft": 3}, {"box": Rect2(710, 580, 80, 80), "soft": 3},
			{"box": Rect2(920, 140, 80, 80), "soft": 3}, Rect2(920, 320, 80, 80), {"box": Rect2(920, 500, 80, 80), "soft": 3}]},
	{"name": "Express Line", "place": "rail", "solo": "fight", "seats": [Vector2(120, 360), Vector2(1160, 360), Vector2(1160, 80), Vector2(1160, 640)],
		"solids": [{"box": Rect2(-300, 165, 300, 70), "ride": Vector2(3000, 0), "every": 5.5}, {"box": Rect2(1280, 485, 300, 70), "ride": Vector2(-3000, 0), "every": 5.5, "phase": 0.5},
			Rect2(300, 310, 60, 100), Rect2(610, 330, 60, 60), Rect2(920, 310, 60, 100), {"box": Rect2(420, 60, 70, 60), "soft": 3}, {"box": Rect2(790, 60, 70, 60), "soft": 3},
			{"box": Rect2(420, 600, 70, 60), "soft": 3}, {"box": Rect2(790, 600, 70, 60), "soft": 3}]},
	{"name": "Launch Pads", "place": "space", "solo": "fight", "seats": [Vector2(120, 360), Vector2(1160, 360), Vector2(1140, 90), Vector2(1140, 630)],
		"solids": [Rect2(230, 200, 70, 70), Rect2(230, 450, 70, 70), {"at": Vector2(760, 360), "planet": 38.0, "reach": 220.0, "pull": 900.0}, Rect2(930, 200, 80, 70), Rect2(930, 450, 80, 70)],
		"gaps": [Rect2(430, 0, 110, 290), Rect2(430, 430, 110, 290)],
		"floor": [{"box": Rect2(365, 110, 56, 60), "kind": "spring", "push": Vector2(540, 0)}, {"box": Rect2(365, 550, 56, 60), "kind": "spring", "push": Vector2(540, 0)}]},
	{"name": "Midnight Corridor", "place": "haunt", "solo": "fight", "seats": [Vector2(150, 360), Vector2(1130, 360), Vector2(1150, 90), Vector2(1090, 640)],
		"solids": [Rect2(280, 210, 230, 50), Rect2(280, 460, 230, 50), Rect2(770, 210, 230, 50), Rect2(770, 460, 230, 50), Rect2(610, 90, 60, 110), Rect2(610, 520, 60, 110),
			{"box": Rect2(0, 90, 42, 60), "tunnel": true}, {"box": Rect2(1238, 570, 42, 60), "tunnel": true}],
		"tubes": [{"at": Vector2(62, 120), "out": Vector2.RIGHT}, {"at": Vector2(1218, 600), "out": Vector2.LEFT}],
		"traps": [{"box": Rect2(570, 290, 140, 140), "every": 5.0, "open": 0.4}, {"box": Rect2(330, 50, 120, 110), "every": 6.0, "open": 0.35, "phase": 0.3}, {"box": Rect2(330, 560, 120, 110), "every": 6.0, "open": 0.35, "phase": 0.8}]},
	{"name": "Dodgem Derby", "place": "fair", "solo": "fight", "seats": [Vector2(120, 360), Vector2(1160, 360), Vector2(1160, 80), Vector2(1160, 640)],
		"solids": [{"at": Vector2(320, 230), "bumper": 28.0}, {"at": Vector2(320, 490), "bumper": 28.0}, {"at": Vector2(500, 360), "bumper": 34.0}, {"at": Vector2(640, 170), "bumper": 28.0}, {"at": Vector2(640, 550), "bumper": 28.0},
			{"at": Vector2(780, 360), "bumper": 34.0}, {"at": Vector2(960, 230), "bumper": 28.0}, {"at": Vector2(960, 490), "bumper": 28.0}, {"box": Rect2(200, 22, 40, 96), "tunnel": true}, {"box": Rect2(1040, 602, 40, 96), "tunnel": true}],
		"floor": [{"box": Rect2(240, 20, 800, 100), "kind": "fan", "push": Vector2(110, 0)}, {"box": Rect2(240, 600, 800, 100), "kind": "fan", "push": Vector2(-110, 0)}]},
	# --- for three or four players, and the last three for two against two
	{"name": "Four Roundabouts", "spare": true, "place": "fair", "crowd": true, "goal": Vector2(640, 250),
		"solids": [Rect2(375, 195, 50, 50), Rect2(855, 195, 50, 50), Rect2(375, 475, 50, 50), Rect2(855, 475, 50, 50), {"at": Vector2(640, 360), "bumper": 34.0},
			Rect2(610, 110, 60, 90), Rect2(610, 520, 60, 90), Rect2(170, 335, 100, 50), Rect2(1010, 335, 100, 50)],
		"floor": [{"box": Rect2(285, 105, 230, 230), "kind": "turn", "spin": 0.8}, {"box": Rect2(765, 385, 230, 230), "kind": "turn", "spin": 0.8},
			{"box": Rect2(765, 105, 230, 230), "kind": "turn", "spin": -0.8}, {"box": Rect2(285, 385, 230, 230), "kind": "turn", "spin": -0.8}]},
	{"name": "Sushi Belt", "spare": true, "scene": "kitchen", "crowd": true,
		"solids": [Rect2(455, 325, 110, 70), Rect2(715, 325, 110, 70), Rect2(590, 40, 100, 50), Rect2(590, 630, 100, 50), Rect2(180, 310, 60, 100), Rect2(1040, 310, 60, 100)],
		"floor": [{"box": Rect2(320, 170, 570, 70), "kind": "belt", "push": Vector2(120, 0)}, {"box": Rect2(890, 170, 70, 310), "kind": "belt", "push": Vector2(0, 120)},
			{"box": Rect2(390, 480, 570, 70), "kind": "belt", "push": Vector2(-120, 0)}, {"box": Rect2(320, 240, 70, 310), "kind": "belt", "push": Vector2(0, -120)}],
		"trio": [Vector2(640, 130), Vector2(395, 640), Vector2(960, 640)]},
	{"name": "Windmills", "scene": "garden", "crowd": true, "crowded": true, "goal": Vector2(640, 220), "starts": [Vector2(90, 90), Vector2(1190, 630), Vector2(1190, 90), Vector2(90, 630)],
		"solids": [{"at": Vector2(440, 360), "arm": 105.0, "thick": 14.0, "spin": 0.8}, {"at": Vector2(840, 360), "arm": 105.0, "thick": 14.0, "spin": 0.8}, Rect2(600, 310, 80, 100),
			{"box": Rect2(210, 0, 40, 170), "tall": true}, {"box": Rect2(0, 210, 170, 40), "tall": true}, {"box": Rect2(1030, 0, 40, 170), "tall": true}, {"box": Rect2(1110, 210, 170, 40), "tall": true}, {"box": Rect2(210, 550, 40, 170), "tall": true}, {"box": Rect2(0, 470, 170, 40), "tall": true}, {"box": Rect2(1030, 550, 40, 170), "tall": true}, {"box": Rect2(1110, 470, 170, 40), "tall": true},
			Rect2(320, 185, 80, 60), Rect2(880, 185, 80, 60), Rect2(320, 475, 80, 60), Rect2(880, 475, 80, 60)], "trio": [Vector2(640, 550), Vector2(290, 125), Vector2(990, 125)]},
	{"name": "Drawbridge", "place": "haunt", "crowd": true, "teams": true, "islands": true, "goal": Vector2(515, 360),
		"solids": [Rect2(430, 170, 50, 120), Rect2(800, 170, 50, 120), Rect2(430, 430, 50, 120), Rect2(800, 430, 50, 120), Rect2(270, 315, 60, 90), Rect2(950, 315, 60, 90)],
		"gaps": [Rect2(580, 0, 120, 70), Rect2(580, 210, 120, 300), Rect2(580, 650, 120, 70)],
		"traps": [{"box": Rect2(580, 70, 120, 140), "every": 8.0, "open": 0.45}, {"box": Rect2(580, 510, 120, 140), "every": 8.0, "open": 0.45, "phase": 0.5}], "trio": []},
	{"name": "Two Garages", "spare": true, "scene": "workshop", "crowd": true, "teams": true, "goal": Vector2(640, 160),
		"solids": [{"at": Vector2(70, 360), "bell": 26.0, "guns": [2]}, {"at": Vector2(1210, 360), "bell": 26.0, "guns": [3]}, {"box": Rect2(645, 320, 80, 80), "gun": Vector2.RIGHT}, {"box": Rect2(555, 320, 80, 80), "gun": Vector2.LEFT},
			Rect2(270, 150, 60, 130), Rect2(270, 440, 60, 130), Rect2(950, 150, 60, 130), Rect2(950, 440, 60, 130),
			{"box": Rect2(425, 310, 45, 100), "slide": Vector2(0, 130), "every": 9.0}, {"box": Rect2(810, 310, 45, 100), "slide": Vector2(0, -130), "every": 9.0},
			Rect2(600, 215, 80, 60), Rect2(600, 445, 80, 60)],
		"floor": [{"box": Rect2(380, 40, 520, 70), "kind": "belt", "push": Vector2(110, 0)}, {"box": Rect2(380, 610, 520, 70), "kind": "belt", "push": Vector2(-110, 0)}], "trio": []},
	{"name": "Island Platform", "place": "rail", "crowd": true, "teams": true, "goal": Vector2(640, 200), "starts": [Vector2(545, 235), Vector2(735, 485), Vector2(735, 235), Vector2(545, 485)],
		"solids": [{"box": Rect2(425, -300, 70, 300), "ride": Vector2(0, 2600), "every": 8.0}, {"box": Rect2(785, 720, 70, 300), "ride": Vector2(0, -2600), "every": 8.0},
			Rect2(560, 325, 160, 70), Rect2(600, 90, 80, 60), Rect2(600, 570, 80, 60), Rect2(300, 180, 60, 110), Rect2(300, 430, 60, 110), Rect2(920, 180, 60, 110), Rect2(920, 430, 60, 110)],
		"gaps": [Rect2(0, 0, 210, 720), Rect2(1070, 0, 210, 720)], "trio": [Vector2(640, 220), Vector2(320, 600), Vector2(960, 600)]},
	# --- for knocking a ball about
	{"name": "Snooker Table", "spare": true, "ball": true,
		"solids": [{"at": Vector2(640, 150), "bumper": 34.0}, {"at": Vector2(640, 570), "bumper": 34.0}, {"at": Vector2(310, 360), "bumper": 34.0}, {"at": Vector2(970, 360), "bumper": 34.0}],
		"floor": [{"box": Rect2(480, 260, 320, 200), "kind": "slick"}], "trio": [Vector2(640, 50), Vector2(290, 650), Vector2(990, 650)]},
	{"name": "Conveyor Cup", "spare": true, "scene": "workshop", "ball": true,
		"solids": [Rect2(590, 175, 100, 50), Rect2(590, 495, 100, 50), Rect2(310, 310, 60, 100), Rect2(910, 310, 60, 100)],
		"floor": [{"box": Rect2(200, 20, 880, 80), "kind": "belt", "push": Vector2(110, 0)}, {"box": Rect2(1180, 200, 80, 320), "kind": "belt", "push": Vector2(0, 110)},
			{"box": Rect2(200, 620, 880, 80), "kind": "belt", "push": Vector2(-110, 0)}, {"box": Rect2(20, 200, 80, 320), "kind": "belt", "push": Vector2(0, -110)}],
		"trio": [Vector2(640, 138), Vector2(330, 560), Vector2(950, 560)]},
	{"name": "Spinning Lawn", "spare": true, "scene": "garden", "ball": true,
		"solids": [Rect2(595, 0, 90, 60), Rect2(595, 660, 90, 60), Rect2(300, 310, 50, 100), Rect2(930, 310, 50, 100),
			{"at": Vector2(430, 140), "bumper": 26.0}, {"at": Vector2(850, 140), "bumper": 26.0}, {"at": Vector2(430, 580), "bumper": 26.0}, {"at": Vector2(850, 580), "bumper": 26.0}],
		"floor": [{"box": Rect2(500, 220, 280, 280), "kind": "turn", "spin": 0.7}], "trio": [Vector2(640, 110), Vector2(335, 650), Vector2(945, 650)]},
	# --- with bells to shoot at
	{"name": "High Striker", "win": {"kind": "bells", "need": 4, "team": 6, "two": {"need": 3}, "bells": [0, 1]}, "scene": "fair", "crowd": true, "teams": true, "goal": Vector2(640, 260),
		"solids": [{"at": Vector2(225, 360), "bell": 28.0, "doors": [2, 3]}, {"at": Vector2(1055, 360), "bell": 28.0, "doors": [4, 5]},
			{"box": Rect2(330, 95, 40, 180), "door": true}, {"box": Rect2(330, 445, 40, 180), "door": true}, {"box": Rect2(910, 95, 40, 180), "door": true}, {"box": Rect2(910, 445, 40, 180), "door": true},
			Rect2(490, 170, 90, 50), Rect2(700, 170, 90, 50), Rect2(490, 500, 90, 50), Rect2(700, 500, 90, 50), Rect2(600, 325, 80, 70),
			{"at": Vector2(640, 90), "bumper": 28.0}, {"at": Vector2(640, 630), "bumper": 28.0}], "trio": [Vector2(640, 190), Vector2(300, 680), Vector2(980, 680)]},
	# --- only for the round that decides a match, see stakes.gd
	{"name": "Centre Stage", "scene": "fair", "finale": true, "goal": Vector2(540, 260), "starts": [Vector2(340, 160), Vector2(940, 560), Vector2(940, 160), Vector2(340, 560)],
		"solids": [Rect2(600, 320, 80, 80), Rect2(605, 170, 70, 60), Rect2(605, 490, 70, 60), Rect2(380, 325, 60, 70), Rect2(840, 325, 60, 70)],
		"gaps": [Rect2(0, 0, 1280, 40), Rect2(0, 680, 1280, 40), Rect2(0, 40, 160, 640), Rect2(1120, 40, 160, 640),
			Rect2(160, 40, 110, 55), Rect2(160, 95, 55, 55), Rect2(1010, 40, 110, 55), Rect2(1065, 95, 55, 55),
			Rect2(160, 625, 110, 55), Rect2(160, 570, 55, 55), Rect2(1010, 625, 110, 55), Rect2(1065, 570, 55, 55)],
		"trio": [Vector2(640, 95), Vector2(310, 530), Vector2(970, 530)]},
	{"name": "Boxing Ring", "scene": "fair", "finale": true, "goal": Vector2(640, 250), "starts": [Vector2(290, 360), Vector2(990, 360), Vector2(640, 110), Vector2(640, 610)],
		"solids": [{"at": Vector2(640, 360), "bumper": 40.0}, Rect2(420, 200, 70, 70), Rect2(790, 450, 70, 70), Rect2(790, 200, 70, 70), Rect2(420, 450, 70, 70)],
		"gaps": [Rect2(0, 0, 1280, 40), Rect2(0, 680, 1280, 40), Rect2(0, 40, 220, 640), Rect2(1060, 40, 220, 640)],
		"trio": [Vector2(640, 95), Vector2(380, 500), Vector2(900, 500)]},
	{"name": "Throne Room", "scene": "haunt", "finale": true, "starts": [Vector2(330, 140), Vector2(950, 580), Vector2(950, 140), Vector2(330, 580)],
		"solids": [Rect2(468, 338, 44, 44), Rect2(768, 338, 44, 44), Rect2(618, 188, 44, 44), Rect2(618, 488, 44, 44), Rect2(514, 234, 44, 44), Rect2(722, 442, 44, 44), Rect2(722, 234, 44, 44), Rect2(514, 442, 44, 44)],
		"gaps": [Rect2(0, 0, 1280, 30), Rect2(0, 690, 1280, 30), Rect2(0, 30, 170, 660), Rect2(1110, 30, 170, 660), Rect2(170, 30, 70, 70), Rect2(1040, 30, 70, 70), Rect2(170, 620, 70, 70), Rect2(1040, 620, 70, 70)],
		"trio": [Vector2(640, 75), Vector2(375, 520), Vector2(905, 520)]},
	# --- only for a contest in the solo adventure, see quest.gd
	{"name": "Grave Goods", "place": "haunt", "solo": "contest", "win": {"kind": "trophy", "at": Vector2(640, 360), "need": 1},
		"seats": [Vector2(120, 360), Vector2(1160, 360), Vector2(1160, 110), Vector2(1160, 610)],
		"solids": [Rect2(560, 210, 160, 50), Rect2(560, 460, 160, 50), Rect2(320, 130, 60, 120), Rect2(320, 470, 60, 120), Rect2(900, 130, 60, 120), Rect2(900, 470, 60, 120)],
		"traps": [{"box": Rect2(410, 280, 110, 160), "every": 6.0, "open": 0.35}, {"box": Rect2(760, 280, 110, 160), "every": 6.0, "open": 0.35, "phase": 0.5}]},
]


class Solid:
	var i := 0                 # position in the map's list, and its bit in `broken`
	var rect := Rect2()        # for boxes
	var is_round := false      # a line from `a` to `b`, `r` thick, instead of a box
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var r := 0.0
	var bumper := false
	var tunnel := false
	var train := false
	var gate := false          # comes and goes: by the clock, or when a bell is rung
	var bell := false
	var timed := false
	var sheet := false         # floor, never in anyone's way
	var keg := false
	var tall := false          # nobody hops over it
	var gun := Vector2.ZERO    # which way a cannon points
	var pull := 0.0            # a planet's: how hard it bends bolts, and from how far
	var reach := 0.0
	var moves := false
	var pinata := false        # hangs there to be shot at, and nothing else breaks it
	var soft := 0
	var drift := Vector2.ZERO  # how fast a sliding box moves right now

	func middle() -> Vector2:
		return (a + b) / 2.0 if is_round else rect.get_center()

	## How far, and which way, a circle must move to stop touching this. Zero if it doesn't touch. With its middle inside a box
	## it leaves by the nearest side, or by `side` (1 left, 2 right, 3 up, 4 down) if that is hardly further.
	func push(p: Vector2, size: float, side := 0) -> Vector2:
		if is_round:
			var on := Geometry2D.get_closest_point_to_segment(p, a, b) if a != b else a
			var off := p - on
			var d := off.length()
			if d >= size + r:
				return Vector2.ZERO
			if d == 0.0:
				off = (b - a).orthogonal() if a != b else Vector2.RIGHT
			return off.normalized() * (size + r - d)
		var near := p.clamp(rect.position, rect.end)
		var gap := p - near
		var dist := gap.length()
		if dist >= size:
			return Vector2.ZERO
		if dist > 0.0:
			return gap / dist * (size - dist)
		var ways := ways_out(p, size)
		var out: Vector2 = ways[side_of(p, size) - 1]
		return ways[side - 1] if side > 0 and side <= 4 and _far(p, ways[side - 1], size) < _far(p, out, size) + SIDE_SLACK else out

	func ways_out(p: Vector2, size: float) -> Array[Vector2]:
		return [Vector2(rect.position.x - p.x - size, 0), Vector2(rect.end.x - p.x + size, 0), Vector2(0, rect.position.y - p.y - size), Vector2(0, rect.end.y - p.y + size)]

	## The way out by one side, 0 left, 1 right, 2 up, 3 down, of something round as well.
	func straight_out(p: Vector2, size: float, side: int) -> Vector2:
		if not is_round:
			return ways_out(p, size)[side]
		var way: Vector2 = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN][side]
		var off := p - (Geometry2D.get_closest_point_to_segment(p, a, b) if a != b else a)
		var along := off.dot(way)
		return way * (sqrt(maxf(0.0, along * along - off.length_squared() + (size + r) * (size + r))) - along)

	## The nearest side for a circle whose middle is inside this box: 1 left, 2 right, 3 up, 4 down. 0 if it isn't inside.
	func side_of(p: Vector2, size: float) -> int:
		if is_round or p != p.clamp(rect.position, rect.end):
			return 0
		var ways := ways_out(p, size)
		var best := 0
		for i in range(1, 4):
			if _far(p, ways[i], size) < _far(p, ways[best], size):
				best = i
		return best + 1

	## How long this way out is. One that ends past the arena's edge counts as very long, for things that stand at the edge.
	func _far(p: Vector2, way: Vector2, size: float) -> float:
		# Only along the way itself: a hop against the edge has the tank a little past it for one step, and that says nothing about this way.
		var to := p + way
		var fits := (to.x > size - 1.0 and to.x < 1281.0 - size) if way.y == 0.0 else (to.y > size - 1.0 and to.y < 721.0 - size)
		return way.length() + (0.0 if fits else 2000.0)

	func touches(p: Vector2, size: float) -> bool:
		if is_round:
			var on := Geometry2D.get_closest_point_to_segment(p, a, b) if a != b else a
			return p.distance_squared_to(on) < (size + r) * (size + r)
		return p.distance_squared_to(p.clamp(rect.position, rect.end)) < size * size


static var _plans := {}   # map -> what plan() found
static var _lines := {}   # what gun_line() has worked out
static var _kegs := {}    # map -> its kegs, as bots ask for them many times in every step
static var _gaps := {}    # and its gaps
static var _still := {}   # map -> its solids. Those that move are None here and made fresh each time.
static var _over := {}    # map -> how it looks the same turned over, see over()


## Whether hopping is the only way to some of the floor.
static func islands(map: int) -> bool:
	return LIST[map].has("islands")


## Whether everyone starts close together around the middle. Not for Boss Fight and Golden Hat: the boss, or whoever starts next to the hat, would have it too easy.
static func tight(map: int) -> bool:
	return LIST[map].has("starts") and LIST[map].starts[0].distance_to(Vector2(Sim.W, Sim.H) / 2.0) < 300.0


## Whether the hat's mode works here: everyone starts and comes back equally far from the middle, and out of the lava at the edge.
static func even(map: int) -> bool:
	var mid := Vector2(Sim.W, Sim.H) / 2.0
	var cool := Rect2(Vector2.ZERO, mid * 2.0).grow(-Modes.HAT.lava)
	var all := corners(map)
	return all.all(func(c): return cool.has_point(c) and absf(c.distance_to(mid) - all[0].distance_to(mid)) < 1.0)


## Nothing but walls: no moving pieces, holes or special floor, and time to look around. For a player's first rounds.
static func calm(map: int) -> bool:
	var m := LIST[map]
	return not ["gaps", "traps", "floor", "tubes"].any(func(k): return m.has(k)) and not tight(map) \
		and m.get("solids", []).all(func(w): return w is Rect2 or (w.has("soft") and not w.has("slide")))


## Walls that nobody can hop over. Players are told.
static func tall(map: int) -> bool:
	return LIST[map].solids.any(func(w): return w is Dictionary and w.has("tall"))


## Has it walls that always break? Players are told, because without a word it looks like a mistake.
static func flimsy(map: int) -> bool:
	return LIST[map].solids.any(func(w): return w is Dictionary and w.has("soft"))


## Has it a bell that moves doors? Players are told what it is for.
static func rings(map: int) -> bool:
	return LIST[map].get("solids", []).any(func(w): return w is Dictionary and w.has("bell"))


## The cannons that this bell fires.
static func guns(map: int, bell: int) -> Array:
	return spec(map, bell).get("guns", [])


## Has it cannons?
static func shoots(map: int) -> bool:
	return LIST[map].get("solids", []).any(func(w): return w is Dictionary and w.has("gun"))


## Has it kegs to shoot at?
static func explosive(map: int) -> bool:
	return not kegs(map).is_empty()


## All its kegs, also those that have blown up. Always the same ones: only for reading.
static func kegs(map: int) -> Array:
	if not _kegs.has(map):
		_kegs[map] = every_solid(map).filter(func(w): return w.keg)
	return _kegs[map]


## Where a cannon's ball comes out, and where it hits the first thing that never moves away.
static func gun_line(map: int, i: int) -> Array[Vector2]:
	var key := map * MAX_SOLIDS + i
	if _lines.has(key):
		return _lines[key]
	var e := spec(map, i)
	var way: Vector2 = e.gun
	var from: Vector2 = e.box.get_center() + way * (absf(way.dot(e.box.size)) / 2.0 + GUN_BALL + 2.0)
	var to := from
	var walls := solids(map, 0, 0.0).filter(func(w): return w.i != i and not w.moves and not w.gate and not w.keg and not w.soft)
	while Rect2(0, 0, Sim.W, Sim.H).grow(-GUN_BALL).has_point(to) and not walls.any(func(w): return w.touches(to, GUN_BALL)):
		to += way * 6.0
	var out: Array[Vector2] = [from, to]
	_lines[key] = out
	return out


static func spec(map: int, i: int) -> Dictionary:
	var e: Variant = LIST[map].solids[i]
	return e if e is Dictionary else {"box": e}


static func _make(map: int, i: int, now: float) -> Solid:
	var e := spec(map, i)
	var s := Solid.new()
	s.i = i
	s.soft = e.get("soft", 0)
	s.pinata = e.has("pinata")
	s.tunnel = e.has("tunnel")
	s.timed = e.has("gate")
	s.gate = s.timed or e.has("door")
	s.bell = e.has("bell")
	s.sheet = e.has("sheet")
	s.tall = e.has("tall")
	s.keg = e.has("keg")
	s.gun = e.get("gun", Vector2.ZERO)
	if e.has("box"):
		s.rect = e.box
		if e.has("slide"):
			var turn: float = (now / float(e.every) + float(e.get("phase", 0.0))) * TAU
			s.moves = true
			s.rect.position += e.slide * sin(turn)
			s.drift = e.slide * cos(turn) * TAU / float(e.every)
		elif e.has("ride"):
			s.moves = true
			s.train = true
			s.rect.position += e.ride * part_of(e, now)
			s.drift = e.ride / float(e.every)
	else:
		s.is_round = true
		s.a = e.at
		s.b = e.at
		s.r = e.get("bumper", e.get("thick", e.get("planet", e.get("bell", e.get("keg", 0.0)))))
		s.pull = e.get("pull", 0.0)
		s.reach = e.get("reach", 0.0)
		if e.has("orbit"):
			var angle := part_of(e, now) * TAU
			s.moves = true
			s.a += Vector2.from_angle(angle) * float(e.orbit)
			s.b = s.a
			s.drift = Vector2.from_angle(angle + PI / 2.0) * float(e.orbit) * TAU / float(e.every)
		s.bumper = e.has("bumper")
		if e.has("arm"):
			var way := Vector2.from_angle(fposmod(now * float(e.spin), TAU)) * float(e.arm)
			s.moves = true
			s.a = e.at - way
			s.b = e.at + way
	return s


## How far something that repeats is through its round, 0 to 1.
static func part_of(e: Dictionary, now: float) -> float:
	return fposmod(now / float(e.get("every", e.get("gate", 1.0))) + float(e.get("phase", 0.0)), 1.0)


## Bits of the doors that begin in the floor.
static func doors_down(map: int) -> int:
	var out := 0
	for i in LIST[map].solids.size():
		if spec(map, i).has("down"):
			out |= 1 << i
	return out


## Bits of the doors that this bell moves.
static func rung(map: int, bell: int) -> int:
	return spec(map, bell).get("doors", []).reduce(func(bits, i): return bits | 1 << i, 0)


## One piece, where it stands at the start.
static func solid(map: int, i: int) -> Solid:
	solids(map, 0, 0.0)
	return _still[map][i]


## Every solid the map has, also doors that happen to be open.
static func every_solid(map: int) -> Array[Solid]:
	var out: Array[Solid] = []
	for i in LIST[map].solids.size():
		out.append(_make(map, i, 0.0))
	return out


## Everything solid at `now` seconds, without what is broken.
static func solids(map: int, broken: int, now: float) -> Array[Solid]:
	if not _still.has(map):
		var all: Array[Solid] = []
		for i in LIST[map].solids.size():
			all.append(_make(map, i, 0.0))
		_still[map] = all
	var out: Array[Solid] = []
	for s: Solid in _still[map]:
		if not s.sheet and not (broken >> s.i & 1) and not (s.timed and is_open(spec(map, s.i), now)):
			out.append(_make(map, s.i, now) if s.moves else s)
	return out


## Where a train will be or a door will shut within a second. For bots: players see the rails blink and the door rattle.
static func dangers(map: int, broken: int, now: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not LIST[map].solids.any(func(e): return e is Dictionary and (e.has("ride") or e.has("gate"))):
		return out
	for ahead: float in [0.3, 0.6, 0.9]:
		for s in solids(map, broken, now + ahead):
			if s.train or s.timed and ahead < 0.7:
				out.append(s.rect)
	return out


## A door or a trapdoor: is it open?
static func is_open(e: Dictionary, now: float) -> bool:
	return part_of(e, now) < float(e.open)


## Every place there can be a gap: the lasting ones, and trapdoors. Only for reading.
static func gaps(map: int) -> Array:
	if not _gaps.has(map):
		_gaps[map] = pits(map) + traps(map).map(func(e): return e.box) + sheets(map).map(func(i): return spec(map, i).box)
	return _gaps[map]


## Which pieces are floor that drops out.
static func sheets(map: int) -> Array:
	return plan(map).filter(func(i): return spec(map, i).has("sheet"))


## Which pieces come or go at a set time of the round.
static func plan(map: int) -> Array:
	if not _plans.has(map):
		_plans[map] = range(LIST[map].solids.size()).filter(func(i): return spec(map, i).has("goes") or spec(map, i).has("comes"))
	return _plans[map]


## The gaps that are always there.
static func pits(map: int) -> Array:
	return LIST[map].get("gaps", [])


static func traps(map: int) -> Array:
	return LIST[map].get("traps", [])


static func patches(map: int) -> Array:
	return LIST[map].get("floor", [])


static func tubes(map: int) -> Array:
	return LIST[map].get("tubes", [])


## Is this spot over a gap? A positive `margin` also counts spots that close to one.
## Without a time every trapdoor counts, open or not: right for bots and for anything that will lie there a while.
static func over_gap(map: int, p: Vector2, margin := 0.0, now := -1.0, broken := 0) -> bool:
	for g: Rect2 in LIST[map].get("gaps", []):
		if g.grow(margin).has_point(p):
			return true
	for e: Dictionary in LIST[map].get("traps", []):
		if e.box.grow(margin).has_point(p) and (now < 0.0 or is_open(e, now)):
			return true
	if broken:
		for i: int in plan(map):
			if broken >> i & 1 and spec(map, i).has("sheet") and spec(map, i).box.grow(margin).has_point(p):
				return true
	return false


## The patch of floor under a spot, or an empty Dictionary.
static func patch_at(map: int, p: Vector2) -> Dictionary:
	for f: Dictionary in LIST[map].get("floor", []):
		if f.box.has_point(p) and (f.kind != "turn" or p.distance_squared_to(f.box.get_center()) < f.box.size.x * f.box.size.x / 4.0):
			return f
	return {}


## The tunnel mouth something at `p` comes out of, or an empty Dictionary if it isn't going into one.
static func way_out(map: int, p: Vector2) -> Dictionary:
	var all: Array = LIST[map].get("tubes", [])
	for i in all.size():
		if p.distance_squared_to(all[i].at) < TUBE * TUBE:
			return all[i ^ 1]
	return {}


## Starting spots: four mirrored corners, or the triangle for three players.
static func corners(map: int, teams := false) -> Array[Vector2]:
	if LIST[map].has("solo"):
		return seats(map)
	if LIST[map].has("starts"):
		var own: Array[Vector2] = []
		own.assign(LIST[map].starts)
		if teams and not LIST[map].has("apart"):  # colours 0 and 3 are a team and share a side, whatever the order in the list
			var side: bool = LIST[map].has("lopsided")  # everybody starts at one wall there, so a team gets the upper or the lower lanes
			own.sort_custom(func(a, b): return a.y < b.y if side else a.x < b.x or a.x == b.x and a.y < b.y)
			own.assign([own[0], own[2], own[3], own[1]])
		return own
	var c: Vector2 = LIST[map].get("corner", Vector2(130, 130))
	return [c, Vector2(Sim.W - c.x, Sim.H - c.y), Vector2(Sim.W - c.x, c.y), Vector2(c.x, Sim.H - c.y)]


static func trio(map: int) -> Array:
	return LIST[map].get("trio", TRIO)


## The same place with the arena turned over, so that three tanks don't always start the same way up. Most maps look the same upside down.
## Others only after half a turn, or with left and right swapped: there, `at` alone upside down would be a different start.
static func over(map: int, at: Vector2) -> Vector2:
	if not _over.has(map):
		var size := Vector2(Sim.W, Sim.H)
		var all := every_solid(map).map(func(w): return [w.middle(), Vector2(w.r, w.r) if w.is_round else w.rect.size])
		for part in ["gaps", "floor", "traps"]:
			for g in LIST[map].get(part, []):
				var box: Rect2 = g if g is Rect2 else g.box
				all.append([box.get_center(), box.size])
		_over[map] = 0
		for way in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]:
			var there := func(b): return all.any(func(q): return q[0].distance_to((b[0] * (Vector2.ONE - 2.0 * way) + size * way)) < 4.0 and q[1].distance_to(b[1]) < 4.0)
			if all.all(there):
				_over[map] = int(way.x + 2 * way.y)
				break
	var flip := Vector2(_over[map] & 1, _over[map] >> 1) if _over[map] else Vector2(0, 1)
	return at * (Vector2.ONE - 2.0 * flip) + Vector2(Sim.W, Sim.H) * flip


## Where something everyone wants can lie: the middle, or two opposite spots that are only fair together. Pick one at random.
static func goals(map: int) -> Array:
	if not LIST[map].has("goal"):
		return [Vector2(Sim.W, Sim.H) / 2.0]
	if LIST[map].has("lopsided"):
		return [LIST[map].goal]
	return [LIST[map].goal, Vector2(Sim.W, Sim.H) - LIST[map].goal]


## Which of a map's four starting spots is closest to `at`.
static func start_at(map: int, at: Vector2) -> int:
	var all := corners(map)
	var best := 0
	for i in all.size():
		if all[i].distance_squared_to(at) < all[best].distance_squared_to(at):
			best = i
	return best


## The maps a game with this many tanks can use.
static func fitting(players: int) -> Array:
	return range(LIST.size()).filter(func(m): return not LIST[m].has("lesson") and not LIST[m].has("retired") and not LIST[m].has("solo") and not LIST[m].has("finale") and (players != 3 or not trio(m).is_empty()))


## The ones among them that a host has to ask for.
static func spares() -> Array:
	return fitting(2).filter(spare)


static func spare(map: int) -> bool:
	return LIST[map].has("spare")


## Whether Cauldron Ball can be played here: the corners are clear for the cauldrons, the ball can start, and nothing swallows it.
static func has_room(map: int) -> bool:
	var m := LIST[map]
	if m.has("lesson") or m.has("solo") or m.has("retired") or m.has("finale"):
		return false
	if m.has("ball"):
		return true
	if m.has("tubes") or m.has("traps") or m.has("gaps") or m.has("starts") or plan(map) or m.get("crowded", false) or corners(map)[0].length() > 230.0:
		return false
	var spots := [Vector2.ZERO, Vector2(Sim.W, 0), Vector2(0, Sim.H), Vector2(Sim.W, Sim.H)]
	for w in every_solid(map):
		if w.train or w.gate or w.moves or w.reach > 0.0 or spots.any(func(at): return w.touches(at, 165.0)) or goals(map).any(func(at): return w.touches(at, 36.0)):
			return false
	return true


## The maps made for this many tanks, or for teams.
static func crowd(players: int, teams: bool) -> Array:
	return fitting(players).filter(func(m): return players > 2 and LIST[m].has("crowd") and LIST[m].has("teams") == teams)


# --- one player against bots ---

## The maps made for that. `kind` is "fight" or "boss", and a place narrows it down.
static func solo(at := "", kind := "") -> Array:
	return range(LIST.size()).filter(func(m): return LIST[m].has("solo") and at in ["", place(m)] and kind in ["", LIST[m].solo])


## Ordinary maps that look like `at`, for more variety.
static func normal(at: String) -> Array:
	return fitting(2).filter(func(m): return place(m) == at)


## What the map stands on, for how it looks and sounds: "craft", "garden", "kitchen", "school", "workshop", "rail", "space",
## "haunt" or "fair".
static func scene(map: int) -> String:
	return LIST[map].get("scene", LIST[map].get("place", "craft"))


static func place(map: int) -> String:
	return LIST[map].get("place", "craft")


## Where the player starts, then the foes, the boss first. Not to be shuffled. Any other map gives its corners.
static func seats(map: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	out.assign(LIST[map].get("seats", []))
	return out if out else corners(map)
