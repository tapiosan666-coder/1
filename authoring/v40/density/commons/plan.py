"""Find public, visitable frontage bays while retaining doors, activity routes and tenant premises.

Run from any directory with Shapely 2. Coordinates are Godot metres.
The resulting candidates require the separate native collision survey before fabrication.
"""
import argparse, json, math
from collections import defaultdict
from pathlib import Path
from shapely import STRtree, affinity, make_valid, unary_union
from shapely.geometry import box, Point, LineString, Polygon, shape
from shapely.prepared import prep

ROOT = Path(__file__).resolve().parents[4]
LEVELS = ('B1','1F','2F','3F','RF')
EXCLUDED = {('A','2F'), ('B','3F'), ('B','B1')}
def read(name):
    return json.loads((ROOT / name).read_text())
def solid(rings):
    return make_valid(Polygon(rings[0], rings[1:]))
def obb(x,z,yaw,w,d):
    ring = box(-w/2,-d/2,w/2,d/2)
    return affinity.translate(affinity.rotate(ring,-yaw,origin=(0,0),use_radians=True),x,z)
def stroke(points):
    pts=[(p[0],p[-1]) for p in points]
    return LineString(pts) if len(set(pts))>1 else Point(*pts[0])
def shifted(polygons):
    return unary_union([affinity.translate(solid(p),429,-46) for p in polygons if len(p[0])>=3])
def program(s):
    c=s['category']
    if c in ('food','pharmacy'): return 'harvest'
    if c in ('cafe','restaurant'): return 'coffee'
    if c in ('apparel','shoes','accessories','optics','beauty'): return 'textile'
    if c in ('book','music','stationery','cinema','gallery'): return 'press'
    if c in ('sports','toy','arcade','electronics','mobile','service'): return 'play'
    return 'botany' if c in ('garden','florist') else 'domestic'
