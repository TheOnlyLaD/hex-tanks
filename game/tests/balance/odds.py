"""How a match goes on from a score, for comeback.py and length.py."""
import functools, math, random


@functools.lru_cache(None)
def odds(score, need, target, pull=0.0):
    """How often each one wins from here if every round is a coin flip, or if every point makes you `pull` better."""
    won = [0] * len(score)
    for _ in range(3000):
        s = [list(x) for x in score]
        while True:
            i = random.choices(range(len(s)), [math.exp(pull * x[0]) for x in s])[0] if pull else random.randrange(len(s))
            s[i][1] += 1
            if s[i][1] >= need:
                s[i][0] += 1
                for x in s:
                    x[1] = 0
                if s[i][0] >= target:
                    break
        won[i] += 1
    return [w / 3000 for w in won]
