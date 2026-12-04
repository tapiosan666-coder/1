import json,sys,math
from collections import defaultdict
from pathlib import Path
root=Path(__file__).resolve().parents[3]
def load(p):return json.loads(Path(p).read_bytes())
source=load(root/'assets/v42/life/visits.json')
rows=[r for b in source['sectors'].values() for r in b]
if sys.argv[1]=='prepare':
    failures={r[0] for r in load(sys.argv[2])['v42_activity_conflicts']}
    stores={r['id']:r for r in load(root/'source/v36/thresholds.json')}
    groups=defaultdict(list)
    for r in rows:
        if r[0] not in failures:continue
        id=r[0].split('/')[0];s=stores[id]
        groups[s['wing']+'-'+s['floor']].append(dict(id=id,station=r[0],entry=r[4],a=r[3],b=r[4],yaw=r[5]))
    Path(sys.argv[3]).write_text(json.dumps(groups))
else:
    fits=load(sys.argv[2]);assert not fits['unresolved'],fits['unresolved'];edits=fits['corrections']
    buckets=defaultdict(list)
    for r in rows:
        if r[0] in edits:r[3],r[4]=edits[r[0]]
        buckets[f"{math.floor(r[4][0]/32)},{math.floor(r[4][2]/32)}"].append(r)
    source['sectors']=dict(buckets)
    (root/'assets/v43/life/visits.json').write_text(json.dumps(source,separators=(',',':')))
