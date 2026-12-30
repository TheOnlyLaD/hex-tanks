"""Every Hex Tanks sound effect, made from scratch. Run: python3 sfx.py OUT_DIR"""
import sys, os
from dsp import *
S = {}
def snd(name, dry=False):
    def w(f): S[name] = f; return f
    return w
def thump(f0, f1, d, tau, click=.3):
    f = f1 + (f0 - f1) * np.exp(-t_(d) / .035)
    return np.sin(phase(f)) * env(d, .001, tau) + click * np.pad(hp(noise(.006), 1500) * env(.006, .0005), (0, int(d * SR) - int(.006 * SR)))
def sparkle(n, d, lo=84, hi=103, seed=3, scale=(0, 2, 3, 5, 7, 8, 11)):
    r = np.random.default_rng(seed); out = [np.zeros(int(d * SR))]
    ns = [m for m in range(lo, hi) if (m - 2) % 12 in scale]
    for i in range(n): out.append((r.uniform(0, d * .8), celesta(mtof(r.choice(ns)), .35, .1), r.uniform(.2, .6)))
    return mix(*out)
def rumble(d, f0, f1, tau): return sweep(noise(d), curve(d, (0, f0), (1, f1)), .8) * env(d, .002, tau)

# --- casting: a pop of the barrel plus a magical "pew" ---
def cast(f0, f1, body, seed):
    d = .24
    zap = osc(curve(d, (0, f0), (.35, f1 * 1.5), (1, f1)), "tri", 9) * env(d, .001, .055)
    fm = np.sin(phase(curve(d, (0, f0 * 2), (1, f1))) + 3 * np.sin(phase(curve(d, (0, f0 * 1.5), (1, f1 * 1.5))))) * env(d, .001, .03)
    return mix(zap, fm * .4, thump(body * 2.4, body, .16, .045) * .85, sweep(noise(d), curve(d, (0, 6000), (1, 500)), 1) * env(d, .001, .025) * .5, sparkle(3, .2, seed=seed) * .16)
for i, a in enumerate([(1050, 260, 95), (1180, 290, 100), (950, 240, 90)]): S[f"cast_{i+1}"] = lambda a=a, i=i: cast(*a, i)
@snd("cast_fire")
def _():
    d = .5; crack = (rng.random(int(d * SR)) > .9975) * rng.uniform(-1, 1, int(d * SR))
    return mix(thump(190, 62, .3, .08), sweep(noise(d), curve(d, (0, 500), (.2, 2600), (1, 300)), 1) * env(d, .012, .12) * 1.1, bp(crack, 1200, 6000) * env(d, .01, .2) * 1.6, osc(curve(.2, (0, 420), (1, 120)), "saw", 12) * env(.2, .002, .05) * .4)
@snd("cast_ice")
def _():
    return mix(cast(1500, 620, 110, 5) * .6, *[(i * .022, bell(f, .4, .07), .3) for i, f in enumerate([2637, 3136, 3951, 4699])], hp(noise(.12), 5000) * env(.12, .001, .03) * .3)
@snd("cast_ghost")
def _():
    d = .55; f = curve(d, (0, 340), (.25, 620), (1, 250)) * (1 + .025 * np.sin(2 * np.pi * 9 * t_(d)))
    return reverb(mix(formants(osc(f, "saw", 24), VOW["u"]) * env(d, .03, .2) * 2.2, thump(180, 70, .2, .05) * .5, bp(noise(d), 700, 1600) * env(d, .05, .15) * .2), .7, .35)
@snd("cast_rapid")
def _():
    d = .11; return mix(osc(curve(d, (0, 1600), (1, 420)), "pulse", 14) * env(d, .0008, .025) * .7, thump(260, 130, .1, .022) * .7)
@snd("cast_heavy")
def _():
    d = .5; return mix(cast(620, 130, 62, 9), thump(150, 42, d, .14) * 1.1, osc(curve(.35, (0, 300), (1, 65)), "saw", 14) * env(.35, .002, .09) * .5)

# --- hits ---
for i, f in enumerate([150, 175, 132]):
    def hit(f=f, i=i):
        clank = sum(np.sin(2 * np.pi * r * (430 + 40 * i) * t_(.3)) * a for r, a in [(1, 1), (1.58, .8), (2.46, .6), (3.33, .4), (4.9, .25)]) * env(.3, .0008, .045)
        return drive(mix(thump(f * 2.2, f * .55, .26, .07, .8), clank * .28, bp(noise(.12), 500, 3800) * env(.12, .0008, .028) * .9), 1.6)
    S[f"hit_{i+1}"] = hit
@snd("hit_me")   # your own tank is hurt: duller, bigger, with a warning note
def _(): return drive(mix(thump(230, 48, .45, .13, .9), lp(noise(.25), 1100) * env(.25, .001, .06), osc(curve(.3, (0, 233), (1, 196)), "sqr", 9) * env(.3, .004, .09) * .35), 1.7)
@snd("ram")
def _():
    m = sum(np.sin(2 * np.pi * f * t_(.7)) * np.exp(-t_(.7) / k) for f, k in [(212, .13), (317, .16), (489, .1), (731, .09), (1120, .05), (1733, .04)])
    return drive(mix(thump(160, 45, .4, .1, 1), m * .22, bp(noise(.3), 300, 2800) * env(.3, .001, .05)), 1.5)
def tick(f): return mix(np.sin(phase(curve(.09, (0, f * 1.4), (.3, f), (1, f)))) * env(.09, .0006, .018), hp(noise(.01), 3000) * env(.01, .0005) * .3)
for i, f in enumerate([1250, 1480, 1090]): S[f"tick_{i+1}"] = lambda f=f: tick(f)
@snd("fizz")
def _(): d = .3; return mix(sweep(noise(d), curve(d, (0, 7500), (1, 900)), 2, "band") * env(d, .002, .07), osc(curve(.18, (0, 700), (1, 180)), "tri", 7) * env(.18, .002, .04) * .5)

# --- booms ---
def boom(d, f, tau, seed):
    crack = drive(sweep(noise(d), curve(d, (0, 9000), (.05, 2500), (1, 120)), .7) * env(d, .001, tau), 2.2)
    deb = [(.08 + .5 * d * k / 9 * rng.uniform(.7, 1.2), bp(noise(.05), 400, 3000) * env(.05, .001, .012), rng.uniform(.08, .25)) for k in range(9)]
    return drive(mix(crack * .8, thump(f * 3.4, f, d, tau * .9, 1) * 1.15, *deb), 1.4)
for i, a in enumerate([(.9, 46, .17), (.9, 52, .15), (.95, 41, .19)]): S[f"boom_{i+1}"] = lambda a=a, i=i: boom(*a, i)
@snd("boom_big")
def _(): return reverb(mix(boom(1.7, 33, .36, 5), (0.03, boom(.9, 58, .14, 6), .5)), 1.6, .22, 3000)
@snd("boom_ice")
def _():
    gl = [(rng.uniform(0, .35) ** 1.3, bell(rng.uniform(1800, 5200), .4, .06), rng.uniform(.12, .4)) for _ in range(18)]
    return reverb(mix(boom(.8, 50, .12, 7) * .75, hp(noise(.4), 3500) * env(.4, .001, .07) * .5, *gl), .9, .25)
@snd("freeze")
def _():
    d = .55; n = noise(d) * (rng.random(int(d * SR)) > .8)
    return reverb(mix(hp(n, 2800) * curve(d, (0, .05), (.6, 1), (1, .01)) * .5, *[(i * .045, bell(f, .4, .09), .3) for i, f in enumerate([1760, 2217, 2637, 3520, 4186])]), .8, .3)

# --- shield, healing, lives ---
@snd("ward")
def _():
    d = .5; f = curve(d, (0, 220), (.3, 660), (1, 587))
    return reverb(mix(osc(f, "saw", 14) * env(d, .012, .14) * .4, osc(f * 1.502, "tri", 7) * env(d, .012, .13) * .5, sweep(noise(d), curve(d, (0, 500), (.35, 5000), (1, 1500)), 3, "band") * env(d, .03, .12) * .7), .5, .2)
@snd("ward_ready")
def _(): return mix(celesta(mtof(86), .3, .08) * .7, (.06, celesta(mtof(93), .35, .1), .7))
@snd("reflect")
def _():
    d = .5; return reverb(mix(bell(1318, d, .16) * .9, bell(1976, d, .12) * .7, thump(500, 200, .12, .03, 1) * .7, osc(curve(.22, (0, 500), (1, 2600)), "tri", 7) * env(.22, .002, .07) * .5), .6, .2)
@snd("heal")
def _(): return reverb(mix(*[(i * .065, celesta(mtof(m), .55, .16) + .3 * osc(np.full(int(.55 * SR), float(mtof(m - 12))), "tri", 5) * env(.55, .02, .12), .6) for i, m in enumerate([74, 78, 81, 86])]), .9, .3)
@snd("spare")
def _():
    d = .5; return reverb(mix(np.sin(phase(curve(d, (0, 180), (1, 1100)) * (1 + .04 * np.sin(2 * np.pi * 22 * t_(d))))) * env(d, .01, None, .05) * .6, (.42, thump(500, 160, .15, .04, 1)), *[(.45 + i * .06, celesta(mtof(m), .5, .14), .6) for i, m in enumerate([81, 86, 90, 93])]), .8, .22)
@snd("council")
def _():
    d = 1.7; ch = sum(formants(osc(np.full(int(d * SR), float(mtof(m))) * (1 + .006 * np.sin(2 * np.pi * (5 + k * .3) * t_(d) + k)), "saw", 30), VOW["a"]) for k, m in enumerate([50, 57, 62, 66, 69]))
    return reverb(mix(boom(1.4, 38, .25, 8) * .8, ch * env(d, .05, .55, .2) * .55, sparkle(14, 1.2, seed=8) * .35), 1.6, .35)
@snd("die")
def _():
    d = .85; f = curve(d, (0, 640), (.15, 820), (1, 90)) * (1 + .06 * np.sin(2 * np.pi * 13 * t_(d)))
    wail = formants(osc(f, "saw", 30), VOW["a"]) * env(d, .01, .4, .1)
    return reverb(mix(boom(1.1, 44, .22, 9), (.05, wail, 1.3), (.75, tick(500), .5), (.98, tick(420), .35), (1.13, tick(380), .25)), .8, .15)  # last bits: a hubcap bouncing

# --- arena ---
@snd("wall")
def _():
    rocks = [(rng.uniform(.02, .6), thump(rng.uniform(150, 420), rng.uniform(70, 160), .12, .025, 1), rng.uniform(.15, .5)) for _ in range(16)]
    return drive(mix(rumble(.9, 3500, 200, .16) * 1.2, thump(170, 48, .4, .1), *rocks), 1.4)
@snd("hop")
def _():
    d = .36; f = curve(d, (0, 150), (.6, 520), (1, 640)) * (1 + .1 * np.sin(2 * np.pi * 26 * t_(d)) * np.linspace(1, 0, int(d * SR)))
    return mix(osc(f, "tri", 9) * env(d, .004, .15) * .8, sweep(noise(d), curve(d, (0, 700), (.5, 3000), (1, 900)), 1.2, "band") * env(d, .02, .12) * .6, lp(noise(.08), 900) * env(.08, .001, .02))
@snd("land")
def _(): return drive(mix(thump(190, 52, .32, .075, .8), lp(noise(.25), 1400) * env(.25, .001, .045) * .9, *[(.03 + .05 * i, bp(noise(.03), 900, 3500) * env(.03, .001, .008), .3 - .07 * i) for i in range(4)]), 1.3)
@snd("swap")
def _():
    d = .5; a = np.sin(phase(curve(d, (0, 300), (.5, 1500), (1, 420)) + 90 * np.sin(2 * np.pi * 31 * t_(d))))
    return reverb(mix(a * env(d, .01, None, .15) * .5, sweep(noise(d), curve(d, (0, 800), (.5, 6000), (1, 700)), 2.5, "band") * np.hanning(int(d * SR)) * .9, (.42, celesta(mtof(93), .4, .1), .5)), .6, .25)
@snd("swap_warn")
def _(): return mix(bell(1568, .18, .05) * .6, (.12, bell(1568, .18, .05), .6))
@snd("meteor_fall")   # exactly the 1.2 s that the shadow is on the ground
def _():
    d = 1.2; f = curve(d, (0, 1700), (1, 380))
    return mix(np.sin(phase(f * (1 + .008 * np.sin(2 * np.pi * 14 * t_(d))))) * curve(d, (0, .03), (1, .6)) * .7, sweep(noise(d), curve(d, (0, 2500), (1, 450)), 1.5, "band") * curve(d, (0, .02), (1, 1)) * .9) * env(d, .05, None, .015)
@snd("mine_drop")
def _(): return mix(np.sin(phase(curve(.2, (0, 260), (.5, 130), (1, 420)))) * env(.2, .003, .07), (.15, np.sin(phase(curve(.12, (0, 300), (1, 700)))) * env(.12, .003, .04), .5), (.05, bell(1900, .2, .03), .2))
@snd("lava_warn")
def _():
    one = lambda: formants(osc(curve(.42, (0, 196), (.3, 233), (1, 220)), "saw", 40), [(600, 1), (1100, .7), (2200, .3)]) * env(.42, .02, None, .1)
    return reverb(drive(mix(one(), (.5, one())), 1.4), 1, .2)

# --- the round ---
@snd("count")
def _(): return mix(tick(780), bell(784, .22, .05) * .8, osc(np.full(int(.12 * SR), 392.), "sqr", 9) * env(.12, .002, .04) * .3)
@snd("go")
def _():
    d = .7; ch = sum(osc(np.full(int(d * SR), float(mtof(m))), "saw", 20) for m in [62, 69, 74, 78]) * env(d, .004, .2) * .22
    return reverb(mix(ch, thump(200, 55, .4, .1, 1) * .9, hp(noise(.6), 4500) * env(.6, .001, .13) * .3, bell(1175, .5, .12) * .5), .8, .2)
@snd("final_kill")    # time bends: a whip-up, a hole of silence, then a huge low hit that hangs
def _():
    pre = sweep(noise(.16), curve(.16, (0, 400), (1, 9000)), 2, "band") * curve(.16, (0, .02), (1, 1))
    sub = np.sin(phase(curve(2.2, (0, 130), (.08, 58), (1, 26)))) * env(2.2, .001, .75, .3)
    tail = sweep(noise(1.9), curve(1.9, (0, 5000), (.1, 900), (1, 90)), 1) * env(1.9, .001, .5, .2)
    gong = sum(np.sin(2 * np.pi * f * t_(2) * (1 - .015 * t_(2))) * a * np.exp(-t_(2) / k) for f, a, k in [(98, 1, .9), (147.5, .7, .7), (233, .5, .5), (311, .45, .45), (466, .3, .3), (740, .2, .2)])
    return reverb(drive(mix(pre * .5, (.17, sub * 1.2), (.17, tail * .8), (.17, gong * .4)), 1.5), 2.2, .25, 3500)
@snd("slow_beat")     # heartbeat under the slow motion
def _(): return mix(thump(95, 42, .3, .08, .1), (.19, thump(80, 38, .3, .08, .1), .7))
@snd("replay")        # tape rewinding, then a clunk
def _():
    d = .55; ch = np.sin(phase(curve(d, (0, 700), (.5, 2600), (1, 1700)) * (1 + .35 * signal.square(2 * np.pi * 24 * t_(d)))))
    return mix(ch * env(d, .02, None, .02) * .35, bp(noise(d), 1500, 5000) * (.6 + .4 * signal.square(2 * np.pi * 24 * t_(d))) * env(d, .02, None, .02) * .4, (d, mix(tick(300), thump(240, 110, .12, .03, 1)), .8))

# --- cards ---
@snd("deal")
def _(): return mix(sweep(noise(.13), curve(.13, (0, 1200), (.6, 5000), (1, 2500)), 1.5, "band") * np.hanning(int(.13 * SR)), (.1, bp(noise(.03), 900, 5000) * env(.03, .001, .007), 1.0), (.1, thump(300, 170, .06, .015), .35))
@snd("flip")
def _(): return mix(sweep(noise(.1), curve(.1, (0, 4500), (1, 1500)), 1.5, "band") * env(.1, .004, .03), (.07, tick(900), .4))
@snd("hover")
def _(): return mix(tick(1700) * .6, bp(noise(.02), 2500, 7000) * env(.02, .001, .005) * .4)
@snd("pick")
def _(): return reverb(mix(thump(260, 95, .2, .05, 1) * .8, bp(noise(.07), 1000, 6000) * env(.07, .001, .015), (.03, celesta(mtof(74), .4, .1), .6), (.09, celesta(mtof(81), .5, .13), .7), (.15, celesta(mtof(86), .6, .16), .6)), .6, .2)
@snd("pick_part")     # bolted on: ratchet, then a clank
def _():
    cl = sum(np.sin(2 * np.pi * f * t_(.4)) * np.exp(-t_(.4) / k) for f, k in [(523, .07), (811, .06), (1290, .05), (2050, .03)])
    return mix(*[(i * .045, bp(noise(.02), 1500, 6000) * env(.02, .0005, .005), .8) for i in range(5)], (.24, cl * .35 + np.pad(thump(230, 85, .25, .05, 1), (0, int(.4 * SR) - int(.25 * SR)))), (.3, celesta(mtof(86), .5, .13), .4))
@snd("pick_rule")     # a stamp on parchment, then a bell for everyone to hear
def _(): return reverb(mix(thump(170, 50, .35, .09, 1) * 1.1, lp(noise(.12), 2500) * env(.12, .001, .025), (.12, bell(587, 1.3, .35), .6), (.12, bell(880, 1.3, .28), .35), (.12, bell(622, 1.2, .2), .22)), 1.3, .3)
@snd("fuse")          # rising swirl, a gap, then an enormous chord
def _():
    d = .62; r = sum(osc(curve(d, (0, f), (1, f * 4)) * (1 + .01 * np.sin(2 * np.pi * 11 * t_(d))), "saw", 16) for f in (110, 138.6, 164.8)) * curve(d, (0, .04), (1, .6)) * .4
    up = mix(r, sweep(noise(d), curve(d, (0, 300), (1, 9000)), 2.5, "band") * curve(d, (0, .05), (1, 1)), *[(.06 * i, celesta(mtof(74 + [0, 3, 6, 9, 12, 15, 18, 21][i]), .2, .06), .4) for i in range(8)]) 
    up = up[:int(.66 * SR)] * env(.66, .01, None, .02)[:len(up[:int(.66 * SR)])]
    L = 1.9; ch = sum(osc(np.full(int(L * SR), float(mtof(m))) * (1 + .003 * np.sin(2 * np.pi * 5.2 * t_(L) + m)), "saw", 26) * (1.1 if m < 50 else .7) for m in [38, 50, 57, 62, 66, 69, 74]) * env(L, .004, .55, .2) * .2
    ch = lp(ch, 5200)
    return reverb(drive(mix(up * .7, (.72, ch), (.72, boom(1.4, 38, .22, 11), .8), (.72, hp(noise(1.6), 5000) * env(1.6, .001, .4) * .22), (.72, sparkle(16, 1.3, seed=12), .3)), 1.3), 1.8, .28)

# --- one flavour for each fusion, played on top of "fuse" at the big chord. Order matches Cards.FUSIONS ---
def fus(i): return snd(f"fusion_{i:02d}")
@fus(0)   # Ring of Ruin: circling whoosh with pops
def _():
    d = 1.5; a = .5 + .5 * np.sin(2 * np.pi * 3.4 * t_(d)); return mix(sweep(noise(d), 400 + 3500 * a, 2.5, "band") * (.2 + a) * env(d, .02, None, .5), *[(.15 + .294 * i, thump(300, 80, .2, .05, 1), .8) for i in range(4)])
@fus(1)   # Wasp Nest
def _():
    d = 1.3; r = np.random.default_rng(4); out = 0
    for k in range(5):
        w = np.interp(t_(d), np.linspace(0, d, 12), r.uniform(.8, 1.3, 12)); out = out + osc((190 + 22 * k) * w, "saw", 36) * np.interp(t_(d), np.linspace(0, d, 9), r.uniform(.1, 1, 9))
    return bp(out, 350, 5000) * env(d, .05, None, .4) * .4
@fus(2)   # Snow Globe: music box
def _(): return reverb(mix(*[(.11 * i, celesta(mtof(m), .8, .25), .7) for i, m in enumerate([86, 93, 90, 98, 97, 93, 90, 86, 98])], hp(noise(1.2), 6000) * env(1.2, .2, .4) * .06), 1.4, .4)
@fus(3)   # Hex Hose: ratatat spray
def _(): return mix(*[(.05 * i, cast(1300 + 240 * np.sin(i), 350, 130, i)[:int(.12 * SR)] * env(.12, .001, None, .03), .7) for i in range(22)], hp(noise(1.2), 1800) * env(1.2, .03, None, .4) * .14)
@fus(4)   # Haunted Moon: ghostly howl
def _():
    d = 1.7; f = curve(d, (0, 210), (.3, 430), (.6, 400), (1, 190)) * (1 + .02 * np.sin(2 * np.pi * 5.5 * t_(d)))
    return reverb(formants(osc(f, "saw", 40), VOW["u"]) * env(d, .15, None, .6) * 2.5 + .5 * np.sin(phase(f * 2.005)) * env(d, .2, None, .7) * .3, 1.8, .6)
@fus(5)   # Count Truckula: horror organ, then a truck horn
def _():
    def org(ms, d): return sum(sum(a * np.sin(2 * np.pi * mtof(m) * r * t_(d) * (1 + .0004 * k)) for k, (r, a) in enumerate([(1, 1), (2, .8), (3, .5), (4, .6), (6, .25), (8, .3)])) for m in ms) * env(d, .008, None, .05)
    horn = sum(osc(np.full(int(.6 * SR), f), "saw", 30) for f in (311, 370, 277)) * env(.6, .02, None, .1)
    return reverb(drive(mix(org([74, 62], .13) * .3, (.14, org([72, 60], .13), .3), (.28, org([74, 62, 65, 68], .5), .2), (.85, lp(horn, 3500), .5)), 1.4), 1.3, .35)
@fus(6)   # Pinball Wizard: table bells and flippers
def _(): return mix(*[(s, bell(f, .3, .08), .8) for s, f in [(0, 1319), (.08, 1319), (.16, 1760), (.3, 1319), (.38, 2093), (.46, 1760), (.54, 2637), (.72, 1319), (.77, 1319), (.82, 1319), (.87, 1319), (.92, 2637)]], *[(s, thump(420, 160, .07, .015, 1), .7) for s in (.02, .27, .66)])
@fus(7)   # Potion Stomp: thud, glugs, bubbles
def _(): return mix(thump(200, 45, .5, .13, 1) * 1.2, *[(.14 + .1 * i + .02 * (i % 3), np.sin(phase(curve(.11, (0, 180 + 60 * (i * 7 % 5)), (1, 420 + 90 * (i * 7 % 5))))) * env(.11, .004, .04), .7) for i in range(10)], (.05, sweep(noise(.4), curve(.4, (0, 3000), (1, 400)), 1.5, "band") * env(.4, .005, .09), .8))
@fus(8)   # Disco Tank: four on the floor and an octave bass
def _():
    b = .11; o = []
    for i in range(14):
        m = [38, 50, 38, 50, 41, 53, 43, 55, 45, 57, 45, 57, 50, 62][i]
        o.append((i * b, osc(np.full(int(.1 * SR), float(mtof(m))), "saw", 18) * env(.1, .002, .05), .7))
        if i % 4 == 0: o.append((i * b, thump(180, 50, .2, .06, 1), 1))
        if i % 4 == 2: o.append((i * b, hp(noise(.09), 7000) * env(.09, .001, .03), .5)); o.append((i * b, sum(osc(np.full(int(.12 * SR), float(mtof(n))), "saw", 14) for n in (62, 65, 69)) * env(.12, .003, .04), .25))
    return mix(*o)
@fus(9)   # Angry Cactus: boing, then a volley of spikes
def _():
    d = .6; f = curve(d, (0, 130), (1, 230)) * (1 + .35 * np.sin(2 * np.pi * curve(d, (0, 17), (1, 7)) * t_(d)) * np.exp(-t_(d) / .3))
    return mix(osc(f, "saw", 20) * env(d, .002, .2) * .7, *[(.4 + .035 * i, mix(tick(1500 + 170 * (i * 5 % 7)), hp(noise(.05), 2500) * env(.05, .001, .012) * .6), .8) for i in range(14)])
