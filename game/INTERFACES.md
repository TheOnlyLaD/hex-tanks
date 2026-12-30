# Treadful Magic (Godot 4.8): how the pieces fit

Called Hex Tanks up to 6.0. The online room names and the settings folder still are, on purpose.

## Working together
Several people work on this at once, each on their own branch. **This repository is public, and so is every branch and commit message:**
no names, addresses, private paths or working notes.

- `main` is what players download. It only gets released, tested versions. Never push to it.
- `dev` is everything finished so far. Start from it and keep up with it. Only the integrator pushes to it.
- Your own branch is where you work. Edit any file you need, but keep each change small and leave unrelated code alone.

Get a copy, without 50 MB of game download per release:
```
git clone --filter=blob:none --no-checkout https://github.com/TheOnlyLaD/treadful-magic && cd treadful-magic
git sparse-checkout set --no-cone '/*' '!/HexTanks-Windows.zip'
git checkout dev && git checkout -b YOUR-BRANCH        # later: git checkout YOUR-BRANCH
```
Work, then hand over:
```
git add -A && git commit                               # say what changes for players, if anything does
git fetch origin && git merge origin/dev               # fix conflicts here, on your branch
GODOT=/path/to/godot bash game/tests/run_all.sh        # about a minute. Also refuses private text.
git push -u origin YOUR-BRANCH
```
Then tell the integrator: the branch, what changes for players, what you tested, and whether old and new copies of the game can still play
together. They can't if cards, maps, tank speeds or packets changed. After the merge, `git fetch && git merge origin/dev` and carry on
in the same branch. Never rebase or force-push a branch you have handed over.

`VERSION` and `BUILD` in `net.gd`, the export and the root files (README, WHATS-NEW, the zip) are left to the integrator and the release.
Add new cards, maps, modes, events and awards at the end of their lists. If two branches add to the same list, the integrator picks the order.
Commit the `.uid` and `.import` files that Godot makes for new files.

## When the host drops
The host's computer runs the match, so `scripts/carry_on.gd` keeps it on file there, and each guest keeps a copy made from the roster.
If every friend goes quiet at once, the host's match pauses (`_hold_if_alone()` in `main.gd`) until one is back or the host plays on with
bots. A guest waits, and after a while can host the rest itself; the others then join with the new address and get their tanks by name.
`ui/hold.gd` says all that on screen. After a change, run `tests/crash.sh` and `tests/host_drop.sh`: about a minute or two each (scene `first` in `host_drop.sh` drops the host in round 1), real copies of the game.

## Where things are
Everything is GDScript, with scenes built in code. `scripts/main.gd` ties the pieces together: it loads each one if it exists and carries on
without it if not. Please keep the names and arguments of the calls below. Paths are `res://<folder>/...`.

