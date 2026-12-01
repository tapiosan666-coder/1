import gzip,json
from pathlib import Path
from shapely import Polygon,box,union_all,STRtree,geometry,affinity
from shapely.geometry import shape
from math import hypot
p=Path(__file__).resolve().parents[3]
def js(path):return json.loads((p/path).read_text())
def rect(e,x0,x1,s0,s1):
 u,v=e['u']; c,_,z=e['c'];return Polygon([(c+u*s+v*x,z+v*s-u*x) for x,s in [(x0,s0),(x0,s1),(x1,s1),(x1,s0)]])
floors={}
for y,faces in json.load(gzip.open(Path(__file__).with_name('v40_native_floor_faces.json.gz'),'rt')).items():
 ring=[Polygon([(f[0],f[1]),(f[2],f[3]),(f[4],f[5])]) for f in faces]
 floors[float(y)]=STRtree(ring)
def underneath(y,area):
 t=floors[round(y,3)]
 return union_all([t.geometries[i].intersection(area) for i in t.query(area,predicate='intersects')],grid_size=.0002)
es={r['id']:r for pth in ('source/scene-manifest.json','source/site-manifest-v7.json') for r in js(pth)['escalators']}
live={r['id']:r for r in js('assets/v30/world/context.json')['manifest']['escalators']}
maprows=[r for r in js('source/v22/map-data-combined.json') if r['wing'] in ('A','B','C')]
def atria(wing,y):
 r=next(r for r in maprows if r['wing']==wing and abs(r['height']-y)<.01)
 polys=[Polygon(poly[0],poly[1:]) for i in r['items'] if i['kind']=='吹抜' for poly in i['geometry']]
 return affinity.translate(union_all(polys),429,-46)