@fus(10)  # Wizard Council: a room of wizards mumbling, then "ahh"
def _():
    o = []; r = np.random.default_rng(6)
    for i in range(16):
        d = r.uniform(.1, .18); f0 = r.choice([98, 117, 140, 165]); o.append((r.uniform(0, .75), formants(osc(curve(d, (0, f0), (1, f0 * r.uniform(.8, 1.3))), "saw", 40), VOW[r.choice(list("aoue"))]) * env(d, .015, None, .04), .7))
    d = .9; o.append((.8, sum(formants(osc(np.full(int(d * SR), float(mtof(m))) * (1 + .006 * np.sin(2 * np.pi * 5 * t_(d) + m)), "saw", 30), VOW["a"]) for m in (50, 57, 62, 66, 69)) * env(d, .06, None, .4), .55))
    return reverb(mix(*o), 1.4, .4)
@fus(11)  # Angry Hornet: one huge insect, revving
def _():
    d = 1.3; f = curve(d, (0, 110), (.2, 260), (.35, 170), (.6, 340), (.75, 230), (1, 480)); x = osc(f, "saw", 36) * (.6 + .4 * np.sin(phase(f / 4)))
    return drive(bp(x, 200, 4500) * env(d, .02, None, .2) * 1.2, 2)
@fus(12)  # Unholy Water: a choir that turns sour, and a drip
def _():
    d = 1.6; o = []
    for k, (a, b) in enumerate([(62, 62), (66, 65), (69, 68), (74, 74)]):
        f = mtof(np.interp(t_(d), [0, .55, .8, d], [a, a, b, b - .5])) * (1 + .006 * np.sin(2 * np.pi * 5 * t_(d) + k)); o.append(formants(osc(f, "saw", 30), VOW["a"]) * env(d, .06, None, .5) * .8)
    return reverb(mix(*o, (.75, thump(90, 40, .7, .2), .8), *[(s, np.sin(phase(curve(.09, (0, 700), (1, 1900)))) * env(.09, .003, .03), .5) for s in (1.0, 1.25, 1.42)]), 1.8, .45)
@fus(13)  # Pressure Cooker: rattling lid and a whistle that blows
def _():
    d = 1.1; f = curve(d, (0, 900), (.5, 2300), (1, 2900)); w = (np.sin(phase(f)) + .5 * np.sin(phase(f * 1.012))) * curve(d, (0, .05), (.8, .8), (1, .8)) * .4
    return mix(w * env(d, .02, None, .01), hp(noise(d), 3000) * curve(d, (0, .05), (1, .5)) * .6, *[(.07 * i, bell(700 + 60 * (i % 3), .1, .02), .5) for i in range(15)], (1.1, boom(.9, 48, .15, 13), 1))

# --- taunts: wizards don't speak, they mumble. Order matches Cards.TAUNTS ---
def talk(seq, f0=150, wet=.12):
    """seq: (vowel, length, pitch multiplier at start, at end, gap)."""
    o = []; s = 0
    for v, d, a, b, gap in seq:
        f = curve(d, (0, f0 * a), (1, f0 * b)) * (1 + .012 * np.sin(2 * np.pi * 6 * t_(d)))
        x = osc(f, "saw", 60) + noise(d) * .06
        o.append((s, formants(x, VOW[v]) * env(d, .018, None, .04), 1)); s += d + gap
    return reverb(mix(*o), .4, wet)
@snd("taunt_0")
def _(): return talk([("a", .13, 1.2, 1.5, .0), ("i", .16, 1.5, 1.3, .05), ("e", .34, 1.9, .95, 0)])            # "Nice aim!", sarcastic
@snd("taunt_1")
def _(): return mix(talk([("a", .15, 1.3, 1.4, .06), ("e", .2, 1.7, 1.9, .02)]), (.46, tick(900), .5), (.55, tick(1200), .5)) # "Hat check!", two knocks
@snd("taunt_2")
def _(): return talk([("u", .2, 1.7, 1.5, .05), ("o", .32, 1.1, .8, 0)])                                       # "Oops."
@snd("taunt_3")
def _(): return talk([("u", .75, .9, 1.5, 0)], 190, .5) + 0                                                    # "Boo!"

# --- menus and match end ---
@snd("click")
def _(): return mix(tick(950), thump(320, 180, .06, .015) * .5)
@snd("back")
def _(): return mix(tick(780), (.05, tick(560), .8))
@snd("error")
def _(): return mix(*[(i * .13, osc(np.full(int(.1 * SR), 155.), "sqr", 13) * env(.1, .003, None, .02), .6) for i in range(2)])
@snd("join")
def _(): return reverb(mix(thump(200, 80, .15, .04, 1) * .6, *[(i * .08, celesta(mtof(m), .45, .13), .8) for i, m in enumerate([69, 74, 81])]), .6, .2)
@snd("leave")
def _(): return reverb(mix(*[(i * .09, celesta(mtof(m), .45, .13), .8) for i, m in enumerate([81, 74, 69])]), .6, .2)
@snd("clock")
def _(): return tick(1050) * .8
@snd("score")
def _(): return mix(bell(1047, .4, .1) * .8, (.07, bell(1568, .6, .16)))
@snd("award")
def _(): return reverb(mix(*[(i * .055, bp(noise(.05), 250, 5000) * env(.05, .001, .016), .4 + .05 * i) for i in range(7)], (.42, sum(osc(np.full(int(.7 * SR), float(mtof(m))), "saw", 16) for m in (62, 66, 69, 74)) * env(.7, .006, .2), .3), (.42, hp(noise(.7), 5000) * env(.7, .001, .18), .3), (.42, thump(160, 55, .3, .08, 1), .8)), .9, .22)

# --- loops: made to repeat without a seam ---
def loopify(x, d, fade=.25):
    n, k = int(d * SR), int(fade * SR); y = x[:n].copy(); w = np.linspace(0, 1, k)
    y[:k] = x[:k] * np.sqrt(w) + x[n:n + k] * np.sqrt(1 - w); return y
@snd("engine_loop")   # whole number of cycles in 1 s, so it repeats exactly
def _():
    t = t_(1); x = sum(np.sin(2 * np.pi * 27 * n * t + n * n * .7) / n ** .75 for n in range(1, 34)); chug = .55 + .45 * np.sin(2 * np.pi * 27 * t) ** 2 * (.8 + .2 * np.sin(2 * np.pi * 9 * t))
    r = loopify(lp(noise(1.3), 700), 1, .2)
    y = np.tile(x * chug * .12 + r * .15, 3); return lp(y, 850)[SR:2 * SR]
@snd("lava_loop")
def _():
    d = 4.3; o = [lp(noise(d), 260) * 2.2]; r = np.random.default_rng(2)
    for _ in range(38): f = r.uniform(70, 230); l = r.uniform(.08, .2); o.append((r.uniform(0, d - .3), np.sin(phase(curve(l, (0, f), (1, f * 2.1)))) * env(l, .01, None, .03), r.uniform(.1, .4)))
    return loopify(mix(*o), 4)
@snd("hole_loop")
def _():
    t = t_(4); r = loopify(bp(noise(4.6), 90, 420), 4, .5) * (1 + .5 * np.sin(2 * np.pi * .5 * t))
    return r * 1.2 + sum(np.sin(2 * np.pi * f * t + 1.5 * np.sin(2 * np.pi * .25 * t * k)) * .22 for k, f in enumerate([41, 61.5, 82.25, 110.75], 1))

# --- second batch: more fusions and events. Kept last, so the shared random numbers leave the sounds above unchanged ---
def hold(m, d, kind="saw", h=26, vib=.005): return osc(np.full(int(d * SR), float(mtof(m))) * (1 + vib * np.sin(2 * np.pi * 5.3 * t_(d) + m)), kind, h)
def chain(n, gap, lo=1500): return mix(*[(i * gap, bell(lo + 330 * (i * 5 % 4), .08, .014), .5) for i in range(n)])
def squelch(d, f0, f1): return sweep(osc(curve(d, (0, f0), (1, f1)), "saw", 30) + noise(d) * .5, curve(d, (0, 300), (.4, 1900), (1, 350)), 5, "band") * env(d, .008, None, .04)
def hoot(f, d=.3): return (np.sin(phase(curve(d, (0, f * .86), (.3, f), (1, f * .9)))) + .18 * np.sin(2 * phase(curve(d, (0, f * .86), (.3, f), (1, f * .9)))) + bp(noise(d), f, f * 3) * .06) * env(d, .035, None, .09)
@fus(14)  # Scorpion Tank: chain out, reeled in, clang
def _(): return mix(sweep(noise(.18), curve(.18, (0, 700), (1, 5000)), 2, "band") * env(.18, .01, None, .05), (.05, chain(7, .028), .7), (.28, thump(400, 160, .1, .02, 1), .8), (.38, chain(15, .032, 1100), .9), (.38, osc(curve(.5, (0, 90), (1, 280)), "saw", 24) * env(.5, .02, None, .03) * .35), (.9, S["ram"](), .9))
@fus(15)  # Broken Record: one phrase that sticks and repeats, then the needle slides off
def _():
    lick = mix(*[(i * .055, hold(m, .06, "sqr", 15) * env(.06, .002, None, .01), .5) for i, m in enumerate([62, 69, 74])], thump(180, 60, .15, .04))[:int(.19 * SR)]
    d = .5; scr = bp(noise(d), 700, 5000) * (.5 + .5 * np.sin(phase(curve(d, (0, 9), (1, 34))))) * curve(d, (0, 1), (1, .1))
    return mix(*[(i * .21, mix(lick, bp(noise(.02), 1500, 6000) * env(.02, .0005, .004)), g) for i, g in enumerate([1, .8, .62, .5])], (.86, scr, .7), (.86, osc(curve(d, (0, 900), (1, 110)), "tri", 9) * env(d, .005, .2) * .5))
@fus(16)  # Bad Wallpaper: splat, splat, splat, then the wall goes
def _(): return mix(*[(i * .17, mix(lp(noise(.1), 1800) * env(.1, .001, .025), squelch(.12, 180, 90) * .7, thump(190, 80, .1, .03) * .7), .9) for i in range(3)], *[(.55 + i * .08, tick(1500), .5) for i in range(4)], (.88, boom(.9, 48, .16, 16), .95))
@fus(17)  # Freezer Burn: ice crackles, then a roar of flame
def _():
    ice = mix(*[(i * .04, bell(f, .35, .06), .35) for i, f in enumerate([2093, 2637, 3136, 3951, 4699, 5274])], hp(noise(.4) * (rng.random(int(.4 * SR)) > .85), 3000) * env(.4, .01, .12) * .6); d = 1.1
    return mix(ice, (.38, sweep(noise(d), curve(d, (0, 300), (.25, 2800), (1, 250)), 1) * env(d, .06, .35) * 1.2), (.38, bp((rng.random(int(d * SR)) > .998) * 1.0, 900, 6000) * env(d, .05, .4) * 3), (.38, thump(130, 48, .5, .15) * .8))
@fus(18)  # The Big One: a long wind-up, and the biggest bang in the game
def _():
    d = .75; f = curve(d, (0, 55), (1, 440)); up = (osc(f, "saw", 30) + osc(f * 1.01, "saw", 30)) * curve(d, (0, .08), (1, .7)) * .5 * (.7 + .3 * np.sin(phase(curve(d, (0, 7), (1, 38)))))
    return reverb(mix(up * env(d, .01, None, .01), (.82, S["boom_big"](), 1), (.82, thump(110, 28, 1.3, .4, 1), 1)), 1.5, .2, 3000)
@fus(19)  # Bad Trade: a polite cash-register ding, a swap, and an explosion
def _(): return mix(S["swap"]()[:int(.5 * SR)] * env(int(.5 * SR) / SR, .001, None, .05)[:int(.5 * SR)], (.4, bell(2093, .5, .13), .7), (.47, bell(2637, .5, .15), .7), (.8, tick(700), .8), (.95, boom(.8, 50, .14, 19), .95))
@fus(20)  # Snake Charmer: a reedy pipe, a rattle and a hiss
def _():
    o = []; b = 0
    for m, l in [(74, .16), (75, .1), (78, .2), (75, .1), (74, .1), (72, .1), (74, .4)]:
        x = hold(m, l + .02, "pulse", 24, .012 if l > .15 else .003); o.append((b, bp(x, 500, 4500) * env(l + .02, .012, None, .03), .8)); b += l
    d = 1.3; return reverb(mix(*o, hp(noise(d), 5000) * (.5 + .5 * signal.square(2 * np.pi * 21 * t_(d))) * env(d, .1, None, .3) * .22, (1.0, hp(noise(.5), 3500) * env(.5, .06, None, .3) * .5)), .8, .25)
def munch(k=0): return mix(*[(i * .1, mix(bp(noise(.07), 500 + 90 * k, 3200) * env(.07, .003, .018), lp(noise(.05), 500) * env(.05, .002, .015)), 1 - .15 * (i % 2)) for i in range(3)])
def gulp(f=1): return mix(np.sin(phase(curve(.13, (0, 330 * f), (.5, 120 * f), (1, 210 * f)))) * env(.13, .006, None, .04), (.1, np.sin(phase(curve(.06, (0, 200 * f), (1, 520 * f)))) * env(.06, .004, None, .02), .5))
@fus(21)  # Bolt Buffet: chomp, chomp, gulp, burp
def _():
    d = .5; f = curve(d, (0, 95), (.3, 120), (1, 70)) * (1 + .2 * np.interp(t_(d), np.linspace(0, d, 40), np.random.default_rng(3).uniform(-1, 1, 40)))
    return mix(munch(), (.36, munch(2)), (.72, gulp(), 1.1), (1.0, formants(osc(f, "saw", 50), VOW["o"]) * env(d, .02, None, .15) * 1.6))
@fus(22)  # Return Policy: a rubber stamp, twice, then your own shots coming back
def _():
    st = mix(thump(210, 65, .2, .05, 1), lp(noise(.08), 2200) * env(.08, .001, .018)); d = .45; rev = cast(1050, 260, 95, 4)[::-1]
    return mix(st, (.22, st), (.42, rev * .8), (.42 + len(rev) / SR, S["reflect"](), .8), (.42 + len(rev) / SR + .16, cast(1300, 400, 95, 5), .7))
@fus(23)  # Owl Parliament: order, order
def _(): return reverb(mix((0, hoot(392, .2)), (.24, hoot(392, .42)), (.52, hoot(330, .2), .8), (.72, hoot(330, .38), .8), (.95, hoot(494, .16), .9), (1.12, hoot(494, .4), .9), *[(1.2 + i * .14, thump(520, 210, .1, .025, 1), .8) for i in range(2)]), 1.3, .4)
@fus(24)  # Burning Rubber: tyre squeal into flames
def _():
    d = .75; f = curve(d, (0, 780), (.2, 1080), (1, 820)) * (1 + .03 * np.interp(t_(d), np.linspace(0, d, 60), np.random.default_rng(5).uniform(-1, 1, 60)))
    return mix(bp(osc(f, "saw", 16) + .6 * osc(f * 1.37, "saw", 12) + noise(d) * .5, 600, 5000) * env(d, .03, None, .12) * .45, (.5, S["cast_fire"](), 1), (.55, sweep(noise(1), curve(1, (0, 500), (.2, 2200), (1, 250)), 1) * env(1, .05, .3)))
def party(seed): r = np.random.default_rng(seed); return mix(hp(noise(.03), 900) * env(.03, .0005, .007) * 1.3, thump(520, 180, .09, .02, 1) * .8, (.02, hp(noise(.3), 4500) * env(.3, .004, .07) * .35), (.04, sparkle(6, .35, seed=seed), .3), (.03, bp(osc(curve(.22, (0, 520 * r.uniform(.9, 1.1)), (1, 760)), "pulse", 20), 400, 5000) * env(.22, .012, None, .05) * .28))
@fus(25)  # Grand Finale: poppers, a whistle and a cheer of brass
def _():
    d = .5; w = np.sin(phase(curve(d, (0, 600), (1, 2600)))) * env(d, .02, None, .05) * .35
    return reverb(mix((0, party(1)), (.13, party(2), .9), (.24, party(3)), (.3, w), (.82, boom(.8, 58, .13, 25), .7), (.82, sum(hold(m, .8) for m in (62, 66, 69, 74, 78)) * env(.8, .006, .25, .1) * .22), (.82, sparkle(26, .9, seed=25), .5), (.95, party(4), .8), (1.08, party(5), .8)), 1.1, .25)
@fus(26)  # Nervous Wreck: chattering teeth, a racing heart and a yelp
def _():
    d = .28; f = curve(d, (0, 330), (.4, 720), (1, 560)) * (1 + .07 * np.sin(2 * np.pi * 17 * t_(d)))
    return mix(*[(.045 * i, tick(1300 + 240 * (i % 2)), .7) for i in range(18)], *[(s, thump(100, 45, .2, .05, .1), .9) for s in (0, .13, .36, .47, .66, .75)], (.88, formants(osc(f, "saw", 40), VOW["i"]) * env(d, .012, None, .06) * 2))

@snd("stick")
def _(): return mix(lp(noise(.07), 1600) * env(.07, .001, .016), squelch(.11, 210, 120) * .6, (.03, thump(260, 130, .08, .02), .5))
@snd("leap")
def _(): d = .26; return mix(squelch(.06, 150, 300) * .5, (.03, osc(curve(d, (0, 210), (.7, 780), (1, 900)) * (1 + .06 * np.sin(2 * np.pi * 30 * t_(d))), "tri", 9) * env(d, .004, .1)))
@snd("eat")
def _(): return mix(bp(noise(.05), 600, 3500) * env(.05, .002, .012) * .8, (.045, gulp(1.5)))
@snd("owl")
def _(): return mix(hoot(523, .13), (.15, hoot(494, .2)))
@snd("snack")
def _(): return mix(munch(1), (.31, gulp(1.1), .8), (.46, celesta(mtof(81), .3, .09), .5), (.52, celesta(mtof(86), .4, .12), .5))
@snd("potato")   # a hot pass: slap, sizzle, "ow"
def _():
    d = .16; f = curve(d, (0, 420), (.3, 620), (1, 380)); return mix(bp(noise(.04), 600, 4000) * env(.04, .0008, .01) * 1.2, thump(330, 140, .09, .02, 1) * .6, (.02, hp(noise(.35), 4500) * env(.35, .005, .09) * .5), (.05, formants(osc(f, "saw", 40), VOW["a"]) * env(d, .012, None, .05) * 1.5))
@snd("pop")
def _(): return party(8)
@snd("shock")    # cannonball: a very heavy landing and a ring of dust going out
def _(): return drive(mix(thump(210, 36, .8, .2, 1) * 1.2, rumble(.7, 2600, 150, .14), (.05, sweep(noise(.5), curve(.5, (0, 400), (1, 2600)), 1.5, "band") * env(.5, .05, .14) * .6)), 1.5)
@snd("fuse_tick")
def _(): return mix(tick(1150), bp(noise(.05), 3000, 9000) * env(.05, .001, .015) * .35)

@fus(27)  # Poltergeist: a wobbling moan, knocks, and crockery that won't stay put
def _():
    d = 1.5; f = curve(d, (0, 260), (.25, 520), (.5, 300), (.75, 600), (1, 240)) * (1 + .03 * np.sin(2 * np.pi * 8 * t_(d)))
    return reverb(mix(formants(osc(f, "saw", 40), VOW["u"]) * env(d, .08, None, .4) * 2, *[(s, thump(240, 90, .12, .03, 1), .8) for s in (.1, .25, .4)], *[(.6 + .09 * i, bell(1500 + 420 * (i * 3 % 5), .16, .025), .4) for i in range(8)]), 1.4, .4)
@fus(28)  # Trojan Tank: cardboard flaps open, "ta-da", bang
def _():
    flap = lambda: mix(bp(noise(.09), 300, 2200) * env(.09, .004, .022), thump(170, 100, .08, .02, .5) * .5)
    return mix(flap(), (.13, flap(), .9), (.26, flap(), .8), (.42, sum(hold(m, .12) for m in (62, 66, 69)) * env(.12, .004, None, .03) * .3), (.57, sum(hold(m, .3) for m in (66, 69, 74)) * env(.3, .004, None, .06) * .3), (.92, boom(.9, 50, .16, 28), 1))

@snd("fall")     # a cartoon drop into a gap, and a small thud far below
def _():
    d = .62; f = curve(d, (0, 980), (1, 170)) * (1 + .02 * np.sin(2 * np.pi * 9 * t_(d)))
    return reverb(mix(np.sin(phase(f)) * curve(d, (0, 1), (1, .25)) * env(d, .01, None, .04) * .7, (.7, thump(150, 55, .2, .05, .4), .6), (.72, lp(noise(.15), 700) * env(.15, .002, .04), .4)), .7, .25)
@snd("bump")     # rubber: short and soft, because it plays all the time
def _(): d = .16; return mix(np.sin(phase(curve(d, (0, 190), (.25, 420), (1, 300)) * (1 + .12 * np.sin(2 * np.pi * 34 * t_(d))))) * env(d, .003, .045), lp(noise(.03), 900) * env(.03, .001, .008) * .4)
@snd("tube")     # a hollow whoosh through cardboard
def _():
    d = .34; n = sweep(noise(d), curve(d, (0, 350), (.5, 1500), (1, 500)), 3, "band") * np.hanning(int(d * SR))
    return mix(n, bp(n, 240, 330) * 1.5, (.0, thump(260, 150, .07, .015, .3), .4), (.27, thump(320, 190, .08, .02, .3), .6))

# --- third batch: title, looks, settings, lobby, map pieces, boss, heavier hits ---
def board(f, d=.16): return mix(bp(noise(d), f * 1.6, f * 11) * env(d, .001, d / 7), thump(f * 2, f, d, d / 4, .4) * .8)   # a slap of thick cardboard
@snd("letter_hit")
def _(): return mix(board(150), (.04, bp(noise(.12) * (.5 + .5 * np.sin(2 * np.pi * 38 * t_(.12))), 300, 1800) * env(.12, .002, .04) * .5))
@snd("letter_fall")
def _(): return drive(mix(board(75, .4) * 1.2, (.0, lp(noise(.5), 700) * env(.5, .002, .1)), (.13, board(110, .2), .45), (.22, board(130, .15), .2)), 1.3)
@snd("wear_hat")
def _(): return mix(np.sin(phase(curve(.1, (0, 260), (1, 760)))) * env(.1, .002, .03) * .9, (.07, lp(noise(.08), 1500) * env(.08, .002, .02), .6), (.08, celesta(mtof(81), .3, .08), .35))
@snd("wear_paint")
def _(): d = .34; return mix(sweep(noise(d), curve(d, (0, 900), (.45, 4200), (.55, 3000), (1, 900)), 1.6, "band") * (np.abs(np.sin(np.pi * 2 * t_(d) / d)) ** .7) * .9, (.28, squelch(.09, 200, 330), .4))
@snd("wear_face")
def _(): return mix(formants(osc(curve(.16, (0, 260), (.5, 420), (1, 350)), "saw", 40), VOW["o"]) * env(.16, .012, None, .05) * 2, (.02, tick(900), .25))
@snd("wear_wand")
def _(): return reverb(mix(*[(i * .035, celesta(mtof(m), .3, .09), .6) for i, m in enumerate([86, 90, 93, 98])], bp(noise(.05), 1500, 6000) * env(.05, .001, .012) * .5), .5, .2)
@snd("wear_all")     # "Surprise me": a slot machine of the four sounds above
def _(): return mix(*[(i * .055, tick(700 + 130 * (i * 5 % 7)), .6) for i in range(7)], (.36, S["wear_hat"](), .9), (.44, S["wear_wand"](), .9))
@snd("ready")        # a wand tapped twice on the table, and a small yes
def _(): return mix(tick(640), (.07, tick(640)), (.13, celesta(mtof(81), .4, .11), .7), (.18, celesta(mtof(88), .4, .12), .6))
@snd("code")         # friends can join
def _(): return reverb(mix(*[(i * .06, mix(tick(900 + 90 * i), celesta(mtof([74, 78, 81, 86][i]), .3, .08) * .5)) for i in range(4)]), .5, .2)
@snd("achievement")  # a rosette is pinned on: ribbon, stamp, and a proud little phrase
def _():
    n = lambda m, l: (hold(m, l, "sqr", 15) * .4 + hold(m - 12, l) * .35 + celesta(mtof(m + 12), max(l, .1), .15)[:int(max(l, .1) * SR)][:int(l * SR)] * .6) * env(l, .005, None, .04)
    return reverb(mix(sweep(noise(.2), curve(.2, (0, 1500), (1, 6500)), 1.5, "band") * np.hanning(int(.2 * SR)) * .5, (.18, board(160), .9), (.24, n(74, .1), .7), (.36, n(74, .08), .7), (.46, n(78, .1), .7), (.58, n(81, .5), .75), (.58, sparkle(12, .6, seed=31), .4)), 1, .28)