| To change | Look in |
|---|---|
| Cards, rules, fusions, prices | `scripts/cards.gd` (data), then the file below that acts on it |
| Tank and bolt data, moving, constants, events | `scripts/sim_state.gd` |
| Damage, explosions, potions dropped | `scripts/sim_harm.gd` |
| Casting, bolts | `scripts/sim_bolts.gd` |
| Tank classes: Bulldozer (rubble, boulders, wrecking ball), Magic Show (doubles) | `scripts/sim_class.gd`; their cards are in `scripts/cards.gd`, how they look in `scripts/class_looks.gd`. A class is a card with `becomes`; a card with `class` needs it first, unless classes are off in Match rules (`only`: never without it). Anything that looks for a tank a bolt or a landing can touch has to think of `p.doubles` too. See them with `tests/art.gd` (scene classes) |
| Rolling Castle: holding up a shield, catching, throwing | `scripts/sim_castle.gd` (what the shield covers: `guards()` in `sim_bolts.gd`). A thrown shield is not a bolt: it is in `shields`. Each class has a layer of its own, one after the other, between `sim_class.gd` and `sim_things.gd` The list `shields` in a snapshot holds everything that flies or sticks without being a bolt, as colour + 8 * `Sim.Flying`, x, y: thrown shields, the Hearse's little ghosts, bolts stuck to a Fridge Magnet pan. |
| Hearse: ghosts, coming back, who a ghost scares | `scripts/sim_grave.gd`. A tank with `haunt` above 0 is a ghost: still `alive`, but walls, floors and other tanks don't touch it, so ask `grounded()` where that matters. In a snapshot its `hp` is the time it has left. Looks: `scripts/grave_looks.gd` Its hits pull little ghosts out of tanks (`souls`, in "rubble" for this class); a ward or fizzling sends them out. |
| Garden Shed: flowers, who they cast for, what they grab | `scripts/sim_shed.gd`. Every cast goes through `_casts_from()`, which says where bolts start. Flowers travel in "mines" as `Thing.FLOWER` and `Thing.ROOT`. Looks: `scripts/shed_looks.gd`. See both classes with `tests/art.gd` (scenes hearse, shed, grave-events) and `tests/shoot.tscn` (grave) |
| Ice Cream Truck: ice on the floor, skating, sliding, sticking | `scripts/sim_floor.gd`. The ice itself is `scripts/rink.gd`: one bit per 20 by 20 square, sent three rows at a time, and drawn by everyone behind the truck they see. The floors draw it with `rink_paint()` in `arenas/map_floor.gdshaderinc`. What a tank stands on is `Tank.ground`; `move_tank()` uses it, so a guest works it out too (`_ground()` in `main.gd`). How it looks: `scripts/truck_looks.gd` |
| Tour Van: casting on the beat, streaks | `scripts/sim_beat.gd`; the beat comes from the music and the game clock, see `scripts/beat.gd`. Guests send when they pressed (`press`), so a slow connection doesn't spoil the timing. How it looks, with the ring: `scripts/van_looks.gd`. See both classes with `tests/art.gd` (scenes truck, van) and `tests/shoot.gd` (scene rink) |
| Little Train: wagons, where they roll, runaway and powder wagons | `scripts/sim_rail.gd`. The way the engine took is a `Track` (`scripts/track.gd`), and every screen works the wagons out from that, so only their number and kinds travel (`streak`, cards). Looks: `scripts/train_looks.gd`. See it with `tests/art.gd` (scene train) and `tests/shoot.tscn` (trains) |
| Submarine: diving, surfacing, torpedoes, whirlpools | `scripts/sim_sub.gd`; how it drives below is in `Sim.move_tank()`. A tank that is down has `deep` above 0 and `out_of_reach()` is true: ask that, not `air`, before something touches a tank. Whirlpools travel in "mines" as `Thing.WHIRL`. Looks: `scripts/sub_looks.gd`. See it with `tests/art.gd` (scene sub) and `tests/shoot.tscn` (depths) |
| Grandfather Clock: going back, cuckoos, time bombs, the repeating shade | `scripts/sim_clock.gd`. `past` holds the last three seconds of a tank, `did` its casts. Where it would go back to travels in "shields" as `Flying.PAST`. Something new that a tank can suffer from may have to be undone in `_turn_back()`. Looks: `scripts/clock_looks.gd`. See it with `tests/art.gd` (scene clock) and `tests/shoot.tscn` (depths) |
| Hazards, puddles, twins, sandwiches, hot potion | `scripts/sim_things.gd` |
| What tanks do to each other: stolen upgrades, swapped health, debts, fame, shared pain, picnics, ropes, who picks for whom | `scripts/sim_party.gd`, drawn by `scripts/party_view.gd`. What a tank has right now is `Cards.held_by(player)`: its own cards, one on loan, stolen ones, minus those stolen from it. A rope pulls through `Tank.tug`, which guests work out too (`_tug()` in `main.gd`). See it with `tests/shoot.tscn` (party) and the demo screens hand_santa and table_santa |
| Bots, and how good each level is | `scripts/sim_bots.gd` (`SKILLS` at the top). `sim_old_bots.gd` is only for balance tests: leave it as it is |
| What bots make of the map (bells, gaps, tunnels, paper walls), and the plan each sets out with | `scripts/sim_sense.gd` (`PLANS` and `MOODS` at the top; how much of the time a level uses the map is `sense` in `SKILLS`). It works from the pieces in `maps.gd`, so a new map needs nothing here, a new kind of piece may. A rival's `plans` are in `rivals.gd` |
| Rivals: bots with a name, look, fighting style, favourite cards and lines | `scripts/rivals.gd`; `sim.add_rival("mort")` adds one. Check with `tests/rivals_test.gd`, see them with `tests/art.gd` (scene rivals) |
| Driving, hops, ramming, falling | `scripts/sim_drive.gd` |
| The peanut gallery: what the fizzled throw in an online match | `scripts/sim_gallery.gd` (when they may, what counts as a bonk; it never changes the fight), `scripts/gallery.gd` (crosshair, toys). A throw's landing is judged by the clock its thrower saw, so lag doesn't spoil it. It goes by `alive` alone: a mode that brings tanks back needs nothing here, but one that does so by the clock belongs in `gallery_open()`. A new toy: `TOYS` and `make()`. See it with `tests/shoot.tscn` (scene gallery), check it with `tests/gallery_test.gd` and `tests/online.tscn -- --gallery` |
| Mice: what the fizzled drive in an online match | Wherever there is a peanut gallery. `scripts/mouse_run.gd` drives my own mouse on my own computer, by what my screen shows, and decides when it is squashed. The controls packet tells the host where it is. `scripts/sim_mice.gd` lays the cheese and says who gets it (events NIBBLE and SQUISH); it has dice of its own and never touches a tank, a bolt or a goal. `ENOUGH` cheeses bring its player back as a tank, once a round (`_cheese_back()`, event BACK with b = 1); being squashed costs one. How often that happens and what it does to rounds: `tests/balance/mice.gd`. `scripts/mice_view.gd` draws them, and the cheese only for the fizzled. Those who still fight see no mouse while an enemy is hidden. Tests: `tests/mice_test.gd`, `tests/online.tscn -- --gallery`, `tests/shoot.tscn` (scene gallery) |
| Golden Hat: who wears it, coming back after a fizzle, how a tank starts | `scripts/sim_hat.gd` (numbers: `HAT` in `modes.gd`; bots look for `prize` in `sim_bots.gd`) |
| Teammates: rescuing a fizzled one, cards that link two tanks | `scripts/sim_team.gd` (numbers: `rescue` in `Modes.LIST`; works for whoever `mates()` calls a side; drawn by `team_view.gd`; a card or rule with `"team": true` only comes up in team modes) |
| What a round asks you to do, in words | `ui/objective.gd`: `job()` for the banner, `now()` for the strip under the scores; the word at the arrow is `WORDS` in `scripts/goal_view.gd`. A new kind of goal needs a line in each and in `SimGoal.KINDS` |
| Maps with a goal of their own (a trophy to carry home, a ring to own, gems, glowing bells, bumpers to paint, stars in every room, a race, a pinata) | `scripts/sim_goal.gd`; which map has which is `win` in `maps.gd`. Drawn by `scripts/goal_view.gd`, points over the tanks by `overlay.gd`, bars at the top by `ui/hud.gd`; see them all with `tests/shoot.tscn` (goals). Who is how far: `goal_share()`. A guest gets it as `goal` in the snapshot, see `_goal_news()`. Bots: `_mind_the_goal()` and `_goal_spot()` in `sim_bots.gd`. A house rule that would spoil one goes into `_goal_here()`; such a round has no twist. Test: `tests/goal_test.gd` |
| Cauldron Ball: the balls, whose cauldron they spill | `scripts/sim_ball.gd` (numbers: `BALL` in `modes.gd`; maps: `Maps.has_room()`; bots: `_mind_the_ball` and `_play_ball`; drawn by `ball_view.gd`) |
| Bosses: names, pace and toughness; their attacks; warnings on the floor | `scripts/bosses.gd` (data), `scripts/sim_boss.gd`, `scripts/boss_view.gd`. A new attack asks `mates()` who to hit, and puts the spot it will strike in `boss_aims`, which bots keep out of |
| Boss Fight only: parcels and crates that take two hunters to beat, a giant snowball (a bolt with `snow` in its stats) that is shot back, a gang of gnomes to break in time, and what each class does for its friends | `scripts/sim_hunt.gd` (numbers: `HUNT` in `modes.gd`, among them how tough bosses are there compared with the adventure). The mark on the floor is `hunt` in a snapshot, drawn by `pose_hunt()` in `boss_view.gd`; what to do about it is `overlay.order`. A new class needs a job there and a line in JOBS of `ui/hints.gd`. Bots: `_where_to_help()` in `sim_bots.gd`. Test: `tests/hunt_test.gd`, online: `tests/online.tscn -- --hunt host 3 boss` |
| Joining and leaving, rounds, drafts, what is sent to draw the game | `scripts/sim.gd` |
| Maps / modes / reading times | `scripts/maps.gd` / `scripts/modes.gd` / `scripts/reading.gd` |
| Packets / connections | `scripts/codec.gd` / `scripts/net.gd`, `net_banner.gd`; `newest.gd` looks for a newer version |
| How friends get in | By the host's address, with no server or lookup service in between. Keep it that way: the host's own router opens the port and says the address (`_ask_router()` in `scripts/net.gd`, test: `tests/router_test.gd`). The only thing the game reads from the internet is its newest version number (`newest.gd`) |
| Friends from before, and games that are open now | `scripts/hosts.gd` (what is remembered, in `user://friends.cfg`), `scripts/nearby.gd` (asks the computer's own networks and friends' last addresses; `Net._say_hello()` answers). The sheet is `ui/join.gd`. Test: `tests/nearby_test.gd` |
| What a host whose friends can't get in can do | `ui/let_in.gd`: the steps for each answer of the router |
| What a player reads when joining fails | `nobody()`, `_mismatch()` and `_keep_out()` in `scripts/net.gd`. What the host reads: `door` and `trouble` in `status()`, put into words by `reach()` in `ui/lobby.gd`. Test: `tests/join_test.gd` |
| Coming back to a match after a crash or a lost connection | `scripts/carry_on.gd` (what is saved), `Sim.remove` and `Sim._take_seat` (seats). Anything new that must survive the host's crash goes into `CarryOn.pack`. Test: `tests/crash.sh` |
| Whole online matches, all modes, 2 to 4 copies over a bad connection, with crashes, leavers and late joiners | `tests/party.gd` (its top explains the choices) with `tests/party_player.gd`, which plays like a person. A new button or packet that matters online gets an order in `_obey()` and a check. `old=FOLDER` lets the version players have now meet this one |
| Practice round | `lesson/` |
| "How to play": controls, modes, cards, adventure, bosses | `ui/guide.gd`. A new mode or boss appears by itself; add a longer line for a mode in `MODES`, and how to beat a boss in `UiHints.BOSSES`. Pictures: `tests/guide_shots.tscn -- <folder>` |
| A one-line hint the first time something matters | `ui/hints.gd`: add the line there, then call `ui.hint("id")`. Shown once on a computer. Checked by `tests/hints_test.tscn` |
| A tank class's announcement and first hint | `ui/fusion.gd` shows whoever turned into a class by itself, with the name, text and picture of its card; it finds out from the roster, so nothing is sent. How to use the class goes into CLASSES in `ui/hints.gd`, which `tests/hints_test.tscn` insists on |
| Custom matches | `scripts/custom.gd` (what can be changed), `ui/match_rules.gd` (the sheet) |
| Hats, paint, faces, wand tips | `scripts/looks.gd` (lists), `scripts/looks_view.gd` and `shaders/paint_job.gdshader` (shapes), `ui/garage.gd` (screen) |

