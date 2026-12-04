"""Add store-to-store excursions through actual stairs/bridges or building thresholds.
Inputs come from the assembled Jolt world; never invent a link to the nearest store."""
from pathlib import Path
import collections,json,hashlib,math,sys
root=Path(__file__).resolve().parents[3];stage=Path(sys.argv[1])
def read(s):return json.loads((stage/s).read_bytes())
def write(p,d):
    scratch=p.with_name(p.name+'.tmp');scratch.write_text(json.dumps(d,ensure_ascii=False,separators=(',',':')));scratch.replace(p)
def joined(*parts):
    route=[]
    for part in parts:
        if not part:continue
        if route:
            assert math.dist(part[0],route[-1])<.016,(part[0],route[-1])
        route.extend(part[1:] if route else part)
    return route
d=json.loads((root/'assets/v43/life/tours.json').read_bytes())
links=read('clear-links.json')['links'];ends=collections.defaultdict(list)
for supplement in ['approaches.json','abextra.json','extra-approaches.json']:
    if not (stage/supplement).exists():continue
    for q in read(supplement)['routes']:
        if not any(row['stops']==q['stops'] for row in ends[q['stops'][0]]):ends[q['stops'][0]].append(q)
for k,v in read('extra-clear.json')['links'].items():
    start,far=v['portals']
    if v['purpose']=='lobby':
        for row in ends[start]:
            ends[far].append(dict(row,points=joined(v['path'][::-1],row['points']),stops=[far,row['stops'][1]]))
    if v['purpose']=='entry':
        ends[far].append({'points':[v['path'][-1]],'stops':[far,far],'look':[0.,math.atan2(v['path'][0][0]-v['path'][-1][0],v['path'][0][2]-v['path'][-1][2])]})
        links[k]=dict(v,type='entry')
# Access may also be checked directly ending inside its namesake shop, as prescribed by the signed full-bridge walk.
for k,v in links.items():
    if not k.startswith('AB-'):continue
    code=v['portals'][1];store=k.split('TO-')[1];q=v['path'][-1];p=v['path'][-2]
    if not ends[code]:
        ends[code].append({'points':[q],'stops':[code,store],'look':[0.,math.atan2(p[0]-q[0],p[2]-q[2])]})
choices=collections.defaultdict(list);freq=collections.Counter()
for k,v in sorted(links.items()):
    for rev in (0,1):
        if v['type']=='entry' and rev:continue
        a,b=v['portals'][::(-1 if rev else 1)];bridge=v['path'][::(-1 if rev else 1)]
        for start in ends[a]:
            o=start['stops'][1]
            for dest in ends[b]:
                target=dest['stops'][1]
                points=joined(start['points'][::-1],bridge,dest['points'])
                choices[o].append((k,v['type'],points,target,dest['look'][1],v['zones'][::(-1 if rev else 1)],len(start['points'])-1,len(start['points'])-2+len(bridge)))
def stable(s):return int.from_bytes(hashlib.sha256(s.encode()).digest()[:4],'little')
used=collections.Counter(); stats=collections.Counter()
# Schedule relatively scarce bridge catchments first. Keep all normal v43 trips and alternatives.
queue=[]
for idx,row in enumerate(d['routes']):
    opts=[]
    for src in [row]+([row['alternative']] if 'alternative' in row else []):
        for i,origin in enumerate(src['stops']):
            for opt in choices[origin]:
                opts.append((opt,i,src))
    if opts:queue.append((len({opt[0][0] for opt in opts}),idx,opts))
for _,idx,opts in sorted(queue):
    row=d['routes'][idx]
    def pick_key(e):
        o,n,t=e;k,kind,p,dest,_,_,*_=o
        quota={'entry':5,'bridge':6,'stair':3}[kind]
        return (used[k]/quota, n*.08+stable(row['id']+k+dest)/2**32)
    o,i,s=min(opts,key=pick_key);k,kind,points,dest,look,zones,enter,leave=o
    if used[k]>=({'entry':8,'bridge':8,'stair':4}[kind]):continue
    loc=s['stop_nodes'][i];line=joined(s['points'][:loc+1],points)
    row['excursion']={'points':line,'stops':s['stops'][:i+1]+[dest],'stop_nodes':s['stop_nodes'][:i+1]+[len(line)-1],'look':s['look'][:i+1]+[look],
                      'connector':k,'mode':kind,'end_zones':zones,'crossing':[loc+enter,loc+leave]}
    used[k]+=1;stats[kind]+=1
    # Bin the complete leg. Every original point/edge remains in its previous bin.
    for p,q in zip(line,line[1:]):
        n=max(1,math.ceil(math.dist(p,q)/8))
        for j in range(n+1):
            f=j/n;x=math.floor((p[0]+(q[0]-p[0])*f)/32);z=math.floor((p[2]+(q[2]-p[2])*f)/32)
            bucket=d['sectors'].setdefault(f'{x},{z}',[])
            if idx not in bucket:bucket.append(idx)
# The three CSE basement workshop window bays extend from the north wall
# of the 6 m concourse. Shift only the interior navigation lattice points
# of this street, preserving every named shop threshold and stair landing.
changed=[]
for row in d['routes']:
    if row['floor']!='C-B1':continue
    for role in ('primary','alternative','excursion'):
        tour=row if role=='primary' else row.get(role,{})
        pts=tour.get('points',[])
        for i,point in enumerate(pts):
            if i in tour['stop_nodes'] or not (8.0<=point[0]<=64.0 and abs(point[1]+5.35)<.01 and abs(point[2]+196.5)<.012):continue
            replacement=[point[0],point[1],-197.66]
            pts[i]=replacement
            for j in (i-1,i):
                if j<0 or j+1>=len(pts):continue
                changed.append({'id':row['id'],'variant':role,'path':pts[j:j+2]})
write(stage/'basement-adjustments.json',changed)
for bucket in d['sectors'].values():bucket.sort()
out=root/'assets/v44/life/tours.json';write(out,d)
write(stage/'schedule-summary.json',{'registered_trips':len(d['routes']),'travelers_by_new_activity':stats,'transfer_users_per_link':used,'unused_link_ids':[k for k in links if not used[k]],'surveyed_main_bridges_and_stair_flights':52})
print(stats,used)
