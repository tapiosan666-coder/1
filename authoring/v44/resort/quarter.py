"""Hydrology and structures alongside the outlet shops. Metric, original production source."""
import importlib.util
import json
import math
from pathlib import Path
import sys
import numpy as np
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union
ROOT=Path(__file__).resolve().parents[3]
spec=importlib.util.spec_from_file_location('resort_v43',ROOT/'authoring/v43/resort/build.py')
old=importlib.util.module_from_spec(spec);spec.loader.exec_module(old)
Work,v,UP=old.Work,old.v,old.UP
OUT=Path(sys.argv[1]);OUT.mkdir(parents=True,exist_ok=True)
def normal(vec):
    return vec/max(.00001,np.linalg.norm(vec))
def world_tri(s,pts):
    for j in range(1,len(pts)-1):
        s.b.ground.extend([pts[0].tolist(),pts[j+1].tolist(),pts[j].tolist()])
def save_json(p,d):p.write_text(json.dumps(d,ensure_ascii=False,separators=(',',':'))+'\n')
def curve(knots):
    keys=np.asarray(knots,dtype=float);padded=np.vstack([2*keys[0]-keys[1],keys,2*keys[-1]-keys[-2]])
    points=[]
    for a,b,c,d in zip(padded[:-3],padded[1:-2],padded[2:-1],padded[3:]):
        for t in np.arange(0,1,.04):
            points.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    return LineString([*points,keys[-1]])
def water_street():
    """Branch off the east side of the observation pier, cross the stream and land on the occupied south arcade."""
    old.water_belvedere(east_exit=True)
    line=curve([(44.63,-325.84),(47.1,-325.84),(50.4,-324.4),(52.6,-320.7),(54.1,-315.1),(55.2,-305.0),(54.1,-295.4),(50.8,-284.6),(45.6,-274.8),(43.,-269.6)])
    length=line.length
    def loc(d):
        return np.array(line.interpolate(max(0,min(d,length))).coords[0])
    def tangent(d):return normal(loc(d+.035)-loc(d-.035))
    def elevation(d):
        pos=max(0.,min(d/length,1));r=max(0,min(1,(pos-.20)/.80))
        return .994+.29*math.sin(min(1,pos/.90)*math.pi)**2-.984*r*r*(3-2*r)
    def width(d):
        # Flare onto the overlook and at the final meeting with the shopping street.
        return 1.21+min(.30,d*.085)+.39*math.sin(math.pi*max(0,min(1,(d-14)/23)))**2 + .5*max(0,(d/length-.87)/.13)
    def point(d,across):
        q=loc(d);vec=tangent(d);n=np.array([-vec[1],vec[0]])
        x,z=q+n*across
        y=elevation(d)+.043*(z+325.84)*max(0,min(1,1-d/3.0))
        return v(x,y,z)
    centres=[point(d,0).round(3).tolist() for d in np.linspace(0,length,34)]
    foot=[]
    for side,ds in [(1,np.linspace(0,length,95)),(-1,np.linspace(length,0,95))]:
        for d in ds:pt=point(d,side*width(d));foot.append([pt[0],pt[2]])
    save_json(OUT/'crossing.json',dict(points=centres,footprint=foot,length=length))
    breaks=np.linspace(0,length,7); rail_end=length-3.1
    for i,(start,stop) in enumerate(zip(breaks,breaks[1:])):
        centre=point((start+stop)/2,0);centre[1]=0
        s=Work('EstuaryWalk%02d'%i,*centre,reach=85)
        def pt(d,w):return point(d,w)-centre
        for a,b in zip(np.linspace(start,stop,41),np.linspace(start,stop,41)[1:]):
            half_a,half_b=width(a),width(b)
            corners=[pt(a,half_a),pt(a,-half_a),pt(b,-half_b),pt(b,half_b)]
            if np.cross(corners[1]-corners[0],corners[2]-corners[0])[1]<0:corners.reverse()
            world_tri(s,corners)
            # Individual open-jointed timber treads bear on a continuous smooth colliding deck.
            aa=a+.0015;bb=b-.0015
            q=[pt(aa,width(aa)),pt(aa,-width(aa)),pt(bb,-width(bb)),pt(bb,width(bb))]
            if np.cross(q[1]-q[0],q[2]-q[0])[1]<0:q.reverse()
            s.b.face(q,['b19879','bba98a','bca380','b4a187','c4aa88'][int(a*10)%5],'timber')
            for sign in [-1,1]:
                left,right=pt(a,sign*half_a),pt(b,sign*half_b)
                s.b.blade([left,right,right-UP*.19,left-UP*.19],'a37b54','timber',.037)
        for side in [-1,1]:
            if start>=rail_end:continue
            end=min(stop,rail_end)
            stations=np.linspace(start,end,int(math.ceil((end-start)/1.62))+1)
            for j,d in enumerate(stations):
                if j==len(stations)-1 and d<rail_end-.001:continue
                p=pt(d,side*(width(d)-.053))
                s.b.beam(p,p+UP*1.067,.033,.028,old.DEEP,'metal',8)
                if not j or j%4==0:
                    foot=p.copy();foot[1]=-.075
                    s.b.beam(foot,p-UP*.053,.095,.071,'797565','metal',10)
                    s.b.beam(p-UP*.14,p- (pt(d,side*width(d))-pt(d,0))*.76-UP*.615,.055,.044,'787368','metal',8)
                if j%3==1:
                    s.b.beam(p+UP*.53,p+UP*.61,.047,.046,'d7bd8a','lamp',8)
            for a,b in zip(stations,stations[1:]):
                p=pt(a,side*(width(a)-.053));q=pt(b,side*(width(b)-.053))
                for h,rad in [(1.047,.047),(.62,.009),(.37,.009)]:
                    s.b.beam(p+UP*h,q+UP*h,rad,rad,'ad8357' if h>1 else 'a99a78','timber' if h>1 else 'metal',8)
                for k in range(1,7):
                    mid=p+(q-p)*k/7;s.b.beam(mid+UP*.12,mid+UP*1.03,.008,.007,'b7aa8e','metal',4)
                world_tri(s,[p+UP*.052,q+UP*.052,q+UP*1.04,p+UP*1.04])
        s.finish()
