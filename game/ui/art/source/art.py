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

# ---- fusions, named fuse_<first card>_<second card>
def F(a, b, s): A[f"fuse_{a}_{b}"] = s
def flame(x, y, k=1, a=0): return G(cut([(-16, 10), (-20, -10), (-9, -22), (-10, -38), (2, -28), (6, -50), (18, -20), (20, 0), (14, 12)], RED, 1.8) + flat([(-9, 9), (-10, -8), (0, -18), (3, -28), (11, -8), (9, 9)], LEM), x, y, k, a)
def wasp(x, y, k=1, a=0):
    s = cut([(-6, -8), (-26, -34), (-10, -40), (6, -10)], WHITE, 1.4, .9) + cut([(4, -8), (0, -40), (18, -38), (14, -8)], WHITE, 1.4, .9)
    s += cut([(-52, 0), (-34, -13), (-34, 13)], BR, 1.2) + cut([(-36, -13), (-10, -16), (12, -14), (26, -6), (26, 8), (12, 15), (-10, 16), (-36, 13)], YE)
    s += "".join(flat([(q, -15), (q+8, -15), (q+8, 15), (q, 15)], BR) for q in (-26, -8, 9)) + cut(ngon(9, 13, 32, 0), OR) + eye(34, -5, 5.4) + strip(26, -15, 40, -9, 3.4, BR, edge=0)
    return G(s, x, y, k, a)
def cactus(x, y, k=1):
    s = cut([(-20, 40), (-24, -34), (-12, -52), (12, -52), (24, -34), (20, 40)], "#58b13f") + cut([(-20, 6), (-46, 2), (-50, -26), (-38, -30), (-34, -12), (-20, -10)], "#58b13f") + cut([(20, -4), (44, -8), (48, -38), (36, -40), (33, -22), (20, -20)], "#58b13f")
    s += "".join(strip(q, r, q+d, r-6, 2.4, "#f4dfb2", edge=0) for q, r, d in ((-20, -20, -11), (-22, 24, -11), (22, 14, 11), (20, -38, 11), (-48, -14, -10), (47, -22, 10), (-6, -50, -6), (8, -50, 6)))
    s += eye(-8, -14, 7) + eye(9, -14, 7) + strip(-17, -26, -3, -20, 4, BR, edge=0) + strip(18, -26, 4, -20, 4, BR, edge=0) + ribbon([(-8, 8), (0, 3), (9, 8)], 4, BR, edge=0) + cut(ngon(7, 9, 12, -56), PK)
    return G(s, x, y, k)
def moonface(x, y, r, o=1):
    return G(cut(ngon(18, r), "#e9e4f7", 2.4, o) + "".join(flat(ngon(9, r*q, r*a, r*b), "#cbc2e6", .8) for a, b, q in ((-.5, -.45, .2), (.55, .45, .24), (-.35, .6, .13), (.62, -.4, .1))) + eye(-r*.2, -r*.08, r*.17) + eye(r*.26, -r*.08, r*.17) + flat(ngon(9, r*.13, r*.04, r*.32), "#3a2440"), x, y)
def note(x, y, k=1, a=0): return G(cut(ngon(8, 9, 0, 0, ry=7), DK, 1.4) + strip(8, -2, 8, -36, 4, DK, edge=1.2) + cut([(6, -38), (24, -30), (24, -20), (6, -28)], DK, 1.2), x, y, k, a)

