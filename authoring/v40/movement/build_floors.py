"""Author walkable slab differences from native Godot solids and live machine apertures."""
import json, math
from collections import defaultdict
from pathlib import Path
from shapely import (Polygon, LineString, MultiPoint, constrained_delaunay_triangles,
                     set_precision, union_all, get_parts, STRtree, make_valid)
from shapely.geometry import GeometryCollection
from support_geometry import p, js, rect, underneath, atria, live as old_live, es as historical
source=p/'source/v40_stream'
moves=js('source/v40_stream/movement_es.json')
before=dict(old_live)
for m in moves['moves']:before[m['id']]=m['before']
live=dict(before)
for m in moves['moves']:live[m['id']]=m['after']
relocated={m['id'] for m in moves['moves']}
bands=defaultdict(list)
sites={}
clearance=defaultdict(list)
boards=defaultdict(list)
intended=defaultdict(list)
GE=GeometryCollection()
def level(e,k):
 return round(e.get(k+'_y',e['c'][1] + (e['rise_m'] if k=='high' else 0)),3)
def ykey(wing,y):return wing,round(y,3)
def fields(e):
 return e.get('wing','B'),e['run_m']*.5
def surface(geoms):
 return union_all(geoms,grid_size=.0003) if geoms else GE
def precision(g):return set_precision(g,.0003)
def mask(e):
 h=e['run_m']*.5
 return precision(rect(e,-moves['cut']['side'],moves['cut']['side'],moves['cut']['start'],h+moves['cut']['end_extra']))
def station(e,down):
 w,h=fields(e)
 return rect(e,-1.205,1.205,-h-1.505,h+1.505).union(rect(down,-1.205,1.205,-h-1.505,h+1.505)).convex_hull
for e in live.values():
 w,h=fields(e)
 clearance[ykey(w,level(e,'high'))].append(mask(e))
 for fk,end in [('low',-1),('high',1)]:
  # Leave the mouth unobstructed for entry from either diagonal.
  a,b=sorted([end*(h-.40),end*(h+3.15)])
  boards[ykey(w,level(e,fk))].append(rect(e,-1.07,1.07,a,b))
  if fk=='low':
   # A well guard at a stacked station may not cut through an adjacent rising
   # escalator or through either outer newel at the same elevation.
   boards[ykey(w,level(e,fk))].append(rect(e,-1.09,1.09,-h-1.42,-h+3.0))
def add(w,y,geom):bands[ykey(w,y)].append(geom)
for es in [historical,before]:
 for e in es.values():
  if e['direction']!='UP' or 'WEST-V' in e['id']:continue
  d=es.get(e['id'][:-2]+'DOWN')
  if not d:continue
  g=station(e,d);w,h=fields(e)
  for key in ['low','high']:add(w,level(e,key),g)
for r in js('source/v12/es-unbuilt-guards.json'):
 if 'DOWN' in r['id']:continue
 eid=r['id'].removesuffix('-B1-1F').removesuffix('-3F-RF')
 e=historical[eid];d=historical[eid[:-2]+'DOWN']
 for guard in r['guards']:add('B',guard['floor_y'],station(e,d))
for e in live.values():
 if e['direction']!='UP':continue
 d=live[e['id'][:-2]+'DOWN'];w,h=fields(e)
 for fk in ['low','high']:
  k=ykey(w,level(e,fk))
  intended[k].append((e['id'],station(e,d)))
def line_parts(g):
 if g.geom_type in ('MultiLineString','GeometryCollection'):
  for child in g.geoms:yield from line_parts(child)
 elif g.geom_type=='LineString' and g.length>.075:
  yield g
def polygons(g):
 if g.geom_type in ('GeometryCollection','MultiPolygon'):
  for p in g.geoms:yield from polygons(p)
 elif g.geom_type=='Polygon' and g.area>.001:yield g
def points(xy):return [[round(x,4),round(z,4)] for x,z in xy]
def guard_key(wing,level,edge):
 return (wing,level,tuple(sorted(tuple(pt) for pt in edge)))
