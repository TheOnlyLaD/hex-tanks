"""Small synthesis toolkit shared by sfx.py and music.py. Mono float arrays at 44.1 kHz unless noted."""
import numpy as np
from scipy import signal
from scipy.io import wavfile
SR = 44100
rng = np.random.default_rng(7)

def t_(d): return np.arange(int(d * SR)) / SR
def noise(d): return rng.uniform(-1, 1, int(d * SR))
def mtof(m): return 440.0 * 2 ** ((np.asarray(m, float) - 69) / 12)

def curve(d, *pts):
    """Breakpoints (time 0..1, value), geometric between positive values."""
    x = np.linspace(0, 1, int(d * SR))
    xs, ys = zip(*pts)
    if min(ys) > 0: return np.exp(np.interp(x, xs, np.log(ys)))
    return np.interp(x, xs, ys)

def phase(f): return 2 * np.pi * np.cumsum(f) / SR
def osc(f, kind="sin", harm=None):
    """Band-limited oscillator. f is a frequency array."""
    f = np.asarray(f, float); p = phase(f)
    if kind == "sin": return np.sin(p)
    top = int(min(harm or 40, 16000 / max(20, f.min())))
    out = np.zeros_like(p)
    for n in range(1, max(2, top + 1)):
        if kind == "saw": a = 1 / n
        elif kind == "sqr": a = 1 / n if n % 2 else 0
        elif kind == "tri": a = (-1) ** ((n - 1) // 2) / n ** 2 if n % 2 else 0
        elif kind == "pulse": a = np.sin(np.pi * n * 0.2) / n
        if a: out += a * np.sin(n * p) * (n * f < 17000)
    return out * 0.7

def env(d, a=0.003, tau=None, r=0.01, power=None):
    """Attack, exponential decay (tau seconds), short release so nothing clicks."""
    n = int(d * SR); t = np.arange(n) / SR
    e = np.minimum(1, t / max(a, 1e-4))
    if tau: e = e * np.exp(-np.maximum(0, t - a) / tau)
    if power: e = e * (1 - t / d) ** power
    k = min(n, int(r * SR))
    if k: e[-k:] *= np.linspace(1, 0, k)
    return e

def filt(x, kind, fc, order=2):
    fc = np.clip(np.asarray(fc, float), 15, 20000)
    return signal.sosfilt(signal.butter(order, fc, kind, fs=SR, output="sos"), x)
def lp(x, f, o=2): return filt(x, "low", f, o)
def hp(x, f, o=2): return filt(x, "high", f, o)
def bp(x, a, b, o=2): return filt(x, "band", [a, b], o)

def sweep(x, fc, q=1.2, kind="low", hop=64):
    """Filter whose cutoff follows the array fc (state-variable, block-wise coefficients)."""
    out = np.zeros_like(x); zi = np.zeros((1, 2))
    for i in range(0, len(x), hop):
        w = 2 * np.pi * min(max(fc[min(i, len(fc) - 1)], 20), 18000) / SR
        al = np.sin(w) / (2 * q); c = np.cos(w)
        if kind == "low": b = [(1 - c) / 2, 1 - c, (1 - c) / 2]
        elif kind == "high": b = [(1 + c) / 2, -(1 + c), (1 + c) / 2]
        else: b = [al, 0, -al]
        sos = np.array([[*b, 1 + al, -2 * c, 1 - al]]) / (1 + al); sos[0, 3] = 1
        out[i:i + hop], zi = signal.sosfilt(sos, x[i:i + hop], zi=zi)
    return out

def drive(x, k): return np.tanh(x * k) / np.tanh(k)
def mix(*parts):
    """Each part is an array or (start seconds, array, gain)."""
    ps = [(0, p, 1) if isinstance(p, np.ndarray) else (*p, 1)[:3] for p in parts]
    n = max(int(s * SR) + len(a) for s, a, _ in ps); out = np.zeros(n)
    for s, a, g in ps: i = int(s * SR); out[i:i + len(a)] += a * g
    return out

def bell(f, d, tau=None, bright=1.0):
    t = t_(d); tau = tau or d / 4; out = np.zeros_like(t)
    for r, a, k in [(1, 1, 1), (2.0, .55, .7), (3.01, .35, .5), (4.17, .28, .38), (5.43, .2, .26), (6.79, .14, .2), (9.1, .08, .12)]:
        if f * r < 17000: out += a * (bright if r > 1 else 1) * np.sin(2 * np.pi * f * r * t) * np.exp(-t / (tau * k))
    return out * env(d, .001) * .5
def celesta(f, d, tau=.35):
    t = t_(d)
    return (np.sin(2 * np.pi * f * t) * np.exp(-t / tau) + .35 * np.sin(2 * np.pi * f * 4 * t) * np.exp(-t / (tau * .25)) + .18 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t / (tau * .6))) * env(d, .001)

def formants(src, fs, qs=9):
    """Vowel shaping. fs: list of (freq, gain)."""
    return sum(g * filt(src, "band", [f * (1 - .5 / qs * 2), f * (1 + .5 / qs * 2)], 1) for f, g in fs)
VOW = {"a": [(800, 1), (1200, .6), (2600, .25)], "o": [(480, 1), (850, .5), (2500, .12)], "u": [(330, 1), (750, .3), (2300, .06)],
       "i": [(300, 1), (2250, .5), (3000, .3)], "e": [(500, 1), (1850, .5), (2500, .25)], "m": [(260, 1), (1000, .06), (2200, .03)]}

_ir = {}
def ir(d, bright=6000, seed=1):
    k = (d, bright, seed)
    if k not in _ir:
        r = np.random.default_rng(seed); n = int(d * SR); t = np.arange(n) / SR
        x = lp(r.normal(size=n), bright, 1) * np.exp(-t / (d / 6)) * np.minimum(1, t / .004)
        _ir[k] = hp(x, 180) / np.sqrt(np.sum(x ** 2))
    return _ir[k]
def reverb(x, d=1.0, wet=.25, bright=6000):
    return mix(x, signal.fftconvolve(x, ir(d, bright)) * wet)

def norm(x, peak=.9): return x * (peak / max(1e-9, np.abs(x).max()))
def trim(x, floor=.0012):
    a = np.abs(x); i = np.nonzero(a > a.max() * floor)[0]
    x = x[:i[-1] + 1].copy(); k = min(len(x), 400); x[-k:] *= np.linspace(1, 0, k); return x
def save(path, x): wavfile.write(path, SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