F("boomer", "boom", cut(pts(ngon(24, 104, 168, 108, ry=88)) + pts(ngon(24, 90, 168, 108, ry=74)[::-1]), WHITE, 0, .5, sh=False) + "".join(burst(168+math.cos(t)*98, 108+math.sin(t)*80, 25, seed=i+2, n=8) for i, t in enumerate([q*math.tau/6+.3 for q in range(6)])) + G(tank(OR), 164, 152, .92))
F("split", "homing", G(cut([(0, -66), (34, -52), (50, -22), (48, 14), (28, 46), (0, 60), (-28, 46), (-48, 14), (-50, -22), (-34, -52)], TAPE) + "".join(ribbon([(-46+abs(y)*.25, y), (0, y+7), (46-abs(y)*.25, y)], 4, KR, edge=0) for y in (-36, -14, 10, 32)) + cut(ngon(10, 14, 4, 14), BR), 74, 98, 1.15) + wasp(180, 60, .9, -14) + wasp(262, 104, 1.1, 0) + wasp(176, 162, .85, 16) + wasp(296, 38, .6, -20) + wasp(300, 180, .6, 18))
F("frost", "boom", cut([(100, 172), (236, 172), (252, 206), (84, 206)], "#9a6538") + cut(ngon(20, 86, 168, 98), "#cfeefa") + cut([(88, 128), (120, 118), (170, 126), (220, 116), (248, 130), (222, 170), (168, 184), (112, 168)], WHITE, 0, sh=False) + G(tank(PK, scared=True, look=(0, -.4)), 164, 150, .72) + "".join(G(_flake, x, y, .13) for x, y in ((120, 60), (212, 54), (166, 34), (232, 96), (106, 98))) + flat([(110, 60), (134, 32), (146, 34), (118, 74)], WHITE, .8) + burst(292, 48, 30, ("#6cc4ea", "#b5e6f8", WHITE), n=9) + burst(42, 60, 24, ("#6cc4ea", "#b5e6f8", WHITE), n=9, seed=4))
F("rapid", "twin", "".join(star(176+i*21, 96+math.sin(i*2.1)*(8+i*5), 10+i*.8, OR, i*31) for i in range(8)) + "".join(star(182+i*24, 108-math.sin(i*1.7)*(10+i*5), 9+i*.6, AMB, i*17) for i in range(7)) + ribbon(curve((-20, 170), (50, 230), (20, 90), (100, 108)), 24, "#4fa53a") + ribbon(curve((-20, 170), (50, 230), (20, 90), (100, 108)), 7, "#74c957", edge=0, sh=False) + G(cut([(0, -14), (34, -10), (56, -17), (56, 17), (34, 10), (0, 14)], "#ffc94a") + flat([(0, 4), (34, 3), (56, 6), (56, 17), (34, 10), (0, 14)], "#c98f1c") + cut(rect(24, -28, 8, 18), RED, 1.4), 98, 106, 1.2, -5))
F("ghost", "grow", "".join(cut(starp(4, r, r*.35, x, y), LEM, .6, sh=False) for x, y, r in ((40, 40, 8), (300, 40, 6), (30, 150, 5), (310, 180, 8), (270, 20, 5))) + moonface(70, 150, 22, .9) + moonface(128, 128, 34, .92) + moonface(232, 98, 82, .96))
F("vamp", "ram", mat(166) + G(tank("#6b2f7d", ("ram",), hatc="#2b1a3a") , 128, 202, 1.42) + cut([(144, 116), (152, 116), (148, 134)], WHITE, .8) + cut([(158, 114), (166, 114), (162, 131)], WHITE, .8) + "".join(cut([(x, y), (x+8, y+15), (x, y+24), (x-8, y+15)], "#e0304a", 1.4) for x, y in ((290, 124), (312, 156), (300, 84))) + bat(286, 42, .8, 8) + bat(40, 46, .7, -10))
F("bouncy", "shove", cut([(-10, -10), (60, -10), (30, 226), (-10, 226)], "#6b2f7d") + cut([(346, -10), (276, -10), (306, 226), (346, 226)], "#6b2f7d") + "".join(cut(ngon(14, 30, x, y), RED) + cut(ngon(14, 20, x, y), LEM, 1.4) + cut(starp(5, 12, 6, x, y), RED, .8, sh=False) for x, y in ((106, 56), (222, 50), (168, 104))) + dashes([(168, 200), (74, 118), (140, 76), (196, 70), (258, 120)]) + star(262, 128, 22, OR, 12) + G(strip(0, 0, 66, 14, 15, WHITE), 78, 180, 1, 8) + G(strip(0, 0, -66, 14, 15, WHITE), 258, 180, 1, -8))
F("mines", "rocket", mat(160) + "".join(ribbon(arc(168, 186, r, 180, 360, ry=r*.28), 8, WHITE, edge=0) for r in (150, 112)) + burst(168, 182, 54, (dark(GR, .2), GR, LEM), seed=12) + G(tank(OR, ("rocket",), scared=False), 170, 146, 1.05, -4) + bottle(46, 150, 1.3, -24) + bottle(296, 152, 1.3, 22) + bottle(262, 60, 1.0, 40))
F("rear", "side", "".join(flat([(168, 26), (168+math.cos(t)*330, 26+math.sin(t)*330), (168+math.cos(t+.2)*330, 26+math.sin(t+.2)*330)], c, .45) for t, c in ((.3, PK), (.8, YE), (1.3, BL), (1.8, GR), (2.3, OR), (2.75, PK))) + strip(168, -6, 168, 16, 4, ST, edge=0) + cut(ngon(14, 32, 168, 42), "#c3ccd0") + "".join(flat(rect(168+x*13-5, 42+y*13-5, 10, 10), random.Random(x*7+y).choice([WHITE, BL, PK, YE, "#93a0a6"])) for x in range(-2, 3) for y in range(-2, 3) if x*x+y*y < 5) + G(tank(OR, wands=(0, 180, -48, 228)), 168, 204, 1.08) + "".join(star(x, y, 12, c, x) for x, y, c in ((40, 140, OR), (298, 140, OR), (70, 70, OR), (270, 66, OR))) + note(38, 60, .9, -10) + note(300, 190, .8, 10))
F("quill", "shrub", G(tank(OR), 230, 204, 1.0) + cactus(112, 144, 1.45) + "".join(strip(x1, y1, x2, y2, 5, "#f4dfb2", edge=1.2) for x1, y1, x2, y2 in ((38, 60, 18, 44), (168, 38, 186, 20), (106, 40, 104, 14), (24, 120, 4, 120), (200, 80, 222, 70))))
F("spare", "hat", mat(166) + "".join(G(wizard(c, look=(.3, 0)), x, 158, .95, a) for c, x, a in (("#f4f2ff", 46, -4), (BL, 108, 2), (PK, 232, -2), (YE, 292, 4))) + G(wizard(OR, 3), 170, 164, 1.25) + cut([(-10, 176), (346, 172), (346, 226), (-10, 226)], "#a56c3a") + flat(rect(-10, 190, 360, 4), BR, .5) + "".join(cut(ngon(8, 5, x, 170), LEM, 1) for x in (78, 262)))
F("tiny", "wheels", "".join(strip(4, y, x, y+3, 6, WHITE, edge=0) for y, x in ((70, 60), (100, 40), (130, 66))) + G(cut([(-10, -60), (-70, -120), (-44, -136), (10, -66)], WHITE, 1.8, .88) + cut([(-2, -62), (-16, -140), (18, -140), (18, -62)], WHITE, 1.8, .88) + tank(YE, ("wheels",)) + "".join(flat([(q, -52), (q+10, -52), (q+10, -23), (q, -23)], BR) for q in (-42, -20, 2, 22)) + cut([(-54, -44), (-88, -34), (-54, -28)], BR, 1.6), 190, 180, 1.08, -8))
F("bless", "vamp", G(cut([(-34, 60), (-40, 4), (-14, -24), (-14, -52), (14, -52), (14, -24), (40, 4), (34, 60)], "#9fd8ee") + flat([(-37, 20), (37, 20), (34, 60), (-34, 60)], "#c4202f") + flat([(6, -24), (40, 4), (34, 60), (14, 60)], "#2a1206", .14) + cut(rect(-17, -66, 34, 16), "#a56c3a", 1.6) + cut(ngon(12, 23, 0, 18), WHITE, 1.4) + bat(0, 17, .42), 168, 126, 1.25, 6) + G(_wing, 116, 104, 1.0) + G(_wing, 222, 104, 1.0, flip=True) + f'<ellipse cx="174" cy="24" rx="34" ry="9" fill="none" stroke="{CR}" stroke-width="12" class="s"/><ellipse cx="174" cy="24" rx="34" ry="9" fill="none" stroke="{RED}" stroke-width="8"/>' + "".join(cut([(x, y), (x+7, y+13), (x, y+21), (x-7, y+13)], "#e0304a", 1.4) for x, y in ((70, 160), (266, 164), (290, 130), (46, 128))))
F("plate", "boom", burst(168, 118, 116, seed=9, n=14) + G(cut([(-60, -26), (60, -26), (54, 44), (-54, 44)], ST) + flat([(14, -26), (60, -26), (54, 44), (22, 44)], SD) + cut([(-66, -40), (66, -40), (62, -24), (-62, -24)], "#8b949a") + cut(rect(-12, -56, 24, 16, 3), DK, 1.6) + cut([(-60, -14), (-84, -10), (-84, 6), (-59, 4)], DK, 1.6) + cut([(60, -14), (84, -10), (84, 6), (59, 4)], DK, 1.6) + eye(-18, 0, 12) + eye(18, 0, 12, -.35) + strip(-34, -16, -8, -8, 5, BR, edge=0) + strip(34, -16, 8, -8, 5, BR, edge=0) + ribbon([(-20, 28), (-10, 22), (0, 28), (10, 22), (20, 28)], 5, BR, edge=0), 168, 134, 1.15, -4) + "".join(ribbon(curve((x, y), (x-12, y-14), (x+12, y-22), (x, y-38)), 9, WHITE, edge=0) for x, y in ((140, 60), (168, 48), (200, 60))))
_claw = cut([(0, -10), (18, -30), (42, -24), (30, -12), (48, -6), (38, 12), (10, 14), (0, 8)], "#b8452a")
F("hook", "ram", mat(170) + G(tank(PK, scared=True, look=(-.4, 0)), 282, 204, .78, 8) + G(tank("#b8452a", ("ram",)), 112, 204, 1.12) + "".join(cut(ngon(8, r, x, y), "#d25a35" if i % 2 else "#b8452a") for i, (x, y, r) in enumerate(((40, 152, 16), (22, 124, 15), (20, 92, 14), (36, 64, 13), (64, 46, 12), (96, 42, 11)))) + cut([(100, 32), (136, 40), (146, 62), (124, 54), (104, 54)], DK) + strip(150, 178, 196, 158, 9, "#b8452a") + G(_claw, 190, 160, 1.0, -14))
F("echo", "twin", cut(ngon(28, 92, 138, 110), DK) + "".join(cut(pts(ngon(28, r, 138, 110)) + pts(ngon(28, r-2, 138, 110)[::-1]), "#5a5962", 0, sh=False) for r in (80, 68, 56, 44)) + cut(ngon(16, 32, 138, 110), OR, 1.4) + star(138, 110, 17, LEM, 8) + cut([(138, 18), (150, 44), (132, 66), (158, 90), (166, 78), (150, 62), (166, 42), (156, 20)], "#5b3a86", 0, sh=False) + strip(296, 26, 270, 116, 9, ST) + strip(270, 116, 214, 140, 9, ST) + cut(ngon(9, 14, 296, 28), "#8b949a") + cut(rect(198, 132, 24, 17), RED, 1.4) + bolt(296, 164, 17, OR, 0, 2.6) + bolt(306, 194, 13, OR, 0, 2.6))
F("sticky", "boom", flat(rect(-5, -5, 350, 230), "#e8cf94") + "".join(flat(rect(x, -5, 22, 230), "#d9b96f") for x in range(0, 340, 44)) + "".join(cut(ngon(9, 25, x, y), "#ff8fb8", 1.6) + star(x, y, 19, OR, x, True) for x, y in ((56, 52), (142, 44), (62, 140), (146, 150), (232, 176))) + cut([(346, -10), (346, 126), (280, 96), (226, 40), (214, -10)], "#5b3a86", 0, sh=False) + cut([(214, -10), (226, 40), (280, 96), (346, 126), (300, 134), (232, 104), (190, 48), (184, -10)], WHITE) + burst(286, 50, 48, seed=6))
F("itch", "frost", G(tank(PK, scared=True, look=(-.3, .3)), 168, 206, 1.35) + cut(rect(94, 44, 152, 164, 12), "#a9dff0", 2.6, .5) + flat([(108, 170), (128, 56), (142, 56), (118, 176)], WHITE, .7) + "".join(cut([(x, 208), (x+12, 208), (x+6, 226)], "#bfe6f2", 1) for x in (100, 122, 208, 230)) + G(bug(0, 0, 1.5), 48, 70, 1, 20) + G(bug(0, 0, 1.4), 290, 84, 1, 160) + G(bug(0, 0, 1.2), 288, 170, 1, 200) + G(_flake, 44, 160, .3) + G(_flake, 252, 28, .24))
F("charge", "grow", mat(178) + star(196, 96, 126, OR, 4, True) + strip(10, 104, 90, 104, 13, ST) + cut(pts(arc(16, 104, 28, 0, 360, 16)[:-1]) + pts(arc(6, 104, 10, 0, 360, 10)[:-1][::-1]), ST) + G(tank(BL, scared=True, look=(.4, -.5)), 52, 208, .55))
F("trade", "mines", mat(158) + arrow(curve((86, 66), (130, 16), (210, 16), (246, 60)), 12, WHITE) + G(tank(OR, look=(.4, .3)), 74, 196, .95) + G(tank(PK, scared=True, look=(.2, .5)), 262, 172, .95, 0, flip=True) + bottle(258, 188, 1.55, 6) + burst(286, 160, 16, seed=5, n=8) + bottle(168, 58, 1.0, 14))
_coil = curve((26, 190), (120, 236), (110, 90), (170, 110), 24) + curve((170, 110), (236, 132), (150, 200), (252, 172), 24)[1:] + curve((252, 172), (316, 150), (256, 96), (258, 74), 16)[1:]
F("wiggle", "homing", ribbon(_coil, 27, "#58b13f") + ribbon(_coil, 8, "#b5e07a", edge=0, sh=False) + G(cut([(-30, 14), (-26, -20), (0, -32), (30, -18), (40, 4), (22, 20), (-8, 24)], "#58b13f") + eye(0, -12, 9) + eye(20, -10, 9) + strip(38, 6, 62, 12, 4, RED, edge=0) + strip(60, 12, 72, 6, 3, RED, edge=0) + strip(60, 12, 70, 20, 3, RED, edge=0), 254, 62, 1.15, -6) + star(44, 178, 20, OR, 10) + G(cut([(0, -5), (70, -9), (84, -15), (84, 15), (70, 9), (0, 5)], "#a56c3a") + "".join(flat(ngon(6, 3, q, 0), BR) for q in (22, 36, 50)), 32, 62, 1.15, -12) + note(168, 40, .8, 8) + note(150, 74, .6, -10))
F("hungry", "vamp", cut([(-10, 150), (346, 144), (346, 226), (-10, 226)], WHITE) + "".join(flat([(x, 150), (x+17, 150), (x+17, 226), (x, 226)], RED, .75) for x in range(0, 340, 40)) + cut(ngon(16, 96, 206, 162, ry=26), ST) + cut(ngon(16, 78, 206, 159, ry=18), WHITE, 1) + star(166, 146, 24, BL, 10) + star(206, 138, 28, PK, -8) + star(248, 146, 24, YE, 14) + G(star(0, 0, 60, OR, -6, True) + cut([(-20, 14), (28, 10), (22, 36), (-10, 38)], "#4a0f1c", 1.4) + cut([(-10, 14), (2, 13), (-4, 26)], WHITE, .8) + cut([(14, 12), (25, 11), (20, 24)], WHITE, .8), 74, 88) + heart(212, 74, .7, PK) + heart(262, 50, .45, PK) + G(strip(0, 0, 0, 52, 6, ST) + "".join(strip(q, -20, q, 2, 3.4, ST, edge=1) for q in (-7, 0, 7)) + strip(-8, 2, 8, 2, 6, ST, edge=1), 142, 100, 1, 24))
F("magnet", "mirror", G(tank(OR), 98, 204, 1.15) + magnet(42, 74, .95, -28) + G(cut(rect(-34, -46, 68, 92, 4), WHITE) + "".join(flat(rect(-22, y, 44 if y < 20 else 24, 4), BR, .6) for y in (-8, 4, 16, 28)) + G(cut(ngon(10, 17, 0, 0), RED, 1.4, .95) + arrow(arc(0, 0, 8, -60, 200, 10), 4, WHITE), 0, -28), 218, 120, 1.05, 6) + star(306, 60, 18, OR, 10) + arrow(curve((276, 170), (296, 158), (306, 130), (308, 92)), 9, WHITE) + star(284, 182, 17, BL, 8))
F("owl", "rapid", flat(rect(-5, 188, 350, 40), BR, .35) + G(cut(rect(-150, 0, 300, 20), "#a56c3a"), 168, 176) + owl(66, 116, 1.05, -4) + owl(270, 116, 1.05, 4) + owl(168, 104, 1.3) + G("".join(cut(ngon(9, 12, x, y), WHITE, 1) for x, y in ((-28, 4), (-12, -4), (6, -6), (24, 2), (-20, 14), (20, 14))) + cut(rect(-22, -6, 44, 16, 4), WHITE, 0, sh=False), 168, 58, 1.0) + cut([(18, 18), (84, 14), (88, 50), (62, 52), (66, 66), (46, 52), (20, 52)], WHITE, 1.4) + star(52, 34, 12, RED) + cut([(250, 14), (318, 18), (316, 52), (290, 52), (278, 66), (278, 52), (248, 48)], WHITE, 1.4) + star(284, 34, 12, BL))
F("glue", "wheels", cut([(-10, 196), (200, 190), (206, 212), (-10, 220)], "#4a1a12") + "".join(flame(x, y, k) for x, y, k in ((18, 198, 1.5), (62, 202, 1.25), (100, 200, 1.4), (138, 204, 1.05), (168, 202, .85))) + "".join(strip(4, y, x, y, 6, WHITE, edge=0) for y, x in ((70, 70), (96, 48))) + G(tank(OR, ("wheels",)), 232, 204, 1.2, -6))
F("cannon", "popper", mat(176) + burst(168, 178, 74, seed=12) + "".join(star(168+math.cos(t)*r, 172+math.sin(t)*r*.92, 14, [OR, BL, PK, YE, GR][i % 5], i*23) for i, (t, r) in enumerate((math.pi+q*math.pi/7, 142 if q % 2 else 116) for q in range(8))) + G(tank(OR), 166, 172, .98) + confetti(168, 50, 150, 40, 26, 9))
F("panic", "plate", flat(rect(-5, -5, 350, 230), "#a3202c", .55) + "".join(flat([(168, 120), (168+math.cos(t)*330, 120+math.sin(t)*330), (168+math.cos(t+.16)*330, 120+math.sin(t+.16)*330)], LEM, .35) for t in [i*math.tau/12 for i in range(12)]) + G(tank(OR, ("plate",), scared=True, look=(0, 0)), 160, 206, 1.42) + "".join(cut([(x, y), (x+6, y+11), (x, y+18), (x-6, y+11)], "#8fd3f2", 1.2) for x, y in ((92, 70), (250, 62), (76, 104), (268, 98))) + "".join(G(cut(rect(-6, -26, 12, 32), RED, 1.4) + cut(ngon(8, 7, 0, 18), RED, 1.4), x, y, 1.1, a) for x, y, a in ((38, 66, -12), (304, 70, 12))))
F("steer", "ghost", box(-20, 56, 92, 170) + dashes(curve((74, 170), (150, 200), (120, 60), (180, 100))) + G(cut(_ghost, WHITE, 2.2, .95) + eye(-8, -14, 9, .3, .2) + eye(18, -14, 9, .3, .2) + strip(-18, -28, 0, -22, 4, BR, edge=0) + strip(30, -28, 12, -22, 4, BR, edge=0) + ribbon([(-6, 4), (4, 9), (16, 3)], 4, BR, edge=0), 224, 100, 1.55, 6) + steering(238, 142, 30, 16) + star(296, 48, 17, OR, 12) + star(276, 192, 12, OR, 30))
F("decoy", "mines", mat(166) + G(strip(-6, -70, -52, -2, 10, dark(KR)) + tank(KL, hatc=KR, look=(0, 0)), 146, 200, 1.3) + cut([(120, 128), (184, 128), (184, 172), (120, 172)], BR, 0, sh=False) + bottle(138, 158, .95, -6) + bottle(168, 160, .95, 8) + cut([(184, 128), (222, 118), (222, 164), (184, 172)], KL) + "".join(eye(x, y, 5, 0) for x, y in ((134, 140), (146, 140))) + burst(276, 66, 40, (dark(GR, .2), GR, LEM), seed=8) + G(tank(PK, scared=True, look=(-.4, 0)), 292, 200, .66, 0, flip=False))

