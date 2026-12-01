"""Tailor crowd garments from the project's skinned source forms. All coordinates in metres.
Use Python/NumPy/SciPy. Arguments: project root, working directory containing native_v19.glb.
The female donor keeps its morph-free original rig, material UVs and animation curves.
"""
import copy, json, struct, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
from fit_faces import fit_face

P, TMP = map(Path, sys.argv[1:])
OUT = P/'assets/v39/people'
OUT.mkdir(parents=True,exist_ok=True)
DT={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}
SIZE={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
class Asset:
 def __init__(self,p):
  raw=p.read_bytes();n=struct.unpack('<I',raw[12:16])[0];self.src=json.loads(raw[20:20+n]);self.bin=raw[28+n:];self.dest=copy.deepcopy(self.src);self.bytes=bytearray()
  self.dest['bufferViews']=[];self.dest['accessors']=[];self.shared={}
 def read(self,k):
  a=self.src['accessors'][k];dt=np.dtype(DT[a['componentType']]);size=SIZE[a['type']];n=a['count']
  if 'bufferView'in a:
   v=self.src['bufferViews'][a['bufferView']];off=v.get('byteOffset',0)+a.get('byteOffset',0)
   out=np.ndarray((n,size),dtype=dt,buffer=self.bin,offset=off,strides=(v.get('byteStride',dt.itemsize*size),dt.itemsize)).copy()
  else:out=np.zeros((n,size),dtype=dt)
  if 'sparse'in a:
   sparse=a['sparse'];si=sparse['indices'];sv=sparse['values'];views=self.src['bufferViews']
   inds=np.frombuffer(self.bin,dtype=DT[si['componentType']],count=sparse['count'],offset=views[si['bufferView']].get('byteOffset',0)+si.get('byteOffset',0))
   vals=np.frombuffer(self.bin,dtype=dt,count=sparse['count']*size,offset=views[sv['bufferView']].get('byteOffset',0)+sv.get('byteOffset',0)).reshape(-1,size)
   out[inds]=vals
  return out
 def add(self,a,typ=None,bounds=False):
  a=np.ascontiguousarray(a);dt=a.dtype
  if typ is None: typ=next(k for k,v in SIZE.items() if v==a.shape[-1])
  comp=next(k for k,t in DT.items() if dt==np.dtype(t))
  while len(self.bytes)%4:self.bytes.append(0)
  off=len(self.bytes);self.bytes.extend(a.tobytes());views=self.dest['bufferViews'];i=len(views);views.append({'buffer':0,'byteOffset':off,'byteLength':a.nbytes})
  entry={'bufferView':i,'componentType':comp,'count':len(a),'type':typ}
  if bounds:entry.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
  self.dest['accessors'].append(entry);return len(self.dest['accessors'])-1
 def transfer(self,i):
  if i not in self.shared:
   old=self.src['accessors'][i];self.shared[i]=self.add(self.read(i),old['type'],'min'in old);dest=self.dest['accessors'][self.shared[i]]
   if 'normalized'in old:dest['normalized']=old['normalized']
  return self.shared[i]
 def write(self,p):
  while len(self.bytes)%4:self.bytes.append(0)
  self.dest['buffers']=[{'byteLength':len(self.bytes)}]
  j=json.dumps(self.dest,separators=(',',':')).encode()
  j+=b' '*((-len(j))%4)
  p.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(j)+len(self.bytes))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(self.bytes),b'BIN\0')+self.bytes)

def rgb(hexcode):return np.array([int(hexcode[i:i+2],16)/255 for i in (0,2,4)])
def linear(arr):return np.where(arr<=.04045,arr/12.92,((arr+.055)/1.055)**2.4)
def norm(a):return a/np.linalg.norm(a,axis=-1,keepdims=True).clip(1e-9)
def sstep(x):
 t=np.clip(x,0,1);return t*t*(3-2*t)
def smooth_normals(p,idx):
 n=np.zeros_like(p);f=idx.reshape(-1,3);cross=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
 for j in range(3):np.add.at(n,f[:,j],cross)
 return norm(n)

