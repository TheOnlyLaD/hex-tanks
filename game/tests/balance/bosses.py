"""python3 bosses.py <files of `hunts`>: how a boss's chances change with its upgrades, and which ones do more on a boss than on the others."""
import json, sys
import numpy as np

rows = [json.loads(l) for f in sys.argv[1:] for l in open(f) if l.strip()]
rows = [r for r in rows if r["win"] >= 0]
for r in rows:
    r["n"] = len(r["decks"])
    r["won"] = r["win"] == r["boss"]
share = lambda rs: f"{100 * np.mean([r['won'] for r in rs]):3.0f}% +-{100 / max(1, len(rs)) ** .5:2.0f} of {len(rs)}" if rs else "-"
print(f"{len(rows)} rounds. The boss wins, by its upgrades (without the starter), and with as many as the others or fewer or more:")
for n in sorted({r["n"] for r in rows}):
    here = [r for r in rows if r["n"] == n]
    print(f"  {n} tanks: {share(here)}")
    for lo, hi in ((0, 1), (2, 3), (4, 5), (6, 8)):
        some = [r for r in here if lo <= r["k"] <= hi]
        print(f"    {lo}-{hi}: {share(some)}   fewer {share([r for r in some if r['k'] < r['h']])}   as many {share([r for r in some if r['k'] == r['h']])}   more {share([r for r in some if r['k'] > r['h']])}   {np.median([r['len'] for r in some]):.0f} s")
print("  by boss: " + "  ".join(f"{k} {share([r for r in rows if r['kind'] == k])}" for k in sorted({r["kind"] for r in rows})))


def fit(X, y, ridge):
    b = np.zeros(X.shape[1])
    for _ in range(30):
        p = 1 / (1 + np.exp(-X @ b))
        H = (X * (p * (1 - p))[:, None]).T @ X + np.diag(ridge)
        b += np.linalg.solve(H, X.T @ (y - p) - ridge * b)
    return b, np.sqrt(np.diag(np.linalg.inv(H)))


# Every upgrade, what it adds to the boss's chances when the boss has it, and what it takes when one of the others has it.
y = np.array([r["won"] for r in rows], float)
names = sorted({c for r in rows for d in r["decks"] for c in d}) + sorted({"* " + f for r in rows for d in r["fused"] for f in d})
at = {c: i for i, c in enumerate(names)}
own, foes = np.zeros((len(rows), len(names))), np.zeros((len(rows), len(names)))
for j, r in enumerate(rows):
    who = [i for i, d in enumerate(r["decks"])]
    for i in who:
        for c in r["decks"][i] + ["* " + f for f in r["fused"][i]]:
            (own if i == 0 else foes)[j, at[c]] += 1
base = np.array([[1, r["n"] == 4] for r in rows], float)
kinds = sorted({r["kind"] for r in rows})[1:]
base = np.hstack([base, np.array([[r["kind"] == k for k in kinds] for r in rows], float)])
size = lambda m: m[:, [i for i, c in enumerate(names) if c[0] != "*"]].sum(1, keepdims=True)
X = np.hstack([base, size(own), size(foes), own, foes])
ridge = np.r_[np.full(base.shape[1] + 2, 1e-3), np.full(2 * len(names), 4.0)]
b, e = fit(X, y, ridge)
o = base.shape[1]
pct = lambda v: 100 / (1 + np.exp(-v))
print(f"an average upgrade: the boss's own {pct(b[o]):.0f} (+-{50 * e[o]:.0f}), one of the others' {pct(-b[o + 1]):.0f} (+-{50 * e[o + 1]:.0f}). 50 does nothing")
seen = own.sum(0)
got = sorted(((pct(b[o] + b[o + 2 + i]), 50 * e[o + 2 + i], pct(-b[o + 1] - b[o + 2 + len(names) + i]), int(seen[i]), c) for i, c in enumerate(names) if seen[i] >= 12), reverse=True)
print("on a boss, on one of the others, how often the boss had it")
for v in got[:28] + [None] + got[-12:]:
    print("  ..." if v is None else f"  {v[4]:22s} {v[0]:3.0f} +-{v[1]:2.0f}   {v[2]:3.0f}   {v[3]}")
