"""Lay out occupied departments, circulation and ceiling rafts inside the existing tenancies."""
import json, math, sys, zlib
from collections import defaultdict
from pathlib import Path
from shapely import affinity, STRtree
from shapely.geometry import Point, Polygon, LineString, shape
from shapely.prepared import prep
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'authoring/v37'))
from fit_departments import read, obb, world_line
retail=read('source/v294/retail-plan.json.zst')
stores={r['id']:r for r in read('source/v37/departments.json')}
faces={r['store_id']:r for r in read('source/v17/brands.json')}
obstacles=defaultdict(list)
for r in retail['fixtures']:
 if r.get('footprint'):obstacles[r['store_id']].append(shape(r['footprint']).buffer(.42))
for s in read('source/v32/sales-design.json')['stores']:
 for f in s['placements']:obstacles[s['id']].append(shape(f['footprint']).buffer(.43))
 obstacles[s['id']].append(shape(s['protected']).buffer(.16))
for s in read('source/v36/store-studios.json'):
 for f in s['placements']:obstacles[s['id']].append(obb(f['p'],f['yaw'],f['width'],1.05,.5))
for s in stores.values():
 for x,z,a,w,d,v in s['sites']:obstacles[s['id']].append(obb([x,z],a,w,d,.45))
for fi in ['dining-programs','anchor-programs']:
 data=read('source/v36/'+fi+'.json')
 for s in data['rooms']:
  for f in s['placements']:
   for b in data['models'][f['program']]['solids']:
    dx,_,dz=b['p'];a=f['yaw'];x,y,z=f['p'];pt=[x+math.cos(a)*dx+math.sin(a)*dz,z-math.sin(a)*dx+math.cos(a)*dz]
    obstacles[s['id']].append(obb(pt,a+b['yaw'],b['size'][0],b['size'][2],.4))
for f,k in [('authoring/v36/audit/shop-routes.json','id'),('source/v21/store-walk-routes.json','store_id')]:
 for r in read(f):
  pts=world_line(r['points'])
  if len(pts)>1:obstacles[r[k]].append(LineString(pts).buffer(1.02))
npcs=defaultdict(list)
for n in read('source/v19/shoppers.json')['people']:
 pts=[(n[k][0],n[k][-1]) for k in ['p','seat_point','home_point','stand_point'] if k in n]
 for k in ['route','path']:
  if n.get(k):pts+=world_line(n[k])
 if pts:npcs[n['wing'],n['floor']].append((Point(pts[0]) if len(pts)==1 else LineString(pts)).buffer(1.35))
es=read('assets/v30/world/context.json')['manifest']['escalators']
def rounded(p):return [round(i,3) for i in p]
allstores=[]
for s in retail['stores']:
 sid=s['id'];d=stores[sid];seed=d['seed'];brand=faces[sid];y=d['y'];cat=d['category'];area=d['area']
 # Three merchandising assumptions in the game. Assortment width, occupancy
 # and aisle spacing follow positioning; they are independent of actual prices.
 tier=0 if cat in ('food','pharmacy','toy','arcade') else (2 if cat in ('gallery','accessories','optics','beauty') else (seed//11+int(d['wing']=='A'))%3)
 surf=shape(s['sales_world']).buffer(0); safe=prep(surf.buffer(-.29)); bounds=surf.bounds
 ent=Point(s['entry_world']);nx,nz=brand['normal'];yaw=math.atan2(nx,nz)
 a,b=math.cos(yaw),math.sin(yaw)
 def world(u,v):return (u*a+v*b,-u*b+v*a)
 def local(x,z):return (x*a-z*b,x*b+z*a)
 obs=obstacles[sid]+npcs[d['wing'],d['floor']]+[shape(s['protected_aisles_world']).buffer(.25),ent.buffer(2.35)]
 if s.get('backroom_world'):obs.append(shape(s['backroom_world']).buffer(.5))
 for e in es:
  if e['low_y']-1<=y<=e['low_y']+e['rise_m']+1:
   x,_,z=e['c'];u,v=e['u'];l=e['run_m']*.5+3.7;obs.append(LineString([(x-u*l,z-v*l),(x+u*l,z+v*l)]).buffer(2.))
 tree=STRtree(obs); corners=[local(x,z) for x in (bounds[0],bounds[2]) for z in (bounds[1],bounds[3])]
 u0,v0=map(min,zip(*corners));u1,v1=map(max,zip(*corners))
 positions=[];selected=[]; front=local(ent.x,ent.y)
 gallery=[]; spacing=[4.25,4.72,5.15][tier]
 for i in range(math.floor(u0/spacing),math.ceil(u1/spacing)+1):
  for j in range(math.floor(v0/spacing),math.ceil(v1/spacing)+1):
   u=(i+(seed%7)*.11)*spacing;v=(j+((seed//13)%7)*.09)*spacing;x,z=world(u,v)
   if not safe.contains(Point(x,z)):continue
   distance=ent.distance(Point(x,z))
   if distance<2.35:continue
   # Central suite plus a usable space in front for browsing or sitting.
   for w,deep in [(5.4,3.65),(3.95,3.0),(2.65,2.32)]:
    foot=obb([x,z],yaw,w,deep)
    if not safe.contains(foot) or len(tree.query(foot,predicate='intersects')):continue
    rank=w*2+min(distance,25)*.10+((i*37+j*71+seed)%23)*.065
    positions.append((rank,x,z,w,deep,foot,i,j));break
 for rank,x,z,w,dep,foot,i,j in sorted(positions,key=lambda r:-r[0]):
  clearance=foot.buffer((.88,1.15,1.46)[tier],join_style='mitre')
  if any(clearance.intersects(f) for f in selected):continue
  selected.append(foot);gallery.append(rounded((x,z,yaw,w,dep,(seed+i*31+j*17)%3)))
  if len(gallery)>=max(1,min(34,math.ceil(area/(54,76,98)[tier]))):break
 # A tenant-wide bay system on a store-aligned local grid. Record only panels
 # wholly inside sales polygons, before measuring the soffit across each bay.
 roof=[]
 if d['floor']!='RF':
  sx=7.2 if area>900 else 5.2;sz=6.6 if area>600 else 4.75
  for i in range(math.floor(u0/sx),math.ceil(u1/sx)+1):
   for j in range(math.floor(v0/sz),math.ceil(v1/sz)+1):
    x,z=world((i+.5)*sx,(j+.5)*sz)
    if safe.contains(obb([x,z],yaw,sx-.52,sz-.58)):roof.append(rounded((x,z,yaw,sx-.52,sz-.58,(i+j+seed)%4)))
 if not roof and area>18 and d['floor']!='RF':
  r=surf.representative_point()
  if safe.contains(obb([r.x,r.y],yaw,2.8,1.8)):roof.append(rounded((r.x,r.y,yaw,2.8,1.8,0)))
 allstores.append({'id':sid,'wing':d['wing'],'floor':d['floor'],'y':y,'category':cat,'tier':tier,'suites':gallery,'ceiling':roof})
out=ROOT/'source/v38/room-plan.json';out.write_text(json.dumps(allstores,separators=(',',':'))); print('suites',sum(len(s['suites']) for s in allstores),'shops',sum(bool(s['suites']) for s in allstores),'ceiling',sum(len(s['ceiling']) for s in allstores))
