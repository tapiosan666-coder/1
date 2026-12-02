"""Fabricate the basement market concourse, its public route and two existing shop portals.
Run with Python 3/numpy. Pass the JSON it writes to bake.gd in Godot 4.6.
All placement dimensions are metres in the shipping B-B1 datum. No run-time generation.
"""
import collections,json,math,random,sys
from pathlib import Path
import numpy as np
HERE=Path(__file__).resolve().parent
ROUTES=json.loads((HERE/'routes.json').read_text())
F=-5.35
CELLS={}
palette={'pearl':'d9d4bd','cream':'fff1ce','evergreen':'275249','spruce':'387466','navy':'233b50','blue':'466981','clay':'ae6045','brick':'925b48','oak':'a9784e','wood':'76553e','bronze':'b09862','dark':'343e3b','silver':'acb5ae','steel':'6b7772','light':'fff4d8','amber':'ffcf80','orange':'ed993b','lemon':'edc452','leaf':'466749','paper':'e1ceb0','white':'f1e8d6'}
def rgb(c): return palette.get(c,c)
def cell(x,z):
 k=(math.floor(x/32),math.floor(z/32));return CELLS.setdefault(k,{'c':[(k[0]+.5)*32,(k[1]+.5)*32],'surfs':{},'solid':[],'lights':[],'uses':set(),'max':0})
def frame(x,z,a=0,y=0):return (x,y,z,math.cos(a),math.sin(a))
def sub(f,u,y,w,angle=0):
 x,Y,z,c,s=f
 return frame(x+c*u+s*w,z-s*u+c*w,math.atan2(s,c)+angle,Y+y)
def actual(f,p):
 x,y,z,c,s=f; u,v,w=p
 return np.array((x+c*u+s*w,y+v,z-s*u+c*w))
CEILING=json.loads((HERE/'soffit_heights.json').read_text()) if (HERE/'soffit_heights.json').is_file() else {}
PROBES={}
def soffit(f,u,w):
 point=actual(f,(u,0,w))
 key=f"{point[0]:.3f},{point[2]:.3f}";PROBES[key]=[float(point[0]),float(point[2])]
 return CEILING.get(key,4.975)
def grp(f):return cell(f[0],f[2])
def put(f,pts,n,kind,col,uv=None):
 # Godot front faces use clockwise vertex winding, independent of the smooth normals.
 cell_=grp(f);b=cell_['surfs'].setdefault(kind,{'p':[],'n':[],'uv':[],'c':[],'i':[]})
 u,_,w,c,s=f;cc=cell_['c'];r=np.array([[c,0,s],[0,1,0],[-s,0,c]])
 world=np.asarray(pts)@r.T+np.array([u,f[1],w]); nn=np.asarray(n)
 if nn.ndim==1:nn=np.tile(nn,(len(pts),1))
 nn=nn@r.T
 st=len(b['p']);b['p'].extend(np.round(world-[cc[0],0,cc[1]],4).tolist())
 b['n'].extend(np.round(nn,4).tolist()); b['c'].extend([rgb(col)]*len(pts));b['uv'].extend(uv or [[0,0]]*len(pts))
 cell_['max']=max(cell_['max'],max(np.hypot(world[:,0]-cc[0],world[:,2]-cc[1])))
 for i in range(1,len(pts)-1):
  a,bn,cx=world[0],world[i],world[i+1];face=np.cross(bn-a,cx-a)
  if np.dot(face,nn[0])>0: b['i'].extend((st,st+i+1,st+i))
  else: b['i'].extend((st,st+i,st+i+1))
def box(f,u,y,w,sx,sy,sz,mat,col):
 ox,oy,oz=u-sx/2,y-sy/2,w-sz/2
 p=[(ox+i*sx,oy+j*sy,oz+k*sz) for i,j,k in [(0,0,0),(1,0,0),(1,1,0),(0,1,0),(0,0,1),(1,0,1),(1,1,1),(0,1,1)]]
 for ns,ix in [((0,0,-1),(0,1,2,3)),((0,0,1),(4,5,6,7)),((-1,0,0),(0,4,7,3)),((1,0,0),(1,5,6,2)),((0,1,0),(3,2,6,7)),((0,-1,0),(0,1,5,4))]:
  put(f,[p[i] for i in ix],ns,mat,col)
