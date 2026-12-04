"""Choose daylight cutbacks from measured outer deck edges and existing public crossings."""
import json,math,subprocess
from pathlib import Path
from shapely.geometry import Point,Polygon,LineString
from shapely.ops import unary_union
from shapely import STRtree
root=Path(__file__).resolve().parents[3]
load=lambda name:json.loads((root/name).read_text())
nav=load('source/v30/navigation/index.json')
people=load('source/gameplay/identity-sites.json')
floors={'2F':5.525,'3F':10.875,'RF':16.4}
brands=load('source/v17/brands.json')
geometry={}
reserves={}
for floor,y in floors.items():
 f=json.loads(subprocess.check_output(['git','-C',str(root),'show','6155a6ef:'+nav['normal-C-'+floor][6:]]))
 geometry[floor]=unary_union([Polygon(p[0],p[1:]).buffer(0) for p in f['walk_polygons']])
 area=people['areas']['C-'+floor]
 routes=[LineString([(x,z),(x+dx,z+dz)]).buffer(.6) for x,_,z,dx,dz,*_ in people['records'][area['start']:area['start']+area['count']]]
 reserves[floor]=STRtree(routes)
bays=[]
for facade in brands:
 if facade['wing']!='C' or facade['floor']!='1F' or not facade['store_id'].endswith('-2'):continue
 block=facade['store_id'].split('-')[1]
 x,_,z=facade['sign_position'];nx,nz=facade['normal'];tx,tz=nz,-nx
 def p(u,d):return (x+u*tx+d*nx,z+u*tz+d*nz)
 def edge(u):
  # A gallery is a public ribbon with a free exterior edge and no lateral connection here.
  radial=LineString([p(u,2.4),p(u,13.)])
  cut=geometry['2F'].intersection(radial)
  if cut.is_empty:return None
  segments=[cut] if cut.geom_type=='LineString' else getattr(cut,'geoms',[])
  for ln in segments:
   if not ln.geom_type=='LineString':continue
   ds=sorted((xx-x)*nx+(zz-z)*nz for xx,zz in ln.coords)
   if ds[0]<4.8 and 5.4<ds[-1]<8.2:return ds[-1]
  return None
 options=[]
 for start in range(-34,33):
  depths=[edge(i) for i in range(start,start+9)]
  if any(d is None for d in depths) or max(depths)-min(depths)>.14:continue
  outer=round(sum(depths)/len(depths),2)+.07
  d=1.45
  mask=Polygon([p(start,outer+.15),p(start+8,outer+.15),p(start+8,outer-.12),p(start+6.4,outer-d-.22),p(start+1.6,outer-d-.22),p(start,outer-.12)])
  if any(len(tree.query(mask,predicate='intersects')) for tree in reserves.values()):continue
  options.append((start,outer))
 chosen=[]
 for prefer in ([31,-20,6] if block in ['CSE','CNE'] else [-21,21,1]):
  rest=[v for v in options if all(abs(v[0]-s)>11 for s,_ in chosen)]
  if rest:chosen.append(min(rest,key=lambda v:abs(v[0]-prefer)))
 for i,(st,outer) in enumerate(sorted(chosen)):
  bays.append(dict(id=block+'-'+str(i+1),centre=[x,z],normal=[nx,nz],start=st,end=st+8,outer=round(outer,2),cut=[.85,1.28,1.47]))
out=root/'authoring/v44/resort/bays.json'
out.write_text(json.dumps(bays,indent=1)+'\n')
print([(b['id'],b['start'],b['outer']) for b in bays])
