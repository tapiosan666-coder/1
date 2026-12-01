"""Fit business service counters to open retail floor, then sample the actual sales surface in Godot."""
from pathlib import Path
import json,math,sys
from collections import defaultdict
from shapely.geometry import shape,Polygon,Point,LineString
from shapely import STRtree
from shapely.prepared import prep
root=Path(__file__).resolve().parents[2];sys.path.insert(0,str(root/'authoring/v37'))
from fit_departments import obb,world_line
import zstandard
def read(name):
 d=(root/name).read_bytes()
 if d[:2]==b'FY':d=zstandard.ZstdDecompressor().decompress(d[8:])
 return json.loads(d)
plan=read('source/v294/retail-plan.json.zst');older=read('source/v36/store-studios.json');by_id={s['id']:s for s in read('source/v37/departments.json')}
legacy=defaultdict(list); tills=defaultdict(list)
for r in plan['fixtures']:
 if not r.get('footprint'):continue
 sid=r['store_id'];legacy[sid].append(shape(r['footprint']).buffer(.17))
 if 'checkout' in r['role'] or 'cash' in r['role']:
  tills[sid].append([r['p'][0],r['p'][2],math.atan2(*r['n']),r['id']])
for s in read('source/v32/sales-design.json')['stores']:
 sid=s['id'];legacy[sid].append(shape(s['protected']).buffer(.08))
 for f in s['placements']:
  legacy[sid].append(shape(f['footprint']).buffer(.17))
  if any(t in (f['role']+' '+f['asset']).lower() for t in ['checkout','register','cashier','cashwrap','payment','service_counter']):
   tills[sid].insert(0,[f['p'][0],f['p'][2],f['yaw'],f['id']])
for s in older:
 for f in s['placements']:legacy[s['id']].append(obb(f['p'],f['yaw'],f['width'],1.04,.18))
for file in ['dining-programs','anchor-programs']:
 d=read('source/v36/'+file+'.json')
 for s in d['rooms']:
  for f in s['placements']:
   for b in d['models'][f['program']]['solids']:
    x,y,z=f['p'];a=f['yaw'];dx,_,dz=b['p'];legacy[s['id']].append(obb([x+dx*math.cos(a)+dz*math.sin(a),z-dx*math.sin(a)+dz*math.cos(a)],a+b['yaw'],b['size'][0],b['size'][2],.28))
for f,k in [('authoring/v36/audit/shop-routes.json','id'),('source/v21/store-walk-routes.json','store_id')]:
 for r in read(f):
  pts=world_line(r['points'])
  if len(pts)>1:legacy[r[k]].append(LineString(pts).buffer(.88))
for s in by_id.values():
 for x,z,a,w,d,*_ in s['sites']:legacy[s['id']].append(obb([x,z],a,w,d,.21))
for s in read('source/v38/room-plan.json'):
 for x,z,a,w,d,*_ in s['suites']:legacy[s['id']].append(obb([x,z],a,w,d,.21))
for sid,_,p,n in read('source/v37/wall-bays.json'):legacy[sid].append(obb([p[0]+n[0]*.23,p[2]+n[1]*.23],math.atan2(*n),1.65,.52,.15))
people=defaultdict(list)
for n in read('source/v19/shoppers.json')['people']:
 for k in ['route','path']:
  pts=world_line(n.get(k,[]))
  if len(pts)>1:people[n['wing'],n['floor']].append(LineString(pts).buffer(1.15))
 for k in ['p','seat_point','home_point','stand_point']:
  if k in n:people[n['wing'],n['floor']].append(Point(n[k][0],n[k][-1]).buffer(1.16))
shafts=read('assets/v30/world/context.json')['manifest']['escalators']
rows=[]
# A few occupied small shops have no perimeter run. Check a compact freestanding service lectern there.
second_pass=len(sys.argv)>1
prior_sites={r["id"] for r in read("source/v39retail/stations.json")} if second_pass else set()
def add_candidate(s,geom,prepared,tree,door,x,z,nx,nz,a,w,spacing,candidates):
 # A customer can stand in front of the case and approach in the remaining aisle.
 d=.65 if w>1.1 else .48
 body=obb([x,z],a,w+.07,d+.07)
 access=obb([x+nx*(d/2+.59),z+nz*(d/2+.59)],a,min(.85,w),1.03)
 if not prepared.covers(body) or not prepared.covers(access):return
 if len(tree.query(body,predicate='intersects')) or len(tree.query(access,predicate='intersects')):return
 dist=door.distance(Point(x,z));score=w+min(dist,19)*.071
 candidates.append((score,[round(v,4) for v in [x,z,a,w,d]],Point(x,z)))
