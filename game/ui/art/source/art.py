"""Draws the Cardboard Craft card pictures as layered paper cut-outs. Writes one SVG per card; render.mjs turns them into images."""
import math, os, random, sys
W, H = 336, 216
OR, BL, PK, YE = "#f2702a", "#38a9e0", "#ee5f96", "#f8cf3a"
CR, KR, KL, TAPE, BR = "#f7f1e2", "#c08a55", "#d6a570", "#e8cf94", "#5d3a20"
RED, AMB, LEM, GR, ST, SD, DK = "#ff5a2c", "#ffa62c", "#ffe36a", "#7bdc4a", "#c3ccd0", "#93a0a6", "#3b3a40"
SKIN, WHITE, MAT, MATL = "#f0c49c", "#fffdf6", "#2f8577", "#69b3a3"

def mix(c, k, to="#000000"):
    a, b = [[int(x[i:i+2], 16) for i in (1, 3, 5)] for x in (c, to)]
    return "#%02x%02x%02x" % tuple(round(p + (q-p)*k) for p, q in zip(a, b))
def lite(c, k=.18): return mix(c, k, "#ffffff")
def dark(c, k=.18): return mix(c, k, "#2a1206")

def pts(p): return "M" + "L".join("%.1f %.1f" % q for q in p) + "Z"
def cut(p, c, edge=2.2, o=1, sh=True):
    """One piece of paper: cream cut edge, hard little shadow."""
    d = p if isinstance(p, str) else pts(p)
    return f'<path d="{d}" fill="{c}" stroke="{CR}" stroke-width="{edge*2}" stroke-linejoin="round" paint-order="stroke"{" class=s" if sh else ""} opacity="{o}"/>'
def flat(p, c, o=1):
    d = p if isinstance(p, str) else pts(p)
    return f'<path d="{d}" fill="{c}" opacity="{o}"/>'
def G(s, x=0, y=0, k=1, a=0, flip=False):
    return f'<g transform="translate({x} {y}) rotate({a}) scale({-k if flip else k} {k})">{s}</g>'
def ngon(n, r, x=0, y=0, a=0, ry=None):
    return [(x+math.cos(a+i*math.tau/n)*r, y+math.sin(a+i*math.tau/n)*(ry or r)) for i in range(n)]
def starp(n, R, r, x=0, y=0, a=-math.pi/2):
    return [(x+math.cos(a+i*math.pi/n)*(r if i % 2 else R), y+math.sin(a+i*math.pi/n)*(r if i % 2 else R)) for i in range(2*n)]
def rect(x, y, w, h, c=0): return [(x+c, y), (x+w-c, y), (x+w, y+c), (x+w, y+h-c), (x+w-c, y+h), (x+c, y+h), (x, y+h-c), (x, y+c)] if c else [(x, y), (x+w, y), (x+w, y+h), (x, y+h)]
def strip(x1, y1, x2, y2, w, c, **k):
    l = math.hypot(x2-x1, y2-y1); nx, ny = -(y2-y1)/l*w/2, (x2-x1)/l*w/2
    return cut([(x1+nx, y1+ny), (x2+nx, y2+ny), (x2-nx, y2-ny), (x1-nx, y1-ny)], c, **k)
def dashes(path, c=CR, n=None, w=7, gap=17):
    """Short paper dashes along a list of points."""
    lens = [0]
    for (a, b), (x, y) in zip(path, path[1:]): lens.append(lens[-1]+math.hypot(x-a, y-b))
    def at(d):
        i = max(j for j in range(len(path)-1) if lens[j] <= d); k = (d-lens[i])/((lens[i+1]-lens[i]) or 1)
        return path[i][0]+(path[i+1][0]-path[i][0])*k, path[i][1]+(path[i+1][1]-path[i][1])*k
    out, t = "", 0
    while t+9 < lens[-1]:
        out += strip(*at(t), *at(t+9), w, c, edge=0); t += gap
    return out
def curve(p0, p1, p2, p3, n=30):
    f = lambda t, i: (1-t)**3*p0[i]+3*(1-t)**2*t*p1[i]+3*(1-t)*t*t*p2[i]+t**3*p3[i]
    return [(f(i/n, 0), f(i/n, 1)) for i in range(n+1)]
def ribbon(c, w, col, **k):
    L, R = [], []
    for i, (x, y) in enumerate(c):
        a, b = c[max(0, i-1)], c[min(len(c)-1, i+1)]; l = math.hypot(b[0]-a[0], b[1]-a[1]) or 1
        nx, ny = -(b[1]-a[1])/l*w/2, (b[0]-a[0])/l*w/2
        L.append((x+nx, y+ny)); R.append((x-nx, y-ny))
    return cut(L+R[::-1], col, **k)
def arrow(c, w, col, head=2.3):
    """A paper arrow following a curve."""
    (a, b), (x, y) = c[-4], c[-1]; l = math.hypot(x-a, y-b); dx, dy = (x-a)/l, (y-b)/l
    L, R = [], []
    body = c[:-2]
    for i, (px, py) in enumerate(body):
        q, r = body[max(0, i-1)], body[min(len(body)-1, i+1)]; m = math.hypot(r[0]-q[0], r[1]-q[1])
        nx, ny = -(r[1]-q[1])/m*w/2, (r[0]-q[0])/m*w/2
        L.append((px+nx, py+ny)); R.append((px-nx, py-ny))
    ex, ey = body[-1]; h = w*head/2
    return cut(L+[(ex-dy*h, ey+dx*h), (ex+dx*w*1.5, ey+dy*w*1.5), (ex+dy*h, ey-dx*h)]+R[::-1], col)

def star(x, y, r, c, a=0, eyes=False):
    s = cut(starp(5, r, r*.47), c)
    for i in range(5):  # folded points: one side of each is lighter
        t = -math.pi/2+i*math.tau/5; u = t+math.pi/5
        s += flat([(0, 0), (math.cos(t)*r, math.sin(t)*r), (math.cos(u)*r*.47, math.sin(u)*r*.47)], lite(c, .28), .75)
    if eyes: s += eye(-r*.2, -r*.05, r*.2) + eye(r*.24, -r*.05, r*.2)
    return G(s, x, y, 1, a)
def bolt(x, y, r, c, a=0, tail=2.6, eyes=False):
    """The game's shot: a star pulling paper strips. a is the way it flies."""
    s = ""
    for i, col in ((-1, WHITE), (1, WHITE), (0, c)):
        s += strip(-r*(tail-(0 if i == 0 else .5)), i*r*.42, -r*.5, i*r*.42, r*.3, col, edge=1.6)
    return G(s, x, y, 1, a) + star(x, y, r, c, a*.3+8, eyes)
def eye(x, y, r, dx=.35, dy=0, sleepy=False):
    return cut(ngon(10, r, x, y), WHITE, .8, sh=False) + flat(ngon(8, r*.5, x+dx*r, y+dy*r), "#26170f")
