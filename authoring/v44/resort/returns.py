"""Find end walls that actually face the public passage next to a stair/lift core."""
import json
from pathlib import Path
import numpy as np
from shapely import affinity
from shapely.geometry import Polygon,LineString,Point
from shapely.ops import unary_union
root=Path(__file__).resolve().parents[3]
load=lambda p:json.loads((root/p).read_text())
f=next(f for f in load('source/v32/map-data.json') if (f['wing'],f['label'])==('C','1F'))
public=affinity.translate(unary_union([Polygon(q[0],q[1:]) for q in f['public']]),429,-46)
rows=[]
for item in f['items']:
 if item['kind']!='店舗':continue
 poly=affinity.translate(Polygon(item['geometry'][0][0]),429,-46)
 ring=list(poly.exterior.coords)
 for start,end in zip(ring,ring[1:]):
  wall=LineString([start,end]);mid=wall.interpolate(.5,normalized=True);entry=Point(item['point'][0]+429,item['point'][1]-46)
  if mid.distance(public)>1 or mid.distance(entry)<6 or wall.length<16:continue
  c=np.asarray(mid.coords[0]);edge=np.asarray(end)-np.asarray(start);edge/=np.linalg.norm(edge)
  normal=np.array([edge[1],-edge[0]])
  if poly.covers(Point(c+normal*1.2)):normal=-normal
  rows.append(dict(id=item['id'],centre=c.round(6).tolist(),normal=normal.round(7).tolist(),length=9.4,depth=1.50))
(root/'authoring/v44/resort/returns.json').write_text(json.dumps(rows,indent=1)+'\n')
assert len(rows)==6
