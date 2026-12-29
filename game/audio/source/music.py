"""Hex Tanks music: a spooky, silly march in D minor. Every loop repeats without a seam. Run: python3 music.py OUT_DIR
Tracks share one tune, so the lobby, the fight and match point sound like the same game."""
import sys, os, functools
from dsp import *

NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
def pitch(s):
    o = NAMES[s[0]] + (s[1:].count("#") - s[1:].count("b")); return 12 * (int(s[-1]) + 1) + o
CH = {"Dm": "D F A", "D": "D F# A", "Gm": "G Bb D", "A7": "A C# E G", "A": "A C# E", "Bb": "Bb D F", "F": "F A C", "C": "C E G", "Eo": "E G Bb", "Eb": "Eb G Bb"}
def pcs(c): return [(NAMES[n[0]] + n.count("#") - n.count("b")) % 12 for n in CH[c].split()]
def voice(c, lo, k=3):
    """The chord's notes, stacked upward from MIDI note lo."""
    p = pcs(c); out = [m for m in range(lo, lo + 24) if m % 12 in p]; return out[:k]
def root(c, lo): r = pcs(c)[0]; return lo + (r - lo) % 12

# --- instruments: (midi, seconds) -> mono ---
@functools.lru_cache(None)
def note(kind, m, d):
    f = float(mtof(m)); 
    if kind == "tuba":
        n = d + .06; t = t_(n); fr = f * (1 - .03 * np.exp(-t / .018)); p = phase(fr); br = .35 + .65 * np.exp(-t / .12)
        return drive(sum(np.sin(k * p) * a * br ** (k - 1) for k, a in enumerate([1, .75, .5, .32, .2, .12, .07], 1)) * env(n, .012, None, .05) * np.exp(-t / .9), 1.3) * .75
    if kind == "pizz":
        n = max(.35, min(d + .25, .8)); t = t_(n); ta = .42 * (220 / f) ** .4
        return sum(np.sin(2 * np.pi * f * k * (1 + .0002 * k * k) * t + k) * np.sin(np.pi * k * .18) / k ** .7 * np.exp(-t * (1 + .5 * k * k ** .4) / ta) for k in range(1, 15) if f * k < 14000) * env(n, .001, None, .05) * 1.1
    if kind == "cel": return celesta(f, 1.1, .3)
    if kind == "bell": return bell(f, 1.8, .4)
    if kind == "clar":   # clarinet: odd harmonics, soft edge
        n = d + .05; t = t_(n); v = 1 + .004 * np.sin(2 * np.pi * 5 * t) * np.minimum(1, t / .3); p = phase(f * v)
        return sum(np.sin(k * p) * a for k, a in [(1, 1), (2, .06), (3, .45), (4, .05), (5, .25), (7, .14), (9, .07)] if k * f < 14000) * env(n, .018, None, .05) * .6 + bp(noise(n), 1500, 4500) * env(n, .005, .02) * .05
    if kind == "lead":   # the "wand": a square with bite, reads clearly over shots
        n = d + .05; t = t_(n); v = 1 + .005 * np.sin(2 * np.pi * 5.8 * t) * np.clip((t - .12) / .15, 0, 1); b = .45 + .55 * np.exp(-t / .1); p = phase(f * v); p2 = phase(f * v * 1.004)
        return sum((np.sin(k * p) + .5 * np.sin(k * p2)) * np.sin(np.pi * k * .35) / k * b ** (k * .22) for k in range(1, 22) if k * f < 13000) * env(n, .005, None, .04) * .75
    if kind == "organ":
        n = d + .04; t = t_(n); v = .0035 * np.sin(2 * np.pi * 6.3 * t) / 6.3
        return sum(a * np.sin(2 * np.pi * f * r * (t + v)) for r, a in [(1, 1), (2, .8), (3, .55), (4, .4), (6, .22), (8, .28)] if f * r < 14000) * env(n, .006, None, .04) * .4
    if kind == "brass":
        n = d + .08; t = t_(n); p = phase(f * (1 - .02 * np.exp(-t / .03))); b = np.clip(t / .05, 0, 1) * (.55 + .45 * np.exp(-t / .16))
        return sum(np.sin(k * p) / k ** .8 * np.exp(-(k - 1) * .42 * (1.35 - b)) for k in range(1, 22) if k * f < 14000) * env(n, .015, None, .07) * .6
    if kind == "syn":    # driving synth bass
        n = d; t = t_(n); x = osc(np.full(len(t), f), "saw", 40) + .8 * osc(np.full(len(t), f * 1.006), "saw", 40) + np.sin(2 * np.pi * f / 2 * t)
        return drive(sweep(x, 220 + 2400 * np.exp(-t / .07), 1.6) * env(n, .003, None, .02), 1.6) * .8
    if kind == "arp": 
        n = max(.16, d); t = t_(n); x = osc(np.full(len(t), f), "pulse", 24); return sweep(x, 700 + 5500 * np.exp(-t / .05), 1.3) * env(n, .002, .09)
    if kind == "choir":
        n = d + .25; t = t_(n); s = 0
        for k in range(3): s = s + osc(np.full(len(t), f * (1 + .004 * (k - 1))) * (1 + .007 * np.sin(2 * np.pi * (4.7 + .4 * k) * t + 2 * k + m)), "saw", 30)
        return formants(s, VOW["a"]) * env(n, .09, None, .25) * .55
    if kind == "str":
        n = d + .12; t = t_(n); s = sum(osc(np.full(len(t), f * q) * (1 + .003 * np.sin(2 * np.pi * 5 * t + 9 * q)), "saw", 26) for q in (.996, 1, 1.005)); return lp(s, min(9000, f * 7)) * env(n, .05, None, .1) * .3
    raise KeyError(kind)

def ther(notes, d, glide=.07):
    """One continuous theremin line. notes: (start s, midi)."""
    n = int(d * SR); m = np.zeros(n); i = 0
    st = [int(s * SR) for s, _ in notes] + [n]
    for k, (_, p) in enumerate(notes): m[st[k]:st[k + 1]] = p
    a = np.exp(-1 / (glide * SR)); m = signal.lfilter([1 - a], [1, -a], m, zi=[a * m[0]])[0]
    p = phase(mtof(m + .28 * np.sin(2 * np.pi * 5.6 * t_(d)[:n]))); return (np.sin(p) + .28 * np.sin(2 * p) + .12 * np.sin(3 * p) + .05 * np.sin(4 * p)) * env(d, .08, None, .15) * .5

@functools.lru_cache(None)
def drum(k):
    r = np.random.default_rng(sum(map(ord, k)))
    N = lambda d: r.uniform(-1, 1, int(d * SR))
    if k == "kick": return drive(np.sin(phase(48 + 140 * np.exp(-t_(.32) / .022))) * env(.32, .001, .1) + np.pad(hp(N(.006), 1500), (0, int(.32 * SR) - int(.006 * SR))) * .3, 1.5)
    if k == "snare": return (np.sin(phase(185 + 120 * np.exp(-t_(.22) / .012))) * env(.22, .001, .05) * .7 + bp(N(.22), 900, 9000) * env(.22, .001, .07) * .9)
    if k == "ghost": return bp(N(.09), 1200, 8000) * env(.09, .001, .022) * .6
    if k == "hat": return hp(N(.06), 7500) * env(.06, .0008, .016) * .7
    if k == "open": return hp(N(.3), 6800) * env(.3, .001, .09) * .6
    if k == "crash": return hp(N(1.8), 3800) * env(1.8, .001, .45) * .7
    if k == "clap": return bp(sum(np.pad(N(.16) * env(.16, .0008, .035 if i == 2 else .006), (int(i * .011 * SR), int((2 - i) * .011 * SR)))[:int(.18 * SR)] for i in range(3)), 900, 5000)
    if k == "snap": return (bp(N(.12), 1500, 4500) * env(.12, .0006, .014) * 1.2 + np.sin(2 * np.pi * 1900 * t_(.12)) * env(.12, .0006, .012) * .4)
    if k == "wood": return (np.sin(2 * np.pi * 1180 * t_(.1)) + .5 * np.sin(2 * np.pi * 1790 * t_(.1))) * env(.1, .0006, .017) * .7
    if k == "wood2": return (np.sin(2 * np.pi * 880 * t_(.1)) + .5 * np.sin(2 * np.pi * 1330 * t_(.1))) * env(.1, .0006, .02) * .7
    if k == "bell2": return bp(osc(np.full(int(.3 * SR), 562.), "sqr", 20) + osc(np.full(int(.3 * SR), 845.), "sqr", 16), 500, 6000) * env(.3, .0008, .06) * .5
    if k.startswith("tom"): f = float(k[3:]); return np.sin(phase(f + f * .9 * np.exp(-t_(.35) / .03))) * env(.35, .001, .1) + lp(N(.35), 900) * env(.35, .001, .02) * .4
    if k == "timp": return sum(np.sin(2 * np.pi * 73.4 * q * t_(1)) * a * np.exp(-t_(1) / c) for q, a, c in [(1, 1, .3), (1.5, .6, .22), (1.98, .4, .16), (2.44, .25, .1)]) * env(1, .002, None, .1)
    raise KeyError(k)

class Track:
    """Notes are placed on a stereo loop. Anything ringing past the end wraps to the start, so the loop has no seam."""
    def __init__(s, bpm, bars, swing=0.0, loop=True, tail=0.0):
        s.b = 60 / bpm; s.bars = bars; s.n = round((bars * 4 * s.b + tail) * SR); s.sw = swing; s.loop = loop; s.st = {}
    def time(s, beat):
        if s.sw:  # late off-beat eighths
            w, f = divmod(beat, 1); f = f * (1 + s.sw) if f <= .5 else (.5 + .5 * s.sw) + (f - .5) * (1 - s.sw); beat = w + f
        return beat * s.b
    def put(s, stem, x, beat, g=1.0, pan=0.0, send=.2):
        dry, wet = s.st.setdefault(stem, (np.zeros((2, s.n)), np.zeros((2, s.n))))
        i = round(s.time(beat) * SR); a = (pan + 1) * np.pi / 4; lr = np.array([[np.cos(a)], [np.sin(a)]]) * 1.414
        if s.loop: idx = (i + np.arange(len(x))) % s.n
        else: x = x[:max(0, s.n - i)]; idx = i + np.arange(len(x))
        np.add.at(dry, (slice(None), idx), lr * x * g); np.add.at(wet, (slice(None), idx), lr * x * g * send)
    def play(s, stem, kind, notes, g=1.0, pan=0.0, send=.2, len_=.9, tr=0):
        """notes: (beat, length in beats, midi or list[, gain])."""
        for nt in notes:
            b, l, m = nt[:3]; v = nt[3] if len(nt) > 3 else 1
            for q in (m if isinstance(m, (list, tuple)) else [m]): s.put(stem, note(kind, q + tr, round(max(.05, l * s.b * len_), 4)), b, g * v, pan, send)
    def hit(s, stem, kind, beats, g=1.0, pan=0.0, send=.08):
        for b in beats: b, v = b if isinstance(b, tuple) else (b, 1); s.put(stem, drum(kind), b, g * v, pan, send)
    def render(s, room=1.6, bright=5000):
        out = {}
        for k, (dry, wet) in s.st.items():
            y = dry.copy()
            for c in range(2):
                h = ir(room, bright, 11 + c)
                if s.loop: H = np.zeros(s.n); H[:len(h)] = h; y[c] += np.fft.irfft(np.fft.rfft(wet[c]) * np.fft.rfft(H), s.n)
                else: y[c] += signal.fftconvolve(wet[c], h)[:s.n]
            # gentle low cut done in the frequency domain, again with no seam
            F = np.fft.rfftfreq(s.n, 1 / SR); y = np.fft.irfft(np.fft.rfft(y) * (F / np.hypot(F, 32)), s.n); out[k] = y
        return out

def mel(s, start=0.0):
    """'D5:1 A4:.5 -:1' -> notes with running time."""
    out = []; b = start
    for w in s.split():
        if w == "|": continue
        n, l = w.split(":"); l = float(l)
        if n != "-": out.append((b, l, pitch(n)))
        b += l
    return out, b
THEME = """D5:1 A4:.5 D5:.5 F5:1 E5:.5 D5:.5 | C#5:.5 D5:1 E5:.5 D5:1 A4:1 | G5:1 D5:.5 G5:.5 Bb5:1 A5:.5 G5:.5 | G#5:.5 A5:1 G5:.5 E5:1 C#5:1 |
 F5:.5 E5:.5 D5:.5 F5:.5 A5:1 D5:1 | Bb5:.5 A5:.5 G5:.5 F5:.5 D5:1 Bb4:1 | E5:.5 F5:.5 G5:.5 E5:.5 C#5:.5 E5:.5 A4:1 | D5:1 -:.5 D5:.25 D5:.25 D5:1 -:1"""
THEME_CH = ["Dm", "Dm", "Gm", "A7", "Dm", "Bb", "A7", "Dm"]
BRIDGE = "D5:3 F5:1 | C5:3 A4:1 | Bb4:1 C5:1 D5:1 G5:1 | F5:2 D5:2 | D5:3 F5:1 | A5:3 F5:1 | G5:1 F5:1 E5:1 Bb5:1 | A5:3 C#5:1"
BRIDGE_CH = ["Bb", "F", "Gm", "Dm", "Bb", "F", "Eo", "A7"]

