"""Draw the original exhibition graphics in print space; no downloaded artwork."""
import math
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont

INK="#153b3c"; PAPER="#f5ecd9"; CLAY="#c0593d"; GOLD="#dca95a"
S=640
FONTS={"jp":"/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc",
       "bold":"/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
       "serif":"/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf",
       "small":"/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"}
def text(d,xy,s,size,col,font="small"):
    d.text(xy,s,font=ImageFont.truetype(FONTS[font],size,index=0),fill=col,stroke_width=0)
def gear(d,x,y,r,teeth,color,background):
    p=[]
    for t in range(teeth):
        for a,l in [(-.50,.90),(-.30,.90),(-.23,1),(.19,1),(.31,.90)]:
            h=(t+a)*math.tau/teeth;p.append((x+math.cos(h)*r*l,y+math.sin(h)*r*l))
    d.polygon(p,fill=color)
    d.ellipse((x-r*.70,y-r*.7,x+r*.7,y+r*.7),fill=background)
    for j in range(5):
        a=j*math.tau/5+.3
        d.line([(x,y),(x+math.cos(a)*r*.76,y+math.sin(a)*r*.76)],fill=color,width=max(2,round(r*.065)))
    d.ellipse((x-r*.18,y-r*.18,x+r*.18,y+r*.18),fill=color)
def vessel(d,x,y,w,h,kind,color):
    profiles=[[(0,.48),(.06,.54),(.13,.76),(.26,.94),(.53,1),(.65,.86),(.74,.48),(.94,.28),(1,.34)],[(0,.38),(.08,.48),(.16,.70),(.38,.85),(.63,.64),(.78,.40),(1,.41)],[(0,.21),(.12,.34),(.27,.69),(.48,.88),(.67,.96),(.95,1),(1,1)]]
    rings=profiles[kind%3]
    p=[(x+w*r,y-t*h) for t,r in rings]+[(x-w*r,y-t*h) for t,r in reversed(rings)]
    d.polygon(p,fill=color)
    for j in [.24,.32,.62]:
        a=min(range(len(rings)),key=lambda i:abs(rings[i][0]-j));r=rings[a][1]*w*.84
        d.arc((x-r,y-j*h-8,x+r,y-j*h+6),5,175,fill=PAPER,width=2)
def card(i):
    art=Image.new("RGB",(S,S),PAPER if i in [0,2,5,7] else INK if i in [1,4,6] else CLAY);d=ImageDraw.Draw(art)
    fg=INK if i in [0,2,5,7] else PAPER; ln=CLAY if i in [0,2,5,7] else GOLD
    if i in [0,1,2,3]:
        title=["器と暮らし","灯りのかたち","手から生まれる器","布と土"][i]
        head=["FORM & FIRING","LIGHT STUDIES","WHEEL THROWN","WEAVE / WARE"][i]
        text(d,(37,23),"MIREVA   ×   RIVORA",19,fg);text(d,(39,52),"G A L L E R Y   /   A    2 F",13,fg)
        d.line((38,89,602,89),fill=fg,width=2)
        if i==0:
            d.ellipse((70,107,480,524),fill="#e6bb84");vessel(d,295,474,124,302,0,CLAY);vessel(d,468,478,83,156,2,INK)
        if i==1:
            for x,y,w in [(164,277,68),(326,339,92),(493,234,57)]:
                d.line((x,95,x,y-40),fill=GOLD,width=3);d.pieslice((x-w,y-60,x+w,y+50),180,360,fill=PAPER)
                d.ellipse((x-w,y-9,x+w,y+9),fill=GOLD)
                for k in range(1,4):d.arc((x-w-k*8,y+28+k*14,x+w+k*8,y+57+k*14),12,168,fill="#93977f",width=2)
        if i==2:
            d.rectangle((42,115,597,480),fill="#d7b78d")
            for x,y,w,h,k,c in [(159,438,64,246,1,INK),(327,441,74,318,0,CLAY),(502,437,70,186,2,"#426d64")]:vessel(d,x,y,w,h,k,c)
        if i==3:
            for col in range(18):
                x=52+col*31
                for row in range(9):
                    y=135+row*33
                    d.polygon([(x,y),(x+15,y+14),(x,y+29),(x-15,y+14)],fill=GOLD if (col+row)%3==0 else "#e6c6a2")
        text(d,(38,487),title,54,fg,"jp");text(d,(41,580),head,26,fg,"serif")
    else:
        ix=i-4;head=["TOKI / HOROLOGY","THE ESCAPEMENT","ORBITAL TIME","DIAL ARCHIVE"][ix];title=["時をつくる","歯車のリズム","星と時刻","文字盤の記憶"][ix]
        text(d,(36,22),"TOKI   •   THE  MECHANICAL  COLLECTION",17,fg);d.line((37,65,603,65),fill=fg,width=2)
        bg=[INK,PAPER,INK,PAPER][ix]
        if ix==0:
            gear(d,260,299,176,32,GOLD,bg);gear(d,488,175,87,18,"#db7652",bg)
            d.ellipse((162,201,358,397),outline=PAPER,width=3);d.line((260,299,254,218),fill=PAPER,width=5);d.line((260,299,318,331),fill=PAPER,width=7)
        if ix==1:
            for x,y,r,t,c in [(222,237,126,25,CLAY),(420,317,88,19,INK),(361,416,53,13,"#b79a54")]:gear(d,x,y,r,t,c,bg)
        if ix==2:
            for rr in [45,85,127,170]:d.ellipse((315-rr,269-rr,315+rr,269+rr),outline=GOLD,width=2)
            for x,y,r,col in [(315,269,26,GOLD),(400,260,13,PAPER),(194,229,18,"#b66854"),(439,387,15,"#78a89b")]:d.ellipse((x-r,y-r,x+r,y+r),fill=col)
        if ix==3:
            for x,y,r in [(204,265,99),(426,273,93)]:
                d.ellipse((x-r,y-r,x+r,y+r),outline=INK,width=3)
                for k in range(60):
                    a=k*math.tau/60;l=r-(15 if k%5==0 else 7);d.line((x+r*math.sin(a),y-r*math.cos(a),x+l*math.sin(a),y-l*math.cos(a)),fill=INK,width=3)
                d.line((x,y,x+r*.35,y-r*.45),fill=CLAY,width=6);d.line((x,y,x-r*.6,y-r*.27),fill=INK,width=4)
        text(d,(38,476),title,56,fg,"jp");text(d,(41,578),head,26,fg,"serif")
    return art
