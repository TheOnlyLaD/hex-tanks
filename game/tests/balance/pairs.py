"""Which upgrades are more than usual together with a starter: python3 pairs.py <files of `run.gd starters`>
Every upgrade gets a strength of its own, and so does each pair of a starter and an upgrade. Look at the top ones again with `focus`."""
import json, sys
from collections import Counter
import numpy as np

rows = [r for r in (json.loads(l) for f in sys.argv[1:] for l in open(f)) if r["win"] >= 0 and r["spare"]]
names, data = {}, []
for r in rows:
    tanks = []
    for i, deck in enumerate(r["all"]):
        own, rest = deck[0], set(deck[1:])
        f = {names.setdefault(k, len(names)) for k in [own] + list(rest) + [f"{own} + {c}" for c in rest] + ([f"seat {len(r['all'])} {i}"] if i else [])}
        tanks.append(sorted(f))
    data.append((tanks, r["win"]))
k = len(names)
pair = np.array([" + " in n for n in names])
pull = np.where(pair, 3.0, 0.7)  # pairs are few, so they have to show it clearly
seen = Counter(a for tanks, _ in data for f in tanks for a in f)
b = np.zeros(k)
for _ in range(8):
    g, H = -pull * b, np.diag(pull)
    for tanks, w in data:
        u = np.array([b[f].sum() for f in tanks]); p = np.exp(u - u.max()); p /= p.sum()
        mean = Counter()
        for q, f in zip(p, tanks):
            for a in f:
                mean[a] += q
        g[tanks[w]] += 1
        ks = np.array(list(mean)); m = np.array(list(mean.values()))
        g[ks] -= m
        for q, f in zip(p, tanks):
            H[np.ix_(f, f)] += q
        H[np.ix_(ks, ks)] -= np.outer(m, m)
    b += np.linalg.solve(H, g)
err = np.sqrt(np.diag(np.linalg.inv(H)))
word = list(names)
total = {}
for n, i in names.items():
    if " + " in n:
        a, c = n.split(" + ")
        total[n] = (b[names[a]] + b[names[c]] + b[i], b[i], err[i], seen[i])
print(f"{len(data)} rounds. Pair: how often it wins a duel against two average upgrades, how much of that is the pair itself (in margins), times seen")
mean = np.mean([v[0] for v in total.values()])
for n, (t, x, e, s) in sorted(total.items(), key=lambda v: -v[1][0])[:25]:
    print(f"  {n:22s} {100 / (1 + np.exp(mean - t)):3.0f}   {x / e:+.1f}   {s}")
