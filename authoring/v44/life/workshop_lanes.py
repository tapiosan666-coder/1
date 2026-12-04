"""Select continuous through-street spans at the three new CSE workshops.
Named customers' stops and terminal locations stay intact. Each replacement is
a supported corridor from the last unchanged point through to the next one."""
import collections,json,math,sys
from pathlib import Path
root=Path(__file__).resolve().parents[3];stage=Path(sys.argv[1]);mode=sys.argv[2]
source=root/'assets/v44/life/tours.json'
doc=json.loads(source.read_bytes());modified={}
approved=json.loads((stage/'clear-street.json').read_bytes())['links'] if mode=='apply' else {}
for row in doc['routes']:
 if row['floor']!='C-B1':continue
 for role,t in [('primary',row)]+[(k,row[k])for k in ('excursion','alternative')if k in row]:
    raw=t['points'];stops=t['stop_nodes'];cross=t.get('crossing',[])
    pts=[];remap={};i=0
    while i<len(raw):
        p=raw[i];remap[i]=len(pts);pts.append(p)
        j=i+1
        while j+1<len(raw) and j not in stops+cross and abs(raw[j][2]+197.66)<.001 and abs(raw[j][1]+5.35)<.01 and 8<=raw[j][0]<=64:j+=1
        if j<=i+1:i+=1;continue
        a=tuple(p);b=tuple(raw[j]);key=' / '.join(str(v) for v in sorted([a,b]));rev=b<a
        modified[key]={'zones':['C-B1']*2,'type':'bridge','path':[list(v)for v in sorted([a,b])],'portals':[]}
        if mode=='apply':
            path=approved[key]['path'][::-1] if rev else approved[key]['path']
            assert math.dist(path[0],p)<.015 and math.dist(path[-1],raw[j])<.015
            pts.extend(path[1:-1])
        i=j
    if mode=='apply':
        t['points']=pts;t['stop_nodes']=[remap[n]for n in stops]
        if cross:t['crossing']=[remap[n]for n in cross]
        # These detours remain inside their original spatial bins, but register
        # any additional 32m bin encountered for deterministic visibility.
        index=doc['routes'].index(row)
        for p,q in zip(pts,pts[1:]):
            n=max(1,math.ceil(math.dist(p,q)/8.))
            for z in range(n+1):
                f=z/n;key=f'{math.floor((p[0]+(q[0]-p[0])*f)/32)},{math.floor((p[2]+(q[2]-p[2])*f)/32)}'
                bucket=doc['sectors'].setdefault(key,[])
                if index not in bucket:bucket.append(index);bucket.sort()
if mode=='prepare':(stage/'workshop-spans.json').write_text(json.dumps(modified))
elif mode=='apply':
 p=source.with_suffix('.tmp');p.write_text(json.dumps(doc,ensure_ascii=False,separators=(',',':')));p.replace(source)
else:raise ValueError(mode)
print(mode,len(modified))
