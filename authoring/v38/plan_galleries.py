"""Fit public ceiling sections to the navigation floor, subtracting tenants, wells and existing canopies."""
from collections import defaultdict
from pathlib import Path
import json,math
from shapely import unary_union
from shapely.geometry import Polygon,Point,box
from shapely.prepared import prep
from shapely.strtree import STRtree
from shapely import affinity
base=Path(__file__).resolve().parents[2]
def read(f):return json.loads((base/f).read_text())
tenants=read('source/v37/departments.json');faces={r['store_id']:r for r in read('source/v17/brands.json')}
index=read('source/v30/navigation/index.json');courts=read('source/v36/public-courts.json')
output=[]
for wing in 'ABC':
 for f in ['B1','1F','2F','3F','RF']:
  nav=read(index[f'normal-{wing}-{f}'][6:]);y=nav['height']
  polygons=lambda x:[Polygon(r[0],r[1:]).buffer(0) for r in x if r and len(r[0])>2]
  walls=[s for s in tenants if (s['wing'],s['floor'])==(wing,f)]
  if not walls:continue
  outline=unary_union(polygons(nav['walk_polygons']));cuts=[]
  for s in walls:cuts.extend(polygons(s['plots']))
  for c in courts:
   if c['wing']==wing and c['floor']==f:cuts.append(Point(c['p'][0],c['p'][2]).buffer(min(5.,max(c['size'])*.52)))
  shell=outline.difference(unary_union(cuts)).buffer(-.28)
  if shell.is_empty:continue
  safe=prep(shell);xmin,zmin,xmax,zmax=shell.bounds
  pts=[Point(*s['entry']) for s in walls];closest=STRtree(pts);blocks=[];taken=set()
  for j in range(math.floor(zmin/7),math.ceil(zmax/7)+1):
   for i in range(math.floor(xmin/7),math.ceil(xmax/7)+1):
    x,z=i*7+.6*(j%2),j*7;pt=Point(x,z)
    if not safe.contains(pt):continue
    wall=walls[int(closest.nearest(pt))];nx,nz=faces[wall['id']]['normal'];angle=math.atan2(nx,nz)
    for w,d in [(6.10,5.25),(5.25,3.05),(3.65,1.75)]:
     a=affinity.translate(affinity.rotate(box(-w/2,-d/2,w/2,d/2),-angle,origin=(0,0),use_radians=True),x,z)
     if not safe.contains(a):continue
     k=math.floor(x/10),math.floor(z/10)
     if any(a.intersects(other) for cell,other in blocks[-20:] if abs(k[0]-cell[0])<=1 and abs(k[1]-cell[1])<=1):continue
     blocks.append((k,a));break
    else:continue
    taken.add((i,j));output.append([wing,f,y,x,z,round(angle,4),w,d,(i*3+j*7)%5])
(base/'source/v38/public-plan.json').write_text(json.dumps(output,separators=(',',':')))
print('Public ceiling candidates',len(output))
