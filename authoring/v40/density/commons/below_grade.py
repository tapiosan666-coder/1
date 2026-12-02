"""Restore the explicitly enclosed C concourse below grade from its v11 public/shell plan."""
import json, subprocess, math, sys
from pathlib import Path
from shapely import affinity, make_valid, unary_union, constrained_delaunay_triangles, get_parts
from shapely.geometry import shape,Polygon,box,LineString,Point
from PIL import Image,ImageDraw
import numpy as np
root=Path(__file__).resolve().parents[4];out=Path(sys.argv[1])
def read(f):return json.loads((root/f).read_text())
spec=json.loads(subprocess.run(['zstd','-dc'],input=(root/'source/site-v11.json.zst').read_bytes()[8:],capture_output=True,check=True).stdout)
lower,higher=[d for d in spec['floors'] if d['wing']=='C' and d['label'] in ('B1','1F')]
(out/'cb1-service-route.json').write_text(json.dumps([[v[0]+429,lower['height'],v[1]-46] for v in lower['staff_route_points']]))
def g(record):return affinity.translate(make_valid(shape(record)),429,-46)
shell=g(lower['shell']);inside=g(lower['indoor_public']);b1=g(lower['floor_plate']);upper=g(higher['floor_plate'])
wells=unary_union([g(d[k]) for d in [lower,higher] for k in ['void','shafts']])
services=unary_union([g(lower['staff_corridor']),g(lower['loading_yard'])])
# Existing upper stair/EV volumes and through-openings have precedence over finish.
cores=unary_union([g(r['outline']) for r in lower['cores']]).buffer(.45)
exc=[services.buffer(.6),cores,wells.buffer(.30)]
for s in higher['escalators']:
 if isinstance(s,dict):
  for k in ['opening','opening_polygon','floor_opening','footprint','geometry']:
   if isinstance(s.get(k),dict):exc.append(g(s[k]).buffer(.32))
# The upper structural footprint is authoritative over shops and courtyards.
# The below-grade connecting hall also passes under solid landscaping in the gaps between pavilions.
interior=inside.intersection(b1).difference(unary_union(exc));ceiling=interior.buffer(.06,join_style='mitre').intersection(b1).difference(unary_union(exc))
jobs=[];world=read('assets/v30/world/context.json')
for e in world['manifest']['staff_doors']+world['entrances']:
 if abs(e['p'][1]-lower['height'])<.6:jobs.append(Point(e['p'][0],e['p'][2]).buffer(2.45))
for route in read('source/physical-routes-v11.json')+read('source/v30/main-routes.json'):
 pts=[(p[0],p[2]) for p in route.get('points',[]) if abs(p[1]-lower['height'])<.72]
 if pts:jobs.append((LineString(pts) if len(set(pts))>1 else Point(pts[0])).buffer(.54))
for p in lower['stores']:
 if isinstance(p.get('entry'),list):
  x,z=p['entry'][:2];jobs.append(Point(x+429,z-46).buffer(2.4))
keepout=unary_union(exc+jobs)
# Exterior and backfilled court boundaries only. Elevator shafts have their own construction.
edges=shell.boundary.intersection(inside.buffer(1.02)).difference(keepout)
# The public walking polygon is inset from the exterior. Carry the suspended soffit to the
# outside face of the retaining-wall assembly along these edges only, including mitered corners.
edge_return=edges.buffer(1.08,cap_style='flat',join_style='mitre').intersection(shell.buffer(.105,join_style='mitre'))
ceiling=ceiling.union(edge_return).difference(unary_union(exc))
def segments(geom):
 if geom.geom_type=='LineString':yield geom
 else:
  for sub in getattr(geom,'geoms',[]):yield from segments(sub)
def polys(geom):
 if geom.geom_type=='Polygon':yield geom
 else:
  for sub in getattr(geom,'geoms',[]):yield from polys(sub)
