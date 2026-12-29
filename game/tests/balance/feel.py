"""python3 feel.py <files of feel.gd>: how much each card or rule changes a round, the least noticeable first.
Every number is a difference in standard deviations of a round without it. "In all" adds them up, with what chance alone would give
taken off: below about 1.5 nobody would notice, above 4 a round is played differently."""
import json, sys, collections, statistics as st

rows = collections.defaultdict(list)
for f in sys.argv[1:]:
    for l in open(f):
        r = json.loads(l)
        rows[r["card"]].append(r["x"])
classes = {}
for f in sys.argv[1:]:
    for l in open(f):
        r = json.loads(l)
        if r["class"] != r["card"] and r["class"] in rows:
            classes[r["card"]] = r["class"]
out = []
for c, xs in rows.items():
    base = rows[classes.get(c, "")]
    if c == "" or len(xs) < 5:
        continue
    keys = {k for x in xs + base for k in x} - {"won", "foe seconds"}
    d = {}
    for k in keys:
        a, b = [x.get(k, 0) for x in xs if x.get(k, 0) != -1 or "bolt s" not in k], [x.get(k, 0) for x in base if x.get(k, 0) != -1 or "bolt s" not in k]
        if len(a) < 3 or len(b) < 3:
            continue
        sd = max(st.pstdev(b), .5 * st.pstdev(a), 1e-6)
        d[k] = max(-4, min(4, (st.mean(a) - st.mean(b)) / sd))
    chance = len(d) * (1 / len(xs) + 1 / len(base))
    out.append((max(0, sum(v * v for v in d.values()) - chance) ** .5, c, len(xs), st.mean(x["won"] for x in xs), sorted(d.items(), key=lambda x: -abs(x[1]))[:5]))
print("in all  card          rounds  wins   what changes most")
for v, c, n, w, top in sorted(out):
    print(f"{v:5.1f}  {c:12s} {n:5d}  {100 * w:4.0f}%   " + ", ".join(f"{k} {x:+.1f}" for k, x in top))