def burst(x, y, r, k=(RED, AMB, LEM), n=11, seed=1):
    rnd = random.Random(seed); s = ""
    for i, c in enumerate(k):
        R = r*(1, .7, .42)[i]; m = n-i; a0 = rnd.random()
        p = []
        for j in range(2*m):
            q = R*(rnd.uniform(.82, 1.08) if j % 2 == 0 else .56); a = a0+j*math.pi/m
            p.append((x+math.cos(a)*q, y+math.sin(a)*q))
        s += cut(p, c)
    return s
def cone_hat(c, w=34, h=50, lean=9):
    s = cut([(-w*.62, 0), (-w*.34, -h*.5), (lean*.2, -h*.82), (lean+8, -h), (w*.2, -h*.52), (w*.62, 0)], c)
    s += flat([(w*.12, 0), (w*.02, -h*.5), (lean+7, -h+1), (w*.2, -h*.52), (w*.61, 0)], dark(c, .22))
    s += flat([(-w*.6, -1), (-w*.5, -9), (w*.5, -9), (w*.6, -1)], "#ffc94a")
    s += cut([(-w, 1), (-w*.7, -4), (w*.7, -4), (w, 1), (w*.66, 6), (-w*.66, 6)], lite(c, .08), 1.8)
    return s
def wizard(c, hats=1, look=(.4, 0), scared=False, hatc=None):
    s = cut(ngon(9, 17, 0, -14), SKIN, 1.6)
    s += cut([(-15, -13), (-13, 5), (-3, 20), (7, 17), (19, -8), (10, -5), (0, -4)], WHITE, 1.4)
    s += flat([(5, -4), (7, 17), (19, -8), (10, -5)], "#d9d6cd")
    r = 6.4 if scared else 5.2
    s += eye(1, -17, r, *look) + eye(12, -17, r, *look)
    s += cut(ngon(7, 4.6, 9, -9), "#e58c62", .8, sh=False)
    if scared: s += flat(ngon(8, 3.6, 8, 1), BR)
    for i in range(hats):
        s += G(cone_hat((hatc or c) if i % 2 == 0 else dark(hatc or c, .25), 25-i*2, 42), 0 - i*1.5, -29-i*17, 1, -7+i*4)
    return s
def wand(x, y, a, l=44, c=OR):
    return G(cut([(0, -5), (l, -3.2), (l, 3.2), (0, 5)], "#8b5a34", 1.8) + flat([(0, 0), (l, 0), (l, 3), (0, 4.8)], "#6b4123") + cut(ngon(8, 8, l+4, 0), lite(c, .45), 1.8), x, y, 1, a)
def wheel(x, y, r):
    p = []
    for i in range(10):
        for q, o in ((1, -.2), (1.0, .2)): p.append((x+math.cos(i*math.tau/10+o)*r*1.1, y+math.sin(i*math.tau/10+o)*r*1.1))
        p.append((x+math.cos((i+.5)*math.tau/10)*r*.95, y+math.sin((i+.5)*math.tau/10)*r*.95))
    return cut(p, DK, 1.8) + cut(ngon(8, r*.45, x, y), "#ffc94a", 1) + flat(ngon(6, r*.14, x, y), BR)
def plume(x, y, k=1):
    return G(cut([(0, -9), (-28, -13), (-20, -4), (-42, 0), (-20, 5), (-28, 13), (0, 9)], RED, 1.6) + flat([(0, -6), (-18, -6), (-26, 0), (-18, 6), (0, 6)], LEM), x, y, k)
def tank(c=OR, parts=(), hats=1, look=(.4, 0), scared=False, wands=(0,), front="", hatc=None):
    """Side view, facing right, wheels resting at y=0, about 100 wide and 120 tall."""
    s = ""; up = 12 if "wheels" in parts else 0
    if "rocket" in parts:
        for y in (-39, -23): s += plume(-60, y) + cut([(-64, y-9), (-44, y-6), (-44, y+6), (-64, y+9)], "#e2483a", 1.8)
    if "mines" in parts:
        s += cut([(-72, -58), (-34, -58), (-32, -46), (-40, -33), (-64, -33), (-74, -46)], "#45444c") + cut([(-76, -63), (-32, -63), (-32, -56), (-76, -56)], "#5a5962", 1.6)
        s += cut([(-70, -62), (-62, -72), (-54, -66), (-46, -75), (-38, -62)], GR, 1.6)
    if "quill" in parts:
        for i in range(7): 
            a = math.radians(-160+i*22); s += cut([(-52+math.cos(a+1.6)*4, -52+math.sin(a+1.6)*4), (-52+math.cos(a)*44, -52+math.sin(a)*44), (-52-math.cos(a+1.6)*4, -52-math.sin(a+1.6)*4)], "#f4dfb2", 1.2)
        s += cut(rect(-72, -60, 38, 30), "#a56c3a") + flat(rect(-72, -48, 38, 3), BR, .6)
    if "spare" in parts: s += G(wizard("#f4f2ff", look=(.4, -.3)), -46, -52, .62)
    for a in wands:
        if a > 90: s += wand(-8, -56-up, a, 46, c)
    s += G(wizard(c, hats, look, scared, hatc), 0, -58-up, 1.06)
    s += cut([(-20, -46-up), (22, -46-up), (28, -36-up), (-26, -36-up)], "#56565f", 1.6)
    s += cut([(-50, -40-up), (40, -40-up), (54, -26-up), (50, -10-up), (-52, -10-up), (-56, -28-up)], c)
    s += flat([(-55, -26-up), (54, -26-up), (50, -10-up), (-52, -10-up)], dark(c, .2)) + cut(ngon(7, 5, 47, -25-up), "#fff0b8", 1)
    if "shrub" in parts:
        for x, y, r in ((30, -46, 13), (46, -42, 11), (38, -57, 11)): s += cut(ngon(8, r, x, y, .3), "#58b13f" if r > 12 else "#74c957", 1.6)
        for x, y in ((30, -48), (43, -56), (47, -42)): s += cut(ngon(5, 3.6, x, y), PK, .8, sh=False)
    if "ram" in parts:
        s += cut([(52, -40), (100, -20), (52, -2)], ST) + flat([(52, -20), (100, -20), (52, -2)], SD)
        s += "".join(flat(ngon(6, 2.6, 58, y), BR, .6) for y in (-32, -10))
    if up:
        s += wheel(-34, -21, 23) + wheel(32, -21, 23)
    else:
        s += cut([(-58, -13), (-50, -22), (50, -22), (58, -13), (50, 0), (-50, 0)], DK)
        for i in range(5): s += cut(ngon(8, 7, -40+i*20, -11), "#8b949a", 1, sh=False)
    if "plate" in parts:
        s += cut(rect(-44, -46, 78, 40, 4), ST, 2.4) + cut(rect(-34, -34, 58, 21, 3), "#ff9a3a", 1.4) + flat([(-34, -24), (-20, -34), (-8, -34), (-32, -13), (-34, -13)], "#ffd58a", .8)
        s += strip(-30, -40, 20, -40, 4.5, "#5b666c", edge=1)
    for a in wands:
        if a <= 90: s += wand(14, -56-up, a, 46, c)
    return s + front