@snd("round_point")  # you took this round, but it is only half a point
def _(): return mix(*[(i * .09, hold(m, .12 if i < 2 else .3, "sqr", 13) * env(.12 if i < 2 else .3, .004, None, .05) * .45 + celesta(mtof(m + 12), .3, .1)[:int((.12 if i < 2 else .3) * SR)] * .5) for i, m in enumerate([69, 74, 78])])
@snd("double_kill")
def _(): return reverb(mix(S["ram"]() * .5, *[(.05 + i * .1, sum(hold(m + 5 * i, .22) for m in (50, 57, 62, 65)) * env(.22, .004, .12, .03) * .3) for i in range(2)], (.15, sum(hold(m, .5) for m in (55, 62, 67, 71, 74)) * env(.5, .004, .2, .1) * .26)), .8, .2)
@snd("boss_enter")   # three footsteps, each nearer, and a horn
def _():
    step = lambda g: mix(thump(120, 30, .7, .17, .6), rumble(.6, 1500, 100, .12) * .7) * g
    d = 1.1; f = float(mtof(38)); horn = sum(osc(np.full(int(d * SR), f * r) * (1 - .03 * np.exp(-t_(d) / .05)), "saw", 40) for r in (1, 1.498, 2, 2.119)) * env(d, .05, None, .35) * .3
    return reverb(drive(mix(step(.45), (.42, step(.7)), (.84, step(1.1)), (.9, lp(horn, 2600), 1.1)), 1.5), 1.6, .3, 3500)
@snd("boss_die")
def _(): return reverb(mix(S["boom_big"](), (.15, S["die"](), .6), *[(.5 + .22 * i, board(90 - 8 * i, .3), .7) for i in range(4)], (1.45, boom(1.2, 36, .28, 33), .9)), 1.6, .22, 3500)
@snd("boss_step")    # the boss comes down from a hop
def _(): return drive(mix(thump(150, 30, .7, .17, 1) * 1.2, rumble(.5, 1800, 120, .1)), 1.4)
for i, f in enumerate([118, 104, 128]):
    def heavy(f=f, i=i):
        return drive(mix(thump(f * 3, f * .4, .5, .13, 1) * 1.2, bp(noise(.2), 350, 5200) * env(.2, .0006, .045), (.012, board(120 + 20 * i, .22), .6), (.02, S[f"hit_{i + 1}"](), .4)), 2)
    S[f"hit_heavy_{i+1}"] = heavy
@snd("kill_crack")   # laid over the hit that finishes someone
def _(): return drive(mix(hp(noise(.08), 1200) * env(.08, .0004, .014) * 1.3, thump(700, 90, .3, .06, 1), (.03, bell(311, .6, .13), .3), (.05, board(95, .25), .6)), 1.8)
@snd("belt_loop")    # rubber belt: a low hum and a joint clicking past every half second
def _():
    t = t_(2); r = loopify(bp(noise(2.3), 180, 700), 2, .25) * .35; x = sum(np.sin(2 * np.pi * 60 * k * t + k) / k for k in range(1, 7)) * .3 + r
    for i in range(4): c = mix(tick(420) * .5, lp(noise(.05), 1200) * env(.05, .001, .012)); j = int((i * .5 + .1) * SR); x[j:j + len(c)] += c * .5
    return x
@snd("arm_loop")     # something long sweeping past, once a second
def _(): t = t_(2); a = (.5 - .5 * np.cos(2 * np.pi * t)) ** 3; return loopify(bp(noise(2.3), 150, 900), 2, .25) * (.12 + a) + np.sin(2 * np.pi * 90 * t) * .12
@snd("slide_loop")   # cardboard dragged over a cutting mat
def _(): t = t_(2); return loopify(bp(noise(2.3), 250, 1500), 2, .25) * (.6 + .3 * np.sin(2 * np.pi * 9 * t) * np.sin(2 * np.pi * .5 * t)) + np.sin(2 * np.pi * 80 * t) * .1
@snd("fire_loop")
def _():
    n = int(3.3 * SR); cr = bp((rng.random(n) > .9985) * rng.uniform(.4, 1, n), 900, 7000) * 5
    return loopify(bp(noise(3.3), 120, 900) * .5 + cr, 3, .25)

# --- fourth batch: railway, space, haunted house and fairground maps, and Golden Hat ---
@snd("train_hit")
def _(): return drive(mix(thump(170, 38, .6, .15, 1) * 1.2, S["ram"]() * .5, (.03, board(100, .3), .7), (.12, bell(880, .5, .12), .25), (.3, bell(740, .4, .1), .15)), 1.5)
@snd("train_whistle")   # toot-toooot, while the track flashes. No noise(), so the sounds after it stay as they were
def _():
    def toot(d): return lp(sum(osc(curve(d, (0, f * .94), (.12, f), (.85, f), (1, f * .95)) * (1 + .006 * np.sin(2 * np.pi * 7 * t_(d))), "tri", 9) for f in (587, 740, 880)), 3200) * env(d, .025, None, .07)
    return reverb(mix(toot(.2), (.27, toot(.55))), .5, .2)
@snd("train_loop")   # four chuffs a second, on wooden track
def _():
    n = int(1.0 * SR); x = np.zeros(n)
    for i in range(4): c = mix(bp(noise(.16), 500, 3200) * env(.16, .012, .04) * (1 if i % 2 == 0 else .7), lp(noise(.1), 400) * env(.1, .002, .03)); x[int(i * .25 * SR) + 200:][:len(c)] += c
    for i in (0, 1): c = mix(tick(520), (.07, tick(470))) * .35; x[int((i * .5 + .13) * SR):][:len(c)] += c
    return x
@snd("spring")
def _(): d = .6; f = curve(d, (0, 95), (.15, 260), (1, 420)) * (1 + .3 * np.sin(phase(curve(d, (0, 24), (1, 11)))) * np.exp(-t_(d) / .28)); return mix(osc(f, "saw", 18) * env(d, .002, .16) * .8, (.0, thump(300, 110, .12, .03, 1), .6), (.05, sweep(noise(.4), curve(.4, (0, 600), (1, 3800)), 1.5, "band") * env(.4, .03, .11) * .5))
@snd("gate_slam")
def _(): return drive(mix(board(85, .35) * 1.2, thump(140, 48, .35, .08, 1), (.07, board(120, .15), .35)), 1.4)
def creak(d, a, b, seed):
    r = np.random.default_rng(seed); f = np.interp(t_(d), np.linspace(0, d, 14), np.linspace(a, b, 14) * r.uniform(.85, 1.15, 14)); p = np.zeros(int(d * SR)); at = 0.0
    while at < d - .01: j = int(at * SR); p[j:j + 60] += r.uniform(.6, 1) * np.linspace(1, -1, 60); at += 1 / np.interp(at, t_(d), f)
    return (bp(p, 500, 1100) + .7 * bp(p, 1600, 2600)) * env(d, .03, None, .1)
@snd("gate_open")
def _(): return creak(.55, 55, 130, 1)
@snd("trap_open")
def _(): return mix(creak(.4, 90, 45, 2), (.38, board(95, .2), .3))
@snd("trap_shut")
def _(): return mix(creak(.3, 50, 100, 3) * .7, (.28, board(125, .2), .6))
@snd("planet_loop")
def _(): t = t_(4); return sum(np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * .25 * k * t)) * a for k, (f, a) in enumerate([(55, .6), (82.5, .4), (110.25, .25), (165.5, .15)], 1)) * (.75 + .25 * np.sin(2 * np.pi * .5 * t))
@snd("fan_loop")
def _(): t = t_(2); return loopify(bp(noise(2.3), 250, 2200), 2, .25) * (.7 + .3 * np.sin(2 * np.pi * 11 * t)) + sum(np.sin(2 * np.pi * 88 * k * t) / k ** 1.5 for k in range(1, 5)) * .12
@snd("turn_loop")    # a wooden turntable: rumble, and a creak now and then. No tune, because the music has one
def _():
    x = loopify(lp(noise(4.4), 220), 4, .3) * 1.6; c = creak(.7, 38, 62, 5); j = int(1.1 * SR); x[j:j + len(c)] += c * .5; c = tick(380) * .5
    for i in range(8): j = int((i * .5 + .05) * SR); x[j:j + len(c)] += c * .3
    return x
@snd("hat_on")       # the golden hat: a royal little fanfare
def _():
    n = lambda ms, l: sum(hold(m, l) for m in ms) * env(l, .008, None, .05) * .22
    return reverb(mix((0, n((62, 66), .09)), (.1, n((62, 66), .09)), (.2, n((66, 69, 74), .16)), (.38, n((62, 69, 74, 78), .55)), (.38, sparkle(16, .7, seed=41), .5), (.38, hp(noise(.6), 5500) * env(.6, .001, .16) * .25), (.38, thump(160, 60, .25, .07, .6), .5)), .9, .25)
@snd("hat_drop")
def _(): return mix(np.sin(phase(curve(.3, (0, 880), (1, 440)))) * env(.3, .01, .1) * .5, (.24, mix(board(210, .1), bell(1760, .3, .06) * .3), .8), (.4, board(260, .07), .35))
@snd("hat_back")
def _(): return reverb(mix(*[(i * .05, celesta(mtof(m), .35, .1), .6) for i, m in enumerate([86, 93, 98])], sparkle(5, .3, seed=43) * .3), .6, .3)
@snd("hat_tick")
def _(): return mix(tick(980) * .7, bell(2349, .15, .035) * .5)
@snd("back_in")      # a tank returns: pop and a short upward blip
def _(): return mix(np.sin(phase(curve(.14, (0, 320), (1, 960)))) * env(.14, .004, .045) * .8, (.1, celesta(mtof(86), .25, .07), .4))

# --- fifth batch: the third set of cards ---
def boing(d, f0, f1, wob=20, depth=.3): return osc(curve(d, (0, f0), (1, f1)) * (1 + depth * np.sin(phase(curve(d, (0, wob), (1, wob * .45)))) * np.exp(-t_(d) / (d * .5))), "saw", 18) * env(d, .002, d * .3)
def clang(f=620, d=.8): return sum(np.sin(2 * np.pi * f * r * t_(d) * (1 + .002 * np.sin(2 * np.pi * 7 * t_(d)))) * a * np.exp(-t_(d) / k) for r, a, k in [(1, 1, .2), (1.51, .8, .16), (2.24, .7, .13), (2.93, .5, .1), (4.1, .4, .06), (5.6, .25, .04)]) * env(d, .0006) * .4 + np.pad(bp(noise(.04), 1500, 8000) * env(.04, .0005, .008), (0, int(d * SR) - int(.04 * SR)))
def wizard(v, d, f0, f1, wob=0): return formants(osc(curve(d, (0, f0), (1, f1)) * (1 + wob * np.sin(2 * np.pi * 9 * t_(d))), "saw", 45), VOW[v]) * env(d, .015, None, .06) * 2
@snd("muddle")
def _(): return mix(*[(i * .07, np.sin(phase(curve(.12, (0, 700 - 60 * i), (1, 1050 - 90 * i)))) * env(.12, .008, None, .05), .5) for i in range(4)], (.02, wizard("u", .36, 260, 190, .14), .5))
@snd("fumble")
def _(): return mix(sweep(noise(.12), curve(.12, (0, 3000), (1, 900)), 2, "band") * env(.12, .004, None, .05), (.1, thump(420, 210, .08, .02, .6), .6), *[(.16 + s, tick(1500 - 160 * i), .55 - .1 * i) for i, s in enumerate((0, .1, .17, .215, .245))])
@snd("puff")         # one squeak of the pump. Each step is played higher
def _(): d = .24; return mix(sweep(noise(d), curve(d, (0, 700), (1, 2600)), 1.8, "band") * env(d, .03, None, .06) * .7, osc(curve(d, (0, 240), (1, 480)), "tri", 9) * env(d, .03, None, .05) * .5)
@snd("sign")
def _(): return mix(board(240, .1), (.05, bp(noise(.09), 1500, 6000) * env(.09, .003, .02), .5), (.1, tick(1050), .5))
@snd("kick")
def _(): return drive(mix(thump(260, 55, .35, .09, 1) * 1.2, (.01, board(140, .2), .7), (.05, boing(.3, 170, 420, 24), .4), (.12, bell(1568, .5, .12), .4), (.18, bell(2093, .5, .14), .4)), 1.4)
@snd("clang")
def _(): return clang(620, .7)
@snd("gnome_plant")
def _(): return mix(board(170, .1) * .8, (.08, thump(230, 110, .1, .025, .3), .6), (.14, wizard("e", .1, 420, 520), .5))
@snd("gnome_cast")
def _(): return mix(wizard("i", .07, 560, 700) * .5, (.04, osc(curve(.12, (0, 1700), (1, 620)), "tri", 9) * env(.12, .001, .035), .8))
@snd("gnome_break")
def _(): return mix(board(200, .1), *[(.02 + .035 * i, bell(1300 + 500 * (i * 3 % 5), .15, .025), .45) for i in range(6)], (.06, wizard("o", .22, 520, 280), .5))
@snd("bubble")
def _(): return mix(hp(noise(.02), 1500) * env(.02, .0004, .004), np.sin(phase(curve(.09, (0, 480), (1, 1500)))) * env(.09, .001, .025), (.05, sparkle(5, .2, seed=51), .3))
@snd("vanish")
def _(): d = .5; return reverb(mix(sweep(noise(d), curve(d, (0, 5500), (1, 500)), 2, "band") * env(d, .01, .16) * .8, *[(.04 * i, celesta(mtof(m), .3, .08), .4) for i, m in enumerate([98, 95, 92, 89, 86, 83])]), .7, .35)
@snd("lap")
def _(): d = .42; f = curve(d, (0, 95), (.7, 300), (1, 340)); return mix(lp(osc(f, "saw", 24), 1600) * env(d, .01, None, .15) * .7, sweep(noise(d), curve(d, (0, 700), (1, 3600)), 1.5, "band") * env(d, .06, None, .2) * .5)
@snd("quake")
def _(): return drive(mix(thump(120, 30, .9, .24, 1) * 1.2, rumble(1.0, 1500, 80, .24), *[(.08 + .07 * i, board(140 + 30 * (i * 3 % 4), .1), .35 - .04 * i) for i in range(6)]), 1.5)
@snd("quake_warn")   # the last second: a growing rumble, and the crockery starts to rattle
def _():
    d = 1.0; g = curve(d, (0, .08), (1, 1)); x = lp(noise(d), 160) * 3 * g + np.sin(2 * np.pi * 47 * t_(d)) * g * .5
    return mix(x * env(d, .02, None, .01), *[(.1 + .9 * (1 - (1 - i / 17) ** 1.6) * .97, bell(1700 + 380 * (i * 5 % 4), .06, .012), .08 + .02 * i) for i in range(17)])
@snd("star")
def _(): return reverb(mix(*[(i * .045, celesta(mtof(m), .45, .13), .6) for i, m in enumerate([81, 86, 90, 93, 98])], (.18, sparkle(8, .35, seed=53), .3)), .7, .28)
@snd("loan")
def _(): return mix(bp(noise(.1), 1200, 6000) * np.hanning(int(.1 * SR)) * .7, (.08, board(230, .08), .5), (.13, celesta(mtof(78), .3, .08), .5), (.19, celesta(mtof(83), .35, .1), .5))
def shot(i=0): return cast(1100 + 70 * i, 300, 100, i)
@fus(29)  # Tongue Twister: a wizard who can't get the word out, and all six shots
def _(): return mix(*[(i * .1, mix(wizard("aeiou"[i % 5], .07, 200 + 24 * i, 230 + 24 * i) * .8, shot(i)[:int(.14 * SR)] * env(.14, .001, None, .04) * .6)) for i in range(6)], (.66, wizard("a", .3, 380, 200), .8))
@fus(30)  # Overthinking: hmm, hmm, hmm... aha
def _(): return mix(*[(i * .3, wizard("m", .2, 170 + 15 * i, 150 + 40 * i) * 1.6) for i in range(3)], *[(i * .3 + .2, tick(900), .4) for i in range(3)], (.95, celesta(mtof(98), .6, .2), .8), (.97, wizard("a", .25, 260, 420), .9), (1.0, S["leap"](), .7))
@fus(31)  # Brain Freeze: slurp, crack, dizzy birds
def _(): d = .4; return reverb(mix(bp(noise(d) * (.5 + .5 * np.sin(2 * np.pi * 26 * t_(d))), 500, 2600) * curve(d, (0, .1), (1, 1)) * .8, (.4, S["freeze"](), .9), (.5, wizard("i", .3, 500, 640, .05), .5), *[(.75 + .1 * i, np.sin(phase(curve(.09, (0, 1900), (.5, 2500), (1, 2000)))) * env(.09, .01, None, .03), .35) for i in range(7)]), .7, .22)
@fus(32)  # Pickpocket: tiptoe, tiptoe, zip, coins
def _(): return mix(*[(i * .16, osc(np.full(int(.1 * SR), float(mtof(m))), "tri", 7) * env(.1, .002, .035), .8) for i, m in enumerate([50, 53, 56, 59])], (.66, sweep(noise(.14), curve(.14, (0, 1200), (1, 7000)), 3, "band") * env(.14, .01, None, .02), .9), *[(.84 + .05 * i, bell(2300 + 420 * (i * 3 % 4), .2, .04), .5) for i in range(7)])
@fus(33)  # Pop Quiz: pump, pump, pump, bang
def _(): return mix(*[(i * .2, S["puff"]()[: int(.18 * SR)] * env(.18, .02, None, .03)) for i in range(3)], (.6, osc(curve(.3, (0, 500), (1, 1150)), "pulse", 16) * env(.3, .02, None, .02) * .3), (.94, mix(hp(noise(.05), 800) * env(.05, .0004, .01) * 1.4, boom(.8, 55, .12, 34)), 1))
@fus(34)  # Swift Kick: a wind-up, a boot, and someone far away
def _(): d = .35; f = .8; return mix(sweep(noise(d), curve(d, (0, 300), (1, 3800)), 2, "band") * curve(d, (0, .1), (1, 1)), (.35, S["kick"](), 1.1), (.5, np.sin(phase(curve(f, (0, 900), (.35, 1500), (1, 260)))) * curve(f, (0, .6), (1, .08)) * env(f, .02, None, .05), .6), (1.32, thump(200, 80, .15, .04, .6), .35))
@fus(35)  # Double or Nothing: dice in a cup, and a very big win
def _(): return reverb(mix(*[(t0, bp(noise(.03), 1500, 6500) * env(.03, .0005, .006), .7) for t0 in (0, .05, .09, .15, .19, .25, .3, .34, .5, .56, .6)], (.72, tick(700), .7), (.95, sum(hold(m, .6) for m in (62, 66, 69, 74, 78)) * env(.6, .005, .2, .1) * .2), (.95, thump(180, 45, .4, .1, 1), .8), *[(1.0 + .045 * i, bell(1568 + 260 * (i * 3 % 5), .2, .05), .35) for i in range(12)]), .9, .2)
@fus(36)  # Leaf Blower: a motor pulled into life, then a gale
def _():
    d = 1.0; f = curve(d, (0, 60), (.3, 145), (1, 155)); pull = lambda: bp(osc(curve(.14, (0, 50), (1, 120)), "saw", 30), 100, 2500) * env(.14, .01, None, .05)
    return mix(pull() * .8, (.22, pull()), (.44, drive(bp(osc(f, "saw", 36), 120, 3500), 2) * env(d, .03, None, .3) * .5), (.5, sweep(noise(d), curve(d, (0, 500), (.4, 3400), (1, 900)), 1.2, "band") * env(d, .12, None, .4) * .9))
@fus(37)  # Encore: the crowd claps for more, and more rocks come
def _(): return reverb(mix(*[(i * .24 + j * .012 * (1 + .5 * np.sin(i + j)), bp(noise(.05), 800 + 90 * j, 4200) * env(.05, .0008, .012), .4) for i in range(4) for j in range(5)], (.9, sweep(noise(.3), curve(.3, (0, 2600), (1, 500)), 1.5, "band") * curve(.3, (0, .1), (1, 1)), .7), (1.18, boom(.8, 50, .14, 37), .9), (1.18, sum(hold(m, .5) for m in (38, 50, 57, 62)) * env(.5, .004, .2, .08) * .3)), 1, .22)
@fus(38)  # Full Kitchen: every pan on the wall
def _(): return mix(*[(t0, clang(f, .7), g) for t0, f, g in ((0, 520, .8), (.13, 690, .7), (.26, 840, .7), (.5, 520, .8), (.57, 840, .6), (.7, 610, 1))], (1.0, clang(430, .9), 1), *[(1.15 + s, clang(980, .3), .3 - .05 * i) for i, s in enumerate((0, .13, .22, .28))])
@fus(39)  # Smoke Bomb: a match, a thump, footsteps leaving
def _(): return mix(hp(noise(.2), 3000) * curve(.2, (0, .1), (1, .7)), (.22, thump(200, 60, .3, .08, 1), 1), (.22, sweep(noise(1), curve(1, (0, 3200), (1, 250)), .9) * env(1, .01, .3), .9), *[(.6 + .1 * i, thump(300, 150, .06, .015, .5), .5 - .06 * i) for i in range(7)])
@fus(40)  # Garden Party: three gnomes and a little song
def _(): return reverb(mix(*[(s, wizard(v, l, f, f * 1.05), .7) for s, l, f, v in ((0, .1, 440, "e"), (.14, .1, 554, "i"), (.28, .16, 659, "e"), (.5, .1, 659, "o"), (.64, .1, 587, "e"), (.78, .34, 880, "a"))], *[(s, celesta(mtof(m), .4, .1), .5) for s, m in ((0, 81), (.14, 85), (.28, 88), (.5, 88), (.64, 86), (.78, 93))], *[(i * .14, tick(1200), .25) for i in range(8)]), .8, .25)
@fus(41)  # Pop Star: bubbles, then the crowd
def _(): return reverb(mix(*[(i * .09, S["bubble"](), .7) for i in range(6)], (.6, sum(hold(m, .5) for m in (69, 74, 78, 81)) * env(.5, .005, .2, .1) * .24), (.6, party(41), .8), *[(.62 + .06 * i, tick(1500 + 160 * (i * 5 % 6)), .4) for i in range(10)]), .9, .25)
@fus(42)  # Getaway Car: ignition, tyres, and two bars of a chase
def _(): return mix(bp(osc(np.full(int(.2 * SR), 70.), "saw", 40) * (np.sin(2 * np.pi * 14 * t_(.2)) > 0), 150, 2500) * .7, (.22, lp(osc(curve(1, (0, 60), (.35, 230), (.4, 150), (1, 330)), "saw", 30), 1700) * env(1, .02, None, .4), .7), (.3, bp(osc(curve(.4, (0, 900), (1, 1050)), "saw", 14) + noise(.4) * .6, 700, 4500) * env(.4, .02, None, .15), .3), *[(.45 + .1 * i, hold(m, .09, "sqr", 13) * env(.09, .003, None, .02), .4) for i, m in enumerate([62, 62, 65, 62, 68, 67, 65, 62])])
@fus(43)  # Sunday Sniper: birdsong, a deckchair, one breath, one shot
def _(): return reverb(mix(*[(s, np.sin(phase(curve(.07, (0, 2600), (.5, 3400), (1, 2900)))) * env(.07, .01, None, .02), .3) for s in (0, .1, .2, .42, .52)], (.5, board(190, .1), .5), (.62, board(150, .12), .6), (.98, mix(hp(noise(.05), 900) * env(.05, .0004, .009) * 1.3, thump(420, 60, .4, .09, 1), osc(curve(.5, (0, 3200), (1, 500)), "tri", 5) * env(.5, .001, .12) * .5), 1.1)), 1.5, .35)
@fus(44)  # Now You See Me: a drum roll, a cymbal, gone, ta-da
def _(): return reverb(mix(*[(i * .035, bp(noise(.05), 700, 5000) * env(.05, .001, .014), .2 + .025 * i) for i in range(16)], (.6, hp(noise(.8), 4500) * env(.8, .001, .2), .4), (.6, S["vanish"](), .8), (1.05, sum(hold(m, .12) for m in (62, 66, 69)) * env(.12, .004, None, .03) * .28), (1.2, sum(hold(m, .5) for m in (66, 69, 74, 78)) * env(.5, .004, .2, .1) * .28), (1.2, board(150, .15), .5)), .9, .25)