def draw(path):
    sheet=Image.new("RGB",(S*4,S*2))
    for i in range(8):sheet.paste(card(i),((i%4)*S,(i//4)*S))
    sheet.save(path,optimize=True)

def draw_wall(path):
    W=2048;H=256
    sheet=Image.new("RGB",(W,H*4))
    for i,(title,en,kicker,fg,bg) in enumerate([
        ("素材の図書室","THE MATERIAL LIBRARY","SUVEL GALLERY  /  MIREVA  /  RIVORA",PAPER,INK),
        ("紙と釉","PAPER & GLAZE","CRAFT EDITIONS   /   建築と暮らし",INK,"#e4cdb0"),
        ("時の広場","A WALK THROUGH TIME","HOROLOGY GALLERY    •    THIRD FLOOR",PAPER,"#234b4f"),
        ("時を刻むしくみ","FROM PENDULUM TO PLANET","TOKI ARCHIVE    /    MECHANICAL STUDIES",INK,"#dac19b")]):
        img=Image.new("RGB",(W,H),bg);d=ImageDraw.Draw(img)
        text(d,(35,13),kicker,19,fg,"bold")
        text(d,(34,40),title,88,fg,"jp")
        text(d,(39,192),en,28,fg,"serif")
        d.line((838,27,838,228),fill=GOLD,width=2)
        if i<2:
            for j,(x,w,h,k) in enumerate([(978,61,131,0),(1173,72,174,1),(1394,89,116,2),(1644,83,163,0),(1875,70,185,1)]):
                d.line((x-w-21,218,x+w+21,218),fill=fg,width=2)
                vessel(d,x,205,w,h,k,[CLAY,GOLD,"#88a497"][j%3])
        elif i==2:
            for x,r,t,c in [(1007,77,18,GOLD),(1170,103,26,"#a96649"),(1359,69,16,PAPER),(1597,100,22,GOLD),(1794,80,18,"#a96649"),(1958,59,15,PAPER)]:
                gear(d,x,124,r,t,c,bg)
        else:
            pts=[]
            for j in range(1080):
                xx=j+890;yy=130+69*math.sin(j*.0175);pts.append((xx,yy))
                if j%151==0:d.ellipse((xx-11,yy-11,xx+11,yy+11),fill=CLAY)
            for k in range(16):d.line((889+k*68,37,889+k*68,215),fill="#c5ae8d",width=2)
            d.line(pts,fill=INK,width=6)
        sheet.paste(img,(0,i*H))
    sheet.save(path,optimize=True)