class Finishes:
 def __init__(self):self.vertices=[];self.faces=[];self.colors=[]
 def patch(self,points,faces,color):
  offset=len(self.vertices);self.vertices.extend(points);self.faces.extend(tuple(offset+k for k in tri) for tri in faces);self.colors.extend([rgb(color)]*len(points))
 def rings(self,rows,color):
  m=len(rows[0]);n=len(rows)
  faces=[]
  for i in range(n-1):
   for j in range(m):
    a=i*m+j;b=i*m+(j+1)%m;faces+=[(a,b,b+m),(a,b+m,a+m)]
  self.patch(np.array(rows).reshape(-1,3),faces,color)
 def pipe(self,points,r,color):
  points=np.array(points);rows=[]
  for i,p in enumerate(points):
   tangent=norm(points[min(len(points)-1,i+1)]-points[max(0,i-1)]);ref=np.array([0,0,1]) if abs(tangent[2])<.8 else np.array([1,0,0]);a=norm(np.cross(tangent,ref));b=np.cross(tangent,a)
   rows.append([p+r*(a*np.cos(t)+b*np.sin(t)) for t in np.linspace(0,np.pi*2,8,endpoint=False)])
  self.rings(rows,color)
 def tape(self,pts,width,color):
  # Double-sided woven tape with a thin rounded welt along each cut edge.
  left=[];right=[];pts=np.asarray(pts)
  for i,p in enumerate(pts):
   t=norm(pts[min(len(pts)-1,i+1)]-pts[max(0,i-1)]);a=norm(np.cross(t,np.array([0.,0.,1.])))
   if np.linalg.norm(a)<.2:a=np.array([1.,0.,0.])
   left.append(p-a*width*.5);right.append(p+a*width*.5)
  rows=list(zip(left,right));v=np.array(rows).reshape(-1,3);f=[]
  for i in range(0,len(v)-2,2):f += [(i,i+1,i+3),(i,i+3,i+2)]
  self.patch(v,f,color);self.pipe(left,.0018,color);self.pipe(right,.0018,color)
 def button(self,x,y,z,r,color):
  rows=[]
  for dz,scale in [(-.002,.80),(0,1),(.003,.84),(.004,.04)]:
   rows.append([(x+r*scale*np.cos(t),y+r*scale*np.sin(t),z+dz) for t in np.linspace(0,np.pi*2,12,endpoint=False)])
  self.rings(rows,color)
 def satchel(self,x,y,z,palette):
  base,welt,brass=palette;rows=[]
  for dy,w,d in [(-.084,.075,.018),(-.078,.097,.032),(-.06,.115,.038),(.062,.118,.039),(.082,.108,.030),(.084,.096,.016)]:
   ring=[]
   for t in np.linspace(0,np.pi*2,32,endpoint=False):
    co,si=np.cos(t),np.sin(t);ring.append((x+np.sign(co)*abs(co)**.55*w,y+dy,z+np.sign(si)*abs(si)**.50*d))
   rows.append(ring)
  self.rings(rows,base)
  # Rounded fold-over flap, curved cut edge, stitched hem and brass latch.
  front=[]
  for i in range(19):
   t=i/18;xx=x-.103+.206*t;front.append((xx,y-.022+.025*(abs(t-.5)*2)**3,z+.041-.009*(abs(t-.5)*2)**3))
  back=[(xx,y+.081,z+.027)for xx,_,_ in front];v=np.vstack([back,front]);faces=[]
  for i in range(18):faces.extend([(i,19+i,i+1),(19+i,20+i,i+1)])
  self.patch(v,faces,welt);self.pipe(front,.0017,welt);self.button(x,y-.007,z+.044,.008,brass)

