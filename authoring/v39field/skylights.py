"""Turn the stacked, approved atrium openings into daylight portals in engine world coordinates."""
import json
from pathlib import Path
from shapely.geometry import Polygon
from shapely import unary_union
root=Path(__file__).resolve().parents[2]
guide=json.loads((root/'source/v30/map-data.json').read_text())
origin=json.loads((root/'source/scene-manifest.json').read_text())['world_origin_xz']
portals=[]
for wing in 'AB':
 floors={f['label']:f for f in guide if f['wing']==wing}
 def holes(label):
  return unary_union([Polygon(p[0],p[1:]).buffer(0) for i in floors[label]['items'] if i['kind']=='吹抜' for p in i['geometry']])
 area=holes('2F').intersection(holes('3F')).intersection(holes('RF'))
 for g in getattr(area,'geoms',[area]):
  if g.geom_type!='Polygon' or g.area<23:continue
  point=g.representative_point()
  radius=max(3,min(14,point.distance(g.boundary)))
  portals.append({'wing':wing,'center':[round(point.x-origin[0],3),round(point.y-origin[1],3)],'opening_m2':round(g.area,2),'reach':round(min(24,7+radius*.9),2),'radius':round(radius,2)})
(root/'source/v39field/skylights.json').write_text(json.dumps(portals,separators=(',',':')))
print(len(portals),'aligned atrium daylight portals')
