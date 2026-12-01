"""Cut measured gallery elevations, open-span sculpture, bridge ribs and weather shelters into native mesh cells."""
from collections import Counter,defaultdict
from pathlib import Path
import math,struct,json,sys,random
import numpy as np
from shapely.geometry import Point,LineString,Polygon
from shapely import STRtree,affinity
root=Path(__file__).resolve().parents[2];src=root/'source/v39architecture';stage=Path(sys.argv[1]);stage.mkdir(exist_ok=True,parents=True)
read=lambda f:json.loads(f.read_text());save=lambda f,r:f.write_text(json.dumps(r,separators=(',',':')))
# material modes 0 metal oxide/solid, 1 stone, 2 millwork, 3 woven shade, 4 emissive, 5 architectural print.
def finish(rgb,mode=0,rough=.55,metal=.0):
 return tuple(int(rgb[i:i+2],16)/255. for i in (0,2,4))+(metal,mode,rough)
brass=finish('b39763',0,.37,.73); alu=finish('a5aaae',0,.32,.74);iron=finish('38474a',0,.50,.60)
base=[finish('cbbfaf',1,.62),finish('c2baa5',1,.72),finish('c4a18b',1,.78)]
wood=[finish('885d3e',2,.6),finish('b68859',2,.68),finish('895b43',2,.73)]
trim=[brass,finish('826b50',0,.51,.59),finish('6b8585',0,.54,.65)]
dark=[finish('434448',0,.61),finish('42433c',0,.63),finish('535358',0,.68)]
lit=finish('fff1d2',4,.45);print_face=finish('ffffff',5,.72)
canvas=[finish('d7cbab',3,.84),finish('b8c4a8',3,.85),finish('e3c495',3,.87)]
cell_size=40;chunks={};stats=Counter();manifest=[]
def unit(p):return p/max(1e-12,np.linalg.norm(p))
def cell(x,y,z,angle,key):
 global O,B,V,I,hashed,center
 cx,cz=math.floor(x/cell_size),math.floor(z/cell_size);level=round(y/5.44)
 code=f'{key}_{level}_{cx}_{cz}'
 if code not in chunks:chunks[code]=([],[],{},[cx*cell_size+cell_size/2,level*5.44,cz*cell_size+cell_size/2],key)
 V,I,hashed,center,_=chunks[code];O=np.array([x,y,z])-center;co,si=math.cos(angle),math.sin(angle)
 B=np.array([[co,0,si],[0,1,0],[-si,0,co]])
def face(ps,n,m,uvs=None):
 a=np.asarray(ps);n=unit(np.asarray(n,dtype='d'));wp=a@B.T+O;wn=B@n
 edge1=a[1]-a[0];edge2=a[2]-a[0]
 invert=np.cross(edge1,edge2).dot(n)>0
 if uvs is None:
  if abs(n[1])>.55:uvs=a[:,[0,2]]*.78
  elif abs(n[0])>.75:uvs=a[:,[2,1]]*.83
  else:uvs=a[:,[0,1]]*.83
 idx=[]
 for p,uv in zip(wp,uvs):
  data=struct.pack('<14f',*p,*wn,*m[:4],*uv,m[4],m[5])
  j=hashed.get(data)
  if j is None:j=len(V);V.append(data);hashed[data]=j
  idx.append(j)
 for i in range(1,len(ps)-1):
  I.extend((idx[0],idx[i+1],idx[i]) if invert else (idx[0],idx[i],idx[i+1]))
def solid_box(x,y,z,w,h,d,m):
 l,r=x-w/2,x+w/2;b,t=y-h/2,y+h/2;back,front=z-d/2,z+d/2
 face([(l,b,front),(r,b,front),(r,t,front),(l,t,front)],(0,0,1),m)
 face([(r,b,back),(l,b,back),(l,t,back),(r,t,back)],(0,0,-1),m)
 face([(r,b,back),(r,b,front),(r,t,front),(r,t,back)],(1,0,0),m)
 face([(l,b,front),(l,b,back),(l,t,back),(l,t,front)],(-1,0,0),m)
 face([(l,t,back),(r,t,back),(r,t,front),(l,t,front)],(0,1,0),m)
 face([(l,b,front),(r,b,front),(r,b,back),(l,b,back)],(0,-1,0),m)
