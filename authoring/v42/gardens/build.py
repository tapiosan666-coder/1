"""Bake the rain-court paths, terraced planting and pavilion from the actual C1 plan."""
import argparse
import json
import math
import random
import sys
from pathlib import Path
from collections import defaultdict

import numpy as np
from shapely import affinity, constrained_delaunay_triangles
from shapely.geometry import LineString, Polygon, Point, box
from shapely.ops import unary_union
from PIL import Image,ImageDraw

HERE=Path(__file__).resolve().parent
PROJECT=HERE.parents[2]
sys.path.insert(0,str(PROJECT/'authoring/v41/landmarks'))
from geometry import Builder, UP, unit, v
import planting

def read(path): return json.loads((PROJECT/path).read_text())
def coords(poly): return [[round(x,3),round(z,3)] for x,z in poly]
def polys(g): return [g] if g.geom_type=='Polygon' else [p for p in getattr(g,'geoms',[]) if p.geom_type=='Polygon']
def curve(points):
    a=np.array(points,dtype=float);smooth=[]
    for j in range(len(a)-1):
        p,q,r,s=a[max(0,j-1)],a[j],a[j+1],a[min(len(a)-1,j+2)]
        for t in np.linspace(0,1,max(4,int(np.linalg.norm(q-r)*2)),endpoint=False):
            smooth.append(.5*((2*q)+(-p+r)*t+(2*p-5*q+4*r-s)*t*t+(-p+3*q-3*r+s)*t*t*t))
    return LineString([*smooth,a[-1]])
def rounded_line(points,width):return curve(points).buffer(width,quad_segs=10)
def unit2(x):return x/max(1.e-8,np.linalg.norm(x))
def write(p,data):p.write_text(json.dumps(data,separators=(',',':'),ensure_ascii=False))

class Garden:
    def __init__(self,stage):
        self.stage=stage;self.cells={};self.crops=defaultdict(lambda:defaultdict(list))
    def cell(self,p):
        x,z=p;key=(int(math.floor(x/24)),int(math.floor((z+368)/24)))
        if key not in self.cells:
            i,j=key;self.cells[key]=Builder(self.stage,'RainCourt_%d_%d'%key,[i*24+12,0,j*24-356],reach=120)
        return self.cells[key]
    def surface(self,points,colour,mat='stone',collider=False,up=False):
        pts=np.asarray(points)
        n=np.cross(pts[1]-pts[0],pts[2]-pts[0]);mag=np.linalg.norm(n)
        if mag<1.e-7:return
        if up and n[1]<0:pts=pts[::-1];n=-n
        n=n/mag
        c=pts.mean(0);b=self.cell((c[0],c[2]));p=pts-np.array(b.pos)
        b.face(p,colour,mat,normal=n,uv=[(x*.72,z*.72) if up else ((x+z)*.46,y*.92) for x,y,z in pts])
        if collider:
            for i in range(1,len(p)-1):b.ground.extend([p[0].tolist(),p[i+1].tolist(),p[i].tolist()])
    def beam(self,a,b,r1,r2,col,mat='metal',sides=8):
        a,b=np.array(a),np.array(b);mid=(a+b)*.5;obj=self.cell((mid[0],mid[2]));o=np.array(obj.pos)
        obj.beam(a-o,b-o,r1,r2,col,mat,sides=sides)
    def cube(self,c,sz,col,mat='timber',solid=False):
        x,y,z=c;w,h,d=np.array(sz)*.5
        pts=[v(x+u*w,y-h,z+t*d) for u,t in [(-1,-1),(-1,1),(1,1),(1,-1)]]
        top=[p+UP*h*2 for p in pts]
        self.surface(top,col,mat,solid,True)
        self.surface(pts[::-1],col,mat)
        for i in range(4):
            j=(i+1)%4;self.surface([pts[i],pts[j],top[j],top[i]],col,mat,solid)
    def floor(self,poly,height,tint,mat,solid=True,res=1.7):
        if poly.is_empty:return
        x0,z0,x1,z1=poly.bounds
        startx=math.floor(x0/res)*res;startz=math.floor(z0/res)*res
        for x in np.arange(startx,x1,res):
            for z in np.arange(startz,z1,res):
                patch=poly.intersection(box(x,z,x+res,z+res))
                for part in polys(patch):
                    if part.area<.00001:continue
                    triangles=constrained_delaunay_triangles(part)
                    for tri in triangles.geoms:
                        pts=[v(u,height(u,w),w) for u,w in list(tri.exterior.coords)[:-1]]
                        self.surface(pts,tint,mat,solid,True)
    def wall(self,poly,low,high,col,mat='stone',solid=True):
        for area in polys(poly):
            for ring in [area.exterior,*area.interiors]:
                points=list(ring.coords)
                for a,b in zip(points,points[1:]):
                    xa,za=a;xb,zb=b
                    if max(high(xa,za)-low(xa,za),high(xb,zb)-low(xb,zb))<.003:continue
                    self.surface([v(xa,low(*a),za),v(xb,low(*b),zb),v(xb,high(*b),zb),v(xa,high(*a),za)],col,mat,solid)
    def plant(self,asset,x,y,z,yaw,sx,sy,tint):
        key=self.cell((x,z)).code;self.crops[key][asset].append([round(float(vv),4) for vv in [x,y,z,yaw,sx,sy]]+[tint])

