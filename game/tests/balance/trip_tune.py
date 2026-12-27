"""Looks for the damage in each line of Quest.STAGES that makes a battle as hard as WANT says. See README.md.
python3 trip_tune.py <godot> <empty folder> [rounds] [seconds in each]
Prints what to multiply the damage with. The Normal bot plays the Normal adventure. Health is for you to choose: it is how long a battle lasts."""
import json, math, os, subprocess, sys
import numpy as np

# How many % the player should win at the first try, for each chapter.
WANT = {"fight": [97, 89, 83, 78, 74], "tough": [90, 77, 69, 63, 58], "boss": [86, 72, 62, 55, 48]}
LOUDER = 1.2     # doubling the damage costs about this many log odds: trip_report.py fights
CORES = os.cpu_count()


def main(godot, folder, rounds=5, seconds=45):
    now = {k: [1.0] * len(v) for k, v in WANT.items()}
    seen = {k: [[] for _ in v] for k, v in WANT.items()}
    for r in range(rounds):
        json.dump({k: [[1.0, d] for d in v] for k, v in now.items()}, open(f"{folder}/try{r}.json", "w"))
        env = {**os.environ, "BOTS": "normal", "LEVEL": "1", "TRY": f"{folder}/try{r}.json"}
        jobs = [subprocess.Popen([godot, "--headless", "-s", "tests/balance/trip.gd", "--", "runs", str(seconds), f"{folder}/tune{r}_{i}.jsonl", str(r * 100 + i)],
                                 env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL) for i in range(CORES)]
        for j in jobs:
            j.wait()
        done = []
        for i in range(CORES):
            for line in open(f"{folder}/tune{r}_{i}.jsonl"):
                run = json.loads(line)
                done.append(run["over"] == -1)
                for b in run["battles"]:
                    if b["tries"] == 0:
                        seen[b["stop"]][b["chapter"]].append((b["won"], b["len"], math.log2(b["more"][1])))
        print(f"round {r + 1}: {len(done)} runs, {100 * np.mean(done):.0f}% finished", flush=True)
        for stop, chapters in WANT.items():
            for c, win in enumerate(chapters):
                x = np.array(seen[stop][c], float).reshape(-1, 3)
                ease = want = math.log(win / (100 - win))  # log odds of winning with the damage as it is in STAGES
                for _ in range(30):  # with a weak belief that it is already right, worth about four battles
                    p = 1 / (1 + np.exp(-(ease - LOUDER * x[:, 2])))
                    ease += (np.sum(x[:, 0] - p) - (ease - want)) / (np.sum(p * (1 - p)) + 1.0)
                now[stop][c] = round(2 ** min(1.5, max(-2.0, (ease - want) / LOUDER)), 2)
    for stop in WANT:
        print(f"{stop:6s} damage x " + " ".join(f"{d:.2f}" for d in now[stop]) + "   seconds " + " ".join(f"{np.median([b[1] for b in x]):.0f}" for x in seen[stop]))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], *map(int, sys.argv[3:5]))