def box(x, y, w, h, tape=True):
    s = cut([(x-14, y-22), (x, y-30), (x, y), (x-12, y+6)], KL, 0) + cut([(x+w, y-30), (x+w+14, y-22), (x+w+12, y+6), (x+w, y)], KL, 0)
    s += cut(rect(x, y-30, w, 30), KL, 0) + cut(rect(x, y, w, h), KR, 0)
    if tape: s += flat(rect(x, y-19, w, 9), TAPE)
    for i in range(int(w/6)): s += flat(rect(x+i*6, y, 1.6, h), BR, .1)
    ax = x+w/2
    for d in (-14, 14): s += flat([(ax+d-7, y+h*.42), (ax+d, y+h*.2), (ax+d+7, y+h*.42), (ax+d+2.5, y+h*.42), (ax+d+2.5, y+h*.75), (ax+d-2.5, y+h*.75), (ax+d-2.5, y+h*.42)], BR)
    return s
def mat(y=140, c=MAT):
    s = cut([(-20, y), (W+20, y-6), (W+20, H+20), (-20, H+20)], c)
    for i in range(6): s += flat([(i*70-30, H+9), (40+i*52, y-3), (41.5+i*52, y-3), (i*70-27, H+9)], MATL, .7)
    for k in (22, 50): s += flat(rect(-20, y+k, W+40, 1.8), MATL, .7)
    return s
def rays(c, x=W/2, y=H/2, n=12, a0=.1):
    return "".join(flat([(x, y), (x+math.cos(a0+i*math.tau/n)*400, y+math.sin(a0+i*math.tau/n)*400), (x+math.cos(a0+(i+.5)*math.tau/n)*400, y+math.sin(a0+(i+.5)*math.tau/n)*400)], c) for i in range(n))
def cloud(x, y, k, c=WHITE):
    return G(cut([(-60, 8), (-52, -16), (-34, -20), (-24, -40), (4, -44), (18, -28), (40, -28), (50, -8), (48, 14), (26, 28), (-6, 24), (-30, 30), (-50, 24)], c), x, y, k)
def ball(x, y, r, seed=1):
    rnd = random.Random(seed); p = [(q[0]+rnd.uniform(-3, 3), q[1]+rnd.uniform(-3, 3)) for q in ngon(9, r, x, y)]
    s = cut(p, "#8a6448")
    for i in range(6): 
        a, b = rnd.choice(p), rnd.choice(p); c = (x+rnd.uniform(-r/2, r/2), y+rnd.uniform(-r/2, r/2))
        s += flat([(x+(q[0]-x)*.92, y+(q[1]-y)*.92) for q in (a, b)]+[c], "#5f422e" if i % 2 else "#ac8262", .55)
    return s
def arc(x, y, r, a, b, n=26, ry=None): return [(x+math.cos(math.radians(a+(b-a)*i/n))*r, y+math.sin(math.radians(a+(b-a)*i/n))*(ry or r)) for i in range(n+1)]
def heart(x, y, k, c):
    p = curve((0, 14), (-46, -14), (-26, -50), (0, -24), 8)+curve((0, -24), (26, -50), (46, -14), (0, 14), 8)[1:]
    return G(cut(p, c) + flat(curve((0, 14), (0, -4), (0, -14), (0, -24), 3)+curve((0, -24), (26, -50), (46, -14), (0, 14), 8)[1:], dark(c, .16)), x, y, k)