def solid(f,u,y,w,sx,sy,sz):
 c=grp(f);p=actual(f,(u,y,w));c['solid'].append([round(p[0]-c['c'][0],4),round(p[1],4),round(p[2]-c['c'][1],4),round(math.atan2(f[4],f[3]),5),sx,sy,sz])
def physical(f,u,y,w,sx,sy,sz,mat,col):
 box(f,u,y,w,sx,sy,sz,mat,col);solid(f,u,y,w,sx,sy,sz)
def profile(f,u,y,w,rings,segments,mat,col,phase=0):
 # Revolved profile in Y. Distinct outer rings give fruit, ceramic pots and rounded feet their silhouette.
 pts=[]
 for ry,xr,zr in rings:
  pts.append([(u+xr*math.cos(phase+k*math.tau/segments),y+ry,w+zr*math.sin(phase+k*math.tau/segments)) for k in range(segments)])
 for j in range(len(pts)-1):
  ry,xr,zr=rings[j];nry,nxr,nzr=rings[j+1]
  for k in range(segments):
   sidey=(xr-nxr+zr-nzr)/max(2*(nry-ry),.00001) if nry>ry else 0
   ns=[]
   for i in (k,k+1,k+1,k):
    n=np.array((math.cos(phase+i*math.tau/segments),sidey,math.sin(phase+i*math.tau/segments)));ns.append(n/np.linalg.norm(n))
   put(f,[pts[j][k],pts[j][(k+1)%segments],pts[j+1][(k+1)%segments],pts[j+1][k]],ns,mat,col)
 put(f,pts[-1],(0,1,0),mat,col)
def pill(f,u,y,w,dx,dy,dz,r,mat,col):
 # A constant-radius plan perimeter, capped independently from the vertical sides.
 q=[]
 for ox,oz,a,b in [(dx/2-r,dz/2-r,0,90),(-dx/2+r,dz/2-r,90,180),(-dx/2+r,-dz/2+r,180,270),(dx/2-r,-dz/2+r,270,360)]:
  for k in range(5):
   a0=math.radians(a+(b-a)*k/4);q.append((u+ox+r*math.cos(a0),w+oz+r*math.sin(a0)))
 def ring(yy):return [(x,yy,z) for x,z in q]
 upper=ring(y+dy/2);lower=ring(y-dy/2)
 put(f,upper,(0,1,0),mat,col);put(f,lower,(0,-1,0),mat,col)
 for i,(x,z) in enumerate(q):
  j=(i+1)%len(q);dx_,dz_=q[j][0]-x,q[j][1]-z;ln=math.hypot(dx_,dz_)
  if ln>.0001:put(f,[lower[i],lower[j],upper[j],upper[i]],(dz_/ln,0,-dx_/ln),mat,col)
def sign(f,u,y,w,width,height,ix):
 a=(ix%2)/2;z=math.floor(ix/2)/6;l=u-width/2;r=u+width/2;lo=y-height/2;hi=y+height/2
 padx=.001;pady=.0012
 put(f,[(l,hi,w),(r,hi,w),(r,lo,w),(l,lo,w)],(0,0,1),'print','ffffff',[[a+padx,z+pady],[a+.5-padx,z+pady],[a+.5-padx,z+1/6-pady],[a+padx,z+1/6-pady]])
def annotate(f,name):
 grp(f)['uses'].add(name)
def source_light(f,u,y,w,v,h,z,color):
 c=grp(f);p=actual(f,(u,y,w));a=actual(f,(v,h,z));p[1]+=F;a[1]+=F
 c['lights'].append({'p':np.round(p,3).tolist(),'target':np.round(a,3).tolist(),'color':color})
def overhead(f,ix,width=4.1,accent='evergreen',ceil=4.97,hang=3.07):
 ht=width*.295;mid=hang+ht/2
 for x in [-width*.31,width*.31]:
  ceil=soffit(f,x,0)
  box(f,x,(ceil+mid+ht/2)/2,0,.046,max(.06,ceil-mid-ht/2),.046,'metal','steel')
  box(f,x,ceil-.09,0,.24,.18,.16,'metal','steel')
 box(f,0,mid,0,width+.14,ht+.13,.195,'enamel',accent)
 for turn in [0,math.pi]:
  ff=sub(f,0,0,0,turn);sign(ff,0,mid,.100,width,ht,ix);box(ff,0,hang-.032,.07,width+.06,.026,.08,'lamp','light')
