"""Retail wall bays. Lower shelves are kept inside the independently surveyed wall envelope."""
import json
import math
import sys
from collections import defaultdict
from pathlib import Path

from shapely.geometry import Point, LineString, shape
from build_collections import Salon, CATS, PALETTES, gold, oak, LAMP, METAL, coal
from fit_departments import ROOT, read, world_line, obb

class WallBay(Salon):
    def make(self):
        self.pal = PALETTES[(CATS.index(self.cat)+self.v*2)%len(PALETTES)]
        ink, ivory, accent, sage = self.pal
        self.box(0,1.49,.027,1.60,1.66,.054,ink)
        for x in [-.765,.765]:
            self.box(x,1.49,.09,.054,1.66,.14,oak)
        self.box(0,2.30,.11,1.58,.074,.20,oak)
        self.box(0,2.26,.18,1.49,.017,.024,ivory,LAMP)
        if self.cat in ('music','cinema','gallery','cafe','restaurant','service','arcade'):
            # Backlit menu, sleeve or programme, with a full-width sample ledge below.
            self.box(0,1.63,.070,1.37,.89,.062,gold,METAL)
            self.card(0,1.63,.103,1.30,.81)
            self.box(0,.91,.164,1.49,.055,.29,oak)
            for i in range(3):
                self.object((i-1)*.44,.94,.16,.75,i+self.v)
        elif self.cat in ('apparel','sports','shoes'):
            self.tube((-.63,1.98,.18),(.63,1.98,.18),.026,gold)
            if self.cat=='apparel':
                for j in range(3):
                    self.object((j-1)*.43,1.29,.18,.98,j+self.v)
            else:
                for i in range(3):
                    x=(i-1)*.45
                    self.box(x,1.59+(i%2)*.26,.16,.39,.049,.26,ivory)
                    self.object(x,1.615+(i%2)*.26,.16,.80,i+self.v)
            self.box(0,.93,.162,1.50,.05,.29,oak)
            for i in range(3):
                self.box((i-1)*.44,1.01,.15,.34,.11,.22,[ivory,accent,sage][i])
        elif self.cat in ('book','stationery'):
            for k,y in enumerate([.77,1.24,1.74]):
                self.box(0,y,.157,1.47,.043,.285,oak)
                for j in range(10-k):
                    x=-.64+j*.138
                    h=.21+.1*((j+k+self.v)%4)/3
                    self.box(x,y+.022+h*.5,.162,.094,h,.18,[ivory,accent,sage,ink][(j+k)%4])
                    self.box(x,y+h*.66,.254,.072,.019,.009,gold)
        else:
            for k,y in enumerate([.80,1.27,1.74]):
                self.box(0,y,.154,1.47,.040,.27,ivory if k%2 else oak)
                for j in range(3 if self.cat not in ('beauty','pharmacy') else 5):
                    x=(j-1)*.44 if self.cat not in ('beauty','pharmacy') else (j-2)*.28
                    self.object(x,y+.021,.167,.82,(j+k+self.v)%6)

def fit(wall_survey,out):
    plan=read('source/v294/retail-plan.json.zst')
    shops={s['id']:s for s in read('source/v37/departments.json')}
    denies=defaultdict(list)
    for f in plan['fixtures']:
        if f.get('footprint'):denies[f['store_id']].append(shape(f['footprint']).buffer(.12))
    for s in read('source/v32/sales-design.json')['stores']:
        denies[s['id']].append(shape(s['protected']).buffer(.12))
        for f in s['placements']:denies[s['id']].append(shape(f['footprint']).buffer(.10))
    for s in read('source/v36/store-studios.json'):
        for f in s['placements']: denies[s['id']].append(obb(f['p'],f['yaw'],f['width'],1.05,.12))
    for s in shops.values():
        for x,z,a,w,d,*_ in s['sites']:denies[s['id']].append(obb([x,z],a,w,d,.12))
    for r in read('authoring/v36/audit/shop-routes.json'):
        pts=world_line(r['points'])
        if len(pts)>1:denies[r['id']].append(LineString(pts).buffer(.86))
    results=[]
    for sid,i,p,n in json.loads(Path(wall_survey).read_text()):
        yaw=math.atan2(n[0],n[1])
        footprint=obb([p[0]+n[0]*.22,p[2]+n[1]*.22],yaw,1.61,.43)
        if any(footprint.intersects(b) for b in denies[sid]):continue
        results.append([sid,i,p,n])
    (ROOT/'source/v37/wall-bays.json').write_text(json.dumps(results,separators=(',',':')))
    print('Physical back-wall fittings:',len(results),'in',len({r[0] for r in results}),'shops')
    out.mkdir(exist_ok=True,parents=True)
    for cat in CATS:
        for v in range(2):WallBay(cat,v).save(out/f'wall-{cat}-{v}.bin')
if __name__=='__main__':fit(sys.argv[1],Path(sys.argv[2]))