A = {}
# ---- spells
A["split"] = bolt(94, 108, 34, OR, 0, 2.4) + bolt(232, 46, 21, OR, -24, 2.9) + bolt(262, 108, 21, OR, 0, 2.9) + bolt(232, 170, 21, OR, 24, 2.9)
A["bouncy"] = cut(rect(-10, -8, 360, 30), PK) + cut(rect(-10, 192, 360, 34), PK) + dashes([(20, 100), (68, 180), (140, 34), (212, 180), (262, 84)]) + "".join(cut(starp(6, 13, 6, x, y), LEM, 1.2) for x, y in ((68, 184), (140, 30), (212, 184))) + star(270, 74, 34, OR, 12)
A["twin"] = bolt(212, 62, 36, OR, 0, 4.4) + bolt(236, 152, 36, OR, 0, 4.4)
A["homing"] = dashes(curve((8, 40), (90, 10), (120, 150), (150, 118))) + G(tank(PK, scared=True, look=(-.45, 0)), 262, 196, .98, 6) + star(150, 108, 38, OR, -8, True)
A["boom"] = burst(168, 108, 100, n=13, seed=4)
A["grow"] = star(34, 150, 12, OR) + star(80, 138, 20, OR, 8) + star(146, 122, 33, OR, -6) + star(246, 104, 66, OR, 8)
A["vamp"] = heart(168, 146, 3.1, "#d8304a") + cut([(122, 100), (214, 100), (206, 116), (130, 116)], "#4a0f1c", 1.4) + cut([(132, 101), (152, 101), (142, 134)], WHITE, 1) + cut([(184, 101), (204, 101), (194, 134)], WHITE, 1) + eye(144, 74, 14, .2, .2) + eye(190, 74, 14, -.2, .2) + cut([(194, 142), (201, 158), (194, 168), (187, 158)], "#ff6b7f", 1.2)
A["rapid"] = "".join(star(158+i*30, 92+(18 if i % 2 else -16)-i*3, 13+i*1.2, OR, i*17) for i in range(6)) + G(cut([(-66, -6), (-44, -20), (-8, -22), (34, -14), (74, 6), (30, 12), (-14, 20), (-50, 16)], "#e0301e") + flat([(-60, 0), (-10, -4), (74, 6), (30, 12), (-14, 20), (-50, 16)], "#b31f14") + cut([(-88, -20), (-70, -16), (-58, -22), (-50, -8), (-62, 2), (-72, -4), (-80, -10)], "#4fa53a") + cut([(56, -4), (74, 6), (54, 9)], LEM, 1), 92, 122, 1.05, -14)
_flake = "".join(G(cut([(-6, 0), (-5, -34), (-22, -48), (-17, -56), (-5, -46), (-5, -62), (-16, -72), (-10, -79), (0, -70), (10, -79), (16, -72), (5, -62), (5, -46), (17, -56), (22, -48), (5, -34), (6, 0)], WHITE, 0), 0, 0, 1, i*60) for i in range(6))
A["frost"] = G(_flake + cut(ngon(6, 24), WHITE, 0) + flat(ngon(6, 15), "#bfe6f2") + flat(ngon(6, 7), WHITE), 168, 108, 1.22, 8)
A["boomer"] = arrow(arc(158, 112, 92, 150, -128, ry=74), 13, WHITE) + G(cut([(-66, 40), (-54, 52), (0, 8), (54, 52), (66, 40), (22, -30), (0, -42), (-22, -30)], OR) + flat([(0, -42), (0, 8), (54, 52), (66, 40), (22, -30)], dark(OR, .16)) + cut([(-58, 30), (-46, 43), (-36, 34), (-49, 18)], LEM, 1) + cut([(58, 30), (46, 43), (36, 34), (49, 18)], LEM, 1), 176, 112, 1, 18)
_wing = cut([(0, 0), (-28, -30), (-70, -38), (-60, -20), (-74, -14), (-58, -2), (-66, 8), (-44, 12), (-4, 22)], WHITE) + "".join(flat([(-8, 4+i*5), (-52+i*4, -22+i*13), (-50+i*4, -19+i*13), (-8, 7+i*5)], "#cfc9ba") for i in range(3))
A["bless"] = G(_wing, 136, 116, 1.15) + G(_wing, 200, 116, 1.15, flip=True) + star(168, 122, 56, OR, 0, True) + f'<ellipse cx="168" cy="44" rx="40" ry="11" fill="none" stroke="{CR}" stroke-width="14" class="s"/><ellipse cx="168" cy="44" rx="40" ry="11" fill="none" stroke="{LEM}" stroke-width="9"/>'
_ghost = [(-40, 44), (-42, -10), (-26, -42), (2, -50), (30, -40), (42, -8), (44, 46), (30, 34), (16, 48), (2, 34), (-12, 48), (-26, 34)]
A["ghost"] = dashes([(8, 108), (110, 108)]) + box(128, 66, 78, 130) + G(cut(_ghost, WHITE, 2.2, .86) + eye(0, -10, 9, .4) + eye(24, -10, 9, .4) + flat(ngon(8, 6, 13, 10), BR) + star(-8, 24, 11, OR), 214, 108, 1.25, 4)
A["shove"] = "".join(ribbon(curve((118, y), (160, y-14), (190, y+14), (x, y-4)), 8, WHITE, edge=0) for y, x in ((78, 236), (108, 214), (138, 230))) + cloud(66, 106, 1.15) + eye(74, 92, 9, .4) + eye(100, 92, 9, .4) + cut(ngon(8, 10, 108, 118), BR, 1) + G(tank(PK, scared=True, look=(-.4, -.2)), 276, 178, .85, 20)
# ---- parts
def part(*p, k=1.5, x=164, y=203, a=0, **o): return G(tank(OR, p, **o), x, y, k, a)
A["plate"] = part("plate")
A["rear"] = part(wands=(0, 180)) + star(28, 122, 15, OR, 10) + star(308, 122, 15, OR)
A["side"] = part(wands=(0, 48, 228-90+0), y=206)
A["side"] = part(wands=(0, -48, 228), y=206)
A["wheels"] = part("wheels", k=1.36, y=205)
A["ram"] = part("ram", x=134) + cut(starp(7, 26, 13, 300, 176), LEM) + cut(starp(6, 13, 6, 300, 176), RED, 1)
A["hat"] = part(hats=3, k=1.14, y=206)
A["rocket"] = part("rocket", k=1.3, x=196, y=190, a=-14) + cloud(20, 206, .6) + cloud(70, 214, .5)
def bottle(x, y, k=1, a=0): return G(cut([(-5, -16), (5, -16), (5, -8), (15, 2), (13, 15), (-13, 15), (-15, 2), (-5, -8)], GR) + flat([(2, -8), (15, 2), (13, 15), (2, 15)], dark(GR, .2)) + cut(rect(-6, -24, 12, 9), "#a56c3a", 1), x, y, k, a)
A["mines"] = part("mines", x=204, k=1.4) + bottle(36, 182, 1.15, -10) + bottle(78, 192, .8, 14)
_pencil = cut([(-96, -11), (74, -11), (74, 11), (-96, 11)], YE) + flat(rect(-96, 3, 170, 8), dark(YE, .16)) + cut([(74, -11), (102, 0), (74, 11)], "#f0cfa0") + flat([(93, -4), (102, 0), (93, 4)], BR) + cut(rect(-112, -11, 18, 22), PK)
A["tiny"] = G(_pencil, 176, 188, 1.35, -3) + G(tank(OR), 118, 168, .72, -3) + cut([(250, 40), (262, 40), (262, 150), (250, 150)], TAPE, 1.4) + "".join(flat(rect(250, 46+i*11, 9 if i % 2 else 5, 1.8), BR) for i in range(10))
A["shrub"] = part("shrub") + heart(272, 66, .62, PK) + heart(300, 98, .4, PK)
A["quill"] = part("quill", x=186, k=1.42)
A["spare"] = part("spare", x=186, k=1.42)
# ---- house rules
A["ice"] = mat(118, "#a9dff0") + "".join(flat([(x, 214), (x+46, 122), (x+58, 122), (x+20, 214)], WHITE, .5) for x in (30, 180, 260)) + "".join(ribbon(curve((6, y), (50, y-10), (80, y+10), (118, y)), 6, WHITE, edge=0) for y in (158, 180)) + G(tank(OR, scared=True), 206, 190, 1.12, 13)
A["return"] = arrow(arc(196, 100, 92, 168, -196+0, ry=62)[::-1] if 0 else curve((112, 62), (330, 10), (356, 176), (150, 158)), 14, WHITE) + G(tank(OR, scared=True), 74, 200, 1.05) + star(252, 52, 24, OR, 14)
def spring(x, y, h, n=5): return ribbon([(x+(14 if i % 2 else -14), y+h*i/(n*2)) for i in range(n*2+1)], 7, PK, edge=1.6)
A["rubber"] = box(-30, 40, 74, 200) + box(292, 40, 74, 200) + spring(64, 40, 150) + spring(274, 40, 150) + dashes([(94, 170), (244, 118), (94, 70)]) + star(176, 88, 36, OR, 14)
A["slowmo"] = mat(168) + G(cut([(-88, 40), (-40, 22), (40, 20), (62, -6), (60, -34), (76, -40), (90, -28), (90, 10), (70, 38), (40, 44)], "#e3c08a") + strip(70, -36, 64, -62, 5, "#e3c08a", edge=1.4) + strip(82, -36, 90, -60, 5, "#e3c08a", edge=1.4) + eye(64, -64, 8, .1, .3) + eye(91, -62, 8, -.1, .3) + star(-8, -14, 58, OR, 6) + flat([(68, 2), (84, -2), (84, 1), (70, 6)], BR), 162, 138, 1.12)
A["big"] = mat(150) + G(tank(BL), 208, 262, 2.35) + G(tank(OR, scared=True, look=(.4, -.5)), 52, 204, .74)
A["fog"] = flat(rect(-5, -5, 350, 230), "#241a2c") + cut([(150, -10), (186, -10), (286, 176), (230, 204), (106, 204), (50, 176)], "#ffe9a0", 0) + cut([(136, -14), (200, -14), (210, 14), (126, 14)], "#d8483a") + G(tank(OR, scared=True, look=(-.5, 0)), 168, 194, 1.02) + "".join(eye(x, y, 7, d) + eye(x+17, y, 7, d) for x, y, d in ((18, 92, .4), (286, 70, -.4), (292, 150, -.4)))
A["wrap"] = mat(110) + "".join(cut(rect(x, -10, 12, 240), TAPE, 0)+"".join(flat([(x, y), (x+12, y-9), (x+12, y), (x, y+9)], PK) for y in range(0, 230, 22)) for x in (26, 298)) + f'<clipPath id="cl"><rect x="0" y="0" width="298" height="216"/></clipPath><clipPath id="cr"><rect x="38" y="0" width="300" height="216"/></clipPath><g clip-path="url(#cl)">{G(tank(OR), 292, 188, 1.15)}</g><g clip-path="url(#cr)">{G(tank(OR), 32, 188, 1.15)}</g>' + arrow(curve((132, 60), (155, 40), (185, 40), (206, 58)), 12, WHITE)
_r = random.Random(3)
def scrap(x, y, r, a): return G(cut([(-r, -r*.7), (-r*.2, -r*.9), (r*.8, -r*.6), (r, r*.3), (r*.2, r*.8), (-r*.7, r*.6)], KR if _r.random() < .6 else KL, 1.2) + (flat(rect(-r*.7, -r*.2, r*1.4, r*.3), TAPE) if _r.random() < .4 else ""), x, y, 1, a)
A["crumble"] = mat(156) + box(96, 104, 140, 86) + cut([(150, 60), (176, 88), (160, 112), (192, 134), (170, 160), (200, 200), (250, 200), (262, 60)], "#8f2f3f", 0, sh=False) + burst(204, 116, 58, seed=8) + "".join(scrap(x, y, r, a) for x, y, r, a in ((286, 60, 18, 20), (300, 124, 14, 60), (262, 180, 20, 10), (222, 34, 15, 100), (310, 184, 12, 40), (266, 26, 10, 70))) + bolt(120, 130, 20, OR, -4, 3)
A["meteor"] = mat(166) + flat(ngon(12, 58, 92, 192, ry=13), "#e02a1a", .5) + "".join(strip(x1, y1, x2, y2, w, c, edge=1) for x1, y1, x2, y2, w, c in ((92, 96, 150, -6, 12, RED), (74, 86, 122, -6, 9, AMB), (110, 104, 178, -2, 9, AMB))) + ball(88, 108, 40, 2) + G(ball(0, 0, 22, 5), 206, 34) + G(ball(0, 0, 15, 7), 292, 52) + G(tank(OR, scared=True, look=(-.3, -.55)), 236, 204, .92)
A["burst"] = burst(168, 128, 62, seed=6) + "".join(star(168+math.cos(a)*112, 116+math.sin(a)*82, 16, PK, i*20) for i, a in enumerate([x*math.tau/9+.35 for x in range(9)]) if not (math.sin(a) < -.75)) + G(cone_hat(PK, 34, 58), 172, 72, 1, 16)
def flames(y, c, amp, n, off):
    p = [(-20, 240)]
    for i in range(n*2+1): p.append((-20+i*380/(n*2)+off, y-(amp if i % 2 else 0)*(1 if i % 4 == 1 else .66)))
    return cut(p+[(380, 240)], c, 1.6)