The `sim*.gd` files are one class in layers, each extending the one above it in this list, so a file can only call functions in itself and the
files above it. The rest of the game says `Sim.Ph`, `Sim.Tank` and so on, and never needs the others by name.
Movement (`Sim.move_tank`) also runs on each guest's own computer to predict its tank, so it may only use what a snapshot carries.
What a guest sees of itself does not wait for the host (all in `main.gd`): its tank and its Magic Show doubles (`_drive`, `_correct`), a swap with a double (`_switch`, the same as in `sim_class.gd`), walls its Bulldozer breaks (`_dig`) and its shield (`_may_ward`). Enemy bolts near its tank are drawn where they will be when its controls reach the host (`_bring_near`). One that touches the tank stays on it until the host has decided (`_touching`). The start of a round is worked out from the countdown (`_starts`), and a fall into a gap goes back to the last ground the host confirmed (`_safe`). When a hop or a door leaves the tank inside a box, the guest picks the side it is pushed out of (`_side_at`) and tells the host in `lean`; working it out twice, they often picked opposite sides. Whatever moves or appears under a tank must follow the game clock or be announced by an event about 0.3 s ahead, or guests jump. `host_t` is that moment on the host's clock, without jumps; everything that keeps a beat uses it. Change one of these rules in the sim and the guest's copy has to follow.
A hop's own direction travels with the controls until the next hop (`hop_way`, kept in `Tank.hop_way`), so lost packets don't turn it. To take a tank's hop away for a while, call `Sim.ban_hops(tank, seconds)` rather than setting `hop_cd`: a hop that a guest made before it could know still counts for 0.4 s. Whether a hop swaps places with a double is the guest's word too (`trade` in the controls). In Cauldron Ball a guest rolls the balls near its tank on with the host's own `SimBall._roll()` (`ball_ahead.gd`), so a new rule for balls belongs in there. Whatever bends the way of bolts should also be known to `_bring_near()` in main.gd, as gusts are (`Sim.blown()`). `ui.lag` is how many seconds a press is behind what a guest sees: hide a button with a deadline that much earlier.

- Big Recoil: a guest throws its own tank back by itself (`_recoil()` in main.gd). `Sim.wand_rests()` (how long a wand rests after a cast) and `Sim.recoil()` are shared. Whatever else makes a wand ready sooner or later belongs in there, or in the snapshot's `wands`, which is only sent with that rule.
- Falls: the snapshot's `safes` (only on maps with gaps) says where each tank climbs out, and `Sim.floor_near()` finds floor if it has gone.
- Scores and rounds come in separate packets, in any order. ui.gd keeps a round's stage (`stakes()`, `can_win`) as it was, so ask there and not the roster while a round ends. `pointed_at` is the first round that could have ended the match; it goes along when someone else takes over as host.
`tests/online.gd` plays whole matches over a real connection by itself. `--beat`, `--duel` and `--class` watch the beat, the hits and the class announcements.

Lists are sent online by position: never reorder them. `scripts/shapes.gd` holds colours, toon materials and mesh helpers.

## Art style
Players pick a theme in Settings: Cardboard Craft (`cardboard`, the default), Midnight Magic (`night`), Living Manuscript (`ink`) or Sweet Shop (`sweet`). It changes at once,
also in the middle of a match, and only on that computer. `scripts/style.gd` (class Style) is the one switch; `cartoon` is the look we started with and isn't offered.
A style without a value of its own uses the one it is `like`: `night` and `sweet` fall back to `cartoon`, `ink` to `cardboard`. So new things only need a cardboard version, if they follow these rules:
- Colours: `Style.colour("tape")`, `Style.team(slot)`, `Style.pick({"cardboard": x, "night": y})`. In menus use `UiLook`, and `UiLook.player(slot)` behind lettering.
- Materials: `Shapes.paint()`, `Shapes.card()`, `Shapes.glass()` and `Shapes.merged_paint()` give the right one for the theme. A shader of your own needs a look at `ink` (no light, hatched shadows) and `night`.
- Pale marks on the floor vanish on parchment: use `Style.colour("mark")` for them, and `Style.colour("ward")` for bubbles.
- Card pictures: draw the cardboard one. The others are that picture redrawn by `ui/art/picture.gdshader`. If you show a `UiArt.picture()` yourself, also set `UiArt.redrawn()` as its material.
- Maps: add a line to `themes` in the cardboard and cartoon arenas. `night`, `ink` and `sweet` make theirs from it.
- Don't keep colours in a `const` or in a `static var` with a value; set them in a `restyle()` that Options.set_theme() calls. A new screen goes in both lists in `ui/ui.gd`: `_make_screens()` and `_restyle()`.
- Fights must stay easy to read: four tank colours clearly apart, and nothing on the floor as bright as a bolt.

