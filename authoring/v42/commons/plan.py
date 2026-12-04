"""Sample free public floor around actual frontages and courts, retaining the through lane."""
from collections import Counter
import json
import math
from pathlib import Path
import sys
import numpy as np
import shapely
from shapely import STRtree, affinity, unary_union
from shapely.geometry import Point, LineString, shape, MultiPoint
from shapely.prepared import prep

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'authoring/v40/density/commons'))
import importlib.util
spec=importlib.util.spec_from_file_location("commons_v40_planner", ROOT/"authoring/v40/density/commons/plan.py");helpers=importlib.util.module_from_spec(spec);spec.loader.exec_module(helpers)
solid,obb,stroke,shifted=helpers.solid,helpers.obb,helpers.stroke,helpers.shifted
STAGE=Path(sys.argv[1])
read=lambda path:json.loads((ROOT/path).read_text())
LEVELS=('B1','1F','2F','3F','RF')
COURTS={'A':[(339,-32),(576,-32),(479,132)],'B':[(0,5.5),(-192,-17),(150,-1)],'C':[]}
DEPTS=read('source/v37/departments.json'); MAP=read('source/v32/map-data.json')[:15]; WORLD=read('assets/v30/world/context.json')
NPC=read('source/gameplay/identity-sites.json'); PUBLIC=read('source/v16/commons.json')
REFS=read('source/v30/navigation/index.json'); ROUTES=read('source/physical-routes-v11.json')
def no_go(m,w,f,y,shops):
    avoid=[]
    for s in shops:avoid.append(Point(*s['entry']).buffer(4.2))
    for d in m['items']:
        if d['kind'] in ['店舗','休憩所','広場','庭園']:continue
        if d.get('geometry'):avoid.append(shifted(d['geometry']).buffer(1.35))
        elif d.get('point'):avoid.append(Point(d['point'][0]+429,d['point'][1]-46).buffer(3.6))
    for e in WORLD['manifest']['escalators']:
        if e['low_y']-.45<=y<=e['high_y']+.45:
            x,_,z=e['c'];dx,dz=e['u'];half=e['run_m']*.5+5
            avoid.append(LineString([(x-dx*half,z-dz*half),(x+dx*half,z+dz*half)]).buffer(3.1))
    for e in read('source/v40_stream/retired_es_slots.json'):
        if abs(e['y']-y)<.4:
            x,z=e['c'];dx,dz=e['u'];l=e['half_length']+2.4
            avoid.append(LineString([(x-dx*l,z-dz*l),(x+dx*l,z+dz*l)]).buffer(e['half_width']+2.0))
    for r in ROUTES:
        pts=[p for p in r['points'] if abs(p[1]-y)<1.0]
        if pts:avoid.append(stroke(pts).buffer(1.18))
    for r in read('source/v30/main-routes.json'):
        if (r['wing'],r['floor'])==(w,f):avoid.append(stroke(r['points']).buffer(1.78))
    for n in read('source/v19/shoppers.json')['people']:
        if (n['wing'],n['floor'])!=(w,f):continue
        for key in ['route','path']:
            if n.get(key):avoid.append(stroke(n[key]).buffer(1.3))
        for key in ['p','seat_point','home_point','stand_point']:
            if n.get(key):avoid.append(stroke([n[key]]).buffer(1.4))
    area=NPC['areas'][w+'-'+f]
    for x,_,z,dx,dz,*_ in NPC['records'][area['start']:area['start']+area['count']]:
        avoid.append(stroke([(x,z),(x+dx,z+dz)]).buffer(1.06))
    for d in WORLD['manifest']['staff_doors']+WORLD['entrances']:
        if abs(d['p'][1]-y)<1.:avoid.append(Point(d['p'][0],d['p'][2]).buffer(2.55))
    for i in PUBLIC['instances']:
        if i['wing']==w and abs(i['p'][1]-y)<1.4:
            avoid.append(Point(i['p'][0],i['p'][2]).buffer(2.2))
    for p in PUBLIC['pads']:
        if abs(p.get('y',0)-y)<.55:avoid.append(shape(p['geometry']).buffer(.85))
    for ww,ff,_,x,z,a,width,depth,*_ in read('source/v38/seating-support.json'):
        if (ww,ff)==(w,f):avoid.append(obb(x,z,a,width+.65,depth+.65))
    for s in read('assets/v40/density/commons/index.json'):
        if '/cb1/' not in s['path'] and (s['wing'],s['floor'])==(w,f):avoid.append(Point(*s['center']).buffer(s['radius']+.8))
    if w=='C' and f=='1F':
        for r in read('assets/v41/landmarks/index.json'):
            if 'rainbed' in r[0] or 'rainbank' in r[0]:avoid.append(Point(r[1],r[3]).buffer(r[4]+2))
    if w=='C' and f=='RF':
        for r in read('assets/v41/roof-rest/index.json'):avoid.append(Point(r[1],r[3]).buffer(r[4]+1.0))
    return STRtree(avoid)
