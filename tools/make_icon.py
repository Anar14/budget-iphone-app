import sys, math
from PIL import Image, ImageDraw
K=2; S=1024*K
def P(x,y): return (x*K,y*K)
def bez(p0,p1,p2,p3,n=40):
    out=[]
    for i in range(n+1):
        t=i/n;u=1-t
        out.append((u**3*p0[0]+3*u*u*t*p1[0]+3*u*t*t*p2[0]+t**3*p3[0], u**3*p0[1]+3*u*u*t*p1[1]+3*u*t*t*p2[1]+t**3*p3[1]))
    return out
def poly(d,pts,fill): d.polygon([P(x,y) for x,y in pts],fill=fill)

bg=(0x8E,0x1B,0x2E); gold=(0xF2,0xB8,0x4B); goldDark=(0xC4,0x86,0x22); crimson=(0x8E,0x1B,0x2E); cream=(0xFF,0xE7,0xB0)
img=Image.new('RGB',(S,S),bg); d=ImageDraw.Draw(img)
# shadow under pouch
d.ellipse([P(250,830),P(774,900)],fill=(0x6E,0x12,0x22))
# pouch body: neck at y=330 (x 400..624) widening to round bottom
body = bez((400,340),(250,420),(170,600),(230,740)) + bez((230,740),(290,880),(734,880),(794,740)) + bez((794,740),(854,600),(774,420),(624,340))
poly(d,body,gold)
# ruffled top above the tie: soft fabric lobes
top=[]
for i in range(81):
    t=i/80; x=340+t*344; y=215+14*math.cos(t*math.pi*10)+30*(2*t-1)**2
    top.append((x,y))
poly(d,[(404,340)]+top+[(620,340)],goldDark)
# drawstring tie band
d.rounded_rectangle([P(380,312),P(644,360)],radius=24*K,fill=crimson)
# string ends
d.line([P(600,345),P(680,430)],fill=crimson,width=14*K); d.ellipse([P(666,416),P(700,450)],fill=crimson)
poly(d,[(670,440),(696,440),(716,520),(650,520)],crimson)
for x in (662,676,690,704): d.line([P(x,470),P(x+ (x-683)*0.25,518)],fill=(0x6E,0x12,0x22),width=3*K)
for x0 in (430,470,512,554,594):
    d.line([P(x0,362),P(x0+(x0-512)*0.35,450)],fill=goldDark,width=6*K)
for x0 in (396,440,476,512,548,584,628):
    d.line([P(x0+(x0-512)*0.0,250),P(512+(x0-512)*0.62,318)],fill=(0xA8,0x6E,0x18),width=5*K)
# buta: carpet-style paisley. round body, tip curling over to the right, scalloped edge, inner buta + flower
def butapts(R):
    pts=[(R*math.cos(a),R*math.sin(a)) for a in [i*math.pi/60 for i in range(61)]]
    pts+=bez((-R,0),(-R*1.08,-R*1.55),(-R*0.25,-R*2.3),(R*0.7,-R*2.15))
    pts+=bez((R*0.7,-R*2.15),(R*1.35,-R*2.05),(R*1.3,-R*1.35),(R*0.9,-R*1.4))
    pts+=bez((R*0.9,-R*1.4),(R*0.65,-R*1.45),(R*0.72,-R*1.68),(R*0.9,-R*1.62))  # little inward curl at the tip
    pts+=bez((R*0.9,-R*1.62),(R*0.6,-R*1.7),(R*0.45,-R*1.3),(R*0.75,-R*0.95))
    pts+=bez((R*0.75,-R*0.95),(R*0.95,-R*0.7),(R*1.02,-R*0.35),(R,0))
    return pts
def place(pts,cx,cy,ang,sc=1,dx=0,dy=0):
    c,s_=math.cos(ang),math.sin(ang); out=[]
    for x,y in pts:
        x,y=x*sc+dx,y*sc+dy
        out.append((cx+x*c-y*s_,cy+x*s_+y*c))
    return out
def resample(pts,step):
    out=[pts[0]];acc=0
    for (x0,y0),(x1,y1) in zip(pts,pts[1:]+pts[:1]):
        L=math.hypot(x1-x0,y1-y0)
        while acc+L>=step:
            t=(step-acc)/L; x0,y0=x0+(x1-x0)*t,y0+(y1-y0)*t; L=math.hypot(x1-x0,y1-y0); acc=0; out.append((x0,y0))
        acc+=L
    return out
cx,cy,R,ang=500,700,112,math.radians(-12)
outer=place(butapts(R),cx,cy,ang)
for x,y in resample(outer,30): d.ellipse([P(x-13,y-13),P(x+13,y+13)],fill=crimson)   # scalloped edge
poly(d,outer,crimson)
band=place(butapts(R),cx,cy,ang,0.68,R*0.0,-R*0.08)
d.line([P(x,y) for x,y in band+[band[0]]],fill=cream,width=9*K,joint="curve")
for x,y in resample(place(butapts(R),cx,cy,ang,0.58,R*0.0,-R*0.2),26): d.ellipse([P(x-5,y-5),P(x+5,y+5)],fill=cream)
inner=place(butapts(R),cx,cy,ang,0.36,R*0.0,-R*0.22)
poly(d,inner,goldDark)
fx,fy=place([(R*0.0,-R*0.22)],cx,cy,ang)[0]
for k in range(6):
    a=k*math.pi/3; d.ellipse([P(fx+15*math.cos(a)-8,fy+15*math.sin(a)-8),P(fx+15*math.cos(a)+8,fy+15*math.sin(a)+8)],fill=cream)
d.ellipse([P(fx-7,fy-7),P(fx+7,fy+7)],fill=crimson)
img=img.resize((1024,1024),Image.LANCZOS)
img.save(sys.argv[1])
for s in (180,60):
    img.resize((s,s),Image.LANCZOS).save(sys.argv[1].replace('.png',f'-{s}.png'))
