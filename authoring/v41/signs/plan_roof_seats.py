"""Find true public RF deck edges for the six C pavilion rest signs."""
import json
import math
from pathlib import Path

import numpy as np
from shapely.geometry import MultiPolygon, Polygon, Point
from shapely.ops import unary_union
from shapely.prepared import prep

ROOT = Path(__file__).resolve().parents[3]

def read(path):return json.loads((ROOT/path).read_text())

def polygons(g):return MultiPolygon([Polygon(p[0],p[1:]) for p in g]).buffer(0)

def feasible_spots():
    f=next(r for r in read('source/v32/map-data.json') if r['wing']=='C' and r['label']=='RF')
    decks=polygons(f['public'])
    unavailable=unary_union([polygons(i['geometry']) for i in f['items'] if i['kind'] in ('階段','EV','トイレ','店舗')])
    safe=decks.difference(unavailable.buffer(.72))
    reserved=prep(safe)
    byid={r['id']:r for r in f['items']}
    hubs=[h for h in read('source/v13/arrival-hubs.json') if h.get('wing')=='C' and h.get('floor')=='RF']
    signs={s['id']:s for s in read('source/v13/amenities-public.json')['signs']}
    result=[]
    origin=np.array([429.,-46.])
    for h in hubs:
        old=np.array(h['point'])[::2]-origin
        target=np.array(byid[h['core']+'-lift']['point'])
        oldn=np.array(signs[h['id']]['n'])
        choices=[]
        for dx in np.arange(-16,16.01,1.0):
            for dz in np.arange(-16,16.01,1.0):
                at=old+np.array([dx,dz])
                if not reserved.contains(Point(at)):continue
                # Orient the rest pocket to the main structural axes given by the existing stair.
                corners=byid[h['core']+'-stair']['geometry'][0][0]
                axis=np.array(corners[1])-corners[0]
                axis=axis/np.linalg.norm(axis)
                for nx,nz in [axis,-axis,[-axis[1],axis[0]],[axis[1],-axis[0]]]:
                    n=np.array([nx,nz]);right=np.array([nz,-nx])
                    # Seat, backing, end legs, and the actual space to stand and read.
                    poly=Polygon([at+right*x+n*z for x,z in [(-1.43,-.85),(1.43,-.85),(1.43,1.95),(-1.43,1.95)]])
                    if not reserved.covers(poly):continue
                    toward=target-at
                    rel=np.array([np.dot(toward,right),-np.dot(toward,n)])
                    side=rel[0]
                    arrow=('→' if side>0 else '←') if abs(side)>abs(rel[1])*1.5 else ('↑' if rel[1]>0 else '↶')
                    if abs(side)>abs(rel[1])*.65 and abs(side)<=abs(rel[1])*1.5:
                        arrow=('↗' if side>0 else '↖') if rel[1]>0 else ('↘' if side>0 else '↙')
                    # Prefer an outer edge with the approach facing into the promenade.
                    rear=safe.boundary.distance(Point(at-n*.65))
                    front=safe.boundary.distance(Point(at+n*1.8))
                    rank=math.hypot(dx,dz)+abs(rear-.8)*1.1+max(0.,2.3-front)*1.5
                    choices.append((rank,at,n,arrow))
        choices.sort(key=lambda c:c[0])
        assert choices,h['id']
        result.append({'id':h['id'],'old':h['point'],'old_n':oldn.tolist(),'core':h['core'],
             'candidates':[[*(a+origin).round(4),*n.round(6),ar] for _,a,n,ar in choices[:160]]})
    return result

if __name__=='__main__':
    import sys
    Path(sys.argv[1]).write_text(json.dumps(feasible_spots(),ensure_ascii=False))