def peak(T, ch):
    """The top layer of every fight tune: the match is nearly decided. Marching drums, bells, and strings that never sit still."""
    for b, c in enumerate(ch):
        o = b * 4; v = voice(c, 74, 3)
        T.hit("peak", "timp", [o, (o + 1.5, .6), (o + 2, .8), (o + 3.5, .7)], .5, -.15, .25)
        T.hit("peak", "snare", [(o + k / 4, .75 if k in (0, 6, 12) else .22 + .02 * k) for k in range(16)], .3, .2, .15)
        T.play("peak", "str", [(o + k / 2, .45, v[[0, 1, 2, 1][k % 4]], 1 if k % 2 == 0 else .75) for k in range(8)], .2, -.4, .3)
        if b % 2 == 0: T.play("peak", "bell", [(o, 3, root(c, 62))], .22, .4, .5)
        T.play("peak", "brass", [(o, 1.4, voice(c, 50)), (o + 1.5, .4, voice(c, 50)), (o + 2, 1.8, voice(c, 50)[::-1])], .13, .3, .3)
        if b % 8 == 7: T.hit("peak", "crash", [o + 3], .25, -.3, .3)

def battle():
    """138 BPM, 32 bars. Three layers that always play in step; the game fades the upper two in and out."""
    T = Track(138, 32); ch = THEME_CH + THEME_CH + BRIDGE_CH + ["Dm", "Dm", "Eb", "Dm", "Dm", "Dm", "Eb", "A7"]
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); fifth = r + (6 if c == "Eo" else 7) - (12 if r + 7 > 45 else 0)
        if b < 24:  # oom-pah with a funky push
            T.play("base", "tuba", [(o, .8, r), (o + 1.5, .4, r, .7), (o + 2, .8, fifth), (o + 3, .4, r + 12, .7), (o + 3.5, .45, fifth, .8)], .5, 0, .06)
            T.play("base", "pizz", [(o + k, .4, voice(c, 57), .9) for k in (.5, 1, 2.5, 3)], .2, .3, .25)
        else:       # everyone on the riff
            q = 1 if c == "Eb" else (-1 if c == "A7" else 0)
            riff = [(0, 38), (.5, 38), (1.5, 41), (2, 38), (2.75, 44), (3, 45), (3.5, 41)]
            T.play("base", "tuba", [(o + x, .45, m + q) for x, m in riff], .62, 0, .06); T.play("base", "syn", [(o + x, .4, m + q) for x, m in riff], .22, 0, .05)
            T.play("mid", "brass", [(o + x, .4, [m + 12 + q, m + 24 + q]) for x, m in riff], .2, -.2, .25) if b % 2 else T.play("mid", "organ", [(o + x, .35, voice(c, 62, 4)) for x in (0, .75, 1.5, 2.5)], .15, .3, .3)
        T.hit("base", "kick", [o, (o + 1.5, .7), o + 2, (o + 2.75, .5)] if b % 8 != 7 else [o, o + 1, o + 2, o + 3], .75, 0, .02)
        T.hit("base", "snare", [o + 1, o + 3], .66); T.hit("base", "ghost", [(o + x, .6) for x in (.75, 1.75, 2.25, 3.75)], .45, .1)
        T.hit("base", "hat", [(o + x / 2, 1 if x % 2 else .6) for x in range(8)], .4, -.25)
        if b % 8 == 7: T.hit("base", "snare", [(o + 3 + k / 4, .5 + .15 * k) for k in range(1, 4)], .5); T.hit("base", "tom140", [o + 2.5], .5, -.3); T.hit("base", "tom100", [o + 3.5], .55, .3)
        if b % 8 == 0: T.hit("base", "crash", [o], .3, .3, .2)
        # heat: sixteenth arpeggio, double-time hats, choir swells, low drums
        v = voice(c, 62, 4) if len(pcs(c)) > 3 else voice(c, 62, 3) + [voice(c, 62, 3)[1]]
        T.play("heat", "arp", [(o + k / 4, .25, v[[0, 1, 2, 3, 2, 1, 2, 3][k % 8]] + (12 if k % 8 == 3 else 0), 1 if k % 4 == 0 else .7) for k in range(16)], .2, .35, .22)
        T.play("heat", "syn", [(o + k / 2, .4, root(c, 38) + (12 if k % 2 else 0)) for k in range(8)], .2, 0, .04)
        T.hit("heat", "hat", [(o + k / 4 + .25, .8) for k in range(0, 16, 2)], .22, .35); T.hit("heat", "open", [o + k + .5 for k in range(4)], .16, -.3)
        T.hit("heat", "tom75", [(o + x, a) for x, a in [(0, 1), (.75, .6), (1.5, .8), (2.5, .7), (3.25, .6)]], .42, 0, .15)
        if b % 2 == 0: T.play("heat", "choir", [(o, 7.6 if ch[b + 1] == c else 3.7, voice(c, 57))], .12, 0, .5)
        if b % 2 and ch[b - 1] != c: T.play("heat", "choir", [(o, 3.7, voice(c, 57))], .12, 0, .5)
    a, _ = mel(THEME); T.play("mid", "lead", a, .27, -.08, .2, .82)
    a2, _ = mel(THEME, 32); T.play("mid", "lead", a2, .23, -.12, .2, .82); T.play("mid", "cel", [(b, l, m + 12) for b, l, m in a2], .16, .35, .4)
    T.play("mid", "brass", [(32 + 4 * i + x, .4, voice(c, 50)) for i, c in enumerate(THEME_CH) for x in (1.5, 3.5)], .15, .25, .25)
    br, _ = mel(BRIDGE, 64); T.put("mid", ther([((b - 64) * T.b, m) for b, l, m in br], 32 * T.b), 64, .34, 0, .45)
    T.play("mid", "str", [(64 + 4 * i, 3.9, voice(c, 57)) for i, c in enumerate(BRIDGE_CH)], .2, -.3, .4)
    T.play("mid", "cel", [(64 + 4 * i + .5 + j, .5, voice(c, 74, 3)[j % 3]) for i, c in enumerate(BRIDGE_CH) for j in range(4)], .13, .4, .5)
    ans, _ = mel("-:2 A5:.5 G#5:.5 A5:.5 F5:.5 | -:2 D5:.5 C#5:.5 D5:1 | -:2 Bb5:.5 A5:.5 Bb5:.5 G5:.5 | F5:.5 E5:.5 D5:3 | -:2 A5:.5 G#5:.5 A5:.5 F5:.5 | -:2 D6:.5 C#6:.5 D6:1 | Eb6:1 D6:.5 Bb5:.5 G5:1 Eb5:1 | E5:.5 F5:.5 G5:.5 G#5:.5 A5:2", 96)
    T.play("mid", "lead", ans, .25, .1, .25, .8)
    peak(T, ch)
    return T.render()

def romp():
    """138 BPM, 32 bars, for trains and the fairground: a runaway steam organ in F over a train beat. Layers as in battle()."""
    A = ["F", "F", "C", "F", "Dm", "Gm", "C", "F"]; ch = A + A + ["Dm", "Dm", "Gm", "Gm", "C", "F", "Eo", "A7"] + ["Bb", "Bb", "F", "F", "Gm", "C", "F", "C"]
    T = Track(138, 32)
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); f5 = r + (6 if c == "Eo" else 7) - (12 if r + 7 > 45 else 0); nxt = root(ch[(b + 1) % 32], 33)
        T.play("base", "tuba", [(o, .7, r), (o + 1, .6, f5, .8), (o + 2, .7, r), (o + 3, .4, f5, .8), (o + 3.5, .4, nxt - 1 if nxt > 33 else nxt + 1, .7)], .5, 0, .06)
        T.play("base", "pizz", [(o + k + .5, .3, voice(c, 57), 1 if k % 2 else .8) for k in range(4)] + [(o + 1.75, .2, voice(c, 57)[1:], .6)], .24, .3, .2)
        T.hit("base", "kick", [o, (o + 1, .6), o + 2, (o + 3, .6)], .68, 0, .02)
        # the train: sixteenths with a push on every off-beat
        T.hit("base", "ghost", [(o + k / 4, [.5, .4, 1, .55][k % 4]) for k in range(16)], .5, .12); T.hit("base", "snare", [(o + k + .5, .75) for k in range(4)], .42, .05)
        T.hit("base", "hat", [(o + k / 4, [.4, .25, .9, .35][k % 4]) for k in range(16)], .26, -.3)
        if b % 4 == 3: T.hit("base", "wood", [o + 2.5, o + 3], .34, .4, .2); T.hit("base", "wood2", [o + 3.25, o + 3.5], .34, .4, .2)
        if b % 8 == 7: T.hit("base", "snare", [(o + 2 + k / 4, .4 + .08 * k) for k in range(8)], .42); T.hit("base", "tom140", [o + 3], .45, -.3); T.hit("base", "tom100", [o + 3.5], .5, .3)
        if b % 8 == 0: T.hit("base", "crash", [o], .28, .3, .2)
        v = voice(c, 65, 4) if len(pcs(c)) > 3 else voice(c, 65, 3) + [voice(c, 65, 3)[1]]
        T.play("heat", "arp", [(o + k / 4, .22, v[[0, 2, 1, 2, 3, 2, 1, 2][k % 8]] + (12 if k % 16 in (4, 14) else 0), 1 if k % 4 == 2 else .7) for k in range(16)], .2, .35, .2)
        T.play("heat", "syn", [(o + k / 2, .35, root(c, 38) + (12 if k % 2 else 0)) for k in range(8)], .2, 0, .04)
        T.play("heat", "brass", [(o + x, .3, voice(c, 57)) for x in ((.5, 1.5, 2, 3.5) if b % 2 else (.5, 1.5, 2.5))], .15, -.25, .25)
        T.hit("heat", "clap", [o + 1, o + 3], .3, .1, .15); T.hit("heat", "open", [o + k + .5 for k in range(4)], .15, -.3); T.hit("heat", "tom75", [(o + x, a) for x, a in [(0, 1), (1.5, .7), (2, .9), (3.25, .7)]], .4, 0, .12)
    tune = """F5:.5 A5:.5 C6:.75 A5:.25 F5:.5 E5:.5 F5:1 | A5:.5 C6:.5 D6:.75 C6:.25 A5:.5 F5:.5 C5:1 | E5:.5 G5:.5 Bb5:.75 G5:.25 E5:.5 D5:.5 C5:1 | F5:.5 G5:.25 G#5:.25 A5:1 F5:1 -:1 |
 D5:.5 F5:.5 A5:.75 F5:.25 D5:.5 C#5:.5 D5:1 | G5:.5 Bb5:.5 D6:.75 Bb5:.25 G5:.5 F#5:.5 G5:1 | C6:.5 Bb5:.5 A5:.5 G5:.5 E5:.5 F5:.5 G5:.5 B5:.5 |"""
    m, e = mel(tune + " C6:1 F5:.5 F5:.5 F5:1 -:1"); T.play("mid", "organ", [(b, l, [q, q + 12]) for b, l, q in m], .2, -.1, .25, .75); T.play("mid", "clar", m, .16, .15, .25, .8)
    m, e = mel(tune + " A5:.5 C6:.5 F6:1 -:2", 32); T.play("mid", "lead", m, .2, -.08, .2, .8); T.play("mid", "organ", [(b, l, q - 12) for b, l, q in m], .16, .25, .25, .7); T.play("mid", "bell", [(b, l, q + 12) for b, l, q in m if b % 2 == 0], .07, .4, .4)
    low, _ = mel("D4:.5 -:.5 D4:.5 F4:.5 A4:1 G#4:1 | A4:.5 F4:.5 D4:1 -:2 | G4:.5 -:.5 G4:.5 Bb4:.5 D5:1 C#5:1 | D5:.5 Bb4:.5 G4:1 -:2 | C5:.5 -:.5 C5:.5 E5:.5 G5:1 E5:1 | F5:1 C5:1 A4:1 F4:1 | E4:.5 G4:.5 Bb4:.5 C#5:.5 E5:.5 G5:.5 Bb5:.5 G5:.5 | A5:2 C#5:.5 E5:.5 G5:.5 A5:.5", 64)
    T.play("mid", "brass", [(b, l, [q, q - 12]) for b, l, q in low], .22, -.2, .3, .85); T.play("mid", "clar", [(b, l, q + 12) for b, l, q in low], .12, .3, .3)
    T.play("mid", "organ", [(66 + 4 * i + x, .4, voice(ch[16 + i], 69)) for i in (1, 3) for x in (0, .5, 1)], .13, .3, .3)
    ans, _ = mel("D6:.75 C6:.25 Bb5:.5 F5:.5 D5:2 | -:1 D5:.5 F5:.5 Bb5:.5 A5:.5 Bb5:1 | C6:.75 Bb5:.25 A5:.5 F5:.5 C5:2 | -:1 C5:.5 F5:.5 A5:.5 G#5:.5 A5:1 | Bb5:.5 A5:.5 G5:1 D6:.5 C6:.5 Bb5:1 | G5:.5 F#5:.5 G5:.5 E5:.5 C5:1 E5:1 | F5:.5 A5:.5 C6:.5 A5:.5 F6:1 C6:1 | E6:.5 D6:.5 C6:.5 Bb5:.5 G5:.5 E5:.5 C5:1", 96)
    T.play("mid", "organ", [(b, l, [q, q + 12]) for b, l, q in ans], .18, .1, .25, .75); T.play("mid", "lead", ans, .14, -.15, .2, .8); T.play("mid", "str", [(96 + 4 * i, 3.9, voice(c, 57)) for i, c in enumerate(ch[24:])], .16, -.3, .35)
    for b in (31, 63): T.play("mid", "organ", [(b, .2, [77, 80, 84]), (b + .33, .5, [77, 80, 84])], .15, .3, .4)  # toot-toot
    peak(T, ch)
    return T.render()