def bench(g,x,y,z,length):
    for offset in [-length*.36,length*.36]:
        g.cube((x+offset,y+.205,z),( .09,.41,.39),'53605A','metal',True)
        g.cube((x+offset,y+.018,z),(.22,.036,.49),'8E9184','metal')
        g.beam((x+offset,y+.28,z-.15),(x+offset,y+.86,z-.28),.032,.029,'576258')
    for i in range(6):g.cube((x,y+.436,z-.207+i*.082),(length,.058,.069),['C7A77B','BA956C','C1A170'][i%3],'timber',True)
    for i in range(3):g.cube((x,y+.618+i*.111,z-.228-i*.021),(length,.084,.047),'C6A67C','timber',i!=1)
    # A closed envelope behind the slatted front is exactly the footprint of the actual seat.
    g.cube((x,y+.421,z),(length-.05,.069,.474),'766E59','timber',True)
    for end in [-1,1]:
        a=x+end*(length*.5-.09)
        g.beam((a,y+.47,z-.17),(a,y+.66,z-.17),.025,.025,'6A756A')
        g.beam((a,y+.66,z-.17),(a,y+.66,z+.17),.025,.025,'6A756A')
        g.beam((a,y+.66,z+.17),(a,y+.47,z+.17),.025,.025,'6A756A')

def shelter(g,height):
    # Three timber fans grow out of paired steel shoes. Their offset eaves shield benches;
    # the path remains open along the front and both ends.
    roof_y=lambda x,z:3.98+.11*(z+337.1)+.13*math.cos((x-42)*.57)
    for x,z in [(37.9,-337.15),(43.1,-338.05),(48.1,-336.99)]:
        base=v(x,height(x,z),z)
        g.cube((x,base[1]+.065,z),(.32,.13,.32),'9B9B88','stone',True)
        g.cube((x,base[1]+.19,z),(.244,.32,.244),'56645C','metal',True)
        g.cube((x,(base[1]+2.95)*.5,z),(.184,2.95-base[1],.184),'B78F62','timber',True)
        for dx,dz in [(-1.6,1.25),(1.6,1.25),(0,-.88)]:
            g.beam((x,2.54,z),(x+dx,roof_y(x+dx,z+dz)-.11,z+dz),.085,.061,'B8986D','timber',sides=6)
    for ix in range(29):
        a=35.35+ix*.53;b=a+.53
        def span(x):
            t=(x-43.03)/7.68
            return max(.10,1-t*t)**.43
        def eaves(x):
            s=span(x)
            return -337.03-1.73*s,-337.03+2.33*s
        lo,hi=eaves(a);elo,ehi=eaves(b)
        # Broken light through a slatted central ribbon; solid folded strips shelter the seats.
        for j,(s,t) in enumerate([(0,.33),(.33,.61),(.73,1)]):
            za,zb=lo+(hi-lo)*s,lo+(hi-lo)*t;zc,zd=elo+(ehi-elo)*s,elo+(ehi-elo)*t
            pts=[v(a,roof_y(a,za),za),v(a,roof_y(a,zb),zb),v(b,roof_y(b,zd),zd),v(b,roof_y(b,zc),zc)]
            g.surface(pts,['68847C','91A196','6B817C'][j],'metal',False,True)
            g.surface([(p-UP*.088) for p in pts[::-1]],'C6AD84','timber')
            for s0,s1 in [(0,3),(1,2)]:
                p,q=pts[s0],pts[s1];g.surface([p,q,q-UP*.088,p-UP*.088],'A5815C','timber')
        if ix%2==0:
            g.beam((a,roof_y(a,lo)-.118,lo),(a,roof_y(a,hi)-.118,hi),.057,.049,'B49367','timber',sides=6)
    for x,z,L in [(40.15,-336.93,2.88),(46.08,-336.9,2.85)]:bench(g,x,height(x,z),z,L)