A["lava"] = flames(150, RED, 70, 6, 0) + cut([(66, 150), (270, 146), (286, 190), (52, 194)], MAT) + G(tank(OR, scared=True, look=(-.4, .2)), 168, 180, 1.0) + flames(196, AMB, 36, 8, 8) + flames(212, LEM, 22, 10, -4)
A["hole"] = mat(60) + cut(ngon(14, 112, 178, 142, ry=52), "#1c0f0a", 2.6) + flat(ngon(14, 98, 180, 150, ry=40), "#0b0504") + "".join(ribbon(arc(178, 142, 78-i*16, 200+i*70, 330+i*70, ry=30-i*6), 5, WHITE, edge=0, o=.75) for i in range(3)) + G(tank(OR, scared=True, look=(.4, .4)), 78, 152, .95, 24) + star(214, 146, 15, BL, 20) + star(190, 128, 10, PK, 40)
A["swap"] = mat(150) + arrow(curve((84, 60), (120, 6), (214, 6), (250, 50)), 13, OR) + arrow(curve((256, 196), (214, 216), (120, 216), (90, 198)), 13, BL) + G(tank(OR), 70, 186, .95) + G(tank(BL), 266, 186, .95, flip=True)
A["recoil"] = mat(166) + "".join(strip(8, y, 60, y, 7, WHITE, edge=0) for y in (96, 126, 156)) + G(tank(OR, scared=True), 146, 196, 1.12, -20) + burst(262, 84, 40, seed=9) + bolt(312, 66, 18, OR, -20, 1.2)
A["brakes"] = mat(160) + "".join(strip(6, y, x, y, 7, WHITE, edge=0) for y, x in ((112, 66), (138, 50), (164, 70))) + G(tank(OR, scared=True), 150, 196, 1.12, -4) + G(strip(0, 0, 0, 78, 9, "#8b949a") + cut(ngon(8, 36, 0, -20, math.pi/8), "#e0301e") + cut(rect(-22, -27, 44, 14), WHITE, 0, sh=False), 272, 116, 1, 24)

# ---- second batch
def bug(x, y, k=1, a=0):
    legs = "".join(strip(i*6, 0, i*9, d*13, 2.4, BR, edge=0) for i in (-1, 0, 1) for d in (-1, 1))
    return G(legs + cut(ngon(9, 11, 0, 0, ry=8), GR, 1.6) + cut(ngon(7, 5.5, 11, 0), dark(GR, .3), 1.2), x, y, k, a)
def steering(x, y, r, a=0):
    ring = pts(ngon(16, r)) + pts(ngon(16, r*.7)[::-1])
    return G("".join(strip(0, 0, math.cos(t)*r*.8, math.sin(t)*r*.8, r*.2, "#5a5962", edge=1) for t in (math.pi/2, math.pi*1.12, -math.pi*.12)) + cut(ring, DK, 1.8) + cut(ngon(8, r*.26), "#ffc94a", 1.4), x, y, 1, a)
def magnet(x, y, k=1, a=0):
    body = arc(0, 0, 30, 180, 360, 12) + [(30, 34), (12, 34), (12, 0)] + arc(0, 0, 12, 360, 180, 8) + [(-12, 34), (-30, 34)]
    return G(cut(body, "#e0301e") + flat(arc(0, 0, 30, 270, 360, 6) + [(30, 34), (12, 34), (12, 0)] + arc(0, 0, 12, 360, 270, 4), "#b31f14") + "".join(cut(rect(q, 20, 18, 16), ST, 1.4) for q in (-30, 12)), x, y, k, a)