# --- sixth batch: the bosses, and the solo adventure ---
def riser(d, f0, f1, kind="saw", n=20): return osc(curve(d, (0, f0), (.8, f0 + (f1 - f0) * .7), (1, f1)), kind, n) * curve(d, (0, .15), (.9, 1), (1, 1)) * env(d, .03, None, .04)
def fanfare(*notes): return mix(*[(b, drive(lp(sum(hold(q, l, "saw", 24) for q in ((m, m + 7) if l < .4 else (m, m + 7, m + 12))), 2600) * env(l, .012, None, .07) * .3, 1.2)) for b, l, m in notes])
def giant(*says): return mix(*[(b, drive(wizard(v, d, f, f * k, .05) + lp(wizard(v, d, f / 2, f * k / 2, .03), 900), 1.4)) for b, d, v, f, k in says])  # a very large wizard
def pluck(m): n = .3; return osc(np.full(int(n * SR), float(mtof(m))), "saw", 22) * env(n, .001, .05) * .6
def stomp(): return thump(110, 32, .7, .16, 1)

@snd("boss_in_king")       # cardboard trumpets
def _(): return reverb(mix(fanfare((0, .13, 50), (.16, .13, 50), (.32, .13, 50), (.48, .7, 57)), (.48, stomp(), 1), (.5, board(110, .25), .8), (.75, giant((0, .55, "o", 130, .8)), .8)), 1.4, .28)
@snd("boss_in_frost")      # a cold wind, and a lecture
def _(): return reverb(mix(sweep(noise(1.3), curve(1.3, (0, 500), (.5, 2600), (1, 900)), 5, "band") * env(1.3, .3, None, .5) * 1.2, *[(.15 + .07 * i, bell(2200 + 310 * (i * 5 % 7), .3, .06), .22) for i in range(9)], (.55, giant((0, .22, "e", 170, 1.1), (.26, .45, "e", 190, .8)), .7), (.5, stomp(), .7)), 1.6, .32)
@snd("boss_in_baron")      # a fuse, and a laugh that brings its own explosion
def _(): return reverb(mix(hp(noise(.5), 4000) * curve(.5, (0, .15), (1, .6)), (.5, boom(1, 48, .16, 34), 1.1), *[(.7 + .15 * i, giant((0, .11, "a", 150 - 6 * i, .85)), .75) for i in range(5)]), 1.3, .25)
@snd("boss_in_gnome")      # an offer, on a mandolin
def _(): return reverb(mix(*[(i * .065, pluck(m), .55) for i, m in enumerate([69, 69, 69, 69, 70, 70, 69, 69, 65, 65, 62, 62])], (.82, stomp(), .9), (.85, giant((0, .3, "o", 105, .9), (.34, .4, "e", 110, .75)), .9)), 1.3, .25)
@snd("boss_in_bounce")     # four bounces, each bigger, in full armour
def _(): return reverb(mix(*[(s, mix(boing(.28, 120 + 30 * i, 300 + 40 * i, 22, .3) * .6, clang(300 + 40 * i, .25) * .4, thump(150, 45, .3, .08, 1) * (.4 + .2 * i))) for i, s in enumerate((0, .2, .44, .74))], (.95, giant((0, .4, "a", 190, 1.4)), .8)), 1.2, .22)
@snd("boss_in_pinwheel")   # a fairground organ wound up to speed
def _(): f = curve(1.2, (0, .5), (.7, 1), (1, 1)); return reverb(mix(sum(osc(mtof(m) * f, "pulse", 12) for m in (62, 65, 69, 74)) * (.6 + .4 * np.sin(phase(curve(1.2, (0, 4), (1, 16))))) * env(1.2, .05, None, .15) * .16, *[(.1 * i + .03, tick(900 + 80 * i), .35) for i in range(11)], (.8, giant((0, .5, "i", 330, 1.35)), .5), (.8, stomp(), .8)), 1.2, .25)
@snd("boss_in_vacuum")     # a vampire's organ chord, and the plug goes in
def _(): d = 1.2; return reverb(mix(sum(hold(m, .8, "pulse", 14) for m in (38, 50, 53, 56, 62)) * env(.8, .01, None, .15) * .22, (.45, sweep(osc(curve(d, (0, 55), (.6, 330), (1, 340)), "saw", 26) + noise(d) * .9, curve(d, (0, 300), (1, 2200)), 1.3) * env(d, .05, None, .4) * .5), (.05, stomp(), .9), (.5, giant((0, .6, "a", 95, 1.2)), .5)), 1.8, .34)
@snd("boss_in_recycler")   # everyone's things, in one lorry
def _(): return reverb(mix(lp(osc(np.full(int(1.7 * SR), 41.) * (1 + .02 * np.sin(2 * np.pi * 11 * t_(1.7)[:int(1.7 * SR)])), "saw", 40), 700) * env(1.7, .15, None, .4) * .9, *[(.12 * i, x, g) for i, (x, g) in enumerate([(clang(300, .4), .5), (board(130, .2), .8), (bell(1800, .3, .08), .4), (boing(.2, 200, 350), .4), (clang(210, .6), .6)])], *[(.75 + .2 * i, np.sign(np.sin(2 * np.pi * 1150 * t_(.1))) * env(.1, .002, None, .01), .16) for i in range(3)], (1.0, stomp(), 1.2), (1.05, giant((0, .7, "o", 75, .8)), 1)), 1.6, .3)

# One second of warning before each attack, and the attack as it goes off. The bolts, rocks and landings have sounds of their own.
@snd("boss_wind_king")
def _(): return mix(riser(1, 73, 147) * .35, *[(k / 16, thump(170, 90, .09, .025, .4), .25 + .04 * k) for k in range(16)])
@snd("boss_wind_frost")
def _(): return mix(sweep(noise(1), curve(1, (0, 600), (1, 5200)), 3, "band") * curve(1, (0, .1), (1, 1)) * env(1, .02, None, .04), *[(1 - (1 - i / 14) ** 1.5 * 1, bell(1500 + 160 * i, .1, .03), .2) for i in range(14)])
@snd("boss_wind_baron")
def _(): return mix(hp(noise(1), 3500) * curve(1, (0, .15), (1, .7)) * env(1, .01, None, .02), *[(1 - .82 ** i, tick(700 + 60 * i), .5) for i in range(12)], np.sin(phase(curve(1, (0, 1500), (1, 700)))) * curve(1, (0, .05), (1, .4)) * env(1, .05, None, .03))
@snd("boss_wind_gnome")
def _(): return mix(*[(i * .11, wizard("eieoieie"[i], .08, 380 + 45 * i, 430 + 50 * i), .4 + .05 * i) for i in range(8)], *[(i * .055, tick(1300 if i % 2 else 1050), .2 + .015 * i) for i in range(17)])
@snd("boss_wind_bounce")
def _(): d = .95; return mix(osc(curve(d, (0, 210), (1, 70)) * (1 + .12 * np.sin(phase(curve(d, (0, 9), (1, 30))))), "saw", 20) * curve(d, (0, .3), (1, 1)) * env(d, .02, None, .03) * .5, *[(i * .12, tick(420 - 25 * i), .5) for i in range(8)], (.2, clang(360, .3), .15))
@snd("boss_wind_pinwheel")
def _(): d = 1; f = curve(d, (0, 4), (1, 24)); return mix((osc(curve(d, (0, 180), (1, 560)), "pulse", 16) * .5 + bp(noise(d), 800, 3500) * .8) * (.55 + .45 * np.sin(phase(f))) * curve(d, (0, .2), (1, 1)) * env(d, .02, None, .03))
@snd("boss_wind_vacuum")
def _(): d = 1; return sweep(osc(curve(d, (0, 50), (1, 250)), "saw", 30) + noise(d) * .6, curve(d, (0, 250), (1, 1500)), 1.4) * curve(d, (0, .25), (1, 1)) * env(d, .03, None, .03)
@snd("boss_hit_king")      # a ring of bolts, in every direction
def _(): return reverb(mix(cast(700, 150, 70, 61), (0, thump(180, 40, .5, .12, 1), 1), (0, sweep(noise(.45), curve(.45, (0, 5000), (1, 500)), 1, "band") * env(.45, .002, .12), .8), (.02, sum(hold(m, .3) for m in (50, 57, 62)) * env(.3, .003, .1, .05) * .25)), .8, .2)
@snd("boss_hit_frost")
def _(): return reverb(mix(thump(260, 80, .35, .08, .8), sweep(noise(.5), curve(.5, (0, 1200), (1, 4200)), 1.5, "band") * env(.5, .01, .14) * .9, *[(.02 + .03 * i, bell(1900 + 270 * (i * 3 % 7), .25, .05), .3) for i in range(8)]), 1, .25)
@snd("boss_hit_baron")     # the command: down!
def _(): return mix(giant((0, .16, "o", 190, 1.15), (.19, .32, "a", 230, .55)), (.2, thump(150, 45, .4, .1, 1), .8), (.28, np.sin(phase(curve(.5, (0, 2300), (1, 900)))) * env(.5, .02, None, .2), .25))
@snd("boss_hit_gnome")
def _(): return mix(*[(i * .1, mix(np.sin(phase(curve(.1, (0, 260), (1, 760)))) * env(.1, .002, .035), hp(noise(.015), 1500) * env(.015, .0004, .003) * .6), 1) for i in range(3)], (.12, wizard("i", .22, 620, 900), .5), (.1, giant((0, .3, "o", 120, .8)), .5))
@snd("boss_hit_bounce")
def _(): return mix(boing(.6, 90, 520, 26, .35) * .8, (0, clang(330, .4), .3), (.02, sweep(noise(.45), curve(.45, (0, 400), (1, 3200)), 1.6, "band") * env(.45, .05, None, .2), .7), (.05, giant((0, .35, "i", 210, 1.7)), .35))
@snd("boss_hit_pinwheel")  # 2.5 seconds of spraying
def _(): d = 2.5; f = curve(d, (0, 24), (.8, 24), (1, 9)); return mix((osc(curve(d, (0, 560), (.8, 600), (1, 260)), "pulse", 16) * .3 + bp(noise(d), 700, 3500) * .8) * (.5 + .5 * np.sin(phase(f))) * env(d, .01, None, .3) * .7, hp(noise(.03), 900) * env(.03, .0005, .008))
@snd("boss_hit_vacuum")    # two seconds of pull
def _(): d = 2.1; return sweep(osc(250 + 14 * np.sin(2 * np.pi * 5 * t_(d)), "saw", 30) * .7 + noise(d) * 1.1, 1500 + 500 * np.sin(2 * np.pi * 3 * t_(d)), 1.5) * curve(d, (0, .8), (1, 1)) * env(d, .02, None, .08)
@snd("boss_blast")         # the bag bursts
def _(): return reverb(drive(mix(boom(1.2, 46, .2, 31) * 1.3, hp(noise(.08), 700) * env(.08, .0005, .02), (.05, sweep(noise(.8), curve(.8, (0, 6000), (1, 300)), .9) * env(.8, .005, .2), .7), (.25, noise(.8) * env(.8, .1, .2) * .12)), 1.4), 1.2, .2)
@snd("boss_angry")         # half its health gone. Played lower or higher for each boss
def _(): d = 1.3; r = drive(formants(osc(curve(d, (0, 95), (.25, 165), (1, 62)) * (1 + .06 * np.sin(2 * np.pi * 27 * t_(d))), "saw", 45), VOW["a"]) * env(d, .06, None, .4) * 2 + lp(noise(d), 900) * env(d, .08, None, .4) * .6, 2.2); return reverb(mix(r, (.05, stomp(), .7), (.1, rumble(1.0, 1200, 70, .25), .4)), 1.8, .28)

# Defeat, on top of boss_die.wav
@snd("boss_out_king")
def _(): return reverb(mix(fanfare((0, .22, 57), (.25, .22, 55), (.5, .22, 53), (.75, .8, 49)), (.8, board(90, .3), 1), *[(.95 + s, clang(900, .25), .3 - .05 * i) for i, s in enumerate((0, .16, .27, .34, .39))]), 1.4, .28)
@snd("boss_out_frost")
def _(): return reverb(mix(S["freeze"](), *[(.12 + .05 * i * (1 + .02 * i), bell(2600 - 110 * i, .25, .05), .4) for i in range(15)], (.3, giant((0, .7, "e", 200, .45)), .6)), 1.6, .3)
@snd("boss_out_baron")
def _(): return reverb(mix(giant((0, .3, "o", 170, 1.3)), *[(.35 + s, boom(.6, 52 + 6 * i, .1, 38), 1 - .12 * i) for i, s in enumerate((0, .18, .3, .52))], (1.1, hp(noise(.4), 4000) * env(.4, .01, .12), .3)), 1.3, .25)
@snd("boss_out_gnome")
def _(): return reverb(mix(giant((0, .5, "o", 120, .6)), *[(.1 + .09 * i, mix(wizard("aeio"[i % 4], .12, 560 - 25 * i, 420 - 25 * i) * .7, board(220 + 20 * i, .08) * .5)) for i in range(7)], *[(.8 + i * .08, pluck(m), .5) for i, m in enumerate([65, 62, 61, 50])]), 1.4, .28)
@snd("boss_out_bounce")
def _(): return reverb(mix(*[(s, mix(boing(.2, 260 - 30 * i, 140 - 14 * i, 20, .3) * .5, clang(420 - 40 * i, .3) * .45), 1 - .1 * i) for i, s in enumerate((0, .3, .54, .73, .87, .97))], (1.05, clang(190, .9), .7), (.1, giant((0, .6, "a", 260, .4)), .5)), 1.2, .25)
@snd("boss_out_pinwheel")
def _(): d = 1.5; f = curve(d, (0, 1), (1, .28)); return reverb(mix(sum(osc(mtof(m) * f, "pulse", 12) for m in (62, 65, 69, 74)) * (.6 + .4 * np.sin(phase(curve(d, (0, 18), (1, 2))))) * env(d, .01, None, .3) * .18, (.1, giant((0, .8, "i", 420, .4)), .4), (1.35, boing(.35, 300, 120, 14, .4), .5)), 1.2, .25)
@snd("boss_out_vacuum")
def _(): d = 1.3; return reverb(mix(sweep(osc(curve(d, (0, 340), (1, 38)), "saw", 30) + noise(d) * .5, curve(d, (0, 2400), (1, 200)), 1.3) * env(d, .01, None, .3) * .8, (.2, giant((0, .8, "a", 160, .4)), .6), (1.2, thump(160, 60, .2, .05, .6), .8), (1.3, noise(.4) * env(.4, .05, .1), .12)), 1.8, .3)
@snd("boss_out_recycler")
def _(): return reverb(mix(giant((0, .9, "o", 110, .4)), *[(.08 * i + .1, x, .6) for i, x in enumerate([clang(300, .4), board(130, .2), bell(1500, .3, .08), boing(.2, 350, 160), clang(520, .3), board(200, .12), clang(210, .6), bell(2100, .3, .08), board(100, .3)])], (1.0, boom(1.2, 42, .2, 30), 1.1), (1.5, clang(700, .5), .35), (1.78, clang(690, .4), .2)), 1.6, .3)

# The adventure's map
@snd("quest_step")
def _(): return mix(*[(i * .13, thump(330 - 40 * (i % 2), 170, .08, .02, .5), .8) for i in range(4)], (.5, board(210, .1), .6))
@snd("quest_open")
def _(): return reverb(mix(bp(noise(.35), 900, 4500) * np.hanning(int(.35 * SR)) * .5, *[(.15 + .08 * i, celesta(mtof(m), .5, .14), .55) for i, m in enumerate([72, 77, 81, 84])]), .9, .28)
@snd("quest_chest")
def _(): return reverb(mix(osc(curve(.3, (0, 130), (1, 260)) * (1 + .1 * np.sin(2 * np.pi * 31 * t_(.3))), "saw", 20) * env(.3, .03, None, .05) * .3, (.32, board(170, .1), .7), *[(.36 + .05 * i, celesta(mtof(m), .6, .16), .5) for i, m in enumerate([77, 81, 84, 89, 93])], (.5, sparkle(10, .5, seed=61), .35)), .9, .28)
@snd("quest_heal")
def _(): return reverb(mix(*[(i * .14, tick(1500), .5) for i in range(3)], (.42, sum(osc(curve(.5, (0, float(mtof(m))), (1, float(mtof(m + 5)))), "tri", 7) for m in (65, 69, 72)) * env(.5, .06, None, .2) * .3), (.7, celesta(mtof(89), .6, .16), .6)), .8, .25)
@snd("quest_heart")        # a heart goes
def _(): return reverb(mix(thump(120, 50, .2, .05, .5), (.2, thump(105, 45, .25, .06, .5), .8), (.45, bp(noise(.1), 1500, 7000) * env(.1, .001, .025), .8), (.47, sum(osc(curve(.6, (0, float(mtof(m))), (1, float(mtof(m - 3)))), "tri", 7) for m in (62, 65)) * env(.6, .01, None, .25) * .4)), .9, .25)

@snd("find")               # a treasure does its thing: a small brass key turns, and it glints
def _(): return reverb(mix(tick(1900) * .6, (.05, tick(1500), .5), (.09, celesta(mtof(86), .4, .1), .6), (.15, celesta(mtof(93), .45, .12), .5)), .6, .22)
@snd("find_clock")         # cuckoo! It calls every five seconds, so it is short
def _(): return mix(tick(1000) * .5, *[(.05 + s, np.sin(phase(np.full(int(d * SR), f))) * env(d, .012, None, .05) + bp(noise(d), f, f * 2.5) * env(d, .01, None, .05) * .12, .9) for s, d, f in ((0, .13, 784.), (.19, .2, 622.))])
@snd("find_box")           # a music box, running down as everyone nods off
def _(): return reverb(mix(*[(s, celesta(mtof(m), .7, .2), g) for s, m, g in ((0, 93, .7), (.17, 89, .65), (.35, 86, .6), (.55, 89, .55), (.78, 93, .5), (1.05, 88, .45), (1.4, 86, .4))], *[(i * .09, tick(2300), .06) for i in range(16)]), 1.1, .3)

@snd("boss_crack")         # a piece of its headgear breaks off and clatters away
def _(): return mix(hp(noise(.05), 900) * env(.05, .0004, .01) * 1.3, board(120, .25), (.03, bp(noise(.3), 500, 3500) * np.abs(np.sin(2 * np.pi * 23 * t_(.3))) * env(.3, .005, .09), .8), *[(.32 + s, board(190 + 25 * i, .08), .6 - .12 * i) for i, s in enumerate((0, .15, .25, .31))])

# --- seventh batch: fast, slow, big and small bolts. The first five go quietly on top of the usual casting sound ---
@snd("cast_round")         # big: a fat bubble of a bolt
def _(): return mix(np.sin(phase(curve(.2, (0, 95), (.25, 230), (1, 120)))) * env(.2, .006, .06), lp(noise(.12), 500) * env(.12, .004, .03) * 1.2)
@snd("cast_tiny")          # small: hardly more than a needle
def _(): return mix(np.sin(phase(curve(.06, (0, 4200), (1, 2500)))) * env(.06, .0005, .012), hp(noise(.02), 5000) * env(.02, .0004, .004) * .6)
@snd("cast_quick")         # fast: a zip that is gone at once
def _(): return mix(sweep(noise(.16), curve(.16, (0, 7500), (1, 1400)), 3, "band") * env(.16, .001, .035), osc(curve(.12, (0, 2600), (1, 500)), "saw", 10) * env(.12, .001, .02) * .3)
@snd("cast_slow")          # slow: heaved over the edge
def _(): return mix(lp(osc(curve(.32, (0, 150), (.4, 105), (1, 70)), "saw", 20), 700) * env(.32, .03, None, .16), sweep(noise(.3), curve(.3, (0, 300), (.5, 900), (1, 300)), 1.5, "band") * env(.3, .08, None, .14) * .7)
@snd("cast_late")          # off slowly, then away
def _(): return mix(osc(curve(.42, (0, 190), (.5, 270), (1, 1250)), "tri", 9) * curve(.42, (0, .5), (1, 1)) * env(.42, .02, None, .07) * .6, sweep(noise(.42), curve(.42, (0, 500), (1, 4800)), 2, "band") * curve(.42, (0, .1), (1, 1)) * env(.42, .02, None, .06) * .6)
@fus(45)  # Speeding Ticket: something goes past far too fast, a whistle, and a pen
def _():
    d = .7; f = curve(d, (0, 420), (.45, 460), (.55, 300), (1, 270)); by = curve(d, (0, .1), (.5, 1), (1, .1)); w = .3
    whistle = lambda n: (np.sin(phase(2350 + 130 * np.sin(2 * np.pi * 34 * t_(n)))) + bp(noise(n), 2000, 4500) * .25) * env(n, .008, None, .03) * .5
    return mix((lp(osc(f, "saw", 20), 2600) + bp(noise(d), 500, 3000) * .8) * by * env(d, .02, None, .05) * .7, (.6, whistle(.14)), (.8, whistle(w)), *[(1.2 + .07 * i, bp(noise(.05), 2500, 7000) * env(.05, .012, .012), .5) for i in range(5)], (1.58, mix(bp(noise(.1), 1500, 8000) * env(.1, .001, .03), board(260, .06) * .6), .8))
@fus(46)  # Cold Front: the weather forecast, then the weather
def _():
    d = 1.4; wind = sweep(noise(d), curve(d, (0, 350), (.5, 1500), (1, 500)) * (1 + .15 * np.sin(2 * np.pi * 2.3 * t_(d))), 5, "band") * env(d, .35, None, .5) * 1.3
    return reverb(mix(*[(.14 * i, celesta(mtof(m), .4, .1), .5) for i, m in enumerate([74, 81, 86])], (.3, wind), *[(.55 + .06 * i, bell(1900 + 330 * (i * 5 % 7), .22, .04), .28) for i in range(13)], (.9, thump(90, 40, .5, .14, .2), .6)), 1.4, .3)
@fus(47)  # Steamroller: chug, chug, a whistle, and something flattened
def _():
    chug = lambda g: mix(bp(noise(.13), 250, 1800) * env(.13, .012, .035), thump(110, 55, .13, .035, .2) * .8) * g; toot = lp(sum(osc(np.full(int(.35 * SR), f), "tri", 9) for f in (392., 494.)), 2500) * env(.35, .03, None, .08) * .35
    return mix(*[(.17 * i, chug(.6 + .08 * i)) for i in range(6)], (.2, toot), (.98, mix(thump(95, 30, .7, .17, 1), *[(.02 + .04 * i, board(150 + 35 * (i * 3 % 5), .08), .5) for i in range(8)], lp(noise(.6), 350) * env(.6, .02, None, .3) * 1.2), 1.1), (1.62, boing(.22, 380, 210, 22, .3), .3))
@fus(48)  # Pocket Sand: a rummage, "ha!", and a great deal of sand
def _(): return mix(*[(.09 * i, bp(noise(.07), 700, 3000) * env(.07, .015, .018), .5) for i in range(4)], (.42, wizard("a", .16, 330, 420), .8), (.48, sweep(noise(.9), curve(.9, (0, 7500), (.2, 5000), (1, 2600)), 1.2, "band") * (.6 + .4 * np.abs(signal.lfilter([1], [1, -.9], np.random.default_rng(48).uniform(-1, 1, int(.9 * SR)))) / 3).clip(0, 1.4) * env(.9, .004, .2)), *[(.55 + .028 * i * (1 + .03 * i), tick(2600 + 330 * (i * 5 % 7)), .22) for i in range(22)])

