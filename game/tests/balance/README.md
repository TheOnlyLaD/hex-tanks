# Balance tests

Bots play thousands of rounds with random upgrades and rules, then a report shows how much each card helps.

1. Run `godot --headless --import` once, and stay in the project folder.
2. `sh tests/balance/run.sh <godot> <output folder> [seconds]`. It takes about two minutes longer than the seconds you give.
   300 seconds gives about 4,000 rounds and needs 4 cores. Half are played by the game's Hard bots and half by its Normal ones.

Needs Python 3 with numpy. New cards, rules and fusions are picked up by themselves.

How to read it: 50 means a card does nothing, and every number has a margin beside it (two standard errors).
Aim for cards at 52 to 70 and fusion pairs at 65 to 88. Fusion bonuses are on top of the two cards.
Bots only know how to use a card if `scripts/sim_bots.gd` tells them (`_likes` is the distance they like), so a low score for a new
trick card can mean the bots are playing it badly. BOTS=easy, normal, hard, classic or own before run.gd picks who plays: `classic` are the
first simple bots, `own` are the ones in `fighter_sim.gd`. `report.py compare "hard=out/hard*.jsonl" "own=out/own*.jsonl"` shows the scores side
by side. A finding that holds with very different bots is worth more.

Other things run.gd can do, each as `run.gd -- <what> <seconds> <output file> <seed> [2v2|chaos|boss|hat]`, read with `report.py <what> <files>`:
- `ladder`: how strong a tank gets after 0 to 8 upgrades.
- `hunts` (with `boss`): rounds in which the boss has 0 to 8 upgrades and the others up to two more or fewer. `bosses.py <files>` says how the boss's chances
  change with them, and which upgrades do more on a boss than on the others.
- `focus`: a finished fusion, three copies of a card, or a class card with its class ("Hat alone"), against as many random cards. FOCUS="Pinball,Hat x3" tests only those.
  "Hat earned" is a masterpiece with its class and as many other cards of it as it takes, as in a match.
  Any card can be tested by name with "alone" behind it, and PLAYERS=3 or 4 puts it against more tanks.
  "Bulldozer+Oven Doors" tests any cards together.
- `drafts`: how many copies and fusions a player has after 4 to 10 picks. Five seconds are plenty. Compare before and after adding cards.
- `rounds` with a mode gives card scores for that mode. PLAYERS=3 plays only three-player rounds, or matches.
- `matches` plays whole matches of normal length, with starters. GOAL=5 plays to 5 points.
- `dice`: matches in which chance decides every round, a little in favour of whoever is behind. They take no time, so `builds.py <files>` can say how many
  tanks have a class, a fusion or a masterpiece at the end, and for how many rounds. It reads real matches too.
- `starters`: everyone has another one of `Cards.STARTERS` and as many random upgrades, and the report compares the six. They should be about equally
  good, since players see them side by side. SET="hat,pan,hug,tiny" tries other upgrades as starters.

MAPS=2,27 plays `rounds` and `focus` only on those maps.
SPARE=0 gives `focus` and `starters` no other upgrades, SPARE=2 two each: what is strong early in a match?
LAVA=15 has the lava come in after 15 seconds in every round, as at the end of a match (`Stakes.LAVA`).
TREADFUL_TWIST=main gives every round that twist, see `scripts/twists.gd`. Without it there are none. TWISTS=on draws them as in the game, in `matches`.
RIVALS=on plays `matches` with the rivals people meet, who have their own ways and favourite cards. Some of them go after whoever is about to win.
CLASSES=off before any of them plays without tank classes, so the cards that moved into a class are for everyone. Measure both.
Against random cards a class alone should win 50 to 60%, one of its cards with it 50 to 70, and its masterpiece 60 to 75.

In 2v2, `focus` gives one tank the card and everyone the same number of cards, so it also measures the cards for teammates ("First Aid Kit alone").
RESCUE=off plays 2v2 without rescues. Every round says who fizzled first and how often each tank was rescued.

`maps.gd -- <two|three|four|teams|hat|boss|ball> <rounds> <from map> <to map> <seed>` plays bot rounds on each map and prints one line of JSON
per map: how long rounds last, how often there is cover, how often the map's pieces matter, who wins from which spot.

`spots.gd` tries three-player starting spots on a map without editing it.

`feel.gd -- <cards|rules> <seconds> <output file> <seed>` asks something else: does anybody notice? It plays short rounds with one
card or rule at a time and others with none, and `feel.py <files>` says how differently the tanks drive, hop, shoot, ward and get hit. Below about 1.5 hardly
anything did, above 4 the round is played differently. ONLY="Moon Gravity,Second Hat" measures just those. Things only a person sees, such
as a hidden tank or steering turned around, get too low a number.

`feel.gd -- pairs ...` plays one or two house rules at a time with five cards each, and `mess.py <files>` lists the pairs that are too much together: tanks that
don't go where they are steered, too many bolts, damage nobody dealt, casts that don't hit. All pairs take about 20 minutes on four cores; seeds 0, 4, 7 and 11
start at different places in the list. ONLY="ice+moon" plays just that pair.

`length.py <files of matches>` says how long matches to 2, 3, 4 or 5 points are, in rounds and in a guess of minutes, how many upgrades people get to use, and how often
whoever is last halfway still wins. A match to 3 is the first part of one to 5, so the same files answer for all of them.

`pairs.py <files of starters>` lists the upgrades that are more than usual beside a starter, from rounds with SPARE=3. Each pair is only seen a few dozen times,
so it says where to look, not how strong they are.

`bolts.py <files of matches or rounds>` says how many bolts are in the air early and late in matches, and which upgrades put them there.

`comeback.py <files of matches>` says how often there is a deciding round, and how often whoever is behind still wins, next to what chance alone would give.

## The solo adventure

- `trip.gd -- runs <seconds> <output file> <seed>` plays whole adventures with a bot in the player's seat, through the real stops, card picks
  and treasures. `trip_report.py runs <files>` says how many are finished, in which chapter the others end, and how every kind of battle goes.
  BOTS picks the player's skill and LEVEL the line of `Quest.LEVELS`. After a run is lost it goes on with full hearts, so that the last
  chapters are seen as often as the first; the report knows where it really ended. CLASS=castle takes that class as the first upgrade, and
  CLASS=none never takes one: compare them after changing a class, because what is fair in a match can be useless against a boss.
  BARE=1 takes the upgrades of every other boss away, and `trip_report.py bare <files>` compares the two kinds.
- `trip_tune.py <godot> <empty folder> [rounds]` looks for the numbers in `Quest.STAGES`. WANT at its top says how often the player should win
  each battle and how long it should last. It prints what to multiply health and damage with. Five rounds take five minutes.
- `trip.gd -- fights <seconds> <output file> <seed>` plays random battles of one tank against a side, and `trip_report.py fights <files>` works
  out what helps: a card, a treasure, a map, more health. A treasure should be worth between one and four cards.

Run it four times at once with different seeds, one for each core. Run `trip_tune.py` again after changing a boss, a treasure or the way
battles start. Bots dodge better than most people and never get bored: they are for comparing battles, not for saying how hard it feels.

`mice.gd` (its first lines say how to start it) counts how often fizzled players come back by cheese and what that does to rounds: compare `need=5` with `need=99`, which is never. With four tanks about 1 knockout in 5 ends in a comeback, 35 of 100 of those win the round, and rounds get about a second longer.