def creep():
    """138 BPM felt at half that, 32 bars, for haunted houses and space: sneaking on tiptoe, then everything in the dark wakes up. Layers as in battle()."""
    A = ["Dm", "Dm", "Eb", "Dm", "Dm", "Bb", "Eo", "A7"]; ch = A + A + ["Gm", "Gm", "Dm", "Dm", "Eb", "Eb", "A7", "A7"] + ["Dm", "Eb", "Dm", "Eb", "Bb", "Gm", "Eo", "A7"]
    T = Track(138, 32)
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); hi = r + 12; q = pcs(c); third = r + (q[1] - q[0]) % 12
        line = [(0, .7, r, 1), (.75, .2, r, .6), (1.5, .4, hi, .8), (2.25, .2, r, .6), (2.5, .4, third, .8), (3, .3, r + 6, .7), (3.5, .4, r + 5, .8)] if b % 2 == 0 else [(0, .7, r, 1), (.75, .2, r, .6), (1.5, .4, hi, .8), (2.5, .9, third, .9), (3.5, .4, r + 1, .7)]
        T.play("base", "syn", [(o + x, l, m, a) for x, l, m, a in line], .36, 0, .04); T.play("base", "pizz", [(o + x, l, m + 12, a) for x, l, m, a in line], .34, -.15, .2)
        T.hit("base", "kick", [o, (o + .75, .6), (o + 2.5, .8)] + ([(o + 3.5, .5)] if b % 2 else []), .8, 0, .02); T.hit("base", "snare", [o + 2], .68, 0, .14); T.hit("base", "snap", [o + 1, o + 2, o + 3], .28, .2, .3)
        T.hit("base", "hat", [(o + k / 4, [.9, .3, .55, .3, .7, .3, .8, .5][k % 8]) for k in range(16)], .28, -.25); T.hit("base", "ghost", [(o + x, .7) for x in (1.25, 1.75, 3.25)], .32, .15)
        T.hit("base", "wood2", [o + .5, (o + 3.25, .7)], .26, -.45, .3); T.hit("base", "wood", [o + 1.5], .26, .45, .3)
        if b % 8 == 7: T.hit("base", "tom140", [o + 2.5, (o + 2.75, .7)], .5, -.3); T.hit("base", "tom100", [o + 3, (o + 3.25, .7)], .55); T.hit("base", "tom75", [o + 3.5], .6, .3)
        if b % 8 == 0: T.hit("base", "crash", [o], .26, .3, .3)
        v = voice(c, 74, 3)
        T.play("heat", "arp", [(o + k / 4, .22, v[(k * 2) % 3] - (12 if k % 8 in (3, 6) else 0), 1 if k % 3 == 0 else .65) for k in range(16)], .2, .35, .25)
        T.play("heat", "syn", [(o + k / 4, .2, root(c, 38) + (12 if k % 8 == 6 else 0), 1 if k % 4 == 0 else .6) for k in range(16)], .19, 0, .03)
        T.hit("heat", "snare", [(o + k / 4, .3 + .25 * (k % 4 == 3)) for k in range(16)], .26, .2, .1); T.hit("heat", "tom75", [(o + x, a) for x, a in [(0, 1), (1.25, .6), (1.5, .9), (2.75, .7), (3.5, .8)]], .45, 0, .15); T.hit("heat", "kick", [(o + 1, .7), (o + 3, .7)], .45)
        if b % 2 == 0: T.play("heat", "choir", [(o, 3.8, voice(c, 50, 3))], .15, 0, .5)
        else: T.play("heat", "brass", [(o + 2.5, .3, voice(c, 57)), (o + 3, .3, voice(c, 57)), (o + 3.5, .4, voice(c, 57))], .15, -.3, .3)
    tune = """D5:.5 -:.5 F5:.5 G#5:.5 A5:1 -:1 | G#5:.5 A5:.5 F5:.5 D5:.5 C#5:.5 D5:.5 -:1 | Eb5:.5 -:.5 G5:.5 Bb5:.5 A5:.5 Bb5:.5 G5:1 | D5:1 A4:.5 G#4:.5 A4:1 -:1 |
 D5:.5 -:.5 F5:.5 G#5:.5 A5:1 D6:1 | D6:.5 C#6:.5 D6:.5 Bb5:.5 F5:1 -:1 | E5:.5 G5:.5 Bb5:.5 G5:.5 C#6:.5 Bb5:.5 G5:1 |"""
    m, _ = mel(tune + " A5:.5 G5:.5 E5:.5 C#5:.5 A4:1 -:1"); T.play("mid", "clar", m, .27, -.15, .3, .75); T.play("mid", "pizz", [(b, l, q - 12) for b, l, q in m], .34, .2, .25)
    m, _ = mel(tune + " A5:.5 C#6:.5 E6:.5 C#6:.5 A5:2", 32); T.play("mid", "lead", m, .22, -.05, .25, .78); T.play("mid", "cel", [(b, l, q + 12) for b, l, q in m], .17, .35, .45); T.play("mid", "organ", [(32 + 4 * i + x, .25, voice(c, 57)) for i, c in enumerate(A) for x in (1, 2.75)], .12, .3, .3)
    gh, _ = mel("G5:2 Bb5:1 D6:1 | C#6:1 D6:3 | A5:2 F5:1 D5:1 | F5:1 E5:3 | Eb5:1.5 G5:.5 Bb5:2 | Eb6:1.5 D6:.5 Bb5:2 | A5:2 C#6:2 | E6:1 C#6:1 A5:2", 64)
    T.put("mid", ther([((b - 64) * T.b, q) for b, l, q in gh], 32 * T.b, .09), 64, .36, 0, .5); T.play("mid", "str", [(64 + 4 * i, 3.9, voice(c, 57)) for i, c in enumerate(ch[16:24])], .2, -.3, .4)
    T.play("mid", "cel", [(64 + 4 * i + .5 * j, .5, voice(c, 74, 3)[[0, 1, 2, 1, 0, 2, 1, 2][j]], .6 + .4 * (j % 4 == 0)) for i, c in enumerate(ch[16:24]) for j in range(8)], .13, .4, .5)
    q = [(0, 38), (.5, 41), (.75, 44), (1.5, 45), (2, 44), (2.5, 41), (3, 38)]
    for i, c in enumerate(ch[24:28]): T.play("mid", "brass", [(96 + 4 * i + x, .4, [n + 12 + (i % 2), n + 24 + (i % 2)]) for x, n in q], .2, -.2, .3); T.play("mid", "lead", [(96 + 4 * i + 3.5, .4, 81 + i % 2)], .2, .3, .3)
    end, _ = mel("D6:1 Bb5:.5 F5:.5 D5:1 F5:1 | G5:.5 Bb5:.5 D6:1 C#6:.5 D6:.5 Bb5:1 | Bb5:.5 G5:.5 E5:1 C#6:.5 Bb5:.5 G5:1 | A5:.5 A5:.25 A5:.25 G5:.5 E5:.5 C#5:1 A4:1", 112); T.play("mid", "lead", end, .24, 0, .25, .8); T.play("mid", "brass", [(b, l, n - 12) for b, l, n in end], .17, -.25, .3, .85)
    peak(T, ch)
    return T.render()

def showdown():
    """Match point: the same tune up a step in E minor, 160 BPM, with the choir and full drums."""
    T = Track(160, 32); U = 2; tch = THEME_CH; bch = BRIDGE_CH; ch = tch + bch + tch + ["Bb", "Bb", "C", "C", "Dm", "Dm", "A7", "A7"]
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33) + U
        T.play("a", "syn", [(o + k / 4, .22, r + (12 if k % 8 in (3, 6) else 0), 1 if k % 4 == 0 else .75) for k in range(16)], .33, 0, .03)
        T.play("a", "tuba", [(o, .7, r), (o + 2, .7, r)], .4, 0, .05)
        T.hit("a", "kick", [o, o + 1, o + 2, o + 3, (o + 2.5, .7)] if b < 24 else [o + k / 2 for k in range(8)], .72, 0, .02)
        T.hit("a", "snare", [o + 1, o + 3] if b < 28 else [(o + k / 4, .35 + .04 * k) for k in range(16)], .5)
        T.hit("a", "hat", [(o + k / 4, [1, .5, .8, .5][k % 4]) for k in range(16)], .36, -.25); T.hit("a", "open", [o + k + .5 for k in range(4)], .13, .3)
        T.hit("a", "tom75", [(o + x, a) for x, a in [(.75, .7), (1.5, .9), (2.25, .6), (3.5, .9)]], .38, .2, .15)
        if b % 8 == 0: T.hit("a", "crash", [o], .36, .3, .2)
        if b % 4 == 0: T.hit("a", "timp", [o], .5, -.1, .3)
        T.play("a", "organ", [(o + x, .4, voice(c, 57, 3)) for x in (0, .75, 1.5, 2.5, 3.25)], .13, .3, .25, tr=U)
        T.play("a", "choir", [(o, 3.8, voice(c, 57))], .14 if b < 8 else .19, -.1, .5, tr=U)
        if b >= 16: v = voice(c, 74, 3); T.play("a", "arp", [(o + k / 4, .25, v[k % 3]) for k in range(16)], .13, -.4, .25, tr=U)
    m, _ = mel(THEME); T.play("a", "lead", m, .25, 0, .2, .82, U); T.play("a", "brass", [(b, l, q - 12) for b, l, q in m], .16, -.25, .2, .85, U)
    br, _ = mel(BRIDGE, 32); T.put("a", ther([((b - 32) * T.b, q + U) for b, l, q in br], 32 * T.b), 32, .36, 0, .45); T.play("a", "brass", [(b, l, [q - 12, q - 24]) for b, l, q in br], .15, .2, .3, .9, U)
    m, _ = mel(THEME, 64); T.play("a", "lead", m, .25, 0, .2, .82, U); T.play("a", "bell", [(b, l, q + 12) for b, l, q in m if b % 1 == 0], .1, .4, .4, tr=U); T.play("a", "brass", [(b, l, q - 12) for b, l, q in m], .16, -.25, .2, .85, U)
    end, _ = mel("D5:1.5 F5:.5 Bb5:2 | A5:1.5 F5:.5 D5:2 | E5:1.5 G5:.5 C6:2 | Bb5:1.5 G5:.5 E5:2 | F5:.5 A5:.5 D6:1 C#6:.5 D6:.5 A5:1 | F5:.5 A5:.5 D6:1 E6:.5 D6:.5 A5:1 | C#6:.5 A5:.5 G5:.5 E5:.5 C#5:.5 E5:.5 G5:.5 A5:.5 | Bb5:1 A5:1 G5:.5 E5:.5 C#5:1", 96)
    T.play("a", "lead", end, .27, 0, .22, .85, U); T.play("a", "str", [(b, l, q - 12) for b, l, q in end], .22, .25, .35, .95, U)
    # decider: both sides are one win away
    for b, c in enumerate(ch):
        o = b * 4; v = voice(c, 74, 3)
        T.play("decider", "str", [(o + k / 4, .24, v[[0, 1, 2, 1][k % 4]] + 12, 1 if k % 4 == 0 else .65) for k in range(16)], .17, .35, .3, tr=U)
        T.hit("decider", "kick", [(o + k / 4, .9) for k in (3, 7, 11, 14, 15)], .5, 0, .02); T.hit("decider", "timp", [o, (o + 2.5, .7), (o + 3, .8), (o + 3.5, .9)], .5, -.2, .3)
        if b % 2 == 0: T.play("decider", "bell", [(o, 3, root(c, 62)), (o + 4, 3, root(ch[b + 1], 62) + 12)], .24, -.4, .5, tr=U)
        T.play("decider", "brass", [(o + 3, .4, voice(c, 57)), (o + 3.5, .45, voice(c, 57))], .17, .3, .3, tr=U)
        if b % 4 == 3: T.hit("decider", "crash", [o + 2], .25, .3, .3)
        # crown: the round that decides the match. The whole hall sings, over bells and a march that never lets go
        T.play("crown", "choir", [(o, 1.9, voice(c, 62, 4)), (o + 2, 1.9, voice(c, 65, 4))], .2, -.15, .55, tr=U)
        T.play("crown", "bell", [(o, 2, root(c, 50)), (o + 2, 2, root(c, 57))], .2, .35, .5, tr=U)
        T.hit("crown", "snare", [(o + k / 4, .8 if k in (0, 3, 6, 10, 12) else .25) for k in range(16)], .26, -.3, .15); T.hit("crown", "timp", [(o + 1, .7), (o + 1.5, .8), (o + 3, .7)], .45, .15, .3)
    return T.render()