# ---- third batch
def fade(s, o): return f'<g opacity="{o}">{s}</g>'
def writing(text, x, y, h, c=BR, w=5):
    """Hand-cut capital letters, made of strips."""
    k = {"K": [(0, 0, 0, 1), (.6, 0, .05, .5), (.05, .5, .6, 1)], "I": [(.15, 0, .15, 1)], "C": [(.6, .05, .15, .05), (.1, .05, .1, .95), (.1, .95, .6, .95)], "M": [(0, 1, 0, 0), (0, 0, .35, .55), (.35, .55, .7, 0), (.7, 0, .7, 1)], "E": [(.05, 0, .05, 1), (.05, .05, .55, .05), (.05, .5, .48, .5), (.05, .95, .55, .95)], "?": [(0, .12, .25, 0), (.25, 0, .55, .12), (.55, .12, .5, .38), (.5, .38, .27, .55), (.27, .55, .27, .7), (.27, .86, .27, 1)], " ": []}
    wide = {"I": .3, "M": .7, " ": .3}; s = ""
    for q in text:
        s += "".join(strip(x+a*h, y+b*h, x+c2*h, y+d*h, w, c, edge=0, sh=False) for a, b, c2, d in k[q]); x += (wide.get(q, .6)+.24)*h
    return s
def pan(x, y, k=1, a=0):
    return G(cut([(30, -6), (92, -8), (96, 0), (92, 8), (30, 6)], "#8b5a34") + flat([(30, 0), (96, 0), (92, 8), (30, 6)], "#6b4123") + cut(ngon(14, 36), DK) + flat(ngon(14, 28), "#5a5962") + flat([(-18, -12), (-4, -22), (2, -17), (-13, -6)], WHITE, .4), x, y, k, a)
def gnome(x, y, k=1, c=OR, a=0, wands=True):
    s = cut([(-20, 0), (-24, -26), (-14, -40), (14, -40), (24, -26), (20, 0)], BL if c != BL else PK) + cut(rect(-23, -16, 46, 7), BR, 1) + cut(rect(-6, -18, 12, 11), LEM, 1)
    s += cut([(-22, 6), (-2, 6), (-2, -4), (-18, -4)], DK, 1.4) + cut([(22, 6), (2, 6), (2, -4), (18, -4)], DK, 1.4)
    s += cut(ngon(9, 15, 0, -46), SKIN, 1.4) + cut([(-16, -44), (-15, -28), (0, -12), (15, -28), (16, -44), (7, -39), (-7, -39)], WHITE, 1.4)
    s += eye(-6, -49, 4.6) + eye(6, -49, 4.6) + cut(ngon(7, 5, 0, -42), "#e58c62", .8, sh=False) + cut([(-19, -58), (0, -98), (19, -58), (10, -55), (-10, -55)], c) + flat([(2, -92), (19, -58), (10, -55), (4, -55)], dark(c))
    return G((wand(18, -28, -24, 28, c) if wands else "") + s, x, y, k, a)
def die(x, y, r, pips, a=0, c=WHITE):
    s = cut([(-r, -r*.7), (0, -r*1.25), (r, -r*.7), (r, r*.6), (0, r*1.15), (-r, r*.6)], c, 2.6) + flat([(-r, -r*.7), (0, -r*.2), (0, r*1.15), (-r, r*.6)], dark(c, .1)) + flat([(r, -r*.7), (0, -r*.2), (0, r*1.15), (r, r*.6)], dark(c, .22))
    at = {1: [(0, 0)], 2: [(-.45, 0), (.45, 0)], 3: [(-.5, 0), (0, 0), (.5, 0)], 5: [(-.5, 0), (.5, 0), (0, 0), (0, -.6), (0, .6)], 6: [(-.5, -.25), (-.1, -.5), (.1, .5), (.5, .25), (-.2, .15), (.25, -.15)]}
    for q, w in at[pips[0]]: s += flat(ngon(8, r*.13, q*r, -r*.72+w*r*.42, ry=r*.09), RED)
    for q, w in at[pips[1]]: s += flat(ngon(8, r*.11, -r*.5+q*r*.6, r*.18+q*r*.3+w*r*.7), RED)
    for q, w in at[pips[2]]: s += flat(ngon(8, r*.11, r*.5+q*r*.6, r*.18-q*r*.3+w*r*.7), RED)
    return G(s, x, y, 1, a)
def shades(x, y, k=1, a=0): return G(cut([(-34, -8), (34, -8), (32, 8), (20, 14), (8, 10), (2, -1), (-2, -1), (-8, 10), (-20, 14), (-32, 8)], "#26170f", 1.6) + flat([(-26, -3), (-18, -3), (-24, 6)], WHITE, .6) + flat([(12, -3), (20, -3), (14, 6)], WHITE, .6), x, y, k, a)
def guitar(x, y, k=1, a=0):
    return G(strip(0, 0, 118, 0, 10, "#8b5a34") + cut([(112, -8), (138, -12), (142, 6), (116, 9)], RED) + cut([(-52, -26), (-24, -40), (4, -20), (28, -34), (34, -12), (18, 0), (30, 22), (6, 22), (-20, 40), (-54, 28), (-42, 0)], RED) + cut(ngon(8, 10, -8, 0), WHITE, 1) + strip(-32, -11, -32, 11, 6, DK, edge=1) + strip(-32, -2, 116, -2, 1.5, CR, edge=0, sh=False) + strip(-32, 2, 116, 2, 1.5, CR, edge=0, sh=False), x, y, k, a)
def checks(x, y, k=1, a=0):
    s = strip(0, -44, 0, 66, 6, "#8b5a34") + cut(rect(2, -42, 66, 44), WHITE)
    return G(s + "".join(flat(rect(2+i*11, -42+j*11, 11, 11), "#26170f") for i in range(6) for j in range(4) if (i+j) % 2), x, y, k, a)
def chair(x, y, k=1):
    s = strip(-58, -78, 36, 0, 7, "#a56c3a") + strip(34, -34, -40, 0, 7, "#a56c3a")
    return G(s + "".join(cut(p, c, 1) for p, c in (([(-62, -82), (-46, -88), (-34, -62), (-50, -54)], RED), ([(-50, -54), (-34, -62), (-20, -42), (-34, -32)], WHITE), ([(-34, -32), (-20, -42), (4, -36), (0, -24)], RED), ([(0, -24), (4, -36), (38, -40), (40, -28)], WHITE))), x, y, k)
