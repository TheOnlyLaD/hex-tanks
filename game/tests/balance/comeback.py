"""python3 comeback.py <files of run.gd -- matches>: does whoever is behind still have a chance, and how often is there a deciding round?
Every number is compared with the same score in a match where each round goes to anybody by chance, so what is left is what the cards do:
above chance for the one in front means that points make you stronger, below means that the upgrades of the others catch up."""
import functools, json, random, sys, collections

NEED = {"Free for all": 2, "2v2 teams": 2}
random.seed(1)


@functools.lru_cache(None)
def odds(score, need, target):
    """How often each one wins from here if every round is a coin flip. The order of `score` doesn't matter to it."""
    won = [0] * len(score)
    for _ in range(3000):
        s = [list(x) for x in score]
        while True:
            i = random.randrange(len(s))
            s[i][1] += 1
            if s[i][1] >= need:
                s[i][0] += 1
                for x in s:
                    x[1] = 0
                if s[i][0] >= target:
                    break
        won[i] += 1
    return [w / 3000 for w in won]


groups = collections.defaultdict(list)
for f in sys.argv[1:]:
    for l in open(f):
        m = json.loads(l)
        if max(x[0] for x in m["rounds"][-1]["score"]) >= m["target"]:
            groups[m["mode"], m["players"]].append(m)
margin = lambda p, n: 200 * (p * (1 - p) / max(1, n)) ** .5
for (mode, n), ms in sorted(groups.items()):
    need = NEED.get(mode, 1)
    T = ms[0]["target"]
    even = point = decide = 0
    close = []
    at = collections.defaultdict(lambda: [0, 0, 0, 0, 0])  # leader's points: seen, leader won, by chance, last won, by chance
    gap = collections.defaultdict(lambda: [0, 0, 0])
    for m in ms:
        champ = m["rounds"][-1]["win"]
        seen = set()
        both = last = False
        before = [[0, 0]] * n
        for r in m["rounds"]:
            ready = sum(x[0] == T - 1 for x in before)
            both |= ready >= 2
            last |= sum(x[0] == T - 1 and x[1] == need - 1 for x in before) >= 2
            before = r["score"]
            pts = [x[0] for x in before]
            top = max(pts)
            if r["win"] < 0 or top in seen or not 0 < top < T or any(x[1] for x in before):
                continue
            seen.add(top)
            lead, low = pts.index(top), pts.index(min(pts))
            if lead == low:
                continue
            order = sorted(range(n), key=lambda i: pts[i])
            by = odds(tuple((pts[i], 0) for i in order), need, T)
            chance = {i: by[k] for k, i in enumerate(order)}
            a = at[top]
            a[0] += 1; a[1] += champ == lead; a[2] += chance[lead]; a[3] += champ == low; a[4] += chance[low]
            for i in range(n):
                if i != lead:
                    g = gap[top - pts[i]]
                    g[0] += 1; g[1] += champ == i; g[2] += chance[i]
        point += both
        decide += last
        close.append(T - sorted(x[0] for x in m["rounds"][-1]["score"])[-2])
    k = len(ms)
    print(f"\n{mode}, {n} {'sides' if '2v2' in mode else 'players'}, {k} matches, first to {T}")
    print(f"  two or more at match point: {100 * point / k:.0f}% (+-{margin(point / k, k):.0f});  the last round decides for two or more: {100 * decide / k:.0f}% (+-{margin(decide / k, k):.0f});"
          f"  ends one point apart {100 * close.count(1) / k:.0f}%, four or more {100 * sum(c >= 4 for c in close) / k:.0f}%")
    print("  when somebody first has   matches   they win the match (by chance)   the last one wins it (by chance)")
    for top, a in sorted(at.items()):
        print(f"    {top} points {a[0]:19d} {100 * a[1] / a[0]:15.0f}% ({100 * a[2] / a[0]:.0f}%) +-{margin(a[1] / a[0], a[0]):.0f} {100 * a[3] / a[0]:21.0f}% ({100 * a[4] / a[0]:.0f}%) +-{margin(a[3] / a[0], a[0]):.0f}")
    print("  behind the first by   " + "   ".join(f"{g}: {100 * v[1] / v[0]:.0f}% ({100 * v[2] / v[0]:.0f}%) of {v[0]}" for g, v in sorted(gap.items())))
    L = [[r["len"] for m in ms for r in m["rounds"][a:b]] for a, b in ((0, 4), (4, 8), (8, 12), (12, 99))]
    print("  a round takes in the middle: " + ", ".join(f"rounds {w} {sorted(x)[len(x) // 2]:.1f} s" for w, x in zip(("1-4", "5-8", "9-12", "13+"), L) if x))
