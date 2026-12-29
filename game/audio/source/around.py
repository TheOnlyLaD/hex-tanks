"""What each kind of map sounds like when nobody is shooting: 24 second loops, quiet and without a tune. Run: python3 around.py OUT_DIR"""
import sys, os
import numpy as np
from dsp import SR, t_, curve, phase, osc, env, lp, hp, bp, sweep, bell, celesta, mix, formants, VOW, mtof
from music import Track
LONG = 24

class Place:
    """Things happen at random moments, but never two of a kind close together. Whatever rings past the end comes in again at the start."""
    def __init__(s, seed):
        s.r = np.random.default_rng(seed); s.t = Track(60, LONG // 4)  # one beat is one second
    def noise(s, d): return s.r.uniform(-1, 1, int(d * SR))
    def bed(s, make, g, pans=(-.7, .7)):
        """A steady sound, different left and right, joined to its own beginning over a second."""
        for p in pans:
            x = make(s.noise(LONG + 1)); k = SR; w = np.sqrt(np.linspace(0, 1, k)); y = x[:LONG * SR].copy(); y[:k] = y[:k] * w + x[LONG * SR:LONG * SR + k] * w[::-1]
            s.t.put("a", y, 0, g, p, 0)
    def now_and_then(s, n, make, g, send=.35, wide=.8):
        step = LONG / n
        for i in range(n): s.t.put("a", make(i), i * step + s.r.uniform(.1, .75) * step, g * s.r.uniform(.6, 1), s.r.uniform(-wide, wide), send)
    def breath(s, n, lo, hi):
        """Slow swells that end where they began."""
        t = np.arange(n) / SR; x = sum(np.sin(2 * np.pi * k * t / LONG + s.r.uniform(0, 6.28)) / k ** .5 for k in (1, 2, 3, 5)); x = (x - x.min()) / np.ptp(x); return lo + (hi - lo) * x
    def out(s, room=1.4): return s.t.render(room, 4500)["a"]

def garden():
    P = Place(1); r = P.r
    P.bed(lambda n: bp(n, 300, 1800, 1) * P.breath(len(n), .25, 1), .05)                       # leaves
    def bird(i):
        kind = i % 3; f = r.uniform(2300, 3600)
        if kind == 0: return mix(*[(.13 * k, np.sin(phase(curve(.09, (0, f * 1.25), (1, f * .8)))) * env(.09, .008, None, .03), 1) for k in range(r.integers(3, 6))])
        if kind == 1: d = .5; return np.sin(phase(np.full(int(d * SR), f) * (1 + .09 * np.sin(2 * np.pi * 17 * t_(d))))) * env(d, .05, None, .2)
        return mix((0, np.sin(phase(curve(.2, (0, f), (1, f * 1.12)))) * env(.2, .02, None, .08), 1), (.28, np.sin(phase(curve(.34, (0, f * .84), (1, f * .8)))) * env(.34, .02, None, .15), 1))
    P.now_and_then(13, bird, .05, .7)
    def bee(i): d = 2.2; return lp(osc(curve(d, (0, 165), (.5, 215), (1, 150)) * (1 + .02 * np.sin(2 * np.pi * 7 * t_(d))), "saw", 14), 1300) * np.hanning(int(d * SR)) ** 1.5
    P.now_and_then(2, bee, .06, .1); return P.out(2.0)

def kitchen():
    P = Place(2); r = P.r; t = np.arange(LONG * SR) / SR
    P.t.put("a", sum(np.sin(2 * np.pi * 50 * k * t + k) / k ** 1.3 for k in (1, 2, 3, 4, 6)) * P.breath(len(t), .7, 1), 0, .012, -.5, 0)   # the fridge
    P.bed(lambda n: bp(n, 200, 900, 1), .012)
    P.now_and_then(9, lambda i: np.sin(phase(curve(.09, (0, 900 + 90 * (i % 3)), (.3, 760), (1, 1500)))) * env(.09, .002, .025), .09, .5, .2)   # the tap
    P.now_and_then(4, lambda i: mix(*[(.05 * k * r.uniform(.6, 1.4), bell(r.uniform(1400, 2600), .4, .06), r.uniform(.4, 1)) for k in range(3)]), .035, .6)   # spoons
    for k in range(LONG): P.t.put("a", bp(P.noise(.03), 2200 if k % 2 else 1800, 5200) * env(.03, .0005, .006), k, .05, .55, .25)   # the clock on the wall
    P.now_and_then(2, lambda i: sum(np.sin(2 * np.pi * f * t_(.9)) * np.exp(-t_(.9) / .12) * a for f, a in ((310, 1), (742, .6), (1190, .4))), .03, .6); return P.out()

def school():
    P = Place(3); r = P.r
    P.bed(lambda n: bp(n, 150, 700, 1) * P.breath(len(n), .6, 1), .016)
    def far(i): d = r.uniform(.25, .5); f = r.uniform(330, 560); return lp(formants(osc(curve(d, (0, f), (.3, f * 1.3), (1, f * .9)), "saw", 20), VOW["aeio"[i % 4]]), 1300) * env(d, .05, None, .12)   # the playground, far below
    P.now_and_then(24, far, .045, .9)
    def pencil(i): return mix(*[(.11 * k + r.uniform(0, .03), bp(P.noise(.09), 2600 + 300 * (k % 2), 6500) * np.hanning(int(.09 * SR)), r.uniform(.5, 1)) for k in range(r.integers(5, 11))])
    P.now_and_then(6, pencil, .035, .2, .5)
    P.now_and_then(3, lambda i: mix(*[(.05 * k, bp(P.noise(.05), 300, 1400) * env(.05, .004, .02), .6 + .1 * k) for k in range(6)]), .06, .4)   # a page
    for k in range(LONG): P.t.put("a", bp(P.noise(.03), 1500, 3800) * env(.03, .0005, .007), k + .5, .035, -.6, .3)
    return P.out(1.8)

def workshop():
    P = Place(4); r = P.r; t = np.arange(LONG * SR) / SR
    P.t.put("a", sum(np.sin(2 * np.pi * 100 * k * t + k) / k ** 1.5 for k in (1, 2, 3, 5)), 0, .006, .5, 0); P.bed(lambda n: bp(n, 120, 600, 1), .02)
    def saw(i): return mix(*[(.42 * k, sweep(P.noise(.36), curve(.36, (0, 900), (.5, 2100 if k % 2 else 1600), (1, 800)), 2, "band") * np.hanning(int(.36 * SR)), 1 if k % 2 else .7) for k in range(6)])
    P.now_and_then(3, saw, .05, .5)
    P.now_and_then(3, lambda i: mix(*[(.36 * k, mix(bp(P.noise(.05), 500, 2600) * env(.05, .0006, .012), sum(np.sin(2 * np.pi * f * t_(.25)) * np.exp(-t_(.25) / .04) for f in (520, 1270)) * .2), 1) for k in range(4)]), .06, .8)   # a hammer next door
    P.now_and_then(3, lambda i: mix(*[(.09 * k * (1 + .1 * k), bell(r.uniform(3000, 4600), .12, .015), .8 ** k) for k in range(6)]), .03, .4)   # a dropped screw
    P.now_and_then(1, lambda i: sweep(P.noise(1.8), curve(1.8, (0, 4800), (1, 2600)), .8, "band") * env(1.8, .03, .5), .03, .4); return P.out()

def rail():
    P = Place(5); r = P.r
    P.bed(lambda n: bp(n, 90, 500, 1) * P.breath(len(n), .5, 1), .022)
    def far(i): return mix(*[(.27 * k, lp(P.noise(.2), 750) * env(.2, .02, .05), np.sin(np.pi * (k + 1) / 25)) for k in range(24)])   # one on another line
    P.now_and_then(2, far, .11, .7)
    P.now_and_then(3, lambda i: mix((0, bp(P.noise(1.5), 2500, 9000) * env(1.5, .06, .35), 1), (.02, lp(P.noise(.3), 700) * env(.3, .02, .08), .5)), .035, .5)   # steam
    P.now_and_then(4, lambda i: mix(*[(x, sum(np.sin(2 * np.pi * f * t_(.4)) * np.exp(-t_(.4) / .06) for f in (640, 1530, 2410)), v) for x, v in ((0, 1), (.13, .7))]), .018, .7)   # points
    P.now_and_then(1, lambda i: mix((0, bell(659, 1.8, .5), 1), (.55, bell(523, 2, .6), 1)), .03, 1.0); return P.out(2.2)

def space():
    P = Place(6); r = P.r; t = np.arange(LONG * SR) / SR
    for f, p in ((55, -.5), (82.5, .5), (110.0417, 0)): P.t.put("a", np.sin(2 * np.pi * round(f * LONG) / LONG * t) * P.breath(len(t), .3, 1), 0, .02, p, 0)
    P.bed(lambda n: bp(n, 500, 1500, 1) * P.breath(len(n), .1, 1), .02)
    P.now_and_then(6, lambda i: np.sin(2 * np.pi * (1320, 990, 1760)[i % 3] * t_(.12)) * env(.12, .006, None, .05), .022, 1.6)
    def radio(i): return mix(*[(.07 * k, bp(osc(np.full(int(.06 * SR), r.uniform(500, 1600)), "sqr", 9), 700, 2400) * env(.06, .004, None, .02), 1) for k in range(r.integers(5, 10))], (0, bp(P.noise(.7), 900, 2600) * env(.7, .01, None, .02), .3))
    P.now_and_then(3, radio, .016, .5)
    P.now_and_then(2, lambda i: np.sin(phase(curve(3, (0, 900), (1, 260)) * (1 + .01 * np.sin(2 * np.pi * 6 * t_(3))))) * np.hanning(3 * SR) ** 2, .02, 1.6); return P.out(3.5)

def haunt():
    P = Place(7); r = P.r
    for k, p in ((0, -.7), (1, .7)):
        n = LONG * SR; x = P.noise(LONG + 1); f = 330 + 230 * P.breath(len(x), 0, 1) + 90 * k; y = sweep(x, f, 9, "band"); w = np.sqrt(np.linspace(0, 1, SR)); z = y[:n].copy(); z[:SR] = z[:SR] * w + y[n:n + SR] * w[::-1]; P.t.put("a", z * P.breath(n, .2, 1), 0, .11, p, .3)   # wind in the chimney
    def creak(i):
        d = r.uniform(.7, 1.3); f = np.interp(t_(d), np.linspace(0, d, 8), r.uniform(35, 80, 8)); p = np.diff(np.floor(np.cumsum(f) / SR), prepend=0) * r.uniform(.6, 1, int(d * SR)); return bp(np.convolve(p, np.hanning(40))[:len(p)], 450, 2000) * env(d, .1, None, .2)
    P.now_and_then(4, creak, .09, .8)
    P.now_and_then(2, lambda i: mix(*[(.24 * k, lp(P.noise(.12), 420) * env(.12, .002, .03), 1) for k in range(3)]), .2, .9)   # somebody upstairs
    P.now_and_then(3, lambda i: celesta(float(mtof((86, 89, 92)[i])), 1.2, .4), .012, 1.5)
    P.now_and_then(1, lambda i: lp(P.noise(4), 130) * np.hanning(4 * SR) ** 1.5 * (1 + .6 * np.sin(2 * np.pi * 2.3 * t_(4))), .35, .4); return P.out(3.0)

def fair():
    P = Place(8); r = P.r
    def crowd(n): return formants(n, VOW["a"], 5) * P.breath(len(n), .5, 1)
    P.bed(crowd, .03)
    def voice(i): d = r.uniform(.2, .6); f = r.uniform(140, 330); return lp(formants(osc(curve(d, (0, f), (.4, f * r.uniform(1.1, 1.4)), (1, f * .85)), "saw", 24), VOW["aeiou"[i % 5]]), 1800) * env(d, .04, None, .12)
    P.now_and_then(34, voice, .04, .7)
    P.now_and_then(3, lambda i: mix(*[(.1 * k, bell(1900, .5, .09), .9 ** k) for k in range(5)]), .018, .7)   # someone won
    P.now_and_then(2, lambda i: mix(*[(.12 * k, lp(formants(osc(curve(1.1, (0, 700 + 90 * k), (.3, 980 + 60 * k), (1, 560)), "saw", 14), VOW["i"]), 2600) * env(1.1, .15, None, .4), 1) for k in range(3)]), .03, .9)   # the big dipper goes down
    P.now_and_then(5, lambda i: mix(*[(x, lp(P.noise(.04), 1800) * env(.04, .001, .01), 1) for x in np.cumsum(r.uniform(.04, .16, 7))]), .05, .3); return P.out(1.8)

ALL = [garden, kitchen, school, workshop, rail, space, haunt, fair]
def make(job):
    from scipy.io import wavfile
    f, out = job; y = f(); m = hp(y.mean(0), 90, 1); y = y * 10 ** (-27 / 20) / np.sqrt(np.mean(m * m)); y = np.tanh(y / .8) * .8; n = "around_" + f.__name__
    wavfile.write(f"/tmp/{n}.wav", SR, (y.T * 32767).astype(np.int16)); os.system(f"ffmpeg -v error -y -i /tmp/{n}.wav -c:a libvorbis -q:a 2 -map_metadata -1 -fflags +bitexact -flags:a +bitexact {out}/{n}.ogg")
if __name__ == "__main__":
    from multiprocessing import Pool
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    with Pool(4) as p: p.map(make, [(f, out) for f in ALL], 1)
