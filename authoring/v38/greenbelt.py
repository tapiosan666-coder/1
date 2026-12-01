from pathlib import Path
from shapely.geometry import shape,Polygon,Point
from shapely import affinity,unary_union
from shapely.prepared import prep
from random import Random
import json,math
p=Path(__file__).resolve().parents[2]
read=lambda f:json.loads((p/'source'/f).read_text())
origin=read('scene-manifest.json')['world_origin_xz']
green=affinity.translate(shape(read('terrain-v7.json')['layers'][0]['geometry']),-origin[0],-origin[1]).buffer(-3.4)
floors=read('v30/navigation/index.json')
keep=[]
for w in 'ABC':
 nav=json.loads((p/floors[f'normal-{w}-1F'][6:]).read_text())
 keep.extend(Polygon(poly[0],poly[1:]).buffer(2.4) for poly in nav['walk_polygons'])
for pad in read('v16/commons.json')['pads']:keep.append(shape(pad['geometry']).buffer(1.7))
dog=read('v28/terrain-plan.json');keep.append(Polygon(dog['garden']).buffer(1.1));keep.append(Polygon(dog['neck']).buffer(1.7))
safe=prep(green.difference(unary_union(keep)))
points=[];rng=Random(867)
bounds=green.bounds
for i in range(math.floor(bounds[0]/15),math.ceil(bounds[2]/15)):
 for j in range(math.floor(bounds[1]/15),math.ceil(bounds[3]/15)):
  if rng.random()<.28:continue
  x=i*15+rng.uniform(-3.5,3.5);z=j*15+rng.uniform(-3.7,3.7);pos=Point(x,z)
  if not safe.contains(pos):continue
  canopy=rng.uniform(4.1,8.4)*(1.+.09*math.sin(i*.8+j*.2))
  points.append([round(x,3),round(z,3),round(canopy,2),rng.randrange(3)])
(p/'source/v38/greenbelt-plan.json').write_text(json.dumps(points,separators=(',',':')))
exclusion=unary_union(keep[-len(read('v16/commons.json')['pads'])-2:])
inner=[[x,z] for b in read('landscape-v8.json') for x,z in b['tree_centres_world'] if not exclusion.intersects(Point(x,z).buffer(1.1))]
(p/'source/v38/courtyard-trees.json').write_text(json.dumps(inner))
print(len(points),'greenbelt candidates;',len(inner),'existing courtyard planting centres')