def sunset():
    s=Work('SunsetArbour',-54.4,16.4,-185,reach=130)
    # Two landward tension masts carry a cable edge and projecting timber ribs.
    # The entire westward eye-level cone through the seating bay is free of posts.
    for x in [-5.65,4.85]:
        z=-1.48
        s.block(x,.008,z,.47,.22,.48,'91877a','stone')
        m=v(x,.22,z);head=v(x,3.72,z-.17)
        s.b.beam(m,head,.123,.083,old.DARK,'timber',10)
        s.solid(x,.22,z-.06,.23,3.46,.26)
        for dx in [-.85,.85]:
            s.b.beam(v(x,2.43,z),v(x+dx,3.36,z+1.13),.08,.05,old.TM,'timber',9)
        s.b.beam(head,v(x,3.16,1.66),.029,.029,old.BRASS,'metal',7)
        s.b.beam(v(x,2.61,z-.02),v(x,3.16,1.66),.089,.052,old.TM,'timber',10)
    def membrane(x,t):
        phase=(x+6.1)/11.72
        z=-1.61+t*(3.27+.23*math.cos(phase*math.tau))
        sag=.37*(1-abs(2*phase-1)**2)*math.sin(math.pi*(.14+.75*t))
        return v(x,3.61-.36*t+.094*math.cos(phase*math.tau)-sag,z)
    for i in range(36):
        a=-6.10+11.72*i/36;b=a+11.72/36
        for j in range(6):
            lo=j/6;hi=(j+1)/6
            s.b.blade([membrane(a,lo),membrane(b,lo),membrane(b,hi),membrane(a,hi)],['e5d3a9','e4ce9f','e1c99e','deca9e'][(i//3)%4],'pigment',.022)
        if i%3==0:s.b.path([membrane(a,t)+UP*.014 for t in np.linspace(0,1,7)],.012,'c6ad83','metal',5)
    for t in [0,1]:s.b.path([membrane(xx,t) for xx in np.linspace(-6.10,5.62,37)],.038,old.BRASS,'metal',8)
    for x,z in [(-3.0,.97),(1.03,.96),(4.43,1.44)]:s.lounge(x,z,1.42,True);s.cup(x+.51,.473,z+.07)
    for x in [-2.15,1.63]:old.plant_trough(s,x,-1.34,2.1,.39,int(abs(x)*9))
    s.finish()
def b1_workrooms():
    # CSE basement service wing: sheltered working-shop windows beside actual doors.
    wall_z=-195.85
    for ix,(cx,title) in enumerate([(29.8,'LeatherBindery'),(43.36,'GlazingStudio'),(56.0,'ParcelDesk')]):
        s=Work(title,cx,-5.35,wall_z,math.pi,reach=66)
        w=[5.18,6.02,4.65][ix];pal=['55746e','a66f55','5c6e7a'][ix]
        s.block(0,.008,.215,w+.29,.205,.54,'8b7b65','stone')
        s.block(0,.213,.25,w,.69,.50,'87684d','timber');s.box(0,.884,.32,w+.17,.085,.67,'d6c3a4','stone')
        for side in [-1,1]:
            s.block(side*(w*.5+.015),.22,.10,.17,2.69,.26,'83654e','timber')
            s.b.beam(v(side*(w*.5+.015),2.38,.11),v(side*w*.50,2.92,1.09),.041,.029,old.BRASS,'metal',7)
        # Clerestory fans and aprons project into the arcaded trading street.
        for j in range(20):
            a=-w*.52+w*1.04*j/20;b=a+w*1.04/20
            depth=lambda t:.90+.24*math.cos(t/w*math.pi)
            s.b.blade([v(a,3.13,.02),v(b,3.13,.02),v(b,2.96,depth(b)),v(a,2.96,depth(a))],['b28a64','d0b896','b19b71'][(ix+j//4)%3],'timber',.064)
        s.box(0,1.01,.035,w-.18,1.64,.09,pal,'pigment');s.box(0,2.61,.095,w,.22,.18,'785840','timber')
        s.box(0,2.77,.20,w+.05,.035,.19,'f6d8aa','lamp')
        if ix==0:
            # Hand-bound journals, stacked signatures, pressing screws and leather swatches.
            for j in range(9):
                x=-w*.41+j*w*.82/8
                h=.38+.15*math.sin(j*1.2)
                s.b.blade([v(x-.13,1.68,.13),v(x+.13,1.68,.13),v(x+.13,1.68+h,.13),v(x-.13,1.68+h,.13)],['a17458','d1b581','865e4f','d1aa78'][j%4],'pigment',.032)
            for j in range(3):
                x=-1.52+j*1.49
                for k in range(3+j):s.box(x,.972+.05*k,.35,.49,.049,.31,['e0ca9c','928269','a76d4e'][k%3])
                if j!=1:continue
                for sign in [-1,1]:s.pipe((x+sign*.32,.97,.35),(x+sign*.32,1.67,.35),.025)
                s.box(x,1.37,.35,.78,.084,.40,old.TM,'timber')
                s.pipe((x,1.46,.35),(x,1.78,.35),.036);s.pipe((x-.18,1.756,.35),(x+.18,1.756,.35),.018)
        elif ix==1:
            for k in range(2):
                y=1.39+k*.60;s.box(0,y,.21,w-.36,.055,.35,'c7ab84','timber')
                for j in range(8):
                    x=-w*.41+j*w*.82/7;s.vessel(x,y+.056,.25,.11+.033*(j%2),.17+.07*((k+j)%3),(j+k)%3,['9bad99','ccaf84','a9735d','d9d0b5'][(k+j)%4])
            s.lathe(-1.45,.972,.33,[(0,.22),(.09,.18),(.20,.24),(.22,.23)],'6f8381',24,'metal')
            s.vessel(-1.45,1.195,.33,.158,.21,2,'bc876a')
        else:
            for j in range(8):
                x=-1.83+j*.52
                h=.24+(j%3)*.085
                for k in range(2+(j%2)):
                    s.box(x,.975+k*h,.34,.43,h-.007,.30,['cbaa80','aa8e72','cac1ac'][j%3],'pigment')
                    s.box(x,.975+k*h+.02,.495,.04,h-.037,.008,'dcd2ad','pigment')
            for j in range(4):s.box(-1.29+j*.85,2.04,.103,.63,.27,.032,'c9bc9f','pigment')
        s.finish()
if __name__=='__main__':
    sys.modules['quarter']=sys.modules[__name__]
    from windows import windows
    water_street();sunset();b1_workrooms();windows();save_json(OUT/'works.json',old.works)