def owl(x, y, k=1, a=0):
    s = cut([(-26, 30), (-34, 0), (-28, -34), (-14, -24), (14, -24), (28, -34), (34, 0), (26, 30), (0, 38)], "#9a6a43")
    s += cut([(-14, 6), (0, 0), (14, 6), (16, 26), (0, 35), (-16, 26)], "#e8cf94", 1) + "".join(flat([(q-4, r), (q, r+5), (q+4, r)], "#9a6a43") for q, r in ((-6, 12), (6, 12), (0, 21)))
    s += cut([(-27, -4), (-42, 8), (-32, 30), (-22, 22)], "#7b5030", 1.6) + cut([(27, -4), (42, 8), (32, 30), (22, 22)], "#7b5030", 1.6)
    s += eye(-13, -10, 12, .25, .1) + eye(13, -10, 12, .05, .1)
    s += cut([(-30, -28), (-4, -14), (-5, -20), (-27, -35)], BR, 1) + cut([(30, -28), (4, -14), (5, -20), (27, -35)], BR, 1)
    return G(s + cut([(-5, -6), (5, -6), (0, 6)], AMB, 1) + strip(-10, 34, -10, 42, 5, AMB, edge=1) + strip(10, 34, 10, 42, 5, AMB, edge=1), x, y, k, a)
def confetti(cx, cy, w, h, n, seed):
    q = random.Random(seed); return "".join(G(cut(rect(-5, -3, 10, 6), q.choice([RED, BL, PK, YE, GR, WHITE]), 1), cx+q.uniform(-w, w), cy+q.uniform(-h, h), q.uniform(.8, 1.4), q.uniform(0, 180)) for _ in range(n))
def bat(x, y, k=1, a=0):
    return G(cut([(0, -4), (-6, -12), (-10, -4), (-34, -16), (-46, 6), (-34, 2), (-26, 12), (-16, 4), (0, 16), (16, 4), (26, 12), (34, 2), (46, 6), (34, -16), (10, -4), (6, -12)], "#3a2440", 1.6) + eye(-4, 1, 3) + eye(5, 1, 3), x, y, k, a)
def sandwich(x, y, k=1, a=0):
    return G(cut([(-52, 26), (50, 26), (54, 14), (-56, 14)], "#e3b26f") + cut([(-58, 14), (-44, 22), (-30, 13), (-14, 22), (2, 13), (18, 22), (34, 13), (48, 21), (58, 12), (50, 5), (-52, 5)], "#74c957", 1.6) + cut(rect(-52, -3, 102, 9), "#e0301e", 1.6) + cut([(-54, -10), (52, -10), (56, -3), (30, -2), (18, 9), (8, -2), (-54, -2)], YE, 1.6) + cut([(-54, -10), (-50, -30), (-30, -42), (30, -42), (50, -30), (54, -10)], "#e3b26f") + flat([(-54, -10), (-52, -18), (52, -18), (54, -10)], "#c98f4c") + "".join(flat(ngon(6, 2.6, p, q), "#fff3d0") for p, q in ((-28, -32), (-8, -35), (14, -31), (32, -29))), x, y, k, a)