def boss():
    """Boss fight: 96 BPM and heavy, in D with a flat second. The hall shakes when it walks."""
    T = Track(96, 24); ch = ["Dm", "Eb", "Dm", "A7"] * 2 + ["Gm", "Dm", "Eb", "A7"] * 2 + ["Dm", "Eb", "Dm", "A7"] * 2
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 26); q = {"Eb": 1, "A7": -5, "Gm": 5}.get(c, 0)
        riff = [(0, 38, .9), (1, 38, .4), (1.5, 39, .4), (2, 38, .4), (2.5, 44, .9), (3.5, 41, .4)]
        T.play("a", "tuba", [(o + x, l, n + q) for x, n, l in riff], .62, 0, .1); T.play("a", "syn", [(o + x, l, n + q - 12) for x, n, l in riff], .3, 0, .05); T.play("a", "brass", [(o + x, l, n + q + 12) for x, n, l in riff], .2, -.2, .3)
        T.hit("a", "kick", [o, (o + 2.5, .8)], .85, 0, .05); T.hit("a", "snare", [o + 2], .75, 0, .2); T.hit("a", "clap", [o + 2], .4, 0, .2); T.hit("a", "tom75", [(o + 1.5, .7), (o + 3, .8), (o + 3.5, 1)], .5, .25, .2)
        T.hit("a", "timp", [o, o + 2.5], .6, -.2, .3); T.hit("a", "hat", [(o + k / 2, 1 if k % 2 == 0 else .5) for k in range(8)], .28, -.3)
        if b % 4 == 0: T.hit("a", "crash", [o], .4, .3, .3)
        T.play("a", "choir", [(o, 3.8, voice(c, 50, 4))], .2, 0, .5)
        T.play("a", "organ", [(o + 2, .3, voice(c, 62, 4)), (o + 2.5, .3, voice(c, 62, 4))], .14, .3, .4)
        if b >= 16: T.play("a", "arp", [(o + k / 4, .25, voice(c, 74, 3)[k % 3]) for k in range(16)], .14, .4, .3)
        # rage: the boss is nearly beaten
        T.hit("rage", "kick", [(o + k / 2, .8) for k in range(8)], .5, 0, .02); T.hit("rage", "snare", [(o + k / 4, .3 + .5 * (k % 4 == 0)) for k in range(16)], .3, .2, .15)
        T.play("rage", "str", [(o + k / 4, .24, voice(c, 74, 3)[k % 3], 1 if k % 4 == 0 else .7) for k in range(16)], .22, -.35, .3); T.play("rage", "bell", [(o, 2, root(c, 62)), (o + 2, 2, root(c, 62) + 1)], .2, .4, .5)
    t, _ = mel("D4:3 F4:1 | Eb4:2 G4:1 F4:1 | D4:1 A4:2 G#4:1 | A4:4", 0); T.play("a", "lead", [(b + 16, l, n + 12) for b, l, n in t], .24, .1, .3)
    t, _ = mel("Bb4:2 D5:2 | A4:2 F4:2 | Bb4:1 G4:1 Eb5:2 | C#5:3 A4:1 | Bb4:2 D5:2 | F5:2 D5:2 | Eb5:1 D5:1 Bb4:1 G4:1 | A4:4", 32); T.put("a", ther([((b - 32) * T.b, n + 12) for b, l, n in t], 32 * T.b), 32, .3, 0, .5); T.play("a", "brass", t, .2, -.2, .3)
    t, _ = mel("D5:1 A4:.5 D5:.5 F5:1 E5:.5 D5:.5 | Eb5:1 Bb4:.5 Eb5:.5 G5:1 F5:.5 Eb5:.5 | D5:1 A4:.5 D5:.5 F5:1 G#5:1 | A5:3 C#5:1", 64)
    for k in (0, 16): T.play("a", "lead", [(b + k, l, n) for b, l, n in t], .27, .05, .3); T.play("a", "brass", [(b + k, l, n - 12) for b, l, n in t], .2, -.25, .3)
    return T.render()

def lobby():
    """104 BPM, swung. Three wizards tuning up in a garage."""
    T = Track(104, 24, swing=.33); ch = THEME_CH + BRIDGE_CH + THEME_CH
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); f5 = r + (6 if c == "Eo" else 7) - (12 if r + 7 > 45 else 0)
        T.play("a", "tuba", [(o, .7, r), (o + 2, .7, f5)] + ([(o + 3.5, .4, f5 + 1 if f5 < 44 else f5 - 1, .6)] if b % 2 else []), .55, 0, .08)
        T.play("a", "pizz", [(o + k, .4, voice(c, 57)) for k in (1, 3)] + [(o + 3.5, .3, voice(c, 57)[1:], .6)], .3, .3, .3)
        T.hit("a", "snap", [o + 1, o + 3], .33, -.2, .25); T.hit("a", "hat", [(o + k, .5) for k in (0, 2)] + [o + .5, o + 2.5], .14, .3); T.hit("a", "kick", [o, (o + 2, .7)], .4, 0, .03)
        if b % 4 == 3: T.hit("a", "wood", [o + 2.5, o + 3], .3, .4, .3); T.hit("a", "wood2", [o + 3.5], .3, .4, .3)
        if b >= 16: T.hit("a", "ghost", [(o + k / 2, .5 + .3 * (k % 2)) for k in range(8)], .16, .1)
    m, _ = mel(THEME); T.play("a", "clar", m, .3, -.15, .3, .8, 0)
    br, _ = mel(BRIDGE, 32); T.put("a", ther([((b - 32) * T.b, q) for b, l, q in br], 32 * T.b, .09), 32, .26, 0, .5)
    T.play("a", "cel", [(32 + 4 * i + .5 + j, .5, voice(c, 74, 3)[[0, 2, 1, 2][j]]) for i, c in enumerate(BRIDGE_CH) for j in range(4)], .2, .4, .5)
    m, _ = mel(THEME, 64); T.play("a", "clar", m, .25, -.2, .3, .8); T.play("a", "cel", [(b, l, q + 12) for b, l, q in m], .2, .3, .45)
    T.play("a", "clar", [(b, l, q - 12) for b, l, q in m if b % 1 == 0], .12, .2, .3, .7)
    # band: joins in as friends arrive
    for b, c in enumerate(ch):
        o = b * 4; T.hit("band", "kick", [o, o + 2, (o + 3.5, .6)], .5, 0, .03); T.hit("band", "snare", [o + 1, o + 3], .4, .1, .15); T.hit("band", "hat", [(o + k / 2, 1 if k % 2 else .6) for k in range(8)], .2, -.3)
        T.play("band", "brass", [(o + 1.5, .35, voice(c, 57)), (o + 3, .35, voice(c, 57)), (o + 3.5, .4, voice(c, 57))], .17, -.3, .3)
        if b % 4 == 3: T.hit("band", "bell2", [o, o + 1, o + 1.5, o + 2.5, o + 3], .2, .35, .2)
    hi, _ = mel("-:2 A5:.5 F5:.5 D5:1 | -:3 E5:.5 C#5:.5 | -:2 Bb5:.5 G5:.5 D5:1 | E5:1 G5:1 A5:2 | -:2 A5:.5 F5:.5 D5:1 | -:2 F5:.5 D5:.5 Bb4:1 | G5:.5 E5:.5 C#5:1 -:2 | -:2 D6:.5 C#6:.5 D6:1")
    for k in (0, 64): T.play("band", "lead", [(b + k, l, n) for b, l, n in hi], .15, .25, .3, .7)
    T.play("band", "str", [(32 + 4 * i, 3.9, voice(c, 62)) for i, c in enumerate(BRIDGE_CH)], .2, .3, .4)
    return T.render(1.4)

def draft():
    """116 BPM: tiptoeing bass, ticking clock. Leaves room for card sounds."""
    T = Track(116, 16, swing=.2); ch = ["Dm", "Dm", "Bb", "A7", "Dm", "Gm", "Eo", "A7"] * 2
    walk = {"Dm": [38, 41, 45, 44], "Bb": [34, 38, 41, 40], "A7": [33, 37, 40, 37], "Gm": [43, 41, 38, 35], "Eo": [40, 43, 46, 44]}
    for b, c in enumerate(ch):
        o = b * 4
        T.play("a", "pizz", [(o + i, .5, m) for i, m in enumerate(walk[c])], .75, -.1, .15); T.play("a", "pizz", [(o + i, .5, m + 12, .5) for i, m in enumerate(walk[c])], .4, .1, .2)
        T.hit("a", "wood", [o, o + 2], .28, -.35, .2); T.hit("a", "wood2", [o + 1, o + 3], .28, .35, .2); T.hit("a", "snap", [o + 1, o + 3], .25, .1, .3); T.hit("a", "ghost", [(o + k + .5, .6) for k in range(4)], .14)
        if b >= 8: T.hit("a", "kick", [o, (o + 2.5, .6)], .35)
        v = voice(c, 74, 3)
        T.play("a", "cel", [(o + x, .5, v[i]) for x, i in ([(1.5, 0), (2, 1), (2.5, 2)] if b % 2 == 0 else [(.5, 2), (1, 1), (3.5, 0)])], .22, .35, .5)
        T.play("a", "clar", [(o + 3 + k / 2, .4, voice(c, 62)[k], .9) for k in range(2)] if b % 4 == 1 else [], .2, -.3, .35)
        if b % 4 == 3: T.play("a", "organ", [(o + 2, 1.5, voice(c, 57, 4))], .1, 0, .5)
    m, _ = mel("D5:1 A4:.5 D5:.5 F5:1 -:1 | -:4 | Bb4:.5 D5:.5 F5:1 E5:.5 D5:.5 -:1 | C#5:1.5 E5:.5 -:2 | D5:1 A4:.5 D5:.5 F5:1 -:1 | G5:1 F5:.5 D5:.5 -:2 | E5:.5 G5:.5 Bb5:1 G5:1 -:1 | A5:2 -:2", 32)
    T.play("a", "clar", m, .22, -.2, .35, .75)
    return T.render(1.4)

def sting(bpm, bars, tail, build):
    T = Track(bpm, bars, loop=False, tail=tail); build(T); return T.render(1.6)
def s_win(T):     # you took the round
    T.play("a", "brass", [(0, .3, [62, 66, 69]), (.5, .3, [62, 66, 69]), (1, .3, [64, 67, 73]), (1.5, 2.4, [62, 66, 69, 74])], .28, 0, .3); T.play("a", "lead", [(0, .4, 74), (.5, .4, 74), (1, .4, 76), (1.5, 2, 78)], .2, 0, .3)
    T.play("a", "tuba", [(0, .4, 38), (1, .4, 33), (1.5, 1.8, 38)], .6); T.hit("a", "snare", [(0, .8), (.5, .6), (.75, .5), (1, .9), (1.25, .5), 1.5], .45); T.hit("a", "kick", [0, 1, 1.5], .7); T.hit("a", "crash", [1.5], .4, 0, .3)
    T.play("a", "cel", [(1.5 + .25 * i, .5, m) for i, m in enumerate([74, 78, 81, 86, 90])], .25, .3, .5)
def s_lose(T):    # someone else did: the sad tuba
    for i, (m, l) in enumerate([(62, .7), (61, .7), (60, .7)]): T.play("a", "brass", [(i * .75, l, [m, m - 5])], .3, 0, .3); T.play("a", "tuba", [(i * .75, l * .9, m - 24)], .5)
    d = 1.5; t = t_(d); f = mtof(59 - 1.6 * (t / d) ** 2) * (1 + .03 * np.sin(2 * np.pi * 6 * t)); x = sum(np.sin(k * phase(f)) / k ** .9 * np.exp(-.12 * k) for k in range(1, 16))
    T.put("a", x * env(d, .02, None, .4) * .22, 2.25, 1, 0, .3); T.play("a", "tuba", [(2.25, 2, 35)], .5); T.hit("a", "wood2", [4.6], .3, .3, .3)
def s_draw(T):
    T.play("a", "pizz", [(0, .4, [50, 62]), (.5, .4, [53, 65]), (1, .4, [56, 68]), (1.5, .4, [59, 71])], .6, 0, .3); T.play("a", "organ", [(2, 1.5, [62, 65, 68, 71])], .2, 0, .5); T.hit("a", "timp", [2], .5, 0, .4)
def s_match(T):   # the whole match is won
    m, e = mel("D5:.5 D5:.25 D5:.25 F#5:.5 A5:1 F#5:.5 G5:.5 A5:.5 | Bb5:1 A5:.5 G5:.5 A5:1 E5:1 | F#5:.5 G5:.5 A5:.5 B5:.5 C#6:1 A5:1 | D6:4")
    T.play("a", "lead", m, .22, 0, .3, .85); T.play("a", "brass", [(b, l, [q - 12]) for b, l, q in m], .24, -.2, .3, .9)
    cs = [(0, 2, "D"), (2, 2, "D"), (4, 2, "Gm"), (6, 2, "A7"), (8, 2, "D"), (10, 2, "A7"), (12, 4, "D")]
    for b, l, c in cs: T.play("a", "brass", [(b, l, voice(c, 57))], .15, .25, .3); T.play("a", "choir", [(b, l, voice(c, 57))], .16, 0, .5); T.play("a", "tuba", [(b, l * .8, root(c, 33))], .55)
    for b in range(12): T.hit("a", "kick", [b], .55); T.hit("a", "snare", [(b + x, v) for x, v in [(0, .6), (.5, .8), (.75, .5)]], .36)
    T.hit("a", "snare", [(11 + k / 8, .4 + .08 * k) for k in range(8)], .4); T.hit("a", "crash", [0, 12], .45, .2, .3); T.hit("a", "timp", [0, 4, 8, 11, 11.5, 12], .5, 0, .3); T.hit("a", "kick", [12], .8)
    T.play("a", "bell", [(12 + k * .25, 1, q) for k, q in enumerate([74, 78, 81, 86, 90, 93, 98])], .17, .3, .5)

def moment():
    """Two layers for all tunes at 138 BPM, so without any notes. "duel": two tanks are left. "pulse": yours is nearly done for."""
    T = Track(138, 32)
    for b in range(32):
        o = b * 4; q = b % 4
        T.hit("duel", "tom75", [(o + x, a) for x, a in [(0, 1), (.75, .7), (1, .5), (1.5, .9), (2.25, .7), (2.75, .8), (3, .5), (3.5, .9)]], .62, 0, .12)
        T.hit("duel", "tom140", [(o + x, a) for x, a in ([(.5, .6), (1.25, .5), (2, .8), (3.25, .7)] if q % 2 == 0 else [(.5, .6), (1.75, .7), (2.5, .8), (3.25, .6), (3.75, .8)])], .4, -.45, .15)
        T.hit("duel", "tom100", [(o + x, a) for x, a in ([(1.75, .6), (3.75, .7)] if q < 3 else [(2.5, .7), (3, .8), (3.25, .8), (3.75, .9)])], .45, .45, .15)
        T.hit("duel", "clap", [o + 1, o + 3], .42, 0, .22); T.hit("duel", "wood", [(o + x, .7) for x in (.5, 1.25, 2.5, 3.5)], .22, .55, .25)
        T.hit("duel", "hat", [(o + k / 4, [.4, .7, 1, .7][k % 4]) for k in range(16)], .26, .3); T.hit("duel", "timp", [(o + 3.5, .6)] if q == 3 else [], .3, 0, .2)
        T.hit("pulse", "kick", [o, (o + .5, .6), o + 2, (o + 2.5, .6)], .8, 0, .1); T.hit("pulse", "tom75", [(o, .6), (o + 2, .6)], .4, 0, .25); T.hit("pulse", "hat", [(o + k + .5, .6) for k in range(4)], .2, -.2, .3)
    return T.render(1.2)

