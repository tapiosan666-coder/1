"""Original printed matter shared by the book exhibition and the greengrocer."""
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONT = str(ROOT/'assets/NotoSansCJKjp-Regular.otf')
W,H=512,384
BOOKS=[('間','INTERVAL','172f37','db9a59'),('樹相','CANOPY','283e37','adba76'),
       ('水脈','ESTUARY','23475a','ef9c76'),('かたち','FORM','e7ceac','943c36'),
       ('光を綴る','SOLSTICE','593d46','e3b66a'),('余白','MARGINS','315354','dba585')]
def font(size):
    return ImageFont.truetype(FONT,size)
def text(d,xy,s,size,color,anchor='la'):
    d.text(xy,s,font=font(size),fill=color,anchor=anchor,stroke_width=0)
def orange(d,x,y,r,cut=False):
    d.ellipse((x-r,y-r,x+r,y+r),fill='#efa540',outline='#efbd64',width=3)
    if cut:
        d.ellipse((x-r+4,y-r+4,x+r-4,y+r-4),fill='#ffe0a0')
        for j in range(9):
            d.pieslice((x-r+10,y-r+10,x+r-10,y+r-10),j*40+3,j*40+37,fill=['#e96d32','#ee8630','#d95726'][j%3])
    else:
        d.polygon([(x,y-r+4),(x+5,y-r-17),(x+34,y-r-26),(x+23,y-r-10)],fill='#9cac65')
def make(target):
    sheet=Image.new('RGB',(W*4,H*3))
    for i in range(12):
        t=Image.new('RGB',(W,H),'#eee3cc');d=ImageDraw.Draw(t)
        if i<6:
            title,roman,bg,ink=BOOKS[i];d.rectangle((0,0,W,H),fill='#'+bg)
            color='#'+ink
            # Each cover is a different cut-paper or engraved composition.
            if i in (0,3):
                for j in range(7):
                    x=191+31*j; b=260-j*18
                    d.polygon([(x,b),(x,65),(x+28,43),(x+28,b-14)],fill=color)
                    d.line((x,b,x+59,b+18),fill='#eddcbb',width=2)
            elif i in (1,4):
                for j in range(11):
                    x=225+j*20; y=227-24*math.sin(j*.58)
                    d.line((260,260,x,y-135),fill=color,width=3)
                    for k in range(7):
                        cx=260+(x-260)*k/7;cy=255+(y-390)*k/7
                        d.ellipse((cx-13,cy-13,cx+1,cy),fill=color)
                        d.ellipse((cx,cy-22,cx+16,cy-9),fill=color)
            else:
                for j in range(18):
                    pts=[(153+x,80+j*8+28*math.sin(x/61+j*.25)+9*math.cos(x/29)) for x in range(0,365,3)]
                    d.line(pts,fill=color,width=3)
            paper='#f2e8cf' if i!=3 else '#432e30'
            text(d,(26,19),'造 本 叢 書',21,paper);text(d,(23,208),title,57,paper)
            d.line((28,313,479,313),fill=color,width=2);text(d,(27,319),roman,30,paper)
        elif i==6:
            d.rectangle((0,0,W,H),fill='#233934');d.arc((307,-89,690,367),75,320,fill='#b5915d',width=6)
            text(d,(38,33),'選 書 企 画',29,'#c6b088');text(d,(33,110),'紙の建築',88,'#f1e3c7')
            d.line((39,258,460,258),fill='#bc9e70',width=3);text(d,(38,271),'THE PAPER ROOM',46,'#e5d5b7')
        elif i==7:
            d.rectangle((0,0,W,H),fill='#254738')
            for x,y,r,c in [(425,67,103,1),(473,275,77,0),(360,330,59,1)]: orange(d,x,y,r,c)
            text(d,(22,28),'季 節 の 青 果',24,'#eee3c9');text(d,(19,122),'果実市',80,'#fff1cc');text(d,(25,274),'CITRUS MARKET',35,'#edc990')
        elif i in (8,9,10):
            bg=['#ecd5ae','#ced8ac','#e8b095'][i-8];d.rectangle((0,0,W,H),fill=bg)
            if i==8:orange(d,391,144,130,True)
            elif i==9:
                d.polygon([(347,151),(362,73),(376,27),(402,23),(420,72),(442,146)],fill='#a3a257')
                d.ellipse((298,102,484,267),fill='#a3a257');d.line((389,29,404,8),fill='#665337',width=8)
            else:
                for x in [297,363]:d.ellipse((x,70,x+124,235),fill='#b44835')
                d.polygon([(393,82),(402,44),(443,32),(424,57)],fill='#506e42')
                d.line((393,89,388,47),fill='#654a31',width=7)
            name=['温州みかん','西洋梨','紅玉'][i-8]
            text(d,(25,45),'本日の入荷',30,'#355044');text(d,(23,210),name,60,'#293f35')
            d.line((24,314,476,314),fill='#405947',width=3);text(d,(25,320),'FRUIT & FIELD',25,'#405947')
        else:
            d.rectangle((0,0,W,H),fill='#35534b');text(d,(28,30),'青 果 部',29,'#e9ddbd')
            text(d,(25,116),'果樹園便',72,'#f3e7c6');text(d,(26,278),'ORCHARD DELIVERY',34,'#ecc286')
        pix=np.asarray(t).astype(np.int16)
        noise=np.random.default_rng(452+i).normal(0,1.75,(H,W,1))
        t=Image.fromarray(np.clip(pix+noise,0,255).astype('uint8'))
        sheet.paste(t,((i%4)*W,(i//4)*H))
    sheet.save(target,quality=94,method=6)
if __name__=='__main__':make(ROOT/'assets/arcades/printed-editions.webp')