def boot(x, y, k=1, a=0): return G(cut([(-24, -70), (16, -72), (18, -22), (52, -10), (62, 10), (60, 22), (-26, 22)], "#8b5a34") + flat([(2, -71), (16, -72), (18, -22), (52, -10), (62, 10), (6, 10)], "#6b4123") + cut(rect(-28, 20, 92, 11), DK, 1.6) + cut(rect(-28, -80, 48, 15), YE, 1.6) + "".join(strip(4, q, 24, q-3, 4, CR, edge=0) for q in (-46, -34, -22)), x, y, k, a)
def smoke(x, y, k, c="#d8d3e6"): return cloud(x, y, k, c) + G(cut(ngon(10, 15), c), x-54*k, y+22*k, k) + G(cut(ngon(9, 10), c), x+62*k, y-24*k, k)
def bubble(x, y, r): return cut(ngon(20, r, x, y), "#bfe6f2", 2.6, .42) + G(flat([(-r*.62, -r*.3), (-r*.3, -r*.64), (-r*.16, -r*.56), (-r*.5, -r*.2)], WHITE, .85) + flat(ngon(7, r*.07, -r*.66, -r*.06), WHITE, .85), x, y)
def thought(x, y, k, s): return cloud(x, y, k) + s
# spells
A["stutter"] = "".join(strip(4, y, x, y, 8, WHITE, edge=0) for y, x in ((72, 44), (104, 30), (136, 44))) + fade(star(104, 108, 58, OR, -8, True), .5) + fade(star(160, 108, 58, OR, 0, True), .75) + star(222, 108, 66, OR, 8, True) + cut(ngon(8, 9, 230, 138), "#4a0f1c", 1) + "".join(ribbon([(x+(5 if i % 2 else -5), y+i*8) for i in range(5)], 5, WHITE, edge=0) for x, y in ((302, 60), (318, 116)))
A["second"] = "".join(cut(ngon(9, r, x, y), WHITE, 1.6) for x, y, r in ((152, 92, 6), (168, 76, 9))) + cloud(242, 62, 1.25) + G(tank(PK), 240, 92, .62) + "".join(strip(4, y, x, y, 7, WHITE, edge=0) for y, x in ((128, 26), (156, 20))) + star(96, 142, 62, OR, -6, True) + strip(76, 120, 92, 126, 4, BR, edge=0) + arrow(curve((158, 176), (210, 208), (270, 196), (306, 148)), 12, WHITE)
A["muddle"] = mat(168) + G(tank(PK, look=(0, 0)), 232, 204, 1.25, 6) + spiral(232+1, 109, 10) + spiral(232+17, 111, 10) + steering(84, 112, 58, -30) + arrow(arc(84, 112, 80, -128, -52, 14), 11, WHITE) + arrow(arc(84, 112, 80, 128, 52, 14)[::1], 11, YE)
A["fumble"] = G(cut(ngon(16, 110, 0, 0, ry=26), WHITE) + cut(ngon(16, 82, 0, -4, ry=16), "#d9d6cd", 0, sh=False), 148, 180) + cut([(70, 122), (214, 122), (222, 176), (62, 176)], YE) + cut([(70, 122), (92, 100), (236, 100), (214, 122)], "#ffe98f") + cut([(214, 122), (236, 100), (244, 154), (222, 176)], dark(YE, .2)) + cut([(84, 122), (92, 142), (102, 126), (114, 158), (126, 124)], "#ffe98f", 0, sh=False) + wand(148, 84, -32, 100) + "".join(strip(*p, 7, WHITE, edge=0) for p in ((112, 84, 104, 64), (136, 58, 126, 38), (166, 40, 158, 20))) + star(288, 64, 13, OR, 10) + star(306, 104, 9, OR, 30)
A["puff"] = mat(186) + flat(ngon(12, 62, 178, 200, ry=9), BR, .3) + cut(ngon(16, 76, 172, 120, ry=62), PK, 2.6) + flat([(172+math.cos(t)*74, 120+math.sin(t)*60) for t in [i*math.pi/12 for i in range(13)]], dark(PK, .14)) + flat([(114, 110), (126, 84), (138, 78), (126, 112)], WHITE, .6) + "".join(cut(ngon(8, 9, 128+i*22, 164), "#8b949a", 1.2) for i in range(5)) + G(wizard(PK, scared=True, look=(.2, .4)), 168, 62, .8) + wand(226, 100, -10, 40, PK) + cut([(97, 124), (78, 112), (78, 138)], PK, 1.8) + "".join(strip(*p, 7, WHITE, edge=0) for p in ((36, 66, 58, 76), (28, 112, 52, 112), (304, 60, 284, 72), (314, 112, 290, 112)))
A["kick"] = mat(172) + G(tank(PK, look=(.6, 0)), 218, 204, 1.35) + G(cut(rect(-58, -38, 116, 76), WHITE, 2.4) + writing("KICK", -42, -28, 24, RED, 6) + writing("ME", -20, 5, 24, RED, 6) + flat(rect(-16, -46, 32, 14), TAPE), 122, 120, 1.05, -8) + "".join(strip(*p, 7, LEM, edge=1) for p in ((44, 66, 26, 48), (78, 56, 70, 32), (36, 106, 12, 104)))
A["dice"] = die(112, 112, 58, (5, 2, 3), -14) + die(228, 126, 48, (1, 5, 6), 16) + star(196, 38, 20, OR, 12) + star(290, 52, 12, OR, 30) + star(38, 176, 9, OR, 0) + "".join(ribbon(arc(x, y, 66, a, a+44, 8), 6, WHITE, edge=0) for x, y, a in ((112, 108, 190), (232, 126, -30)))
A["shotgun"] = cut([(-10, 132), (62, 120), (62, 172), (-10, 190)], OR) + cut(rect(56, 112, 14, 66, 3), LEM, 1.8) + cut([(68, 122), (92, 104), (134, 92), (140, 104), (112, 118), (150, 116), (152, 130), (114, 134), (148, 144), (144, 156), (108, 152), (128, 168), (120, 176), (92, 172), (68, 168)], SKIN) + "".join(star(160+math.cos(math.radians(a))*r, 128+math.sin(math.radians(a))*r, q, OR, a*3) for a, r, q in ((-52, 78, 15), (-34, 122, 17), (-26, 60, 13), (-10, 98, 18), (-6, 150, 14), (12, 64, 14), (18, 128, 17), (36, 90, 15), (-46, 126, 11), (34, 142, 11)))
A["rocks"] = "".join(flat([(x, -6), (x+20, -6), (x+d+66, 222), (x+d-46, 222)], LEM, .28) for x, d in ((40, 40), (276, -40))) + cut([(-10, 186), (346, 186), (346, 226), (-10, 226)], "#a56c3a") + guitar(128, 152, 1.1, -24) + ball(168, 98, 62, 4) + shades(172, 82, 1.15, -4) + ribbon(curve((150, 118), (162, 132), (182, 132), (196, 114)), 6, BR, edge=0) + G(cut([(-20, 10), (-28, -16), (-14, -6), (-10, -30), (2, -10), (12, -32), (16, -8), (30, -18), (22, 10)], PK), 168, 42, 1.1) + note(50, 84, 1.1, -10) + note(282, 74, 1.2, 10)
# parts
A["pan"] = f'<ellipse cx="168" cy="136" rx="122" ry="52" fill="none" stroke="{WHITE}" stroke-width="5" stroke-dasharray="12 12" opacity=".8"/>' + part(k=1.25, x=156, y=200) + pan(266, 118, 1.05, 68) + burst(262, 78, 20, seed=5, n=8) + bolt(312, 42, 17, BL, 146+180, 2.2)
A["jumpy"] = mat(190, "#9a6a43") + "".join(ribbon([(x+(17 if i % 2 else -17), 134+i*7) for i in range(9)], 8, "#5b666c", edge=1.6) for x in (124, 208)) + G(tank(OR), 164, 136, .98, -5) + "".join(strip(*p, 7, WHITE, edge=0) for p in ((46, 176, 46, 140), (68, 188, 68, 160), (274, 188, 274, 160), (296, 176, 296, 140)))
A["gnome"] = cut([(-10, 186), (80, 178), (200, 184), (346, 176), (346, 226), (-10, 226)], "#58b13f") + gnome(146, 188, 1.75) + "".join(G(strip(0, 0, 0, -20, 3, "#3f7a24", edge=0) + cut(ngon(6, 9, 0, -24), c, 1.2) + flat(ngon(6, 3.5, 0, -24), LEM), x, y) for x, y, c in ((44, 196, PK), (72, 206, WHITE), (246, 204, PK), (298, 196, WHITE))) + bolt(292, 74, 18, OR, -24, 2.2)
A["bubble"] = part(k=1.2, x=154, y=186) + bubble(160, 112, 98) + bolt(292, 60, 19, BL, 150, 2.2) + bubble(40, 48, 20) + bubble(294, 172, 24) + bubble(62, 178, 12)
A["lap"] = cut([(-10, 176), (346, 176), (346, 226), (-10, 226)], "#5a5962") + "".join(cut(rect(x, 196, 34, 7), WHITE, 0, sh=False) for x in (10, 82, 154, 226, 298)) + "".join(strip(4, y, x, y, 7, WHITE, edge=0) for y, x in ((96, 66), (122, 48), (148, 60))) + checks(214, 90, 1.25, 12) + G(tank(OR), 164, 196, 1.22, -5)
A["chair"] = cut(ngon(16, 34, 292, 44), LEM) + chair(152, 206, 1.6) + G(tank(OR, look=(.3, .3)), 154, 150, 1.02, -4) + G(cut([(-16, -20), (16, -20), (12, 20), (-12, 20)], "#ffa62c") + strip(4, -20, 14, -42, 4, RED, edge=1) + cut(ngon(9, 9, -14, -20), "#7bdc4a", 1.2), 276, 178, 1.05)
A["vanish"] = fade(G(tank(OR), 168, 202, 1.45), .2) + dashes([(90, 198), (80, 184), (92, 144), (132, 134), (140, 84), (124, 76), (150, 64), (164, 20), (186, 12), (192, 60), (212, 72), (196, 86), (200, 134), (228, 144), (248, 166), (250, 186), (240, 200), (90, 198)], WHITE, w=5, gap=16) + eye(170, 92, 9) + eye(188, 92, 9) + smoke(62, 176, .85, WHITE) + smoke(274, 186, .8, WHITE) + G(cut(starp(4, 14, 4, 0, 0), LEM, 1), 60, 62) + G(cut(starp(4, 18, 5, 0, 0), LEM, 1), 276, 70) + G(cut(starp(4, 10, 3, 0, 0), LEM, 1), 300, 116)
# house rules
def cup(x, y, k=1, a=0, face=True): return G(cut(ngon(14, 44, 0, 34, ry=9), WHITE) + cut(pts(arc(30, 6, 17, 0, 360, 14)[:-1]) + pts(arc(30, 6, 10, 0, 360, 10)[:-1][::-1]), WHITE) + cut([(-32, -18), (32, -18), (24, 26), (12, 34), (-12, 34), (-24, 26)], WHITE) + cut(ngon(12, 31, 0, -18, ry=7), "#5d3a20", 1.4) + (eye(-10, 4, 9, 0) + eye(10, 4, 9, 0) + flat(ngon(8, 4, 0, 19), BR) if face else ""), x, y, k, a)
A["espresso"] = "".join(cup(x, y, k, a) + "".join(ribbon(curve((x+d, y-28*k), (x+d-10, y-42*k), (x+d+10, y-52*k), (x+d, y-68*k)), 6, WHITE, edge=0) for d in (-10, 10)) for x, y, k, a in ((62, 142, 1.05, -8), (276, 142, 1.05, 8), (168, 136, 1.35, 0))) + "".join(ribbon([(x+(5 if i % 2 else -5), y+i*8) for i in range(5)], 5, LEM, edge=1) for x, y in ((112, 40), (224, 40)))
A["glass"] = mat(170) + G(tank("#f4eedd", scared=True, look=(-.2, 0), hatc="#f4eedd"), 150, 204, 1.42, -3) + "".join(strip(a, b, c, d, 2.2, "#b9ab8d", edge=0, sh=False) for a, b, c, d in ((94, 154, 126, 190), (140, 150, 160, 190), (178, 150, 206, 186), (140, 88, 166, 74))) + "".join(G(cut([(-13, -9), (10, -12), (14, 7), (-9, 11)], "#f4eedd", 1.4), x, y, k, a) for x, y, k, a in ((274, 150, 1.1, 20), (296, 108, .9, 60), (268, 84, .7, 100), (304, 186, 1, 10))) + bolt(306, 50, 14, BL, 150, 2.4)
A["spin"] = cut(rect(52, -14, 232, 260, 12), "#dfe6ea") + flat(rect(52, 22, 232, 4), SD) + cut(ngon(10, 9, 80, 8), RED, 1.4) + cut(ngon(10, 9, 106, 8), BL, 1.4) + cut(rect(196, 0, 66, 15, 3), "#26170f", 1.2) + cut(ngon(24, 92, 168, 122), SD, 2.6) + cut(ngon(24, 78, 168, 122), "#2c86a0", 1.6, sh=False) + "".join(ribbon(arc(168, 122, r, b, b+110, 18), 7, "#bfe6f2", edge=0, sh=False) for r, b in ((66, 20), (66, 200), (44, 110), (44, 290), (22, 40))) + G(tank(OR, scared=True), 146, 116, .56, -38) + G(tank(PK, scared=True), 196, 142, .52, 142)
A["quake"] = cut([(-10, 132), (110, 118), (156, 96), (204, 120), (346, 130), (346, 158), (210, 148), (158, 124), (112, 146), (-10, 160)], "#a56c3a") + G(strip(0, 0, 0, 90, 9, "#e3c08a") + cut([(-26, -20), (26, -20), (18, 6), (-18, 6)], YE) + "".join(strip(q, -17, q*.8, 2, 2.4, "#c98f4c", edge=0, sh=False) for q in (-16, -6, 4, 14)), 158, 156, 1.05, 4) + "".join(strip(*p, 7, LEM, edge=1) for p in ((112, 172, 92, 184), (206, 172, 226, 184), (114, 196, 98, 212), (204, 196, 220, 212))) + G(tank(OR, scared=True, look=(0, .5)), 76, 104, .68, -14) + G(tank(BL, scared=True, look=(0, .5)), 252, 104, .68, 14)
A["hide"] = mat(166) + G(tank(PK, look=(-.5, 0)), 252, 200, .98) + G(cone_hat(OR, 40, 66), 96, 92, 1, -6) + "".join(cut(ngon(9, r, x, y, x), c, 2) for x, y, r, c in ((46, 172, 36, "#4c9e36"), (142, 172, 36, "#4c9e36"), (70, 128, 36, "#58b13f"), (122, 130, 36, "#58b13f"), (96, 178, 42, "#6cc24f"))) + eye(86, 132, 11, .5) + eye(112, 132, 11, .5) + "".join(cut(ngon(5, 5, x, y), PK, .9) for x, y in ((48, 160), (146, 162), (100, 190))) + writing("?", 300, 34, 36, WHITE, 8) + writing("?", 206, 52, 26, WHITE, 6)
A["star"] = flat(rect(-5, -5, 350, 230), "#1d2140") + mat(176) + "".join(star(x, y, r, LEM, a) + strip(x+r*.7, y-r*1.1, x+r*1.9, y-r*2.9, r*.4, "#fff3b0", edge=0) for x, y, r, a in ((56, 66, 17, 10), (118, 40, 12, 30), (286, 96, 14, 20))) + G(tank(OR, wands=(-62,), look=(.4, -.5)), 146, 206, 1.12) + star(208, 72, 44, LEM, 10, True) + "".join(strip(*p, 6, LEM, edge=1) for p in ((262, 44, 276, 36), (150, 58, 138, 52), (222, 16, 226, 4)))
A["grab"] = magnet(112, 60, .95, -20) + G(_pencil, 224, 58, .55, -62) + G(cone_hat(PK, 32, 50), 170, 66, 1, 6) + cut([(86, 78), (102, 66), (118, 78), (136, 66), (154, 78), (172, 66), (190, 78), (208, 66), (224, 78), (242, 68), (250, 210), (78, 210)], "#d6a570") + flat([(206, 70), (224, 78), (242, 68), (250, 210), (214, 210)], KR, .7) + writing("?", 143, 100, 82, WHITE, 16) + star(48, 118, 15, OR, 10) + star(292, 130, 18, OR, -10) + star(42, 184, 9, OR)
# fusions
F("stutter", "rapid", cut([(54, 50), (110, 24), (168, 40), (226, 24), (282, 50), (262, 112), (218, 146), (118, 146), (74, 112)], RED) + cut([(80, 58), (168, 66), (256, 58), (238, 104), (208, 124), (128, 124), (98, 104)], "#4a0f1c", 1.2) + cut([(92, 60), (244, 60), (236, 78), (100, 78)], WHITE, 1) + ribbon(curve((150, 106), (140, 150), (220, 150), (196, 176)) + curve((196, 176), (170, 206), (120, 190), (146, 164))[1:] + curve((146, 164), (170, 140), (232, 160), (242, 204))[1:], 25, "#ff8fa6") + "".join(star(x, y, 11, OR, x) for x, y in ((30, 150), (52, 178), (84, 194), (276, 150), (298, 178), (308, 122))))
F("second", "wiggle", cloud(172, 58, 1.55) + G(ribbon([(math.cos(i*.5)*i*1.25, math.sin(i*.5)*i*.9) for i in range(34)], 5, BR, edge=0, sh=False), 170, 48) + "".join(cut(ngon(9, r, x, y), WHITE, 1.6) for x, y, r in ((168, 112, 9), (166, 128, 6))) + star(166, 172, 42, OR, 0, True) + "".join(cloud(x, y, .72) + s for x, y, s in ((46, 128, writing("?", 38, 108, 34, RED, 7)), (292, 128, writing("?", 284, 108, 34, BL, 7)))))
F("muddle", "frost", cut([(76, 40), (106, 22), (270, 22), (240, 40)], "#e6f7fc") + cut([(240, 40), (270, 22), (270, 170), (240, 190)], "#7fc4dc") + cut(rect(76, 40, 164, 150), "#a9dff0") + G("".join(cut(ngon(9, r, x, y), "#ff9fb4", 1.2) for x, y, r in ((-34, 6, 20), (-22, -18, 21), (6, -26, 22), (32, -10, 21), (36, 14, 18), (0, 12, 24), (-16, 22, 17), (20, 24, 16))) + "".join(ribbon(curve(*p), 4, "#d8607c", edge=0, sh=False) for p in (((-40, 0), (-24, -10), (-20, 10), (-4, 0)), ((-10, -30), (-4, -14), (14, -22), (12, -6)), ((8, 16), (20, 4), (30, 18), (44, 8)))) + eye(-12, 4, 10, .3) + eye(14, 4, 10, -.3), 158, 114, 1.12) + flat([(88, 170), (108, 52), (122, 52), (100, 176)], WHITE, .55) + G(_flake, 38, 72, .34) + G(_flake, 302, 100, .4))
def mask(x, y, k=1): return G(cut([(-22, -8), (24, -8), (26, 2), (18, 9), (8, 7), (2, 2), (-6, 8), (-18, 8), (-24, 0)], "#26170f", 1.2) + eye(-9, 0, 5) + eye(11, 0, 5), x, y, k)
F("fumble", "hat", mat(168) + G(tank("#5a5962"), 104, 204, 1.25) + mask(111, 109, 1.12) + strip(140, 120, 214, 62, 9, "#8b5a34") + G(cone_hat(PK, 32, 52), 226, 58, 1, 14) + "".join(ribbon(arc(228, 60, r, 40, 90, 8), 6, WHITE, edge=0) for r in (40, 54)) + G(tank(PK, scared=True, look=(-.4, -.5), hats=0), 266, 204, .98, flip=True))
F("puff", "quill", cut(rect(18, 34, 104, 150, 3), WHITE) + "".join(flat(rect(56, y, 50, 5), SD) + strip(30, y+1, 37, y+9, 5, GR, edge=0, sh=False) + strip(36, y+9, 49, y-7, 5, GR, edge=0, sh=False) for y in (58, 88, 118, 148)) + burst(222, 116, 98, (PK, "#ffb3cf", WHITE), seed=7, n=13) + G(tank(PK, scared=True, look=(-.3, 0)), 226, 146, .72, 10) + G(cut([(0, 0), (-12, -20), (-10, -92), (0, -116), (14, -90), (12, -20)], "#f4dfb2") + strip(0, 14, 1, -100, 3, BR, edge=0), 146, 164, .95, 62) + "".join(G(cut([(-9, -5), (8, -8), (10, 6), (-6, 8)], PK, 1.2), x, y, 1, a) for x, y, a in ((312, 40, 20), (318, 184, 50), (160, 26, 80))))
F("kick", "ram", mat(182) + burst(176, 120, 58, seed=11) + boot(92, 120, 1.3, -16) + "".join(G(cut([(-7, 6), (22, 0), (-7, -6)], ST, 1.4), x, y, 1.3, a) for x, y, a in ((174, 118, -10), (176, 140, 6))) + G(tank(PK, scared=True, look=(-.5, .2)), 254, 128, .8, 26) + G(cut(rect(-24, -16, 48, 32), WHITE, 1.6) + writing("ME", -16, -8, 16, RED, 4), 222, 162, 1, 18) + "".join(strip(*p, 6, WHITE, edge=0) for p in ((226, 34, 212, 48), (250, 20, 240, 36))))
F("dice", "twin", die(90, 122, 54, (6, 5, 6), -12) + die(196, 144, 46, (1, 1, 1), 14) + burst(84, 40, 36, seed=4) + star(84, 40, 17, OR, 8) + star(140, 50, 26, OR, -10, True) + smoke(284, 88, .62, "#cfc9ba") + star(284, 84, 8, "#8b949a", 20) + "".join(strip(x, 118, x, 136, 5, WHITE, edge=0) for x in (270, 286, 302)))
def leaf(x, y, a, c, k=1): return G(cut([(-16, 0), (-6, -9), (8, -7), (17, 0), (8, 7), (-6, 9)], c, 1.4) + strip(-22, 0, 12, 0, 2, dark(c, .3), edge=0, sh=False), x, y, k, a)
F("shotgun", "shove", "".join(ribbon(curve((160, y), (210, y-20), (250, y+20), (340, y-8)), 7, WHITE, edge=0) for y in (62, 112, 164)) + G(cut([(-50, -24), (10, -30), (30, -14), (30, 18), (10, 32), (-50, 28)], RED) + cut([(28, -11), (100, -18), (106, 20), (28, 13)], DK) + cut(pts(arc(-18, -28, 22, 180, 360, 10) + arc(-18, -28, 13, 360, 180, 10)), DK) + cut(ngon(10, 17, -18, 2), "#8b949a") + "".join(strip(-18, 2, -18+math.cos(t)*14, 2+math.sin(t)*14, 3, DK, edge=0, sh=False) for t in (0, 1.05, 2.1, 3.14, 4.2, 5.24)), 62, 120, 1.05, -4) + "".join(leaf(*q) for q in ((206, 50, 20, AMB, 1.1), (246, 96, -30, "#6cc24f", 1.2), (300, 60, 50, RED, 1), (214, 158, -14, "#6cc24f", 1), (300, 150, 24, AMB, 1.2))) + star(232, 128, 13, OR, 10) + star(268, 36, 13, OR, 30) + star(268, 178, 14, OR, 20) + star(312, 106, 12, OR))
F("rocks", "echo", cut([(-10, 180), (346, 180), (346, 226), (-10, 226)], "#a56c3a") + "".join(flat([(x, -6), (x+18, -6), (x+d+46, 184), (x+d-30, 184)], LEM, .3) for x, d in ((90, 20), (230, -20))) + "".join(ball(x, y, r, i) + shades(x+2, y-6, r/48) + ribbon(curve((x-r*.3, y+r*.35), (x-r*.1, y+r*.55), (x+r*.2, y+r*.55), (x+r*.38, y+r*.3)), 4, BR, edge=0) for i, (x, y, r) in enumerate(((92, 140, 38), (246, 140, 38), (168, 124, 52)))) + "".join(cut([(a, -10), (b, -10), (c, 60), (a+d*.3, 130), (c-(c-a)*.4, 226), (a, 226)], "#c4202f") + "".join(strip(a+(b-a)*q, -6, a+(c-a)*q*.7, 214, 4, "#8f1220", edge=0, sh=False) for q in (.35, .7)) for a, b, c, d in ((-14, 74, 44, 60), (350, 262, 292, -60))) + note(128, 40, .9, -8) + note(212, 44, .9, 10))
def chef(x, y, k=1, a=0): return G("".join(cut(ngon(9, r, p, q), WHITE, 1.6) for p, q, r in ((-20, -30, 17), (20, -30, 17), (0, -40, 21))) + cut([(-22, -22), (22, -22), (20, 4), (-20, 4)], WHITE, 1.6), x, y, k, a)
F("pan", "plate", f'<ellipse cx="168" cy="132" rx="118" ry="56" fill="none" stroke="{WHITE}" stroke-width="5" stroke-dasharray="12 12" opacity=".7"/>' + pan(168, 46, .8, -160) + G(tank(OR, ("plate",), hats=0), 164, 206, 1.18) + chef(165, 104, 1.05, -4) + pan(62, 132, .95, 110) + pan(276, 132, .95, 66) + bolt(306, 60, 15, BL, 320, 2) + burst(274, 92, 16, seed=5, n=8))
F("jumpy", "vanish", smoke(168, 138, 2.0) + smoke(96, 176, 1.1, "#bdb6d3") + smoke(250, 172, 1.1, "#bdb6d3") + eye(152, 112, 12) + eye(182, 112, 12) + G(cone_hat(OR, 36, 60), 164, 56, 1, -14) + "".join(ribbon([(x+(11 if i % 2 else -11), 6+y+i*5) for i in range(8)], 6, ST, edge=1.4) for x, y in ((40, 34), (300, 30))) + G(cut(ngon(12, 17), DK) + strip(4, -14, 12, -28, 4, TAPE, edge=1) + star(14, -32, 9, RED), 284, 194) + "".join(strip(*p, 6, WHITE, edge=0) for p in ((40, 92, 40, 110), (300, 88, 300, 104))))
F("gnome", "shrub", cut([(-10, 188), (346, 184), (346, 226), (-10, 226)], "#58b13f") + ribbon(curve((-6, 20), (90, 66), (240, 66), (342, 20)), 4, BR, edge=0) + "".join(cut([(x-12, y), (x+12, y), (x, y+24)], c, 1.4) for x, y, c in ((34, 35, RED), (80, 48, YE), (126, 54, BL), (172, 55, PK), (218, 53, GR), (264, 46, RED), (308, 32, YE))) + "".join(cut(ngon(9, r, x, y), "#4c9e36") for x, y, r in ((18, 176, 30), (320, 174, 32))) + gnome(82, 194, 1.08, BL, wands=False) + gnome(254, 194, 1.08, PK, wands=False) + gnome(168, 200, 1.28) + heart(122, 108, .4, PK) + heart(218, 104, .4, PK))
F("bubble", "popper", star(154, 112, 88, OR, -6) + shades(152, 88, 1.35, -4) + G(cut(ngon(14, 30), "#ff8fb8") + flat([(-16, -8), (-6, -18), (0, -14), (-12, -2)], WHITE, .7), 172, 134) + G(strip(0, 0, 0, 60, 10, DK) + cut(ngon(10, 17, 0, -8), ST) + "".join(strip(-13, q, 13, q, 2, "#5b666c", edge=0, sh=False) for q in (-14, -6, 2)), 254, 116, 1.15, 24) + confetti(60, 60, 44, 44, 10, 7) + confetti(288, 60, 36, 36, 9, 3) + bubble(42, 160, 20) + bubble(296, 178, 15) + bubble(88, 192, 11))
F("lap", "wheels", cut([(-10, 178), (346, 178), (346, 226), (-10, 226)], "#5a5962") + "".join(cut(rect(x, 202, 34, 6), WHITE, 0, sh=False) for x in (30, 110, 190, 270)) + "".join(strip(4, y, x, y, 7, WHITE, edge=0) for y, x in ((82, 60), (110, 40), (138, 56))) + G(cut([(-22, 24), (-30, 0), (-12, -18), (12, -18), (30, 0), (22, 24)], "#d6a570") + cut([(-12, -18), (-16, -32), (0, -27), (16, -32), (12, -18)], "#d6a570", 1.6) + star(0, 4, 13, LEM), 100, 98, 1.05, -12) + G(tank(OR, ("wheels",)), 186, 200, 1.2, -7) + mask(188, 90, 1.05) + star(72, 54, 9, LEM) + star(44, 162, 9, LEM, 20))
F("chair", "charge", cut(ngon(16, 26, 36, 40), LEM) + mat(188, "#e3c08a") + strip(104, 206, 126, 30, 6, "#8b5a34") + cut([(40, 58), (70, 26), (128, 10), (186, 36), (208, 72), (124, 58)], RED) + flat([(70, 26), (128, 10), (124, 58), (82, 58)], WHITE) + flat([(128, 10), (186, 36), (170, 66), (124, 58)], WHITE, .0) + chair(124, 208, 1.2) + G(tank(OR, look=(.5, 0), wands=()), 124, 166, .78, -3) + strip(140, 118, 236, 100, 8, "#8b5a34") + star(242, 98, 13, LEM, 8) + cut(pts(ngon(20, 40, 288, 88)) + pts(ngon(20, 32, 288, 88)[::-1]), RED, 1.4) + "".join(strip(*p, 5, RED, edge=0) for p in ((288, 38, 288, 66), (288, 110, 288, 138), (238, 88, 266, 88), (310, 88, 334, 88))) + G(tank(PK), 288, 110, .4))
F("vanish", "decoy", mat(172) + fade(G(tank(OR), 262, 202, 1.0), .28) + dashes([(208, 180), (222, 162), (236, 158), (238, 124), (228, 120), (258, 78), (282, 112), (292, 122), (288, 156), (308, 162), (318, 182), (308, 200), (212, 200), (208, 180)], WHITE, w=4, gap=15) + eye(264, 128, 6) + eye(276, 128, 6) + G(strip(-6, -70, -52, -2, 10, dark(KR)) + tank(KL, hatc=KR, look=(0, 0)), 104, 204, 1.3, -3) + flat(rect(88, 148, 34, 9), TAPE) + smoke(192, 60, .5) + "".join(cut(starp(4, r, r*.3, x, y), LEM, 1) for x, y, r in ((40, 50, 16), (182, 118, 12), (308, 58, 14))))
# treasures of the solo adventure: one thing in the middle, large, because they are shown small
def ringp(x, y, R, r, n=22, ry=None): return pts(ngon(n, R, x, y, ry=ry)) + pts(ngon(n, r, x, y, ry=ry and ry*r/R)[::-1])
def shine(x, y, r, k=.5): return flat([(x-r*.62, y-r*.1), (x-r*.1, y-r*.62), (x+r*.12, y-r*.5), (x-r*.5, y+r*.12)], WHITE, k)
def spark(x, y, r): return cut(starp(4, r, r*.3, x, y), WHITE, 1)
def T(i, s): A["find_"+i] = s
T("glasses", strip(18, 72, 62, 108, 11, "#8b2f3c") + strip(318, 72, 274, 108, 11, "#8b2f3c") + "".join(flat(ngon(20, 52, x, 116), "#d8f2f7", .8) + shine(x, 116, 48, .9) + cut(ringp(x, 116, 62, 47), RED) for x in (98, 238)) + ribbon(arc(168, 112, 18, 200, 340, 10), 11, RED) + spark(290, 40, 20) + spark(48, 40, 13))
T("coin", cut(ngon(24, 88, 176, 116), "#b87a14") + cut(ngon(24, 88, 164, 106), "#ffc94a") + cut(ringp(164, 106, 78, 71, 24), "#e09a24", 0, sh=False) + G(wizard("#e8a52c", look=(-.4, 0)), 134, 140, 1.5, flip=True) + G(wizard("#e8a52c"), 194, 140, 1.5) + spark(272, 40, 22) + spark(64, 176, 15))
T("cat", ribbon(curve((232, 176), (300, 176), (300, 110), (268, 92)), 17, KR) + cut([(108, 200), (112, 130), (142, 104), (200, 104), (230, 140), (236, 200)], KL) + cut([(94, 34), (122, 50), (170, 50), (200, 30), (206, 88), (184, 122), (110, 122), (88, 88)], KL) + flat([(100, 46), (116, 54), (100, 70)], PK) + flat([(194, 43), (195, 70), (178, 54)], PK) + eye(124, 80, 13, .2) + eye(168, 80, 13, .2) + flat([(140, 95), (154, 95), (147, 103)], PK) + "".join(strip(*p, 3, BR, edge=0, sh=False) for p in ((147, 103, 138, 110), (147, 103, 156, 110), (66, 90, 104, 94), (66, 108, 104, 102), (228, 88, 190, 94), (228, 106, 190, 102))) + heart(170, 160, .85, RED))
T("carbon", G(cut(rect(-62, -78, 124, 156), WHITE) + "".join(flat(rect(-46, y, w, 6), SD) for y, w in ((36, 92), (52, 70))) + star(0, -20, 40, "#8b949a"), 222, 114, 1, 12) + G(cut(rect(-62, -78, 124, 156), "#2b3a78") + flat([(-62, -78), (20, -78), (-62, 30)], "#41539e") + cut([(62, 78), (24, 78), (62, 40)], "#5c6fbe", 1.4), 168, 108, 1, 2) + G(cut(rect(-62, -78, 124, 156), WHITE) + "".join(flat(rect(-46, y, w, 6), SD) for y, w in ((36, 92), (52, 70))) + star(0, -20, 40, OR), 112, 106, 1, -9))
T("cauldron", "".join(flame(x, 206, k) for x, k in ((112, .8), (168, 1), (224, .8))) + cut(ngon(11, 13, 122, 34), GR) + cut(ngon(11, 9, 206, 24), GR) + cut(ngon(11, 7, 160, 14), GR, 1.6) + ribbon(curve((78, 96), (52, 100), (52, 130), (84, 134)), 11, DK) + ribbon(curve((258, 96), (284, 100), (284, 130), (252, 134)), 11, DK) + cut([(82, 76), (254, 76), (266, 128), (232, 178), (104, 178), (70, 128)], "#45444c") + cut(ngon(20, 98, 168, 74, ry=25), "#5a5962") + cut(ngon(18, 82, 168, 73, ry=17), GR, 1, sh=False) + "".join(cut(ngon(9, r, x, y), lite(GR, .4), 1.2) for x, y, r in ((130, 70, 13), (184, 66, 17), (214, 76, 9))) + star(168, 132, 24, LEM))
T("glue", cut([(120, 74), (216, 74), (226, 200), (110, 200)], WHITE) + flat([(182, 74), (216, 74), (226, 200), (190, 200)], "#d9d6cd") + cut(rect(114, 104, 108, 68), BL) + star(168, 138, 27, OR, 0, True) + cut([(136, 50), (200, 50), (210, 76), (126, 76)], RED) + cut([(150, 50), (160, 14), (176, 14), (186, 50)], RED) + ribbon(curve((36, 70), (66, 36), (96, 60), (92, 104)), 15, OR) + bolt(48, 160, 17, PK, 160, 2.4) + bolt(292, 80, 19, OR, -30, 2.6) + burst(248, 118, 16, (WHITE, LEM), 8))
T("teapot", ribbon(curve((92, 86), (36, 78), (36, 160), (100, 154)), 17, "#2c86a0") + cut([(226, 128), (262, 104), (278, 62), (300, 60), (296, 110), (266, 154), (224, 168)], BL) + cut([(94, 80), (230, 80), (250, 128), (224, 186), (102, 186), (76, 128)], BL) + flat([(196, 80), (230, 80), (250, 128), (224, 186), (186, 186), (212, 128)], dark(BL, .2)) + cut([(100, 80), (128, 54), (198, 54), (226, 80)], lite(BL, .2)) + cut(ngon(9, 14, 163, 42), YE) + heart(160, 132, 1.0, RED) + "".join(ribbon(curve((x, 52), (x-10, 38), (x+10, 26), (x, 8)), 7, WHITE, edge=0) for x in (278, 302)))
T("loaf", sandwich(168, 112, 2.0, -6) + spark(294, 44, 18) + spark(44, 50, 13))
T("clock", "".join(strip(x, 150, x, 204, 4, BR, edge=0) + cut([(x-8, 188), (x+8, 188), (x+11, 214), (x-11, 214)], "#4c9e36", 1.6) for x in (134, 202)) + cut([(96, 84), (240, 84), (240, 176), (96, 176)], "#a56c3a") + cut([(168, 8), (270, 84), (250, 100), (168, 42), (86, 100), (66, 84)], "#6b4123") + cut(ngon(16, 38, 168, 134), WHITE) + strip(168, 134, 168, 108, 6, BR, edge=0, sh=False) + strip(168, 134, 188, 144, 6, BR, edge=0, sh=False) + cut(rect(146, 52, 44, 36, 4), "#26170f", 1.4) + ribbon([(182, 76), (208, 66), (222, 80), (246, 62)], 6, ST) + cut([(238, 44), (258, 32), (282, 40), (300, 52), (280, 62), (262, 74), (240, 66)], YE) + eye(272, 49, 6) + cut([(290, 44), (314, 52), (290, 60)], RED, 1.4))
T("domino", burst(168, 108, 104, seed=9, n=13) + cut([(52, 78), (108, 66), (168, 84), (228, 66), (284, 78), (292, 116), (264, 152), (212, 152), (168, 120), (124, 152), (72, 152), (44, 116)], "#26170f") + "".join(cut([(x-32, 108), (x-10, 92), (x+22, 96), (x+32, 112), (x+8, 128), (x-20, 126)], WHITE, 1) + flat(ngon(9, 10, x+3, 110), "#26170f") for x in (112, 224)))
T("metronome", cut([(134, 24), (202, 24), (242, 190), (94, 190)], "#a56c3a") + flat([(180, 24), (202, 24), (242, 190), (204, 190)], "#7d4d26") + cut([(144, 44), (192, 44), (214, 150), (122, 150)], "#f4dfb2") + "".join(strip(168-w, y, 168+w, y, 4, BR, edge=0, sh=False) for y, w in ((62, 9), (82, 13), (102, 9), (122, 15))) + cut(rect(84, 184, 168, 20, 4), "#7d4d26") + strip(166, 156, 236, 34, 8, ST) + G(cut([(-17, -13), (17, -13), (12, 13), (-12, 13)], RED), 214, 72, 1.1, 30) + "".join(ribbon(arc(166, 156, 132, a, a+14, 6), 7, WHITE, edge=0) for a in (-46, -128)) + star(168, 172, 12, LEM))
T("watch", ribbon(curve((168, 34), (210, -8), (270, 30), (326, 14)), 8, "#d99a24") + cut(ringp(168, 30, 17, 9, 14), "#d99a24") + cut(rect(156, 38, 24, 18), "#e0a12c") + cut(ngon(24, 76, 168, 126), "#ffc94a") + cut(ngon(24, 61, 168, 126), WHITE, 1.4, sh=False) + "".join(strip(168+math.cos(a)*47, 126+math.sin(a)*47, 168+math.cos(a)*56, 126+math.sin(a)*56, 6, BR, edge=0, sh=False) for a in [i*math.pi/6 for i in range(12)]) + G(cut([(-30, 16), (-34, 6), (20, 6), (26, -14), (36, -14), (36, 4), (28, 16)], "#7bdc4a", 1.6) + cut(ngon(11, 20, -8, -6), "#d6803a", 1.8) + spiral(-8, -6, 14) + eye(32, -15, 5), 168, 126, 1.0))
T("board", "".join(cut([(-10, y), (346, y), (346, y+48), (-10, y+48)], c) for y, c in ((-6, "#a56c3a"), (168, "#a56c3a"))) + cut([(-10, 46), (346, 46), (346, 166), (-10, 166)], "#26170f", 1.4) + eye(68, 128, 11) + eye(98, 128, 11) + "".join(cut(p, "#a56c3a") for p in ([(-10, 46), (28, 46), (40, 104), (22, 166), (-10, 166)], [(346, 46), (310, 46), (298, 104), (314, 166), (346, 166)])) + G(cut([(-126, -26), (120, -26), (132, -8), (122, 26), (-122, 26), (-132, 4)], "#d99a5c") + "".join(ribbon(curve((-104, y), (-40, y-8), (30, y+8), (106, y)), 3, "#a56c3a", edge=0, sh=False) for y in (-10, 10)) + "".join(cut(ngon(7, 7, x, y), ST, 1) for x, y in ((-108, -14), (-106, 14), (106, -14), (104, 14))), 176, 92, 1, -19) + "".join(strip(*p, 7, LEM, edge=1) for p in ((286, 30, 304, 14), (300, 52, 324, 46), (256, 22, 262, 4))))
T("wasps", cut([(104, 60), (232, 60), (246, 84), (246, 190), (230, 204), (106, 204), (90, 190), (90, 84)], "#cfeaf2") + wasp(136, 162, 1.0, 10) + wasp(200, 116, 1.0, -160) + wasp(196, 176, .8, 0) + flat([(104, 88), (120, 78), (120, 176), (104, 186)], WHITE, .75) + cut(rect(98, 26, 140, 36, 5), RED) + "".join(strip(x, 31, x, 57, 4, dark(RED, .25), edge=0, sh=False) for x in range(116, 230, 17)) + wasp(284, 74, 1.1, -20) + wasp(48, 108, .9, 200))
T("crown", cut([(56, 62), (104, 108), (124, 32), (168, 94), (212, 32), (232, 108), (280, 62), (262, 188), (74, 188)], YE) + flat([(66, 134), (270, 134), (262, 188), (74, 188)], "#e0a12c") + "".join(cut(ngon(10, 11, x, y), WHITE) for x, y in ((56, 56), (124, 26), (212, 26), (280, 56))) + "".join(cut(ngon(4, r, x, 160), c, 1.6) for x, r, c in ((112, 16, BL), (168, 21, RED), (224, 16, GR))) + G(flat(rect(-26, -9, 52, 18), TAPE, .95), 238, 122, 1, -30))
T("puppet", cut([(120, 216), (124, 110), (106, 84), (120, 36), (168, 18), (222, 34), (242, 78), (232, 112), (212, 120), (214, 216)], "#e25b8f") + "".join(flat([(123, y), (212, y), (212, y+15), (123, y+15)], WHITE, .9) for y in (146, 180)) + cut([(152, 88), (240, 80), (250, 104), (222, 124), (166, 122)], "#7a1f3d") + cut([(174, 100), (228, 94), (222, 112), (184, 116)], "#ff9fb4", 1) + "".join(cut(ngon(12, 19, x, 58), WHITE) + "".join(flat(ngon(6, 3, x+dx, 58+dy), BR) for dx, dy in ((-5, -5), (5, -5), (-5, 5), (5, 5))) for x in (158, 206)) + "".join(ribbon(curve((x, 26), (x+d, 10), (x+d*2, 14), (x+d*2.4, 0)), 6, OR, edge=1.2) for x, d in ((138, -9), (158, -3), (178, 4), (198, 9))))
T("candles", cut([(56, 134), (280, 134), (280, 208), (56, 208)], PK) + cut([(48, 118), (288, 118), (288, 146), (270, 162), (250, 146), (228, 168), (204, 146), (182, 162), (158, 146), (134, 168), (110, 146), (86, 162), (66, 146), (48, 150)], WHITE) + "".join(cut(rect(x-10, 62+d, 20, 60-d), c) + strip(x-10, 84+d, x+10, 74+d, 6, WHITE, edge=0, sh=False) + strip(x-10, 106, x+10, 96, 6, WHITE, edge=0, sh=False) + cut([(x-13, 42+d), (x, 10+d), (x+13, 42+d), (x, 58+d)], AMB) + flat([(x-6, 44+d), (x, 28+d), (x+6, 44+d), (x, 54+d)], LEM) for x, c, d in ((92, BL, 10), (143, RED, 0), (194, "#5fae45", 6), (245, OR, 0))))
T("fingers", G("".join(cut([(x-13, 10), (x-13+l, -h), (x+l, -h-11), (x+13+l, -h), (x+13, 10)], SKIN) for x, h, l in ((-38, 66, -12), (-13, 84, -4), (13, 84, 4), (38, 66, 12))) + cut([(-54, 0), (54, 0), (48, 58), (28, 82), (-28, 82), (-48, 58)], SKIN) + cut([(44, 20), (76, -14), (92, -4), (80, 32), (46, 60)], SKIN), 126, 112, 1.05, 12) + "".join(cut(p, "#9be35f", 1.6) for p in ([(86, 24), (112, 20), (112, 44), (102, 62), (94, 44)], [(128, 10), (158, 14), (152, 40), (144, 74), (136, 40)], [(170, 28), (196, 36), (182, 56), (172, 86), (166, 52)])) + G(cut(rect(-34, -46, 68, 92, 5), WHITE) + cut(rect(-27, -39, 54, 50), BL, 1) + star(0, -14, 19, OR) + flat(rect(-22, 22, 44, 6), SD) + flat(rect(-22, 33, 30, 6), SD), 262, 100, 1.05, 16) + ribbon(curve((190, 70), (208, 92), (218, 70), (232, 86)), 6, "#9be35f", edge=1))
T("curtain", flat(rect(60, 20, 216, 190), "#26170f") + eye(154, 118, 11) + eye(182, 118, 11) + "".join(G(cut([(-6, 0), (118, 0), (104, 60), (56, 118), (44, 150), (58, 206), (-6, 206)], "#d0333f") + "".join(ribbon(curve((x, 6), (x-2, 70), (x*.5, 100), (x*.42, 200)), 5, "#981c2b", edge=0, sh=False) for x in (24, 54, 84)) + cut([(-6, 132), (54, 126), (50, 146), (-6, 154)], "#ffc94a", 1.6), x, 12, 1, 0, f) for x, f in ((44, False), (292, True))) + cut([(34, 6), (302, 6), (302, 34)] + [(302-i*22.3, 34+(16 if i % 2 else 0)) for i in range(1, 12)] + [(34, 34)], "#d0333f") + cut(rect(22, 0, 292, 13, 4), "#ffc94a"))
T("compass", cut(ngon(22, 90, 168, 110), "#b8741c") + cut(ngon(22, 74, 168, 110), "#f4eedd", 1.4, sh=False) + "".join(strip(168+math.cos(a)*56, 110+math.sin(a)*56, 168+math.cos(a)*68, 110+math.sin(a)*68, 7, BR, edge=0, sh=False) for a in [i*math.pi/4 for i in range(8)]) + G(cut([(0, -54), (15, 0), (-15, 0)], RED, 1.6) + cut([(0, 54), (15, 0), (-15, 0)], "#5b666c", 1.6) + cut(ngon(8, 7), YE, 1), 168, 110, 1, 128) + "".join(strip(*p, 4, BR, edge=0, sh=False) for p in ((206, 58, 192, 76), (192, 76, 214, 88), (214, 88, 204, 108))) + arrow(arc(168, 110, 106, -150, -205, 10), 12, WHITE) + arrow(arc(168, 110, 106, 30, -25, 10), 12, WHITE))
T("box", cut([(76, 112), (96, 24), (258, 24), (260, 112)], "#7a4a9a") + flat([(94, 104), (108, 38), (244, 38), (244, 104)], "#cbb2e0") + cut(ngon(12, 30, 168, 114, ry=9), WHITE) + G(cut([(-4, 0), (4, 0), (3, -22), (-3, -22)], SKIN, 1.2) + cut([(-28, -22), (28, -22), (10, -40), (-10, -40)], PK, 1.6) + cut([(-8, -38), (8, -38), (7, -56), (-7, -56)], PK, 1.2) + cut(ngon(9, 10, 0, -66), SKIN, 1.4) + ribbon(curve((-6, -54), (-28, -70), (-16, -88), (0, -88)), 5, SKIN, edge=1) + ribbon(curve((6, -54), (28, -70), (16, -88), (0, -88)), 5, SKIN, edge=1), 168, 116, .98) + cut([(66, 114), (270, 114), (262, 202), (74, 202)], "#8f5bb3") + cut(rect(84, 132, 168, 52, 6), "#ffc94a", 1.4) + star(168, 158, 21, RED) + strip(264, 160, 296, 160, 9, ST) + strip(296, 162, 296, 128, 9, ST) + cut(ngon(9, 11, 296, 122), RED) + note(44, 84, 1.2, -10) + note(302, 62, 1.1, 10))
T("mat", G(cut([(-130, -52), (130, -52), (150, 58), (-150, 58)], "#b57a3e") + "".join(strip(x*1.0, -52, x*1.0, -64, 5, "#e3c08a", edge=0) + strip(x*1.15, 58, x*1.15, 72, 5, "#e3c08a", edge=0) for x in range(-120, 121, 24)) + flat([(-112, -38), (112, -38), (128, 44), (-128, 44)], "#8a5527") + eye(-34, -8, 19, -.1) + eye(34, -8, 19, -.1) + strip(-64, -38, -14, -22, 9, WHITE, edge=0, sh=False) + strip(64, -38, 14, -22, 9, WHITE, edge=0, sh=False) + ribbon(curve((-44, 36), (-20, 14), (20, 14), (44, 36)), 9, WHITE, edge=0, sh=False), 168, 112, 1.02, -4))
T("slippers", "".join(G(cut([(-66, 36), (-70, 0), (-58, -34), (-14, -40), (6, -16), (46, -8), (72, 10), (74, 36)], "#a3a9ad") + flat([(-68, 14), (73, 14), (74, 36), (-66, 36)], "#7f868b") + cut(ngon(12, 27, -34, -34, ry=10), "#4d5358", 1.4) + "".join(flat(ngon(5, r, a, b), "#6d7479") for a, b, r in ((-44, -6, 5), (-14, 4, 4), (32, 6, 5), (-52, 22, 4), (52, 24, 4))) + strip(-10, 14, 4, 0, 3, "#4d5358", edge=0, sh=False) + strip(4, 0, 0, -12, 3, "#4d5358", edge=0, sh=False) + "".join(cut(ngon(9, 13, a, b), PK, 1.6) for a, b in ((22, -22), (42, -18), (32, -34))), x, y, 1.18, a) for x, y, a in ((206, 78, -4), (134, 146, 4))))
T("jar", cut(ngon(16, 104, 160, 186, ry=20), "#bfe6f2") + cut(pts(arc(240, 104, 40, 0, 360, 20)[:-1]) + pts(arc(240, 104, 25, 0, 360, 16)[:-1][::-1]), "#a9dff0") + cut([(70, 56), (250, 56), (232, 140), (194, 182), (126, 182), (88, 140)], "#cfeef7") + flat([(80, 92), (240, 92), (230, 138), (192, 176), (128, 176), (90, 138)], "#c8743a", .8) + cut(ngon(20, 90, 160, 56, ry=17), "#e9f8fc", 2) + flat([(98, 80), (116, 80), (128, 150), (114, 140)], WHITE, .8) + "".join(strip(*p, 4, WHITE, edge=0, sh=False) for p in ((222, 74, 200, 98), (200, 98, 214, 116), (214, 116, 196, 140), (200, 98, 184, 100))) + spark(56, 36, 20) + spark(290, 44, 15))

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    order = {"spell": "split bouncy twin homing boom grow vamp rapid frost boomer bless ghost shove hook echo sticky itch charge trade wiggle hungry steer stutter second muddle fumble puff kick dice shotgun rocks", "part": "plate rear side wheels ram hat rocket mines tiny shrub quill spare magnet owl glue cannon mirror panic popper decoy pan jumpy gnome bubble lap chair vanish", "rule": "ice return rubber slowmo big fog wrap crumble meteor burst lava hole swap recoil brakes snack blood moon wind potato sore fat bumper opposite espresso glass spin quake hide star grab"}
    order["fusion"] = " ".join(i for i in A if i.startswith("fuse_"))
    order["find"] = " ".join(i for i in A if i.startswith("find_"))
    bg = {"find": ("#d9a01c", "#e4b136"), "fusion": ("#5b3a86", "#6a4796"), "spell": ("#2c86a0", "#3594ad"), "part": ("#cf9c62", "#daac76"), "rule": ("#b8404a", "#c44d56")}
    for kind, ids in order.items():
        for i in ids.split():
            base = flat(rect(0, 0, W, H), bg[kind][0]) + rays(bg[kind][1])
            svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="672" height="432"><style>.s{{filter:drop-shadow(1.6px 3px .7px rgba(40,18,6,.42))}}</style>{base}{A[i]}</svg>'
            open(f"{out}/{i}.svg", "w").write(svg)
    print(len(A))