_mouth = [(-24, 4), (30, 0), (26, 26), (6, 36), (-14, 28)]
A["hook"] = G(tank(PK, scared=True, look=(-.45, -.1)), 262, 200, 1.0, -9) + ribbon(curve((132, 134), (150, 20), (196, 6), (222, 60)), 3.4, WHITE, edge=0) + cut(pts(arc(216, 76, 20, -60, 170, 14) + arc(216, 76, 12, 170, -60, 14)) , ST, 1.8) + cut([(192, 84), (198, 62), (207, 80)], ST, 1.4) + cut(ngon(8, 6, 225, 57), ST, 1.4) + G(tank(OR), 66, 202, 1.05, -4) + "".join(strip(a, b, c, d, 6, WHITE, edge=0) for a, b, c, d in ((166, 150, 194, 150), (156, 172, 190, 172)))
A["echo"] = cut(ngon(16, 50, 74, 108), WHITE) + "".join(flat(rect(-2, -43, 4, 8), BR) and G(flat(rect(-2, -43, 4, 8), BR), 74, 108, 1, i*30) for i in range(12)) + strip(74, 108, 74, 78, 6, BR, edge=0) + strip(74, 108, 56, 118, 6, RED, edge=0) + flat(ngon(8, 5, 74, 108), BR) + arrow(arc(74, 108, 68, 20, -130), 10, WHITE) + bolt(284, 62, 30, OR, 0, 3.6) + G(bolt(0, 0, 30, mix(OR, .45, "#ffffff"), 0, 3.6), 254, 152)
_gum = [(-62, -40), (-30, -66), (-6, -52), (22, -70), (34, -34), (66, -26), (50, 6), (64, 40), (28, 44), (14, 72), (-14, 52), (-44, 66), (-48, 22), (-70, 4)]
A["sticky"] = box(-26, 40, 150, 200) + G(cut(_gum, "#ff8fb8") + flat([(-30, -40), (-14, -46), (-22, -30), (-36, -22)], WHITE, .6), 116, 116, 1.05) + ribbon(curve((150, 100), (190, 120), (220, 120), (262, 78)), 12, "#ff8fb8") + ribbon(curve((140, 140), (190, 176), (226, 160), (264, 96)), 8, "#ff8fb8") + star(116, 114, 44, OR, -10, True) + G(cut(ngon(9, 17), "#ff8fb8"), 268, 84)
A["itch"] = G(tank(PK, scared=True, look=(-.3, .3)), 170, 204, 1.5, -5) + "".join(cut(ngon(7, r, x, y), RED, 1.2) for x, y, r in ((128, 164, 6), (196, 160, 7), (152, 152, 4.5), (184, 112, 4))) + bug(76, 70, 1.5, 30) + bug(262, 62, 1.3, 150) + bug(286, 168, 1.1, -160) + bug(44, 158, 1.2, -20) + "".join(ribbon([(x+(6 if i % 2 else -6), y+i*8) for i in range(6)], 5, WHITE, edge=0) for x, y in ((104, 66), (236, 88)))
A["charge"] = strip(34, 112, 150, 112, 15, ST) + cut(pts(arc(40, 112, 34, 0, 360, 16)[:-1]) + pts(arc(28, 112, 13, 0, 360, 10)[:-1][::-1]), ST) + star(206, 112, 78, OR, 6, True) + arrow(arc(76, 112, 58, 100, 262, ry=78), 11, WHITE) + "".join(strip(*p, 7, LEM, edge=1) for p in ((292, 60, 316, 44), (298, 112, 326, 112), (290, 164, 314, 180)))
A["trade"] = G(tank(OR, hatc=PK), 74, 196, 1.12) + G(tank(PK, hatc=OR), 262, 196, 1.12, flip=True) + arrow(curve((112, 40), (140, 14), (196, 14), (222, 36)), 10, WHITE) + arrow(curve((222, 66), (196, 84), (140, 84), (114, 68)), 10, WHITE) + star(168, 48, 17, LEM, 8)
def spiral(x, y, r): return cut(ngon(12, r, x, y), WHITE, 1, sh=False) + ribbon([(x+math.cos(i*.55)*r*.85*i/22, y+math.sin(i*.55)*r*.85*i/22) for i in range(23)], r*.16, BR, edge=0, sh=False)
A["wiggle"] = ribbon([(x, 108+math.sin(x/27)*50*(1-.2*(x > 180))) for x in range(-10, 226, 5)], 24, WHITE) + ribbon([(x, 108+math.sin(x/27)*50*(1-.2*(x > 180))) for x in range(-10, 226, 5)], 10, OR, edge=0, sh=False) + star(252, 108, 62, OR, 12) + spiral(236, 104, 15) + spiral(272, 104, 15) + ribbon(curve((238, 134), (248, 126), (258, 142), (270, 132)), 5, BR, edge=0)
A["hungry"] = star(122, 116, 96, OR, -4) + cut([(100, 104), (196, 84), (176, 116), (198, 152), (104, 140)], "#4a0f1c", 1.6) + "".join(cut(p, WHITE, 1) for p in ([(116, 101), (134, 97), (128, 114)], [(146, 95), (164, 91), (156, 109)], [(118, 141), (136, 144), (128, 127)], [(148, 145), (166, 148), (156, 130)])) + eye(108, 78, 13, .4, .2) + eye(140, 72, 13, .4, .2) + bolt(214, 116, 22, BL, 180, 2.4) + bolt(296, 60, 16, BL, 160, 2.2) + bolt(300, 168, 16, PK, 195, 2.2)
A["steer"] = dashes(curve((12, 190), (60, 60), (130, 210), (170, 140))) + star(196, 96, 74, OR, 6, True) + steering(204, 146, 38, -14) + arrow(arc(204, 120, 98, 58, -20), 11, WHITE)
A["magnet"] = part(x=140, k=1.35, y=204) + magnet(74, 92, 1.15, -24) + arrow(curve((330, 84), (286, 92), (262, 66), (266, 14)), 9, WHITE) + star(320, 86, 17, BL, 10)
A["owl"] = part(x=182, k=1.4, y=205) + owl(98, 96, 1.2, -4) + star(30, 74, 13, OR, 10)
A["glue"] = cut([(-10, 206), (4, 188), (60, 192), (96, 184), (150, 194), (210, 190), (218, 208), (120, 224), (-10, 224)], "#fff4cf") + part(x=214, k=1.3, y=200) + G(cut([(-22, -26), (22, -26), (26, -14), (26, 34), (-26, 34), (-26, -14)], WHITE) + cut([(-9, -40), (9, -40), (14, -26), (-14, -26)], AMB, 1.6) + cut(rect(-26, -4, 52, 22), BL, 1) + cut([(-4, -52), (4, -52), (9, -40), (-9, -40)], AMB, 1.6), 118, 124, 1.15, -112) + cut([(56, 104), (70, 102), (72, 128), (66, 150), (70, 176), (62, 188), (52, 176), (56, 148)], "#fff4cf", 1.6)
A["cannon"] = mat(168) + "".join(ribbon(arc(168, 190, r, 180, 360, ry=r*.3), 8, WHITE, edge=0) for r in (150, 116)) + burst(168, 184, 66, seed=12) + G(tank(OR, scared=True, look=(.1, .5)), 160, 122, .9, -6) + cut(ngon(12, 34, 166, 150), DK) + flat([(146, 136), (156, 126), (166, 126), (152, 146)], "#8b949a") + "".join(strip(x, 4, x, y, 6, WHITE, edge=0) for x, y in ((70, 60), (264, 54), (290, 82)))
def mirror(x, y, k=1, a=0): return G(strip(0, 30, 0, 66, 9, "#a56c3a") + cut(ngon(12, 34, ry=38), "#d9a441") + cut(ngon(12, 25, ry=29), "#bfe6f2", 1) + flat([(-14, 8), (4, -20), (12, -18), (-8, 16)], WHITE, .8), x, y, k, a)
A["mirror"] = mirror(72, 88, 1.05, -24) + mirror(196, 84, 1.05, 24) + G(tank(OR, wands=()), 126, 205, 1.3) + bolt(262, 108, 18, BL, 180, 3) + bolt(276, 40, 17, OR, -24, 2.4) + bolt(312, 146, 17, OR, 4, 2.4) + bolt(276, 190, 17, OR, 20, 2.4)
A["panic"] = part(x=204, k=1.25, y=204, scared=True, look=(-.4, 0)) + G(cut(rect(-52, 4, 104, 34, 6), YE) + "".join(flat([(q, 38), (q+16, 4), (q+28, 4), (q+12, 38)], BR) for q in (-48, -20, 8)) + cut([(-34, 6), (-34, -8), (34, -8), (34, 6)], "#a31c12", 1.6) + cut([(-34, -8), (-28, -24), (-12, -32), (12, -32), (28, -24), (34, -8)], "#ee3a26") + flat([(-22, -16), (-10, -26), (4, -26), (-14, -12)], WHITE, .6), 84, 150, 1.25, -4) + "".join(strip(*p, 7, LEM, edge=1) for p in ((40, 84, 26, 62), (84, 74, 84, 48), (128, 84, 142, 62)))
A["popper"] = "".join(star(x, y, 16, OR, x) for x, y in ((56, 60), (118, 34), (182, 28), (36, 116), (300, 190), (190, 194))) + confetti(136, 104, 52, 56, 20, 4) + G(tank(OR), 248, 156, 1.1, -10) + G(cut([(0, 0), (58, -30), (58, 30)], BL) + "".join(flat([(q, -q*.5), (q+9, -q*.5-4.6), (q+9, q*.5+4.6), (q, q*.5)], YE) for q in (16, 38)) + cut([(56, -32), (64, -28), (64, 28), (56, 32)], WHITE, 1.4), 34, 206, 1.35, -44)
A["decoy"] = G(strip(-6, -70, -52, -2, 10, dark(KR)) + tank(KL, hatc=KR, look=(0, 0)), 92, 202, 1.22, -3) + flat(rect(76, 150, 34, 9), TAPE) + G(tank(OR, look=(-.5, 0)), 240, 202, 1.22, 0) + G("".join(flat([(d-6, 0), (d, -13), (d+6, 0), (d+2, 0), (d+2, 14), (d-2, 14), (d-2, 0)], BR) for d in (-9, 9)), 98, 170)
A["snack"] = mat(140) + sandwich(222, 118, 1.35, -6) + heart(286, 40, .6, PK) + heart(168, 36, .42, PK) + "".join(strip(4, y, x, y, 7, WHITE, edge=0) for y, x in ((120, 30), (146, 20))) + G(tank(OR), 80, 202, 1.0, -6)
A["blood"] = flat(rect(-5, -5, 350, 230), "#3b1430") + rays("#451a38") + cut(ngon(18, 62, 250, 74), "#ff6b4e") + "".join(flat(ngon(8, r, x, y), "#d94a35") for x, y, r in ((232, 56, 10), (270, 88, 13), (264, 46, 6))) + mat(166, "#54304f") + G(tank(OR), 128, 202, 1.3) + bat(54, 50, 1, -10) + bat(196, 34, .7, 12) + bat(300, 142, .8, -8)
A["moon"] = flat(rect(-5, -5, 350, 230), "#1d2140") + "".join(cut(starp(4, r, r*.35, x, y), LEM, .6, sh=False) for x, y, r in ((30, 40, 8), (92, 22, 5), (150, 60, 5), (300, 120, 7), (232, 20, 5), (40, 120, 5), (320, 30, 5))) + cut([(-10, 176), (80, 160), (180, 156), (346, 172), (346, 226), (-10, 226)], "#c9c6bd") + "".join(cut(ngon(12, r, x, y, ry=r*.32), "#a19e96", 1) for x, y, r in ((60, 192, 30), (180, 202, 20), (286, 188, 34))) + G(cut(ngon(16, 28), "#3f8fd2") + flat([(-18, -12), (0, -20), (8, -6), (-6, 6), (-16, 4)], "#6bb546") + flat([(6, 8), (18, 2), (16, 16), (6, 18)], "#6bb546"), 276, 58) + dashes(arc(150, 180, 104, 184, 290, ry=104)) + G(tank(OR, scared=True), 176, 138, .98, -14)
A["wind"] = mat(170) + "".join(ribbon(curve((x, y), (x+60, y-22), (x+90, y+20), (x+l, y-6)) + arc(x+l, y-6-r, r, 90, -190, 14), 8, WHITE, edge=0) for x, y, l, r in ((6, 60, 110, 15), (30, 122, 90, 12), (4, 168, 70, 9))) + G(strip(0, 0, 0, 124, 8, "#8b949a") + "".join(cut([(4+i*22, -14+i*2.4), (27+i*22, -11.6+i*2.4), (27+i*22, 13.6-i*2.4), (4+i*22, 16-i*2.4)], RED if i % 2 == 0 else WHITE, 1.4) for i in range(4)), 212, 66, 1.0, 4) + dashes(curve((168, 196), (210, 190), (280, 180), (302, 128))) + star(304, 118, 22, OR, 20) + "".join(G(cut(rect(-8, -6, 16, 12), KL, 1), x, y, 1, a) for x, y, a in ((160, 34, 20), (178, 110, 60), (300, 32, 35)))
A["potato"] = mat(168) + G(tank(BL, scared=True, look=(-.5, 0)), 268, 204, 1.0, 8) + G(cut([(-16, -62), (16, -62), (16, -38), (50, -8), (50, 34), (30, 56), (-30, 56), (-50, 34), (-50, -8), (-16, -38)], GR) + flat([(10, -38), (50, -8), (50, 34), (30, 56), (10, 56)], dark(GR, .18)) + cut(rect(-20, -76, 40, 16), "#a56c3a", 1.6) + cut(ngon(14, 30, 0, 12), WHITE, 1.6) + strip(0, 12, 0, -10, 5, BR, edge=0) + strip(0, 12, 15, 20, 5, RED, edge=0), 122, 134, 1.08, -10) + ribbon(curve((106, 52), (102, 28), (130, 36), (140, 22)), 6, BR, edge=1.4) + burst(144, 22, 20, seed=5, n=8) + "".join(ribbon(curve((x, y), (x-8, y-10), (x+8, y-18), (x, y-30)), 6, WHITE, edge=0) for x, y in ((40, 120), (28, 170), (204, 96)))
A["sore"] = mat(166) + cloud(112, 78, 1.3, "#8d97b5") + G(cut(_ghost, WHITE, 2.2, 1) + eye(-6, -12, 8, .4, .5) + eye(18, -12, 8, .4, .5) + strip(-16, -26, 2, -20, 4, BR, edge=0) + strip(28, -26, 12, -20, 4, BR, edge=0) + G(cone_hat(PK, 25, 40), 2, -44, 1.05, -6), 108, 84, .95) + ball(236, 74, 30, 4) + "".join(strip(x, 6, x, 32, 6, WHITE, edge=0) for x in (222, 250)) + flat(ngon(12, 46, 242, 200, ry=10), "#e02a1a", .5) + G(tank(OR, scared=True, look=(0, -.55)), 236, 205, .9)
A["fat"] = mat(168) + star(214, 98, 118, OR, 4) + G(tank(BL, scared=True, look=(.4, -.5)), 60, 204, .82)
_bump = "".join(cut(ngon(8, 13, x, -16), "#ff7f9c" if i % 2 else "#e85f80", 1.6) for i, x in enumerate((-50, -30, -10, 10, 30, 50)))
A["bumper"] = mat(156) + "".join(strip(a, y, b, y, 7, WHITE, edge=0) for a, b in ((4, 26), (310, 332)) for y in (96, 120)) + burst(168, 118, 52, seed=15) + G(tank(OR, scared=True, front=_bump, wands=()), 84, 200, 1.18, -8) + G(tank(BL, scared=True, front=_bump, wands=()), 252, 200, 1.18, 8, flip=True)
def signarm(y, c, left): 
    p = [(-46, -14), (40, -14), (58, 0), (40, 14), (-46, 14)]
    return G(cut(p, c) + flat(rect(-30, -2.5, 52, 5), BR) + flat([(16, -9), (34, 0), (16, 9)], BR), 0, y, 1, 0, flip=left)