def tube(p,q,rx,rz,mat,sides=6):
 l=np.array(p);r=np.array(q);axis=unit(r-l)
 a=unit(np.cross(axis,[0,0,1] if abs(axis[2])<.82 else [0,1,0]));b=np.cross(axis,a)
 ring=[a*math.cos(2*math.pi*i/sides)*rx+b*math.sin(2*math.pi*i/sides)*rz for i in range(sides)]
 for i,v in enumerate(ring):
  vv=ring[(i+1)%sides];face([l+v,r+v,r+vv,l+vv],unit(v+vv),mat)
def strip(points,width,depth,mat):
 # Ruled rectangular strips produce continuous curved lintels and load rails.
 for a,b in zip(points,points[1:]):
  v=np.asarray(b)-a;n=unit(np.cross(v,np.array([0,0,1.])))
  if np.linalg.norm(n)<.5:n=np.array([1.,0,0])
  h=np.cross(unit(v),n)
  p=np.asarray(a);q=np.asarray(b);offset=[-n*width/2-h*depth/2,n*width/2-h*depth/2,n*width/2+h*depth/2,-n*width/2+h*depth/2]
  for i in range(4):
   j=(i+1)%4;face([p+offset[i],q+offset[i],q+offset[j],p+offset[j]],unit(offset[i]+offset[j]),mat)
def picture(x,y,z,w,h,wing,v):
 # Pixel gutters and half-texel insets preserve the border at all mip levels.
 tw,th=1064*3,360*4;u0=(wing*1064+4.5)/tw;u1=(wing*1064+1059.5)/tw
 v0=(v*360+4.5)/th;v1=(v*360+355.5)/th
 face([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],(0,0,1),print_face,[(u0,v1),(u1,v1),(u1,v0),(u0,v0)])
def lateral_trim(p,w,mat):
 x,y,z=p;solid_box(x,y,z,w,.028,.044,mat)
def panel(s,art,cell_family="gallery"):
 wing='ABC'.index(s[0]);w=s[6];seed=s[9];rng=random.Random(seed);lo,hi=s[7:9];h=hi-lo
 cell(s[3],s[2],s[4],s[5],cell_family)
 # The entire built-out depth stays below 9 cm; opening checks include the full perimeter.
 solid_box(0,(lo+hi)/2,.020,w,h,.038,dark[wing]);solid_box(0,lo+.10,.041,w-.045,.16,.040,trim[wing])
 # Honour full-size stone return joints; alternating coursing belongs to the material, not a printed grid.
 joints=max(2,round(w/(1.32+wing*.12)));sw=(w-.06)/joints
 for i in range(joints):
  xx=(i-(joints-1)/2)*sw;solid_box(xx,(lo+hi)/2+.09,.043,sw-.017,h-.24,.038,base[wing])
 top=hi-.12;lateral_trim((0,top,.066),w-.02,trim[wing])
 mid=(lo+hi)/2+.10
 # Inlaid picture fields alternate with folded metal, timber wave fins or glazed ceramic ribs.
 pw=min(w*.58,8.4);ph=min(1.64,pw*.355);px=((w-pw)*.34)*(-1 if seed%2 else 1)
 if art:
  solid_box(px,mid,.062,pw+.145,ph+.15,.027,dark[wing]);picture(px,mid,.081,pw,ph,wing,seed%4)
  for yn in [mid-ph/2-.029,mid+ph/2+.029]:lateral_trim((px,yn,.084),pw+.09,trim[wing])
  for sn in [-1,1]:
   solid_box(px+sn*(pw/2+.031),mid,.079,.030,ph+.07,.031,trim[wing])
 else:
  # Quiet elevations carry a site-long bronze or timber relief with two different sweep lines.
  for band in range(2):
   sp=[]
   for j in range(33):
    u=j/32;xx=px+(u-.5)*pw
    sp.append((xx,mid+(.18+.12*wing)*math.sin(1.8*math.pi*u+(seed%9)*.4)+.17*(band-.5)+(.12 if band else -.08)*math.sin(3.3*u+seed),.071+.015*math.sin(math.pi*u)))
   strip(sp,.046 if wing==0 else .088,.025,trim[wing] if band else wood[wing])
 # Formed and fluted surfaces have real shadow, taper and thickness, with clearance behind a bench or at face level.
 intervals=[(-w/2+.14,px-pw/2-.13),(px+pw/2+.13,w/2-.14)]
 for left,right in intervals:
  if right-left<.54:continue
  size=right-left;n=max(2,int(size/[.47,.29,.39][wing]))
  for j in range(n):
   u=(j+.5)/n;xx=left+size*u; amplitude=.5+.5*math.sin(u*math.pi*2+(seed%5)*.61)
   hh=.64+amplitude*(1.42 if wing==1 else 1.22)
   if wing==0:
    ww=min(.32,size/n*.65);cy=mid+.22*math.sin(u*4.2+seed);pts=[(xx-ww*.5,cy-hh*.5,.066),(xx+ww*.5,cy-hh*.5+.16,.068),(xx+ww*.5,cy+hh*.5,.072),(xx-ww*.5,cy+hh*.5-.16,.067)]
    apex=(xx-.018,cy,.099);
    for a,b in zip(pts,pts[1:]+pts[:1]):face([a,b,apex],(0,0,1),trim[wing] if a==pts[0] or a==pts[1] else alu)
   elif wing==1:
    xx1=xx+(.045+.025*amplitude);solid_box(xx1,mid-.05+.10*math.cos(u*4),.079,.071,hh,.041,wood[wing])
   else:solid_box(xx,mid,.078,.13,hh,.035,trim[wing]);solid_box(xx,mid+.16,.091,.020,hh*.67,.01,base[wing])
 for dx in [-1,1]:solid_box(dx*(w/2-.02),mid,.054,.035,h-.06,.058,trim[wing])
 # Grazing strip just beneath the folded top rail.
 solid_box(0,top-.021,.076,w-.14,.009,.01,lit)
