"""Bespoke café and gift-wrap cash desks on the 3 existing legacy checkout bodies."""
from pathlib import Path
import struct,sys,numpy as np
from workshops import Refit,Samples
from showcases import OAK,INK,PAPER,BRONZE,METAL,VENEER,LAMP
from services import Station

def build(target):
    target=Path(target);target.mkdir(parents=True,exist_ok=True)
    for sid,w,d,h,cat,edi in [('A1F-021',2.,.95,1.3225,'cafe',0),('A1F-046',1.,.62,1.241,'home',1),('B1-010',1.,.62,1.241,'cafe',2)]:
        o=Refit(cat,edi); top=.91 if w>=2 else .855
        o.corpus(0,0,w,top,d)
        # A visible card terminal at every working till; the second half is purpose-built.
        o.short=True;o.item('terminal',-.28*w,top+.002,.02,w*.245,.225,d*.45)
        o.short=False
        if cat=='home':
            # Gift-wrapping roll rack, ceramic sample, wrapping paper & twine cut length.
            for xx in [-.024,.324]:o.tube((xx,top+.01,-.132),(xx,top+.183,-.132),.009,BRONZE)
            for i,col in enumerate([o.light,o.accent]):
                y=top+.12+i*.052
                o.tube((-.014,y,-.132),(.31,y,-.132),.022,col)
                o.tube((-.03,y,-.132),(.329,y,-.132),.005,BRONZE)
            o.box(.125,top+.009,.083,.293,.018,.174,PAPER)
            Station.item(o,'carafe',.354,top+.002,.052,.135,.23,.125,spin=.12,cap=1.)
        elif w<2:
            # Rotating glass-free bakery display, café menu and curbside pickup service.
            o.profile(.24,top+.004,.01,[(0,.109),(.026,.109),(.034,.141)],o.light,sides=24)
            Station.item(o,'croissants',.240,top+.040,.011,.244,.155,.161)
            o.cardholder(.050,top,-.121,.155,.18)
        else:
            Station.item(o,'espresso',.325,top+.004,-.075,.62,.401,.47)
            Station.item(o,'cups',.785,top+.004,.035,.24,.19,.22)
            o.cardholder(-.07,top,-.177,.298,.30)
            for j in range(7):o.box(-.46+j*.036,top+.003,.204,.012,.005,.201,INK)
        lip_x=-.29*w
        o.roundbox(lip_x,h-.072,-.18,w*.25,.143,.049,.010,o.dark)
        for sx in [-.09,.09]:
            o.tube((lip_x+sx*w,top+.004,-.18),(lip_x+sx*w,h-.14,-.18),.008,BRONZE)
        o.flat_art(lip_x,h-.072,-.155,w*.232,.124)
        arr=o.arrays();p=np.concatenate([a['p'] for a in arr.values()])
        assert np.all(p.min(0)>=[-w*.5-.002,-.002,-d*.5-.002]) and np.all(p.max(0)<=[w*.5+.002,h+.002,d*.5+.002]),(sid,p.min(0),p.max(0))
        with (target/(sid+'.bin')).open('wb') as f:
            for i in range(6):raw=o.data[i];f.write(struct.pack('<I',len(raw)//36));f.write(raw)
if __name__=='__main__':build(sys.argv[1])
