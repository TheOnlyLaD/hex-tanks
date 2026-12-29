"""python3 mess.py <files of feel.gd -- pairs>: which two house rules are a mess together.
Four things make a round a mess: tanks don't go where they are steered ("off course", 1 = as far off as a tank can drive), too many bolts close by,
damage that no enemy dealt, and casts that don't hit. Each is counted in standard deviations between rules played by themselves,
only where it is worse than usual. "worse than alone" says how much of it comes from the two together: 0 is as bad as the worse one of them."""
import json, sys, collections, statistics as st

rows = collections.defaultdict(list)
for f in sys.argv[1:]:
    for l in open(f):
        r = json.loads(l)
        rows[r["card"]].append(r["x"])
KEYS = {"off course": 1, "bolts near": 1, "hurt by nobody": 1, "casts that hit": -1}
mean = lambda c, k: st.mean(x.get(k, 0) for x in rows[c])
alone = [c for c in rows if "+" not in c]
mid = {k: st.median(mean(c, k) for c in alone) for k in KEYS}
sd = {k: st.pstdev([mean(c, k) for c in alone]) for k in KEYS}
parts = lambda c: {k: max(0, s * (mean(c, k) - mid[k]) / sd[k]) for k, s in KEYS.items()}
mess = {c: sum(min(4, v) for v in parts(c).values()) for c in rows}


def line(c, more=""):
    L = sorted(x["seconds"] for x in rows[c])
    p = "  ".join(f"{mean(c, k):5.2f}" for k in KEYS)
    print(f"{mess[c]:5.1f} {more:>6s}  {c:18s} {len(L):4d}  {p}  {st.median(L):6.1f}s {L[int(len(L) * .9)]:6.1f}s {100 * mean(c, 'draw'):4.0f}%")


head = "  off course, bolts near, hurt by nobody, casts that hit; half of the rounds are longer than, one in ten, draws"
print("ONE RULE: mess, rounds," + head)
for c in sorted(alone, key=lambda c: -mess[c]):
    line(c)
print("\nTWO RULES: mess, worse than alone, rounds," + head)
both = [c for c in rows if "+" in c and all(p in rows for p in c.split("+"))]
for c in sorted(both, key=lambda c: -mess[c])[:60]:
    line(c, f"{mess[c] - max(mess[p] for p in c.split('+')):+.1f}")
