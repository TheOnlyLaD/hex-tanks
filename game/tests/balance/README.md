# Balance tests

Bots play thousands of rounds with random upgrades and rules, then a report shows how much each card helps.

1. Copy the project off the shared folder, run `godot --headless --import` once, and stay in the project folder.
2. `sh tests/balance/run.sh <godot> <output folder> [seconds] [basic]`. It takes about a minute longer than the seconds you give. 100 seconds gives about 3,000 to 4,000 rounds and needs 4 cores. `basic` uses the game's own bots.

The seed argument of run.gd can be followed by `basic`, `2v2`, `chaos` or `boss`. Needs Python 3 with numpy. New cards, rules and fusions are picked up by themselves.

How to read it: 50 means a card does nothing, and every number has a margin beside it (two standard errors).
Aim for cards at 52 to 70 and fusion pairs at 65 to 88. Fusion bonuses are on top of the two cards.
Bots only know how to use a card if `fighter_sim.gd` tells them (`_pref` is the distance they like), so a low score for a new
trick card can mean the bots are playing it badly.

Other things run.gd can do, each as `run.gd -- <what> <seconds> <output file> <seed> [mode]`, read with `report.py <what> <files>`:
- `ladder`: how strong a tank gets after 0 to 8 upgrades.
- `focus`: a finished fusion, or three copies of a card, against as many random cards. FOCUS="Pinball,Hat x3" tests only those.
- `rounds` with a mode gives card scores for that mode. PLAYERS=3 plays only three-player rounds.
- `matches` also estimates how long a match lasts when played to 3, 4 or 5 points.

`spots.gd` tries three-player starting spots on a map without editing it.
