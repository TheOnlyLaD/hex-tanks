import math,random
random.seed(4)
W,H=2688,1664   # 84 x 52 m, 32 px a metre
def vine(x0,y0,x1,y1,amp):
    o=[];L=math.hypot(x1-x0,y1-y0);n=int(L/8);ux,uy=(x1-x0)/L,(y1-y0)/L
    f=lambda t:(x0+ux*t-uy*amp*math.sin(t/95),y0+uy*t+ux*amp*math.sin(t/95))
    pts=[f(i*L/n) for i in range(n+1)]
    d='M'+' L'.join(f'{a:.0f},{b:.0f}' for a,b in pts)
    o.append(f'<path d="{d}" stroke="#2c1c17" stroke-width="11" fill="none"/><path d="{d}" stroke="#4f7a57" stroke-width="5" fill="none"/>')
    t=40;k=0
    while t<L-40:
        x,y=f(t);s=1 if k%2 else -1
        cx,cy=x-uy*s*34,y+ux*s*34
        # curl
        o.append(f'<path d="M{x:.0f},{y:.0f} q{-uy*s*50+ux*30:.0f},{ux*s*50+uy*30:.0f} {-uy*s*20+ux*52:.0f},{ux*s*20+uy*52:.0f}" stroke="#2c1c17" stroke-width="4" fill="none"/>')
        c=['#a8322a','#2f5597','#c99a2e','#4f7a57'][k%4]
        a=math.degrees(math.atan2(cy-y,cx-x))
        if k%3==2:
            for j in range(5):
                b=j*2*math.pi/5;o.append(f'<circle cx="{cx+11*math.cos(b):.0f}" cy="{cy+11*math.sin(b):.0f}" r="8" fill="{c}" stroke="#2c1c17" stroke-width="3"/>')
            o.append(f'<circle cx="{cx:.0f}" cy="{cy:.0f}" r="7" fill="#d8ab3a" stroke="#2c1c17" stroke-width="3"/>')
        else: o.append(f'<path transform="translate({cx:.0f},{cy:.0f}) rotate({a:.0f})" d="M-20,0 C-8,-20 12,-16 26,0 C12,16 -8,20 -20,0Z M-16,0 L16,0" fill="{c}" stroke="#2c1c17" stroke-width="4"/>')
        t+=62;k+=1
    return ''.join(o)
ax,ay,aw,ah=320,256,2048,1152
b=''.join([vine(330,120,2360,120,16),vine(330,1545,2360,1545,16),vine(130,280,130,1390,16),vine(2558,280,2558,1390,16)])
cor=''.join(f'<g transform="translate({x},{y})"><rect x="-85" y="-75" width="170" height="150" fill="{c}" stroke="#2c1c17" stroke-width="7"/><rect x="-68" y="-58" width="136" height="116" fill="none" stroke="#d8ab3a" stroke-width="6"/><text y="42" text-anchor="middle" font-size="130" fill="#e9c65a" stroke="#2c1c17" stroke-width="2">{t}</text></g>' for x,y,c,t in[(150,130,'#a8322a','T'),(2538,130,'#2f5597','M'),(150,1534,'#2f5597','M'),(2538,1534,'#a8322a','T')])
sp=''.join(f'<ellipse cx="{random.random()*W:.0f}" cy="{random.random()*H:.0f}" rx="{random.uniform(40,260):.0f}" ry="{random.uniform(30,160):.0f}" fill="#9c7440" opacity="{random.uniform(.02,.06):.3f}"/>' for _ in range(90))
R='ABCDEFGHIKLMNOPRSTVXYZ'
def rune(cx,cy,r,col,w):
    o=''.join(f'<circle cx="{cx}" cy="{cy}" r="{r*k}" fill="none" stroke="{col}" stroke-width="{w*q}"/>' for k,q in[(1,1.6),(.93,.7),(.72,1),(.3,1)])
    for i in range(24):
        o+=f'<text transform="translate({cx},{cy}) rotate({i*15}) translate(0,{-r*.76})" text-anchor="middle" font-size="{r*.17}" fill="{col}">{R[i*7%22]}</text>'
    for a0 in(0,60):
        p=' '.join(f'{cx+r*.72*math.sin(math.radians(a0+j*120)):.0f},{cy-r*.72*math.cos(math.radians(a0+j*120)):.0f}' for j in range(3))
        o+=f'<polygon points="{p}" fill="none" stroke="{col}" stroke-width="{w}"/>'
    return o
st='<style>@font-face{font-family:F;src:url(s/img/frak.ttf)}*{margin:0}text{font-family:F}</style>'
open('page.html','w').write(f'''{st}<svg width="{W}" height="{H}"><rect width="{W}" height="{H}" fill="#ecdcb4"/>{sp}
<rect x="{ax-22}" y="{ay-22}" width="{aw+44}" height="{ah+44}" fill="none" stroke="#a8322a" stroke-width="8"/><rect x="{ax-6}" y="{ay-6}" width="{aw+12}" height="{ah+12}" fill="none" stroke="#2c1c17" stroke-width="7"/>
{b}{cor}</svg>''')
open('rune.html','w').write(f'{st}<body style="background:#000"><svg width="1024" height="1024">{rune(512,512,480,"#fff",7)}</svg>')
