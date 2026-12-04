"""Product/craft windows looking into the real recessed end walls by all six cores."""
import json,math
import numpy as np
from quarter import old,ROOT,Work,v,UP
def bag(s,x,y,z,w,h,col):
    # Sewn gusset, flap, rounded handles and clasp.
    rings=[]
    for hh,wi,th in [(0,.83,.83),(.08,.98,1),(.67,1,.92),(.92,.82,.68),(1,.79,.62)]:
        rings.append([v(x+wi*w*a/2,y+h*hh,z+th*w*b*.23) for a,b in [(-.82,-1),(.82,-1),(1,-.76),(1,.76),(.82,1),(-.82,1),(-1,.76),(-1,-.76)]])
    for a,b in zip(rings,rings[1:]):
        for j in range(8):s.b.face([a[j],a[(j+1)%8],b[(j+1)%8],b[j]],col,'pigment')
    s.b.face(rings[-1],col,'pigment')
    for side in [-1,1]:
        pts=[v(x+w*.235*math.cos(k*math.pi/14),y+h*(.95+.37*math.sin(k*math.pi/14)),z+w*.13*side) for k in range(15)]
        s.b.path(pts,.016,old.DARK,'timber',6)
    s.box(x,y+h*.74,z+w*.21,.049,.084,.016,old.BRASS,'metal')
def bike(s,x,y,z,r):
    axis=v(0,0,1);a=v(x-.48,y+r,z);b=v(x+.51,y+r,z)
    for c in [a,b]:
        s.b.ring(c,axis,r,.031,.016,'3e4140',28,'pigment');s.b.ring(c,axis,r-.035,.015,.009,'a49883',26,'metal')
        for k in range(12):
            q=c+v(math.cos(k*math.tau/12)*r*.90,math.sin(k*math.tau/12)*r*.90,0)
            s.b.beam(c,q,.004,.005,'aaa68e','metal',4)
    stem=a+v(.13,.53,0);seat=b+v(-.25,.45,0);crank=a+v(.52,-.09,0)
    for p,q in [(a,stem),(stem,seat),(stem,crank),(seat,crank),(crank,b),(b,seat)]:s.b.beam(p,q,.021,.024,'a9674e','metal',8)
    s.b.beam(stem,stem+v(-.052,.17,0),.019,.016,old.DEEP,'metal',6);s.box(seat[0],seat[1],seat[2],.166,.053,.091,old.DARK)
def toy(s,x,y,z,num):
    s.box(x,y+.10,z,.46,.23,.24,['b9825e','7d9b7f'][num%2],'timber',.066)
    s.box(x+.12,y+.315,z,.19,.18,.18,'c5a170','timber')
    for xx in [-.13,.15]:
        for sz in [-1,1]:s.b.beam(v(x+xx,y+.10,z+.118*sz),v(x+xx,y+.10,z+.146*sz),.086,.089,'71624d','timber',12)
def windows():
    for r in json.loads((ROOT/'authoring/v44/resort/returns.json').read_text()):
        name=r['id'].split('-')[1];x,z=r['centre'];nx,nz=r['normal'];s=Work('ReturnWindow'+name,x,0,z,math.atan2(nx,nz),reach=73)
        # The two 4m shop windows are set inside a sculpted 9.4m wall opening.
        # Visible models sit well behind the glazing. Outside projection is limited to the cornice.
        col={'CW':'976b53','CNW':'a39373','CNE':'385d68','CE':'a37965','CSE':'77917a','CSW':'ad7959'}[name]
        s.box(0,.79,-.755,8.38,2.42,.07,col,'pigment')
        s.block(0,.80,-.31,8.55,.14,.74,old.PALE,'stone')
        for end in [-4.22,0,4.22]:
            s.box(end,.93,.015,.07,2.21,.116,old.BRASS,'metal')
        for m in [-1,1]:
            s.box(m*2.11,3.095,-.30,4.18,.12,.72,old.TM,'timber');s.box(m*2.11,3.065,-.28,3.96,.026,.048,'f1d7ab','lamp')
            s.b.face([v(m*2.11-2.046,.942,.017),v(m*2.11+2.046,.942,.017),v(m*2.11+2.046,3.095,.017),v(m*2.11-2.046,3.095,.017)],'eef8f3','glass')
        # One collision surface at the glazing shared across both lit display panes.
        s.solid(0,.935,-.005,8.43,2.159,.046)
        if name=='CNE':
            bike(s,-1.92,.95,-.30,.39);bike(s,1.54,1.34,-.30,.34)
            s.box(1.54,.945,-.30,2.10,.39,.52,'9d866a','timber')
        elif name in ['CW','CNW','CE']:
            for i in range(9):
                x=-3.79+i*.94;y=.948+(i%3)*.163
                if i%3:s.box(x,.945,-.31,.76,y-.945,.52,['b4a080','d2ba94'][i%2],'timber')
                if name=='CW':bag(s,x,y,-.28,.43+(i%2)*.072,.39+(i%3)*.046,['b27e55','685a4d','ba9667','927061'][i%4])
                elif name=='CNW':
                    for j in range(2):s.vessel(x-.20+.36*j,y,-.35,.111+.019*j,.30+(i%3)*.095,(i+j)%3,['dbc7aa','7c9789','ac8065'][(i+j)%3])
                else:
                    toy(s,x,y,-.34,i)
                    if i%3==0:s.b.ring(v(x,y+.76,-.49),v(0,0,1),.19,.031,.023,'b9a975',20,'timber')
        else:
            for i in range(9):
                x=-3.75+i*.94
                if name=='CSE':
                    s.box(x,.946,-.30,.79,.18,.48,old.TM,'timber')
                    for j in range(10):
                        xx=x-.24+(j%4)*.15;zz=-.42+(j//4)*.098
                        s.lathe(xx,1.132+(j//8)*.083,zz,[(0,.052),(.034,.078),(.088,.074),(.125,.038)],['ce9156','a2a569','d5b36c','ba7655'][i%4],11,'pigment',.86+(i%2)*.20)
                else:
                    for j in range(3):
                        xx=x-.205+j*.205;s.lathe(xx,.948,-.30,[(0,.08),(.042,.115),(.103,.096),(.137,.051)],['bd8f62','d7b07b','b67c4f'][(i+j)%3],13,'pigment',1.30)
                    if i in [0,3,7]:
                        for j in range(11):
                            a=j*math.pi/11;b=(j+.94)*math.pi/11
                            s.b.blade([v(x+rr*math.cos(th),1.67+rr*math.sin(th),-.68) for th,rr in [(a,.29),(a,.44),(b,.44),(b,.29)]],'d2a27e','stone',.09)
        s.finish()