def s_win_close(T):    # by a whisker: on tiptoe, a wrong note, a wipe of the brow, and then the fanfare
    T.play("a", "pizz", [(0, .3, [62, 65]), (.5, .3, [61, 64]), (1, .3, [60, 63])], .6, -.2, .3); T.hit("a", "wood2", [1.75, 2], .4, .3, .3); T.play("a", "clar", [(1.5, .7, 68)], .2, .1, .3)
    T.play("a", "brass", [(2.75, .25, [62, 66, 69]), (3, .25, [64, 67, 73]), (3.25, 2.2, [62, 66, 69, 74])], .28, 0, .3); T.play("a", "tuba", [(2.75, .3, 33), (3.25, 1.8, 38)], .6); T.hit("a", "snare", [(2.5, .4), (2.62, .5), (2.75, .7), (3, .8), 3.25], .45); T.hit("a", "crash", [3.25], .4, 0, .3); T.hit("a", "kick", [3.25], .7)
    T.play("a", "cel", [(3.25 + .2 * i, .5, m) for i, m in enumerate([74, 78, 81, 86])], .22, .3, .5)
def s_win_clean(T):    # hardly a scratch: a swagger, with the hat tipped at the end
    T.play("a", "tuba", [(0, .6, 38), (1, .3, 42), (1.5, .3, 43), (2, .3, 44), (2.5, .3, 45), (3, 1.6, 38)], .6); T.play("a", "brass", [(0, .3, [66, 69, 72]), (.75, .2, [66, 69, 72]), (1.25, .6, [67, 71, 74]), (2.25, .3, [68, 71, 74]), (3, .25, [66, 69, 74]), (3.5, 1.4, [66, 69, 74, 78])], .26, -.1, .3)
    T.play("a", "clar", [(1.75, .25, 81), (2, .25, 80), (2.25, .25, 79), (2.5, .4, 78)], .2, .3, .3); T.hit("a", "snap", [.5, 1.5, 2.5], .5, .2, .3); T.hit("a", "hat", [(k * .5, .6 + .4 * (k % 2)) for k in range(7)], .3); T.hit("a", "kick", [0, 3, 3.5], .7); T.hit("a", "crash", [3.5], .35, 0, .3); T.play("a", "bell", [(4.25, 1, 86)], .2, .4, .5)
def s_lose_close(T):   # so close: the fanfare starts, and trips over its last note
    T.play("a", "brass", [(0, .3, [62, 66, 69]), (.5, .3, [62, 66, 69]), (1, .3, [64, 67, 73]), (1.5, 1.1, [61, 65, 68, 72])], .28, 0, .3); T.hit("a", "snare", [(0, .8), (.5, .6), (.75, .5), (1, .9), (1.25, .5)], .4); T.play("a", "tuba", [(0, .4, 38), (1, .4, 33), (1.5, 1, 32), (3, 1.4, 26)], .55)
    T.play("a", "clar", [(2.75, .3, 65), (3.1, .3, 64), (3.45, .3, 62), (3.8, .9, 61)], .3, .1, .35); T.hit("a", "tom100", [1.5, (1.75, .6), (1.9, .4)], .5)
def s_lose_flat(T):    # never stood a chance: three steps down the stairs and a cymbal that won't stop
    T.play("a", "tuba", [(0, .3, 45), (.4, .3, 41), (.8, .3, 38), (1.3, 1.6, 27)], .65); T.play("a", "pizz", [(0, .3, [57, 60]), (.4, .3, [53, 57]), (.8, .3, [50, 53])], .5, -.2, .3); T.hit("a", "tom140", [0], .5, -.3); T.hit("a", "tom100", [.4], .5); T.hit("a", "tom75", [.8, 1.3], .6, .3)
    T.hit("a", "bell2", [(1.7 + .33 * k * .93 ** k, .8 ** k) for k in range(9)], .35, .3, .3); T.play("a", "organ", [(1.3, 1.8, [50, 53, 56])], .14, 0, .4)
def s_duel(T):         # two beats of fill that lead into the last two
    T.hit("a", "snare", [(k / 4, .45 + .07 * k) for k in range(8)], .5); T.hit("a", "tom140", [0, (.5, .8)], .55, -.4); T.hit("a", "tom100", [1, (1.25, .8)], .6); T.hit("a", "tom75", [1.5, 1.75, (2, 1.2)], .7, .3); T.hit("a", "crash", [2], .5, 0, .3); T.play("a", "bell", [(2, 2, 62)], .3, 0, .5); T.hit("a", "timp", [2], .7, 0, .3)