existing_path=Path(__file__).with_name('v40_existing_guard_faces.json')
existing={guard_key(*record) for record in json.loads(existing_path.read_text())}
import gzip
from shapely import from_wkb
with gzip.open(Path(__file__).with_name('v40_native_tile_coverage.json.gz'),'rt') as coverage_input:
 native_finish={name:from_wkb(wkb) for name,wkb in json.load(coverage_input).items()}
retired_frames=defaultdict(list)
for m in moves['moves']:
 e=m['before']
 if e['direction']!='UP':continue
 mate=before[e['id'][:-2]+'DOWN']
 for key in ['low','high']:
  retired_frames[ykey(fields(e)[0],level(e,key))].append(station(e,mate))
for slot in js('source/v40_stream/retired_es_slots.json'):
 if 'UP' not in slot['id']:continue
 name=slot['id'].removesuffix('-B1-1F').removesuffix('-3F-RF')
 e=historical[name];mate=historical[name[:-2]+'DOWN']
 retired_frames[ykey(fields(e)[0],slot['y'])].append(station(e,mate))
root=[];summary=[]
for k in sorted(set(bands)|set(intended)):
 w,y=k
 openings=surface(clearance[k])
 portals=surface(boards[k])
 courts=atria(w,y)
 active=intended[k]
 region=surface(bands[k]+[g for _,g in active])
 # Work on geographically separated per-floor curbs to maintain frustum culling.
 for station_no,near in enumerate(polygons(region.buffer(.70,join_style='mitre'))):
  inspect=near.buffer(3.4,join_style='mitre')
  native=precision(underneath(y,inspect))
  fill_region=precision(surface(bands[k]).intersection(near))
  # Preserve every intentional atrium. Fill only machine wells and the
  # unscheduled inter-lane gap bounded by the two original shoulders.
  patch=fill_region.difference(courts).difference(openings).difference(native)
  # No disconnected construction in outdoor or non-public space.
  patch=surface([g for g in polygons(patch) if g.area>.03 and g.distance(native)<.012])
  cut_new=surface([mask(m['after']) for m in moves['moves']
                   if fields(m['after'])[0]==w and level(m['after'],'high')==y])
  floor=surface([native,patch]).difference(cut_new)
  protected=surface([g for _,g in active]).buffer(.62,join_style='mitre')
  # Only true void boundaries; ignore small sliver seams in native triangle soups.
  floor=precision(floor.buffer(.012,join_style='mitre').buffer(-.012,join_style='mitre'))
  if floor.is_empty:continue
  edges=floor.boundary.intersection(protected).intersection(near).difference(portals)
  # Dedicated railing follows the actual slab outline at the upper ends.
  # Drop lines touching open air on both sides or false tile seams.
  rails=[]
  for line in line_parts(edges):
   xy=list(line.simplify(.012).coords)
   for a,b in zip(xy,xy[1:]):
    dx=b[0]-a[0];dz=b[1]-a[1];ll=math.hypot(dx,dz)
    if ll<.075:continue
    nx=-dz/ll;nz=dx/ll
    from shapely.geometry import Point
    x=(a[0]+b[0])*.5;z=(a[1]+b[1])*.5
    positive=floor.contains(Point(x+nx*.08,z+nz*.08))
    negative=floor.contains(Point(x-nx*.08,z-nz*.08))
    if positive==negative:continue
    sign=1 if positive else -1
    # Inset glass shoe towards the supporting slab. The exposed fascia
    # exactly tracks the well and is not an invisible barrier in mid-air.
    inset=.07
    rails.append(points([(a[0]+nx*inset*sign,a[1]+nz*inset*sign),(b[0]+nx*inset*sign,b[1]+nz*inset*sign)]))
  rails=[edge for edge in rails if guard_key(w,y,edge) not in existing]
  # At a vacated terminal the horizontal steel landing could simultaneously
  # supply native support AND its visible floor. After removing that plate,
  # the old physical-plane difference alone leaves a window into the storey
  # below. Re-deck both comb footprints in the original floor material.
  extra=[]
  for mv in moves['moves']:
   e=mv['before']
   if e['direction']!='UP' or fields(e)[0]!=w or y not in [level(e,'low'),level(e,'high')]:continue
   mate=before[e['id'][:-2]+'DOWN']
   h=e['run_m']*.5
   for side in [-1,1]:
    lo,hi=sorted([side*(h-.06),side*(h+1.70)])
    tongues=rect(e,-1.2,1.2,lo,hi).union(rect(mate,-1.2,1.2,lo,hi)).convex_hull
    if e['id']=='CE12-UP':
     # This machine stood in an outdoor courtyard. Rejoin just the two
     # balcony tongues at their upper lip; retain the void over its lawn.
     if y!=level(e,'high') or side<0:continue
     balcony=tongues.intersection(near)
     if balcony.is_empty:continue
     extra.append(balcony)
     ring=list(tongues.exterior.coords)
     for a,b in zip(ring,ring[1:]):
      along=(a[1]+b[1])*.5-e['c'][2]
      if along>h+1.69:continue
      rails.append(points([a,b]))
    else:extra.append(tongues.intersection(near).difference(courts).difference(openings))
  coverage=surface(extra)
  apron=coverage.difference(patch)
  resurfaced=apron.intersection(native).area
  new_area=apron.difference(native).area
  patch=surface([patch,apron])
  tris=[];sides=[];lap=[]
  for g in polygons(patch):
   for tri in get_parts(constrained_delaunay_triangles(g)):
    v=list(tri.exterior.coords)
    if not tri.exterior.is_ccw:v.reverse()
    tris.append(points(v[:3]))
   for ring in [g.exterior,*g.interiors]:sides.append(points(ring.coords))
  # Tucked connection to the neighboring old slab. Native tiled concave
  # shapes share single-precision vertices; a ray exactly on an old joint
  # can otherwise pass the millimetre-scale edge of both meshes.
  seam=patch.buffer(.007,join_style='mitre').difference(patch).intersection(native.buffer(.008))
  for poly in polygons(seam):
   for tri in get_parts(constrained_delaunay_triangles(poly)):
    vs=list(tri.exterior.coords)
    if not tri.exterior.is_ccw:vs.reverse()
    lap.append(points(vs[:3]))
  if not tris and not rails:continue
  id=f'{w}_{str(y).replace(".","p").replace("-","m")}_{station_no}'
  # The old glass shoe penetrated the finish beyond the slab cut.
  # Construct only the part of the missing finish adjoining real tiles;
  # keep the existing support and the original courtyard boundary.
  tile=[];tile_area=0.
  if id in native_finish and retired_frames[k]:
   old_frame=surface(retired_frames[k]).boundary.buffer(.49,join_style='mitre')
   neighboring_tile=native_finish[id]
   gap=old_frame.intersection(near).intersection(native).difference(courts).difference(openings)
   gap=gap.intersection(neighboring_tile.buffer(.48,join_style='mitre')).difference(patch).difference(neighboring_tile)
   for part in polygons(gap):
    if part.area<.002:continue
    tile_area+=part.area
    for tri in get_parts(constrained_delaunay_triangles(part)):
     vs=list(tri.exterior.coords)
     if not tri.exterior.is_ccw:vs.reverse()
     tile.append(points(vs[:3]))
  pt=near.centroid
  root.append(dict(id=id,wing=w,y=y,anchor=[round(pt.x,2),round(pt.y,2)],floor=tris,lap=lap,fascia=sides,guard=rails,finish_only=tile))
  summary.append(dict(id=id,wing=w,y=y,area_m2=round(patch.area-resurfaced,2),resurfaced_terminal_m2=round(resurfaced,2),relaid_base_tile_m2=round(tile_area,3),guard_segments=len(rails),terminal_intersection_m=round(sum(LineString(x).intersection(portals).length for x in rails),3)))
(source/'es_floor_surfaces.json').write_text(json.dumps(root,separators=(',',':'))+'\n')
(source/'es_floor_restorations.json').write_text(json.dumps(summary,indent=1)+'\n')
print(len(root),'per-floor station areas',round(sum(r['area_m2']for r in summary),2),'restored square metres',sum(r['guard_segments']for r in summary),'guard segments')