def shade(s):
 wi='ABC'.index(s[1]);cell(s[3],s[5],s[4],s[6],'roof')
 # Two shoes and columns fit entirely into the preexisting bench's solid footprint.
 for x in [-1.53,.52]:
  solid_box(x,.020,-.29,.21,.04,.14,iron);tube((x,.045,-.29),(x,2.81,-.29),.048,.048,trim[wi],8)
  tube((x,2.33,-.29),(x,2.83,.69),.031,.031,trim[wi]);tube((x,2.78,-.29),(x,2.84,1.02),.040,.040,trim[wi])
 # Forms change with each wing: a gently cambered folded metal blade, ribbed timber canopy and tensile sail.
 width=3.47;xs=np.linspace(-2.22,1.25,13);zs=np.linspace(-.61,1.16,7)
 def roof(x,z):
  u=(x+2.22)/width;v=(z+.61)/1.77
  if wi==0:return 2.88+.14*(1-(2*v-1)**2)+.035*u
  if wi==1:return 2.89+.24*(1-(2*u-1)**2)-.09*v
  return 2.89+.36*((2*u-1)*(2*v-1))-.09*(1-(2*u-1)**2)
 mat=[finish('cabda5',0,.40,.54),wood[wi],canvas[wi]][wi]
 for i in range(len(xs)-1):
  for j in range(len(zs)-1):
   if wi==1 and i%3==2:continue
   pts=[(x,roof(x,z),z) for x,z in [(xs[i],zs[j]),(xs[i+1],zs[j]),(xs[i+1],zs[j+1]),(xs[i],zs[j+1])]]
   n=unit(np.cross(np.array(pts[3])-pts[0],np.array(pts[1])-pts[0]));face(pts,n,mat);face([(x,y-.029,z) for x,y,z in pts],-n,canvas[wi] if wi!=1 else mat)
 for z in [zs[0],zs[-1]]:
  strip([(x,roof(x,z)-.013,z)for x in xs],.034,.04,trim[wi])
 for x in [xs[0],xs[-1],-1.53,.52]:
  for z1,z2 in zip(zs,zs[1:]):
   tube((x,roof(x,z1)-.047,z1),(x,roof(x,z2)-.047,z2),.022,.022,trim[wi])
