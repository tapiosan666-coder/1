"""Select open shoulders near inspected public seating, keeping entrance and main route clearances."""
from pathlib import Path
from collections import defaultdict
import json,math
from shapely.geometry import Polygon,Point,LineString
from shapely import unary_union
from shapely.prepared import prep
root=Path(__file__).resolve().parents[2]
read=lambda f:json.loads((root/f).read_text())
index=read('source/v30/navigation/index.json')
seats=read('source/v38/seating-support.json')
shops=read('source/v37/departments.json')
routes=read('source/v30/main-routes.json')
rows=[]
for wing in 'ABC':
 for floor in ('B1','1F','2F','3F','RF'):
  nav=read(index['normal-'+wing+'-'+floor][6:]);stores=[s for s in shops if (s['wing'],s['floor'])==(wing,floor)]
  def polys(arr):return [Polygon(p[0],p[1:]).buffer(0) for p in arr if len(p[0])>2]
  avail=unary_union(polys(nav['walk_polygons'])).difference(unary_union([g for s in stores for g in polys(s['plots'])]))
  obstacles=[Point(s['entry']).buffer(3.7) for s in stores]
  obstacles +=[LineString([(v[0],v[-1]) for v in l['points']]).buffer(1.55) for l in routes if (l['wing'],l['floor'])==(wing,floor)]
  avail=prep(avail.difference(unary_union(obstacles)))
  ss=[s for s in seats if s[:2]==[wing,floor]];selected=[]
  for s in ss:
   _,_,_,x,z,yaw,w,d,_,store,y=s;n=(math.sin(yaw),math.cos(yaw));t=(n[1],-n[0])
   for sign in (1,-1):
    u,v=x+t[0]*2.55*sign,z+t[1]*2.55*sign
    p=Point(u,v);stand=Point(u+n[0]*1.02,v+n[1]*1.02)
    if not avail.contains(p.buffer(.54)) or not avail.contains(stand.buffer(.55)) or any(p.distance(q)<13 for q in selected):continue
    rows.append(dict(wing=wing,floor=floor,near=store,pos=[round(u,3),round(y+.025,3),round(v,3)],stand=[round(stand.x,3),round(y+.05,3),round(stand.y,3)],yaw=yaw));selected.append(p);break
   if len(selected)>=4:break
rejected={tuple(p) for p in read('source/v39field/rejected.json')}
rows=[r for r in rows if tuple(r['pos']) not in rejected]
(root/'source/v39field/dispatch.json').write_text(json.dumps(rows,ensure_ascii=False,separators=(',',':')))
print(len(rows),'candidate rest stops',sorted({(r['wing'],r['floor']) for r in rows}))