A["opposite"] = mat(160) + G(strip(0, 0, 0, 150, 10, "#a56c3a") + signarm(24, YE, False) + signarm(62, BL, True), 252, 50, 1.05, 3) + arrow(curve((150, 66), (120, 60), (70, 60), (24, 66)), 14, WHITE) + G(tank(OR, scared=True, look=(-.5, 0)), 110, 202, 1.15) + "".join(strip(p, 196, p+18, 196, 5, WHITE, edge=0) for p in (182, 206))

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    order = {"spell": "split bouncy twin homing boom grow vamp rapid frost boomer bless ghost shove hook echo sticky itch charge trade wiggle hungry steer", "part": "plate rear side wheels ram hat rocket mines tiny shrub quill spare magnet owl glue cannon mirror panic popper decoy", "rule": "ice return rubber slowmo big fog wrap crumble meteor burst lava hole swap recoil brakes snack blood moon wind potato sore fat bumper opposite"}
    bg = {"spell": ("#2c86a0", "#3594ad"), "part": ("#cf9c62", "#daac76"), "rule": ("#b8404a", "#c44d56")}
    for kind, ids in order.items():
        for i in ids.split():
            base = flat(rect(0, 0, W, H), bg[kind][0]) + rays(bg[kind][1])
            svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="672" height="432"><style>.s{{filter:drop-shadow(1.6px 3px .7px rgba(40,18,6,.42))}}</style>{base}{A[i]}</svg>'
            open(f"{out}/{i}.svg", "w").write(svg)
    print(len(A))
