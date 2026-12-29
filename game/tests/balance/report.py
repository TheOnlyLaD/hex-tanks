#!/usr/bin/env python3
"""Reads the output of run.gd. Usage: report.py rounds|matches|starters|ladder|focus|drafts <files...>
or report.py compare "hard=out/h*.jsonl" "normal=out/n*.jsonl" ... to see the scores of several sets of rounds side by side.

"lift" is how much one card raises the odds of winning a round, everything else being equal, shown
as the win chance in an otherwise even duel (50 = does nothing). +- is two standard errors.
A fusion's lift is the bonus on top of its two cards."""
import glob, json, re, statistics as st, sys
from pathlib import Path
import numpy as np

mode, files = sys.argv[1], sys.argv[2:]
read = lambda files: [json.loads(l) for f in files for l in open(f) if l.strip()]
rows = [] if mode == "compare" else read(files)
src = (Path(__file__).parent / "../../scripts/cards.gd").read_text()
tier = dict(re.findall(r'"id": "(\w+)", "kind": "\w+", "tier": "(\w+)"', src))
pairs = {n: (a, b) for a, b, n in re.findall(r'"need": \["(\w+)", "(\w+)"\], "name": "([^"]+)"', src)}
goals = {n: int(k) for n, k in re.findall(r'"name": "([^"]+)".*"need": (\d)', (Path(__file__).parent / "../../scripts/modes.gd").read_text())}
pc = lambda b: 100 / (1 + np.exp(-b))


def fit(rows, extra=None):
    """Conditional logit: which tank wins, given what each one carries."""
    names, data = {}, []
    ix = lambda n: names.setdefault(n, len(names))
    for r in rows:
        if r["win"] < 0:
            continue
        tanks = []
        for slot, (deck, fused) in enumerate(zip(r["decks"], r["fused"])):
            f = {}
            for c in deck + ["* " + x for x in fused] + ([f"seat {len(r['decks'])}p #{slot + 1}"] if slot and "sides" not in r else []):
                f[ix(c)] = f.get(ix(c), 0) + 1
            if extra:
                for n in extra(r, deck, fused):
                    f[ix(n)] = f.get(ix(n), 0) + 1
            tanks.append(f)
        if "sides" in r:  # teammates add up; whoever outlived the other side won
            both = [{}, {}]
            for f, side in zip(tanks, r["sides"]):
                for a, v in f.items():
                    both[side][a] = both[side].get(a, 0) + v
            data.append((both, r["sides"][r["win"]]))
            continue
        data.append((tanks, r["win"]))
    k = len(names)
    X = np.zeros((len(data), 4, k)); M = np.full((len(data), 4), -1e9); w = np.array([d[1] for d in data])
    for i, (tanks, _) in enumerate(data):
        for j, f in enumerate(tanks):
            M[i, j] = 0
            for a, v in f.items():
                X[i, j, a] = v
    b = np.zeros(k)
    for _ in range(12):
        u = X @ b + M
        p = np.exp(u - u.max(1, keepdims=True)); p /= p.sum(1, keepdims=True)
        mean = np.einsum("ij,ijk->ik", p, X)
        g = (X[np.arange(len(w)), w] - mean).sum(0) - 0.5 * b
        H = np.einsum("ij,ijk,ijl->kl", p, X, X, optimize=True) - mean.T @ mean + 0.5 * np.eye(k)
        b = b + np.linalg.solve(H, g)
    fit.names, fit.cov = names, np.linalg.inv(H)  # for whoever compares a few cards with each other
    se = np.sqrt(np.diag(fit.cov))
    return {n: (b[i], se[i]) for n, i in names.items()}


def pair_scores(est):
    """Both cards of each fusion plus its bonus."""
    return {x: est[a][0] + est[b][0] + est["* " + x][0] for x, (a, b) in pairs.items() if "* " + x in est}


def share(a, b):
    return 100 * a / max(1, b)