def bridge(s):
 wi='ABC'.index(s[1]);ys=min(s[7]);cell(s[3],ys,s[4],s[6],'arch')
 for x in [-1.10,1.10]:
  for z in [-1.56,1.56]:
   solid_box(x,-.022,z,.18,.045,.18,trim[wi]);tube((x,-.03,z),(x,-.38,z),.026,.026,alu)
  tube((x,-.40,-1.57),(x,-.40,1.57),.045,.045,trim[wi])
 for zi in range(7 if wi==1 else 5):
  z=-1.52+3.04*zi/(6 if wi==1 else 4);pts=[]
  for x in np.linspace(-1.10,1.10,13):
   u=x/1.10;pts.append((x,-.40+.17*(1-u*u),z+.075*math.sin(math.pi*u)*(1 if zi%2 else -1)))
  strip(pts,.040,.087,wood[wi] if wi else brass)
  if zi in [0,4]:strip([(x,y-.027,z)for x,y,z in pts],.014,.016,lit)
def rim(s):
 wi='ABC'.index(s[0]);y=min(s[7]);cell(s[3],y,s[4],s[6],'atrium')
 for x in [-1.85,1.85]:
  for z in [-.36,.24]:
   solid_box(x,-.018,z,.26,.05,.24,iron)
  # Paired triangular brackets transfer the cantilever back into the underside of the slab.
  tube((x,-.05,-.36),(x,-.43,1.94),.043,.043,trim[wi])
  tube((x,-.055,.24),(x,-.43,1.94),.031,.031,alu)
  tube((x,-.43,1.94),(x,-.89,1.88),.016,.016,alu)
 tube((-1.87,-.88,1.88),(1.87,-.88,1.88),.029,.029,trim[wi],8)
 if wi==0:
  # An origami fan made of folded anodized blades, open between each vane to keep the void legible.
  for j in range(17):
   u=(j+.5)/17;xx=(u-.5)*3.72;length=.65+.95*math.sin(math.pi*u)**.7
   top=-.98+.09*math.cos(math.pi*2*u);dy=length;tilt=(u-.5)*.62;zz=1.87+math.sin(u*math.pi)*.12
   tube((xx,-.88,1.88),(xx,top,zz),.008,.008,alu,4)
   pts=[(xx-.072,top,zz),(xx+.072,top,zz),(xx+.108+tilt,top-dy+.07,zz+.08),(xx-.008+tilt,top-dy,zz+.10)]
   ridge=(xx+tilt*.56,top-dy*.62,zz+.194);pats=(brass,finish('b6a27a',0,.38,.7),alu,finish('e0c891',0,.36,.61))
   for k in range(4):face([pts[k],pts[(k+1)%4],ridge],(0,0,1),pats[(j+k)%4])
 else:
  # Individual standing lens-shaped acoustic leaves; their changing twist exposes both backs and edges across the balcony.
  shades=[wood[wi],finish('af8961',2,.64),finish('648176',0,.48,.22),finish('b89b70',0,.4,.50)]
  for j in range(13):
   u=(j+.5)/13;xx=(u-.5)*3.63;h=.82+.72*math.sin(math.pi*u)**.9;top=-.95-.22*math.sin(math.pi*2*u);ph=u*3.8
   tube((xx,-.88,1.88),(xx,top,1.86),.009,.009,alu,5)
   centers=[]
   for k in range(12):
    t=k/11;ww=.145*math.sin(math.pi*t)**.78;twist=ph+.94*t;cx=xx+.11*math.sin(math.pi*t+ph);z=1.86+.15*math.sin(t*2.1+ph)
    centers.append(((cx-math.cos(twist)*ww,top-h*t,z-math.sin(twist)*ww),(cx,top-h*t,z+.034*math.sin(math.pi*t)),(cx+math.cos(twist)*ww,top-h*t,z+math.sin(twist)*ww)))
   for c,d in zip(centers,centers[1:]):
    for k in [0,1]:
     pts=[c[k],d[k],d[k+1],c[k+1]];n=unit(np.cross(np.array(pts[1])-pts[0],np.array(pts[2])-pts[0]))
     if np.linalg.norm(n)<.5:continue
     face(pts,n,shades[(j+k)%4])