To see it: `TREADFUL_THEME=ink godot --path .` (or `night`, `sweet`) forces a theme. `tests/theme_test.tscn` changes theme on every screen.

## Drawing less: scripts/weld.gd (class Weld)
Every MeshInstance3D costs the graphics card up to three draw calls: itself, its outline and its shadow. So a finished tank or arena joins all pieces
that never move apart into a few meshes, `Weld.weld(root, moving)`. It looks the same in every theme.
- **A piece that moves, hides or changes colour by itself must be held in a variable of its script** (alone or in an array or dictionary).
  `Weld.held(self)` finds those and leaves them alone. A piece you only reach with `get_child()` or `get_node()` gets joined and stops moving.
  In an arena the names in `ArenaView.STIRS` are left alone as well.
- `shaders/weld_card`, `weld_ink`, `weld_smooth` and `weld_line` are twins of the paints Shapes makes. Change `card` or `ink`, change the twin.
  A new kind of material still works, but is drawn piece by piece.
- `tests/weld_test.gd` builds tanks and arenas both ways and compares them. `tests/speed.tscn -- 1 where [theme]` counts what a crowded fight draws, by part.
- `tests/speed.tscn -- 1 modes [theme]` counts the same in the last round of every mode and on busy maps.
- For drawing, ask `Modes.shown_stats()` what a tank's cards add up to: it remembers the answer. `Modes.stats()` adds them all up again, which takes as long as drawing 20 bolts.
- In the rules, `_move_bolt` runs for up to 400 bolts 60 times a second on the host. Avoid looking through all bolts from there; see `_near_ring` and `_left_to_right`.

## Boss looks

`scripts/boss_looks.gd` (class BossLooks) dresses a tank as one of `KINDS`; `TankView.set_boss(on, kind)` puts it on and takes it off. A new boss gets a row at the end of `KINDS`,
its hat in `headgear()` (the hat is also what flies off), its costume in a function of its own and its movement in `pose()`, which reads `p.wind`: 0 to 1 while it gets ready, 1 while it attacks.
Keep the hull, the hat and the wand in the player's colour, and never put red on the mat. See them with `tests/art.gd` (scenes bosses, bosses-wind); `tests/boss_looks_test.gd` finds what is missing.

Its portrait for the adventure's map is `ui/art/cardboard/boss_<id>.webp`. Pictures of the adventure's treasures are `ui/art/cardboard/find_<id>.webp`, drawn by `ui/art/source/art.py` like the cards. So are those of its surprises, `ui/art/cardboard/event_<id>.webp`.

## Bolts
A bolt looks like its owner's cards: `scripts/bolt_looks.gd` gives it a body, a face, a crown and a trail, and each spell adds one of those. Only the owner's
colour is sent, and every computer works out the rest. A new spell needs a place in one of its lists and a drawing. Bodies stay in the owner's colour and
reach 0.66 m, and `reach()` turns the size a bolt hits at into the size it is drawn at, so small, normal and huge ones differ at a glance. Trails get longer with speed. See them with `tests/art.gd` (scenes bolts, mixes, paces); `tests/bolts_test.gd` finds what is missing.

## Looks
A look is four numbers: hat, paint, face, wand tip, each a position in a list in `scripts/looks.gd`. It is only for show, and never changes a tank's
size or numbers. To add one: append to its list (never reorder), then draw it in `LooksView`. Keep the tank's own colour on the hat and most of the
hull, and use white, card or a darker shade of that colour for the rest, so tanks stay easy to tell apart.
Looks travel in a packet of their own (`Net.Kind.LOOK`). Copies of the game that don't know the packet, or a new entry, show the plain look.
See them all with `tests/art.gd` (scenes hats, paint, faces, stacks, crowd) and check them with `tests/looks_test.gd`.

## Achievements and statistics
`scripts/feats.gd` lists the achievements, `scripts/record.gd` (class Record, reached as `ui.record`) counts what the player does and keeps it in
`user://record.json`, and `ui/trophies.gd` and `ui/toast.gd` show it. The record only watches snapshots and rosters, so nothing is sent, and host and guests
count the same way. The practice round doesn't count.
To add an achievement: append to `Feats.LIST` with the number it watches. A new number goes in `Record.COUNTS` and is added to where it happens. Never reuse or
change an id. No achievement may make a tank stronger. Any look can be a reward: give it `"earn": "<achievement id>"` in `scripts/looks.gd`.
A goal can get easier, never harder. One that got dull is not removed but gets `"retired": true`: nobody can earn it any more, and only whoever has it still sees it.
An achievement about maps with goal 0 asks for as many as take turns with three players, who meet the fewest. Any map a match can have counts for it, spare ones too.
`place` narrows it to one kind of place and `finale` to the stages for deciding rounds. `%d` in its text is that number: show `Feats.text(f)`, not `f.text`.
Match point comes from `Stakes`, twists from the snapshot, what finished somebody from `Ev.WHY`, and a map's goal from `Ev.GOAL`.
A match whose roster says `"counts": false` (other health, damage or speed, or a head start) is left out of the record altogether; without it a match counts.
A roster with `"solo": true` (the adventure) adds to fizzles, spells, fusions and bosses, not to wins, rounds or maps. The adventure reports its own progress
with `ui.record.quest("start" | "battle" | "won", {...})`. A boss (`foe` in an achievement, an id in `scripts/bosses.gd`) counts for everyone who hunted it.
Friends are in `scripts/friends.gd` (`ui.record.friends`): matches, runs, fizzles, favourite class and evenings for each person met online. They are told apart by
`mark`, a random number each copy of the game makes up once and sends with its looks (`Kind.LOOK`), and by name without one. `ui.record.versus(name)` is
"You lead Bob 5 to 3." or "". `Record.rivalry` announces what is worth a notice, and `ui.toast.say(title, text)` shows one.
Check with `tests/record_test.gd`. `tests/balance/feats.gd` has bots play whole matches in a mode and tells how often each number moves: see there before setting a goal.