# --- eighth batch: casting in bursts and streams, and wards that do more ---
def pip(f, s): d = .07; return lp(np.sin(phase(curve(d, (0, f * 1.5), (.3, f), (1, f * .8)))) * env(d, .003, .016) + bp(np.random.default_rng(s).uniform(-1, 1, int(d * SR)), 500, 1800) * env(d, .003, .01) * .3, 2600)
for i, f in enumerate([330, 370, 300, 350]): S[f"cast_stream_{i+1}"] = lambda f=f, i=i: pip(f, 80 + i)  # soft and low, because it comes eight times a second or more
@snd("cast_pay")           # on top of a cast with something saved up
def _(): return drive(mix(thump(330, 70, .28, .06, 1), osc(curve(.2, (0, 900), (1, 180)), "saw", 14) * env(.2, .001, .05) * .4), 1.6)
@snd("ward_shove")         # personal space
def _(): return mix(thump(170, 60, .3, .07, .4), sweep(noise(.35), curve(.35, (0, 350), (.3, 1900), (1, 300)), 1.2) * env(.35, .008, .09) * .9, (.02, wizard("u", .16, 300, 190), .35))
@snd("ward_chill")
def _(): return mix(sweep(noise(.45), curve(.45, (0, 6500), (1, 1500)), 2, "band") * env(.45, .006, .12) * .8, *[(.03 * i, bell(2100 + 340 * (i * 3 % 5), .2, .04), .3) for i in range(6)])
@snd("blink")              # out through the scenery, in again over there
def _(): return mix(np.sin(phase(curve(.1, (0, 420), (1, 1900)))) * env(.1, .002, None, .02) * .7, (.02, bp(noise(.1), 1200, 6000) * env(.1, .002, .03), .6), (.13, np.sin(phase(curve(.14, (0, 1700), (1, 380)))) * env(.14, .002, .045), .8), (.14, sparkle(5, .25, seed=82), .3))
@fus(49)  # Drumroll: a drum roll. Naturally
def _(): return reverb(mix(*[(.04 * i, mix(bp(noise(.06), 700, 5500) * env(.06, .001, .016), thump(210, 170, .06, .015, .2) * .6), .2 + .025 * i) for i in range(18)], *[(.78 + .11 * i, mix(thump(150 - 14 * i, 60 - 4 * i, .3, .07, 1), bp(noise(.09), 700, 6000) * env(.09, .001, .025) * .7), .45 + .14 * i) for i in range(5)], (1.22, hp(noise(.9), 4500) * env(.9, .001, .25), .4)), .9, .18)
@fus(50)  # Popcorn Machine: one, two, then all of them
def _():
    r = np.random.default_rng(50); at = np.cumsum(.26 * .87 ** np.arange(34)); pop = lambda f: mix(np.sin(phase(curve(.05, (0, f * .5), (1, f * 1.4)))) * env(.05, .001, .012), hp(noise(.012), 1200) * env(.012, .0004, .003) * .7)
    return mix(lp(noise(1.9), 700) * env(1.9, .2, None, .3) * .18, *[(float(s), pop(r.uniform(500, 1150)), r.uniform(.5, .9)) for s in at], (1.75, bell(1760, .5, .13), .5))
@fus(51)  # Second Helping: a ladle, a slurp, and "ahh"
def _():
    d = .38; return reverb(mix(clang(1250, .25) * .35, (.12, lp(noise(.2), 900) * env(.2, .03, .06), .6), (.38, bp(noise(d) * (.5 + .5 * np.sin(2 * np.pi * 24 * t_(d))), 500, 2400) * curve(d, (0, .2), (1, 1)) * env(d, .02, None, .03), .7), (.82, wizard("a", .5, 250, 175, .02), .9), *[(.86 + .08 * i, celesta(mtof(m), .5, .14), .45) for i, m in enumerate([74, 78, 81, 86])]), .8, .22)
@fus(52)  # Get Lost: a deep breath, and everyone is somewhere else
def _():
    d = .4; return reverb(mix(bp(noise(d), 700, 2800) * curve(d, (0, .1), (1, .8)) * env(d, .05, None, .02) * .6, (.42, drive(wizard("a", .5, 330, 170) + wizard("a", .5, 165, 85), 2.2), .8), (.42, thump(170, 38, .6, .14, 1), 1.1), (.44, sweep(noise(.8), curve(.8, (0, 400), (.2, 4200), (1, 500)), 1.1) * env(.8, .01, .22), .9), *[(1.0 + .13 * i, board(150 + 40 * i, .09), .45 - .1 * i) for i in range(4)]), 1.2, .25)
@fus(53)  # Revenge Season: a western whistle, a clock, and five fast ones
def _(): return reverb(mix(*[(s, np.sin(phase(np.full(int(l * SR), float(mtof(m))) * (1 + .012 * np.sin(2 * np.pi * 6 * t_(l))))) * env(l, .02, None, .06), .45) for s, l, m in ((0, .12, 81), (.13, .12, 86), (.26, .12, 81), (.39, .12, 86), (.52, .42, 81))], (.98, tick(700), .7), *[(1.12 + .085 * i, mix(cast(1150 - 60 * i, 260, 90, 90 + i)[:int(.16 * SR)] * env(.16, .001, None, .05), thump(300, 80, .16, .04, .8) * .7), .6 + .08 * i) for i in range(5)]), 1.1, .22)
@fus(54)  # Walk-In Freezer: a heavy door, a compressor, and teeth
def _():
    hum = osc(np.full(int(1.3 * SR), 98.), "saw", 14) * (1 + .3 * np.sin(2 * np.pi * 12 * t_(1.3))); return reverb(mix(bp(noise(.12), 800, 4000) * env(.12, .01, .03) * .7, (.1, thump(120, 42, .45, .11, 1), 1), (.12, clang(260, .4), .3), (.25, lp(hum, 600) * env(1.3, .15, None, .4), .35), (.3, S["freeze"](), .8), *[(.75 + .045 * i, tick(1700 if i % 2 else 1450), .4) for i in range(14)]), 1.1, .25)
@fus(55)  # Parting Gift: gone, a ribbon, and tick, tick
def _(): return mix(S["blink"](), (.3, bp(noise(.22), 1500, 6500) * np.hanning(int(.22 * SR)), .5), *[(.55 + .11 * i, mix(thump(300 + 40 * i, 150, .09, .025, .4), bell(1500 + 260 * i, .15, .03) * .4), .7) for i in range(3)], *[(.95 + .1 * i, tick(1200), .4 + .06 * i) for i in range(4)], (1.38, boom(.8, 55, .12, 55), 1))

# --- ninth batch: more takes of what is heard most ---
def _fizz(seed, top, drop, tail): d = .3; r = np.random.default_rng(seed).uniform(-1, 1, int(d * SR)); return mix(sweep(r, curve(d, (0, top), (1, 900)), 2, "band") * env(d, .002, tail), osc(curve(.18, (0, drop), (1, drop * .27)), "tri", 7) * env(.18, .002, .04) * .5)
for i, a in enumerate([(91, 6300, 610, .06), (92, 8600, 830, .055), (93, 5200, 540, .08)]): S[f"fizz_{i+2}"] = lambda a=a: _fizz(*a)
def _hop(f, k): return mix(np.sin(phase(curve(.2, (0, 260 * f), (.5, 130 * f), (1, 420 * f)))) * env(.2, .003, .07), (.15 * k, np.sin(phase(curve(.12, (0, 300 * f), (1, 720 * f)))) * env(.12, .003, .04), .5), bp(noise(.08), 400 * f, 2600) * env(.08, .002, .02) * .35)
for i, a in enumerate([(.92, 1.1), (1.09, .9)]): S[f"hop_{i+2}"] = lambda a=a: _hop(*a)
def _land(f, late): return drive(mix(thump(180 * f, 50 * f, .32, .075, .8), lp(noise(.25), 1300) * env(.25, .001, .045) * .8, *[(.03 + late * i, bp(noise(.03), 900 * f, 3400) * env(.03, .001, .007), .35 - .08 * i) for i in range(4)]), 1.3)
for i, a in enumerate([(.9, .07), (1.12, .04)]): S[f"land_{i+2}"] = lambda a=a: _land(*a)
def _reflect(f, seed): return mix(hp(noise(.02), 1500) * env(.02, .0004, .005), bell(1245 * f, .55, .13), bell(1865 * f, .4, .09) * .5, (.02, np.sin(phase(curve(.2, (0, 900 * f), (1, 2300 * f)))) * env(.2, .002, .05), .4))
for i, f in enumerate([.89, 1.12]): S[f"reflect_{i+2}"] = lambda f=f, i=i: _reflect(f, i)

# --- tenth batch: the classes ---
def stones(n, d, lo=500, hi=2600, seed=1): r = np.random.default_rng(seed); return mix(*[(d * r.uniform(0, 1) ** 1.4, bp(r.uniform(-1, 1, int(.06 * SR)), lo * r.uniform(.7, 1.5), hi) * env(.06, .001, .012) + thump(r.uniform(160, 420), 90, .06, .014, .3) * .6, r.uniform(.35, .9)) for _ in range(n)])
def whoosh(d, a, b, q=1.4): return sweep(noise(d), curve(d, (0, a), (.5, b), (1, a)), q, "band") * np.hanning(int(d * SR)) ** 1.3
def note(m, d, tau): return osc(np.full(int(d * SR), float(mtof(m))), "saw", 20) * env(d, .002, tau)
def chord(root, d, tau, hard=3.): return lp(drive(note(root, d, tau) + note(root + 7, d, tau) + note(root + 12, d, tau) * .8, hard), 4200)
# Bulldozer
@snd("rubble")
def _(): return mix(stones(12, .28, seed=2), sweep(noise(.3), curve(.3, (0, 350), (1, 1300)), 1.4, "band") * env(.3, .02, .1) * .8, (.27, board(120, .16), .8), (.27, clang(240, .25), .25))
@snd("boulder")
def _(): return drive(mix(clang(180, .3) * .4, whoosh(.4, 250, 1300) * .9, thump(130, 38, .5, .13, .9) * 1.1, (.03, stones(7, .3, seed=4), .5)), 1.3)
@snd("stone_break")
def _(): return drive(mix(thump(200, 45, .4, .09, 1), stones(20, .45, 400, 3200, 5) * 1.1, lp(noise(.4), 900) * env(.4, .001, .08) * .7), 1.3)
@snd("squash")
def _(): return mix(thump(210, 55, .22, .05, .8), (.02, squelch(.16, 260, 80), .8), (.13, sum(hold(m, .42, "pulse", 12) for m in (62, 65, 68)) * curve(.42, (0, 1), (1, .1)) * env(.42, .01, None, .1) * .28), (.13, bp(noise(.4), 700, 2800) * env(.4, .01, None, .15) * .22))
@snd("swing")
def _(): return mix(whoosh(.5, 180, 900), whoosh(.5, 60, 170, 1) * .8, *[(.06 * i, bell(1500 + 260 * (i * 3 % 4), .06, .012), .1) for i in range(8)])
# Magic Show
@snd("double_pop")
def _(): return reverb(mix(party(12) * .8, bp(noise(.3), 500, 2600) * env(.3, .003, .07) * .7, *[(.07 + .045 * i, bp(noise(.03), 1800 + 260 * i, 7000) * env(.03, .002, .008), .45) for i in range(8)], (.1, np.sin(phase(curve(.4, (0, 1250), (1, 330)) * (1 + .03 * np.sin(2 * np.pi * 14 * t_(.4))))) * env(.4, .01, None, .1), .32)), .5, .2)
@snd("switch")
def _(): return reverb(mix(*[(.03 * i, bp(noise(.035), 1500 + 350 * i, 7000) * env(.035, .003, .009), .7) for i in range(5)], (.13, np.sin(phase(curve(.1, (0, 420), (1, 1300)))) * env(.1, .003, .035), .5), (.2, celesta(mtof(86), .4, .11), .5), (.26, celesta(mtof(93), .5, .13), .5)), .5, .22)
@snd("rabbit")
def _(): return mix(party(13) * .5, (.05, boing(.3, 260, 620, 26, .3), .7), (.12, wizard("i", .09, 900, 1250), .6), (.25, wizard("i", .12, 1050, 1500), .6), *[(.42 + .13 * i, thump(300, 150, .06, .015, .3), .5) for i in range(3)])
# Hearse
@snd("ghost")
def _(): d = 1.1; return reverb(mix(formants(osc(curve(d, (0, 180), (.4, 420), (1, 560)) * (1 + .035 * np.sin(2 * np.pi * 6.5 * t_(d))), "saw", 32), VOW["u"]) * env(d, .08, None, .5) * 1.6, sweep(noise(d), curve(d, (0, 400), (1, 3000)), 3, "band") * env(d, .1, None, .5) * .5, *[(.12 * i, bell(mtof(m), .7, .18), .28) for i, m in enumerate([62, 65, 68, 74])]), 1.1, .35)
@snd("rise")
def _(): return reverb(mix(creak(.42, 60, 170, 21), (.38, board(80, .35), 1.2), (.38, stomp(), .7), (.44, sum(hold(m, .8, "pulse", 14) for m in (50, 57, 62, 66)) * env(.8, .01, None, .4) * .3), (.5, sparkle(9, .5, seed=71), .5)), .9, .25)
@snd("rites")
def _(): return reverb(mix(S["rise"](), (.4, bell(mtof(38), 1.6, .5), .9), (.4, bell(mtof(44), 1.5, .4), .5), (.5, giant((0, .5, "a", 150, .6)), .6)), 1., .25)
@snd("fade")
def _(): d = .8; return reverb(mix(party(14) * .35, formants(osc(curve(d, (0, 620), (1, 130)) * (1 + .05 * np.sin(2 * np.pi * 7 * t_(d))), "saw", 32), VOW["o"]) * env(d, .02, None, .4) * 1.5, bp(noise(d), 900, 4000) * env(d, .01, .2) * .35), .8, .3)
@snd("haunt")
def _(): d = .5; return reverb(mix(sweep(noise(d), curve(d, (0, 2800), (1, 350)), 3, "band") * env(d, .03, None, .2), np.sin(phase(curve(d, (0, 700), (1, 190)) * (1 + .08 * np.sin(2 * np.pi * 15 * t_(d))))) * env(d, .02, None, .15) * .6, (.26, gulp(.8), .6)), .6, .25)
# Garden Shed
@snd("plant")
def _(): return mix(lp(noise(.08), 1300) * env(.08, .002, .02), (.05, np.sin(phase(curve(.16, (0, 220), (1, 820)))) * env(.16, .006, None, .05), .7), (.19, thump(420, 260, .06, .015, .4), .6), (.21, celesta(mtof(81), .3, .08), .4), (.27, celesta(mtof(86), .3, .09), .35))
@snd("wilt")
def _(): return mix(bp(noise(.06), 900, 5000) * env(.06, .001, .015), (.02, squelch(.14, 260, 130), .6), (.07, np.sin(phase(curve(.32, (0, 720), (1, 170)))) * env(.32, .01, None, .12), .5), *[(.1 + .06 * i, bp(noise(.04), 2200, 7000) * env(.04, .008, .01), .25) for i in range(4)])
@snd("compost")
def _(): return mix(squelch(.2, 90, 320), (.1, boom(.5, 70, .08, 72), .8), *[(.13 + .025 * i, tick(600 + 140 * (i * 3 % 5)), .4) for i in range(5)], (.14, squelch(.25, 200, 80), .5))
@snd("chomp")
def _(): return mix(creak(.12, 120, 260, 23) * .4, (.1, board(170, .14), 1.1), (.105, hp(noise(.03), 1800) * env(.03, .0006, .007), .7), (.2, munch(0), .7), (.42, gulp(.85), .5))
for i, f in enumerate([1., 1.13, .9]):
    S[f"flower_cast_{i+1}"] = lambda f=f, i=i: mix(np.sin(phase(curve(.11, (0, 380 * f), (.4, 900 * f), (1, 520 * f)))) * env(.11, .003, .03), bp(np.random.default_rng(80 + i).uniform(-1, 1, int(.07 * SR)), 1200, 5000) * env(.07, .002, .015) * .5)
# Ice Cream Truck
@snd("axel")
def _(): return mix(*[(.12 * i, whoosh(.2, 900 + 300 * i, 4200 + 500 * i, 2), .6 + .1 * i) for i in range(3)], *[(.12 * i + .05, celesta(mtof(m), .35, .1), .5) for i, m in enumerate([81, 86, 90])], hp(noise(.4), 5000) * env(.4, .02, .1) * .25)
@snd("stuck")
def _(): return mix(squelch(.1, 200, 110) * .5, *[(.03 + .035 * i, bp(noise(.03), 2500 + 500 * (i * 3 % 4), 9000) * env(.03, .0006, .007), .6) for i in range(7)], (.24, bell(2093, .35, .08), .5), (.26, thump(260, 120, .12, .03, .6), .6))
@snd("chime")
def _(): return reverb(mix(*[(b * .13, celesta(mtof(m), .7, .17), .7) for b, m in ((0, 86), (1, 86), (2, 93), (3, 90), (4, 91), (5, 88), (6, 86))]), .7, .2)
# Tour Van. Everything with a note is in D, like the fight music
for i, r in enumerate([50, 53, 55]):  # the riff that a run of casts plays
    S[f"riff_{i+1}"] = lambda r=r: mix(chord(r, .32, .1) * .8, thump(170, 55, .16, .04, 1) * .9)
@snd("flop")
def _(): d = .2; return mix(osc(curve(d, (0, 900), (.3, 1250), (1, 620)) * (1 + .05 * np.sin(2 * np.pi * 32 * t_(d))), "tri", 7) * env(d, .008, None, .08) * .6, bp(noise(.06), 800, 3000) * env(.06, .002, .015) * .3)
@snd("feedback")
def _(): d = .7; return mix(osc(curve(d, (0, 500), (.12, 1175), (1, 1175)) * (1 + .01 * np.sin(2 * np.pi * 6 * t_(d))), "sqr", 7) * env(d, .02, None, .4) * .3, thump(150, 42, .4, .1, 1), whoosh(.45, 300, 2400) * .8)
@snd("power_chord")
def _(): return reverb(drive(mix(chord(38, .9, .3, 5) * 1.1, chord(50, .9, .25, 4) * .7, thump(160, 40, .4, .1, 1), hp(noise(.5), 5000) * env(.5, .001, .12) * .4), 1.3), .6, .15)
@snd("bass_drop")
def _(): d = 1.3; return drive(mix(np.sin(phase(curve(d, (0, 210), (.25, 62), (1, 30)))) * env(d, .002, .45) * 1.3, chord(26, 1.2, .4, 6) * .8, thump(220, 36, .5, .13, 1), hp(noise(.9), 4500) * env(.9, .001, .2) * .5), 1.5)
# Rolling Castle
@snd("shield_up")
def _(): return mix(whoosh(.16, 500, 2200) * .6, (.08, clang(330, .4), .7), (.08, board(150, .15), .7))
@snd("shield_down")
def _(): return mix(whoosh(.14, 1500, 600) * .5, (.07, board(120, .14), .7), (.07, clang(260, .2), .25))
@snd("shield_catch")
def _(): return mix(clang(520, .4) * .8, board(210, .12) * .7, (.04, celesta(mtof(81), .35, .1), .5))
@snd("shield_throw")
def _(): return mix(clang(400, .25) * .4, whoosh(.45, 500, 2800) * 1.1, *[(.05 + .075 * i, whoosh(.08, 1200, 3600, 2), .5 - .07 * i) for i in range(5)], thump(240, 90, .15, .04, .5) * .7)
@snd("shield_bounce")
def _(): return mix(clang(700, .6), clang(470, .35) * .5, thump(260, 110, .1, .025, 1) * .8)
@snd("shield_home")
def _(): return mix(whoosh(.12, 2400, 900) * .5, (.07, board(140, .18), 1), (.07, clang(390, .4), .5), (.14, celesta(mtof(86), .3, .09), .35))
@snd("shield_call")
def _(): return mix(np.sin(phase(curve(.13, (0, 1500), (1, 2300)))) * env(.13, .01, None, .03) * .5, (.17, np.sin(phase(curve(.2, (0, 1700), (.4, 2700), (1, 2000)))) * env(.2, .01, None, .06), .5), (.2, whoosh(.4, 400, 2600), .8))
@snd("shield_pour")
def _(): return mix(clang(500, .4) * .5, *[(.03 + .038 * i, bell(1200 + 330 * (i * 5 % 7), .14, .03), .55 - .02 * i) for i in range(14)], stones(6, .3, 1500, 7000, 9) * .3)
@snd("ghost_loop")
def _(): t = t_(4); return sum(np.sin(2 * np.pi * f * t + 3 * np.sin(2 * np.pi * .5 * k * t)) * a for k, (f, a) in enumerate([(220, .4), (261.75, .5), (311, .3)], 1)) * (.7 + .3 * np.sin(2 * np.pi * .75 * t)) + loopify(bp(noise(4.3), 500, 1500), 4, .25) * .25
@snd("shield_loop")
def _(): t = t_(1); return loopify(bp(noise(1.3), 700, 3200), 1, .25) * (.15 + .85 * (.5 - .5 * np.cos(2 * np.pi * 9 * t)) ** 2) + np.sin(2 * np.pi * 440 * t) * (.5 - .5 * np.cos(2 * np.pi * 9 * t)) ** 3 * .12
@snd("skate_loop")
def _(): t = t_(2); return loopify(bp(noise(2.3), 2200, 9000), 2, .25) * (.55 + .45 * np.sin(2 * np.pi * 1.5 * t) ** 2) + loopify(bp(noise(2.3), 300, 900), 2, .25) * .35
# The four fusions that need no class
@fus(56)
def _(): d = .7; return mix(osc(curve(d, (0, 480), (.5, 620), (1, 560)) * (1 + .04 * np.sin(2 * np.pi * 9 * t_(d))), "saw", 20) * curve(d, (0, .1), (1, .6)) * env(d, .03, None, .03) * .6, (.7, tick(1500), 1), (.76, gulp(1.6), .7), (.95, gulp(1.8), .7), (1.18, S["heal"](), .5))
@fus(57)
def _(): return reverb(mix(*[(s, bell(f, .5, .14), .7) for s, f in ((0, 1319), (.2, 1047))], (.5, bp(noise(.16), 900, 5000) * np.hanning(int(.16 * SR)), .6), *[(.62 + .16 * i, whoosh(.2, 300 + 120 * i, 1200 + 700 * i), .5 + .12 * i) for i in range(4)], (1.3, board(95, .3), 1.2), (1.3, stomp(), .8)), .5, .15)
@fus(58)
def _(): return mix(*[(.24 * i, mix(boing(.28, 130 + 40 * i, 380 + 90 * i, 22, .3) * .7, S["puff"]()[:int(.2 * SR)] * env(.2, .01, None, .04) * .5), .7 + .1 * i) for i in range(4)], (.98, boing(.6, 480, 120, 18, .35), .9), (1.35, stomp(), .8))
@fus(59)
def _(): return reverb(mix(*[(.06 + .11 * i * (1 - .035 * i), mix(clang(640 + 60 * i, .3) * .6, tick(1300) * .5), .5 + .06 * i) for i in range(7)], osc(np.full(int(.75 * SR), 73.4), "sqr", 9) * curve(.75, (0, .1), (1, .5)) * env(.75, .02, None, .03) * .4, (.86, whoosh(.5, 500, 4200), 1), *[(.88 + .03 * i, tick(900 + 170 * i), .5) for i in range(7)]), .5, .15)
# A hearse's passengers, and what the four fusions do in a fight
@snd("soul_out")
def _(): d = .42; return reverb(mix(osc(curve(d, (0, 330), (.6, 880), (1, 740)) * (1 + .03 * np.sin(2 * np.pi * 8 * t_(d))), "tri", 5) * env(d, .03, None, .15) * .5, whoosh(.3, 500, 1900) * .5, (.02, tick(620), .4)), .5, .25)
@snd("soul_send")
def _(): return reverb(mix(*[(.07 * i, mix(osc(curve(.55, (0, 420 + 90 * i), (.3, 780 + 120 * i), (1, 300 + 60 * i)) * (1 + .04 * np.sin(2 * np.pi * 7 * t_(.55))), "tri", 5) * env(.55, .02, None, .25) * .5, whoosh(.5, 400, 2600) * .6), .8) for i in range(3)], thump(180, 70, .2, .05, .6) * .6), .7, .3)
@snd("bite")
def _(): d = .13; return mix(osc(curve(d, (0, 560), (1, 700)), "saw", 16) * env(d, .01, None, .03) * .35, (.11, tick(1700), .7), (.14, gulp(1.8), .6))
@snd("castle_bounce")
def _(): return mix(boing(.6, 120, 420, 18, .35) * .9, S["puff"]()[:int(.22 * SR)] * env(.22, .004, None, .08) * .8, thump(150, 45, .3, .08, 1))
@snd("cling")
def _(): return mix(clang(820, .3) * .7, thump(300, 140, .07, .015, .8) * .6, (.03, tick(1500), .5))
@snd("fling")
def _(): return mix(*[(.035 * i, mix(clang(760 + 70 * i, .22) * .35, whoosh(.2, 700, 3400) * .6), .8) for i in range(4)])

