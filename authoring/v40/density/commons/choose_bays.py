"""Select independent retail exhibits in physically supported, already-accessible concourse bays."""
from collections import Counter
from pathlib import Path
from itertools import groupby
import math,json,sys
root=Path(__file__).resolve().parents[4]
out=Path(sys.argv[1]); records=json.loads((out/'supported.json').read_text())['sites']
slots=json.loads((root/'source/v40_stream/retired_es_slots.json').read_text())
def keeps_landings(r):
    for slot in slots:
        if abs(slot['y']-r['y'])>.17:continue
        x,z=r['x']-slot['c'][0],r['z']-slot['c'][1];u,v=slot['u']
        a,b=abs(x*u+z*v),abs(x*v-z*u)
        # Existing clear landing crossings extend beyond the old machinery body.
        rad=math.hypot(r['w'],r['d'])*.5
        if a<slot['half_length']+2.1+rad and b<slot['half_width']+1.8+rad:return False
    return True
stores={r['id']:r for r in json.loads((root/'source/v37/departments.json').read_text())}
def dis(a,b):return math.hypot(a['x']-b['x'],a['z']-b['z'])
features=[];views=[]
for (wing,fl),rs in groupby(records,lambda r:(r['wing'],r['floor'])):
    pool=list(rs);count=4 if (wing,fl)==('B','RF') else 7 if fl=='RF' else (11 if fl in ('B1','2F','3F') else 9)
    counts=Counter(); block=[];picked=[]
    for r in pool:
        c=stores[r['merchant']]['category'];r['category']=c
        if c=='service' and fl!='RF':r['program']='collection'
        if c=='pharmacy':r['program']='botany'
        if c in ('mobile','electronics','music'):r['program']='sound'
        if r['program']=='play' and c not in ('toy','arcade','sports'):r['program']='sound'
    while len(picked)<count:
        viable=[r for r in pool if r['merchant'] not in block and all(dis(r,t)>(20 if wing=='C' else 23) for t in picked)]
        if not viable and (wing,fl)==('B','RF'):viable=[r for r in pool if all(dis(r,t)>27 for t in picked)]
        if not viable:break
        def priority(r):
            dist=min([dis(r,q) for q in picked] or [50])
            return r['w']*.8+min(100,dist)*.06 - counts[r['program']]*1.45-min(40,r['dist'])*.042
        r=max(viable,key=priority);r['id']=f"{wing}_{fl}_{len(picked)+1:02d}";picked.append(r);counts[r['program']]+=1;block.append(r['merchant'])
    for i,original in enumerate(picked):
        if keeps_landings(original):continue
        candidates=[r for r in pool if keeps_landings(r) and r['merchant']==original['merchant'] and all(dis(r,t)>18 for t in picked if t is not original)]
        if not candidates:raise ValueError('No clear alternate for '+original['id'])
        chosen=max(candidates,key=lambda r:r['w']-.05*r['dist'])
        chosen['id']=original['id'];picked[i]=chosen
    # Pick one ground-checked customer view per floor. Visitor's eye is 1.61 m above grade.
    best=max(picked,key=lambda r:r['w'] + (.25 if r['program'] in ('coffee','harvest','botany','press') else 0))
    for r in picked:
        r['fixture']=r['program']
        if r['floor']=='RF' and r['program']=='coffee':r['fixture']='terrace'
        if r['floor']=='RF' and r['program']=='botany':r['fixture']='arbor'
        if r['category'] in ('pharmacy','beauty'):r['fixture']=r['program']='cosmetic'
        if r['category']=='shoes':r['fixture']=r['program']='footwear'
        if r['category'] in ('arcade','toy'):r['fixture']=r['program']='tabletop'
        s=r['stand'];v=[s[0],round(s[1]+1.61,3),s[2]]
        r['camera']=v;r['target']=[r['x'],round(r['ground']+1.18,3),r['z']]
    views.append({k:best[k] for k in ['wing','floor','id','title','program','camera','target']})
    print(wing,fl,len(picked),dict(counts));features+=picked
(out/'sites.json').write_text(json.dumps(features,ensure_ascii=False,indent=1))
(out/'views.json').write_text(json.dumps(views,ensure_ascii=False,indent=1))
