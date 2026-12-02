"""Choose rest and meeting bays along active shopping edges; reserve entrances, through routes and shafts."""
import json,math,random
from collections import defaultdict
from pathlib import Path
from shapely import unary_union,STRtree,affinity
from shapely.geometry import Point,Polygon,LineString,box,shape
from shapely.prepared import prep
root=Path(__file__).resolve().parents[2]
def read(name):return json.loads((root/name).read_text())
def polygons(rings):return [Polygon(r[0],r[1:]).buffer(0) for r in rings if len(r[0])>=3]
def oriented(x,z,a,w,d):return affinity.translate(affinity.rotate(box(-w*.5,-d*.5,w*.5,d*.5),-a,use_radians=True,origin=(0,0)),x,z)
plans=read('source/v37/departments.json');routes=read('source/v30/main-routes.json');shoppers=read('source/v19/shoppers.json')['people']
shafts=read('assets/v30/world/context.json')['manifest']['escalators']
courts=read('source/v36/public-courts.json');cats=['book','home','cafe','restaurant','food','apparel'];index=read('source/v30/navigation/index.json');out=[]
for wing in 'ABC':
 for level in ['B1','1F','2F','3F','RF']:
  nav=read(index[f'normal-{wing}-{level}'][6:]);ys=nav['height'];stores=[s for s in plans if (s['wing'],s['floor'])==(wing,level)]
  if not stores:continue
  # Customer/shop barycentres and controls share world x/z. Preserve the public side of an edge.
  pub=unary_union(polygons(nav['walk_polygons'])).difference(unary_union([g for s in stores for g in polygons(s['plots'])]))
  reserve=[Point(*s['entry']).buffer(4.8) for s in stores]
  for r in routes:
   if (r['wing'],r['floor'])==(wing,level):reserve.append(LineString([(q[0],q[-1]) for q in r['points']]).buffer(1.65))
  for e in shafts:
   if e['low_y']-.2<=ys<=e['high_y']+.2:
    x,_,z=e['c'];dx,dz=e['u'];m=e['run_m']*.5+3.5;reserve.append(LineString([(x-dx*m,z-dz*m),(x+dx*m,z+dz*m)]).buffer(3.2))
  for n in shoppers:
   if (n['wing'],n['floor'])!=(wing,level):continue
   for key in ['route','path']:
    if len(n.get(key,[]))>=2:reserve.append(LineString([(q[0],q[-1]) for q in n[key]]).buffer(1.45))
   for key in ['p','seat_point','home_point','stand_point']:
    if key in n:reserve.append(Point(n[key][0],n[key][-1]).buffer(1.55))
  for b in read('source/v16/commons.json')['pads']:
   if abs(b.get('y',0)-ys)<.5:reserve.append(shape(b['geometry']).buffer(1.1))
  for c in courts:
   if (c['wing'],c['floor'])==(wing,level):
    p=c['p'];reserve.append(Point(p[0],p[2]).buffer(min(c['size'])*.48))
  available=prep(pub.difference(unary_union(reserve)));whole=prep(pub)
  entry_points=[Point(*s['entry']) for s in stores];nearest=STRtree(entry_points)
  markers=[Point(c['p'][0],c['p'][2]) for c in courts if (c['wing'],c['floor'])==(wing,level)]
  candidates=[]
  components=list(pub.geoms) if hasattr(pub,'geoms') else [pub]
  for comp in components:
   if not hasattr(comp,'exterior') or comp.area<65:continue
   for ring in [comp.exterior,*comp.interiors]:
    if ring.length<7:continue
    for k in range(int(ring.length//3.7)):
     u=2.1+k*3.7;edge=ring.interpolate(u);a=ring.interpolate(max(0,u-.9));b=ring.interpolate(min(ring.length,u+.9));dx,dz=b.x-a.x,b.y-a.y;l=math.hypot(dx,dz)
     if l<1.61:continue
     # Smooth edge has a single customer-facing normal; reject short corner fillets.
     for side in [-1,1]:
      nx,nz=side*(-dz/l),side*dx/l;x,z=edge.x+nx*1.14,edge.y+nz*1.14;yaw=math.atan2(nx,nz)
      footprint=oriented(x,z,yaw,3.9,1.57)
      if not available.contains(footprint) or not whole.contains(oriented(x+nx*2.74,z+nz*2.74,yaw,4.25,3.75)):continue
      p=Point(x,z);j=int(nearest.nearest(p));de=p.distance(entry_points[j]);dm=min((p.distance(m) for m in markers),default=75)
      if min(de,dm)>57:continue
      score=min(30,dm)*.7+min(25,abs(de-9))*.56
      candidates.append((score,x,z,yaw,stores[j]['id']))
  used=[]
  for _,x,z,a,sid in sorted(candidates):
   if any(math.hypot(x-u,z-v)<(16 if level in ['1F','RF'] else 20) for u,v in used):continue
   used.append((x,z));out.append([wing,level,ys,round(x,3),round(z,3),round(a,4),3.9,1.57,len(used)%3,sid])
# Move the full reading-gallery seating group into its surveyed public alcove.
# The candidate at the west stair touches the lower flight's normal walk-off line.
for bay in out:
 if bay[:5]==['A','2F',5.525,335.137,38.39] and bay[9]=='A2F-045':
  bay[3:5]=[351.0,32.0]
(root/'source/v38/seating-plan.json').write_text(json.dumps(out,separators=(',',':')))
print('Public edge group candidates',len(out),flush=True)