# --- eleventh batch: friends online ---
@snd("friend_back")
def _(): return reverb(mix(*[(i * .08, celesta(mtof(m), .5, .14), .8) for i, m in enumerate([69, 74, 78, 81, 86])], (.3, talk([("e", .13, 1.7, 2.1, .02), ("i", .16, 2.2, 1.9, 0)]), .5)), .6, .2)
@snd("friend_out")   # sits under line_lost, which starts lower and later
def _(): return reverb(mix(*[(i * .11, celesta(mtof(m), .4, .12), .7) for i, m in enumerate([81, 77, 74])], (.3, np.sin(phase(curve(.3, (0, 520), (1, 260)))) * env(.3, .01, None, .12), .35)), .5, .2)
@snd("line_lost")
def _(): d = .75; f = curve(d, (0, 330), (.5, 300), (1, 90)); return reverb(mix((.16, osc(f, "tri", 9) * env(d, .02, None, .2) * (.6 + .4 * np.sign(np.sin(2 * np.pi * 11 * t_(d)))), .8), (.16, bp(noise(d), 900, 3800) * env(d, .03, .2) * (np.sin(2 * np.pi * 17 * t_(d)) > .2), .35), (.9, thump(150, 60, .2, .05, .5), .8)), .5, .15)
@snd("line_back")
def _(): return reverb(mix(tick(900), (.06, tick(1200), .8), (.12, np.sin(phase(curve(.25, (0, 260), (1, 780)))) * env(.25, .02, None, .06), .5), (.36, celesta(mtof(74), .5, .14), .8), (.44, celesta(mtof(81), .6, .16), .9)), .5, .2)
@snd("new_host")
def _(): return reverb(mix(party(15) * .4, *[(.08 + .13 * i, hold(m, .16, "sqr", 13) * env(.16, .006, None, .05), .4) for i, m in enumerate([62, 66, 69])], (.47, sum(hold(m, .5, "sqr", 11) for m in (62, 66, 69, 74)) * env(.5, .008, None, .25), .22), (.47, thump(140, 50, .3, .08, .6), .8)), .6, .2)
@snd("friend_ready")
def _(): return mix(tick(760) * .7, (.05, celesta(mtof(81), .3, .09), .7))
@snd("all_ready")
def _(): return reverb(mix(*[(.07 * i, celesta(mtof(m), .5, .15), .7) for i, m in enumerate([74, 78, 81, 86])], (.3, sum(hold(m, .4, "sqr", 11) for m in (62, 69, 74, 78)) * env(.4, .006, None, .2), .2), (.3, thump(170, 60, .22, .06, .6), .8)), .5, .2)
@snd("rematch")
def _(): return reverb(mix(*[(.12 * i, mix(thump(200 + 25 * i, 70, .16, .04, .8), clang(520 + 90 * i, .2) * .25), .7 + .1 * i) for i in range(3)], (.38, clang(880, .7), .7), (.38, sum(hold(m, .5, "sqr", 11) for m in (62, 69, 74)) * env(.5, .006, None, .25), .25)), .6, .2)
@snd("chat_open")
def _(): return mix(np.sin(phase(curve(.09, (0, 420), (1, 900)))) * env(.09, .004, .03) * .7, (.05, tick(1250), .4))
# What wizards mumble for each phrase of the quick chat, in the order of LINES in scripts/chat.gd: vowel, length, pitch from and to, pause
SAY = """i.12.1.5.1.6.02 a.3.2.1.1.4.0|o.2.1.8.1.5.02 o.28.1.5.1.0.0|i.12.1.5.1.7.03 i.24.1.9.1.3.0|u.3.1.1.1.8.0|e.12.1.1.1.2.02 e.3.1.5.0.9.0|o.13.1.8.1.8.02 e.08.1.5.1.5.01 a.3.2.1.1.6.0|
a.13.1.1.1.1.01 a.13.1.3.1.2.02 a.12.1.1.1.0.02 a.34.1.0.1.4.0|a.2.1.4.1.9.03 o.28.1.8.1.2.0|e.2.1.4.1.4.02 u.1.1.5.1.6.01 e.22.1.7.1.3.0|o.14.1.3.1.3.02 a.12.1.5.1.5.02 e.24.1.8.1.6.0|e.24.1.9.1.7.02 o.12.1.6.1.6.01 i.34.2.0.1.3.0|u.14.1.5.1.4.02 o.16.1.3.1.2.02 e.24.1.1.1.0.0|
o.24.1.7.1.3.02 i.24.1.3.1.1.0|u.18.1.4.1.6.02 a.26.1.7.1.2.0|a.11.1.9.2.0.01 i.1.2.0.2.0.01 a.16.2.1.2.4.0|i.18.1.3.1.3.02 e.14.1.4.1.3.01 i.22.1.4.1.0.0|a.1.1.4.1.4.01 o.14.1.6.1.6.02 e.12.1.5.1.4.02 a.28.1.9.1.0.0|u.12.1.0.1.0.02 i.12.1.0.1.1.02 e.18.1.2.1.0.02 a.3.0.9.0.7.0|
a.24.1.2.1.2.03 i.32.1.0.0.8.0|a.18.1.6.1.6.06 o.36.1.3.0.9.0|a.22.1.6.1.4.02 o.3.1.6.1.1.0|e.16.1.4.1.6.01 i.24.1.7.2.2.0|a.16.1.4.1.5.02 o.3.1.7.2.0.0|u.18.1.4.1.3.02 e.32.1.6.1.1.0|
e.1.1.3.1.3.01 i.1.1.3.1.3.01 a.14.1.3.1.3.02 i.2.1.4.1.1.0|a.16.1.0.1.1.02 a.13.1.0.1.0.03 o.28.1.2.0.8.0|a.2.1.5.1.5.02 a.34.1.8.1.2.0|a.16.1.5.1.7.01 e.1.1.5.1.5.01 a.32.2.0.1.3.0|i.16.1.4.1.5.01 a.34.1.8.2.2.0"""
def _said(line):  # numbers are written like 1.5 with the vowel in front, all joined by dots
    o = []
    for w in line.split():
        p = w.split("."); o.append((p[0], float("." + p[1]), float(p[2] + "." + p[3]), float(p[4] + "." + p[5]), float("." + p[6])))
    return o
for i, l in enumerate(SAY.replace("\n", "").split("|")): S[f"say_{i:02d}"] = lambda l=l: talk(_said(l), 165, .1)
@snd("react_0")   # love it
def _(): return mix(talk([("a", .14, 1.5, 1.9, .0), ("a", .3, 2.0, 1.5, 0)]), (.1, celesta(mtof(86), .35, .1), .35), (.18, celesta(mtof(90), .4, .12), .35))
@snd("react_1")   # ha ha
def _(): return talk([("a", .09, 1.8, 1.6, .05), ("a", .09, 1.7, 1.5, .05), ("a", .16, 1.6, 1.1, 0)])
@snd("react_2")   # whoa
def _(): return talk([("u", .1, 1.1, 1.4, 0), ("o", .42, 1.5, 1.0, 0)], 150, .3)
@snd("react_3")   # grr
def _(): d = .5; return drive(formants(osc(curve(d, (0, 95), (.4, 120), (1, 80)) * (1 + .3 * np.sin(2 * np.pi * 27 * t_(d))), "saw", 45), VOW["e"]) * env(d, .04, None, .12) * 2, 1.5)
# Marks for teammates: here, get them, that friend, help me
for i, (a, b, c) in enumerate([(74, 81, 0), (69, 69, 74), (74, 78, 81), (81, 80, 81)]):
    S[f"call_{i}"] = lambda a=a, b=b, c=c: mix(*[(.085 * j, mix(bell(mtof(m + 12), .28, .06) * .6, osc(np.full(int(.09 * SR), float(mtof(m))), "sqr", 9) * env(.09, .003, None, .03) * .25), .9) for j, m in enumerate([a, b, c]) if m])