def solve(m):
    w,f=m['wing'],m['label'];y=m['height']; tag=w+'-'+f
    shops=[s for s in DEPTS if (s['wing'],s['floor'])==(w,f)]
    guide=read(REFS['normal-'+tag][6:])
    walk=unary_union([solid(r) for r in guide['walk_polygons']])
    public=walk.difference(unary_union([solid(r) for s in shops for r in s['plots']]))
    if m['public']:public=public.intersection(shifted(m['public']))
    routes=no_go(m,w,f,y,shops); centres=np.array([s['entry'] for s in shops])
    viable=prep(public); edges=public.boundary
    # Whole-floor 2.6 m sample. Preselect public margins that have a real adjacent destination;
    # spaces behind units, atrium voids and the protected event area are not candidates.
    x0,z0,x1,z1=public.bounds
    xx,zz=np.meshgrid(np.arange(x0+1.,x1,2.6),np.arange(z0+1.,z1,2.6))
    take=shapely.contains_xy(public,xx,zz)
    xs=xx[take];zs=zz[take];count=len(xs);boundary=shapely.distance(edges,shapely.points(xs,zs))
    candidates=[];counts=Counter()
    for x,z,d in zip(xs,zs,boundary):
        if d<1.15 or d>10.:continue
        p=Point(x,z)
        if len(routes.query(p,predicate='intersects')):continue
        target=min(COURTS[w],key=lambda c:math.dist(c,(x,z))) if COURTS[w] else (x,z)
        dc=math.dist((x,z),target)
        ds=np.hypot(centres[:,0]-x,centres[:,1]-z);i=int(ds.argmin())
        if w=='B' and f=='RF' and min(math.dist((x,z),(-192,-15.5)),math.dist((x,z),(150,.58)))>34:continue
        if w=='B' and f=='B1' and abs(x)>85:continue
        if w=='C' and f=='1F' and ds[i]>36:continue
        if ds[i]>56 and (w!='B' or (f not in ('RF','B1') and dc>38)):continue
        near=shapely.shortest_line(p,edges).coords[-1]
        nx=(x-near[0])/d;nz=(z-near[1])/d; yaw=math.atan2(nx,nz)
        # Face the open apron, which always remains clear for browsing. The back portion
        # points across the street toward a wall, a terrace edge or the opening.
        choices=[(6.4,4.1,3.05),(4.5,2.8,2.55),(2.9,1.55,2.03)]
        if w=='B' and f=='B1':choices.append((2.40,0.80,1.55))
        for k,(width,depth,height) in enumerate(choices):
            body=obb(x,z,yaw,width+.26,depth+.28)
            apron=obb(x+nx*(depth*.5+1.2),z+nz*(depth*.5+1.2),yaw,max(2.1,width*.75),2.18)
            if not viable.covers(body) or not viable.covers(apron) or len(routes.query(body,predicate='intersects')):continue
            counts[k]+=1
            candidates.append(dict(wing=w,floor=f,y=y,x=round(x,3),z=round(z,3),yaw=round(yaw,5),w=width,d=depth,h=height,
                tier=k,merchant=shops[i]['id'],brand=shops[i]['brand'],category=shops[i]['category'],court_distance=round(dc,2),
                nearest_store_m=round(ds[i],2),edge_distance=round(d,2)))
            break
    # Thin only the survey candidates here; actual placement follows a physics survey.
    shortlist=[];bins={}
    for r in sorted(candidates,key=lambda r:(r['tier'],abs(r['edge_distance']-(r['d']*.52+.4)),r['nearest_store_m'])):
        bx,bz=math.floor(r['x']/4),math.floor(r['z']/4)
        if any(math.dist((r['x'],r['z']),(o['x'],o['z']))<4.1 for a in range(bx-2,bx+3) for b in range(bz-2,bz+3) for o in bins.get((a,b),[])):continue
        shortlist.append(r);bins.setdefault((bx,bz),[]).append(r)
    report=dict(floor=tag,stores=len(shops),public_m2=round(public.area,1),grid_samples=count,legal_width_candidates=len(candidates),survey_coordinates=len(shortlist))
    print(report,flush=True);return shortlist,report
if __name__=='__main__':
    rows=[];coverage=[]
    for layer in MAP:
        candidates,report=solve(layer);rows.extend(candidates);coverage.append(report)
    (STAGE/'candidates.json').write_text(json.dumps(rows,separators=(',',':')))
    (STAGE/'floor-coverage.json').write_text(json.dumps(coverage,indent=1))