def s_point(T):        # 3.2 seconds that end on "go": somebody can win the match with this round
    T.hit("a", "timp", [(k / 2, .35 + .05 * k) for k in range(14)] + [(7 + k / 4, .9) for k in range(4)], .6, -.1, .3); T.hit("a", "snare", [(4 + k / 4, .15 + .05 * k) for k in range(16)], .5, .15, .15)
    T.play("a", "brass", [(0, 1.6, [52, 59]), (2, 1.6, [52, 60]), (4, 1.6, [54, 60, 63]), (6, .4, [59, 63, 66]), (6.75, .3, [59, 63, 66]), (7.25, .6, [59, 66, 69, 75])], .3, 0, .3)
    T.play("a", "str", [(4 + k / 4, .22, 71 + [0, 1, 2, 3, 4, 5, 6, 7][k // 2]) for k in range(16)], .3, -.3, .3); T.hit("a", "crash", [(8, 1)], .5, 0, .3); T.hit("a", "kick", [8], .9)
def s_decider(T):      # 3.2 seconds that end on "go": whoever wins this round wins the match. A hush, a heart, one bell, and everything at once
    T.play("a", "bell", [(0, 4, 52), (0, 4, 64)], .5, 0, .5); T.hit("a", "kick", [(1.5, .7), (2, .5), (3.5, .8), (4, .6), (5.25, .9), (5.75, .7)], .8, 0, .15)
    T.play("a", "str", [(2, 5.4, [76, 77])], .16, .3, .5); T.play("a", "choir", [(4, 3.2, [52, 59])], .2, -.2, .6)
    T.hit("a", "tom75", [(7 + k / 8, .3 + .1 * k) for k in range(8)], .7, .2, .1); T.hit("a", "tom140", [(7 + k / 4, .4 + .15 * k) for k in range(4)], .5, -.3, .1)
    T.play("a", "brass", [(8, 1.4, [52, 59, 64, 67])], .34, 0, .3); T.play("a", "bell", [(8, 3, 64)], .4, 0, .5); T.hit("a", "crash", [8], .6, 0, .3); T.hit("a", "kick", [8], 1); T.hit("a", "timp", [8], .8, 0, .3)

def lufs_gain(sig, target):
    """Rough loudness match on the K-weighted mean of the loud blocks."""
    m = hp(sig.mean(0), 90, 1); w = int(.4 * SR); p = np.add.reduceat(m * m, np.arange(0, len(m), w)) / w; p = p[p > p.max() * .05]
    return 10 ** ((target - 10 * np.log10(p.mean())) / 20)
# Layers that only ever play on top of another one can be packed tighter: what is under them hides the difference.
# Below these two numbers the packing noise begins to stick out of the whole mix.
ON_TOP = {"moment_duel", "moment_pulse", "battle_heat", "battle_peak", "romp_heat", "romp_peak", "creep_heat", "creep_peak", "duet_heat", "duet_peak", "mayhem_heat", "mayhem_peak", "swagger_heat", "swagger_peak", "trail_heat", "showdown_decider", "showdown_crown", "boss_rage", "boss_quick_rage", "boss_haunt_rage", "boss_final_rage", "lobby_band"}
def write(name, y, out):
    wavfile.write(f"/tmp/{name}.wav", SR, (np.clip(y.T, -1, 1) * 32767).astype(np.int16)); os.system(f"ffmpeg -v error -y -i /tmp/{name}.wav -c:a libvorbis -q:a {PLAIN.get(name, 1 if name in ON_TOP else 2.5)} -map_metadata -1 -fflags +bitexact -flags:a +bitexact {out}/{name}.ogg")
def boss_quick():
    """A boss that never stops moving: a galop at 176 BPM. Xylophone, snare on every off-beat, tuba out of breath."""
    T = Track(176, 40); A = ["Dm", "Dm", "A7", "A7", "Dm", "Gm", "A7", "Dm"]; B = ["Gm", "Gm", "Dm", "Dm", "Eb", "Eb", "A7", "A7"]; ch = A + A + B + A + ["Bb", "C", "Dm", "Dm", "Bb", "Eo", "A7", "A7"]
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); f5 = r + (6 if c == "Eo" else 7) - (12 if r + 7 > 45 else 0)
        T.play("a", "tuba", [(o, .5, r), (o + 1, .5, f5, .8), (o + 2, .5, r), (o + 3, .5, f5, .8)], .55, 0, .06); T.play("a", "syn", [(o + k / 2, .3, r + 12 * (k % 2)) for k in range(8)], .17, 0, .04)
        T.play("a", "pizz", [(o + k + .5, .3, voice(c, 57)) for k in range(4)], .25, .3, .25)
        T.hit("a", "kick", [o + k for k in range(4)], .62, 0, .02); T.hit("a", "snare", [(o + k + .5, .9 if k % 2 else .7) for k in range(4)], .42, .05); T.hit("a", "hat", [(o + k / 4, .4 + .4 * (k % 4 == 2)) for k in range(16)], .26, -.3)
        if b % 8 == 7: T.hit("a", "snare", [(o + 2 + k / 4, .4 + .08 * k) for k in range(8)], .45); T.hit("a", "wood", [o + 3, o + 3.5], .4, .4)
        if b % 8 == 0: T.hit("a", "crash", [o], .32, .3, .2)
        if 16 <= b < 24: T.play("a", "brass", [(o + x, .3, voice(c, 57)) for x in (0, .5, 1.5, 2, 3)], .17, -.25, .25)
        T.hit("rage", "tom140", [(o + k / 2, .6 + .4 * (k in (0, 3, 6))) for k in range(8)], .32, -.3, .1); T.hit("rage", "tom75", [o, (o + 1.5, .8), (o + 3, .9)], .5, .2, .12)
        T.play("rage", "arp", [(o + k / 4, .22, voice(c, 74, 3)[[0, 1, 2, 1][k % 4]] + 12 * (k % 8 == 6)) for k in range(16)], .2, .35, .25); T.play("rage", "str", [(o + k, .8, [n + 12 for n in voice(c, 62)]) for k in range(4)], .15, -.35, .3)
        if b % 2 == 0: T.play("rage", "bell", [(o, 2, root(c, 62) + 12)], .18, .3, .4)
    tune = """D5:.5 E5:.5 F5:.5 E5:.5 D5:.5 A4:.5 D5:.5 F5:.5 | A5:.5 G#5:.5 A5:.5 F5:.5 D5:1 A4:1 | C#5:.5 D5:.5 E5:.5 D5:.5 C#5:.5 A4:.5 C#5:.5 E5:.5 | G5:.5 F#5:.5 G5:.5 E5:.5 C#5:1 A4:1 |
 D5:.5 E5:.5 F5:.5 G5:.5 A5:.5 F5:.5 D5:.5 F5:.5 | Bb5:.5 A5:.5 G5:.5 F5:.5 G5:.5 D5:.5 Bb4:.5 D5:.5 | C#5:.5 E5:.5 G5:.5 Bb5:.5 A5:.5 G5:.5 E5:.5 C#5:.5 | D5:1 A5:1 D5:1 -:1"""
    for k, g in ((0, 1), (32, .9), (96, 1)):
        m, _ = mel(tune, k); T.play("a", "cel", [(b, l, n + 12) for b, l, n in m], .3 * g, .15, .25); T.play("a", "lead" if k else "clar", m, .23 if k else .3, -.15, .2, .6)
    m, _ = mel("G5:2 D5:1 G5:1 | Bb5:2 A5:1 G5:1 | F5:2 D5:1 F5:1 | A5:3 D5:1 | Eb5:1 G5:1 Bb5:1 Eb6:1 | D6:1 Bb5:1 G5:1 Eb5:1 | C#5:1 E5:1 G5:1 E5:1 | A5:1 G5:1 E5:1 C#5:1", 64)
    T.play("a", "lead", m, .24, 0, .25, .85)
    m, _ = mel("D5:1.5 F5:.5 Bb5:1 F5:1 | E5:1.5 G5:.5 C6:1 G5:1 | F5:.5 A5:.5 D6:.5 A5:.5 F5:.5 A5:.5 D6:1 | A5:1 F5:1 D5:1 A4:1 | D5:1.5 F5:.5 Bb5:1 D6:1 | E5:1 G5:1 Bb5:1 E6:1 | C#6:.5 A5:.5 G5:.5 E5:.5 C#6:.5 A5:.5 G5:.5 E5:.5 | A5:.5 Bb5:.5 A5:.5 G#5:.5 A5:.5 G5:.5 E5:.5 C#5:.5", 128)
    T.play("a", "lead", m, .24, .05, .22, .8); T.play("a", "cel", [(b, l, n + 12) for b, l, n in m], .18, .3, .3)
    return T.render()

def boss_haunt():
    """A boss made of tricks and ghosts: a waltz at 164 BPM on the organ, with a theremin that has lost its way."""
    T = Track(164, 36); A = ["Dm", "Dm", "Eo", "A7", "Dm", "Bb", "A7", "Dm"]; B = ["Gm", "Eb", "Dm", "Dm", "Eb", "Eo", "A7", "A7"]; ch = (A + A + B + A + A + B)[:48]  # 48 bars of three beats
    for b, c in enumerate(ch):
        o = b * 3; r = root(c, 33); f5 = r + (6 if c == "Eo" else 7) - (12 if r + 7 > 45 else 0)
        T.play("a", "tuba", [(o, .9, r if b % 2 == 0 else f5)], .6, 0, .1); T.play("a", "syn", [(o, .7, r)], .2, 0, .05)
        T.play("a", "pizz", [(o + 1, .4, voice(c, 57)), (o + 2, .4, voice(c, 57), .85)], .27, .3, .3); T.play("a", "organ", [(o + 1, .35, voice(c, 62, 4)), (o + 2, .35, voice(c, 62, 4))], .13, -.3, .4)
        T.hit("a", "kick", [o], .75, 0, .03); T.hit("a", "snare", [(o + 1, .6), (o + 2, .8)], .34, .1, .12); T.hit("a", "hat", [(o + k / 2, .4 + .5 * (k % 2)) for k in range(6)], .22, -.3)
        if b % 4 == 3: T.hit("a", "wood", [o + 1, o + 1.5], .32, .4, .3); T.hit("a", "wood2", [o + 2, o + 2.5], .32, .45, .3)
        if b % 8 == 0: T.hit("a", "crash", [o], .3, .3, .3)
        if b % 2 == 0: T.play("a", "choir", [(o, 5.7 if b + 1 < len(ch) and ch[b + 1] == c else 2.8, voice(c, 57))], .13, 0, .6)
        T.hit("rage", "kick", [o + 1, o + 2, (o + 2.5, .8)], .5, 0, .02); T.hit("rage", "timp", [o, (o + 2, .7)], .5, -.2, .3); T.hit("rage", "snare", [(o + k / 4, .3 + .4 * (k % 4 == 0)) for k in range(12)], .28, .2, .12)
        T.play("rage", "str", [(o + k / 2, .4, voice(c, 74, 3)[[0, 2, 1][k % 3]] + 12 * (k > 2)) for k in range(6)], .22, -.35, .35); T.play("rage", "bell", [(o, 2.5, root(c, 62) + 12 * (b % 2))], .2, .4, .5)
    tune = "D5:1.5 E5:.5 F5:1 | A5:2 G#5:1 | G5:1.5 F5:.5 E5:1 | C#5:2 A4:1 | D5:1 F5:1 A5:1 | Bb5:1 A5:1 F5:1 | E5:1 G5:1 C#5:1 | D5:2 -:1"
    m, _ = mel(tune); T.play("a", "organ", [(b, l, [n, n + 12]) for b, l, n in m], .22, 0, .4)
    m, _ = mel(tune, 24); T.play("a", "organ", [(b, l, [n, n + 12]) for b, l, n in m], .2, 0, .4); T.play("a", "cel", [(b + .5, .5, n + 12) for b, l, n in m], .22, .35, .5)
    m, _ = mel(tune, 72); T.play("a", "lead", m, .24, -.1, .3); T.play("a", "brass", [(b, l, n - 12) for b, l, n in m], .18, .25, .3)
    m, _ = mel(tune, 96); T.play("a", "lead", m, .22, -.1, .3); T.play("a", "cel", [(b, l, n + 12) for b, l, n in m], .25, .3, .5); T.play("a", "brass", [(b, l, n - 12) for b, l, n in m], .18, .25, .3)
    for k in (48, 120):
        m, _ = mel("D5:3 | Eb5:2 G5:1 | F5:3 | D5:2 A4:1 | Bb4:1 Eb5:1 G5:1 | Bb5:2 G5:1 | A5:3 | C#5:3", k); T.put("a", ther([((b - k) * T.b, n + 12) for b, l, n in m], 24 * T.b, .1), k, .3, 0, .55)
    return T.render(2.0)

def boss_final():
    """The last boss: the game's own tune, at 144 BPM, with everyone playing and nobody joking. Well, the tuba."""
    T = Track(144, 40); ch = ["Dm", "Dm", "Eb", "A7", "Dm", "Bb", "Eb", "A7"] + THEME_CH + BRIDGE_CH + THEME_CH + ["Bb", "C", "Dm", "Dm", "Gm", "Eo", "A7", "A7"]
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); lo = r - 12 if r > 38 else r
        gal = [(k + x, a) for k in range(4) for x, a in ((0, 1), (.5, .7), (.75, .8))]
        T.play("a", "syn", [(o + x, .22, r, a) for x, a in gal], .34, 0, .04); T.play("a", "tuba", [(o, .9, lo), (o + 1.5, .4, r + 12, .7), (o + 2, .9, lo), (o + 3.5, .4, r + 12, .7)], .5, 0, .07)
        T.hit("a", "kick", [o, (o + .75, .6), o + 1.5, o + 2, (o + 2.75, .6), (o + 3.5, .8)], .72, 0, .02); T.hit("a", "snare", [o + 1, o + 3], .66, 0, .12); T.hit("a", "clap", [o + 3], .25, 0, .2)
        T.hit("a", "hat", [(o + k / 4, [1, .4, .7, .4][k % 4]) for k in range(16)], .28, -.3); T.hit("a", "timp", [o, (o + 3.5, .7)], .5, -.2, .3)
        if b % 8 == 7: T.hit("a", "tom140", [o + 2, o + 2.25], .55, -.4); T.hit("a", "tom100", [o + 2.5, o + 2.75], .55); T.hit("a", "tom75", [o + 3, o + 3.25, o + 3.5, o + 3.75], .6, .3)
        if b % 4 == 0: T.hit("a", "crash", [o], .35, .3, .25)
        T.play("a", "choir", [(o, 3.8, voice(c, 57) + [voice(c, 57)[0] + 12])], .16, 0, .55); T.play("a", "organ", [(o + x, .35, voice(c, 57, 4)) for x in (0, 1.5, 2.5)], .13, .3, .35)
        T.hit("rage", "kick", [(o + k / 4, .7) for k in range(16)], .38, 0, .02); T.hit("rage", "bell2", [o + k for k in range(4)], .22, .35, .15); T.hit("rage", "open", [o + k + .5 for k in range(4)], .18, -.3)
        T.play("rage", "str", [(o + k / 4, .24, voice(c, 74, 3)[[2, 1, 0, 1][k % 4]] + 12, 1 if k % 4 == 0 else .7) for k in range(16)], .2, -.35, .3); T.play("rage", "bell", [(o, 2, root(c, 62)), (o + 2, 2, root(c, 62) + 7)], .22, .4, .5)
        T.play("rage", "choir", [(o + 2, .45, [n + 12 for n in voice(c, 62)]), (o + 3, .45, [n + 12 for n in voice(c, 62)])], .14, .2, .5)
    m, _ = mel("D4:1.5 A4:.5 D5:2 | C#5:1 D5:.5 F5:.5 D5:2 | Eb5:1.5 D5:.5 Bb4:1 G4:1 | A4:3 C#5:1 | D5:1.5 A4:.5 F5:2 | F5:1 D5:.5 F5:.5 Bb5:2 | Bb5:1.5 G5:.5 Eb5:1 G5:1 | A5:3 C#5:1")
    T.play("a", "brass", [(b, l, [n, n - 12]) for b, l, n in m], .24, -.1, .3, .92)
    for k in (32, 96):
        m, _ = mel(THEME, k); T.play("a", "lead", m, .26, 0, .22, .82); T.play("a", "brass", [(b, l, n - 12) for b, l, n in m], .2, -.25, .25, .85)
        if k > 32: T.play("a", "str", [(b, l, n + 12) for b, l, n in m], .2, .3, .35); T.play("a", "bell", [(b, l, n + 12) for b, l, n in m if b % 1 == 0], .1, .4, .4)
    m, _ = mel(BRIDGE, 64); T.put("a", ther([((b - 64) * T.b, n) for b, l, n in m], 32 * T.b), 64, .34, 0, .5); T.play("a", "brass", [(b, l, [n - 12, n - 24]) for b, l, n in m], .19, .2, .3, .92)
    m, _ = mel("D5:1.5 F5:.5 Bb5:2 | E5:1.5 G5:.5 C6:2 | F5:.5 A5:.5 D6:1 C#6:.5 D6:.5 A5:1 | F5:1 E5:1 D5:1 A4:1 | G5:1.5 Bb5:.5 D6:2 | Bb5:1 G5:1 E5:1 G5:1 | A5:.5 C#6:.5 E6:1 D6:.5 C#6:.5 A5:1 | A5:1 G5:1 E5:1 C#5:1", 128)
    T.play("a", "lead", m, .27, 0, .22, .85); T.play("a", "brass", [(b, l, n - 12) for b, l, n in m], .2, -.25, .3, .9)
    return T.render(1.8)

def quest():
    """Between the battles of the solo adventure: 100 BPM, a walking song in F with a map in one hand and a sandwich in the other."""
    T = Track(100, 32, swing=.25); A = ["F", "F", "Bb", "F", "Dm", "Gm", "C", "F"]; B = ["Dm", "A7", "Dm", "Bb", "F", "Gm", "Eo", "A7"]; ch = A + A + B + ["Bb", "C", "F", "Dm", "Bb", "C", "F", "F"]
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); f5 = r + (6 if c == "Eo" else 7) - (12 if r + 7 > 45 else 0)
        T.play("a", "tuba", [(o, .7, r), (o + 2, .7, f5)] + ([(o + 3, .4, f5 + 2 if c in ("F", "C", "Bb") else f5 + 1, .6)] if b % 2 else []), .42, 0, .1)
        T.play("a", "pizz", [(o + 1, .4, voice(c, 57)), (o + 3, .4, voice(c, 57), .9), (o + 3.5, .3, voice(c, 57)[1:], .5)], .3, .3, .35)
        T.hit("a", "kick", [(o, .8), (o + 2, .6)], .4, 0, .04); T.hit("a", "ghost", [(o + 1, 1), (o + 3, 1), (o + 3.5, .6)], .28, .1, .15); T.hit("a", "wood", [(o + k + .5, .6) for k in (0, 2)], .18, -.4, .3); T.hit("a", "wood2", [o + 1.5], .16, -.4, .3)
        if b >= 8: T.play("a", "str", [(o, 3.9, voice(c, 57))], .14, -.3, .5)
        if b >= 24: T.play("a", "cel", [(o + k / 2, .5, voice(c, 74, 3)[[0, 1, 2, 1][k % 4]]) for k in range(8)], .13, .4, .5)
    tune = "C5:1.5 D5:.5 F5:1 A5:1 | G5:.5 F5:.5 D5:1 C5:2 | D5:1 F5:.5 G5:.5 A5:1 Bb5:1 | A5:3 -:1 | F5:1 E5:.5 D5:.5 A5:1 F5:1 | G5:1 D5:.5 G5:.5 Bb5:1 A5:1 | G5:1 E5:.5 F5:.5 G5:1 C5:1 | F5:2 -:2"
    m, _ = mel(tune); T.play("a", "clar", m, .32, -.1, .35, .85)
    m, _ = mel(tune, 32); T.play("a", "clar", m, .27, -.2, .35, .85); T.play("a", "cel", [(b, l, n + 12) for b, l, n in m], .22, .3, .45); T.play("a", "brass", [(b, l, n - 12) for b, l, n in m], .1, .2, .4, .9)
    m, _ = mel("A5:2 F5:1 D5:1 | E5:1.5 G5:.5 C#5:2 | D5:1 E5:1 F5:1 A5:1 | Bb5:3 A5:1 | A5:2 F5:1 C5:1 | D5:1.5 Bb4:.5 D5:1 G5:1 | Bb5:2 G5:1 E5:1 | A5:2 C#5:2", 64); T.put("a", ther([((b - 64) * T.b, n) for b, l, n in m], 32 * T.b, .09), 64, .24, 0, .5)
    m, _ = mel("D5:1 F5:1 Bb5:1.5 A5:.5 | G5:1 E5:1 C5:2 | A5:1.5 G5:.5 F5:1 C5:1 | D5:1 F5:1 A5:2 | Bb5:1 A5:.5 G5:.5 F5:1 D5:1 | E5:1 G5:1 C6:1.5 Bb5:.5 | A5:1 F5:.5 G5:.5 F5:2 | -:4", 96); T.play("a", "clar", m, .28, -.15, .35, .85); T.play("a", "brass", [(b, l, n - 12) for b, l, n in m], .11, .2, .4, .9)
    return T.render(1.6)

def duet():
    """2v2, 138 BPM, 16 bars in F: two of everything. The brass on the left asks, the clarinets on the right answer, and at the end they play together."""
    ch = ["F", "F", "Bb", "C", "Dm", "Gm", "C", "F", "F", "F", "Bb", "Bb", "Gm", "Eo", "C", "C"]; T = Track(138, 16)
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); f5 = r + (6 if c == "Eo" else 7) - (12 if r + 7 > 45 else 0)
        T.play("base", "tuba", [(o, .8, r), (o + 1, .4, r + 12, .6), (o + 2, .8, f5), (o + 3, .4, r + 12, .6), (o + 3.5, .4, f5, .7)], .5, 0, .06)
        T.play("base", "pizz", [(o + x, .35, voice(c, 57)) for x in (.5, 1.5)], .24, -.45, .2); T.play("base", "pizz", [(o + x, .35, voice(c, 62)) for x in (2.5, 3.5)], .24, .45, .2)
        T.hit("base", "kick", [o, o + 2, (o + 2.75, .5)], .72, 0, .02); T.hit("base", "hat", [(o + k / 2, 1 if k % 2 else .55) for k in range(8)], .34, -.2)
        T.hit("base", "snare", [(o + x, a) for x, a in [(1, .8), (1.5, .4), (1.75, .4)]], .5, -.4, .12); T.hit("base", "snare", [(o + x, a) for x, a in [(3, .8), (3.5, .4), (3.75, .5)]], .5, .4, .12)
        if b % 8 == 0: T.hit("base", "crash", [o], .28, .2, .2)
        v = voice(c, 65, 3)
        T.play("heat", "arp", [(o + k / 4, .22, v[k % 3] + (12 if k % 8 == 6 else 0), 1 if k % 4 == 0 else .7) for k in range(16)], .2, .3 if b % 2 else -.3, .2); T.play("heat", "syn", [(o + k / 2, .35, root(c, 38) + (12 if k % 2 else 0)) for k in range(8)], .2, 0, .04)
        T.hit("heat", "clap", [o + 1, o + 1.5, o + 3], .3, 0, .2); T.hit("heat", "timp", [o, (o + 1.5, .6), (o + 2, .8), (o + 3.5, .7)], .42, 0, .25); T.play("heat", "choir", [(o, 3.7, voice(c, 57))], .12, 0, .5)
    ask, _ = mel("C5:.5 F5:.5 A5:1 -:2 | A5:.5 C6:.5 A5:1 -:2 | Bb5:.5 D6:.5 Bb5:1 -:2 | G5:.5 Bb5:.5 E5:1 -:2 | D5:.5 F5:.5 A5:1 -:2 | G5:.5 Bb5:.5 D6:1 -:2 | C6:.5 Bb5:.5 G5:1 -:2 | F5:1.5 C5:.5 F5:1 -:1")
    ans, _ = mel("-:2 A5:.5 G5:.5 F5:1 | -:2 F5:.5 G5:.5 A5:1 | -:2 D6:.5 C6:.5 Bb5:1 | -:2 C6:.5 Bb5:.5 G5:1 | -:2 A5:.5 G5:.5 F5:1 | -:2 D6:.5 Bb5:.5 G5:1 | -:2 E5:.5 G5:.5 C6:1 | -:3 C6:1")
    T.play("mid", "brass", [(b, l, [q - 12, q]) for b, l, q in ask], .2, -.5, .25, .8); T.play("mid", "clar", ans, .3, .5, .25, .8); T.play("mid", "organ", [(b, l, q - 12) for b, l, q in ans], .15, .45, .25, .75)
    both, _ = mel("F5:1.5 G5:.5 A5:1 C6:1 | D6:1.5 C6:.5 A5:2 | Bb5:1.5 A5:.5 Bb5:1 D6:1 | F6:1.5 D6:.5 Bb5:2 | G5:1 Bb5:1 D6:1 G6:1 | E6:1.5 Bb5:.5 G5:2 | C6:.5 C6:.25 C6:.25 E6:1 C6:.5 C6:.25 C6:.25 G5:1 | C6:1 Bb5:1 G5:1 E5:1", 32)
    third = {77: 72, 79: 74, 81: 77, 84: 81, 86: 82, 82: 79, 89: 86, 91: 86, 88: 82, 76: 72}
    T.play("mid", "lead", both, .22, -.35, .25, .85); T.play("mid", "clar", [(b, l, third.get(q, q - 4)) for b, l, q in both], .26, .4, .25, .85); T.play("mid", "brass", [(b, l, q - 12) for b, l, q in both], .15, -.2, .3, .85)
    peak(T, ch)
    return T.render()