def make_spans():
 all=read(src/'surveyed-facades.json')+read(src/'court-facades.json');stores=read(root/'source/v17/brands.json');courts=read(root/'source/v36/public-courts.json')
 signs=read(root/'source/v32/signs.json');blocked=defaultdict(list)
 for s in stores:
  x,_,z=s['sign_position'];nx,nz=s['normal'];hw=s['max_width_m']*.5+.24
  blocked[s['wing'],s['floor']].append(LineString([(x-nz*hw,z+nx*hw),(x+nz*hw,z-nx*hw)]).buffer(.49))
 for c in courts:
  d=c.get('wall')
  if not d:continue
  x,_,z=d['p'];nx,_,nz=d['n'];cd=d.get('cladding',{});l=cd.get('l',-d['width']/2);r=cd.get('r',d['width']/2)
  blocked[c['wing'],c['floor']].append(LineString([(x+nz*l,z-nx*l),(x+nz*r,z-nx*r)]).buffer(.31))
 for sn in signs:
  x,_,z=sn['p'];nx,nz=sn['n'];w=sn['width']/2
  blocked[sn['wing'],sn['floor']].append(LineString([(x+nz*w,z-nx*w),(x-nz*w,z+nx*w)]).buffer(.37))
 origin=read(root/'source/scene-manifest.json')['world_origin_xz']
 for f in read(root/'source/v30/map-data.json')[:15]:
  for i in f['items']:
   if i['kind'] not in ['トイレ','階段','EV','未承認構造','出入口','エスカレーター']:continue
   for poly in i['geometry']:
    if len(poly[0])<3:continue
    solid=affinity.translate(Polygon(poly[0],poly[1:]).buffer(.25),-origin[0],-origin[1])
    blocked[f['wing'],f['label']].append(solid)
 block={f:STRtree(arr) for f,arr in blocked.items()}
 accepted=defaultdict(list);kept=[]
 for s in sorted(all,key=lambda r:-r[6]):
  w,level,_,x,z,ang,width=s[:7];nx,nz=math.sin(ang),math.cos(ang);u=width*.5
  a=(x-nz*u,z+nx*u);b=(x+nz*u,z-nx*u);line=LineString([a,b]);tree=block.get((w,level))
  if tree is not None and len(tree.query(line.buffer(.12),predicate='intersects')):continue
  if any(line.distance(prev)<.19 for prev in accepted[w,level]):continue
  accepted[w,level].append(line);kept.append(s)
 return kept
if __name__=='__main__':
 wall_data=make_spans();features=defaultdict(list)
 for s in wall_data:
  k=(s[0],s[1]);px,pz=s[3:5]
  art=all((x-px)**2+(z-pz)**2>22**2 for x,z in features[k])
  if art:features[k].append((px,pz))
  panel(s,art)
  stats['opaque_wall_bays']+=1;stats['artwork_bays' if art else 'relief_bays']+=1
 for s in read(src/'rest-returns.json'):
  panel(s,True,'seatgallery');wall_data.append(s);stats['opaque_wall_bays']+=1;stats['artwork_bays']+=1
 for s in read(src/'landmarks.json'):
  if s[0]=='shade':shade(s);stats['weather_shelters']+=1
  elif s[0]=='bridge':bridge(s);stats['bridge_gateways']+=1
 for s in read(src/'rims.json'):rim(s);stats['balcony_sculptures']+=1
 for code,(verts,inds,_,pos,mode) in chunks.items():
  with (stage/(code+'.bin')).open('wb') as f:
   f.write(struct.pack('<2I',len(verts),len(inds)));f.write(b''.join(verts));f.write(np.asarray(inds,dtype='<i4').tobytes())
  tris=len(inds)//3;stats['triangles']+=tris
  manifest.append({'id':code,'p':pos,'shadows':mode in ['roof','atrium','arch'],'triangles':tris})
 save(src/'chunks.json',manifest);save(src/'built-walls.json',wall_data);save(src/'quantities.json',dict(stats,area_metres=round(sum(s[6]for s in wall_data),2),cells=len(chunks)))
 print(dict(stats),len(chunks),'districts')
