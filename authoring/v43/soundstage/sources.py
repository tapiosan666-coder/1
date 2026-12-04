"""Position voices at the same shop thresholds, concourses and seats as the environment."""
import hashlib
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
def read(p):return json.loads((ROOT/p).read_text())
def stable(s):return int.from_bytes(hashlib.blake2s(s.encode(),digest_size=2).digest(),'little')

rows=[]
def add(uid,clip,p,r,**kwargs):
    rows.append(dict(id=uid,clip=clip,p=[round(float(v),3) for v in p],r=r,**kwargs))

shops={r['id']:r for r in read('source/v39retail/candidates.json')}
for s in read('assets/v42/soundscape/sources.json'):
    if s.get('id')!=s.get('shop') or 'shop' not in s:continue
    c=shops[s['shop']]['category'];chance=stable(s['shop'])
    if c=='food':
        add(s['id']+'-checkout','counter-till',s['p'],8,door=s['door'],space='shop')
    elif c in ('apparel','music','stationery','cafe') and chance%3==0:
        p=s['p'].copy();p[1]+=1.60
        add(s['id']+'-ceiling-speaker','boutique-score',p,13,door=s['door'],space='shop')

venues=read('source/v36/public-courts.json')
for site in venues:
    p=site['p'].copy();p[1]+=2.72
    w=site['wing'];exterior=site['floor']=='RF' or (w=='C' and site['floor']!='B1')
    add(site['zone']+'-public-address','pa-'+w.lower(),p,34,space='open' if exterior else 'hall',event='address',wing=w)
for sector in read('assets/v42/life/visits.json')['sectors'].values():
    for actor in sector:
        if actor[1]!='talk':continue
        p=actor[3].copy();p[1]+=1.46
        if any(q.get('people') and sum((a-b)**2 for a,b in zip(q['p'],p))<36 for q in rows):continue
        add(actor[0]+'-voice','gallery-conversation',p,9,people=True,actor=actor[0],space='open' if p[2]<-180 and p[1]>0 else 'shop')
for rid,clip,p,r in [
    ('KilnCounter','bake-service',[-153.84,-4.22,-334.32],12),
    ('TidalBasin','tide-basin',[41.8,1.05,-322.3],33),
    ('OrchardMarket','bake-service',[32.2,1.1,-366.3],12),
    ('HerbGallery','terrace-canopy',[27.3,6.7,-199.85],16),
    ('TerraceTable','boutique-score',[44.5,12.04,-196.35],12),
    ('SunsetArbour','terrace-canopy',[-54.4,18.6,-185.0],19)]:
    add('C43-'+rid,clip,p,r,space='shop' if rid=='KilnCounter' else 'open')
for st in read('assets/v42/walks/stops.json'):
    if st['id'] in ('A_B1_001','B_B1_109'):
        add(st['id']+'-market-kitchen','bake-service',st['look'],11,space='shop')
assert len({q['id'] for q in rows})==len(rows)
(ROOT/'assets/v43/soundstage/sources.json').write_text(json.dumps(rows,ensure_ascii=False,separators=(',',':'))+'\n')
print('Positioned sound sources:',len(rows))
