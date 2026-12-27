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
- `focus`: a finished fusion, or three copies of a card, against as many random cards. FOCUS="Pinball,Hat x3" tests only those.
- `drafts`: how many copies and fusions a player has after 4 to 10 picks. Five seconds are plenty. Compare before and after adding cards.
- `rounds` with a mode gives card scores for that mode. PLAYERS=3 plays only three-player rounds.
- `matches` also estimates how long a match lasts when played to 3, 4 or 5 points.

`spots.gd` tries three-player starting spots on a map without editing it.
