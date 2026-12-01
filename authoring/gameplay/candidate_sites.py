"""Sample the v38 walkable grid and customer sales floors, in world coordinates, for the physical survey."""
from pathlib import Path
import json,sys,zstandard
from collections import defaultdict
from shapely import contains_xy,unary_union
from shapely.geometry import Polygon,shape,Point,box
from shapely.prepared import prep
from math import floor,ceil
ROOT=Path(__file__).resolve().parents[2]
def read(path):
 data=(ROOT/path).read_bytes()
 if path.endswith('.zst'): data=zstandard.ZstdDecompressor().decompress(data[8:])
 return json.loads(data)
index=read('source/v30/navigation/index.json');routes=read('authoring/v36/audit/shop-routes.json')
retail=read('source/v294/retail-plan.json.zst')['stores']
blocks=defaultdict(list);dat={}
out=[]
for key,path in index.items():
 if not key.startswith('normal-'):continue
 _,wing,floorname=key.split('-')
 if wing not in 'ABC':continue
 nav=read(path[6:]);ox,oz=nav['origin'];step=nav['step_m'];y=nav['height']
 sites=set(tuple(i) for i in nav['cells']);anchors=[]
 for store in routes:
  if (wing,floorname)!=(store['wing'],store['floor']):continue
  anchors.extend([[x,z] for x,_,z in store['points']])
 ids=set(s['id'] for s in routes if (s['wing'],s['floor'])==(wing,floorname))
 for store in retail:
  if store['id'] not in ids:continue
  poly=shape(store['sales_world']).buffer(-.65);lo,ld,hi,hd=poly.bounds if not poly.is_empty else [0,0,0,0]
  for i in range(ceil((lo-ox)/step),floor((hi-ox)/step)+1):
   for j in range(ceil((ld-oz)/step),floor((hd-oz)/step)+1):
    if contains_xy(poly,ox+i*step,oz+j*step):sites.add((i,j))
 grouped=defaultdict(list)
 for i,j in sorted(sites):
  x,z=ox+i*step,oz+j*step;grouped[(floor(x/48),floor(z/48))].append([i,j])
 for (gx,gz),pts in grouped.items():out.append({'level':wing+'-'+floorname,'base':[ox,y,oz],'grid':step,'centre':[gx*48+24,y,gz*48+24],'cells':pts})
 dat[wing+'-'+floorname]=anchors
print(len(out),'tiles',sum(len(t['cells']) for t in out),'nodes')
Path(sys.argv[1]).write_text(json.dumps({'tiles':out,'anchors':dat},separators=(',',':')))
