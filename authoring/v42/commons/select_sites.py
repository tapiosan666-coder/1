"""Distribute supported public programmes to host storefronts and atrium edges without closing the event floor."""
from collections import Counter,defaultdict
import json,math,sys
from pathlib import Path
stage=Path(sys.argv[1])
rd=lambda f:json.loads((stage/f).read_text())
pools=defaultdict(list)
for r in rd('supported.json')['sites']:pools[r['wing'],r['floor']].append(r)
sites=[]; focus=[]
def dis(a,b): return math.hypot(a['x']-b['x'],a['z']-b['z'])
def distance(r,p):return math.hypot(r['x']-p[0],r['z']-p[1])
def host(r):
 c=r['category'];wing=r['wing'];fl=r['floor']
 if fl=='RF':return ['terrace','botany','tea'][int(abs(r['x']))%3]
 if c in ('book','music','stationery','gallery','cinema'):return 'press'
 if c in ('cafe','restaurant'):return 'tea'
 if c in ('food','pharmacy'):return 'market'
 if c in ('garden','florist','outdoor','pet'):return 'botany'
 if c in ('home','apparel','beauty','accessories','shoes','optics'):return 'design'
 return 'reading'
def designate(r,program,feature=False):
 r=r.copy();r['program']=program;r['id']=f"{r['wing']}_{r['floor']}_{len(sites)+1:03d}";r['variant']=(len(sites)+int(r['tier']))%3
 sites.append(r)
 if feature:focus.append(r)
 return r
features={
 ('A','2F'):[((351,-45),'design'),((348,-14),'press'),((321,-23),'reading'),((364,-30),'tea')],
 ('B','3F'):[((19,-1),'clock'),((-20,-12),'reading'),((3,28),'press'),((10,-19),'tea')],
 ('B','1F'):[((-194,-20),'botany'),((151,0),'press')],
 ('A','RF'):[((337,-34),'terrace'),((576,-32),'botany'),((475,131),'tea')],
 ('C','RF'):[((-44,-184),'terrace'),((-153,-308),'tea')],
 ('B','RF'):[((-216,1),'tea'),((-162,-4),'terrace'),((180,-7),'botany')]
}
sites_by_floor={}
for wing in 'ABC':
 for level in ['B1','1F','2F','3F','RF']:
  key=(wing,level); group=[];pool=pools[key]
  for target,prog in features.get(key,[]):
   cand=[r for r in pool if distance(r,target)<35 and all(dis(r,p)>10.8 for p in group)]
   if not cand:continue
   r=min(cand,key=lambda r:distance(r,target)+r['tier']*6)
   group.append(designate(r,prog,True))
  while pool:
   spacing=43. if level=='RF' else (38. if wing=='C' else 34.)
   cand=[r for r in pool if all(dis(r,p)>spacing for p in group)]
   if not cand:break
   def score(r):
    far=min([dis(r,p) for p in group]+[95]); comp=sum(1 for p in group if p['merchant']==r['merchant'])
    return far*.10-3.5*r['tier']-min(r['nearest_store_m'],50)*.047-comp*2.25
   r=max(cand,key=score);prog=host(r);same=[p for p in group if p['program']==prog and dis(p,r)<96.]
   if len(same)>=2:prog='botany' if prog!='botany' and level!='B1' else 'press'
   group.append(designate(r,prog))
  if (wing,level)==('B','B1'):
   r=dict(wing='B',floor='B1',y=-5.35,x=-14.9,z=21.75,yaw=math.atan2(-11.6,-13.15),w=10.9,d=3.68,h=3.32,
          tier=0,merchant='BB1-MARKET',brand='BB1-MARKET',category='food',ground=-5.35,edge_distance=None,stand=[-18.5,-5.35,24.5])
   group.append(designate(r,'orchard',True))
  sites_by_floor[wing+'-'+level]=len(group)
# Reuse the physical bases of four fitted wall bays along B1. The entire shop window is
# shallower than the v40 timber trolley rail (0.3425 m). Select an acoustic infill bay,
# leaving every existing map, sign and portal in view.
root=Path(__file__).resolve().parents[3]
for i,wall in enumerate(json.loads((root/'authoring/v40/density/basement/wall_faces.json').read_text())):
 nx,nz=wall['normal'];yaw=math.atan2(nx,nz);count=max(1,round(wall['length']/5.35));width=wall['length']/count
 j=[1,2,1,0][i];u=-wall['length']/2+(j+.5)*width
 x,z=wall['mid'][0]+nz*u,wall['mid'][1]-nx*u
 row=dict(wing='B',floor='B1',x=x,z=z,yaw=yaw,y=-5.35,ground=-5.35,w=3.72,d=.337,h=3.15,tier=0,
          merchant='BB1-MARKET',brand='B1 MARKET HALL',category='food',stand=[x+nx*2.1,-5.35,z+nz*2.1])
 r=designate(row,'pantry',False);r['variant']=i%3
 sites_by_floor['B-B1']+=1
# Keep the documented observation point on the actual swept public floor at narrow edges.
corrections=json.loads((Path(__file__).with_name('approaches.json')).read_text())
for r in sites:
 if r['id'] in corrections:r['stand']=corrections[r['id']]
(stage/'sites.json').write_text(json.dumps(sites,ensure_ascii=False,separators=(',',':')))
(stage/'featured.json').write_text(json.dumps(focus,ensure_ascii=False,indent=1))
print('Selected',len(sites),sites_by_floor,Counter(r['program'] for r in sites))
