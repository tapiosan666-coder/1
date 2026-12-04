"""Bind local sound to surveyed counters, checkout islands and public meeting places."""
import json
from collections import defaultdict
from math import hypot
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
def read(name):
    return json.loads((ROOT/name).read_text())
rows=[]
stations=defaultdict(list)
for s in read('source/v39retail/stations.json'):
    stations[s['id']].append(s)
doors=read('source/v36/map-entrances.json')
programs={'cafe':'espresso','restaurant':'table-service','food':'market-paper','apparel':'hangers','shoes':'hangers','book':'paper-pages','stationery':'paper-pages','arcade':'arcade','electronics':'audition','music':'audition','toy':'atelier','garden':'greenway','home':'atelier','cinema':'public-tables','gallery':'public-tables'}
for shop in read('source/v39retail/candidates.json'):
    sid,cat=shop['id'],shop['category']
    if cat not in programs:continue  # quiet opticians, salons etc. borrow the mall ambience.
    portal=doors.get(sid)
    if portal is None:continue
    door=[round(portal[0]+429,3),round(shop['y']+1.25,3),round(portal[1]-46,3)]
    counters=stations.get(sid,[])
    if not counters:continue
    ordered=sorted(counters,key=lambda s: (s['kind']!='floor',hypot(s['p'][0]-door[0],s['p'][2]-door[2])))
    def add(suffix,station,clip,radius):
        point=station['p']
        rows.append({'id':sid+suffix,'shop':sid,'clip':clip,'p':[round(point[0],3),round(shop['y']+1,3),round(point[2],3)],'door':door,'r':radius})
    add('',ordered[0],programs[cat],17 if cat in ('arcade','restaurant','food') else 12)
    if cat=='food':
        other=max(ordered,key=lambda s:hypot(s['p'][0]-ordered[0]['p'][0],s['p'][2]-ordered[0]['p'][2]))
        if hypot(other['p'][0]-ordered[0]['p'][0],other['p'][2]-ordered[0]['p'][2])>7:
            add('-case',other,'cold-aisle',12)
for court in read('source/v36/public-courts.json'):
    if court['floor'] not in ('RF','B1'):continue
    p=court['p'].copy();p[1]+=1.1
    rows.append({'id':court['zone'],'p':p,'clip':'greenway' if court['floor']=='RF' else 'public-tables','r':15})
for rest in read('assets/v41/roof-rest/mounts.json'):
    p=rest['position'].copy();p[1]+=1.15
    rows.append({'id':rest['id'],'p':p,'clip':'greenway','r':14})
rows.extend([
 {'id':'C1-rain-terrace','p':[43,1,-334],'clip':'greenway','r':21},

 {'id':'B-clock-strike','p':[0,8.15,5.51],'clip':'clock-song','r':31,'event':'clock','atrium':True},
])
# Physical booth anchors come from the fair toggle's own installation catalog.
fair = {'AICHI-kishimen': 'table-service', 'AICHI-seto': 'atelier',
        'B-TIME-AICHI-fair_stage-1':'public-tables', 'C-MELON-TRUCK-melon_food_truck-1':'market-paper',
        'C-KIDS-kids_play_tower-1':'public-tables'}
for asset in read('source/v16/commons.json')['instances']:
    if asset['id'] not in fair: continue
    p=asset['p'].copy(); p[1]+=1.3
    row={'id':asset['id'],'p':p,'clip':fair[asset['id']],'r':16}
    if asset['activation']=='aichi_fair': row['event']='fair'
    rows.append(row)
for site in read('assets/v42/walks/stops.json'):
    clip={'A_2F_045':'atelier','A_2F_046':'paper-pages','A_2F_047':'public-tables',
          'B_B1_109':'market-paper','B_3F_149':'atelier','C_B1_175':'paper-pages','C_B1_GIFT_PAPER':'paper-pages'}.get(site['id'])
    if clip:rows.append({'id':site['id'],'p':site['look'],'clip':clip,'r':10})
for r in rows:
    assert len(r['p'])==3
assert len(rows)==len({r['id'] for r in rows})
out=ROOT/'assets/v42/soundscape/sources.json'
out.write_text(json.dumps(rows,ensure_ascii=False,separators=(',',':'))+'\n')
print(len(rows),len({r['shop'] for r in rows if 'shop' in r}))