groups=[];lights=[];ceilarea=0;wallm=0;collision=0
for cx in range(math.floor(shell.bounds[0]/32),1+math.floor(shell.bounds[2]/32)):
 for cz in range(math.floor(shell.bounds[1]/32),1+math.floor(shell.bounds[3]/32)):
  x,z=cx*32,cz*32;local=box(x,z,x+32,z+32);tris=[];walls=[];led=[]
  clip=ceiling.intersection(local)
  for poly in polys(clip):
   if poly.area<.001:continue
   for tri in get_parts(constrained_delaunay_triangles(poly)):
    if tri.area>.0001:tris.append([[round(v[0],4),round(v[1],4)] for v in tri.exterior.coords[:3]])
   ceilarea+=poly.area
  for line in segments(edges.intersection(local)):
   for a,b in zip(line.coords,line.coords[1:]):
    d=math.dist(a,b)
    if d<.001:continue
    u,v=(b[0]-a[0])/d,(b[1]-a[1])/d;nx,nz=-v,u
    m=((a[0]+b[0])*.5,(a[1]+b[1])*.5)
    if not shell.covers(Point(m[0]+nx*.045,m[1]+nz*.045)):nx,nz=-nx,-nz
    walls.append([*map(lambda n:round(n,5),[*a,*b,nx,nz])]);wallm+=d
  # Narrow linear light boxes under confirmed closed floor; neither a corridor screen nor a fake shaft cap.
  for sx in [x+5.5,x+16.3,x+27.1]:
   for sz in [z+5.5,z+16.3,z+27.1]:
    if clip.contains(box(sx-1.3,sz-.18,sx+1.3,sz+.18)):
     led.append([sx,sz])
  if tris or walls:
   groups.append({'x':cx,'z':cz,'tri':tris,'wall':walls,'light':led});collision+=len(walls);lights.extend(led)
# Compute wall-face line intersections on the entire network, before individual cells are baked.
# Each skin (base, tile, drip, cove, collision) uses this same miter; a per-segment normal
# offset would split every external corner even though its structural centreline touched.
joints={}
for cell in groups:
 for span in cell['wall']:
  normal=tuple(span[4:6])
  for pt in [tuple(span[:2]),tuple(span[2:4])]:
   if normal not in joints.setdefault(pt,[]):joints[pt].append(normal)
caps={}
for cell in groups:
 cell['bevel']=[]
 for span in cell['wall']:
  n=span[4:6]
  for pt in [tuple(span[:2]),tuple(span[2:4])]:
   adjacent=[q for q in joints[pt] if tuple(n)!=q]
   if adjacent:
    other=max(adjacent,key=lambda t:sum(a*b for a,b in zip(n,t)))
    den=1+n[0]*other[0]+n[1]*other[1]
    if den>.035:
     span.extend([round((n[k]+other[k])/den,7) for k in (0,1)]);continue
    if pt not in caps:
     cell['bevel'].append([*pt,*n,*other]);caps[pt]=True
   span.extend(n)
(out/'cb1-sectors.json').write_text(json.dumps(groups,separators=(',',':')))
m={'canonical_enclosure':lower['enclosure'],'source_envelope_area':g(lower['envelope_walls']).area,'existing_stores':len(lower['stores']),'core_exclusions':len(lower['cores']),'uncovered_shaft_voids':len(list(polys(wells))),'ceiling_area_m2':round(ceilarea,2),'soil_facing_public_wall_m':round(wallm,2),'native_geometry_cells':len(groups),'segments':collision,'lighting_slots':len(lights),'roof_height_m':-.405,'floor_height_m':lower['height'],'finish_vs_reserved_ceiling_openings_m2':round(ceiling.intersection(unary_union(exc)).area,5),'wall_vs_reserved_exit_routes_m':round(edges.intersection(keepout).length,5)}
(out/'cb1-architecture.json').write_text(json.dumps(m,indent=1,ensure_ascii=False));print(m)
# A speckled acoustic tile (two 1.2x.6 boards with perforation and reveal) and honed stone wainscot.
for ceiling_tile in [True,False]:
 size=384;rng=np.random.default_rng(402+int(ceiling_tile))
 base=(218,213,199) if ceiling_tile else (188,180,159)
 noise=rng.normal(0,2 if ceiling_tile else 4.1,(size,size,1))
 arr=np.clip(np.array(base)[None,None,:]+noise,0,255).astype('uint8')
 im=Image.fromarray(arr);d=ImageDraw.Draw(im)
 if ceiling_tile:
  for y in range(6,size,7):
   for xx in range(6,size,7):
    xx+=3 if (y//7)%2==1 else 0
    if 9<xx<size-8 and (8<y<184 or 200<y<size-8):
     d.point((xx,y),fill=(166,159,144))
  for yy in [0,192]:
   d.rectangle((0,yy,size,yy+1),fill=(141,136,124))
  d.rectangle((0,0,1,size),fill=(141,136,124));d.line((2,2,2,size),fill=(227,224,212))
 else:
  for y in [0,192]:
   d.rectangle((0,y,size,y+2),fill=(146,137,120))
  d.rectangle((0,0,2,192),fill=(148,138,122));d.rectangle((191,194,193,size),fill=(148,138,122))
 im.save(out/('ceiling-finish.png' if ceiling_tile else 'wall-finish.png'))