def main(output):
    refs=read('source/v30/navigation/index.json')
    stores=read('source/v37/departments.json')
    brands={s['store_id']:s for s in read('source/v17/brands.json')}
    guide={(a['wing'],a['label']):a for a in read('source/v32/map-data.json')[:15]}
    world=read('assets/v30/world/context.json')
    plan=read('source/v38/seating-support.json')
    paths=read('source/physical-routes-v11.json')
    targets=read('source/gameplay/identity-sites.json')
    groups=[]
    for wing in 'ABC':
      for floor in LEVELS:
        if (wing,floor) in EXCLUDED:continue
        shops=[s for s in stores if (s['wing'],s['floor'])==(wing,floor)]
        layer=guide[wing,floor]; y=shops[0]['y']
        walk=read(refs['normal-'+wing+'-'+floor][6:])
        shopbound=unary_union([solid(r) for s in shops for r in s['plots']])
        planwalk=unary_union([solid(r) for r in walk['walk_polygons']])
        public=planwalk.difference(shopbound)
        if layer['public']:public=public.intersection(shifted(layer['public']))
        safe=prep(public)
        avoid=[Point(*s['entry']).buffer(3.5) for s in shops]
        for d in layer['items']:
            if d['kind'] in ['店舗','休憩所','広場','庭園']:continue
            if d.get('geometry'):avoid.append(shifted(d['geometry']).buffer(1.25))
            if d['kind'] in ['EV','トイレ','階段','ES','エスカレーター','出入口'] and d.get('point'):
                avoid.append(Point(d['point'][0]+429,d['point'][1]-46).buffer(3.7))
        for e in world['manifest']['escalators']:
            if e['low_y']-.4<=y<=e['high_y']+.4:
                x,_,z=e['c'];dx,dz=e['u'];half=e['run_m']*.5+4.35
                avoid.append(LineString([(x-dx*half,z-dz*half),(x+dx*half,z+dz*half)]).buffer(2.75))
        for r in paths:
            pts=[p for p in r['points'] if abs(p[1]-y)<.9]
            if pts:avoid.append(stroke(pts).buffer(1.1))
        for r in read('source/v30/main-routes.json'):
            if (r['wing'],r['floor'])==(wing,floor):avoid.append(stroke(r['points']).buffer(1.55))
        for n in read('source/v19/shoppers.json')['people']:
            if (n['wing'],n['floor'])!=(wing,floor):continue
            for key in ['route','path']:
                if n.get(key):avoid.append(stroke(n[key]).buffer(1.25))
            for key in ['p','seat_point','home_point','stand_point']:
                if key in n:avoid.append(stroke([n[key]]).buffer(1.3))
        area=targets['areas'][wing+'-'+floor]
        for x,_,z,dx,dz,*_ in targets['records'][area['start']:area['start']+area['count']]:
            avoid.append(stroke([(x,z),(x+dx,z+dz)]).buffer(.92))
        for d in world['manifest']['staff_doors']+world['entrances']:
            if abs(d['p'][1]-y)<1.:avoid.append(Point(d['p'][0],d['p'][2]).buffer(2.35))
        for c in read('source/v36/public-courts.json'):
            if (c['wing'],c['floor'])==(wing,floor):avoid.append(Point(c['p'][0],c['p'][2]).buffer(min(c['size'])*.53))
        for p in read('source/v16/commons.json')['pads']:
            if abs(p.get('y',0)-y)<.55:avoid.append(shape(p['geometry']).buffer(1.3))
        for w,f,_,x,z,yaw,width,dep,*_ in plan:
            if (w,f)==(wing,floor):avoid.append(obb(x,z,yaw,width+.55,dep+.55))
        for item in world['manifest'].get('service_rooms',[]):
            if abs(item.get('y',4000)-y)<.6 and isinstance(item.get('geometry'),dict):avoid.append(shape(item['geometry']).buffer(1.))
        tree=STRtree(avoid); doors=STRtree([Point(*s['entry']) for s in shops])
        origins=[]
        parts=[p for p in getattr(public,'geoms',[public]) if p.geom_type=='Polygon' and p.area>16.]
        for piece in parts:
            for ring in [piece.exterior,*piece.interiors]:
                n=max(1,math.floor(ring.length/3.85))
                for j in range(n):
                    along=(j+.5)*ring.length/n
                    a=ring.interpolate(max(.001,along-.75));b=ring.interpolate(min(ring.length-.001,along+.75));pt=ring.interpolate(along)
                    dx,dz=b.x-a.x,b.y-a.y;length=math.hypot(dx,dz)
                    if length<1.22:continue
                    for sg in [-1,1]:
                        nx,nz=sg*(-dz/length),sg*dx/length
                        if not safe.covers(Point(pt.x+nx*.18,pt.y+nz*.18)):continue
                        x,z=pt.x+nx*1.38,pt.y+nz*1.38
                        sid=int(doors.nearest(Point(x,z)));s=shops[sid];dist=math.dist((x,z),s['entry'])
                        if (wing,floor)==('B','RF'):
                            gardens=[(-192.,-15.5),(150.023,.581)]
                            if min(math.dist((x,z),g) for g in gardens)>34.:continue
                        elif dist>(52 if wing=='C' or floor=='RF' else 33):continue
                        if dist<5.:continue
                        yaw=math.atan2(nx,nz)
                        # The display has its back to the public edge; the open apron is in front.
                        chosen=None
                        for w,d,tall in [(5.8,2.2,3.05),(3.9,1.5,2.74),(2.75,1.08,2.38)]:
                            cx,cz=pt.x+nx*(d*.5+.32),pt.y+nz*(d*.5+.32)
                            body=obb(cx,cz,yaw,w+.26,d+.18)
                            apron=obb(cx+nx*(d*.5+1.03),cz+nz*(d*.5+1.03),yaw,w,1.86)
                            if not safe.covers(body) or not safe.covers(apron):continue
                            if len(tree.query(body,predicate='intersects')):continue
                            chosen=(cx,cz,w,d,tall);break
                        if chosen is None:continue
                        x,z,w,d,tall=chosen
                        # A nearby frontage gives the public exhibit a real host.
                        nearfront=1. if dist<22 else .08
                        score=w*.7 + nearfront + min(1.,abs(dist-6)*.1)
                        typ=program(s)
                        if floor=='RF': typ='coffee' if s['category'] in ('food','cafe','restaurant') else ('botany' if wing in 'BC' or s['seed']%3 else 'press')
                        if (wing,floor)==('B','RF'):typ='botany'
                        origins.append(dict(wing=wing,floor=floor,y=y,x=round(x,3),z=round(z,3),yaw=round(yaw,6),w=w,d=d,h=tall,
                                            title=s['brand'],merchant=s['id'],program=typ,seed=s['seed']+int(x+z),dist=round(dist,2),score=score))
        # Keep alternate sites to allow the native floor/fixture checks to reject occupied bays.
        chosen=[]
        for q in sorted(origins,key=lambda q:(-q['score'],q['merchant'],q['x'])):
            if any(math.hypot(q['x']-o['x'],q['z']-o['z'])<7.2 for o in chosen):continue
            if sum(o['merchant']==q['merchant'] for o in chosen)>=(22 if len(shops)<3 else 6):continue
            chosen.append(q)
        groups.extend(chosen)
        print(wing,floor,len(chosen),flush=True)
    output.write_text(json.dumps(groups,separators=(',',':'),ensure_ascii=False))
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('output',type=Path)
    main(parser.parse_args().output)