## Coordinates
The simulation is flat: x 0..1280, y 0..720, tank radius 20. `Shapes.at(x, y, height)` turns that into 3D:
1 unit = 0.05 m, so the floor is 64 x 36 m centred on the origin, top surface at height 0, +X right, +Z toward the camera.
The camera sits above and in front, tilted about 55 degrees down, field of view 35, and frames the whole floor. Tanks are about 2 m wide and 3.5 m tall with hats.

## scripts/maps.gd  (class Maps)
All maps as plain data: walls, soft and sliding boxes, spinning arms, bumpers, gaps, belts, glue, slick floor, tubes and
starting spots. The comment at the top explains how to add one: append to `LIST` (never reorder, its position goes online)
and add a look to `themes` in each style. Moving pieces depend only on the game clock, so nothing about them is sent: pass
the right time to `Sim.live_walls(map, broken, seconds)` and `arena.pose(..., seconds)`.
Two keys say what a map looks like. `place` is its kind of place (craft table, the default, or rail, space, haunt, fair) and counts for
achievements, so it never changes. `scene` (garden, kitchen, school, workshop) turns a craft table into something else, for the eyes and ears
only. `Maps.scene(map)` gives the one to go by, nine kinds in all. Cardboard builds them in `places.gd` and `scenes.gd`, the other styles
have a `SCENES` table (walls, border, surroundings) in their `arena.gd` and share the props in `arenas/styles/things.gd`, coloured by `tint()`.
Trains, planets, doors, fans and tunnels are in `arenas/pieces.gd` for
every style. `Maps.goals(map)` gives places for a prize, `Maps.dangers(...)` where a train or a shutting door will be within a second.
Bells: `{at, "bell": radius, "doors": [positions in solids]}` comes first in `solids`. A bolt that hits it makes `Ev.BELL` and swaps its doors, which all rattle for `Sim.DOOR_WARN` seconds first, so a guest on a slow connection hears of it in time. One that comes up waits while a tank stands on it
(`{box, "door": true}`, with `"down": true` if they start in the floor). A door is up while its bit in `broken` is 0, so guests learn about it
with the broken walls. A map starts with `Maps.doors_down(map)`, not with 0. Bots ring a bell when one of its doors is in their way.
Kegs: `{at, "keg": radius}`. Any bolt or explosion sets one off (`_light()` in sim_harm.gd): `Ev.KEG`, damage and a throw through the air
within `Maps.KEG_REACH`, and it lights the kegs near it. A lit keg fizzes for `KEG_WARN` seconds, which `Ev.CRACK` announces, so a guest's tank flies off when the host's does (`Sim.keg_throw`). Its bit in `broken` is set until it is back after `KEG_BACK`.
Cannons: `{box, "gun": direction}`, fired by a bell with `"guns": [positions in solids]` after `GUN_WARN` seconds (`fuses` holds what is lit).
`Maps.gun_line(map, i)` gives the muzzle and where the ball stops. Such a bell rests for `GUN_REST`.
Once a round: a solid with `goes` leaves at that second (a `door` sinks, a `"sheet": true` is floor that drops out), a `door` with `down` and
`comes` rises. `Ev.CRACK` comes `CRACK_WARN` seconds before. Floor that is gone is in `broken` too, so ask `_over_gap()` in the sim, or pass
`broken` to `Maps.over_gap()`. `starts` gives a map four starting spots of its own: the first two are for two players, 1 and 4 are a team.
`"tall": true` on a box keeps hopping tanks out, in `Sim.move_tank()`, so guests know too.
- A map with `"spare": true` sits out unless the host adds it in Match rules, so the list of maps left out in a normal match is `Maps.spares()`, not empty. `"islands": true`: some floor is only reached by hopping, so no Boss Fight or Golden Hat there.
`lopsided` is for a map where everyone starts on one side: only top and bottom mirror each other, and it has one goal. `finale` maps come up only in a round that decides the match.
In 2v2 partners get spots on one side, unless the map has `apart` (Sliding Doors: each room gets one of either team).
`"retired": true` keeps a map in the list without it ever coming up.
Trapdoors and doors open and shut with the clock: `over_gap(map, at, margin, seconds)`; without the time every trapdoor counts as open.
Maps with `crowd` are made for three or four; two of them come up in the first five rounds of such a match. With `teams` too they do
so in 2v2 only. Maps with `ball` keep the corners and the middle clear for a ball. All of them are ordinary maps otherwise.
A guest draws moving pieces at the time of its own tank, and other tanks a little in the past: `_clear_walls()` in main.gd keeps
those out of moving walls.

Maps with `solo` are for one player against bots and never come up in a match: `Maps.solo(place, "fight" or "boss")` lists them and
`Maps.seats(map)` gives the player's spot, then the foes', the boss first. Cardboard puts a landmark behind each boss arena.
Check with `tests/maps_test.gd`, `tests/starts_test.gd` (win share per starting spot) and `arenas/check.gd`.

## arenas/arena_view.gd  (class ArenaView extends Node3D)
`setup(map, rules, broken)`, `pose(snapshot, dt, time, me := Vector2(-1, -1))`, `on_event(e)`. Owns WorldEnvironment, all lasting lights, floor, walls,
rubble, scenery, lava, ice, hole, portals, meteors with their shadows, and Lights Out. `snap.meteors` is x, y, percent of the fall left (100 to 0).