if mode == "rounds":
    est = fit(rows)
    print(f"{len(rows)} rounds, stuck {sum(r['stuck'] for r in rows)}")
    for title, test in [("CARDS", lambda n: n[0] not in "*" and not n.startswith("seat")), ("FUSIONS (bonus)", lambda n: n[0] == "*"), ("SEATS", lambda n: n.startswith("seat"))]:
        print("\n" + title)
        for n, (b, s) in sorted(est.items(), key=lambda x: -x[1][0]):
            if test(n):
                print(f"  {n:22s} {pc(b):5.1f}  +-{50 * s:4.1f}  {tier.get(n, '')}")
    print("\nPAIRS: both cards plus the fusion, against two cards that do nothing")
    for x, b in sorted(pair_scores(est).items(), key=lambda x: -x[1]):
        print(f"  {x:16s} {pc(b):5.1f}  {' + '.join(pairs[x])}")
    score = lambda r: [sum(est[c][0] for c in d) + sum(est["* " + x][0] for x in f) for d, f in zip(r["decks"], r["fused"])]
    def better(rs):
        hit = n = 0
        for r in rs:
            u = score(r)
            if r["win"] >= 0 and max(u) - sorted(u)[-2] > 0.4: n += 1; hit += u[r["win"]] == max(u)
        return share(hit, n)
    print("\nRULES                n   median s  p90 s  draw%  killed by world%  self%  best build wins%")
    ids = sorted({x for r in rows for x in r["rules"]})
    for name in ["(none)"] + ids:
        rs = [r for r in rows if (name in r["rules"] if name != "(none)" else not r["rules"])]
        if not rs: continue
        L = sorted(r["len"] for r in rs); W = [x for r in rs for x in r["why"]]
        print(f"  {name:14s} {len(rs):6d} {st.median(L):8.1f} {L[int(len(L) * .9)]:7.1f} {share(sum(r['win'] < 0 for r in rs), len(rs)):6.1f} {share(W.count('world'), len(W)):12.1f} {share(W.count('self'), len(W)):10.1f} {better(rs):10.0f}")
    print("\nPLAYERS / RULE COUNT: median s, draw%")
    for n in sorted({len(r["decks"]) for r in rows}):
        for k in range(4):
            rs = [r for r in rows if len(r["decks"]) == n and len(r["rules"]) == k]
            if not rs: continue
            print(f"  {n}p {k} rules: {st.median(r['len'] for r in rs):5.1f}s {share(sum(r['win'] < 0 for r in rs), len(rs)):5.1f}%", end="")
        print()
elif mode == "compare":
    sets = [x.split("=", 1) for x in files]
    ests = [fit(read(glob.glob(g))) for _, g in sets]
    print(" " * 24 + "".join(f"{n:>11s}" for n, _ in sets) + f"{'average':>11s}   (+- is the average margin)")
    for title, table in [("CARDS", [{n: v[0] for n, v in e.items() if n in tier} for e in ests]), ("PAIRS", [pair_scores(e) for e in ests])]:
        print(title)
        mean = {n: st.mean(t[n] for t in table) for n in set.intersection(*map(set, table))}
        for n in sorted(mean, key=lambda n: -mean[n]):
            print(f"  {n:22s}" + "".join(f"{pc(t[n]):11.1f}" for t in table) + f"{pc(mean[n]):11.1f}  " + (f"+-{50 * st.mean(e[n][1] for e in ests):.1f}  {tier[n]}" if n in tier else " + ".join(pairs[n])))
elif mode == "focus":
    print("wins against someone with as many random cards and no fusion (50 = no better, or what is even with more tanks)")
    by = {}
    for r in rows:
        n = len(r["decks"])
        if r["win"] >= 0: by.setdefault(r["focus"] + (f", {n} tanks, even is {100 / n:.0f}" if n > 2 and "sides" not in r else ""), []).append(r)
    for n, rs in sorted(by.items(), key=lambda x: -sum(r["win"] == 0 for r in x[1]) / len(x[1])):
        p = sum(r["win"] == 0 for r in rs) / len(rs)
        print(f"  {n:22s} {100 * p:4.0f}  +-{200 * (p * (1 - p) / len(rs)) ** .5:3.0f}  median {st.median(r['len'] for r in rs):4.1f}s  of {len(rs)}")