def female(kind):
 a=Asset(P/'assets/v19/character/ReferenceFemale.glb');extras=Finishes();known=[]
 for i,m in enumerate(a.src['meshes']):
  tag=m['name'];dest=a.dest['meshes'][i]
  for prim,copyprim in zip(m['primitives'],dest['primitives']):
   with np.load(TMP/('retopo-'+tag+'.npz')) as fitted:
    attrs={k:fitted[k] for k in fitted if k!='indices'};ind=fitted['indices']
   p=attrs['POSITION'];x,y,z=p.T.copy()
   color=np.ones((len(p),3))
   if 'knit'in tag.lower() or 'collar'in tag.lower():
    torso=sstep((.25-abs(x))/.065);hem=(1-sstep((y-.84)/.34))*torso
    if kind=='field':
     p[:,1]-=.105*hem;p[:,0]*=(1+.10*hem+.035*sstep((1.4-y)/.24));p[:,2]+=np.sign(z-.022)*(.01*hem+.0018*np.sin(24*x+4*y))
    elif kind=='harbor':
     cuff=sstep((abs(x)-.22)/.1)*sstep((1.15-y)/.12);p[:,2]+=np.sign(z-.05)*(.012*cuff+.006*torso);p[:,0]*=1+.055*hem
     stripe=(y>1.13)&(y<1.33)&(np.mod(y-.012,.044)<.010);color[stripe]=linear(rgb('415b68'))
    else:
     p[:,1]-=.058*hem;p[:,0]*=1+.16*hem;p[:,2]+=np.sign(z-.04)*(.012*hem+.002*np.sin(52*x)*hem)
    known.append((p.copy(),attrs['JOINTS_0'],attrs['WEIGHTS_0']))
   elif 'trouser'in tag.lower():
    ankle=1-sstep((y-.09)/.54)
    sign=np.where(x<0,-1.,1.)
    if kind=='harbor':
     p[:,0]+=sign*.016*ankle+.27*(x-sign*.144)*ankle;p[:,2]+=(z-.025)*.13*ankle
    elif kind=='atelier':
     p[:,0]+=sign*.008*ankle+.14*(x-sign*.138)*ankle
    known.append((p.copy(),attrs['JOINTS_0'],attrs['WEIGHTS_0']))
   elif 'hair'in tag.lower():
    cutoff={'field':1.48,'harbor':1.51,'atelier':1.44}[kind]
    down=(cutoff-y).clip(0);p[:,1]+=down*({'field':.55,'harbor':.82,'atelier':.24}[kind]);p[:,0]*=1.04+.13*sstep(down/.1);p[:,2]+=np.sin(x*19)*down*.15
   elif tag=='Face_neck_ears':
    lower=(1-sstep((y-1.42)/.15));p[:,0]*=1+({'field':.055,'harbor':-.055,'atelier':.018}[kind])*lower
   if np.min(color)<.99:attrs['COLOR_0']=np.hstack((color,np.ones((len(color),1))))
   copyprim['attributes']={k:a.add(v.astype(np.uint16 if k=='JOINTS_0'else np.float32),bounds=k=='POSITION') for k,v in attrs.items()}
   copyprim['indices']=a.add(ind.astype(np.uint32).reshape(-1,1))
 mats=a.dest['materials'];colors={'field':('446e66','273848'),'harbor':('ede3cc','577083'),'atelier':('ad665f','45373d')}[kind]
 for m in mats:
  fac=m['pbrMetallicRoughness'];tag=m['name']
  if tag in ['Cream_rib_knit','Ink_wool_trousers','Warm_leather','Chestnut_hair']:
   c={'Cream_rib_knit':colors[0],'Ink_wool_trousers':colors[1],'Warm_leather':'624638','Chestnut_hair':{'field':'4b3228','harbor':'262936','atelier':'733f30'}[kind]}[tag];fac['baseColorFactor']=[*linear(rgb(c)),1]
 # Fashion features individually patterned to their wearer and moving with the source skeleton.
 if kind=='field':
  extras.satchel(.18,.88,.149,('865136','b97e55','cba56e'));extras.tape([(-.128,1.36,-.04),(-.134,1.404,.012),(-.128,1.384,.086),(-.10,1.335,.125),(-.047,1.242,.162),(.05,1.10,.154),(.129,.963,.179),(.184,.949,.179)],.023,'925737')
 elif kind=='atelier':
  extras.tape([(-.069,1.366,.098),(-.043,1.396,.086),(0,1.398,.102),(.047,1.395,.083),(.080,1.367,.072),(.052,1.314,.121),(.018,1.277,.148),(.040,1.234,.155)],.041,'e5b689')
  for y,z in [(1.208,.165),(1.146,.159),(1.084,.151),(1.022,.128),(.96,.126)]:extras.button(.005,y,z,.006,'e8bc89')
 else:
  # A navy band with a narrow rolled edge around the rib neckline.
  pts=[(.052*np.sin(t),1.405+.009*np.cos(t),.017+.047*np.cos(t))for t in np.linspace(0,np.pi*2,31)];extras.pipe(pts,.004,'344856')
 if extras.vertices:
  p=np.array(extras.vertices);idx=np.array(extras.faces);p0,j,w=[np.vstack(q)for q in zip(*known)];near=cKDTree(p0).query(p,k=1)[1];n=smooth_normals(p,idx)
  mat_index=len(mats);mats.append({'name':'Bound leather, fabric and fittings','doubleSided':True,'pbrMetallicRoughness':{'metallicFactor':.04,'roughnessFactor':.68}})
  target=next(m for m in a.dest['meshes']if 'crew_neck' in m['name'])
  d={'POSITION':p,'NORMAL':n,'COLOR_0':np.column_stack([linear(np.array(extras.colors)),np.ones(len(p))]),'WEIGHTS_0':w[near],'JOINTS_0':j[near]}
  target['primitives'].append({'attributes':{k:a.add(v.astype(np.uint16 if k=='JOINTS_0'else np.float32),bounds=k=='POSITION')for k,v in d.items()},'indices':a.add(idx.astype(np.uint32).reshape(-1,1)),'material':mat_index})
 active=set()
 def get_delta(channel,sampler):
  target=channel['target'];key=target['path'];default=a.src['nodes'][target['node']].get(key,{'rotation':[0,0,0,1],'translation':[0,0,0],'scale':[1,1,1]}[key]);v=a.read(sampler['output'])
  return np.max(1-np.abs(norm(v)@norm(np.array(default)))) if key=='rotation'else np.max(np.abs(v-default))
 for anim in a.src['animations']:
  for c in anim['channels']:
   if get_delta(c,anim['samplers'][c['sampler']])>2e-6:active.add((c['target']['node'],c['target']['path']))
 for anim,dst in zip(a.src['animations'],a.dest['animations']):
  dst['samplers']=[];dst['channels']=[]
  for c in anim['channels']:
   if (c['target']['node'],c['target']['path'])not in active:continue
   sa=anim['samplers'][c['sampler']];d=copy.deepcopy(c);d['sampler']=len(dst['samplers']);dst['channels'].append(d);dst['samplers'].append({**sa,'input':a.transfer(sa['input']),'output':a.transfer(sa['output'])})
 for skin in a.dest['skins']:skin['inverseBindMatrices']=a.transfer(skin['inverseBindMatrices'])
 fit_face(a,Asset,P,kind)
 a.write(OUT/('shopper-'+kind+'.glb'))
 print(kind,'triangles',sum(a.dest['accessors'][p['indices']]['count']//3 for m in a.dest['meshes']for p in m['primitives']),'animated bone properties',len(active))

for variant in ('field','harbor','atelier'):female(variant)

def masculine(cut,palette_id):
 a=Asset(TMP/'native_v19.glb');prim=a.src['meshes'][-1]['primitives'][0]
 attrs={k:a.read(i) for k,i in prim['attributes'].items()};p=attrs['POSITION'].copy();n=attrs['NORMAL'].copy()
 tri=a.read(prim['indices']).reshape(-1,3);j=attrs['JOINTS_0'];w=attrs['WEIGHTS_0'];tag=np.rint(attrs['TEXCOORD_1'][:,0]).astype(int)
 x,y,z=p.T.copy();jacket=tag==0;trouser=tag==1;trim=tag==2;upper=jacket|trim
 cols={
 'field': [('627760','343e48','d7b589'),('99785c','293f4d','e2ceb6')],
 'blazer':[('293d57','817970','c1a778'),('6a4e55','433c42','d6b682')],
 'bomber':[('895247','323c50','d4c1a0'),('465d71','383d41','dec693')],
 'rugby':[('334e65','a08c6f','d9cbaf'),('8c4e45','475464','d6c2a0')]}[cut][palette_id]
 cloth,pants,hardware=cols;torso=sstep((.308-abs(x))/.08)*upper;hem=1-sstep((y-.875)/.32);sleeve=sstep((abs(x)-.177)/.15)*upper
 if cut=='field':
  p[:,1]-=.12*hem*torso;p[:,0]*=1+.18*hem*torso+.045*torso;p[:,2]+=np.sign(z)*(.016*hem*torso+.006*sleeve)
 elif cut=='bomber':
  puff=(sstep((y-.91)/.13)*(1-sstep((y-1.34)/.12)));p[:,0]+=np.sign(x)*(.026*sleeve*puff+.017*torso*puff);p[:,2]+=np.sign(z)*(.023*puff*upper+.008*hem*torso);p[:,1]+=.037*hem*torso
 elif cut=='blazer':
  p[:,1]-=.08*hem*torso;p[:,0]*=1+.13*hem*torso+.035*sstep((y-1.3)/.12)*upper;p[:,2]+=np.sign(z)*.006*torso
 else:
  p[:,2]+=np.sign(z)*(.015*torso+.013*sleeve)*(1-.7*hem)
 if cut in ['rugby','blazer']:
  ease=(1-sstep((y-.13)/.58))*trouser;centre=np.sign(x)*.109;p[:,0]+=(x-centre)*ease*.32;p[:,2]+=(z+.015)*ease*.14
 # The second channel in the donor was zipper/cuff piping, not skin.
 color=np.repeat(rgb(cloth)[None,:],len(p),axis=0);color[tag==1]=rgb(pants)
 color[trim]=rgb(hardware if cut in ['field','bomber'] else cloth)
 color[tag==3]=rgb('625043'if cut in ['field','blazer']else 'b2a996');color[tag==4]=rgb('342f30'if cut in ['field','blazer']else'd5ccbb')
 if cut=='rugby':
  pass  # Knit bands are cut on the cloth surface below, keeping the hems straight.
 elif cut=='blazer':
  shirt=jacket&(z<-.042)&(abs(x)<np.maximum(.01,(y-1.075)*.27));color[shirt]=rgb('d9ccb0')
 elif cut=='bomber':
  cuff=upper&((sleeve>.4)&(y<.953)|(torso>.5)&(y<.94));color[cuff]*=.64
 # Project pattern pieces onto the finished cloth; carry them on the nearest original bone weights.
 verts=p[tri];relevant=np.all(np.isin(tag[tri],[0,2]),axis=1);faces=verts[relevant]
 def front(xx,yy,dz=.003):
  x0,y0,z0=faces[:,0].T; x1,y1,z1=faces[:,1].T;x2,y2,z2=faces[:,2].T
  det=(y1-y2)*(x0-x2)+(x2-x1)*(y0-y2);valid=abs(det)>1e-9;det=np.where(valid,det,1.)
  t1=((y1-y2)*(xx-x2)+(x2-x1)*(yy-y2))/det;t2=((y2-y0)*(xx-x2)+(x0-x2)*(yy-y2))/det;t3=1-t1-t2
  mask=valid&(t1>-.005)&(t2>-.005)&(t3>-.005);depth=(t1*z0+t2*z1+t3*z2)[mask]
  if len(depth):return (xx,yy,float(min(depth))-dz)
  ii=np.argmin((p[:,0]-xx)**2+(p[:,1]-yy)**2+np.maximum(0,p[:,2])**2);return(xx,yy,p[ii,2]-dz)
 extra=Finishes()
 if cut=='rugby':
  def sliced(poly,level,greater):
   result=[]
   for v0,v1 in zip(poly,poly[1:]+poly[:1]):
    s0=v0[0][1]-level;s1=v1[0][1]-level
    if (s0>=0)==greater:result.append(v0)
    if s0*s1<0:
     u=s0/(s0-s1);result.append(((1-u)*v0[0]+u*v1[0],norm((1-u)*v0[1]+u*v1[1])))
   return result
  for f in tri[np.all(tag[tri]==0,axis=1)]:
   for lo,hi,c in [(1.209,1.292,'d6c9b2'),(1.298,1.307,'c2a48a')]:
    if p[f,1].max()<lo or p[f,1].min()>hi:continue
    poly=sliced(sliced([(p[k],n[k])for k in f],lo,True),hi,False)
    if len(poly)>=3:extra.patch([v+direction*.0016 for v,direction in poly],[(0,k,k+1)for k in range(1,len(poly)-1)],c)
 def panel(outline,col,dz=.004):
  pts=[front(xx,yy,dz)for xx,yy in outline];cen=np.mean(np.array(outline),axis=0);pts.append(front(*cen,dz+.001));npts=len(outline)
  extra.patch(pts,[(i,(i+1)%npts,npts)for i in range(npts)],col)
 def seam(out,col,diam=.0017):
  path=[]
  for u,v in zip(out,out[1:]):
   for t in np.linspace(0,1,6,endpoint=False):
    xy=np.array(u)*(1-t)+np.array(v)*t;path.append(front(*xy,.006))
  path.append(front(*out[-1],.006));extra.pipe(path,diam,col)
 def stud(xx,yy,r):
  xx,yy,zz=front(xx,yy,.012);extra.button(xx,yy,zz,r,hardware)
 if cut=='field':
  for sign in [-1,1]:
   pts=[(sign*.072,1.285),(sign*.166,1.276),(sign*.158,1.185),(sign*.115,1.171),(sign*.072,1.188)]
   panel(pts,cloth);seam(pts+[pts[0]],hardware,.00115)
   pts=[(sign*.069,1.29),(sign*.165,1.282),(sign*.157,1.252),(sign*.117,1.24),(sign*.072,1.253)];panel(pts,cloth,.008);stud(sign*.118,1.249,.0043)
  for yy in np.linspace(.84,1.36,7):stud(.008,yy,.005)
  for sign in [-1,1]:panel([(sign*.015,1.429),(sign*.07,1.484),(sign*.135,1.429),(sign*.087,1.359)],hardware)
 elif cut=='blazer':
  for sign in [-1,1]:
   shape=[(sign*.065,1.47),(sign*.132,1.433),(sign*.157,1.385),(sign*.118,1.378),(sign*.145,1.363),(sign*.018,1.077),(sign*.036,1.262)]
   panel(shape,cloth,.011);seam(shape[2:6],hardware,.0014)
   p1=[(sign*.09,1.007),(sign*.177,1.023),(sign*.17,.996),(sign*.096,.984)];panel(p1,cloth,.011);seam(p1[:2],hardware)
  for yy in [1.079,1.005]:stud(.011,yy,.007)
 elif cut=='bomber':
  seam([(.005,1.425),(.005,1.31),(.005,1.16),(.005,.98),(.005,.924)],hardware,.0025)
  for sign in [-1,1]:seam([(sign*.12,1.015),(sign*.157,1.077)],hardware,.004)
  for sign in [-1,1]:panel([(sign*.037,1.46),(sign*.078,1.485),(sign*.109,1.461),(sign*.045,1.411)],'413a37')
 else:
  for sign in [-1,1]:panel([(sign*.008,1.427),(sign*.056,1.492),(sign*.126,1.448),(sign*.072,1.371)],'e1d7be',.008)
  for yy in [1.388,1.348]:stud(.006,yy,.0045)
 pp=np.array(extra.vertices);ii=cKDTree(p).query(pp)[1];ff=np.array(extra.faces);nn=smooth_normals(pp,ff)
 normals=norm(n+smooth_normals(p,tri)*.24);pos=np.vstack([p,pp]);normals=np.vstack([normals,nn]);rgba=np.column_stack([np.vstack([color,np.array(extra.colors)]),np.ones(len(pos))])
 # Native Godot mesh indices wind clockwise; the imported glTF data winds anticlockwise.
 indices=np.vstack([tri,ff+len(p)])[:,::-1].copy()
 arrays=[pos.astype('<f4'),normals.astype('<f4'),rgba.astype('<f4'),np.vstack([j,j[ii]]).astype('<i4'),np.vstack([w,w[ii]]).astype('<f4'),indices.astype('<i4')]
 with (TMP/(cut+str(palette_id)+'.meshdata')).open('wb')as f:
  for arr in arrays:f.write(struct.pack('<I',arr.nbytes));f.write(arr.tobytes())
for variant in ('field','blazer','bomber','rugby'):
 for i in (0,1):masculine(variant,i)
