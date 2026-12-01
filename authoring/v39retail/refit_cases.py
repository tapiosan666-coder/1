"""Fabricate department-specific display furniture inside the exact approved collision envelope.
The floor plans remain the placement authority. Each product is assigned a real shelf plane.
"""
import sys,json,math,struct,collections
from functools import lru_cache
from merchandise import *

@lru_cache(maxsize=None)
def species(cat,kind,v):
 a=Goods(cat,v).make_stock(kind)
 p=np.concatenate([ar['p']for ar in a.values()])
 return a,p.min(0),p.max(0)

class Display(Goods):
 def __init__(self,key,sections,envelope):
  category,role,edition=key.split('-');super().__init__(category,int(edition));self.role=role
  self.sections=np.array(sections);self.lo,self.hi=np.array(envelope);self.stock=[];self.index=0;self.frames()
 def framed_board(self,x,y,z,w,h,d,i):
  self.roundbox(x,y,z,w,h,d,min(.019,h*.1),self.dark)
  self.panel(x,y,z+d*.5+.0011,w*.93,h*.94,i%3)
 def frames(self):
  palette=['#936e58','#697d78','#9f6654']; material=palette[self.v];flat=[]
  for i,(x,y,z,w,h,d) in enumerate(self.sections):
   if w<.080 and d<.22 and h>.21:
    self.roundbox(x,y,z,w,h,d,.004,BRASS if self.v==0 else SILVER,METAL)
   elif w>.19 and h>.17 and d<.10:
    if .26<h and w>.29:self.framed_board(x,y,z,w,h,d,i)
    else:self.roundbox(x,y,z,w,h,d,.009,self.dark)
   elif w>.39 and d>.14 and h<.18:
    tint=OAK if self.cat in ['book','home','fashion','cafe','food','garden','stationery','restaurant'] else self.light
    self.roundbox(x,y,z,w,h,d,.008,tint,VENEER if tint==OAK else MATT)
    if h>.028:self.box(x,y+.0005,z+d*.5-.002,w*.973,.006,.003,BRASS,METAL)
   elif h>.26 and w>.25 and d>.16:
    self.roundbox(x,y,z,w,h,d,.012,material if self.v!=0 else OAK,VENEER if self.v==0 else MATT)
    if w>.55 and h>.33:
     for split in [-.26,0,.26]:self.box(x+w*split,y,z+d/2-.0005,.008,h*.82,.004,self.dark)
     self.box(x+w*.18,y+h*.14,z+d/2-.0005,w*.12,.012,.005,BRASS,METAL)
   else:self.roundbox(x,y,z,w,h,d,.003,BRASS if max(w,h,d)>.85 else self.dark,METAL if min(w,h,d)<.043 else MATT)
   if w>.40 and d>.165 and y+h*.5>.225 and not(w/h<1.20 and h>.16):
    flat.append((x,y+h*.5,z,w,d))
  family=ASSORTMENT[self.cat];counter=0
  if self.cat=='apparel':
   # Garments hang by their hooks from the real rail. The shirt centres follow its axis.
   rails=[q for q in self.sections if q[3]>.88 and q[4]<.095 and q[5]<.10 and q[1]>1.]
   for x,y,z,w,h,d in rails[:1]:
    for j in range(3):
     kind=family[(j+self.v)%3];_,mi,ma=species(self.cat,kind,self.v)
     self.place(kind,x+(j-1)*(w*.30),y-(ma[1]-mi[1])*.95,z,.95,.04*(j-1),hanging=True)
  # Major low surfaces (.3-1.6 m) take stock; an overlapping cabinet below a shelf is ignored.
  if self.cat in ['cafe','restaurant'] and flat:flat.sort(key=lambda q:-q[3]*q[4])
  else:flat.sort(key=lambda q:(q[1],q[0]))
  for j,(x,y,z,w,d) in enumerate(flat):
   if y>=self.hi[1]-.072:continue
   tier=1 if self.role=='gallery' else 0
   if self.cat=='apparel':kinds=['bag','scarf','hat']
   elif self.cat=='cafe':kinds=(['espresso','grinder'] if j==0 else ['coffee','cake','cups']) if tier else ['cake','cups','sandwich','coffee']
   elif self.cat=='restaurant':kinds=['ramen','sushi','bento'] if tier else ['sandwich','bento','curry']
   elif self.cat=='book':kinds=['hardbacks','openbook','folio'] if j%2==0 else ['folio','paperbacks']
   else:kinds=[family[(self.v+(3 if tier else 0)+j+i)%6]for i in range(4)]
   pitch=.44 if self.cat in ['food','home','book','food','shoes','sports','garden','electronics','furniture','music'] else .31
   n=max(1,min(4,math.floor(w/pitch)))
   if self.cat=='cafe' and kinds[0]=='espresso': n=1 if w<1.02 else 2
   for i in range(n):
    kind=kinds[i%len(kinds)];a,mi,ma=species(self.cat,kind,(self.v+i)%3); dims=ma-mi
    xpos=x+w*((i+.5)/n-.5);tz=z+.06*d
    room=[q[1]-q[4]/2-y for q in self.sections if q[1]-q[4]/2>y+.008 and abs(xpos-q[0])<q[3]/2+.025 and abs(tz-q[2])<q[5]/2+.018]
    height=min([self.hi[1]-y-.003]+[r-.015 for r in room])
    if height<.065:continue
    # Slots in a two-tier display cannot borrow depth or height from the adjacent tier.
    scale=min(w/n*.87/max(.01,dims[0]), d*.86/max(.01,dims[2]),height/max(.01,dims[1]), 1.26)
    if scale<.44:continue
    self.place(kind,xpos,y+.001,tz,scale,.06*((i+j)%3-1),v=(self.v+i)%3);counter+=1
  if not self.stock and flat:
   x,y,z,w,d=flat[0];self.place(family[0],x,y+.001,z,min(.7,self.hi[1]-y+.01),0)
 def place(self,kind,x,y,z,scale,ang,v=None,hanging=False):
  source,lo,hi=species(self.cat,kind,self.v if v is None else v);centre=(lo+hi)*.5
  c,s=math.cos(ang),math.sin(ang);rot=np.array([[c,0,-s],[0,1,0],[s,0,c]],dtype='f');bottom=np.array([centre[0],lo[1],centre[2]])
  transformed=[]
  for material,ar in source.items():
   a=ar.copy();a['p']=((a['p']-bottom)*scale)@rot+np.array([x,y,z]);a['n']=a['n']@rot;transformed.append((material,a))
  minpos=np.min([r['p'].min(0) for _,r in transformed],axis=0);maxpos=np.max([r['p'].max(0) for _,r in transformed],axis=0)
  if minpos[1]<self.lo[1]-.001 or maxpos[1]>self.hi[1]+.004:return
  shift=np.maximum(0,self.lo+.001-minpos)-np.maximum(0,maxpos-self.hi+.001)
  for mat,ar in transformed:ar['p'][:,[0,2]]+=shift[[0,2]];self.data[mat].extend(ar.tobytes())
  self.stock.append(kind)
