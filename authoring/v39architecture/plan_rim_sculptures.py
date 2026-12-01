"""Find slab-bearing positions around the actual upper-floor openings for suspended public art."""
from pathlib import Path
from shapely import unary_union
from shapely.geometry import Polygon,Point,LineString
import json, math
root=Path(__file__).resolve().parents[2]; read=lambda f:json.loads((root/f).read_text())
maps=read('source/v30/map-data.json')[:15];ox,oz=read('source/scene-manifest.json')['world_origin_xz']
polys=lambda rings:unary_union([Polygon(r[0],r[1:]).buffer(0) for r in rings if r and len(r[0])>=3])
es=read('assets/v30/world/context.json')['manifest']['escalators']
result=[]
for f in maps:
 if f['label'] not in ['2F','3F'] or f['wing']not in 'AB':continue
 floor0=next(g for g in maps if g['wing']==f['wing'] and g['label']=='1F');plazas=[q for q in floor0['items'] if q['kind']=='広場'];upper=polys(f['floor']);public=polys(f['public'])
 for it in [q for q in f['items'] if q['kind']=='吹抜']:
  well=polys(it['geometry'])
  if well.area<200:continue
  b=well.boundary
  if b.geom_type!='LineString':continue
  key=min(plazas,key=lambda q:well.distance(Point(*q['point'])))['id']
  sites=[]
  for i in range(1,int(b.length/1.7)):
   u=i*1.7;a,c=b.interpolate(u-1.65),b.interpolate(u+1.65);dx,dz=c.x-a.x,c.y-a.y;ln=math.hypot(dx,dz)
   if ln<3.18:continue
   edge=b.interpolate(u);tx,tz=dx/ln,dz/ln
   for sign in [-1,1]:
    nx,nz=-tz*sign,tx*sign;x,z=edge.x-nx*.7,edge.y-nz*.7
    if not well.contains(Point(x+nx*2.45,z+nz*2.45)) or upper.distance(Point(x,z))>.04:continue
    yaw=math.atan2(nx,nz);tx,tz=nz,-nx
    if not all(upper.contains(Point(x+q*tx+v*nx,z+q*tz+v*nz)) for q in [-1.85,1.85]for v in [-.36,.24]):continue
    if not all(well.contains(Point(x+q*tx+nx*1.9,z+q*tz+nz*1.9)) for q in [-1.4,0,1.4]):continue
    wx,wz=x-ox,z-oz;clear=True
    for sh in es:
     px,_,pz=sh['c']; ax,az=sh['u'];h=sh['run_m']/2+1.7
     if LineString([(px-ax*h,pz-az*h),(px+ax*h,pz+az*h)]).distance(Point(wx+nx,wz+nz))<4.5:clear=False;break
    if clear:sites.append([f['wing'],f['label'],key,round(wx,3),round(wz,3),f['height'],round(yaw,5)])
  seen=[]
  for s in sorted(sites,key=lambda v:abs(v[6])+abs(v[3])*.0001):
   if any(math.hypot(s[3]-u[3],s[4]-u[4])<6.4 for u in seen):continue
   seen.append(s);result.append(s)
(root/'source/v39architecture/rim-options.json').write_text(json.dumps(result,separators=(',',':')));print('rim options',len(result))