def make_texture(stage):
    # Original subtle scanned-looking aggregate; deterministic manufacture from mineral grains.
    rng=np.random.default_rng(3582)
    canvas=np.clip(rng.normal(217,10.5,(192,192)),173,246).astype(np.uint8)
    arr=np.stack([canvas,canvas,np.clip(canvas.astype('int16')-2,0,255).astype(np.uint8)],axis=2)
    im=Image.fromarray(arr);d=ImageDraw.Draw(im)
    for i in range(1750):
        x,y=rng.integers(0,192,size=2).tolist();s=int(rng.choice([1,1,1,2,3]));tone=int(rng.integers(132,224))
        d.polygon([(x-s,y),(x,y-s),(x+s,y),(x,y+s//2+1)],fill=(tone,tone,min(255,tone+2)))
    im.save(stage/'aggregate.png')
    im=Image.new('RGB',(128,256));pix=im.load()
    for y in range(256):
        for x in range(128):
            t=int(219+8*math.sin(x*.52+.8*math.sin(y*.095))+7*math.sin(x*.88+y*.018)+rng.normal(0,3))
            pix[x,y]=(t,t,t)
    im.save(stage/'timber.png')
    # Rolled turf has short individual blades and broader clumps. Tile the strokes over
    # both edges so that there are no visible UV seams on the elevated shoulders.
    turf_rng=np.random.default_rng(19043)
    size=256
    z,x=np.mgrid[0:size,0:size]
    broad=7*np.sin(x*math.tau*3/size+.6*np.cos(z*math.tau/size))+5*np.cos((z*2+x)*math.tau/size)
    value=np.clip(192+broad+turf_rng.normal(0.,10.,(size,size)),131,235).astype(np.uint8)
    image=Image.fromarray(np.stack([value,value,value],axis=2))
    pencil=ImageDraw.Draw(image)
    for _ in range(8200):
        x,z=turf_rng.integers(0,size,size=2).tolist()
        azimuth=math.sin(x*math.tau/size)+.6*math.cos(z*math.tau*2/size)+turf_rng.uniform(-.8,.8)
        length=turf_rng.uniform(2.,7.)
        dx,dz=int(math.cos(azimuth)*length),int(math.sin(azimuth)*length)
        tint=int(turf_rng.integers(141,224))
        for u in ([0,-size] if x>size-8 else [0,size] if x<8 else [0]):
            for w in ([0,-size] if z>size-8 else [0,size] if z<8 else [0]):
                pencil.line([(x+u,z+w),(x+u+dx,z+w+dz)],fill=(tint,min(255,tint+3),tint-8))
    image.save(stage/'turf.png')

def build(stage):
    stage.mkdir(exist_ok=True,parents=True)
    target=PROJECT/'assets/v42/gardens';target.mkdir(exist_ok=True,parents=True)
    navdata=read(read('source/v30/navigation/index.json')['normal-C-1F'][6:])
    navigation=unary_union([Polygon(p[0],p[1:]) for p in navdata['walk_polygons']])
    floor=next(d for d in read('source/v32/map-data.json') if d['wing']=='C' and d['label']=='1F')
    parcel=affinity.translate(Polygon(next(i for i in floor['items'] if i['id']=='L-2')['geometry'][0][0]),429,-46)
    walks=[
        curve([(73.25,-343.3),(69.5,-342.4),(65,-340.4),(58,-337.8),(52.1,-336.7),(47.6,-334.65),(43,-334.13)]),
        curve([(43,-334.13),(37,-333.5),(31.6,-334.1),(26.15,-336.7),(23.2,-342),(23.85,-348.2),(26.7,-354),(29.15,-362.15)]),
        curve([(43,-334.13),(48.6,-333.75),(55.8,-330),(63.2,-328.65),(70.6,-327.5),(78,-327.1),(85.7,-324.55),(94.3,-319.1)])]
    walk_polys=[p.buffer(w,quad_segs=9) for p,w in zip(walks,[1.58,1.53,1.45])]
    terrace=affinity.rotate(affinity.scale(Point(43,-334.43).buffer(1,quad_segs=18),8.35,5.20),4)
    plaza=unary_union([terrace,*walk_polys]);edge=plaza.boundary
    def height(x,z):
        d=max(0.,min(1.,(navigation.distance(Point(x,z))-.30)/23.50))
        return .008+(.788*(d*d*(3-2*d)))
    park=Garden(stage);rng=random.Random(42196)
    # Fine porous gravel with two cut-stone edges, forming actual bearing surfaces.
    frame=plaza.difference(plaza.buffer(-.20));inner=plaza.buffer(-.20)
    park.floor(inner,height,'D3BFA0','gravel',res=1.52)
    park.floor(frame,height,'E3D6B7','stone',res=1.52)
    park.floor(terrace.buffer(-.52),lambda x,z:height(x,z)+.012,'C4A379','timber',False,res=1.8)
    # Timber planks, graduated concentric grain; seams are inset and clipped to terrace.
    for x in np.arange(34.,52.,.21):
        seam=box(x-.006,-343,x+.006,-327).intersection(terrace.buffer(-.52))
        if seam.area>.005:park.floor(seam,lambda x,z:height(x,z)+.015,'8A755A','timber',False,res=3.1)
    bank=plaza.buffer(1.5).difference(plaza).difference(navigation)
    def skin(x,z):
        d=plaza.distance(Point(x,z))
        return max(-.006,(height(x,z)-.045)*max(0.,1-d/1.50))
    park.floor(bank,skin,'8F9F68','turf',res=.86)
    park.wall(plaza,lambda x,z:max(-.022,height(x,z)-.072),height,'A89F87',solid=True)
    shelter(park,height)

    # Terraces follow the two bends and shelter. Leave the older planted dry creek untouched.
    beds=[
     ('approach',[(65.8,-348.8),(63,-346.1),(59.7,-343.7),(56.4,-342.65)],2.45,'prairie'),
     ('sun_border',[(62.1,-336.8),(66.3,-335.1),(69.9,-334.5),(73.6,-333.5)],2.05,'heath'),
     ('rain_ridge',[(28.9,-339.8),(32.7,-342.65),(38.7,-343.04),(45.1,-342.6),(49.9,-340.85)],2.68,'grove'),
     ('dry_rill',[(28.7,-330),(33.6,-330.55),(37.5,-330.55)],1.61,'heath'),
     ('east_rill',[(54.7,-327.4),(58.9,-326.75),(64.7,-325.55),(71.2,-324.28),(79,-322.65)],1.58,'brook'),
     ('overlook',[(73,-340.7),(77.2,-336.4),(80.1,-333.1)],2.0,'brook'),
     ('northern_wind',[(29.4,-355.8),(29.1,-351.4),(30,-347.15),(32.25,-345.3)],2.42,'heath'),
     ('western_grove',[(19.3,-348.5),(18.55,-342.9),(19.1,-339.5),(21.55,-336.1)],2.34,'grove'),
     ('cedar_border',[(46.9,-350.9),(50.5,-348.8),(53.15,-347.3)],2.5,'prairie')]
    botanical=[];beds_area=[];occupied=unary_union([plaza.buffer(.78),navigation.buffer(1.85),parcel.buffer(.22)])
    for name,points,w,style in beds:
        shape=rounded_line(points,w).difference(occupied).buffer(-.20).buffer(.20,quad_segs=5)
        for n,p in enumerate(polys(shape)):
            if p.area<3:continue
            p=p.simplify(.06,preserve_topology=True);tierlist=[p]
            if p.area>16:
                tier2=p.buffer(-.74,quad_segs=6);tierlist.extend([s for s in polys(tier2) if s.area>4.])
            level=(.27 if style=='prairie' else .35)
            for i,tier in enumerate(tierlist):
                top=level+(.36 if i else 0.); previous=level if i else .0
                def topfloor(x,z,h=top):return h
                def below(x,z,h=previous):return h-.027
                park.wall(tier,below,topfloor,'B4AB95' if i==0 else 'BDB69F')
                park.floor(tier,topfloor,'655D49','soil',True,res=2.5)
                border=tier.difference(tier.buffer(-.14))
                park.floor(border,lambda x,z,h=top:h+.009,'D0C7AD','stone',False,res=2.5)
            occupied=unary_union([occupied,p.buffer(.35)])
            plantable=p.buffer(-.20);xb,zb,xe,ze=p.bounds
            palette={'prairie':['rush','coneflower','sage','sedge'],'grove':['hydrangea','sedge','sage','rush'],'heath':['sedge','hydrangea','sage','coneflower'],'brook':['rush','sedge','hydrangea','sage']}[style]
            for iz,z in enumerate(np.arange(zb,ze+.1,.80)):
                for x in np.arange(xb,xe+.1,.84):
                    tx=x+(iz%2)*.28+rng.uniform(-.25,.25);tz=z+rng.uniform(-.24,.24);spot=Point(tx,tz)
                    if not plantable.contains(spot) or rng.random()<.16:continue
                    h=level+(.36 if any(s.covers(spot) for s in tierlist[1:]) else 0.)
                    band=math.sin(tx*.66+tz*.49)+.67*math.cos(tx*.39-tz*.63)
                    k=min(3,max(0,int((band+1.69)/.85)))
                    plant=palette[k];sc=rng.uniform(.73,1.18)
                    tint=rng.choice(['FFF9EA','EAE9CE','E4EED9','FFFDF4'])
                    park.plant(plant,tx,h,tz,rng.random()*math.tau,sc,sc*rng.uniform(.90,1.16),tint)
            beds_area.append(p);botanical.append([name,round(p.area,2),len(tierlist),coords(p.exterior.coords)])
            if style in ('grove','heath') and p.area>28:
                # Trees at two noncentral points with natural openings in their silhouettes.
                for f in ([.28,.74] if p.area>57 else [.51]):
                    center=curve(points).interpolate(f,normalized=True);inside=p.buffer(-.47)
                    if not inside.covers(center):continue
                    y=level+(.36 if any(s.covers(center) for s in tierlist[1:]) else 0.)
                    scale=rng.uniform(1.05,1.34)
                    park.plant('serviceberry',center.x,y,center.y,rng.random()*math.tau,scale,scale*rng.uniform(.93,1.11),'FAF5E0')
                    park.beam((center.x,y,center.y),(center.x,y+1.29,center.y),.15,.095,'897C61',sides=8)
                    # A separate narrow real collider protects the multi-trunk base.
                    park.cube((center.x,y+.44,center.y),(.16,.87,.16),'8F816A','timber',True)
    # Dedicated timber seats feed actual agents. Facing is given in Godot +x/+z world axes.
    seats=[]
    for n,(x,z) in enumerate([(40.15,-336.93),(46.08,-336.9)]):
        seats.append({'id':f'C1-RAINCOURT-SEAT-{n+1}', 'p':[x,round(height(x,z)+.012,4),z], 'facing':[0,1],'seat_height':.453})
    write(target/'visitor-seats.json',seats)
    sample=lambda path,spacing:coords([path.interpolate(t).coords[0] for t in np.linspace(0,path.length,math.ceil(path.length/spacing)+1)])
    write(target/'plan.json',{'wing':'C','level':'1F','paths':[sample(p,1.2) for p in walks],'terraces':[coords(terrace.exterior.coords)],
                              'destinations':[{'id':'C1-RAINCOURT','label':'雨庭の木陰テラス','xz':[43,-334.13]}]})
    route=[[round(x,4),round(height(x,z)+.015,4),round(z,4)] for x,z in sample(walks[0],1.29)+sample(walks[1],1.29)[1:]]
    branch=[[round(x,4),round(height(x,z)+.015,4),round(z,4)] for x,z in sample(walks[2],1.29)]
    write(HERE/'walk-routes.json',{'main':route,'east':branch,'seats':seats})
    make_texture(stage)
    prototypes=planting.produce(stage)
    records=[]
    for b in park.cells.values():
        if not b.surfaces:continue
        r=b.write();r['plants']=park.crops.get(b.code,{});records.append(r)
    assert len(seats)==2 and all(navigation.covers(Point(*walk.coords[0])) or navigation.covers(Point(*walk.coords[-1])) for walk in walks)
    max_slope=max(abs(b[1]-a[1])/math.hypot(b[0]-a[0],b[2]-a[2]) for line in [route,branch] for a,b in zip(line,line[1:]))
    assert max_slope<.051
    summary={'native_cells':len(records),'original_l2_m2':round(parcel.area,2),'new_walk_and_terrace_m2':round(plaza.area,2),
             'new_planted_m2':round(unary_union(beds_area).area,2),'centerline_m':[round(line.length,2) for line in walks],
             'min_design_width_m':2.90,'max_computed_gradient':round(max_slope,4),'top_height_m':round(height(43,-334),3),
             'tiers':[[x[0],x[1],x[2]] for x in botanical], 'plants':{p['id']:sum(len(c.get(p['id'],[])) for c in park.crops.values()) for p in prototypes if not p['id'].endswith('_distance')},
             'triangles_high':sum(r['triangles'] for r in records),'plant_mesh_triangles':{p['id']:p['triangles'] for p in prototypes}}
    write(stage/'geometry.json',{'cells':records,'species':prototypes})
    write(stage/'layout-evidence.json',summary)
    print(json.dumps(summary,indent=1))

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('staging',type=Path)
    build(parser.parse_args().staging)