## audio/game_audio.gd  (extends Node)
`follow(snapshot, roster, me)` every frame, `play_event(e)`, `ui(kind)`, `set_volume(bus, 0..1)`, `set_replay(on)`, `hurt(slot, lost, mine, at)` for a heavier layer on big hits,
`place("quest")` while the adventure's map or cards are up and `place("")` after. A new boss needs a line in BOSSES, in the order of `boss_kind`.
A new event needs a line in SIMPLE and SOUNDS, a new fusion one in FUSIONS (by name); `tests/audio_test.gd` lists what is still silent. Music comes in
layers that play in step, see LAYERS and `_mix_layers()`. An ordinary round gets one of TUNES, by the place its map is in (TUNE_OF) or in turn; a new tune must run at 138 beats a minute, for the Tour Van. A new theme for maps needs a line in AROUND, a moving piece of a new kind one in `_spots()`.
The music follows the round (`_new_round()`, `_follow_round()`): each opens in one of a few ways (OPENS), layers 4 and 5 are the drums for the last two tanks and the heartbeat when yours is nearly done for, and `_last_word()` picks the closing tune by how the round was won.
The music and a crowd grow over a match by its stage (`scripts/stakes.gd`): LIFT, MURMUR and CHEER say how much, and `sting_point` and `sting_decider` fill the last 3.2 seconds before "go". In a crowded fight the sounds in SMALL step back (`_step_back()`): put a new small sound there, never one that warns of something.
Twists are found by the ids in `Twists.LIST`: a new one needs a sound `twist_<id>`. `only` and `also` there say which modes have it; Chaos has one in every round after the first. A keg sends KEG and no BOOM. A bell with "guns" gets a fuse when it rings. CRACK warns of a "sheet" or of a door that moves by itself.
Every sound is made by `audio/source/sfx.py`, `music.py` and `around.py` (Python, numpy, scipy, ffmpeg).

## ui/ui.tscn  (class Ui extends CanvasLayer)
Calls: `show_menu(message)`, `set_busy(text)`, `set_session(me, is_host, is_solo)`, `set_online(status)`, `refresh(snapshot, roster)`, `game_event(e)`, `wants_keyboard()`, `set_replay(on)`.
Signals: host_pressed(name), join_pressed(name, address), practice_pressed(name), leave_pressed, start_pressed, add_bot_pressed, remove_bot_pressed(colour),
target_changed(n), card_picked(k), quit_pressed, ui_sound(kind). It handles keys 1-3 in the draft.

## Title: title/stage.gd (class TitleStage), title/letter.gd, scripts/game_name.gd
The scene behind the title menu, made in `main._to_menu()` and gone once a game opens. No match runs behind the menu. The name comes from
`GameName`, so renaming the game is two lines there, plus `project.godot` and `export_presets.cfg`. `HANDS` lists the looks of the tanks that
drive around. It picks another mat each time. The menu itself is `ui/menu.gd`; more buttons go in its `_corner` row, top right.
`camera.hold(transform)` places the camera, `let_go()` gives it back.
Check with `tests/title_test.tscn`; `tests/title_shots.tscn -- <folder> [TREADFUL/MAGIC]` saves pictures, also with another name.

## Hits, blasts and knockouts
`scripts/spells_view.gd` draws them. `event(e)` shows what the rules report, and `hurt(at, slot, lost, way)` adds chips for the damage done.
`main._show_hits()` works the damage out from the health in each update, so nothing extra is sent. It also calls `TankView.hurt(lost, way)`
(flinch and flash), `Overlay.sting(hard)` and, if it exists, `audio.hurt(slot, lost, mine, at)`.
Building blocks: `sparks`, `puffs`, `ring`, `flash`. How many bits fly follows `Options.LEVELS[...].effects`. A blast's ring is its real reach.
`CameraRig.shake(amount)`, `kick(dir, metres)` and `punch(degrees)` move the picture but never the aim. "Screen shake" in Settings halves them or turns them off.

## Boss moments: scripts/boss_show.gd (class BossShow)
What every boss shares: stomping in during the countdown (in time with the sound "boss_enter"), pieces breaking off at two thirds and one third
of its health, smoke, steam when it gets angry (`enrage`), and the defeat with its blasts. It reads `roster.boss`, the boss's health and the events,
so nothing extra goes online. Whatever `TankView.set_boss()` puts into `_boss_bits` flies off when the boss falls. The pictures themselves are
in `spells_view.gd`: `slam`, `crack`, `wisp`, `steam`, `boss_shot`, `topple`, `blast` and `throw`.

## Quick chat: scripts/chat.gd (class Chat), ui/talk.gd, ui/faces.gd, ui/chat_sheet.gd
Hold Q for a wheel of phrases, press E for a mark that only teammates see, and 1 to 4 for a taunt in a fight or a face on a card someone picked.
On a controller: Y with the right stick, X, and the D-pad with LB and RB. To add a phrase, append it to `Chat.LINES` and put it on a wheel.
Nothing has a packet of its own: what someone says is `taunt_kind` in the controls, with `spot` for what it is about, and comes back as the events TAUNT and
CALL, which are repeated until they arrive. The host decides what a mark means and how often one player may talk (`_speak()`, `_call_out()` in `sim.gd`).
Words show above the tank (`Overlay.say`), or under the player's name (`Ui.spot`) when it can't be seen. Marks are drawn by `Overlay.mark`.
`ui.hears(c)` is false for players this one has muted; whoever is muted isn't told. While the wheel is open (`ui.talk.open`) the turret stands still.
Check with `tests/chat_test.tscn [-- <folder for pictures>]`, and online with `--chat` in `tests/online.gd`.
## Signature moves of the classes: scripts/class_show.gd (class ClassShow)
What makes a class's own move hit hard: the tank rocks (`TankView.rock`, `bounce`), whoever was rammed slides away in dust, and the camera feels it.
It goes by the events, right after `SpellsView.event()`; the pictures are at the end of `spells_view.gd`. A HIT event says what it was: its third number is 0 for
a bolt, 1 for a ram, 2 for a thrown shield, 3 for a boulder, and the fourth is the colour of whoever was hit. A new move is one more case in `happen()`:
ask `_room()` how big to draw it, so that a crowd stays readable and only your own moves stay big, `_feel()` for the shaking, and `_glare()` for any big burst,
which obeys the setting for flashes. A double must never react, or everyone can tell which tank is real. Check with `tests/moves_test.gd`.
Water and a kraken's arms (`splash()`, `grab()`) move in `_pose_water()`; the arms hold on for `GRASPED` seconds, the same as `kraken` in cards.gd, and `ClassShow` squeezes the
tank when they do.

## What caused a knockout: scripts/why.gd (class Why), scripts/knock_show.gd (class KnockShow)
`_hurt()`, `_explode()`, `_burn()` and `_fizzle()` take a cause as their last argument, such as `Why.TRAIN`; `Why.with(Why.RAM, "Count Truckula")` adds the fusion
that did it. A bolt of its own kind sets `b.why`. The rules send it as `Ev.WHY` (who, cause, fusion + 1) right before `Ev.DIE`; if a full packet loses it, the usual words
and look are used. A new cause goes at the end of the enum and gets a line in `Why.LIST`: one of nine looks, the big word when it ends a round, and what to say with and
without somebody to thank. `KnockShow.finish()` adds the last beat of a round, and `champion()` the gold and
confetti when it also ends the match (`main._match_won()`), after which the replay slows down at the knockout and the round lasts `Sim.LAST_REPLAY` longer. Check with `tests/why_test.gd` and `tests/knock_test.gd`.

