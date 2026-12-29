"""python3 builds.py <files of run.gd -- dice or matches>: what people hold when a match ends, and how many rounds they got to play with it."""
import collections, json, re, statistics as st, sys
from pathlib import Path

src = (Path(__file__).parent / "../../scripts/cards.gd").read_text()
CLASS = set(re.findall(r'"id": "(\w+)"[^\n]*"becomes"', src))
BEST = set(re.findall(r'"id": "(\w+)"[^\n]*"master": true', src))
groups = collections.defaultdict(list)
for f in sys.argv[1:]:
    for l in open(f):
        try:
            m = json.loads(l)
        except ValueError:  # the last line of a run that was stopped
            continue
        groups[m["mode"], m["players"], m["target"]].append(m)
share = lambda x: 100 * st.mean(x)
print("mode, players, points: matches   rounds   upgrades each, of whoever has most   tanks with a class, a fusion, a masterpiece   matches with a fusion, a masterpiece   rounds each of them lasts")
for key, ms in sorted(groups.items()):
    end = [m["rounds"][-1] for m in ms]
    decks = [d for r in end for d in r["decks"]]
    fused = [x for r in end for x in r["fused"]]
    has = lambda d, what: any(c in what for c in d)
    best = [sum(any(has(d, BEST) for d in r["decks"]) for r in m["rounds"]) for m in ms]
    fuse = [sum(any(r["fused"]) for r in m["rounds"]) for m in ms]
    print(f"{key[0]}, {key[1]}, to {key[2]}: {len(ms)}   {st.median(len(m['rounds']) for m in ms):.0f}   {st.mean(map(len, decks)):.1f}, {st.mean(max(map(len, r['decks'])) for r in end):.1f}"
          f"   {share([has(d, CLASS) for d in decks]):.0f}%, {share([bool(x) for x in fused]):.0f}%, {share([has(d, BEST) for d in decks]):.0f}%"
          f"   {share([x > 0 for x in fuse]):.0f}%, {share([x > 0 for x in best]):.0f}%   {st.mean([x for x in fuse if x] or [0]):.0f}, {st.mean([x for x in best if x] or [0]):.0f}")