for s in plan['stores']:
 if second_pass and s['id'] in prior_sites:continue
 sid=s['id'];existing=by_id[sid];floor=shape(s['sales_world']).buffer(0);door=Point(s['entry_world']);safe=prep(floor.buffer(-.035));obs=legacy[sid]+people[s['wing'],s['floor']]+[door.buffer(2.2),shape(s['protected_aisles_world']).buffer(.09)]
 if s.get('backroom_world'):obs.append(shape(s['backroom_world']).buffer(.18))
 for es in shafts:
  x,_,z=es['c'];u,v=es['u'];half=es['run_m']*.5+3.2
  if es['low_y']-.7<=s['height']<=es['high_y']+.6:obs.append(LineString([(x-u*half,z-v*half),(x+u*half,z+v*half)]).buffer(2.0))
 tree=STRtree(obs);candidates=[]
 parts=floor.geoms if hasattr(floor,'geoms') else [floor]
 for part in parts:
  if not hasattr(part,'exterior'):continue
  for ring in [part.exterior,*part.interiors]:
   coords=list(ring.coords)
   for u,v in zip(coords,coords[1:]):
    length=math.dist(u,v)
    if length<1.05:continue
    tx,tz=(v[0]-u[0])/length,(v[1]-u[1])/length;nx,nz=-tz,tx
    if not floor.covers(Point((u[0]+v[0])*.5+.065*nx,(u[1]+v[1])*.5+.065*nz)):nx,nz=-nx,-nz
    a=math.atan2(nx,nz);count=max(1,math.ceil(length/1.5))
    for i in range(count):
     off=length*(i+.5)/count
     for w in [1.92,1.36,.88]:
      if length<w+.08:continue
      offset=.56 if w>1.1 else .42
      x=u[0]+off*tx+nx*offset;z=u[1]+off*tz+nz*offset
      before=len(candidates);add_candidate(s,floor,safe,tree,door,x,z,nx,nz,a,w,length,candidates)
      if len(candidates)>before:break
 if second_pass:
  bounds=floor.bounds
  for ix in range(math.floor(bounds[0]),math.ceil(bounds[2])+1):
   for iz in range(math.floor(bounds[1]),math.ceil(bounds[3])+1):
    x=ix+.31;z=iz+.29
    if not safe.contains(Point(x,z)):continue
    toward=math.atan2(door.x-x,door.y-z)
    for a in [toward,toward+math.pi/2,toward-math.pi/2]:
     nx,nz=math.sin(a),math.cos(a);foot=obb([x,z],a,.57,.46)
     access=obb([x+nx*.86,z+nz*.86],a,.70,1.05)
     if safe.covers(foot) and safe.covers(access) and not len(tree.query(foot,predicate='intersects')) and not len(tree.query(access,predicate='intersects')):
      candidates.append((min(door.distance(Point(x,z)),12)*.085,[round(x,3),round(z,3),round(a,4),.53,.42],Point(x,z)));break
  for f in plan['fixtures']:
   if f['store_id']==sid and f.get('role')!='checkout':tills[sid].append([f['p'][0],f['p'][2],math.atan2(*f['n']),f['id']])
 limit=1 if floor.area<240 else (2 if floor.area<1500 else 4)
 picked=[]
 for _,bay,pt in sorted(candidates,key=lambda c:-c[0]):
  if any(pt.distance(q[1])<3.15 for q in picked):continue
  picked.append((bay,pt))
  if len(picked)>=max(4,limit*4):break
 rows.append(dict(id=sid,category=existing['category'],wing=s['wing'],floor=s['floor'],y=s['height'],limit=limit, floor_sites=[c for c,_ in picked], checkout=tills[sid],seed=existing['seed']))
(Path(sys.argv[1]) if second_pass else root/'source/v39retail/candidates.json').write_text(json.dumps(rows,separators=(',',':')))
print('Service candidate stores',sum(bool(r['floor_sites'])for r in rows),'sites',sum(len(r['floor_sites'])for r in rows),'checkout hosts',sum(bool(r['checkout'])for r in rows),flush=True)
