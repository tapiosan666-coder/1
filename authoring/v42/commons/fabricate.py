"""Create native-size reusable models and exact world-space customer/worker anchors."""
from collections import defaultdict
import hashlib
import json,math,sys
from pathlib import Path
from programs import PROGRAMS,west_atelier
from furniture import Builder,Shop,v,BRASS,DARKWOOD
stage=Path(sys.argv[1]);stage.mkdir(parents=True,exist_ok=True)
if not (stage/'sites.json').is_file():
 (stage/'sites.json').write_bytes(Path(__file__).with_name('installations.json').read_bytes())
rows=json.loads((stage/'sites.json').read_text());kits={}; cells=defaultdict(list);actors=[]
for r in rows:
 k='%s_%s_%d'%(r['program'],int(r['tier']),r['variant'])
 programme=PROGRAMS[r['program']]
 if r['id']=='A_2F_045':
  k='West_Atelier';programme=west_atelier
 if k not in kits:
  b=Builder(stage,k,(0,0,0));s=Shop(b,int(r['tier']),r['variant']);programme(s,r['w'],r['d'],r['h']);data=b.write()
  data['colliders']=s.hit;data['anchors']=s.roles;kits[k]=data
 y=r['ground'];ang=r['yaw'];co,si=math.cos(ang),math.sin(ang)
 cell='%s_%s_%d_%d'%(r['wing'],r['floor'],math.floor(r['x']/32),math.floor(r['z']/32))
 cells[cell].append([k,r['x'],y,r['z'],ang,r['id']])
 for a in kits[k]['anchors']:
  u,dy,lz=a['p'];nx,nz=a['dir']
  p=[round(r['x']+u*co+lz*si,3),round(y,3),round(r['z']-u*si+lz*co,3)]
  role=a['role']
  actors.append(dict(id=r['id']+'-'+role+'-'+str(len(actors)),site=r['id'],wing=r['wing'],floor=r['floor'],p=p,facing=[round(nx*co+nz*si,4),round(-nx*si+nz*co,4)],role=role,seat_height=dy if role=='sit' else None,program=r['program'],merchant=r['merchant']))
# Individually pivoted steelwork on the demonstration clock: common tooth module, meshing
# pitch circles, concentric axle and raised ticks. Gear ratios match the driving shaft.
moving={}
builder=lambda name:Builder(stage,name,(0,0,0))
for idx,count in enumerate([18,13,11]):
 key='gear_'+str(count);b=builder(key);shop=Shop(b,0,1);r=.0145*count;root=r-.020;tip=r+.017
 flank=[]
 for i in range(count):
  for da,rad in [(-.45,root),(-.22,tip),(.19,tip),(.43,root)]:
   a=math.tau*(i+da)/count;flank.append((math.cos(a)*rad,math.sin(a)*rad))
 brass=['b89d69','957455','b68a5b'][idx]
 for i,(x,y) in enumerate(flank):
  nx,ny=flank[(i+1)%len(flank)]
  a0=math.atan2(y,x);a1=math.atan2(ny,nx);ri=root*.69
  pts=[(math.cos(a0)*ri,math.sin(a0)*ri),(x,y),(nx,ny),(math.cos(a1)*ri,math.sin(a1)*ri)]
  b.face([v(px,py,.021) for px,py in pts],brass,'metal')
  b.face([v(px,py,-.021) for px,py in pts[::-1]],brass,'metal')
  b.face([v(x,y,-.021),v(nx,ny,-.021),v(nx,ny,.021),v(x,y,.021)],brass,'metal')
 for k in range(5):
  a=math.tau*k/5;b.beam(v(0,0,0),v(root*.81*math.cos(a),root*.81*math.sin(a),0),.015,.019,brass,'metal',6)
 b.beam(v(0,0,-.025),v(0,0,.036),.035,.040,brass,'metal',12)
 moving[key]=b.write()
for key,l,w,col in [('Hour',.53,.064,'f6e5b4'),('Minute',.77,.044,'faf1d5')]:
 b=builder(key);b.blade([v(0,-.105,0),v(-w*.53,.042,0),v(-w*.66,l*.36,0),v(0,l,0),v(w*.66,l*.36,0),v(w*.53,.042,0)],col,mat='metal',thick=.018)
 b.beam(v(0,0,-.008),v(0,0,.021),.046,.046,BRASS,'metal',12);moving[key]=b.write()
(stage/'fabrication.json').write_text(json.dumps({'kits':kits,'cells':cells,'moving':moving},separators=(',',':')))
(stage/'activities.json').write_text(json.dumps(actors,ensure_ascii=False,indent=1))
print(len(kits),'unique native models',len(cells),'streaming cells',len(actors),'activity anchors')