# --- twelfth batch: thrown from the stands, teammates, Cauldron Ball, and cards ---
@snd("throw")
def _(): return mix(whoosh(.2, 500, 2400) * .8, (.02, np.sin(phase(curve(.14, (0, 300), (1, 620)))) * env(.14, .01, None, .05), .3))
@snd("bonk_0")   # a paper ball
def _(): return mix(bp(noise(.05), 900, 5000) * env(.05, .001, .012), *[(.03 + .03 * i, bp(noise(.025), 2000, 7000) * env(.025, .001, .006), .4 - .08 * i) for i in range(4)], thump(300, 160, .08, .02, .3) * .7)
@snd("bonk_1")   # a rubber duck
def _(): return mix(thump(320, 180, .06, .015, .4) * .5, *[(.02 + s, osc(curve(d, (0, a), (.4, b), (1, a * .85)) * (1 + .02 * np.sin(2 * np.pi * 45 * t_(d))), "tri", 9) * env(d, .008, None, .03), g) for s, d, a, b, g in ((0, .11, 900, 1500, .8), (.15, .14, 800, 1250, .6))])
@snd("bonk_2")   # a bread bun
def _(): return mix(thump(210, 90, .14, .035, .3), lp(noise(.1), 900) * env(.1, .002, .025) * .8, (.05, boing(.14, 220, 160, 30, .15), .25))
@snd("rescue")
def _(): return reverb(mix(party(16) * .5, (.04, S["wear_hat"](), .8), *[(.12 + .06 * i, celesta(mtof(m), .5, .15), .7) for i, m in enumerate([69, 74, 78, 81, 86])], (.36, talk([("e", .2, 1.7, 2.3, 0)]), .5)), .6, .2)
@snd("rescue_tick")
def _(): return mix(tick(880) * .6, celesta(mtof(74), .16, .045) * .5)
@snd("oop")
def _(): return mix(clang(560, .35) * .6, thump(300, 120, .14, .03, 1) * .9, (.03, whoosh(.22, 900, 4200), .7), (.03, celesta(mtof(86), .35, .1), .4))
@snd("zap")
def _(): d = .32; return mix(osc(np.full(int(d * SR), 98.), "sqr", 40) * (np.random.default_rng(161).uniform(0, 1, int(d * SR) // 900 + 1).repeat(900)[:int(d * SR)] > .35) * env(d, .001, .1) * .6, hp(noise(d), 3000) * (np.sin(2 * np.pi * 61 * t_(d)) > .3) * env(d, .001, .09) * .8, thump(250, 90, .12, .03, .8) * .6)
@snd("five")
def _(): return mix(hp(noise(.03), 1100) * env(.03, .0004, .007) * 1.2, bp(noise(.09), 700, 3200) * env(.09, .001, .018), (.07, celesta(mtof(81), .3, .09), .5), (.12, celesta(mtof(86), .35, .1), .5), (.08, whoosh(.3, 600, 3200), .4))
@snd("ball_in")
def _(): w = lambda d: (np.sin(phase(2350 + 130 * np.sign(np.sin(2 * np.pi * 34 * t_(d))))) + bp(noise(d), 2000, 5000) * .4) * env(d, .008, None, .03); return reverb(mix((0, w(.12), .5), (.17, w(.34), .6), (.5, thump(170, 45, .4, .1, .8), 1), (.52, boing(.4, 110, 240, 14, .3), .5)), .6, .15)
@snd("ball_two")
def _(): return reverb(mix(S["ball_in"](), *[(.55 + .12 * i, sum(hold(m + 12, .14, "sqr", 11) for m in ms) * env(.14 if i < 3 else .45, .004, None, .04)[:int(.14 * SR)], .28) for i, ms in enumerate([(57, 60, 65), (57, 60, 65), (60, 65, 69)])]), .5, .15)
for i, (f, k) in enumerate([(1., .3), (1.14, .24), (.88, .36)]):
    S["thump" if i == 0 else f"thump_{i+1}"] = lambda f=f, k=k: mix(thump(190 * f, 62 * f, .28, .06, .5), boing(k, 150 * f, 235 * f, 17, .22) * .55, bp(noise(.05), 300, 1500) * env(.05, .001, .012) * .5)
@snd("splash")
def _(): return reverb(mix(thump(150, 45, .35, .09, .4), sweep(noise(.6), curve(.6, (0, 3800), (.3, 1800), (1, 500)), 1.2, "band") * env(.6, .004, .16), *[(.18 + .05 * i, np.sin(phase(curve(.06, (0, 340 + 70 * (i * 5 % 7)), (1, 800 + 90 * (i * 3 % 5))))) * env(.06, .004, .018), .4) for i in range(9)]), .5, .15)
@snd("pot_shut")
def _(): return reverb(mix(S["splash"](), (.42, clang(210, 1.1), .9), (.42, board(75, .35), 1), *[(.75 + .2 * i, hold(m, .2, "saw", 20) * env(.2 if i < 2 else .2, .01, None, .05), .3) for i, m in enumerate([53, 52, 50])]), .7, .2)
@snd("two_left")
def _(): return reverb(mix(*[(.16 * i, mix(hold(m, .14, "sqr", 13) * .3, hold(m + 7, .14, "sqr", 13) * .2, thump(150, 60, .12, .03, .5)) , 1) for i, m in enumerate([65, 65, 65])], (.48, sum(hold(m, .6, "sqr", 11) for m in (65, 69, 72, 77)) * env(.6, .006, None, .3), .22), (.48, stomp(), .7)), .6, .2)
@snd("fame")
def _(): return mix(hp(noise(.02), 2500) * env(.02, .0004, .005), (.015, np.sin(phase(curve(.35, (0, 5200), (1, 9000)))) * env(.35, .1, None, .2), .08), (.04, bp(noise(.05), 1500, 7000) * env(.05, .001, .012), .5), *[(.1 + .09 * i, hold(m, .1 if i < 2 else .28, "sqr", 13) * env(.1 if i < 2 else .28, .004, None, .05), .3) for i, m in enumerate([74, 74, 81])])
@snd("owe")
def _(): return mix(*[(.045 * i, bp(noise(.03), 1500, 6000) * env(.03, .001, .008), .5) for i in range(4)], (.2, board(180, .1), .9), (.3, wizard("e", .1, 210, 190), .4), (.42, wizard("e", .14, 190, 150), .4))
@snd("pay")
def _(): return mix(bell(2350, .16, .035) * .6, (.035, bell(3140, .2, .045), .5), tick(1500) * .3)
@snd("steal")
def _(): return mix(whoosh(.16, 3200, 1100) * .7, *[(.1 + .06 * i, thump(420 - 30 * (i % 2), 260, .05, .012, .4), .5) for i in range(5)], (.42, bp(noise(.04), 1800, 7000) * env(.04, .002, .01), .7), (.46, wizard("i", .12, 520, 760), .4))
@snd("health_deal")
def _(): return mix(hp(noise(.02), 1200) * env(.02, .0005, .005), bp(noise(.06), 700, 3000) * env(.06, .001, .014) * .8, (.08, np.sin(phase(curve(.22, (0, 420), (1, 880)))) * env(.22, .01, None, .06), .45), (.08, np.sin(phase(curve(.22, (0, 880), (1, 420)))) * env(.22, .01, None, .06), .45), (.32, bell(1760, .3, .07), .4))
@snd("pain")
def _(): return mix(talk([("o", .13, 1.9, 1.3, 0)], 170, .05), thump(260, 130, .06, .015, .4) * .5)
@snd("hug")
def _(): d = .4; return reverb(mix(sweep(noise(d), curve(d, (0, 2600), (1, 300)), 1.6, "band") * curve(d, (0, .2), (1, 1)) * env(d, .03, None, .05), (.36, thump(190, 75, .2, .05, .3), 1), (.38, talk([("m", .3, 1.1, 1.5, 0)]), .6)), .4, .15)
@snd("picnic")
def _(): return mix(whoosh(.34, 400, 1700, 1) * .9, (.25, lp(noise(.12), 900) * env(.12, .003, .035), .8), *[(.42 + .09 * i, bell([1980, 2350, 2640][i], .18, .04), .35) for i in range(3)])
@snd("picnic_up")
def _(): return mix(whoosh(.3, 1500, 450, 1) * .9, (.22, board(190, .1), .6))
@snd("rope")
def _(): return creak(.38, 95, 165, 77)
@snd("picnic_loop")
def _():
    t = t_(4); o = np.zeros(len(t))
    for i, m in enumerate([77, 81, 84, 81, 79, 82, 86, 82]):
        x = celesta(mtof(m), .8, .2) * .5; k = int((i * .5) * SR); idx = (k + np.arange(len(x))) % len(o); np.add.at(o, idx, x)
    return o + .1 * sum(np.sin(2 * np.pi * f * t) for f in (174.5, 220, 261.75)) * (.7 + .3 * np.sin(2 * np.pi * .5 * t))
@snd("weight")   # goes under the heaviest moves of the classes
def _(): return drive(mix(thump(140, 34, .6, .15, .7), lp(noise(.3), 420) * env(.3, .002, .07) * .7), 1.5)
@snd("ice_land")
def _(): return mix(thump(170, 60, .22, .05, .5), *[(.015 + .025 * i, bp(noise(.03), 2600 + 400 * (i * 3 % 5), 9500) * env(.03, .0006, .007), .55) for i in range(8)], (.1, bell(2637, .3, .06), .3))
@snd("hit_shield")
def _(): return mix(clang(430, .5) * .8, thump(230, 70, .22, .055, 1), hp(noise(.03), 1200) * env(.03, .0005, .008) * .6)
@snd("hit_stone")
def _(): return drive(mix(thump(190, 42, .4, .1, 1), stones(9, .22, 400, 3000, 78) * .8, lp(noise(.25), 1000) * env(.25, .001, .05) * .7), 1.3)
@fus(60)
def _(): return reverb(mix(S["fame"](), (.42, S["pay"](), .8), (.55, S["pay"](), .7), (.68, S["pay"](), .8), (.85, talk([("a", .14, 1.6, 1.8, .02), ("i", .12, 1.8, 1.8, .02), ("a", .3, 2.0, 1.2, 0)]), .8)), .5, .2)
@fus(61)
def _(): return reverb(mix(*[(.13 * i, thump(330 - 30 * (i % 2), 200, .06, .015, .4), .5) for i in range(6)], (.85, S["steal"](), .8), (1.35, S["health_deal"](), .9), *[(1.7 + .16 * i, osc(np.full(int(.15 * SR), float([740, 587][i % 2])), "sqr", 7) * env(.15, .01, None, .03), .3) for i in range(5)]), .5, .15)
@fus(62)
def _(): return reverb(mix(*[(s, talk([("o", .16, a, a * .8, 0)], f), .6) for s, a, f in ((0, 1.7, 150), (.2, 1.5, 190), (.4, 1.9, 120), (.6, 1.6, 230))], (.9, S["hug"](), 1), (1.35, sum(hold(m, .8) for m in (62, 66, 69, 74)) * env(.8, .05, None, .4), .2)), .8, .3)

# --- second thoughts: whole matches showed that explosions, walls, knockouts and shoves were one and the same thud, and that what is
# heard forty times a minute needs more takes. `again` replaces an earlier sound without changing the noise of those that come after it.
def own_noise(seed, f):
    was = rng.bit_generator.state; rng.bit_generator.state = np.random.default_rng(seed).bit_generator.state; x = f(); rng.bit_generator.state = was; return x
def again(name, seed):
    def w(f):
        old = S[name]
        def both(): old(); return own_noise(seed, f)
        S[name] = both; return f
    return w
def more(name, seed):
    def w(f): S[name] = lambda: own_noise(seed, f); return f
    return w
def ring(d, parts): t = t_(d); return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / k) for f, a, k in parts) * env(d, .0006)
def grit(n, d, lo, hi, tau, late=1.6):
    """Loose bits: many short knocks, dense at first."""
    out = [np.zeros(int(d * SR))]
    for _ in range(n): f = rng.uniform(lo, hi); out.append((d * .85 * rng.random() ** late, bp(noise(.05), f * .75, f * 1.3) * env(.05, .0006, tau), rng.uniform(.25, 1)))
    return mix(*out)
def cast_more(i, f0, f1, body): more(f"cast_{i}", 500 + i)(lambda: cast(f0, f1, body, i))
for i, a in enumerate([(1120, 310, 104), (1000, 265, 86), (1240, 275, 98)]): cast_more(i + 4, *a)
def rapid(i, f0, f1, b):
    d = .11; more(f"cast_rapid_{i}", 510 + i)(lambda: mix(osc(curve(d, (0, f0), (1, f1)), "pulse", 14) * env(d, .0008, .025) * .7, thump(b * 2, b, .1, .022) * .7, hp(noise(.02), 3000) * env(.02, .0005, .004) * .2))
rapid(2, 1420, 460, 122); rapid(3, 1780, 390, 140); rapid(4, 1540, 350, 116)
def hit_more(i, f, m, wood):
    def go():
        clank = ring(.3, [(m * r, a, k) for r, a, k in [(1, 1, .05), (1.58, .8, .04), (2.46, .6, .035), (3.33, .4, .025), (4.9, .25, .02)]])
        return drive(mix(thump(f * 2.2, f * .55, .26, .07, .8), clank * .28, bp(noise(.12), 500, 3800) * env(.12, .0008, .028) * .9, (.004, board(wood, .14), .35)), 1.6)
    more(f"hit_{i}", 520 + i)(go)
hit_more(4, 142, 560, 210); hit_more(5, 164, 385, 175)
for i, f in enumerate([1330, 1180]): S[f"tick_{i + 4}"] = lambda f=f: own_noise(530, lambda: mix(tick(f), (.012, tick(f * 1.5), .25)))
for i, (a, b, c) in enumerate([(210, 380, 330), (175, 460, 270)]):
    more(f"bump_{i + 2}", 540 + i)(lambda a=a, b=b, c=c: (lambda d: mix(np.sin(phase(curve(d, (0, a), (.25, b), (1, c)) * (1 + .12 * np.sin(2 * np.pi * 30 * t_(d))))) * env(d, .003, .045), lp(noise(.03), 900) * env(.03, .001, .008) * .4))(.16))
@again("hit_me", 550)   # your own tank is hurt: a crack that small speakers have too, a dent, and the warning note falling a step
def _(): return drive(mix(thump(230, 48, .4, .1, .7) * .75, bp(noise(.06), 900, 5200) * env(.06, .0005, .012) * 1.1, ring(.35, [(466, .5, .07), (739, .35, .05), (1174, .22, .035)]) * .6, (.015, osc(curve(.3, (0, 311), (.35, 311), (.45, 233), (1, 220)), "sqr", 11) * env(.3, .003, .1), .42)), 1.6)
@again("wall", 551)     # it breaks: a snap, then a heap of pieces coming down. Hardly any thud, or it would be an explosion
def _(): return drive(mix(bp(noise(.07), 500, 6000) * env(.07, .0005, .016) * 1.3, board(150, .2) * .9, thump(180, 70, .2, .04, .4) * .5, (.05, grit(34, .8, 350, 2600, .012), 1.1), *[(.12 + .13 * k, board(rng.uniform(170, 330), .13), .55 - .08 * k) for k in range(5)]), 1.3)
@more("wall_2", 552)
def _(): return drive(mix(bp(noise(.09), 400, 5000) * env(.09, .0005, .02) * 1.2, board(125, .22) * .9, thump(160, 62, .2, .045, .4) * .5, (.04, grit(30, .9, 280, 2200, .014, 1.3), 1.1), *[(.17 + .11 * k, board(rng.uniform(150, 280), .14), .55 - .07 * k) for k in range(5)]), 1.3)
@again("die", 553)      # a knockout: the tank bursts like a paper bag, the wizard flies off, three notes come down after them, and a hubcap
def _():
    d = .85; f = curve(d, (0, 640), (.15, 820), (1, 90)) * (1 + .06 * np.sin(2 * np.pi * 13 * t_(d)))
    wail = formants(osc(f, "saw", 30), VOW["a"]) * env(d, .01, .4, .1)
    burst = bp(noise(.3), 700, 7500) * env(.3, .0006, .045) * 1.5 + np.pad(ring(.25, [(196, .9, .05), (415, .6, .035)]), (0, int(.3 * SR) - int(.25 * SR)))
    fall = [(.1 + .11 * i, celesta(mtof(m), .6, .16) + .3 * osc(np.full(int(.6 * SR), float(mtof(m - 12))), "tri", 5) * env(.6, .004, .1), .62) for i, m in enumerate([86, 80, 74])]
    return reverb(mix(drive(burst, 1.4) * .9, thump(170, 46, .5, .12, .5) * .8, (.05, wail, 1.25), *fall, (.75, tick(500), .5), (.98, tick(420), .35), (1.13, tick(380), .25)), .8, .15)
@again("boom_ice", 554) # ice bursting: glass first, hardly any fire
def _():
    gl = [(.45 * rng.random() ** 1.5, bell(rng.uniform(1700, 5400), .4, rng.uniform(.03, .08)), rng.uniform(.2, .6)) for _ in range(24)]
    return reverb(mix(thump(260, 74, .3, .07, 1) * .7, hp(noise(.35), 2400) * env(.35, .0006, .05) * 1.1, bp(noise(.12), 900, 2600) * env(.12, .001, .025) * .8, *gl), .9, .22)
@again("shock", 555)    # a cannonball: water, not fire. A slap, the splash going up, drops
def _():
    d = .75; return drive(mix(thump(190, 40, .5, .12, .6) * .9, bp(noise(.05), 700, 3500) * env(.05, .0006, .012) * 1.1, (.03, sweep(noise(d), curve(d, (0, 500), (.3, 3200), (1, 900)), 1.3, "band") * env(d, .06, .17) * 1.5), *[(.3 + .05 * k + rng.uniform(0, .03), np.sin(phase(curve(.05, (0, 700 + 90 * (k % 4)), (1, 1500)))) * env(.05, .002, .014), .3) for k in range(8)]), 1.4)
@again("weight", 556)   # with a knock on top, so that it isn't only for those with a big speaker
def _(): return drive(mix(thump(140, 34, .6, .15, .7), lp(noise(.3), 420) * env(.3, .002, .07) * .7, board(104, .22) * .55, bp(noise(.05), 500, 1600) * env(.05, .001, .012) * .5), 1.5)
@again("gate_slam", 557) # and the latch falls
def _(): return drive(mix(board(95, .3) * 1.1, thump(140, 58, .25, .05, 1) * .6, (.05, ring(.3, [(690, .5, .05), (1130, .35, .04), (1890, .2, .03)]), .8), (.13, ring(.2, [(820, .5, .03), (1410, .3, .02)]), .5)), 1.3)
for i, f in enumerate([1010, 1290]): more(f"fuse_tick_{i + 2}", 561 + i)(lambda f=f: mix(tick(f), bp(noise(.05), 2600, 8000) * env(.05, .001, .015) * .35))
@again("quake_warn", 563)   # more crockery: a rumble alone is lost in a fight
def _():
    d = 1.0; g = curve(d, (0, .08), (1, 1)); x = lp(noise(d), 160) * 3 * g + np.sin(2 * np.pi * 47 * t_(d)) * g * .5
    return mix(x * env(d, .02, None, .01) * .7, *[(.05 + .95 * (1 - (1 - i / 21) ** 1.6) * .97, mix(bell(1500 + 340 * (i * 5 % 4), .09, .02), board(300 + 40 * (i % 3), .06) * .5), .2 + .035 * i) for i in range(21)])
@more("bell_hit", 570)   # a bolt rings a brass bell: short, because it happens all round long
def _(): return reverb(mix(bell(1174.7, .7, .13), bell(1187, .5, .08) * .4, ring(.12, [(587.3, .7, .05)]) * .6, bp(noise(.02), 2000, 7000) * env(.02, .0004, .004) * .5), .5, .15)
@more("door_up", 571)    # up out of the floor in a blink, and it stands
def _(): return mix(sweep(noise(.1), curve(.1, (0, 500), (1, 2200)), 1.5, "band") * env(.1, .02, None, .02) * .8, (.09, drive(mix(board(135, .2), thump(170, 75, .16, .035, .5) * .6), 1.3)))
@more("door_down", 572)  # sinks away and lands softly
def _(): return mix(sweep(noise(.24), curve(.24, (0, 1500), (1, 350)), 1.5, "band") * env(.24, .015, None, .05), (.2, board(100, .14) * .6))
@more("hand_loop", 560) # a giant clock's hand: tick, tock, and the wheels in between
def _():
    x = np.zeros(2 * SR); parts = [(.05, mix(board(210, .16), bp(noise(.03), 1500, 5000) * env(.03, .0005, .006) * .8), 1), (1.05, mix(board(158, .2), bp(noise(.03), 1000, 3600) * env(.03, .0005, .008) * .7), .9)]
    parts += [(.3 + .25 * k + (.15 if k > 2 else 0), tick(620 + 60 * (k % 3)), .16) for k in range(6)]
    for at, y, g in parts: i = int(at * SR); np.add.at(x, (i + np.arange(len(y))) % len(x), y * g)
    return x
# --- how a round unfolds, and what still was a plain thud ---
def glug(d, n, lo, hi, seed): r = np.random.default_rng(seed); return mix(*[(d * r.random() ** 1.3, np.sin(phase(curve(.07, (0, f), (1, f * 1.9)))) * env(.07, .004, .022), r.uniform(.3, 1)) for f in r.uniform(lo, hi, n)])
for i, (f, k, seed) in enumerate([(50, .13, 1), (57, .11, 2), (45, .15, 3)]):   # explosions are potions: glass, a wet burst of colour, and what is left bubbles
    @again(f"boom_{i+1}", 580 + i)
    def _(f=f, k=k, seed=seed):
        d = .55; burst = drive(sweep(noise(d), curve(d, (0, 8500), (.08, 2600), (1, 260)), .9) * env(d, .001, k), 2)
        return drive(mix(burst * .75, thump(f * 3.6, f, .6, k * .95, .8), ring(.2, [(2310 + 90 * i, .22, .03), (3480, .16, .02), (4170, .1, .02)]), (.04, sweep(noise(.4), curve(.4, (0, 420), (.35, 2100), (1, 500)), 3, "band") * env(.4, .02, None, .2) * .75), (.12, glug(.5, 9, 210, 620, seed), .5)), 1.4)
@again("stone_break", 584)   # dry: a crack, and gravel
def _(): return drive(mix(bp(noise(.04), 1100, 5200) * env(.04, .0004, .009) * 1.4, ring(.12, [(870, .5, .02), (1430, .35, .014)]), thump(210, 95, .14, .03, .5) * .5, (.02, grit(26, .42, 700, 3600, .008), 1.0)), 1.3)
@again("train_hit", 585)     # iron: the buffer rings, and the driver leans on the whistle
def _(): return drive(mix(clang(196, .7) * 1.1, thump(150, 46, .4, .09, .8) * .7, bp(noise(.06), 700, 3800) * env(.06, .0005, .014), (.1, sum(osc(curve(.34, (0, f * .9), (.15, f), (1, f * .82)), "tri", 9) for f in (620, 780)) * env(.34, .02, None, .12) * .3)), 1.4)
@again("bass_drop", 586)     # wub: the filter opens four times on the way down
def _():
    d = 1.3; f = curve(d, (0, 110), (.12, 55), (1, 41)); w = .5 - .5 * np.cos(2 * np.pi * np.cumsum(np.interp(t_(d), [0, d], [7.5, 3.2])) / SR)
    return drive(mix(sweep(osc(f, "saw", 40) + .8 * osc(f * 1.007, "saw", 40), 160 + 2300 * w ** 1.6, 2.4) * env(d, .002, .75) * .8, np.sin(phase(f)) * env(d, .002, .6) * .8, thump(220, 40, .3, .07, 1) * .8), 1.6)
@again("council", 587)       # the wizards sing first, no explosion in the way
def _():
    d = 1.8; n = [50, 57, 62, 66, 69]; ch = [(.09 * k, formants(osc(np.full(int((d - .09 * k) * SR), float(mtof(m))) * (1 + .007 * np.sin(2 * np.pi * (5 + k * .3) * t_(d - .09 * k) + k)), "saw", 30), VOW["a" if k % 2 else "o"]) * env(d - .09 * k, .04, .6, .25), .7) for k, m in enumerate(n)]
    return reverb(mix(*ch, (.4, bell(mtof(74), 1.2, .4), .5), (.42, sparkle(16, 1.1, seed=9), .4), thump(120, 50, .3, .07, .2) * .4), 1.6, .35)
for i, (tone, lift) in enumerate([(174.6, 1.12), (130.8, .9)]):   # the final kill needn't be the same tape every round
    @more(f"final_kill_{i+2}", 590 + i)
    def _(tone=tone, lift=lift, i=i):
        pre = sweep(noise(.16), curve(.16, (0, 400 * lift), (1, 9000)), 2, "band") * curve(.16, (0, .02), (1, 1))
        sub = np.sin(phase(curve(2.2, (0, 130 * lift), (.08, 58 * lift), (1, 26 * lift)))) * env(2.2, .001, .75, .3)
        tail = sweep(noise(1.9), curve(1.9, (0, 5000), (.1, 900), (1, 90)), 1) * env(1.9, .001, .5, .2)
        ringing = ring(2.0, [(tone * r, a, k) for r, a, k in ([(1, .5, .7), (2.76, .3, .4), (5.4, .16, .25)] if i == 0 else [(1, .5, .8), (1.5, .35, .6), (2.02, .25, .5), (3.01, .15, .3)])])
        return reverb(mix(pre * .8, (.22, drive(mix(sub * 1.1, tail * .6, bp(noise(.05), 900, 5000) * env(.05, .0005, .012)), 1.6), 1), (.22, ringing, .55)), 1.6, .25, 3500)
@more("gasp", 592)           # the winner had next to nothing left: a crowd draws its breath
def _():
    o = []
    for k in range(7): d = .42 + .05 * (k % 3); f = 150 + 47 * k; o.append((.02 * (k % 4), formants(noise(d) * 1.6 + osc(curve(d, (0, f), (1, f * 1.5)), "saw", 24) * .28, VOW["a" if k % 2 else "o"]) * curve(d, (0, .05), (.7, 1), (1, .02)), .5))
    return reverb(mix(*o, (.5, formants(noise(.5), VOW["o"]) * env(.5, .1, None, .3) * .35)), .8, .2)
@more("close_call", 593)     # you live, just: a gulp over a string that trembles away
def _():
    d = .8; s = (osc(np.full(int(d * SR), 466.2), "saw", 20) + osc(np.full(int(d * SR), 493.9), "saw", 20)) * (.6 + .4 * np.sin(2 * np.pi * 15 * t_(d))) * env(d, .005, None, .6)
    return reverb(mix(lp(s, 3200) * .3, (.03, gulp(1.15), 1.0), (.3, thump(95, 44, .22, .06, .1), .8), (.47, thump(80, 40, .22, .06, .1), .55)), .6, .2)
for i, f in enumerate((1, .84)):   # a barrel of potion: the cork, then a wall of it
    @more("keg" if i == 0 else "keg_2", 595 + i)
    def _(f=f, i=i):
        d = 1.0; return reverb(drive(mix(ring(.2, [(300 * f, .8, .04), (520 * f, .5, .03)]), thump(170 * f, 33 * f, .9, .24, .9) * 1.2, (.02, sweep(noise(d), curve(d, (0, 700), (.22, 4200 * f), (1, 380)), 1.3, "band") * env(d, .05, .26) * 1.7), (.02, board(92 * f, .3), .7), (.25, glug(.8, 20, 150, 520, 40 + i), .75), *[(.1 + .09 * k, board(180 + 35 * (k * 2 % 5), .1), .3) for k in range(5)]), 1.5), 1.1, .2, 3500)
@more("keg_back", 597)       # rolls in, stands up
def _(): return mix(*[(.07 * k, board(150 + 14 * (k % 2), .09), .25 + .08 * k) for k in range(5)], (.4, board(112, .22), .9), (.41, glug(.12, 3, 260, 420, 7), .4))
@more("gun_fuse", 598)       # a crank and a fizzing fuse, for the .45 s between the bell and the shot
def _(): d = .45; return mix(bp(noise(d) * (.5 + .5 * np.sin(2 * np.pi * 47 * t_(d))), 2600, 9000) * curve(d, (0, .15), (1, 1)) * env(d, .01, None, .01) * .5, *[(.05 * k, tick(700 + 45 * k), .5) for k in range(8)])
@more("gun", 599)            # a big toy cannon: a tin bark and a cork leaving
def _(): return reverb(drive(mix(thump(260, 44, .6, .14, 1) * 1.1, clang(150, .5) * .8, bp(noise(.12), 400, 3600) * env(.12, .0006, .03) * 1.3, (.01, np.sin(phase(curve(.16, (0, 900), (1, 210)))) * env(.16, .002, .05), .6), (.05, whoosh(.45, 2400, 500), .7)), 1.6), .9, .2, 4000)
# Twists: a card turned over with a raised eyebrow, then what kind of round it will be
@more("twist", 610)
def _(): return reverb(mix(whoosh(.18, 700, 3200) * .7, (.13, bp(noise(.03), 1500, 6000) * env(.03, .0005, .007)), *[(.15 + .13 * k, celesta(mtof(m), .5, .16) + .25 * hold(m - 12, .5, "tri", 5) * env(.5, .004, .1), .7) for k, m in enumerate((74, 80, 77, 83))]), .7, .22)
@more("twist_back", 611)     # everyone turns around, back to back
def _(): return mix(whoosh(.22, 400, 1500) * .8, (.2, whoosh(.22, 500, 1900) * .8), (.42, board(140, .16), .8), (.45, board(118, .16), .8))
@more("twist_table", 612)    # the lava already bubbles at the edge
def _(): return mix(lp(noise(.9), 260) * env(.9, .15, None, .35) * 1.6, glug(.75, 12, 95, 260, 612) * 1.1, (.1, osc(curve(.5, (0, 330), (1, 175)), "tri", 7) * env(.5, .02, None, .2) * .3))
@more("twist_cold", 613)     # teeth chatter
def _(): return reverb(mix(*[(.045 * k + .003 * (k % 3), tick(1900 + 130 * (k % 2)), .5 - .02 * k) for k in range(14)], *[(.05 + .13 * k, bell(f, .4, .07), .22) for k, f in enumerate((3951, 3520, 2960, 2637))], hp(noise(.6), 4500) * env(.6, .2, None, .3) * .12), .7, .25)
@more("twist_awake", 614)    # the wands wake up
def _(): return reverb(mix(osc(curve(.3, (0, 260), (1, 1040)), "tri", 9) * env(.3, .02, None, .04) * .5, (.24, sum(celesta(mtof(m), .7, .2) for m in (74, 81, 86)) * .4), (.24, sparkle(8, .4, seed=614), .5)), .6, .2)
@more("twist_main", 615)     # ringside
def _(): return reverb(mix(*[(.2 * k, clang(690, .8) * .8 + bell(1380, .8, .2) * .4, 1) for k in range(3)]), .8, .2)
@more("twist_again", 616)    # back it goes, and there you are again
def _(): return reverb(mix(np.sin(phase(curve(.32, (0, 1500), (1, 420)) * (1 + .2 * signal.square(2 * np.pi * 27 * t_(.32))))) * env(.32, .01, None, .03) * .4, (.36, celesta(mtof(81), .5, .15), .8), (.5, celesta(mtof(86), .6, .18), .8)), .6, .22)
@more("twist_wanted", 617)   # a whistle across an empty street
def _():
    ns = [(81, .09), (86, .09), (81, .09), (86, .09), (81, .42), (77, .16), (79, .16), (74, .5)]; o = []; at = 0
    for m, d in ns: f = float(mtof(m)); o.append((at, (np.sin(phase(curve(d, (0, f * .97), (.2, f), (1, f)) * (1 + .008 * np.sin(2 * np.pi * 6 * t_(d))))) + bp(noise(d), f * .8, f * 1.6) * .12) * env(d, .012, None, .03), .5)); at += d
    return reverb(mix(*o), 1.2, .35)
@more("twist_first", 618)    # loaded: clack, and it hums
def _(): return mix(ring(.2, [(720, .6, .03), (1310, .4, .02), (2240, .2, .015)]), (.12, ring(.2, [(540, .7, .035), (990, .4, .025)])), (.12, bp(noise(.03), 1200, 5000) * env(.03, .0005, .007)), (.18, osc(curve(.55, (0, 110), (1, 330)), "saw", 22) * env(.55, .05, None, .12) * .35))
@more("bounty", 619)         # paid out: the till, and coins on the counter
def _(): return reverb(mix(ring(.12, [(480, .6, .02), (930, .3, .015)]), (.09, bell(2093, .9, .22), .9), (.09, bell(2637, .9, .2), .6), *[(.22 + .07 * k * .93 ** k, bell(rng.uniform(3200, 4700), .22, .035), .4) for k in range(9)]), .6, .18)

@more("door_rattle", 660)  # a bell's doors shake in their slots before they move
def _(): return mix(*[(.045 * i, mix(board(230 + 35 * (i % 2), .05), bp(noise(.02), 1200, 4500) * env(.02, .0005, .005) * .6), .45 + .09 * i) for i in range(6)])

@more("sheet_crack", 661)  # a piece of floor is about to go: it groans, and the cracks come faster and faster
def _():
    d = 1.18; x = sweep(noise(d), curve(d, (0, 240), (d, 620)), 6, "band") * env(d, .1, None, .04) * 1.1
    return mix(x, *[(1.1 * (1 - (1 - i / 13) ** 1.7), mix(board(330 - 9 * i, .06), bp(noise(.03), 900, 5200) * env(.03, .0004, .006) * 1.1), .35 + .05 * i) for i in range(13)])
@more("sheet_fall", 662)   # and it drops: a snap, a long way down, and a thud far below
def _(): return mix(bp(noise(.06), 700, 6000) * env(.06, .0004, .014) * .9, board(150, .2) * .9, thump(150, 45, .3, .07, .4) * .8, (.05, sweep(noise(.6), curve(.6, (0, 1300), (.6, 180)), 1.6, "band") * env(.6, .03, None, .2) * .55), (.8, thump(80, 38, .28, .08, .3) * .45))
@more("door_shake", 663)   # a door that will sink by itself: it knocks in its slot, harder and harder
def _(): return mix(*[(.095 * i, mix(board(215 + 35 * (i % 2), .06), bp(noise(.02), 1200, 4500) * env(.02, .0005, .005) * .6), .3 + .055 * i) for i in range(12)])

def folk(r, d, n, f, vowels, late=.12, loud=None):
    """Many small wizards at once, each with a voice, a vowel and a moment of their own. f(pitch, x) is the pitch along the voice, x from 0 to 1."""
    out = np.zeros(int((d + late) * SR) + SR // 10)
    for k in range(n):
        q = r.uniform(230, 520); m = d * r.uniform(.75, 1); x = np.linspace(0, 1, int(m * SR)); i = int(r.uniform(0, late) * SR)
        w = formants(osc(f(q, x) * (1 + .012 * np.sin(2 * np.pi * r.uniform(4, 7) * x * m + k)), "saw", 18), [(a * 1.18, g) for a, g in VOW[vowels[k % len(vowels)]]])
        out[i:i + len(w)] += w * env(m, r.uniform(.03, .1), None, m * .4) * r.uniform(.5, 1)
    return out / n ** .5
@more("crowd_loop", 670)   # small wizards around the arena, waiting: a murmur without words
def _():
    r = np.random.default_rng(670); n = 8 * SR; x = np.zeros(n)
    for k in range(150):
        d = r.uniform(.12, .4); q = r.uniform(170, 390); a = r.uniform(.85, 1.2)
        w = formants(osc(curve(d, (0, q), (.5, q * a), (1, q * .9)), "saw", 14), VOW["aeoum"[k % 5]]) * env(d, .03, None, .06) * r.uniform(.25, 1)
        i = r.integers(0, n); np.add.at(x, (i + np.arange(len(w))) % n, w)
    return x
@more("cheer", 671)        # one is out: the crowd likes that
def _(): r = np.random.default_rng(671); return reverb(mix(folk(r, .95, 26, lambda q, x: q * (1 + .55 * np.sin(np.pi * np.minimum(1, x * 1.3)) ** .7), "ea"), bp(noise(1.0), 900, 3800) * env(1.0, .08, None, .6) * .1), .9, .25)
@more("cheer_2", 672)      # and again, with a whistle
def _(): r = np.random.default_rng(672); return reverb(mix(folk(r, .85, 24, lambda q, x: q * 1.1 * (1 + .4 * x - .5 * x ** 3), "ao"), (.2, np.sin(phase(curve(.42, (0, 1500), (.3, 2500), (.45, 2100), (1, 3000)))) * env(.42, .02, None, .08) * .22)), .9, .25)
@more("crowd_ooh", 673)    # both are nearly done for
def _(): r = np.random.default_rng(673); return reverb(folk(r, .9, 22, lambda q, x: q * (1.1 - .28 * x), "ou", .08), .9, .25)
@more("crowd_hush", 674)   # everyone tells everyone to be quiet
def _():
    r = np.random.default_rng(674)
    return mix(*[(r.uniform(0, .3), bp(noise(d), r.uniform(1800, 2600), r.uniform(5200, 7600)) * env(d, .06, None, d * .5), r.uniform(.3, 1)) for d in r.uniform(.35, .75, 8)])
@more("crowd_win", 675)    # the match is won: hats in the air
def _():
    r = np.random.default_rng(675); claps = [(r.uniform(.2, 3.3), bp(noise(.03), r.uniform(900, 1500), r.uniform(2600, 4200)) * env(.03, .0006, .008), r.uniform(.1, .4)) for _ in range(230)]
    return reverb(mix(folk(r, 1.5, 30, lambda q, x: q * (1 + .6 * np.sin(np.pi * np.minimum(1, x * 1.4)) ** .6), "ae"), (1.1, folk(r, 1.3, 26, lambda q, x: q * 1.15 * (1 + .35 * np.sin(np.pi * x)), "ao"), .9), (2.1, folk(r, 1.2, 22, lambda q, x: q * (1.1 + .3 * np.sin(np.pi * x)), "ea"), .7), *claps), 1.0, .25)

# --- the starters, which are bolder than the same cards later on ---
@more("cast_handful", 680)  # eight small bolts at once: a dry cough of a barrel, then a rattle of them leaving
def _():
    r = np.random.default_rng(680)
    return drive(mix(thump(300, 70, .22, .055, 1.2), sweep(noise(.2), curve(.2, (0, 6500), (1, 700)), 1.2) * env(.2, .0008, .035) * .9, *[(.004 + .009 * i, np.sin(phase(curve(.09, (0, r.uniform(1300, 2300)), (1, r.uniform(420, 700))))) * env(.09, .001, .022), .34) for i in range(8)]), 1.3)
def swish(d, turns, lo, hi, seed=0):
    """Something flat that spins as it flies: air that comes and goes."""
    t = t_(d); beat = (.5 + .5 * np.cos(2 * np.pi * turns * t - np.pi)) ** 2.2
    return sweep(noise(d), lo + (hi - lo) * beat, 1.6, "band") * (.12 + beat)
@more("cast_boomer", 681)   # thrown with the whole arm: heavy wood, turning
def _(): d = .5; return mix(board(150, .14) * .7, thump(240, 90, .2, .05, .4) * .7, (.01, swish(d, 10, 350, 2100) * env(d, .015, None, .3) * 1.5), (.01, osc(curve(.2, (0, 520), (.4, 330), (1, 250)), "tri", 7) * env(.2, .003, .05) * .5))
@more("pan_bonk", 682)      # a pan meets a head: iron, and the hat gives a little
def _(): return drive(mix(ring(1.0, [(392, .8, .3), (1010, .55, .16), (1735, .4, .1), (2610, .25, .06)]), board(210, .12) * 1.1, thump(260, 80, .18, .045, .8), (.05, boing(.22, 240, 380, 26), .22)), 1.25)
@more("hop_burst", 683)     # a hop that lets off six bolts all round
def _():
    r = np.random.default_rng(683)
    return mix(hp(noise(.04), 1000) * env(.04, .0005, .009) * 1.1, thump(480, 150, .12, .03, .9), *[(.012 * i, np.sin(phase(curve(.1, (0, 900 + 160 * i), (1, 420 + 90 * i)))) * env(.1, .001, .025), .32) for i in range(6)], (.05, bp(noise(.22), 2500, 8000) * env(.22, .01, .05) * .3))
@more("potion", 684)        # a bottle, what was in it, and a green sort of bang
def _():
    r = np.random.default_rng(684)
    glass = mix(*[(r.uniform(0, .09) ** 1.3, ring(.25, [(r.uniform(2300, 5600), 1, r.uniform(.015, .05))]), r.uniform(.15, .4)) for _ in range(12)])
    return drive(mix(glass * .8, thump(210, 48, .4, .11, .9), sweep(noise(.45), curve(.45, (0, 3200), (1, 260)), 1.1) * env(.45, .002, .09) * .9, *[(.1 + .05 * i, np.sin(phase(curve(.07, (0, 240 + 60 * (i * 3 % 5)), (1, 620 + 90 * (i * 3 % 5))))) * env(.07, .004, .02), .3) for i in range(6)]), 1.25)
@more("hug_big", 685)       # a pull from far around, arms that shut, and stars going round heads
def _():
    d = .18; return reverb(mix(sweep(noise(d), curve(d, (0, 500), (.8, 3200), (1, 1200)), 2, "band") * curve(d, (0, .35), (.8, 1), (1, .3)) * .9, osc(curve(d, (0, 130), (1, 390)), "tri", 8) * curve(d, (0, .3), (.9, .6), (1, 0)), (.15, thump(150, 55, .3, .08, .5)), (.15, board(120, .14), .6),
        *[(.27 + .11 * i, ring(.22, [(m, .5, .06), (m * 2.76, .2, .03)]), .4 - .05 * i) for i, m in enumerate((1568, 1319, 1568, 1319, 1568))]), .5, .15)
@more("shark", 686)         # time is up: two low notes, and teeth
def _(): n = lambda m, d: lp(osc(np.full(int(d * SR), float(mtof(m))), "saw", 20), 900) * env(d, .008, None, .04); return drive(mix(n(40, .13), (.15, n(41, .13)), (.29, board(170, .1), 1.2), (.29, hp(noise(.03), 1800) * env(.03, .0005, .007), 1.1), (.33, bp(noise(.12), 500, 3400) * env(.12, .003, .03), .8), (.3, thump(170, 60, .22, .05, .6))), 1.2)
@more("hat_tip", 687)       # a spare hat flies off, and the next ward is ready
def _(): return mix(sweep(noise(.16), curve(.16, (0, 900), (.6, 4200), (1, 2600)), 1.8, "band") * np.hanning(int(.16 * SR)) * .8, (.1, board(260, .07), .4), (.11, ring(.4, [(1175, .5, .09), (2350, .2, .05)])), (.18, ring(.5, [(1568, .55, .12), (3136, .2, .06)])))

# --- maps with a goal: each has a voice of its own. Brass for the trophy, a hum for the ring, glass for the gems, iron for the bells ---
def cup(f, d=.6, tau=.16): return ring(d, [(f, 1, tau), (f * 2.4, .45, tau * .6), (f * 4.1, .2, tau * .3)])
def horn(m, d, up=0): return lp(osc(np.full(int(d * SR), float(mtof(m))) * (1 + .012 * np.exp(-t_(d) / .03)), "saw", 18), 2600) * env(d, .012, None, .06)
@more("trophy_take", 690)
def _(): return reverb(mix(cup(660) * .6, (.05, horn(62, .11), .6), (.17, horn(67, .11), .6), (.29, horn(71, .26), .6), (.29, horn(74, .26), .4)), .5, .15)
@more("trophy_drop", 691)   # it lands on its rim and takes its time to lie down
def _(): return mix(cup(610, .5, .1), board(230, .1) * .8, *[(.16 + s, cup(610 * f, .3, .06), g) for s, f, g in ((0, 1.03, .6), (.12, .98, .5), (.21, 1.02, .4), (.28, 1, .32), (.335, 1.01, .25), (.38, 1, .2))])
@more("trophy_back", 692)   # nobody wanted it: a soft landing at home
def _(): return reverb(mix(sweep(noise(.3), curve(.3, (0, 2600), (1, 700)), 2, "band") * np.hanning(int(.3 * SR)) * .5, (.24, cup(494, .6, .14), .7), (.24, board(160, .1), .5)), .5, .15)
@more("ring_take", 693)     # the floor changes hands
def _(): d = .5; f = curve(d, (0, 196), (.35, 392), (1, 392)); return mix(lp(osc(f, "saw", 24), 1900) * env(d, .012, None, .2) * .55, np.sin(phase(f / 2)) * env(d, .01, None, .2) * .6, (.16, ring(.5, [(784, .5, .14), (1568, .3, .08)])), thump(180, 70, .2, .05, .5) * .6)
@more("ring_tick", 694)     # one more second
def _(): return mix(ring(.2, [(587, .8, .05), (1174, .35, .03)]), thump(220, 140, .07, .02, .5) * .5)
@more("gem_take", 695)
def _(): return reverb(mix(hp(noise(.015), 3500) * env(.015, .0004, .004) * .6, ring(.7, [(1047, .7, .2), (2097, .4, .12), (4190, .25, .05)]), (.055, ring(.7, [(1568, .7, .22), (3140, .35, .1)])), (.11, sparkle(5, .25, seed=695) * .4)), .6, .18)
@more("gem_next", 696)      # another one on its way down, from high to low
def _(): return reverb(mix(*[(.13 * i, ring(.35, [(f, .6, .08), (f * 2, .25, .04)]), .7 - .06 * i) for i, f in enumerate((3136, 2637, 2093, 1760, 1568, 1319, 1047))], (.95, ring(.5, [(784, .7, .12), (1571, .3, .06)]))), .5, .2)
@more("bell_point", 697)    # the right bell: up the tower it goes, and the gong at the top
def _(): d = .3; return reverb(mix(osc(curve(d, (0, 300), (1, 1500)), "tri", 7) * env(d, .004, None, .05) * .45, *[(.05 * i, tick(700 + 160 * i), .3) for i in range(6)], (.3, ring(1.1, [(880, .8, .35), (2110, .4, .2), (3520, .25, .1)])), (.3, board(240, .08), .7)), .6, .15)
@more("goal_near", 698)     # someone is close to winning that way: heard once, by everybody
def _(): return reverb(mix(*[(.17 * i, mix(horn(m, .13), horn(m + 12, .13) * .5), .7) for i, m in enumerate((69, 69, 69))], (.51, mix(horn(70, .34), horn(82, .34) * .5), .85), (.51, thump(110, 55, .4, .12, .4), .7)), .5, .15)
@more("goal_won", 699)      # the round is won without the last shot
def _(): return reverb(mix(*[(s, mix(*[horn(m, d) * .45 for m in ms]), 1) for s, d, ms in ((0, .13, (62, 66, 69)), (.15, .13, (62, 66, 69)), (.3, .13, (64, 67, 72)), (.45, .75, (66, 69, 74, 78)))], (.45, ring(1.2, [(1175, .5, .35), (2350, .3, .2), (3525, .15, .1)])), (.45, thump(140, 45, .6, .17, .8)), (.47, sparkle(12, .8, seed=699) * .5)), .9, .2)

# --- how each mode introduces itself, and what only happens there ---
@more("mode_teams", 700)    # two and two: left, right, together
def _(): return reverb(mix(mix(horn(65, .15), horn(69, .15)), (.2, mix(horn(70, .15), horn(74, .15))), (.4, mix(horn(65, .5), horn(69, .5), horn(72, .5), horn(77, .5)), .8), (.4, S["five"](), .6)), .6, .18)
@more("mode_chaos", 701)    # three upgrades nobody chose: a drum of tickets, and three of them drop
def _(): return mix(*[(.028 * i + .0006 * i * i, tick(600 + 130 * (i * 7 % 9)), .45) for i in range(18)], *[(.72 + .16 * i, mix(board(200 + 40 * i, .1), ring(.4, [(m, .5, .1), (m * 2.4, .2, .05)])), .9) for i, m in enumerate((740, 932, 1319))], (1.04, boing(.35, 300, 520, 18), .4))
@more("mode_hat", 702)      # a roll, a flourish, and there it is
def _(): return reverb(mix(*[(.035 * i, bp(noise(.04), 700, 5200) * env(.04, .0008, .012), .12 + .025 * i) for i in range(16)], (.58, cup(784, .9, .3)), (.58, mix(horn(69, .4), horn(73, .4), horn(76, .4)), .55), (.6, sparkle(9, .6, seed=702) * .5)), .6, .2)
@more("mate_down", 703)     # your teammate needs a hand: two falling notes, twice
def _(): return mix(*[(s, ring(.4, [(f, .8, .1), (f * 2, .4, .06), (f * 3, .2, .03)]), g) for s, f, g in ((0, 988, 1), (.13, 740, 1), (.34, 988, .7), (.47, 740, .7))])
@more("boss_weak", 704)     # the boss is nearly done for: its engine coughs, and a bell for everyone who's still there
def _(): return reverb(mix(*[(s, drive(mix(thump(120, 45, .16, .05, .5), bp(noise(.1), 200, 1500) * env(.1, .002, .03)), 1.5), g) for s, g in ((0, .9), (.13, .6), (.3, .8), (.38, .4))], (.5, ring(1.1, [(1175, .7, .3), (2820, .3, .15), (587, .5, .35)])), (.68, ring(1.1, [(1760, .6, .3), (3520, .25, .12)]))), .7, .15)
@more("nibble", 710)        # a wind-up mouse eats cheese: two tiny crunches and a contented peep
def _():
    r = np.random.default_rng(710)
    return mix(*[(s + r.uniform(0, .03), bp(noise(.018), 2200, 7500) * env(.018, .0005, .005), g) for s, g in ((0, .8), (.02, .6), (.035, .5), (.1, .7), (.12, .5), (.135, .4))], (.2, np.sin(phase(curve(.07, (0, 2100), (1, 2750)))) * env(.07, .006, None, .03) * .4))
@more("squish", 711)        # and one is run over: a rubber toy, and a spring that has nothing left to do
def _():
    f = curve(.2, (0, 900), (.25, 1900), (.6, 1500), (1, 620)); y = osc(f * (1 + .03 * np.sin(2 * np.pi * 38 * t_(.2))), "sqr", 7) * env(.2, .006, None, .06)
    return mix(bp(y, 700, 5200) * .8, (.0, thump(320, 140, .06, .015, .4) * .5), *[(.2 + .045 * i, ring(.06, [(2900 - 260 * i, 1, .012)]), .3 - .06 * i) for i in range(4)])
@more("twist_rescue", 720)   # get up, and up again: three taps, each a step higher
def _(): return reverb(mix(*[(.22 * k, mix(np.sin(phase(curve(.14, (0, f * .7), (.7, f), (1, f)))) * env(.14, .01, None, .04) * .5, (.1, celesta(mtof(m), .4, .13), .8))) for k, (f, m) in enumerate(((587, 74), (740, 78), (880, 81)))], (.7, S["five"](), .4)), .6, .18)
@more("twist_slip", 721)     # a hat that won't stay on: up it slides, and down with a wobble
def _(): return mix(osc(curve(.28, (0, 420), (.55, 1500), (1, 1300)), "tri", 7) * env(.28, .01, None, .04) * .5, (.3, osc(curve(.34, (0, 1300), (1, 300)), "tri", 7) * env(.34, .005, None, .05) * .5), (.64, board(210, .08), .8), *[(.7 + .07 * i, ring(.15, [(740 - 40 * i, .5, .03), (1780 - 90 * i, .2, .02)]), .6 - .13 * i) for i in range(4)])
@more("twist_hurry", 722)    # eight ticks, faster and faster, and the alarm
def _():
    at = np.cumsum([0, .15, .13, .115, .1, .085, .075, .065])
    return mix(*[(a, mix(tick(1250 + 70 * i), board(300, .03) * .3), .7) for i, a in enumerate(at)], *[(.8 + .045 * i, ring(.12, [(2093 if i % 2 else 1760, .6, .03)]), .55) for i in range(8)])
@more("twist_super", 723)    # rubber that has had too much sugar
def _(): at = np.cumsum([0, .3, .24, .18, .13, .09]); return reverb(mix(*[(a, mix(boing(.24, 170 + 45 * i, 520 + 110 * i, 22), thump(230 + 30 * i, 110, .07, .02, .4) * .7), .85 - .07 * i) for i, a in enumerate(at)]), .5, .15)
@more("twist_thin", 724)     # one drip, an empty pot, and the lid
def _(): return reverb(mix(np.sin(phase(curve(.09, (0, 520), (1, 1350)))) * env(.09, .003, .03) * .8, (.24, np.sin(phase(curve(.09, (0, 480), (1, 1200)))) * env(.09, .003, .03) * .6), (.5, ring(.7, [(233, .8, .2), (611, .5, .12), (1130, .25, .07)])), (.5, board(120, .15), .6)), .5, .15)
@more("twist_all_in", 725)   # one, two, three on the table, and a cowbell
def _(): return mix(*[(.17 * i, mix(thump(190 + 25 * i, 60 + 8 * i, .25, .07, .6), board(130 + 30 * i, .12) * .6), .9) for i in range(3)], *[(.55 + .1 * i, ring(.2, [(560, .7, .05), (845, .6, .04)]), g) for i, g in enumerate((.8, .5, .9))])
@more("paint", 730)          # a bumper gets a new colour: a wet slap and some drips
def _(): return mix(squelch(.13, 330, 130) * .8, bp(noise(.09), 500, 3800) * env(.09, .001, .022) * .9, thump(260, 110, .1, .03, .3) * .6, ring(.35, [(784, .35, .09), (1568, .15, .05)]), *[(.11 + .06 * i, np.sin(phase(curve(.06, (0, 620 + 170 * i), (1, 1250 + 260 * i)))) * env(.06, .003, .018), .35 - .08 * i) for i in range(3)])
@more("star_take", 731)      # one more star
def _(): return reverb(mix(whoosh(.12, 1400, 5200) * .35, (.03, celesta(mtof(74), .5, .15), .8), (.09, celesta(mtof(78), .5, .15), .8), (.15, celesta(mtof(81), .7, .2)), (.16, sparkle(5, .3, seed=731) * .4)), .5, .18)
@more("gate_pass", 732)      # through the gate: air, and a flag that snaps
def _(): return mix(whoosh(.2, 500, 3600) * .8, (.1, ring(.45, [(988, .7, .11), (1976, .35, .07)])), *[(.09 + .035 * i, bp(noise(.022), 900, 4200) * env(.022, .0008, .006), .6 - .12 * i) for i in range(4)])
@more("race_won", 733)       # the finish: a wave of the flag, and a horn from the stands
def _(): return reverb(mix(*[(.05 * i, bp(noise(.03), 800, 4200) * env(.03, .001, .009), .5) for i in range(7)], (.12, mix(horn(74, .16), horn(78, .16), horn(81, .16)), .6), (.34, mix(horn(74, .16), horn(78, .16), horn(81, .16)), .6), (.56, mix(horn(74, .7), horn(78, .7), horn(81, .7), horn(86, .7)), .6), (.56, ring(1.0, [(1175, .5, .3), (2350, .25, .18)])), (.56, thump(140, 45, .5, .15, .7))), .8, .2)
@more("pinata_hit", 734)     # a paper belly with something in it
def _():
    r = np.random.default_rng(734)
    return mix(thump(300, 150, .12, .025, .3) * .45, bp(noise(.09), 350, 2600) * env(.09, .001, .02) * 1.6, *[(r.uniform(.03, .16), bp(noise(.014), 2000, 6500) * env(.014, .0005, .004), r.uniform(.15, .35)) for _ in range(9)])
@more("pinata_won", 735)     # it bursts, and it rains sweets
def _():
    r = np.random.default_rng(735)
    return reverb(mix(sweep(noise(.25), curve(.25, (0, 5200), (1, 700)), 1.2) * env(.25, .001, .06) * 1.1, thump(210, 55, .35, .09, .9), *[(.1 + r.uniform(0, 1) ** 1.4 * 1.0, board(r.uniform(320, 720), .05), r.uniform(.15, .4)) for _ in range(34)], (.12, mix(horn(69, .14), horn(73, .14)), .5), (.28, mix(horn(74, .5), horn(78, .5), horn(81, .5)), .55), (.3, sparkle(9, .7, seed=735) * .45)), .7, .18)
@more("gust", 740)           # Windy Day: it takes a breath and blows everything along
def _(): d = 1.1; a = curve(d, (0, .05), (.2, .4), (.5, 1), (.8, .5), (1, 0)); return mix(sweep(noise(d), curve(d, (0, 350), (.5, 1500), (1, 420)), 1.6, "band") * a, sweep(noise(d), curve(d, (0, 900), (.45, 3400), (1, 1100)), 4, "band") * a * .35, *[(.35 + .09 * i, bp(noise(.03), 1200, 4800) * env(.03, .002, .008), .16) for i in range(4)])
@more("tide", 741)           # High Tide: here comes the lava again, in one slow, thick wave
def _(): d = 1.15; return mix(lp(noise(d), 700) * curve(d, (0, .05), (.5, 1), (1, 0)) * 1.3, bp(noise(d), 500, 2200) * curve(d, (0, 0), (.6, .5), (1, 0)), glug(.9, 11, 90, 240, 741) * .8)
@more("slurp", 742)          # a bowl of soup, gone at once
def _(): d = .3; return mix(sweep(noise(d), curve(d, (0, 700), (.8, 2900), (1, 3400)), 3, "band") * (.55 + .45 * np.sin(2 * np.pi * 31 * t_(d))) * env(d, .03, None, .04), (.33, gulp(1.2), .8), (.5, ring(.25, [(1568, .4, .06)]), .4))
# --- Little Train, Submarine and Grandfather Clock ---
def toot(d, f=1): t = t_(d); return sum(a * osc(np.full(int(d * SR), h * f) * (1 + .01 * np.sin(2 * np.pi * 7 * t)), "tri", 9) for h, a in ((622, .5), (740, .45), (932, .4))) * env(d, .02, None, .05) + bp(noise(d), 1500, 6000) * env(d, .015, None, .05) * .18
@more("couple", 750)         # one more wagon: the hook catches, and a little toot
def _(): return mix(ring(.2, [(640, .8, .035), (1490, .4, .02)]), board(190, .1) * .8, (.07, ring(.25, [(820, .7, .05), (1930, .3, .03)])), (.16, toot(.16), .45), (.36, toot(.26), .45))
@more("derail", 751)         # one less: wood splits, and a wheel rolls off on its own
def _():
    r = np.random.default_rng(751)
    return drive(mix(board(120, .2) * 1.1, bp(noise(.16), 500, 4200) * env(.16, .001, .035), *[(r.uniform(.02, .2), board(r.uniform(230, 480), .07), .4) for _ in range(6)], *[(.24 + .075 * i * .93 ** i, ring(.12, [(910 + 30 * (i % 2), .5, .03), (2170, .25, .015)]), .55 - .06 * i) for i in range(8)]), 1.2)
@more("runaway", 752)        # the last wagon goes its own way: a hook opens, and wheels get faster
def _():
    at = np.cumsum([0, .1, .085, .072, .061, .052, .045, .04])
    return mix(ring(.2, [(700, .8, .03), (1610, .4, .02)]), (.05, toot(.5, 1.12), .55), *[(.1 + a, mix(board(260, .05), tick(900) * .4), .35 + .05 * i) for i, a in enumerate(at)])
@more("dive", 753)           # the horn of a submarine, and water closes above it
def _():
    a = curve(.24, (0, 300), (.35, 520), (1, 330)); h = osc(a, "saw", 16) * env(.24, .012, None, .04)
    return mix(bp(h, 350, 2600) * .7, (.14, bp(noise(.4), 250, 1800) * env(.4, .06, None, .2) * .7), *[(.24 + .06 * i, np.sin(phase(curve(.07, (0, 260 + 70 * (i * 3 % 5)), (1, 560 + 120 * (i * 3 % 5))))) * env(.07, .005, .025), .5 - .05 * i) for i in range(7)])
@more("surface", 754)        # up it comes with half the sea on its back
def _():
    r = np.random.default_rng(754); d = .95
    return drive(mix(thump(150, 46, .4, .12, .7), sweep(noise(d), curve(d, (0, 900), (.12, 3800), (1, 700)), .9) * env(d, .012, .2) * 1.2, *[(r.uniform(.25, .9), np.sin(phase(curve(.05, (0, r.uniform(500, 1100)), (1, r.uniform(1300, 2400))))) * env(.05, .002, .014), r.uniform(.12, .3)) for _ in range(16)]), 1.2)
@more("torpedo", 755)        # two of them leave the tube
def _(): d = .45; t = t_(d); return mix(thump(230, 85, .14, .04, .4), np.sin(phase(curve(.1, (0, 380), (1, 900)))) * env(.1, .003, .03) * .6, (.03, bp(noise(d), 600, 2600) * (.5 + .5 * np.sin(2 * np.pi * 34 * t)) * env(d, .02, None, .3) * .9))
@more("grab", 756)           # an arm out of the deep, with suckers
def _(): return drive(mix(squelch(.3, 120, 300) * .9, thump(190, 60, .25, .07, .5), *[(.1 + .055 * i, mix(tick(620 + 90 * i) * .5, np.sin(phase(curve(.04, (0, 900), (1, 380)))) * env(.04, .001, .012)), .5) for i in range(5)]), 1.2)
@more("whirlpool", 757)      # where it dived, the water turns
def _(): d = 2.2; t = t_(d); return mix(sweep(noise(d), 700 + 420 * np.sin(2 * np.pi * (1.4 * t + .5 * t * t)), 2, "band") * env(d, .2, None, .6), glug(1.9, 16, 110, 330, 757) * .5)
@more("rewind", 758)         # three seconds come back: the tape squeals, the clock strikes
def _():
    d = .42; t = t_(d); f = curve(d, (0, 500), (.6, 1900), (1, 2600)) * (1 + .12 * signal.square(2 * np.pi * 24 * t))
    return reverb(mix(osc(f, "tri", 7) * env(d, .02, None, .02) * .4, bp(noise(d), 1200, 5200) * (.5 + .5 * signal.square(2 * np.pi * 24 * t)) * curve(d, (0, .1), (1, .5)), (.42, ring(1.0, [(523, .7, .3), (1254, .4, .18), (2210, .25, .1), (262, .4, .35)])), (.42, tick(800), .6)), .5, .15)
@more("cuckoo", 759)         # the little door flies open, twice
def _(): hoo = lambda f: hoot(f, .15); return mix(board(420, .05) * .7, (.04, boing(.12, 300, 620, 24), .35), (.09, hoo(988), .9), (.25, hoo(784), .9), (.47, hoo(988), .75), (.63, hoo(784), .75))
@more("bomb_tick", 760)      # just over half a second, and everybody should run
def _(): return mix(*[(a, mix(ring(.05, [(1500 + 130 * i, .8, .012), (3300, .4, .006)]), board(330, .03) * .3), .7 + .05 * i) for i, a in enumerate((0, .13, .24, .335, .415, .48))])
@more("rule_out", 761)       # a house rule is torn in two, crumpled and thrown in the bin
def _():
    r = np.random.default_rng(761); d = .3; tear = bp(noise(d), 1500, 7500) * curve(d, (0, .3), (.7, 1), (1, 0)) * (.35 + .65 * (np.sin(2 * np.pi * np.cumsum(curve(d, (0, 45), (1, 120))) / SR) > 0))
    return mix(tear, *[(.38 + r.uniform(0, .28), bp(noise(.03), 1200, 6000) * env(.03, .001, .009), r.uniform(.3, .7)) for _ in range(11)], (.88, ring(.5, [(410, .8, .09), (985, .45, .06), (1760, .2, .04)])), (.88, board(170, .1), .6))

LOOPS = {"crowd_loop", "hand_loop", "picnic_loop", "ghost_loop", "skate_loop", "shield_loop", "engine_loop", "lava_loop", "hole_loop", "belt_loop", "arm_loop", "slide_loop", "fire_loop",
         "train_loop", "planet_loop", "fan_loop", "turn_loop"}
if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for k, f in S.items():
        x = np.asarray(f(), float)
        if k not in LOOPS: x = trim(hp(x, 25, 1))
        save(f"{out}/{k}.wav", norm(x, .89))
        if k not in LOOPS and len(x) > 1.2 * SR:  # long ones play one at a time, so they can be packed much smaller
            os.system(f"ffmpeg -v error -y -i {out}/{k}.wav -c:a libvorbis -q:a 4 -map_metadata -1 -fflags +bitexact -flags:a +bitexact {out}/{k}.ogg"); os.remove(f"{out}/{k}.wav")
    print(len(S), "sounds")