elif mode == "starters":
    print("starter: how often it wins a duel against an average one")
    parts = [("all", rows)] + [(f"{n} tanks", [r for r in rows if len(r["decks"]) == n]) for n in (2, 3, 4)] + [("no other cards", [r for r in rows if r["spare"] == 0]), ("3 or 4 others", [r for r in rows if r["spare"] > 2])]
    for title, rs in parts:
        rs = [r for r in rs if r["win"] >= 0]
        if len(rs) < 30: continue
        est = {n: v for n, v in fit(rs).items() if not n.startswith("seat")}
        mean, own = st.mean(v[0] for v in est.values()), [fit.names[n] for n in est]
        cov = fit.cov[np.ix_(own, own)]
        part = np.eye(len(own)) - 1 / len(own)  # everybody has a starter, so only the differences between them are known
        est = {n: (v[0], np.sqrt((part @ cov @ part)[i, i])) for i, (n, v) in enumerate(est.items())}
        print(f"{title}, {len(rs)} rounds, median {st.median(r['len'] for r in rs):.1f} s:  " + "  ".join(f"{n} {pc(b - mean):.0f}+-{49 * s:.0f}" for n, (b, s) in sorted(est.items(), key=lambda x: -x[1][0])))
elif mode == "drafts":
    print(f"{len(rows)} players who picked ten upgrades\npicks   second and third copies   have a card three times   fusions   have a fusion   cards of their class   have the masterpiece")
    for i in range(2, 10):
        a = [r["after"][i] for r in rows]
        print(f"{i + 1:5d} {st.mean(x[0] for x in a):26.2f} {share(sum(x[2] >= 3 for x in a), len(a)):24.0f}% {st.mean(x[1] for x in a):9.2f} {share(sum(x[1] > 0 for x in a), len(a)):14.0f}% {st.mean(x[3] for x in a):22.2f} {share(sum(x[4] for x in a), len(a)):21.0f}%")
elif mode == "ladder":
    print("cards  beats a bare tank   health  damage/s on paper  damage/s dealt  round s  fusions   (last three: both tanks equally far along)")
    for k in sorted({r["k"] for r in rows}):
        a = [r for r in rows if r["k"] == k and not r["even"] and r["win"] >= 0]; e = [r for r in rows if r["k"] == k and r["even"]]
        w = share(sum(r["win"] == 0 for r in a), len(a)); al = [r for r in rows if r["k"] == k]
        print(f"{k:4d} {w:12.0f}% of {len(a):<5d} {st.mean(r['hp'] for r in al):7.0f} {st.mean(r['dps'] for r in al):12.0f} {sum(r['dealt'] for r in e) / sum(r['len'] for r in e) / 2:18.1f} {st.median(r['len'] for r in e):13.1f} {st.mean(len(r['fused'][0]) for r in al):8.2f}")
