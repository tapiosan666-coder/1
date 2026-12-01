"""Build a conservative sunlight-coverage grid from real static, opaque, shadow-casting shell triangles."""
import json, sys, math
from pathlib import Path
import numpy as np
from shapely import polygons,union_all,prepare,covers,box
from shapely.geometry import box as rect
from shapely.validation import make_valid
from collections import defaultdict
faces=np.fromfile(sys.argv[1],dtype='<f4').reshape(-1,7)
height=faces[:,0];levels=np.rint(height*2)/2;step=2.;result=[]
# The early B reconstruction opens parts of the legacy shell in this envelope.
reserved=rect(-228,-40,-153,17)
for h in np.unique(levels):
 selected=faces[levels==h]
 if len(selected)<100:continue
 xy=selected[:,1:].reshape(-1,3,2).astype(np.float64)
 # A cell is credited only when its ENTIRE rectangle fits under measured solid
 # geometry. The inward margin covers height bucketing, numeric precision,
 # and the fixed sun's horizontal projection across that height range.
 tiles=np.floor(xy.mean(axis=1)/64).astype(np.int32)
 db=defaultdict(list)
 for idx,(tx,tz) in enumerate(tiles):db[(tx,tz)].append(idx)
 coarse=[]
 for inds in db.values():
  elem=polygons(xy[inds]);g=union_all(elem)
  if not g.is_empty:coarse.append(g)
 if not coarse:continue
 g=union_all(coarse).difference(reserved).buffer(-.42,join_style='mitre')
 if g.is_empty or g.area<100:continue
 parts=[g] if g.geom_type=='Polygon' else list(g.geoms);row_cells=defaultdict(set)
 for part in parts:
  if part.area<16:continue
  x1,z1,x2,z2=part.bounds
  xs=np.arange(math.floor(x1/step),math.ceil(x2/step),dtype=int)
  zs=np.arange(math.floor(z1/step),math.ceil(z2/step),dtype=int)
  if len(xs)==0 or len(zs)==0:continue
  prepare(part)
  for start in range(0,len(zs),25):
   xx,zz=np.meshgrid(xs,zs[start:start+25]);x=xx.ravel();z=zz.ravel()
   yes=covers(part,box(x*step,z*step,(x+1)*step,(z+1)*step))
   for zi,xi in zip(z[yes],x[yes]):row_cells[int(zi)].add(int(xi))
 runs=[]
 for z,cells in sorted(row_cells.items()):
  for x in sorted(cells):
   if runs and runs[-1][0]==z and x==runs[-1][-1]+1:runs[-1][-1]=x
   else:runs.append([z,x,x])
 if runs:result.append({'h':float(h),'runs':runs})
target=Path(sys.argv[2]);target.write_text(json.dumps({'step':step,'sun_angles':[-49,-35,0],'planes':result},separators=(',',':')))
print(len(faces),'validated shell faces;',len(result),'planes,',sum(end-start+1 for p in result for _,start,end in p['runs']),'fully covered cells.')
