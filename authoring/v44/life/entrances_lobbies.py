"""Attach the original stair lobby approaches and the existing three public entrances."""
import json,math,sys,collections
from pathlib import Path
root=Path(__file__).resolve().parents[3];stage=Path(sys.argv[1])
rd=lambda s: json.loads((root/s).read_bytes())
write=lambda name,data:(stage/name).write_text(json.dumps(data))
rows=rd('assets/v43/life/tours.json')['routes']; stops=collections.defaultdict(dict)
for r in rows:
    for i,j in enumerate(r['stop_nodes']):stops[r['floor']][r['stops'][i]]={'id':r['stops'][i],'kind':'shop','entry':r['points'][j],'look':r['look'][i]}
links={};groups=collections.defaultdict(dict)
def port(zone,code,p):
    ds=stops[zone]
    targets=sorted(ds,key=lambda k:math.dist(ds[k]['entry'],p))[:8]
    for t in targets:groups[zone][t]=ds[t]
    groups[zone][code]={'id':code,'kind':'portal','entry':p,'targets':targets}
for src in rd('source/physical-routes-v11.json'):
    id=src['id']
    if not id.startswith('B-') or not id.endswith('ACCESS-STAIR'):continue
    points=src['points'];key=id.split('-');zone='B-'+key[2];code='hall:'+id
    links[id]={'type':'bridge','purpose':'lobby','path':points,'zones':[zone,zone],'portals':[code,'stair:'+':'.join('%.3f'%c for c in points[-1])]}
    port(zone,code,points[0])
entries=rd('source/v28/entrances.json');entries['A']={'p':[298,0,-58],'n':[1,0]}
for wing,entry in entries.items():
    id=wing+'-ENTRANCE-01';zone=wing+'-1F';px,y,pz=entry['p'];nx,nz=entry['n']
    y=0.;inside=3.2 if wing=='C' else 5.
    points=[[round(px+nx*t,3),y,round(pz+nz*t,3)] for t in [inside,2.2,0.,-2.2,-5.]]
    code='entry:'+id;port(zone,code,points[0])
    links[id]={'type':'bridge','purpose':'entry','path':points,'zones':[zone,zone],'portals':[code,id+'/outside']}
write('extras.json',links);write('extra-groups.json',{z:list(d.values())for z,d in groups.items()})