def mayhem():
    """Chaos, 138 BPM, 16 bars: somebody keeps turning the pages. Every two bars another kind of music, and all of it is the same tune."""
    ch = ["Dm", "A7", "Dm", "A7", "Gm", "Eb", "A7", "A7", "Dm", "Eb", "Dm", "Eb", "Bb", "Gm", "Eo", "A7"]; T = Track(138, 16)
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); f5 = r + (6 if c == "Eo" else 7) - (12 if r + 7 > 45 else 0); kind = b // 2 % 4
        if kind == 0:    # a polka in a hurry
            T.play("base", "tuba", [(o + k, .4, r if k % 2 == 0 else f5) for k in range(4)], .55, 0, .06); T.play("base", "organ", [(o + k + .5, .25, voice(c, 62)) for k in range(4)], .17, .3, .2); T.hit("base", "kick", [o + k for k in range(4)], .7, 0, .02); T.hit("base", "snare", [o + k + .5 for k in range(4)], .5)
        elif kind == 1:  # a detective, half as fast
            T.play("base", "syn", [(o, .7, r), (o + 1.5, .4, r + 12, .7), (o + 2.5, 1.2, f5)], .4, 0, .04); T.hit("base", "kick", [o, (o + 1.5, .6)], .8, 0, .02); T.hit("base", "snare", [o + 2], .7, 0, .25); T.hit("base", "snap", [o + 1, o + 3], .4, .3, .3); T.hit("base", "hat", [(o + k / 2, .8 if k % 2 else .5) for k in range(8)], .3, -.3)
        elif kind == 2:  # a samba on kitchen things
            T.play("base", "tuba", [(o + x, .35, m) for x, m in [(0, r), (.75, r), (1, f5), (2, r), (2.75, r), (3, f5)]], .5, 0, .06); T.hit("base", "bell2", [o, (o + .75, .7), o + 1.5, (o + 2.5, .8), (o + 3.25, .7)], .3, .4, .15); T.hit("base", "wood", [(o + k / 4, .4 + .6 * (k % 3 == 0)) for k in range(16)], .3, -.4, .15); T.hit("base", "kick", [o, (o + .75, .6), o + 2, (o + 2.75, .6)], .72, 0, .02); T.hit("base", "tom140", [o + 1, (o + 3, .8), (o + 3.5, .7)], .5, .2)
        else:            # and everything falls down the stairs
            T.play("base", "pizz", [(o + k / 2, .4, r + 24 - k * 2 + (k % 2)) for k in range(8)], .6, -.2, .2); T.play("base", "tuba", [(o, 1.2, r), (o + 3, .8, r - 1 if r > 33 else r + 1)], .55, 0, .06); T.hit("base", "tom140", [o + .5, o + 1], .5, -.4); T.hit("base", "tom100", [o + 1.5, o + 2], .5); T.hit("base", "tom75", [o + 2.5, o + 3], .6, .4); T.hit("base", "kick", [o], .8); T.hit("base", "snare", [(o + 3 + k / 4, .5 + .12 * k) for k in range(4)], .5)
        if b % 2 == 0: T.hit("base", "crash", [(o, .8)], .24, .3, .2)
        v = voice(c, 74, 3)
        T.play("heat", "arp", [(o + k / 4, .2, v[(k * (1 + b % 2)) % 3] + (12 if k % 5 == 0 else 0), 1 if k % 3 == 0 else .65) for k in range(16)], .2, -.35, .2); T.play("heat", "syn", [(o + k / 4, .18, root(c, 38) + (12 if k % 5 == 4 else 0), 1 if k % 4 == 0 else .65) for k in range(16)], .18, 0, .03)
        T.hit("heat", "hat", [(o + k / 4, .4 + .5 * (k % 2)) for k in range(16)], .26, .35); T.hit("heat", "clap", [o + 1, o + 3], .3, 0, .2); T.hit("heat", "timp", [o, (o + .75, .6), (o + 2.5, .8), (o + 3.25, .7)], .45, 0, .25); T.play("heat", "brass", [(o + x, .25, voice(c, 57)) for x in (1.5, 2.75, 3.25)], .15, .3, .25)
    parts = [("organ", 0, "D5:.5 A4:.25 D5:.25 F5:.5 E5:.25 D5:.25 C#5:.5 D5:.5 E5:.5 A4:.5 | C#5:.5 E5:.25 G5:.25 A5:.5 G5:.25 E5:.25 C#5:.5 E5:.5 A5:1"), ("clar", 8, "D5:1.5 F5:.5 E5:1 D5:1 | C#5:1.5 D5:.5 E5:2"), ("cel", 16, "G5:.75 Bb5:.75 D6:.5 Bb5:.75 G5:.75 F#5:.5 | Eb5:.75 G5:.75 Bb5:.5 G5:.75 Eb5:.75 D5:.5"), ("lead", 24, "A5:.5 G5:.5 F5:.5 E5:.5 D5:.5 C#5:.5 Bb4:.5 A4:.5 | A5:.25 A5:.25 A5:.5 A5:1 -:2"),
             ("brass", 32, "D5:.5 D5:.5 F5:1 E5:.5 D5:.5 A5:1 | Eb5:.5 Eb5:.5 G5:1 F5:.5 Eb5:.5 Bb5:1"), ("bell", 40, "D5:1.5 F5:.5 A5:1 D6:1 | Eb5:1.5 G5:.5 Bb5:2"), ("clar", 48, "D6:.75 Bb5:.75 F5:.5 Bb5:.75 D6:.75 F5:.5 | D6:.75 Bb5:.75 G5:.5 Bb5:.75 D6:.75 G5:.5"), ("lead", 56, "E6:.5 D6:.5 C#6:.5 Bb5:.5 A5:.5 G5:.5 F5:.5 E5:.5 | A4:.5 C#5:.5 E5:.5 G5:.5 A5:.5 C#6:.5 E6:1")]
    for k, (who, at, s) in enumerate(parts): m, _ = mel(s, at); g = {"organ": .24, "clar": .3, "cel": .4, "lead": .25, "brass": .28, "bell": .26}[who]; T.play("mid", who, m, g, [-.3, .3, 0, -.1][k % 4], .25, .85); T.play("mid", "pizz", [(b, l, q - 12) for b, l, q in m], .22, [.3, -.3][k % 2], .2)
    peak(T, ch)
    return T.render()

def swagger():
    """Golden Hat, 138 BPM, 16 bars: whoever wears it walks like this. A tango with castanets, and something glitters."""
    ch = ["Dm", "Dm", "A7", "A7", "A7", "A7", "Dm", "Dm", "Gm", "Gm", "Dm", "Dm", "Eb", "Eb", "A7", "A7"]; T = Track(138, 16)
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); f5 = r + 7 - (12 if r + 7 > 45 else 0)
        T.play("base", "tuba", [(o, 1.2, r), (o + 1.5, .4, f5, .8), (o + 2, .8, r + 12, .9), (o + 3, .8, f5, .9)], .52, 0, .06); T.play("base", "pizz", [(o, .6, voice(c, 50)), (o + 1.5, .3, voice(c, 57), .8), (o + 2, .5, voice(c, 57)), (o + 3, .5, voice(c, 57))], .28, .25, .2)
        T.hit("base", "kick", [o, (o + 1.5, .7), (o + 3, .6)], .78, 0, .02); T.hit("base", "snare", [(o + 2, .9)] + ([(o + 3.5 + k / 6, .3 + .12 * k) for k in range(3)] if b % 2 else []), .55, .05, .15); T.hit("base", "snap", [o + 1, o + 3], .3, .3, .3)
        T.hit("base", "wood", [(o + x, a) for x, a in [(.5, .5), (.66, .5), (.83, .6), (1, 1), (2.5, .7), (3, .6), (3.5, .7)]], .3, -.4, .2); T.hit("base", "hat", [(o + k / 2, .7 if k % 2 else .45) for k in range(8)], .26, -.2)
        if b % 8 == 0: T.hit("base", "crash", [o], .26, .2, .2)
        v = voice(c, 74, 3)
        T.play("heat", "cel", [(o + k / 4, .3, v[[0, 1, 2, 1, 2, 0, 1, 2][k % 8]] + (12 if k % 8 > 4 else 0), 1 if k % 4 == 0 else .6) for k in range(16)], .16, .4, .4); T.play("heat", "syn", [(o + x, .3, root(c, 38)) for x in (0, .5, 1.5, 2, 2.5, 3, 3.5)], .22, 0, .04)
        T.hit("heat", "timp", [o, (o + 1.5, .7), (o + 2, .6), (o + 3, .9)], .45, 0, .25); T.hit("heat", "clap", [o + 1.5, o + 2, o + 3], .28, -.1, .2); T.play("heat", "str", [(o + k / 2, .4, v[k % 3] - 12) for k in range(8)], .17, -.35, .3); T.play("heat", "brass", [(o, .3, voice(c, 57)), (o + 1.5, .3, voice(c, 57)), (o + 3, .6, voice(c, 57))], .15, .2, .3)
    m, _ = mel("A5:1.5 G#5:.25 A5:.25 F5:1 D5:1 | D5:.5 E5:.5 F5:.5 G5:.5 A5:2 | G5:1.5 F#5:.25 G5:.25 E5:1 C#5:1 | A4:.5 C#5:.5 E5:.5 G5:.5 Bb5:2 | A5:1.5 G5:.5 E5:1 C#5:1 | Bb5:1 A5:.5 G5:.5 E5:2 | F5:.5 E5:.25 F5:.25 A5:1 D6:1 A5:1 | F5:.5 D5:.5 -:.5 D5:.5 D5:1 -:1")
    T.play("mid", "clar", m, .3, -.15, .3, .85); T.play("mid", "brass", [(b, l, q - 12) for b, l, q in m], .16, .2, .3, .8)
    m, _ = mel("D6:1.5 C#6:.25 D6:.25 Bb5:1 G5:1 | G5:.5 A5:.5 Bb5:.5 C6:.5 D6:2 | A5:1.5 G#5:.25 A5:.25 F5:1 D5:1 | D5:.5 F5:.5 A5:.5 D6:.5 F6:2 | Eb6:1 D6:.5 C6:.5 Bb5:1 G5:1 | Bb5:.5 G5:.5 Eb5:1 G5:.5 Bb5:.5 Eb6:1 | E6:1 C#6:1 A5:.5 G5:.5 E5:1 | A5:.5 A5:.25 A5:.25 A5:1 -:.5 C#5:.5 E5:.5 G5:.5", 32)
    T.play("mid", "lead", m, .23, -.1, .28, .85); T.play("mid", "clar", [(b, l, q - 12) for b, l, q in m], .2, .3, .3, .85); T.play("mid", "bell", [(b, l, q + 12) for b, l, q in m if b % 4 == 0], .1, .4, .5)
    peak(T, ch)
    return T.render()