## Room in a crowded fight: `SpellsView.quiet()`
Every blast adds to how full the floor is. While it is full, what other players do is drawn smaller and with fewer bits, and a blast keeps only a thin ring at its real reach.
The events in `Sim.VITAL`, a player's own effects and a boss's blasts stay big. `Ev.BOOM` therefore says whose it is (slot + 1, or `SpellsView.LOUD`). Rings that only say someone moved
are `SpellsView.DUST`; nearly white ones belong to wards. `Overlay.note()` shows few small words at once and none over the news of a knockout: set `heed` first, or add the event
to `ALWAYS_SAID` in main.gd.

## The weight of a goal and of the starters: scripts/goal_show.gd (class GoalShow), scripts/starter_show.gd (class StarterShow)
`GoalShow` goes by `Ev.GOAL`: taking, dropping and scoring have a common look, `_score()` and `finish()` add what is special about a kind of goal. A new kind that sends the
same messages works without a line here; its big word goes into `GOALS_DONE` in main.gd. `finish()` ends a round that was won by the goal. `StarterShow` makes the bolder
starters felt from events that are sent anyway: three bolts of one handful at once are a blow, a boomerang's second hit is its way home, potions close together are a chain.
`main._know_starters()` says who has which. Check both with `tests/goal_show_test.gd`.

## The weight of the map: scripts/map_show.gd (class MapShow)
Dust, thumps and shaking for everything in `arenas/` that moves, breaks or goes off. `happen()` goes by the events, and `follow()` works out from the clock and from
`broken` when a door slams, a train comes in or a piece of floor drops. The pieces themselves and the scorch marks belong to `arena_view.gd`. A keg's ring is its real reach.

## Looking up cards, and people who are new

`ui/peek.gd` (UiPeek) shows the house rules and everyone's cards while Tab, or View on a controller, is held. It reads names and texts from
`Cards.LIST` and `Cards.FUSIONS`, so new cards need nothing here. A game played alone waits while it is open.

In the adventure it also explains your treasures, from `roster.quest.finds`, on the map and card screens too.

Against bots, `main.gd` plays the rest of a round at `HURRY` times the speed once the only person in it is out (`_speed_up`). It doesn't where the
fizzled come back or can drop rocks (`Modes.back()`, a rescue, the `sore` rule). A new mode or rule that gives them something to do belongs in that list.
Switching to another window opens the menu in a game against bots, which stops it; online games go on.

`Ui.new_here()` (no practice round and no finished match) adds Drive and Cast to the keys at the bottom, also in the lobby.
`Ui.beginner()` (no match won yet) puts a host's first two rounds on maps with nothing but walls (`Sim.gentle`, `Maps.calm()`) and starts with
easy bots, unless the player has picked a level (`Options.suggest_bots()`).

## Sheets: ui/sheet.gd (class UiSheet)
Everything that opens over another screen (Settings, Your tank, Achievements, How to play, Match rules) looks and behaves the same: dimmed background, title at the
top left, tabs beside it, Back at the bottom left. For a new one, extend UiSheet, call `build("Title")` first in `_ready()`, fill `body`, `head`
and `foot`, and add it to the list in `Ui._make_sheets()`. Esc, Start, B, the controller highlight and stopping a game played alone then work by
themselves; `ui/pad.gd` needs no change. Light the chosen one of a row of buttons with `pick_one()`. The orange MainButton is for the one thing
that moves the game on (Host, Start, Keep playing), never for Back. The row at the top right of the title and lobby is `Ui.links()`.

## Friends between matches: ui/lobby.gd, ui/awards.gd
- Ready: a guest's button sends `ui.ready_pressed`, and `up` travels in their controls. The host keeps it in `Tank.ready`, which every snapshot carries. In the lobby and on the awards it
  means ready for the next match, during the card picks done reading. Ask `ui.is_ready(colour)`; `ui.friends()` are the people playing with the host. The host can always start without them.
- Enter presses the orange button of the lobby and the awards (`go_on()` there); write it on a button with `ui.enter(text)`.
- The first upgrade can be changed on the awards too (`UiStarter` over the row of buttons), so a rematch needs no way round through the lobby.
- A new lobby opens with the mode and length of the last one, kept apart for hosting and playing with bots: `ui.usual_match(solo)`. Match rules start normal.
- Match wins: `sim.tonight` counts them by name for as long as the host's game is open, also through a crash. Everyone gets them as `won` in the roster's players.
- Removing a player: `ui.remove_player_pressed(colour)`, from the lobby or "Players and chat" in the Esc menu, then `Net.turn_away(key, Kind.REMOVED)` and `Sim.kick(id)`. They can join again.
- In the lobby people drive, cast and shield for real (`Sim._play_around()`), so `Sim.add()` places only the newcomer. A guest predicts its own tank there like in a fight.
- Check with `tests/drop_test.gd`, and with three copies of `tests/online.tscn`, the host's with `--lobby`.

## Adventure screens: ui/quest.gd (class UiQuest)
Between the battles of the solo adventure, call `ui.show_quest(view)` with one Dictionary, and `ui.show_quest({})` to go back to the game. What it holds
is listed above `show_view()`. The screens never change the run: they send `quest_chosen(place)`, `quest_reroll` and `quest_again`, and the title sends
`quest_pressed(player_name, fresh)`. `ui.quest_saved = {"chapter": 2}` offers to go on with that run. In a battle, `roster.quest = {"title", "hearts",
"max_hearts"}` puts those at the top in place of scores, and "big", "small" and "over" in it replace the words before and after a battle. While `roster.boss` is a foe, its name and health are at the top. A new kind of stop is one row in `UiStop.KINDS`
and a drawing in `picture()`. A surprise at a "?" stop is one row in `quest/surprises.gd` and a picture. `UiTrouble` picks the extra trouble (`Quest.TROUBLE`) of the next run. A new place needs a colour in `UiLook.PLACES` and shapes in `UiTrail._scenery()`. A treasure's picture is
`ui/art/<style>/find_<id>.webp`, or else that of its "card". Look at them with `ui/demo.tscn -- --shots=<folder> --only=quest_map,quest_cards,quest_treasure,quest_won`.

