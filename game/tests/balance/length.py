"""python3 length.py <files of run.gd -- matches>: how long a match lasts if it is played to 3, 4 or 5 points, how many upgrades people get to use, and
whether whoever is behind can still win. A match to 3 is the first part of one to 5, so one set of matches answers for all of them.

Minutes are a guess for people, from two sides: "quick" fights like bots and needs 12 seconds for each card table (picking and looking at what the others took),
"slow" fights twice as long and needs 30. Countdowns and replays are the game's own."""
import collections, json, statistics as st, sys
from odds import odds

groups = collections.defaultdict(list)
for f in sys.argv[1:]:
    for l in open(f):
        try:
            m = json.loads(l)
        except ValueError:  # the last line of a run that was stopped
            continue
        if max(x[0] for x in m["rounds"][-1]["score"]) >= m["target"]:
            groups[m["mode"], m["players"]].append(m)
mid = lambda x: st.median(x) if x else 0
tenth = lambda x: sorted(x)[int(.9 * len(x))]
for (mode, n), ms in sorted(groups.items()):
    print(f"\n{mode}, {n} {'sides' if '2v2' in mode else 'players'}, {len(ms)} matches")
    print("  first to   rounds (1 in 10 over)   card tables   minutes, quick to slow (1 in 10 over)   upgrades each   have a fusion   match point after   last round decides for two   the last halfway win (by chance)")
    for goal in (2, 3, 4, 5):
        R, T, Q, S, U, F, P, D, B = [], [], [], [], [], [], [], [], []
        for m in ms:
            quick = slow = 3.2
            need = m.get("need", 2)  # round wins for a point
            tables = 0
            point = None
            last = False
            half = None
            before = [[0, 0]] * n
            for i, r in enumerate(m["rounds"]):
                last = sum(x[0] == goal - 1 and x[1] == need - 1 for x in before) >= 2
                quick += r["len"]; slow += 2 * r["len"]
                pts = [x[0] for x in r["score"]]
                scored = any(x[1] >= need for x in r["score"]) or i and pts != [x[0] for x in m["rounds"][i - 1]["score"]]
                before = [[x[0], 0 if scored else x[1]] for x in r["score"]]
                if max(pts) >= goal:
                    quick += 5.2; slow += 5.2
                    break
                if scored:
                    tables += 1
                    quick += 3.9 + 12 + 2.6; slow += 3.9 + 30 + 2.6
                    if half is None and max(pts) * 2 >= goal:
                        low = min(pts)
                        half = [k for k in range(n) if pts[k] == low] if low < max(pts) else []
                        order = sorted(pts)  # the last ones first
                        chance = sum(odds(tuple((p, 0) for p in order), need, goal)[:len(half)])
                    if point is None and max(pts) == goal - 1:
                        point = i + 1
                else:
                    quick += 1.7 + 1.6; slow += 1.7 + 1.6
            if max(pts) < goal:  # nobody got that far
                continue
            champ = pts.index(max(pts))
            R.append(i + 1); T.append(tables); Q.append(quick / 60); S.append(slow / 60)
            U.append(st.mean(len(d) for d in r["decks"])); F.append(st.mean(bool(x) for x in r["fused"]))
            P.append((point or i + 1) / (i + 1)); D.append(last)  # no match point if a double point skipped it
            if half:
                B.append((champ in half, chance))
        k = len(R)
        if not k:
            continue
        print(f"  {goal:8d}   {mid(R):6.0f} ({tenth(R)}) {mid(T):19.0f} {mid(Q):19.0f} to {mid(S):.0f} ({tenth(Q):.0f} to {tenth(S):.0f}) {st.mean(U):21.1f} {100 * st.mean(F):14.0f}% {100 * mid(P):18.0f}%"
              f" {100 * sum(D) / k:28.0f}% {100 * sum(b[0] for b in B) / max(1, len(B)):26.0f}% ({100 * sum(b[1] for b in B) / max(1, len(B)):.0f}%)")