def trail():
    """The adventure's battles, 138 BPM, 16 bars: the walking song breaks into a gallop."""
    ch = ["Dm", "Dm", "C", "C", "Bb", "Bb", "A7", "A7", "Dm", "F", "C", "Gm", "Bb", "Gm", "A7", "A7"]; T = Track(138, 16)
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); f5 = r + 7 - (12 if r + 7 > 45 else 0)
        for k in range(4): T.play("base", "syn", [(o + k, .4, r), (o + k + .5, .2, r, .7), (o + k + .75, .2, r + (12 if k == 3 else 0), .8)], .34, 0, .04)  # the gallop
        T.play("base", "tuba", [(o, .8, r), (o + 2, .8, f5)], .45, 0, .06); T.play("base", "pizz", [(o + x, .3, voice(c, 57), a) for x, a in [(0, 1), (.5, .6), (.75, .7), (2, 1), (2.5, .6), (2.75, .7)]], .22, .35, .2)
        T.hit("base", "kick", [o, o + 1, o + 2, o + 3], .66, 0, .02); T.hit("base", "snare", [o + 1, o + 3], .6); T.hit("base", "ghost", [(o + k + x, a) for k in range(4) for x, a in ((.5, .6), (.75, .9))], .5, .15); T.hit("base", "wood2", [(o + k + x, a) for k in range(4) for x, a in ((0, .5), (.5, .8), (.75, .6))], .22, -.4, .2)
        if b % 8 == 0: T.hit("base", "crash", [o], .28, .2, .2)
        if b % 8 == 7: T.hit("base", "tom140", [o + 2, o + 2.5], .5, -.3); T.hit("base", "tom100", [o + 3], .5); T.hit("base", "tom75", [o + 3.5], .6, .3)
        v = voice(c, 74, 3)
        T.play("heat", "str", [(o + k / 4, .22, v[[0, 1, 2, 1][k % 4]], 1 if k % 4 == 0 else .7) for k in range(16)], .2, -.35, .25); T.play("heat", "choir", [(o, 3.8, voice(c, 57))], .14, 0, .5); T.hit("heat", "timp", [o, (o + .75, .6), (o + 2, .9), (o + 2.75, .6)], .45, 0, .25)
        T.play("heat", "brass", [(o + x, l, voice(c, 57)) for x, l in ((0, .4), (.75, .2), (1, .9), (2.75, .2), (3, .8))], .15, .3, .3); T.hit("heat", "snare", [(o + k / 4, .6 if k % 8 in (0, 3, 6) else .25) for k in range(16)], .26, .2, .12)
    m, _ = mel("D5:1 A5:1.5 G5:.25 F5:.25 E5:.5 F5:.5 | D5:.5 E5:.5 F5:.5 A5:.5 D6:2 | C6:1 G5:1.5 F5:.25 E5:.25 D5:.5 E5:.5 | C5:.5 D5:.5 E5:.5 G5:.5 C6:2 | Bb5:1 F5:1.5 E5:.25 D5:.25 C5:.5 D5:.5 | Bb4:.5 D5:.5 F5:.5 Bb5:.5 D6:2 | C#6:1 A5:1 E6:1 C#6:1 | A5:1 -:.5 A5:.25 A5:.25 A5:1 -:1")
    T.play("mid", "brass", [(b, l, [q, q - 12]) for b, l, q in m], .22, -.15, .3, .88); T.play("mid", "lead", m, .15, .15, .25, .85)
    m, _ = mel("F6:1.5 E6:.5 D6:1 A5:1 | C6:1.5 A5:.5 F5:2 | E6:1.5 D6:.5 C6:1 G5:1 | Bb5:1.5 D6:.5 G5:2 | D6:1.5 C6:.5 Bb5:1 F5:1 | Bb5:.5 A5:.5 G5:.5 A5:.5 Bb5:1 D6:1 | C#6:.5 D6:.5 E6:1 C#6:.5 D6:.5 E6:1 | G6:1 E6:1 C#6:1 A5:1", 32)
    T.play("mid", "lead", m, .22, 0, .3, .88); T.play("mid", "str", [(b, l, q - 12) for b, l, q in m], .24, -.3, .35, .95); T.play("mid", "bell", [(b, l, q) for b, l, q in m if b % 4 == 0], .13, .4, .5)
    return T.render()

def ball():
    """Cauldron Ball: a marching band that has had too much sugar, 160 BPM in F, with claps, a whistle and a cowbell."""
    T = Track(160, 32); A = ["F", "F", "Bb", "F", "Dm", "Gm", "C", "F"]; B = ["Bb", "F", "Gm", "Dm", "Bb", "Eo", "C", "C"]; ch = A + A + B + A
    for b, c in enumerate(ch):
        o = b * 4; r = root(c, 33); f5 = r + (6 if c == "Eo" else 7) - (12 if r + 7 > 45 else 0)
        T.play("a", "tuba", [(o, .6, r), (o + 1, .5, f5, .8), (o + 2, .6, r), (o + 2.5, .4, r, .6), (o + 3, .5, f5, .9)], .52, 0, .06)
        T.play("a", "brass", [(o + x, .28, voice(c, 57)) for x in ((.5, 1.5, 2.5, 3.5) if b % 2 else (.5, 1.5, 3, 3.5))], .16, -.25, .22)
        T.hit("a", "kick", [o, o + 1, o + 2, o + 3], .6, 0, .02); T.hit("a", "snare", [(o + k / 4, .85 if k in (4, 12) else .5 if k in (3, 6, 10, 14, 15) else .22) for k in range(16)], .36, .1)
        T.hit("a", "wood", [(o + x, v) for x, v in ((0, 1), (.75, .7), (1.5, .8), (2.5, .7), (3, .9), (3.5, .5))], .2, .45, .15); T.hit("a", "hat", [(o + k / 2, .7 if k % 2 else .4) for k in range(8)], .24, -.35)
        if b % 4 == 3: T.hit("a", "tom140", [o + 2, o + 2.5, (o + 3, .9)], .35, -.3, .12); T.hit("a", "tom75", [o + 3.5], .45, .2, .12)
        if b % 8 == 0: T.hit("a", "crash", [o], .32, .3, .2)
        if 16 <= b < 24: T.play("a", "str", [(o, 3.9, voice(c, 62))], .13, -.3, .45); T.play("a", "pizz", [(o + k / 2, .3, voice(c, 69, 3)[[0, 1, 2, 1][k % 4]]) for k in range(8)], .2, .35, .25)
    tune = "F5:.5 F5:.25 F5:.25 A5:.5 C6:.5 A5:1 F5:1 | G5:.5 A5:.5 G5:.5 F5:.5 C5:2 | D5:.5 F5:.5 Bb5:1 A5:.5 G5:.5 F5:.5 D5:.5 | C5:.5 F5:.5 A5:1 A5:1 -:1 | A5:.5 A5:.25 A5:.25 F5:.5 D5:.5 F5:1 A5:1 | Bb5:.5 A5:.5 G5:.5 F5:.5 G5:1 D5:1 | E5:.5 G5:.5 C6:.5 Bb5:.5 G5:.5 E5:.5 D5:.5 E5:.5 | F5:1 C5:.5 C5:.5 F5:1 -:1"
    for k, g in ((0, .85), (32, 1), (96, 1)):
        m, _ = mel(tune, k); T.play("a", "lead" if k else "clar", m, (.21 if k else .3) * g, -.1, .22, .75)
        if k: T.play("a", "cel", [(b, l, n + 12) for b, l, n in m], .15, .3, .3); T.play("a", "brass", [(b, l, n - 12) for b, l, n in m], .13, .2, .25, .8)
    m, _ = mel("D6:1.5 C6:.5 Bb5:1 A5:1 | C6:2 A5:1 F5:1 | Bb5:1.5 A5:.5 G5:1 D5:1 | F5:2 D5:2 | D5:1 F5:1 Bb5:1 D6:1 | E5:1 G5:1 Bb5:1 E6:1 | E6:.5 C6:.5 G5:.5 C6:.5 E6:.5 C6:.5 G5:.5 C6:.5 | C6:.5 Bb5:.5 A5:.5 G5:.5 F5:.5 E5:.5 D5:.5 E5:.5", 64)
    T.play("a", "lead", m, .22, 0, .25, .85); T.hit("a", "snare", [(94 + k / 4, .4 + .08 * k) for k in range(8)], .42)
    return T.render(1.2)

def s_quest_won(T):    # the whole adventure
    m, _ = mel("F5:.5 F5:.25 F5:.25 A5:.5 C6:1 A5:.5 Bb5:.5 C6:.5 | D6:1 C6:.5 Bb5:.5 C6:1 G5:1 | A5:.5 Bb5:.5 C6:.5 D6:.5 E6:1 C6:1 | F6:4")
    T.play("a", "lead", m, .2, 0, .3, .85); T.play("a", "brass", [(b, l, [n - 12]) for b, l, n in m], .25, -.2, .3, .9); T.play("a", "bell", [(b, l, n) for b, l, n in m if b % 1 == 0], .1, .4, .5)
    for b, l, c in [(0, 2, "F"), (2, 2, "F"), (4, 2, "Bb"), (6, 2, "C"), (8, 2, "F"), (10, 2, "C"), (12, 4, "F")]:
        T.play("a", "tuba", [(b, .8, root(c, 33)), (b + 1, .8, root(c, 33) + (0 if l > 2 else 7))], .5); T.play("a", "choir", [(b, l * .95, voice(c, 57))], .16, 0, .5); T.hit("a", "timp", [b], .5, -.2, .3)
    T.hit("a", "snare", [(k / 2, .8 if k % 2 == 0 else .5) for k in range(24)] + [(11 + k / 4, .5 + .1 * k) for k in range(4)], .35); T.hit("a", "kick", list(range(13)), .55); T.hit("a", "crash", [0, 8, 12], .35, .3, .3)
    T.play("a", "cel", [(12 + k / 4, .5, 77 + [0, 4, 7, 12, 16, 19, 24][k % 7]) for k in range(14)], .2, .3, .5)
def s_quest_over(T):   # the walking song, on its last legs
    m, _ = mel("C5:1 D5:.5 F5:1 E5:.5 | D5:1 C#5:1 C5:2"); m = [(b * 1.0, l, n) for b, l, n in m]
    T.play("a", "clar", m, .34, -.1, .4, .9); T.play("a", "tuba", [(0, .8, 41), (1.5, .8, 38), (3, .8, 34), (4, .8, 33), (5, 2.5, 29)], .5, 0, .15); T.play("a", "pizz", [(5, 1, [53, 57, 60])], .5, .2, .4); T.hit("a", "wood2", [6.5, (6.75, .6), (6.9, .4)], .35, .3, .4)

PLAIN = {"moment_pulse": 0, "quest": 2, "draft": 2}  # a heartbeat has nothing to lose, and the walking song never plays under a fight
def make(job):
    name, out = job
    if name in LAYERED:  # the layers share one gain, set by the ones always meant to be heard together
        f, core, target = LAYERED[name]; B = f()
        if name in ("battle", "romp", "creep", "duet", "mayhem", "swagger", "trail"): B["mid"] *= 1.35
        if name in ("duet", "mayhem", "swagger", "trail"):  # drums round off a little, so that the rest can be as loud as in the older tunes
            top = .5 * np.abs(sum(B[k] for k in core)).max(); B = {k: top * np.tanh(y / top) for k, y in B.items()}
        full = sum(B[k] for k in core); g = lufs_gain(full, target); g *= min(1, .93 / np.abs(full * g).max())
        for k, y in B.items(): write(f"{name}_{k}", y * g, out)
        return
    if name in LOOPS: f, target = LOOPS[name]; y = f()["a"]
    else:
        y = sting(*STINGS[name])["a"]; k = int(.3 * SR); y[:, -k:] *= np.linspace(1, 0, k); target = -17
    y = y * lufs_gain(y, target); write(name, np.tanh(y / .93) * .93 if np.abs(y).max() > .93 else y, out)
LAYERED = {"moment": (moment, ["duel"], -20.5), "battle": (battle, ["base", "mid", "heat"], -17), "romp": (romp, ["base", "mid", "heat"], -17), "creep": (creep, ["base", "mid", "heat"], -17),
    "duet": (duet, ["base", "mid", "heat"], -17), "mayhem": (mayhem, ["base", "mid", "heat"], -17), "swagger": (swagger, ["base", "mid", "heat"], -17), "trail": (trail, ["base", "mid", "heat"], -17), "showdown": (showdown, ["a"], -18), "lobby": (lobby, ["a"], -20), "boss": (boss, ["a"], -18), "boss_quick": (boss_quick, ["a"], -18), "boss_haunt": (boss_haunt, ["a"], -18), "boss_final": (boss_final, ["a"], -17.5)}
LOOPS = {"draft": (draft, -21), "quest": (quest, -21), "ball": (ball, -18)}
STINGS = {"sting_point": (150, 3, 0.4, s_point), "sting_decider": (150, 3, 0.4, s_decider), "sting_win_close": (150, 2, 1.0, s_win_close), "sting_win_clean": (150, 2, 1.0, s_win_clean), "sting_lose_close": (150, 2, 1.0, s_lose_close), "sting_lose_flat": (150, 2, 1.0, s_lose_flat), "sting_duel": (138, 1, 1.0, s_duel), "sting_win": (150, 1, 3, s_win), "sting_lose": (150, 2, 1.2, s_lose), "sting_draw": (150, 1, 2.2, s_draw), "sting_match": (138, 4, 2.5, s_match), "sting_quest_won": (126, 4, 2.0, s_quest_won), "sting_quest_over": (116, 2, 1.2, s_quest_over)}
if __name__ == "__main__":
    from multiprocessing import Pool
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    with Pool(4) as p: p.map(make, [(n, out) for n in [*LAYERED, *LOOPS, *STINGS]], 1)