## Custom matches: scripts/custom.gd (class Custom) and ui/match_rules.gd
What the host changed from the normal rules is one Dictionary, `sim.custom`, which every computer gets as `roster.custom`. Lists of what is off are
positions in `Cards.LIST` and `Maps.LIST`, so new cards, rules and maps show up in the sheet by themselves. A new number is one row in `Custom.ROWS`,
used wherever it matters; it goes online with the rest. `roster.counts` is false when a number isn't the normal one: nothing is counted then.
`custom.stay` are house rules that are on all match. `scripts/presets.gd` (class Presets) has the ready-made matches, a few lines each, and keeps the
player's own in `user://presets.cfg`. Try a new one with `tests/presets_play.gd`: bots play it with 2, 3 and 4 tanks and it says how rounds went.
Anything that deals a card must leave out `custom.off` (see `_draw` in `sim.gd`), and an offer can hold fewer than three cards, or none.
The last `outs` places of the round winner's offer are house rules that hold now: picking one throws it out, and no new one comes. Ask `Sim.throws_out(player, place)`
before taking `offer[pick]` for a card somebody got.
Ask for stats with `Modes.stats(cards, rules, custom, ...)`. Check with `tests/custom_test.gd`.

## Starters: the upgrade everyone picks in the lobby
`Cards.STARTERS` is the list, `Custom.starters(custom)` says which of them a match allows (none if the host switched them off). A player's pick is `ui.starter`, a position
in the list or -1 for any, and travels as `starter` in the controls. It only counts in the lobby; the host keeps it in `Tank.starter` for the next match. What a
tank got is `cards[0]` there already, so the roster, tank views, a match that goes on and someone who takes a bot's tank need nothing of their own.
`Sim._starter_for()` deals to bots and to whoever didn't ask: something nobody else has. Random starting upgrades (Chaos, custom matches) come on top.
The adventure and the practice round have none (`Custom.plain()`). To swap one, change its id in the list; it must not be a class or team card.
A starter does more than the same card picked later: `Cards.BOLDER` has what comes on top and the words for both, `Cards.text(card, true)` says them. It counts for
the first of a tank's cards while the match has starters (`Custom.began()`), which `Modes.stats()` looks up, so host and guests agree without sending anything.
Nothing takes a starter away: it can't be stolen, and `Cards.trim()` keeps it. `StatSheet.card()` and `UiCard` show the ordinary card unless they get the match's settings.
In the lobby tanks cast, ward and hop to try things out (`Sim._play_around()`), and nothing hurts (`_hurt()`). Bots only wander. Check with `tests/starters_test.gd`,
and look with `tests/shoot.tscn -- <folder> lobby`.

## Accessibility: the second page of Settings
Player colors, player shapes, large text, screen shake and flashes. They work in every theme, and `tests/access_test.tscn` checks them in each one.
`tests/cover_test.tscn` looks for things that cover each other or stick out: every screen of `ui/demo.gd` in windows of three shapes, with both text sizes and with
keys and controller names. A new screen gets a stage in `ui/demo.gd` and its name in that test. Hints wait while a sheet is open, and notes (`ui.toast`) while cards are picked.
- Player colours: always ask `Style.team(slot)`. "Colorblind friendly" swaps in `Style.CLEAR_TEAMS`, in a new theme too. A theme can give its own five as `"clear"`.
- A player's name on a tag: `UiLook.who(text, slot, size)`. It adds the player's shape (`UiMark`) when shapes are on (`Style.MARKS`).
- Text: give every size as `UiLook.px(size)`; the helpers in UiLook already do. Large text is a quarter bigger. A screen that may not fit then calls `UiLook.keep_inside(outer, inner, pivot, room)`, which shrinks it to the window.
- Flashes: multiply a sudden bright thing by `SpellsView.flashes` or `Overlay.flashes` (0 to 1). In a shader, blink with `TIME * blink_rate` (a global uniform), never with `TIME` alone.
- Nothing here is sent online: each player sees their own choice.

## Settings: scripts/options.gd (class Options, reached as `ui.options`) and ui/settings.gd
Options remembers and applies volumes, fullscreen, graphics level, controller shake and how good bots are. `Options.LEVELS` says what Low, Medium and High do.
To add a setting: a variable and a setter in Options, saved and loaded there, then a row in ui/settings.gd.

## Controllers: ui/pad.gd (class UiPad, reached as `ui.pad`)
`active` (in use right now), `device`, `label("a")` (what the button is called on this controller), `shake(weak, strong, seconds)`.
It highlights and presses buttons on whichever screen is open, so a new screen inside ui/ that isn't a UiSheet goes in its `screen()`; a sheet elsewhere joins the group
"pad_screen". Buttons need nothing special. For words on screen use `ui.key_names`, which follows the keyboard or controller. Driving and aiming are read in `main.gd`.
Check with `tests/pad_test.tscn`.


## Camera: scripts/camera_rig.gd
`follow(tanks)` moves in on a fight as far as every tank fits; an empty list shows the whole floor. `_in_view()` in `main.gd` decides when.
`look_near()` is for the last kill and its replay. `hold()` hands the camera to another scene, such as the title or the podium, until `let_go()`.
Anything a player must see during a fight has to be near a tank, or be on screen as flat text: the edges of the arena can be out of view.

## story/story.gd  (class Story)
The solo adventure's intro and ending, played with the real tanks. In main.gd:
```
tell("intro", after)          # `after` is called once, when the scene ends or is skipped
tell("ending", after)
tell("intro", after, true)    # again, though it has been on this computer before; otherwise it goes straight to `after`
```
While it plays, the game behind it waits (`_process()` of main.gd stops there) and the arena, the tanks and every screen are away. `sim` is untouched. Set up what comes next inside `after`. `_reset()` ends a story without calling `after`.
A story is a list of shots, in `_intro()` and `_ending()`: `lines` to read, `begin` builds what the shot needs under `_set`, and `run` places everything. A shot only depends on the time since a line began (`_since(line)`), and `_once(name, when)` is for sounds and bangs, so going ahead or changing the theme works at any moment. How long a line stays follows its number of words. A line in capitals is shown large.
The Recycler is dressed with `set_boss(true, 7)` when TankView can do that. Until then it wears a cardboard box. The sounds a shot uses must be in `UI` in audio/game_audio.gd.
Test: tests/story_test.tscn. Pictures of every line: tests/story_shots.tscn.

## podium/podium.gd  (class Podium)
Takes the arena's place while the awards show. `UiAwards.order()` says who stands where and `UiAwards.wait()` when each one appears, for the
tanks and the cards alike. Check both, the pause and the camera with `tests/alone_test.tscn`.

## Trying it
Run `godot --headless --import` once, then
`godot --path . res://tests/shoot.tscn -- <folder> [seconds...]` saves screenshots of a scripted match.