def write_cases(dir):
 ref=ROOT/'source/v39retail';bounds=json.loads((ref/'host-bounds.json').read_text())
 solids=json.loads((ROOT/'source/v36/studio-solids.json').read_text()); ledger={};dir.mkdir(exist_ok=True,parents=True)
 for key,lim in bounds.items():
  model=Display(key,solids[key],lim)
  arrays=model.arrays();s=np.concatenate([v['p'] for v in arrays.values()]);lo,hi=np.array(lim)
  for v in arrays.values():
   if np.any(v['p']<lo-.025) or np.any(v['p']>hi+.025):raise ValueError((key,lo.tolist(),hi.tolist(),s.min(0),s.max(0)))
   v['p']=np.clip(v['p'],lo,hi)
  with (dir/(key+'.bin')).open('wb') as h:
   for mat in range(5):
    a=arrays.get(mat);h.write(struct.pack('<I',len(a) if a is not None else 0))
    if a is not None:h.write(a.tobytes())
  ledger[key]={'merchandise':model.stock,'triangles':len(s)//3}
 (ref/'display-programs.json').write_text(json.dumps(ledger,separators=(',',':')))
 print('Authored display models',len(ledger),'items',sum(len(v['merchandise'])for v in ledger.values()),'empty',[(k)for k,v in ledger.items()if not v['merchandise']])
if __name__=='__main__':write_cases(Path(sys.argv[1]))
