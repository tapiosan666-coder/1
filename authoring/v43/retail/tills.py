"""Restyle the existing counter-top service devices at their surveyed sockets."""
from pathlib import Path
import math,sys,struct,json
import numpy as np
from showrooms import Salon,Goods,PROGRAMS,PAPER,BLACK,BRASS,METAL,LAMP,CLOTH,VENEER,ROOT
from PIL import Image,ImageDraw,ImageFont
GROUPS=[('会計','CHECKOUT'),('商品受取','COLLECT'),('来店受付','RECEPTION'),('商品案内','BROWSE'),('整理券','TICKETS')]
def artwork(dest):
    img=Image.new('RGB',(1024,512),'#1e3235');draw=ImageDraw.Draw(img)
    f='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
    for i,(jp,en) in enumerate(GROUPS):
        x=(i%4)*256;y=(i//4)*256
        draw.rectangle((x+2,y+2,x+253,y+253),fill=['#24425b','#425a46','#544e65','#565a47','#6b4f4e'][i])
        draw.text((x+17,y+11),jp,font=ImageFont.truetype(f,38),fill='#fff1d7')
        draw.text((x+18,y+70),en,font=ImageFont.truetype(f,22),fill='#fff1d7')
        draw.line((x+16,y+116,x+240,y+116),fill='#e3b980',width=3)
        if i==0:
            for k in range(3):draw.arc((x+83-13*k,y+144-11*k,x+120+22*k,y+196+11*k),-66,62,fill='#f1d2a5',width=5)
            draw.rounded_rectangle((x+40,y+146,x+98,y+187),radius=8,outline='#ebdcbf',width=4)
        elif i==1 or i==4:
            draw.polygon([(x+48,y+145),(x+190,y+145),(x+190,y+190),(x+167,y+204),(x+48,y+202)],outline='#fcdfac',width=4)
            for k in range(9):draw.line((x+69+k*8,y+158,x+69+k*8,y+184),fill='#eedcc1',width=2+k%3)
        else:
            draw.rounded_rectangle((x+58,y+140,x+184,y+202),radius=12,outline='#f3ddbd',width=4)
            draw.ellipse((x+73,y+153,x+102,y+181),fill='#e5c0a0')
            for k in range(3):draw.line((x+116,y+151+k*12,x+163,y+151+k*12),fill='#f6e8ca',width=3)
    img.save(dest/'service-interfaces.png')

class Terminal(Salon):
    def __init__(self,cat,v):
        Goods.__init__(self,cat,v)
        self.coat,self.trim=PROGRAMS[cat][-2:]
        self.placed=[]
        role=1 if cat in ['restaurant','cafe','food'] else 2 if cat in ['service','optics','pharmacy'] else 4 if cat in ['cinema','arcade','gallery'] else 3 if cat in ['garden','book','furniture','music'] else 0
        main_x=-.052 if v%2==0 else .052;other_x=-main_x*1.4
        # 266 by 150 mm host: secondary device may be a ticket printer, pager
        # charging bank, receipt spike or stacked membership envelopes.
        self.roundbox(main_x,.009,-.008,.137,.018,.113,.006,self.coat)
        self.slab(main_x,.025,-.008,.13,.103,.014,self.trim)
        if role in [0,3] and v%2==0:
            self.tube((main_x,.018,-.017),(main_x,.077,-.034),.017,BRASS)
            self.display(main_x,.095,-.021,.128,.109,role,.12)
        else:
            self.silhouette([(main_x-.068,.020),(main_x+.068,.020),(main_x+.058,.113),(main_x-.058,.113)],(-.049,.031),self.coat)
            self.display(main_x,.083,-.019,.126,.099,role,.28)
        if role in [0,2,4]:
            self.roundbox(other_x,.035,.002,.113,.070,.124,.009,self.coat)
            self.roundbox(other_x,.070,-.004,.109,.018,.103,.007,self.trim)
            self.box(other_x,.075,.037,.081,.012,.008,BLACK)
            # Creased paper exits a real slot, with perforation and line print.
            page=[(other_x-.03,.076,.037),(other_x+.03,.076,.037),(other_x+.03,.099,.055),(other_x-.03,.099,.055)]
            self.face(page,PAPER);self.face(page[::-1],PAPER)
            for j in range(3):self.box(other_x,.082+.003*j,.042+.002*j,.035+.007*(j%2),.0015,.003,self.coat)
        elif role==1:
            self.roundbox(other_x,.011,.002,.112,.022,.130,.006,BLACK)
            for j in range(4):
                self.roundbox(other_x,.028+.015*j,-.006,.094,.014,.095,.004,self.coat if j%2 else self.trim)
                self.box(other_x+.025,.029+.015*j,.042,.014,.004,.003,'#ddbd7a',LAMP)
        else:
            for j in range(3):
                self.roundbox(other_x,.006+j*.010,.006,.109,.010,.113,.003,self.trim if j%2 else PAPER)
            self.plate(other_x,.075,-.009,.096,.063)
            self.tube((other_x,.027,-.033),(other_x,.089,-.033),.004,BRASS)
    def display(self,x,y,z,w,h,role,tip):
        uv=[((role%4+.012)/4,(role//4+.988)/2),((role%4+.988)/4,(role//4+.988)/2),((role%4+.988)/4,(role//4+.012)/2),((role%4+.012)/4,(role//4+.012)/2)]
        pts=[(x-w/2,y-h/2,z+tip*h/2),(x+w/2,y-h/2,z+tip*h/2),(x+w/2,y+h/2,z-tip*h/2),(x-w/2,y+h/2,z-tip*h/2)]
        back=[(a,b,c-.011) for a,b,c in pts]
        self.face(back[::-1],BLACK)
        for i in range(4):self.face([pts[i],back[i],back[(i+1)%4],pts[(i+1)%4]],BLACK)
        self.face(pts,'#ffffff',11,uv)
def build(dest):
    artwork(dest)
    stores=json.loads((ROOT/'source/v39retail/stations.json').read_text())
    ordered=sorted({r['program']for r in stores if r['kind']=='checkout'})
    where=dest/'tills';where.mkdir(exist_ok=True)
    for key in ordered:
        role,cat,v=key.split('-');dev=Terminal(cat,int(v))
        arr=dev.arrays();p=np.concatenate([a['p']for a in arr.values()])
        assert p[:,0].min()>=-.141 and p[:,0].max()<=.141 and p[:,2].min()>=-.079 and p[:,2].max()<=.079 and p[:,1].min()>=-.0001,(key,p.min(0),p.max(0))
        with (where/(key+'.bin')).open('wb')as f:
            for i in range(12):
                raw=dev.data[i];f.write(struct.pack('<I',len(raw)//36));f.write(raw)
    print('Counter programmes',len(ordered))
if __name__=='__main__':build(Path(sys.argv[1]))
