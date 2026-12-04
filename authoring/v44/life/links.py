"""Find nearby tenants and service anchors for both ends of real stairs and bridges."""
import collections, json, math, sys
from pathlib import Path
root = Path(__file__).resolve().parents[3]
stage = Path(sys.argv[1])
def read(p): return json.loads((root/p).read_bytes())
def save(p,x): (stage/p).write_text(json.dumps(x,separators=(',',':')))
roster=read('assets/v43/life/tours.json')['routes']
levels=['B1','1F','2F','3F','RF']
floor_y=[-5.35,0.,5.525,10.875,16.4]
def level(p):return levels[min(range(5),key=lambda i:abs(floor_y[i]-p[1]))]
doors={}
for row in read('source/physical-routes-v11.json'):
    path=row['points']
    if row['kind']=='two-flight physical stair support' and row['id'].endswith('-UP') and row['id'][0] in 'ABC':
        wing=row['id'][0]
        stops=[wing+'-'+level(p) for p in [path[0],path[-1]]]
        doors[row['id']]={'path':path,'zones':stops,'type':'stair'}
    if 'B bridge into' in row['kind']:
        dest='A' if row['id'].startswith('AB-') else 'C';f=level(path[0])
        doors[row['id']]={'path':path,'zones':['B-'+f,dest+'-'+f],'type':'bridge'}
# A place on an existing outing. Use its exact end point and facing so a transfer
# can be added to the existing visitor without shifting their original stop.
stops=collections.defaultdict(dict)
for r in roster:
    for k,j in enumerate(r['stop_nodes']):
        stops[r['floor']][r['stops'][k]]={'id':r['stops'][k],'kind':'shop','entry':r['points'][j],'look':r['look'][k]}
portals=collections.defaultdict(dict)
for name,door in doors.items():
    for end,(zone,p) in enumerate(zip(door['zones'],[door['path'][0],door['path'][-1]])):
        # Bank at adjacent levels can share the same surveyed landing.
        key=door['type']+':'+':'.join(f'{c:.3f}' for c in p)
        door.setdefault('portals',[]).append(key)
        portals[zone][key]={'id':key,'kind':'portal','entry':p}
groups={}
for zone,ps in portals.items():
    group=dict(ps)
    for port in ps.values():
        close=sorted(stops[zone].values(),key=lambda s:math.dist(s['entry'],port['entry']))
        port['targets']=[s['id'] for s in close[:9] if math.dist(s['entry'],port['entry'])<108.]
        for k in port['targets']:group[k]=stops[zone][k]
    groups[zone]=list(group.values())
save('links.json',doors);save('groups.json',groups)