else:
    for mode, n in sorted({(m["mode"], m["players"]) for m in rows}):
        ms = [m for m in rows if m["players"] == n and m["mode"] == mode]
        if not ms: continue
        rn = [len(m["rounds"]) for m in ms]; secs = [sum(r["len"] for r in m["rounds"]) for m in ms]
        lead = back = streak = after = shut = lead3 = back3 = 0
        for m in ms:
            wins = [r["win"] for r in m["rounds"]]; champ = wins[-1]
            score = [0] * n; first2 = first3 = None
            for i, w in enumerate(wins):
                if w >= 0:
                    score[w] += 1
                    if first2 is None and score[w] == 2: first2 = (w, max(s for j, s in enumerate(score) if j != w))
                    if first3 is None and score[w] == 4: first3 = (w, score[:])
                if i + 1 < len(wins) and w >= 0 and wins[i + 1] >= 0:
                    after += 1; streak += wins[i + 1] == w
            lead += 1; back += first2[0] != champ
            lead3 += 1; back3 += first3[0] != champ
            shut += any(s == 0 for s in score)
        need = goals[mode]  # round wins to a point
        for goal in (3, 4, 5):
            N, T, U, lost = [], [], [], [0, 0]
            for m in ms:
                first = {}; pts = [0] * n; half = [0] * n; took = up = 0
                for i, r in enumerate(m["rounds"]):
                    took += r["len"] + 1.6
                    if r["win"] < 0:
                        took += 1.7; continue
                    half[r["win"]] += 1
                    if half[r["win"]] < need:
                        took += 1.7; continue
                    pts[r["win"]] += 1; half = [0] * n
                    first.setdefault(pts[r["win"]], r["win"])
                    if max(pts) >= goal: break
                    took += 3.9 + 2.4 + 10; up += 1  # replay, reveal, and ten seconds to pick
                lost[0] += first.get(2) != r["win"]; lost[1] += first.get(goal - 1) != r["win"]
                N.append(i + 1); T.append(took / 60); U.append(up)
            T.sort()
            print(f"   first to {goal}: rounds median {st.median(N):.0f}, drafts {st.median(U):.0f}, about {st.median(T):.1f} min with menus (longest tenth over {T[int(.9 * len(T))]:.0f}) at bot speed; {st.median(T) + st.median(N) * st.median(r['len'] for m in ms for r in m['rounds']) / 60:.1f} min if people take twice as long to fight; the first to 2 points loses {share(lost[0], len(ms)):.0f}%, the first to match point loses {share(lost[1], len(ms)):.0f}%")
        allr = [r for m in ms for r in m["rounds"]]
        print(f"{mode}, {n} {'sides' if '2v2' in mode else 'players'}, {len(ms)} matches: rounds median {st.median(rn)} p90 {sorted(rn)[int(.9 * len(rn))]} max {max(rn)}; fighting {st.median(secs) / 60:.1f} min")
        print(f"   last winner wins again {share(streak, after):.0f}% (even = {100 / n:.0f}%); someone ends on 0: {share(shut, len(ms)):.0f}%; draws {share(sum(r['win'] < 0 for r in allr), len(allr)):.0f}%")
        for a, b in ((0, 4), (4, 8), (8, 12), (12, 99)):
            rs = [r for m in ms for r in m["rounds"][a:b]]
            if rs: print(f"   rounds {a + 1}-{b}: median {st.median(r['len'] for r in rs):.1f}s, draws {share(sum(r['win'] < 0 for r in rs), len(rs)):.0f}%")
        if "2v2" in mode:
            print(f"   damage that hits a teammate {share(sum(r['friendly'] for r in allr), sum(r['dealt'] for r in allr)):.0f}%, killed by a teammate {share(sum(r['why'].count('mate') for r in allr), sum(len(r['why']) for r in allr)):.0f}%")
        if mode == "Chaos":
            f = [r for r in allr[:] if sum(len(x) > 0 for x in r["fused"]) == 1 and r["win"] >= 0]
            print(f"   rounds where exactly one player has a fusion: that player wins {share(sum(len(r['fused'][r['win']]) > 0 for r in f), len(f)):.0f}% of {len(f)}")
        if "Boss" in mode:
            for a, b in ((0, 1), (1, 5), (5, 9), (9, 99)):
                f = [r for m in ms for r in m["rounds"][a:b]]
                if f: print(f"   rounds {a + 1}-{b}: the boss wins {share(sum(r['win'] == r['boss'] for r in f), len(f)):.0f}% of {len(f)}, median {st.median(r['len'] for r in f):.1f}s")
            reign = []
            for m in ms:
                k = 0
                for r in m["rounds"]:
                    if r["win"] == r["boss"]: k += 1
                    else: reign.append(k); k = 0
                reign.append(k)
            print(f"   longest run of boss wins {max(reign)}; runs of 3 or more per match {sum(x >= 3 for x in reign) / len(ms):.2f}")
