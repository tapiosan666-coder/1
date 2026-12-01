"""Locate existing atria/bridges and bench footprints supplying supports for overhead work."""
from pathlib import Path
import json,math
from shapely import affinity,unary_union
from shapely.geometry import Polygon,Point,box,LineString
r=Path(__file__).resolve().parents[2];read=lambda f:json.loads((r/f).read_text()); origin=read('source/scene-manifest.json')['world_origin_xz']
polys=lambda rings:unary_union([Polygon(v[0],v[1:]).buffer(0) for v in rings if v and len(v[0])>=3])
m=read('source/v30/map-data.json');attempts=[];es=read('assets/v30/world/context.json')['manifest']['escalators']
for floor in m[:15]:
 w=floor['wing']
 if w not in 'AB' or floor['label']!='1F':continue
 upper=next(f for f in m[:15] if f['wing']==w and f['label']=='2F')
 wells=unary_union([polys(q['geometry']) for q in upper['items'] if q['kind']=='吹抜'])
 for zone in [q for q in floor['items'] if q['kind']=='広場']:
  xy=zone['point']; nearest=min((q for q in upper['items'] if q['kind']=='吹抜'), key=lambda q:polys(q['geometry']).distance(Point(*xy)));well=polys(nearest['geometry'])
  if well.distance(Point(*xy))>60:continue
  cx,cz=well.representative_point().coords[0];idx=0
  for d in [0,4,-4,8,-8]:
   for e in [0,4,-4,8,-8]:
    x,z=cx+d,cz+e
    yaw=0.32 if w=='A' else -.43
    shape=affinity.translate(affinity.rotate(box(-3.1,-1.45,3.1,1.45),-yaw,use_radians=True),x,z)
    if not wells.buffer(-.65).contains(shape):continue
    world=affinity.translate(shape,-origin[0],-origin[1])
    safe=True
    for a in es:
     px,_,pz=a['c'];ux,uz=a['u'];h=a['run_m']/2+1
     if world.intersects(LineString([(px-ux*h,pz-uz*h),(px+ux*h,pz+uz*h)]).buffer(1.95)):safe=False;break
    if not safe:continue
    attempts.append(['atrium',w,zone['id'],x-origin[0],z-origin[1],0,yaw]);idx+=1
bridges={}
for obj in read('source/v36/public-courts.json'):
 if 'threshold' not in obj['zone']:continue
 name=obj['zone'].split('-')[0];bridges.setdefault((name,obj['floor']),[]).append(obj)
for (name,level),pair in bridges.items():
 if len(pair)!=2:continue
 a,b=pair;pa=a['p'];pb=b['p'];dx=pb[0]-pa[0];dz=pb[2]-pa[2];length=math.hypot(dx,dz);yaw=math.atan2(dx,dz)
 # Preserve both pre-existing arrival assemblies and their suspended bilingual placards.
 number=max(2,int(length/10))
 for i in range(number):
  t=(i+.5)/number; t=(5+(length-10)*t)/length
  x,z=pa[0]+dx*t,pa[2]+dz*t
  attempts.append(['bridge',a['wing'] if t<.5 else b['wing'],f'{name}-{level}-{i}',x,z,pa[1],yaw])
shade=[]
for row in read('source/v38/seating-support.json'):
 w,f,y,x,z,a,_,_,_,_,fy=row
 if f!='RF' and not (w=='C' and f=='1F'):continue
 # Retain long, exposed view corridors and leave groups of open/uncovered seats between shade structures.
 if any((sx-x)**2+(sz-z)**2<33**2 for sw,sf,sx,sz in shade if (sw,sf)==(w,f)):continue
 shade.append((w,f,x,z))
 attempts.append(['shade',w,f'{w}-{f}-{len(shade)}',x,z,fy,a])
(r/'source/v39architecture/landmark-sites.json').write_text(json.dumps(attempts,separators=(',',':')));print('attempts',len(attempts),len(shade))