def strip3(c,a,b,width,y,kind,col):
 x=(a[0]+b[0])/2;z=(a[1]+b[1])/2;dx=b[0]-a[0];dz=b[1]-a[1];ll=math.hypot(dx,dz)
 if ll<.001:return
 f=frame(x,z,math.atan2(dx,dz));h=width*.5
 put(f,[(-h,y,-ll/2),(h,y,-ll/2),(h,y,ll/2),(-h,y,ll/2)],(0,1,0),kind,col)
def arrow(f,u,y,w,s,col):
 pts=[(-.18,-.74),(.18,-.74),(.18,.12),(.50,.12),(0,.78),(-.50,.12),(-.18,.12)]
 # convex decomposition of the wayfinding arrow.
 put(f,[(u+x*s,y,w+z*s)for x,z in [(-.18,-.74),(.18,-.74),(.18,.12),(-.18,.12)]],(0,1,0),'inlay',col)
 put(f,[(u+x*s,y,w+z*s)for x,z in [(-.50,.12),(.50,.12),(0,.78)]],(0,1,0),'inlay',col)
def ticket(f,ix,shade):
 physical(f,0,.52,-.12,2.95,1.04,.86,'enamel',shade)
 pill(f,0,1.065,-.10,3.08,.096,.98,.16,'stone','pearl')
 physical(f,0,1.62,-.45,3.01,1.03,.09,'metal','bronze')
 sign(f,0,1.62,-.397,2.88,.90,ix)
 for x in [-1.4,1.4]:box(f,x,1.56,-.48,.085,1.05,.13,'metal','bronze')
 box(f,0,2.19,-.39,3.1,.108,.28,'metal','bronze');box(f,0,2.13,-.28,2.94,.03,.06,'lamp','light')
def market_table(f,side=1,stock=True):
 # Small produce island: toe recess, slatted lacquer surround, stepped tilted crate back and organic fruit.
 physical(f,0,.40,0,2.45,.80,1.00,'wood','oak')
 box(f,0,.125,.510,2.38,.13,.04,'enamel','evergreen')
 for i in range(23):box(f,-1.17+i*.106,.49,.508,.034,.51,.045,'wood','wood')
 pill(f,0,.854,.015,2.63,.14,1.15,.14,'stone','pearl')
 for q in range(3):
  u=(q-1)*.80
  box(f,u,.954,-.03,.75,.08,.81,'wood','wood')
  for z in (-.435,.38):box(f,u,1.016,z,.76,.15,.031,'wood','oak')
  for x in (-.366,.366):box(f,u+x,1.018,-.028,.03,.15,.82,'wood','oak')
  if not stock:continue
  for j in range(3):
   for k in range(3):
    ox=u+(k-1)*.22+.013*math.sin(j+q);oz=(j-1)*.207-.035;rr=.094+.011*((j+q+k)%3)
    if q==2: rings=[(0,.061,.056),(.041,rr,rr),(.14,rr*.7,rr*.7),(.183,.032,.035)]
    else:rings=[(0,.054,.054),(.034,rr,rr),(.115,rr,rr),(.150,.046,.04)]
    col=(['orange','lemon','8ca158'][q] if (j+k)%3 else ['df8839','efd473','a9ac65'][q])
    profile(f,ox,1.,oz,rings,8,'produce',col,.29*(j+k))
def feature(f):
 # Free-standing market directory and double-sided seasonal cabinet with an attached colonnade.
 annotate(f,'concourse information and seasonal case')
 physical(f,0,.16,0,10.9,.32,1.42,'stone','pearl')
 for u in [-4.85,0,4.85]:
  physical(f,u,1.85,-.44,.33,3.55,.33,'metal','bronze')
  top=soffit(f,u,-.44)
  box(f,u,(3.0+top)*.5,-.44,.116,top-3.,.116,'metal','bronze')
 physical(f,0,1.98,-.49,10.53,3.25,.22,'enamel','evergreen')
 sign(f,-2.56,2.13,-.369,4.78,1.51,3);sign(f,2.55,2.13,-.369,4.78,1.51,0)
 rear=sub(f,0,0,0,math.pi);sign(rear,0,2.05,.606,5.5,1.72,11)
 for i in range(74):box(f,-5.05+i*.137,.59,-.342,.066,.46,.059,'wood','oak')
 for u in [-2.65,.15,2.95]:market_table(sub(f,u,0,.93))
 pill(f,0,3.52,.21,12.86,.42,3.68,.95,'wood','wood')
 pill(f,0,3.481,.21,12.74,.22,3.62,.9,'metal','bronze')
 for i in range(39):box(f,-5.72+i*.301,3.275,.23,.078,.15,2.95,'wood','oak')
 for w in [.9,-.90]:box(f,0,3.225,w,11.54,.055,.093,'lamp','light')
 for x in [-5.5,-2.6,2.6,5.5]:
  roof=soffit(f,x,0)
  box(f,x,(roof+3.58)*.5,0,.052,roof-3.58,.052,'metal','steel')
  box(f,x,roof-.04,0,.33,.12,.32,'metal','silver')
 source_light(f,0,3.21,1.05,0,.95,.28,'#ffe3b8')
 # Inner paving inset: kept clear at the original crossing. Narrow trim and tile joints leave a floor surface.
 for u,v in [(-5.45,0),(5.45,0)]:
  pillar=sub(f,u,0,.98);profile(pillar,0,0,0,[(.01,.29,.29),(.13,.34,.34),(.72,.34,.34),(.82,.27,.27)],16,'enamel','spruce')
  solid(pillar,0,.41,0,.56,.82,.56)
