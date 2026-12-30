"""What makes a solo fight hard, and where whole runs end. See README.md.
python3 trip_report.py runs <files>      where adventures end and how many are finished
python3 trip_report.py fights <files>    what helps in a fight against a side: cards, treasures, health and so on"""
import json, sys
from collections import Counter
import numpy as np

LEVELS = ["Easy", "Normal", "Hard"]


def read(files):
    rows = []
    for f in files:
        for line in open(f):
            try:
                rows.append(json.loads(line))
            except ValueError:  # the last line of a run that was stopped
                pass
    return rows


def features(level, cards, foes):
    """What a fight looks like, as numbers. Health and damage count as doublings."""
    big = [f for f in foes if f.get("big")]
    small = [f for f in foes if not f.get("big")]
    lead = foes[0]
    log = lambda v: float(np.log2(max(v, 0.05)))
    return [1.0, level == 1, level == 2, lead["level"] == 1, lead["level"] == 2, cards / 5.0, lead["cards"] / 5.0,
            log(lead["dmg"]), len(small) == 2, len(small) == 3, log(small[0]["hp"]) if small else 0.0,
            float(bool(big)), log(big[0]["hp"]) if big else 0.0, float(bool(big)) * len(small)]


NAMES = ["start", "player Normal", "player Hard", "foes Normal", "foes Hard", "5 more cards", "5 more foe cards", "foe damage x2", "2 foes", "3 foes",
         "small foe health x2", "a boss", "boss health x2", "a helper with the boss"]


def learn(rows, extra=()):
    """`extra` are treasures ("finds") and maps to judge too, one column each."""
    x = np.array([features(r["level"], r["cards"], r["foes"]) + [e in r.get("finds", []) or e == r["map"] for e in extra] for r in rows], float)
    y = np.array([r["won"] for r in rows], float)
    w = np.zeros(x.shape[1])
    for _ in range(40):  # logistic regression, with a little pull toward zero
        p = 1 / (1 + np.exp(-x @ w))
        h = (x * (p * (1 - p))[:, None]).T @ x + 0.5 * np.eye(len(w))
        w += np.linalg.solve(h, x.T @ (y - p) - 0.5 * w)
    p = 1 / (1 + np.exp(-x @ w))
    return w, np.sqrt(np.diag(np.linalg.inv(h))), p, y


def fights(files):
    rows = read(files)
    seen = Counter(e for r in rows for e in set(r.get("finds", [])) | {r["map"]})
    extra = [e for e, n in seen.most_common() if n >= 40 and (isinstance(e, str) or e > 30)]
    w, err, p, y = learn(rows, extra)
    print(f"{len(rows)} fights, player won {100 * y.mean():.0f}%, stuck {sum(r['stuck'] for r in rows)}")
    print("Points are log odds: +0.7 doubles the odds of winning, -0.7 halves them.")
    for n, v, e in sorted(zip(NAMES + [f"map {e}" if isinstance(e, int) else e for e in extra], w, err), key=lambda t: (t[0] in NAMES, str(t[0]).startswith("map"), -t[1])):
        print(f"  {n:24s} {v:+5.2f}  (margin {2 * e:.2f})")
    print("How well that fits (expected against what happened):")
    for lo in np.arange(0, 1, 0.2):
        at = (p >= lo) & (p < lo + 0.2)
        if at.sum() > 5:
            print(f"  {100 * p[at].mean():3.0f}% expected, {100 * y[at].mean():3.0f}% won, {at.sum()} fights")


def runs(files):
    rows = read(files)
    for level, player in sorted({(r["level"], r["player"]) for r in rows}):
        mine = [r for r in rows if (r["level"], r["player"]) == (level, player)]
        n = len(mine)
        done = np.mean([r["over"] == -1 for r in mine])
        print(f"\n{LEVELS[level]} adventure, {LEVELS[player]} bot as the player: {n} runs, {100 * done:.0f}% finished (margin {200 * np.sqrt(max(done * (1 - done), 0.25 / n) / n):.0f}), "
              f"{np.mean([r['minutes'] for r in mine]):.1f} minutes of fighting, {np.mean([len(r['battles']) if r['over'] < 0 else r['over'] + 1 for r in mine]):.0f} battles")
        ends = Counter(r["battles"][r["over"]]["chapter"] for r in mine if r["over"] >= 0)
        print("  over in chapter:  " + "  ".join(f"{c + 1}: {100 * ends[c] / n:.0f}%" for c in range(5)))
        battles = [b for r in mine for b in r["battles"]]
        for stop in ["fight", "contest", "tough", "boss"]:
            at = [[b for b in battles if b["chapter"] == c and b["stop"] == stop and b["tries"] == 0] for c in range(5)]
            print(f"  {stop:6s} won first time: " + " ".join(f"{100 * np.mean([b['won'] for b in x]):4.0f}%" if x else "    -" for x in at)
                  + "   health left " + " ".join(f"{100 * np.mean([b['left'] for b in x if b['won']] or [0]):3.0f}" if x else "  -" for x in at)
                  + "   seconds " + " ".join(f"{np.median([b['len'] for b in x]):3.0f}" if x else "  -" for x in at))
        bosses = Counter((b["chapter"], b["foes"][0]) for b in battles if b["stop"] == "boss")
        for (c, name), many in sorted(bosses.items()):
            x = [b for b in battles if b["stop"] == "boss" and (b["chapter"], b["foes"][0]) == (c, name) and b["tries"] == 0]
            if x:
                print(f"  chapter {c + 1} {name:20s} won first time {100 * np.mean([b['won'] for b in x]):3.0f}% of {len(x):3d}, {np.median([b['len'] for b in x]):.0f} s")
        crowds = {(k, b["chapter"]): [] for b in battles for k in (1, 2, 3)}
        for b in battles:
            if b["stop"] == "fight" and b["tries"] == 0:
                crowds[(len(b["foes"]), b["chapter"])].append(b["won"])
        for k in (1, 2, 3):
            print(f"  fight against {k}:       " + " ".join(f"{100 * np.mean(crowds[(k, c)]):4.0f}%" if len(crowds.get((k, c), [])) > 4 else "    -" for c in range(5)))
        print(f"  stuck {sum(b.get('stuck', False) for b in battles)}, broken off {sum(r['over'] == -2 for r in mine)}")


def bare(files):
    """Runs played with BARE=1: what a boss's upgrades are worth to it."""
    bosses = [b for f in files for line in open(f) for b in json.loads(line)["battles"] if b["stop"] == "boss"]
    for c in range(5):
        for has in [False, True]:
            won = [b["won"] for b in bosses if b["chapter"] == c and bool(b["has"]) == has]
            if won:
                print(f"chapter {c + 1}, boss {'with' if has else 'without'} upgrades: the player wins {100 * np.mean(won):.0f}% of {len(won)} (margin {100 / len(won) ** 0.5:.0f})")


if __name__ == "__main__":
    {"runs": runs, "fights": fights, "bare": bare}[sys.argv[1]](sys.argv[2:])
