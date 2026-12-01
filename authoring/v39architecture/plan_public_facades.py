"""Measure public-facing lengths of coplanar opaque fabric on the shipping normal-mode building."""
import collections, hashlib, json, math, sys
from pathlib import Path
import numpy as np
from shapely import unary_union, affinity
from shapely.geometry import Polygon, LineString, Point, box
from shapely.prepared import prep
ROOT=Path(__file__).resolve().parents[2]
read=lambda f:json.loads((ROOT/f).read_text())
origin=read('source/scene-manifest.json')['world_origin_xz']
raw=np.fromfile(sys.argv[1],dtype='<f4').reshape(-1,12)
polygons=lambda rings:unary_union([Polygon(r[0],r[1:]).buffer(0) for r in rings if len(r[0])>2])
maps=read('source/v30/map-data.json')[:15];brands=read('source/v17/brands.json');courts=read('source/v36/public-courts.json')
floors={};ppts={}
for floor in maps:
 wing,level,height=floor['wing'],floor['label'],floor['height'];store=[s for s in brands if (s['wing'],s['floor'])==(wing,level)]
 public=affinity.translate(polygons(floor['public']),-origin[0],-origin[1])
 # Verified balcony and roof-edge public areas can extend beyond the map's general corridor fill.
 nav=read(read('source/v30/navigation/index.json')[f'normal-{wing}-{level}'][6:])
 shops=[polygons(s['plots']) for s in read('source/v37/departments.json') if (s['wing'],s['floor'])==(wing,level)]
 available=polygons(nav['walk_polygons']).difference(unary_union(shops))
 limit=public.buffer(4.0).intersection(available)
 tenant_area=prep(unary_union(shops).buffer(-.25))
 obstacles=[]
 for s in store:
  x,_,z=s['sign_position'];normal=s['normal'];t=(normal[1],-normal[0]);w=s.get('max_width_m',5)/2+.55
  obstacles.append(LineString([(x-t[0]*w,z-t[1]*w),(x+t[0]*w,z+t[1]*w)]).buffer(.72))
 for a in floor['items']:
  if a['kind'] in ['トイレ','階段','EV','エスカレーター','出入口','設備','未承認構造']:
   part=affinity.translate(polygons(a['geometry']),-origin[0],-origin[1]);obstacles.append(part.buffer(.65))
 for c in courts:
  if (c['wing'],c['floor'])!=(wing,level) or not c.get('wall'):continue
  w=c['wall'];x,_,z=w['p'];nx,_,nz=w['n']
  # Protect wall-mounted displays and fabricated v36 wall strips.
  extent=w.get('cladding',{});l=extent.get('l',-w['width']/2)-.15;r=extent.get('r',w['width']/2)+.15
  obstacles.append(LineString([(x+nz*l,z-nx*l),(x+nz*r,z-nx*r)]).buffer(.32))
 floors[wing,level]=(height,prep(limit),prep(unary_union(obstacles)),limit.bounds,tenant_area)
for idx,t in enumerate(raw):
 verts=t[:9].reshape(3,3);nx,nz=t[9:11]
 deg=round(math.atan2(nx,nz),4); n=np.array([math.sin(deg),math.cos(deg)]);tan=np.array([n[1],-n[0]]); xz=verts[:,[0,2]]
 d=round(float(np.mean(xz@n)),2)
 uv=np.column_stack((xz@tan,verts[:,1])).round(3)
 if np.ptp(uv[:,0])<.09:continue
 poly=Polygon(uv);ppts.setdefault((deg,d),[]).append(poly)
def spans(sets):
 if sets.geom_type=='LineString':return [sets]
 return [g for g in getattr(sets,'geoms',[]) if g.geom_type=='LineString']
rows=[]; faces=0
for (ang,d),p in ppts.items():
 complete=unary_union(p);minu,bottom,maxu,top=complete.bounds
 if maxu-minu<4.4:continue
 nx,nz=math.sin(ang),math.cos(ang);tx,tz=nz,-nx
 def pos(u,dep=0):return (nx*(d+dep)+tx*u,nz*(d+dep)+tz*u)
 for (wing,level),(y,public,obstacles,bounds,tenant_area) in floors.items():
  low=y+.48; high=y+3.05
  if low<=bottom or high>=top:continue
  # All points across the projected relief rectangle must lie in the opaque triangle union.
  for seg in spans(complete.intersection(LineString([(minu-1,(low+high)*.5),(maxu+1,(low+high)*.5)]))):
   if seg.is_empty or seg.length<4.45:continue
   beg=seg.bounds[0]+.12;end=seg.bounds[2]-.12
   if end-beg<4.45:continue
   xx,zz=pos(beg);xx2,zz2=pos(end)
   if max(xx,xx2)<bounds[0]-3 or min(xx,xx2)>bounds[2]+3 or max(zz,zz2)<bounds[1]-3 or min(zz,zz2)>bounds[3]+3:continue
   steps=math.ceil((end-beg)/.86);step=(end-beg)/steps; run=[]
   for i in range(steps+1):
    u=beg+(i+.5)*step; ok=False
    if i<steps:
     x,z=pos(u); xx,zz=pos(u,.93)
     # Require open customer-side room and keep labels, existing glazing, door clearances and service entries.
     ok=any(public.contains(Point(*pos(u,h))) and public.contains(Point(*pos(u,h+.64))) and not tenant_area.intersects(LineString([pos(u,.11),pos(u,h)])) for h in [.8,1.78,2.65,3.6]) and not obstacles.intersects(LineString([pos(u,-.12),pos(u,.72)])) and complete.covers(box(u-step*.496,low,u+step*.496,high))
    if ok:
     run.append(u);continue
    if not run:continue
    l=run[0]-step*.49+.13;r=run[-1]+step*.49-.13;run=[]
    ln=r-l
    if ln<4.35:continue
    # Compose complete elevations into related but differently proportioned groups.
    seed=int.from_bytes(hashlib.blake2b(f'{wing}{level}{round(l)}{round(d)}'.encode(),digest_size=4).digest(),'little')
    parts=max(1,math.ceil(ln/24.2));margin=.12 if parts==1 else .50
    for j in range(parts):
     a=l+ln*j/parts+margin;b=l+ln*(j+1)/parts-margin
     if b-a<4.:continue
     if not complete.covers(box(a,low,b,high)):continue
     x,z=pos((a+b)*.5);rows.append([wing,level,round(y,3),round(x,3),round(z,3),round(ang,5),round(b-a,3),round(low-y,3),round(high-y,3),seed%1000000+j])

out=ROOT/'source/v39architecture/facades.json'; out.write_text(json.dumps(rows,separators=(',',':')))
print('Opaque wall elevations',len(rows),'metres',round(sum(a[6] for a in rows)),collections.Counter((r[0],r[1]) for r in rows))