def marker(f,ix):
 annotate(f,'customer route suspended directory')
 overhead(f,ix)
def portal(f,west):
 # Outside the actual shop doorway; wall stays where it is. The centre path remains 5.15 m wide.
 ix=1 if west else 2
 base='evergreen' if west else 'navy'
 for side in [-1,1]:
  x=side*4.42
  physical(f,x,1.44,-.24,.48,2.88,.68,'enamel',base)
  box(f,x,1.44,.13,.35,2.80,.06,'wood','oak')
  for k in [-1,0,1]:box(f,x+k*.081,1.45,.173,.025,2.71,.021,'metal','bronze')
 pill(f,0,2.94,.02,10.45,.36,1.73,.44,'enamel',base)
 box(f,0,2.80,.8,9.98,.06,.095,'lamp','light')
 box(f,0,3.63,-.06,4.92,1.48,.35,'enamel',base)
 sign(f,0,3.63,.122,4.50,1.40,ix)
 # Match the print aspect ratio at the central header and the two lower service counters.
 for side,j in [(-1,ix),(1,6 if west else 5)]:
  fit=sub(f,side*6.05,0,-.24)
  ticket(fit,j,base)
 if west:
  for side in [-1,1]:market_table(sub(f,side*7.17,0,1.67))
 else:
  # two ranks of real locker bays with hinge reveals, handles and a screen.
  cas=sub(f,-7.0,0,1.58)
  physical(cas,0,1.04,0,3.65,2.08,.79,'enamel','navy')
  for x in range(6):
   for j in range(3):
    xp=(x-2.5)*.584; y=.46+j*.575
    box(cas,xp,y,.411,.564,.552,.032,'metal',['blue','steel','silver'][(x//2+j)%3])
    box(cas,xp-.18,y-.04,.433,.018,.12,.022,'metal','dark')
    box(cas,xp+.106,y+.17,.435,.172,.058,.02,'enamel','paper')
  box(cas,0,2.10,.02,3.77,.12,.88,'metal','bronze')
 source_light(f,0,2.76,.62,0,.45,1.65,'#fae5c3')
 annotate(f,('produce department and market portal' if west else 'collection portal and parcel lockers'))
def traverse(poly):
 lengths=[0.]
 for a,b in zip(poly,poly[1:]):lengths.append(lengths[-1]+math.dist(a,b))
 def at(distance):
  for a,b,lo,hi in zip(poly,poly[1:],lengths,lengths[1:]):
   if lo<=distance<=hi+1e-6:
    t=(distance-lo)/(hi-lo);return frame(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,math.atan2(b[0]-a[0],b[1]-a[1]))
  raise ValueError(distance)
 return lengths[-1],at
def canopy_rhythm(f,colour,wing,scale=1.):
 # A shallow suspended ceiling raft: perforated soffit, actual floor attachment height
 # sampled at the beam supports. One lit ceramic edge continues the route colour above.
 w=3.84;l=4.5*scale
 mounts=[soffit(f,x,z) for x in (-1.38,1.38) for z in (-l*.34,l*.34)]
 if any(h is None for h in mounts):return
 annotate(f,'ribbon lighting bay')
 pill(f,0,3.84,0,w,.19,l,.4,'enamel',colour)
 for k in range(8):box(f,-1.52+k*.43,3.75,0,.06,.13,l-.62,'wood','oak')
 for x in (-1.79,1.79):box(f,x,3.729,0,.065,.034,l-.60,'lamp','light')
 for x in (-1.38,1.38):
  for z in [-l*.34,l*.34]:
   roof=soffit(f,x,z)
   box(f,x,(3.84+roof)*.5,z,.038,roof-3.84,.038,'metal','steel')
   box(f,x,roof-.026,z,.18,.07,.18,'metal','silver')
def joined_ribbon(points,wide,offset,y,colour):
 # Mitred joints share coordinates even at a cell split; there is no overlapping coplanar surface.
 pts=np.array(points,dtype=float)
 ds=np.diff(pts,axis=0);ds/=np.linalg.norm(ds,axis=1)[:,None];norm=np.column_stack([ds[:,1],-ds[:,0]])
 off=[norm[0]]
 for a,b in zip(norm,norm[1:]):
  bis=a+b;bis/=np.linalg.norm(bis);off.append(bis/max(.34,float(np.dot(a,bis))))
 off.append(norm[-1]);off=np.array(off)
 a=pts+off*(offset-wide/2);b=pts+off*(offset+wide/2)
 for i in range(len(pts)-1):
  ln=np.linalg.norm(pts[i+1]-pts[i]);splits=math.ceil(ln/9)
  for j in range(splits):
   t=j/splits;q=(j+1)/splits;ll=a[i]*(1-t)+a[i+1]*t;ul=b[i]*(1-t)+b[i+1]*t;lr=a[i]*(1-q)+a[i+1]*q;ur=b[i]*(1-q)+b[i+1]*q
   centre=(lr+ul)*.5;f=frame(*centre);annotate(f,'flush direction inlay')
   put(f,[(x-centre[0],y,z-centre[1]) for x,z in [ll,ul,ur,lr]],(0,1,0),'inlay',colour)
def round_band(f,x,z,y,r0,r1,a0,a1,col):
 for k in range(32):
  a=a0+(a1-a0)*k/32;b=a0+(a1-a0)*(k+1)/32
  put(f,[(x+rr*math.cos(rad),y,z+rr*math.sin(rad)) for rad,rr in [(a,r0),(a,r1),(b,r1),(b,r0)]],(0,1,0),'inlay',col)
def resting(f):
 annotate(f,'produce edition bench')
 physical(f,0,.17,-.03,3.15,.34,.64,'stone','cream')
 for j in range(6):pill(f,0,.435,-.38+j*.133,3.67,.102,.108,.049,'wood','oak' if j%2 else 'wood')
 solid(f,0,.402,-.06,3.64,.15,.81)
 for u in [-1.28,1.28]:box(f,u,.67,-.40,.062,.55,.065,'metal','steel')
 for j in range(3):box(f,0,.65+.10*j,-.40,3.62,.073,.063,'wood','oak')
 solid(f,0,.73,-.4,3.65,.32,.10)
scene=frame(-14.9,21.75,math.atan2(-11.6,-13.15));feature(scene)
signframe=frame(-23.6,12.32)
for radius,width in ((3.95,.15),(4.50,.11),(5.20,.06)):
 for start,end,col in [(0,1.18,'bronze'),(1.25,3.14,'evergreen'),(3.19,5.27,'blue'),(5.33,6.23,'bronze')]:round_band(signframe,0,0,.026,radius-width/2,radius+width/2,start,end,col)
# Resting alcove faces the seasonal cabinet and has a side approach for a wheelchair.
resting(frame(-32.3,19.6,1.87))
# Nominal route lengths and turns are documented against the native basement slab and marked bays.
for name,poly in ROUTES.items():
 length,at=traverse(poly)
 if name=='west':color,ix='evergreen',7
 elif name=='east':color,ix='blue',8
 else:color,ix='bronze',9
 # Floor bands are sparse brass tile inlays, not a raised curb. Preserve all car crossings.
 joined_ribbon(poly,.22,-.72,.026,color)
 joined_ribbon(poly,.058,-.92,.027,'bronze')
 for dist in np.arange(4.,length-3,13.):
  f=at(dist)
  if name.startswith('lift'):f=sub(f,0,0,0,math.pi)
  arrow(f,.67,.029,0,.68,color)
 if name in ['west','east']:
  # The most visible decisions are the major bends and the two ends of the concourse.
  locs=([14.,66.,133.,202.,252.] if name=='west' else [19.,62.,108.,175.,243.])
  for count,dist in enumerate(locs):
   f=at(dist);marker(sub(f,0,0,0,math.pi),ix)
   for delta in [-7.8,7.8]:
    where=dist+delta
    if where>6 and where<length-6:canopy_rhythm(at(where),color,name,(.76 if count%2 else 1.))
 else:
  # Direct approaches to the original K1, K2 and K3 cores retain public doors and EV lobby clearances.
  f=at(min(length*.52,21.));marker(f,9)
portal(frame(-278.0,-9,math.pi/2),True)
portal(frame(193.0,-16,-math.pi/2),False)
# The routes terminate at the real thresholds. Short double lines close the last gap and identify the doors.
for a,b,col in [((-280,-9),(-281.8,-9),'evergreen'),((195,-16),(196.8,-16),'blue')]:
 joined_ribbon([a,b],.22,-.72,.027,col)
def wall_bay(f,width,ix,index,east):
 # Raised ceramic wainscot on the surveyed concrete face. The low hardwood rub rail bears trolley contact.
 shade='navy' if east else 'evergreen'
 annotate(f,'anchored concourse wall lining and trolley rail')
 box(f,0,1.99,.031,width-.028,3.98,.046,'enamel',shade)
 physical(f,0,.14,.096,width-.02,.28,.184,'stone','dark')
 # Ground-level terrazzo panels with a dark visible joint, upper bullnose and cast metal caps.
 n=max(2,round(width/1.16));unit=width/n
 for j in range(n):
  u=-width/2+unit*(.5+j)
  box(f,u,.805,.070,unit-.018,1.03,.084,'stone',['b7b5a0','c5c2ae','c7bfa5','b8bba3'][(index+j)%4])
 box(f,0,1.342,.091,width-.018,.096,.120,'metal','bronze')
 for u in [-width*.34,width*.34]:box(f,u,.90,.20,.098,.11,.27,'metal','steel')
 physical(f,0,.893,.301,width-.08,.104,.083,'wood','wood')
 # Recessed lit story panels alternate with quiet acoustical tile bays to avoid repeated ad walls.
 if ix is not None:
  ww=min(4.92,width-.74);hh=ww/3.2
  box(f,0,2.64,.111,ww+.20,hh+.19,.092,'metal','bronze')
  sign(f,0,2.64,.159,ww,hh,ix)
  box(f,0,2.64+hh/2+.12,.15,ww+.29,.095,.27,'metal','dark')
  box(f,0,2.64+hh/2+.066,.20,ww+.09,.019,.11,'lamp','light')
 else:
  nn=max(6,int(width/.21))
  for j in range(nn):
   u=(j+.5)*width/nn-width/2
   box(f,u,2.55,.080,.071,2.22,.075,'wood',['ae8756','99774a','b39365'][(j+index)%3])
 # Shadow gap to existing slab, not an imaginary shop ceiling.
 box(f,0,3.79,.109,width-.035,.215,.150,'metal','bronze')
 box(f,0,3.735,.202,width-.105,.045,.065,'lamp','light')
 box(f,0,4.06,.11,width-.025,.36,.18,'enamel',shade)
 for u in [-width*.5+.09,width*.5-.09]:box(f,u,2.64,.073,.069,2.28,.094,'metal','bronze')

def gallery_walls():
 for i,wall in enumerate(json.loads((HERE/'wall_faces.json').read_text())):
  xx,zz=wall['mid'];nx,nz=wall['normal']
  f=frame(xx,zz,math.atan2(nx,nz));length=wall['length'];count=max(1,round(length/5.35));w=length/count
  east=wall['use']=='east'
  # Actual building routes terminate elsewhere; these prints describe the food / parcel services only.
  choices=[2,None,5,None] if east else [4,None,3,None,11,6]
  for j in range(count):
   ff=sub(f,-length/2+(j+.5)*w,0,0)
   wall_bay(ff,w,choices[(j+i)%len(choices)],i+j,east)

def ceiling_ribbon(f,points,wide,y,thick,mat,col):
 # Ruled sweep with curved plan and soft mitred corners. Segmented so real supported bays stream locally.
 a=np.array(points,float);d=np.diff(a,axis=0);d/=np.linalg.norm(d,axis=1)[:,None]
 n=np.stack((d[:,1],-d[:,0]),axis=-1);offset=[n[0]]
 for l,r in zip(n,n[1:]):
  b=l+r;b/=np.linalg.norm(b);offset.append(b/max(.55,np.dot(l,b)))
 offset.append(n[-1]);offset=np.array(offset)*wide/2
 for j in range(len(d)):
  aa,bb,cc,dd=a[j]-offset[j],a[j]+offset[j],a[j+1]+offset[j+1],a[j+1]-offset[j+1]
  cx,cz=(a[j]+a[j+1])*.5;ff=sub(f,cx,0,cz)
  q=[(x-cx,z-cz)for x,z in [aa,bb,cc,dd]]
  put(ff,[(x,y-thick*.5,z)for x,z in q],(0,-1,0),mat,col)
  put(ff,[(x,y+thick*.5,z)for x,z in q],(0,1,0),mat,col)
  for x1,z1,x2,z2,sg in [(q[0][0],q[0][1],q[3][0],q[3][1],-1.),(q[1][0],q[1][1],q[2][0],q[2][1],1.)]:
   normal=(n[j][0]*sg,0,n[j][1]*sg)
   put(ff,[(x1,y-thick*.5,z1),(x2,y-thick*.5,z2),(x2,y+thick*.5,z2),(x1,y+thick*.5,z1)],normal,mat,col)
  annotate(ff,'suspended market hall acoustic ceiling')
 for j in [0,-1]:
  key=0 if j==0 else -1;lo=a[j]-offset[j];hi=a[j]+offset[j];cx,cz=a[j];ff=sub(f,cx,0,cz)
  sg=-1 if j==0 else 1
  put(ff,[(lo[0]-cx,y-thick*.5,lo[1]-cz),(hi[0]-cx,y-thick*.5,hi[1]-cz),(hi[0]-cx,y+thick*.5,hi[1]-cz),(lo[0]-cx,y+thick*.5,lo[1]-cz)],(d[key][0]*sg,0,d[key][1]*sg),mat,col)

def concourse_ceiling(f):
 # Three shallow arcs frame the crossing; the cart routes below remain full width.
 # Bands occupy a 23m x 19m ceiling bay. Hangers run up into the surveyed structural soffit.
 for i,(w,y,half) in enumerate([(.94,4.57,10.65),(2.18,4.61,11.55),(1.20,4.56,11.05)]):
  center_z=1.7+i*4.8
  def curve(x):return center_z+2.80*(1-(x/half)**2)
  points=[(float(x),curve(x))for x in np.linspace(-half,half,22)]
  ceiling_ribbon(f,points,w,y,.22,'enamel',['evergreen','cream','evergreen'][i])
  ceiling_ribbon(f,points,w+.08,y+.077,.073,'metal','bronze')
  ceiling_ribbon(f,[(x,z-.20*w)for x,z in points],.075,y-.122,.028,'lamp','light')
  ceiling_ribbon(f,[(x,z+.32*w)for x,z in points],.037,y-.124,.03,'metal','bronze')
  for j in range(9):
   x=half*(j-4)/4.27;z=curve(x);h=soffit(f,x,z)
   box(f,x,(h+y+.12)/2,z,.075,h-y-.12,.075,'metal','steel')
   box(f,x,h-.028,z,.24,.076,.26,'metal','bronze')
   if i==1:
    spot=sub(f,x,0,z+.30);profile(spot,0,4.405,0,[(0,.144,.144),(.070,.163,.163),(.094,.166,.166)],12,'metal','bronze')
    box(spot,0,4.397,0,.16,.014,.16,'lamp','light')
 # Long slatted fields link ceiling bays without lowering the central view of the exit.
 for side in [-1,1]:
  for j in range(6):
   x=side*(7.4+j*.345)
   for start,end in [(-2.2,3.3),(4.2,8.35),(9.1,13.20)]:
    ff=sub(f,x,0,(start+end)/2)
    box(ff,0,4.74,0,.105,.27,end-start,'wood','oak' if j%3 else 'wood')
    for off in [-1,1]:
     zz=off*(end-start)*.39;h=soffit(ff,0,zz)
     box(ff,0,(4.83+h)*.5,zz,.048,h-4.83,.06,'metal','steel')
def portal_returns(f,west):
 # Projected portal meets the real 5m opening, set 4m back. Keep its original sill and storefront.
 # Screen printing sits on the existing solid wall; the service benches remain publicly approachable.
 east=not west
 shade='evergreen' if west else 'navy'
 for s in [-1,1]:
  war=sub(f,s*6.49,0,-4.)
  bw=6.18
  box(war,0,1.85,.060,bw,3.65,.114,'enamel',shade)
  physical(war,0,.17,.103,bw,.34,.196,'stone','steel')
  sel=3 if west and s<0 else 6 if west else 2 if s<0 else 5
  box(war,0,2.39,.113,4.8,1.56,.074,'metal','bronze')
  sign(war,0,2.39,.155,4.61,1.44,sel)
  for u in [-2.83,2.83]:
   box(war,u,1.99,.137,.102,3.30,.17,'metal','bronze')
  box(war,0,3.41,.24,bw+.06,.18,.48,'metal','bronze')
  box(war,0,3.299,.389,bw-.15,.042,.09,'lamp','light')
  # Transit canopy bears on the new gate piers and the two existing opaque returns.
  lens=3.88
  box(f,s*4.42,2.99,-2.08,.28,.24,lens,'metal','bronze')
  box(f,s*3.42,2.97,-2.08,.16,.23,lens,'metal',shade)
  for j in range(13):
   zz=-3.85+j*.293
   box(f,s*3.96,3.045,zz,1.34,.127,.116,'wood','oak')
  box(f,s*3.42,2.837,-2.08,.057,.026,lens-.08,'lamp','light')
  # Real service counter: west open shelf and individual basil/oil gift sets, east wrapping surface.
  bench=sub(war,0,0,.50)
  if west:
   physical(bench,0,.47,0,4.26,.94,.75,'wood','wood')
   for i in range(14):
    box(bench,-2.02+i*.31,.51,.386,.052,.71,.047,'wood','oak')
   pill(bench,0,.96,.01,4.46,.13,.88,.1,'stone','pearl')
   for j in range(3):
    u=(j-1)*1.32
    box(bench,u,1.055,0,1.12,.065,.58,'wood','oak')
    for i in range(5):
     x=u+(i-2)*.176;z=-.04 if i%2 else .11
     if j==1:
      box(bench,x,1.29,z,.143,.40,.12,'enamel',['paper','cream','clay'][i%3])
      box(bench,x,1.31,z+.061,.104,.104,.006,'enamel','spruce')
     else:
      col='evergreen' if j==0 else 'amber'
      profile(bench,x,1.085,z,[(0,.057,.058),(.022,.069,.065),(.212,.068,.065),(.249,.041,.04),(.302,.035,.035)],8,'enamel',col)
      box(bench,x,1.41,z,.073,.055,.070,'metal','bronze')
  else:
   box(bench,0,.978,.01,4.32,.125,.88,'stone','pearl')
   for u in [-1.86,1.86]:
    physical(bench,u,.49,0,.30,.98,.7,'enamel','navy')
   solid(bench,0,.975,.01,4.32,.125,.88)
   box(bench,0,.40,-.30,3.76,.095,.098,'metal','steel')
   if s>0:
    for i in range(3):
     u=-1.22+.94*i
     box(bench,u,1.21,-.04,.72,.33,.49,'wood','paper')
     box(bench,u,1.38,-.04,.094,.012,.49,'enamel','cream')
   else:
    pill(bench,0,1.076,-.06,.76,.071,.47,.1,'enamel','navy')
    box(bench,0,1.34,-.18,.080,.50,.070,'metal','bronze')
    box(bench,0,1.57,-.15,.78,.42,.09,'enamel','dark')
    box(bench,0,1.57,-.099,.69,.34,.015,'enamel','blue')
  annotate(war,'fresh goods wall counter and covered entry' if west else 'packing counter and covered entry')
portal_returns(frame(-278.0,-9,math.pi/2),True)
portal_returns(frame(193.0,-16,-math.pi/2),False)

gallery_walls()
concourse_ceiling(scene)

if len(sys.argv)>2:Path(sys.argv[2]).write_text(json.dumps(PROBES))
out=Path(sys.argv[1]);out.parent.mkdir(exist_ok=True,parents=True)
def stable(x):
 if isinstance(x,set):return sorted(x)
 if isinstance(x,np.generic):return x.item()
 raise TypeError(type(x))
out.write_text(json.dumps(list(CELLS.values()),default=stable,separators=(',',':')))
print('B1 baked groups',len(CELLS),'input triangles',sum(len(s['i'])//3 for c in CELLS.values() for s in c['surfs'].values()))
