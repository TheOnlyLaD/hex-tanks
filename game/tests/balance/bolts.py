"""How many bolts are in the air, early and late in matches, and which upgrades put them there: python3 bolts.py <files of matches or rounds>"""
import json, sys
from collections import Counter, defaultdict
import numpy as np

matches = [json.loads(l) for f in sys.argv[1:] for l in open(f)]
groups = defaultdict(list)
for m in matches:
    rs = m.get("rounds") if isinstance(m.get("rounds"), list) else [m]
    for r in rs:
        if r.get("air"):
            groups[len(r["decks"])].append(r)

print("tanks, upgrades each: rounds   bolts in the air on average, in the fullest second of half the rounds, of 1 round in 10   share of the time over 60, over 120")
for n, rs in sorted(groups.items()):
    for lo, hi in ((0, 2), (3, 4), (5, 6), (7, 9), (10, 99)):
        x = [r for r in rs if lo <= np.mean([len(d) for d in r["decks"]]) < hi + 1]
        if len(x) < 15:
            continue
        air = np.concatenate([r["air"] for r in x])
        top = [max(r["air"]) for r in x]
        print(f"{n}, {lo} to {hi if hi < 99 else 'more'}: {len(x)}   {air.mean():.0f}, {np.median(top):.0f}, {np.quantile(top, .9):.0f}   {100 * (air > 60).mean():.0f}%, {100 * (air > 120).mean():.0f}%")

# what multiplies how many a tank has in the air
Y, D = [], []
for rs in groups.values():
    for r in rs:
        for deck, fused, (sum_, times) in zip(r["decks"], r["fused"], r["own"]):
            if times > 8:
                Y.append(np.log(sum_ / times + 0.5)); D.append(Counter(deck + ["* " + f for f in fused]))
names = [k for k, v in Counter(c for d in D for c in d).items() if v >= 25]
X = np.array([[1.0] + [d.get(k, 0) for k in names] for d in D]); Y = np.array(Y)
R = np.eye(X.shape[1]) * 3; R[0, 0] = 0
H = np.linalg.inv(X.T @ X + R); b = H @ X.T @ Y
err = np.sqrt(np.diag(H) * np.var(Y - X @ b))
print(f"\na plain tank has {np.exp(b[0]) - 0.5:.1f} in the air. What each upgrade multiplies that by (margin), and in how many decks it was:")
for i in np.argsort(-b[1:])[:22]:
    print(f"  {names[i]:20s} x{np.exp(b[i + 1]):.2f} (+-{100 * 2 * err[i + 1]:.0f}%)  {sum(names[i] in d for d in D)}")
print("\nthe fullest rounds: bolts at most, average, upgrades of whoever had most of them")
every = [r for rs in groups.values() for r in rs]
for r in sorted(every, key=lambda r: -np.mean(r["air"]))[:12]:
    i = max(range(len(r["own"])), key=lambda i: r["own"][i][0])
    print(f"  {max(r['air'])}, {np.mean(r['air']):.0f}, {r['own'][i][0] / max(1, r['own'][i][1]):.0f} of them: {' '.join(r['decks'][i])} | {', '.join(r['fused'][i])} | rules {' '.join(r['rules'])}")
