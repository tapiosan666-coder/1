"""Small manufactured objects in metres, front at +Z. All geometry and prints are original."""
import math, sys
from pathlib import Path
from collections import defaultdict
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'authoring/v36/retail'))
from model import Case,MATT,METAL,PRINT,LAMP,VENEER
from art import CATEGORIES
TAU=math.tau
WHITE='#f3e6cf'; INK='#23323a'; OAK='#997052'; SILVER='#bbc4c3'; BRASS='#cba46e'
PAL=[('#37545a','#bd7350','#ddd0ac'),('#35404d','#ae635e','#bfd4cc'),('#594437','#52847a','#e9bf80')]
DT=np.dtype([('p','<f4',3),('n','<f4',3),('rgba','u1',4),('uv','<f4',2)])
# Stock presents a different trading activity at the entrance and the inner gallery.
ASSORTMENT={
 'apparel':['blouse','dress','jacket','bag','scarf','hat'], 'shoes':['trainer','boot','satchel','trainer','sandal','boot'],
 'food':['baguettes','croissants','citrus','fish','bento','peppers'], 'cafe':['espresso','grinder','cups','cake','coffee','sandwich'],
 'restaurant':['ramen','sushi','sandwich','bento','ramen','curry'], 'home':['tea','carafe','bowls','pan','pot','carafe'],
 'beauty':['perfume','lipstick','compact','brushes','compact','cream'], 'pharmacy':['care','cream','care','balm','brushes','care'],
 'electronics':['speaker','turntable','laptop','camera','headphones','speaker'], 'book':['folio','openbook','hardbacks','folio','paperbacks','openbook'],
 'sports':['rucksack','trainer','bottle','ball','helmet','rucksack'], 'service':['terminal','folder','tablet','folder','terminal','brochures'],
 'arcade':['arcade','joystick','gamepad','stereo','gamepad','arcade'], 'toy':['robot','train','hoops','train','robot','hoops'],
 'music':['turntable','headphones','records','guitar','records','turntable'], 'furniture':['lamp','swatches','lamp','fabric','swatches','vase'],
 'garden':['fern','herbs','sprayer','herbs','fern','vase'], 'accessories':['watch','necklace','bangles','bag','watch','bangles'],
 'cinema':['poster','popcorn','camera','popcorn','poster','stereo'], 'stationery':['pencils','notebooks','ink','folio','pencils','notebooks'],
 'gallery':['sculpture','openbook','poster','sculpture','folio','vase'], 'optics':['glasses','glasses','folder','glasses','mirror','glasses'],
 'mobile':['phone','headphones','tablet','phone','gamepad','phone']}
class Goods(Case):
 def __init__(self,cat,v):
  self.cat=cat;self.v=v;self.role='arrival';self.data=defaultdict(bytearray);self.print_id=list(CATEGORIES).index(cat)*3+v
  self.dark,self.accent,self.light=PAL[v%3]
 def arrays(self): return {k:np.frombuffer(v,DT).copy() for k,v in self.data.items() if v}
 def ring(self,x,y,z,rx,ry,rz,r,col,plane='xy',ph=0.,n=18,begin=0,end=1,mat=METAL):
  points=[]
  for i in range(n+1):
   a=TAU*(begin+(end-begin)*i/n)+ph
   points.append((x+rx*math.cos(a),y+ry*math.sin(a),z+rz*(math.sin(a) if plane=='xz' else math.cos(a))))
  for a,b in zip(points,points[1:]):self.tube(a,b,r,col,mat)
 def roundbox(self,x,y,z,w,h,d,r,col,mat=MATT):
  r=min(r,w*.40,d*.40,h*.35)
  pts=[];corners=[(w/2-r,d/2-r,0),(-w/2+r,d/2-r,90),(-w/2+r,-d/2+r,180),(w/2-r,-d/2+r,270)]
  for cx,cz,q in corners:
   for a in [q,q+45,q+90]:
    theta=math.radians(a);pts.append((cx+math.cos(theta)*r,cz+math.sin(theta)*r))
  rings=[]
  for Y,s in [(y-h*.5,.97),(y-h*.5+r*.5,1),(y+h*.5-r*.5,1),(y+h*.5,.97)]:rings.append([(x+u*s,Y,z+v*s) for u,v in pts])
  for lo,hi in zip(rings,rings[1:]):
   for i in range(len(pts)):
    j=(i+1)%len(pts);self.face([lo[i],hi[i],hi[j],lo[j]],col,mat)
  self.face(list(reversed(rings[-1])),col,mat);self.face(rings[0],col,mat)
 def panel(self,x,y,z,w,h,tile_shift=0):
  cat=list(CATEGORIES).index(self.cat);i=cat*3+(self.v+tile_shift)%3
  a=(i%8+.012)/8;b=(i%8+.988)/8;c=(i//8+.012)/9;d=(i//8+.988)/9
  self.face([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],'#ffffff',PRINT,[(a,d),(b,d),(b,c),(a,c)])
 def path(self,pts,r,color,mat=MATT):
  for a,b in zip(pts,pts[1:]):self.tube(a,b,r,color,mat)
 def bowl(self,x,y,z,r,h,col,wide=1):
  self.profile(x,y,z,[(0,r*.42),(.06*h,r*.5),(.28*h,r*.61),(.74*h,r*.91),(h,r),(h-.013,r*.91),(.68*h,r*.78),(.18*h,r*.43)],col,(wide,1),18)
 def dish(self,x,y,z,r,col):self.bowl(x,y,z,r,r*.14,col)
 def leaf(self,x,y,z,dx,dy,dz,w,c):
  n=math.hypot(dx,dz);ux=-dz/(n+.00001);uz=dx/(n+.00001);tip=(x+dx,y+dy,z+dz);a=(x,y,z);l=(x+dx*.52+ux*w,y+dy*.72,z+dz*.52+uz*w);r=(x+dx*.52-ux*w,y+dy*.72,z+dz*.52-uz*w);mid=(x+dx*.52,y+dy*.80,z+dz*.52)
  for f in [[a,l,mid],[a,mid,r],[l,tip,mid],[mid,tip,r]]:
   self.face(f,c);self.face(f[::-1],c)
 def ellipsoid(self,x,y,z,rx,ry,rz,c,n=12):
  self.profile(x,y-ry,z,[(ry*(1-math.cos(a*math.pi/6)),rx*max(.006,math.sin(a*math.pi/6)))for a in range(7)],c,(1,rz/rx),n)
 def wheel(self,x,y,z,r,depth,c):
  for i in range(16):
   a=i*TAU/16;b=(i+1)*TAU/16
   u=(x+math.cos(a)*r,y+math.sin(a)*r);v=(x+math.cos(b)*r,y+math.sin(b)*r)
   self.face([(x,y,z+depth/2),(*u,z+depth/2),(*v,z+depth/2)],c)
   self.face([(*u,z-depth/2),(*v,z-depth/2),(*v,z+depth/2),(*u,z+depth/2)],c)
 def garment(self,k):
  # Closed, tapered fabric cross-sections with uneven draped hem and worked neckline.
  j=self.v; col=[self.accent,self.dark,'#a7a282'][j]
  heights={'blouse':[(0,.195,.061),(.15,.169,.064),(.38,.175,.076),(.48,.170,.067),(.56,.05,.041)],'jacket':[(0,.206,.070),(.22,.182,.078),(.46,.188,.080),(.54,.190,.066),(.63,.060,.042)],'dress':[(0,.237,.082),(.18,.210,.075),(.38,.123,.061),(.51,.155,.072),(.62,.153,.068),(.70,.054,.042)]}[k]
  rings=[]
  for layer,(h,w,d) in enumerate(heights):
   ring=[]
   for i in range(24):
    a=TAU*i/24;t=1+.077*math.sin(7*a+layer*.32);ring.append((math.cos(a)*w*t,h+(.014*math.sin(5*a) if layer==0 else 0),math.sin(a)*d*t))
   rings.append(ring)
  for ra,rb in zip(rings,rings[1:]):
   for i in range(24):j=(i+1)%24;self.face([ra[i],rb[i],rb[j],ra[j]],col)
  H=heights[-1][0];self.face(rings[0],col)
  for sign in [-1,1]:
   self.silhouette([(sign*.06,H-.015),(sign*.169,H-.055),(sign*.265,H-.14),(sign*(.245 if k=='blouse' else .219),H-(.22 if k=='blouse' else .44)),(sign*.168,H-(.217 if k=='blouse' else .43)),(sign*.158,H-.17)],(0,.073),col)
   self.path([(0,H+.027,0),(sign*.145,H-.042,0),(sign*.1,H-.055,0)],.009,OAK)
  self.path([(0,H+.015,0),(0,H+.066,0),(.048,H+.082,0),(.063,H+.069,0)],.006,BRASS,METAL)
  if k=='jacket':
   for z in [-1,1]:
    self.path([(z*.105,H-.046,.053),(z*.091,H-.094,.071),(z*.029,H-.181,.068)],.006,WHITE)
   for i in range(4):self.wheel(0,H-.214-.065*i,.076,.008,.005,BRASS)
  if k=='dress':self.roundbox(0,.38,0,.25,.025,.126,.008,BRASS)
 def footwear(self,k):
  # Four longitudinal bands form a shoe last from heel through instep to raised toe.
  for side in [-1,1]:
   x=side*.066; toe=side*.012;height={'trainer':.112,'boot':.203,'sandal':.048}[k];c=self.accent if k=='trainer' else self.dark
   for bottom in [True,False]:
    rings=[]
    for zz,ww,hh,shift in [(-.140,.037,.70,0),(-.104,.049,1,0),(-.042,.048,.96,0),(.038,.056,.64,toe),(.098,.061,.40,toe),(.139,.043,.26,toe),(.148,.008,.19,toe)]:
     y=.009+(max(0,zz-.08)*.16)
     top=.024 if bottom else .026+height*hh
     rings.append([(x+shift+ww*math.cos(a*math.pi/8),y+(top-y)*math.sin(a*math.pi/8),zz)for a in range(9)])
    for ra,rb in zip(rings,rings[1:]):
     for i in range(8):self.face([ra[i],ra[i+1],rb[i+1],rb[i]],WHITE if bottom else c)
     self.face([ra[0],rb[0],rb[-1],ra[-1]],'#4c4747')
    for ring in [rings[0][::-1],rings[-1]]:self.face(ring,WHITE if bottom else c)
   for i in range(4):
    z=-.024+i*.019;h=.026+height*(.87-.10*i);self.path([(x-.032,h-.012,z),(x+.026,h+.005,z+.012)],.0055,WHITE)
 def book(self,k):
  if k=='openbook':
   for side in [-1,1]:
    for i in range(8):
     x0=side*i*.024;x1=side*(i+1)*.024;h=lambda x:.030+.039*math.sin(abs(x)/.192*math.pi)
     self.face([(x0,h(x0),-.124),(x0,h(x0),.124),(x1,h(x1),.124),(x1,h(x1),-.124)],WHITE)
     x=(x0+x1)/2
     for j in range(4): self.box(x,h(x)+.001,-.070+j*.041,.021,.0015,.0025,'#888378')
   return
  if k in ['hardbacks','paperbacks','records','brochures','notebooks']:
   n=8 if k in ['hardbacks','paperbacks']else 5
   for i in range(n):
    w=.027 if k!='records' else .015;h=.19+(i*3+self.v)%4*.014;col=[self.dark,self.accent,self.light,INK][i%4]
    x=(i-n/2)*w*1.09;self.roundbox(x,h/2,0,w,h,.126,.003,col);self.box(x,h*.72,.066,w*.63,.012,.002,WHITE);self.box(x,.032,.066,w*.74,.006,.002,BRASS)
   self.panel(n*w*.5-.006,.119,.069,.11,.18)
  else:
   for i in range(4):self.roundbox(-.047,.011+i*.021,.042,.199,.020,.171,.004,[self.accent,WHITE,self.dark][i%3])
   self.roundbox(.080,.129,-.069,.167,.245,.018,.003,self.dark);self.panel(.08,.129,-.058,.153,.229)
 def bag(self,k):
  c=self.accent if k=='bag' else self.dark
  self.profile(0,0,0,[(0,.105),(.017,.128),(.16,.135),(.212,.109),(.225,.088)],c,(1,.50),14)
  for sign in [-1,1]:self.ring(0,.233,sign*.043,.062,.068,0,.009,OAK,begin=0,end=.5,n=9)
  self.roundbox(0,.136,.062,.139,.082,.014,.004,c);self.roundbox(0,.170,.073,.040,.017,.009,.003,BRASS,METAL)
 def equipment(self,k):
  b=self.roundbox
  if k=='espresso':
   b(0,.034,0,.49,.065,.32,.025,INK);b(0,.135,-.117,.44,.241,.065,.022,self.accent);b(0,.272,-.015,.48,.135,.26,.030,self.accent)
   for x in [-.145,0,.145]:
    self.profile(x,.164,.035,[(0,.032),(.033,.045),(.050,.045)],BRASS,(1,1),12,METAL);self.tube((x,.182,.055),(x+.032,.178,.142),.009,INK);self.bowl(x,.068,.045,.036,.058,WHITE)
   self.panel(0,.285,.121,.19,.052);self.path([(.201,.224,.07),(.224,.127,.09),(.209,.098,.109)],.008,SILVER,METAL)
  elif k=='grinder':
   b(0,.017,0,.16,.034,.21,.009,self.dark);b(0,.131,-.025,.13,.23,.126,.035,self.accent)
   self.profile(0,.232,-.023,[(0,.030),(.030,.052),(.124,.083),(.13,.084),(.134,.083)],'#77513c',(1,1),16);self.box(0,.135,.056,.070,.036,.03,INK)
  elif k in ['turntable','stereo']:
   b(0,.029,0,.354,.058,.234,.012,OAK);self.profile(-.039,.060,0,[(0,.096),(.008,.096),(.010,.080)],INK,(1,1),32)
   self.profile(-.039,.070,0,[(0,.030),(.002,.030)],self.accent);self.path([(.130,.074,-.066),(.121,.088,-.039),(.077,.084,.060)],.005,SILVER,METAL);b(.082,.081,.061,.022,.017,.030,.003,INK)
  elif k in ['terminal','laptop','tablet','phone']:
   w={'terminal':.32,'laptop':.32,'tablet':.18,'phone':.093}[k];h=w*(1.75 if k=='phone' else .68)
   b(0,.012,0,w*1.06,.024,w*.66,.009,self.dark);b(0,h*.52+.012,-w*.16,w,h,.018,.006,INK)
   self.panel(0,h*.52+.012,-w*.16+.011,w*.90,h*.85,1)
   if k in ['laptop','terminal']:
    for i in range(10):b((i-4.5)*.023,.025,.029,.017,.004,.041,.001,'#878b8a')
  elif k in ['speaker','arcade']:
   b(0,.143,0,.187,.286,.123,.014,self.dark)
   if k=='speaker':
    for y,r in [(.096,.062),(.217,.036)]:
     self.wheel(0,y,.068,r,.008,INK);self.wheel(0,y,.073,r*.61,.005,self.accent);self.wheel(0,y,.076,r*.27,.002,INK)
   else:self.panel(0,.177,.064,.153,.145);b(0,.063,.062,.184,.037,.062,.005,self.accent);self.ellipsoid(-.042,.099,.075,.015,.015,.015,BRASS)
  elif k in ['camera','gamepad','joystick']:
   b(0,.052,0,.194,.097,.067,.020,self.dark);self.wheel(-.017,.056,.043,.037,.038,INK);self.wheel(-.017,.056,.065,.026,.006,'#475f66')
   b(.057,.106,-.006,.039,.013,.038,.004,SILVER);b(-.046,.107,-.007,.049,.018,.028,.005,INK)
   if k!='camera':self.ellipsoid(.055,.095,.025,.016,.020,.016,self.accent)
  elif k=='headphones':
   self.ring(0,.126,0,.091,.092,0,.011,INK,begin=0,end=.5,n=14)
   for a in [-1,1]:self.ellipsoid(a*.085,.097,0,.023,.046,.034,self.dark,16)
   self.tube((0,.012,0),(0,.191,0),.009,BRASS,METAL);b(0,.007,0,.121,.014,.064,.004,INK)
 def costume(self,k):
  if k in ['bag','satchel','rucksack']:self.bag(k);return
  if k in ['blouse','dress','jacket']:self.garment(k);return
  if k in ['trainer','boot','sandal']:self.footwear(k);return
  if k in ['scarf','swatches','fabric']:
   for i in range(5):
    self.roundbox((i%2)*.012,.017+i*.031,0,.252-i*.012,.033,.144,.012,[self.accent,self.light,self.dark][i%3])
    for j in range(5):self.box(-.09+j*.036,.014+i*.031,.075,.005,.018,.009,WHITE)
  elif k in ['helmet','hat']:
   self.profile(0,0,0,[(0,.119),(.016,.134),(.019,.095),(.072,.091),(.099,.063),(.105,.024)],self.light,(1,.88),18);self.profile(0,.031,0,[(0,.094),(.018,.094)],self.dark,(1,.88),18)
  elif k=='ball':
   self.ellipsoid(0,.113,0,.108,.108,.108,'#b9693e',18)
   self.ring(0,.113,0,.109,.108,0,.003,INK,n=20)
  elif k=='bottle':
   self.profile(0,0,0,[(0,.042),(.015,.045),(.17,.045),(.191,.022),(.217,.020),(.219,.024)],self.accent,(1,1),14)
 def kitchen(self,k):
  if k in ['tea','cups']:
   if k=='tea':
    self.profile(-.046,.006,0,[(0,.048),(.023,.073),(.076,.078),(.100,.055),(.106,.062),(.112,.043),(.114,.023)],self.light)
    self.ellipsoid(-.046,.127,0,.012,.015,.012,BRASS)
    self.path([(-.107,.084,0),(-.146,.088,0),(-.158,.065,0),(-.147,.041,0),(-.112,.038,0)],.008,self.light)
    self.path([(.014,.051,0),(.039,.069,0),(.054,.086,0),(.067,.087,0)],.011,self.light)
   for i in range(2 if k=='tea' else 3):
    x=.101 if k=='tea' else (i-1)*.096;z=(i-.5)*.072 if k=='tea' else 0
    self.dish(x,0,z,.049,WHITE);self.bowl(x,.006,z,.034,.054,[self.dark,self.accent,WHITE][i]);self.ring(x+.032,.038,z,.014,.016,0,.003,BRASS,n=10)
  elif k in ['bowls','pan','pot','vase','carafe']:
   if k in ['bowls','pan','pot']:
    r=.099 if k!='pan' else .119
    for i in range(3 if k=='bowls'else 1):self.bowl(0,i*.025,0,r,.070 if k!='pan'else .038,[self.light,self.dark,self.accent][i])
    if k=='pan':self.tube((.083,.031,0),(.22,.059,0),.013,OAK)
    if k=='pot':self.profile(0,.067,0,[(0,.100),(.014,.084),(.019,.017),(.030,.017)],self.accent,(1,1),18)
   else:
    self.profile(0,0,0,[(0,.040),(.013,.055),(.074,.073),(.131,.070),(.164,.045),(.195,.036),(.207,.045),(.207,.036),(.186,.030)],self.light if k=='vase'else '#a1beb3',(1,.89),18)
    if k=='carafe':self.ring(.058,.103,0,.035,.053,0,.007,self.dark,begin=-.22,end=.25,n=10)
  elif k in ['ramen','curry']:
   self.bowl(0,0,0,.115,.075,self.dark)
   self.profile(0,.062,0,[(0,.092),(.002,.092)],'#c39151')
   for i in range(15):
    x=.034*math.sin(i*1.7);z=math.cos(i*2)*.034
    self.path([(x-.035,.067,z-.02),(x-.017,.072,z+.011),(x+.008,.073,z+.02),(x+.032,.071,z)],.0025,'#efc675')
   for i in range(4):
    x=.055*math.cos(i*1.6);z=.055*math.sin(i*1.6);self.ellipsoid(x,.075,z,.021,.011,.019,['#f0d9a5','#6c8b4e','#c67c48','#9f5b42'][i],10)
   for i in range(2):self.tube((-.066,.090+i*.004,-.06),(.138,.126+i*.004,.053+i*.009),.0031,OAK)
  elif k in ['bento','sushi','fish']:
   self.roundbox(0,.012,0,.28,.024,.18,.012,INK if k=='bento' else WHITE)
   for ix in range(3):
    for iz in range(2):
     x=(ix-1)*.078;z=(iz-.5)*.069;self.ellipsoid(x,.032,z,.031,.014,.023,WHITE,10)
     self.ellipsoid(x,.043,z,.033,.010,.025,['#d88968','#a45444','#dda346'][(ix+iz+self.v)%3],10)
     self.path([(x-.019,.051,z-.009),(x+.013,.054,z+.006)],.0024,WHITE)
  elif k in ['baguettes','croissants','sandwich','cake','citrus','peppers']:
   self.roundbox(0,.011,0,.30,.022,.22,.008,OAK)
   for ix in range(3):
    for iz in range(2):
     x=(ix-1)*.095;z=(iz-.5)*.075
     if k in ['peppers','citrus']:
      c=['#cb784b','#bc9c40','#aab653'][(ix+iz)%3]
      self.ellipsoid(x,.057,z,.038,.040,.037,c)
      self.leaf(x,.095,z,.024,.011,.008,.007,'#749050')
     elif k=='cake':
      self.roundbox(x,.047,z,.076,.069,.056,.005,'#a06142');self.roundbox(x,.066,z,.077,.010,.057,.003,WHITE);self.ellipsoid(x,.089,z,.016,.014,.016,'#b44b43',10)
     elif k=='sandwich':
      for i in range(4):self.silhouette([(x-.034,.024+i*.008),(x+.032,.025+i*.008),(x+.025,.050+i*.008)],(z,.048),[WHITE,'#738747','#bb775c',WHITE][i])
     else:
      self.ellipsoid(x,.045,z,.042,.023,.026,'#c58c4e')
      for j in range(3):self.path([(x-.022+j*.017,.063,z+.009),(x-.011+j*.017,.065,z-.005)],.0028,'#e3b773')
  elif k in ['coffee','popcorn']:
   for i in range(2):
    x=(i-.5)*.104;self.roundbox(x,.091,0,.087,.181,.058,.007,[self.light,self.accent][i]);self.panel(x,.093,.030,.076,.108,i)
    self.roundbox(x,.180,0,.090,.012,.043,.003,self.dark)
 def smalls(self,k):
  if k in ['perfume','care','cream','balm','ink']:
   for i in range(3):
    x=(i-1)*.075;h=(.089,.119,.100)[i];col=[self.accent,'#c4afa0',self.dark][i];r=.026 if k!='cream'else .035
    self.profile(x,0,0,[(0,r*.86),(.009,r),(.64*h,r),(.79*h,r*.6),(.8*h,r*.44),(h,r*.45)],col,(1,.85),14)
    self.roundbox(x,h+.007,0,r*.90,.022,r*.82,.005,BRASS,METAL);self.panel(x,h*.4,r*.85+.001,r*1.28,h*.34,i)
  elif k=='lipstick':
   for i in range(5):
    x=(i-2)*.041;self.profile(x,0,0,[(0,.011),(.057,.012),(.058,.010),(.070,.010)],BRASS,(1,1),12,METAL)
    self.profile(x,.068,0,[(0,.009),(.018,.009),(.030,.005)],[self.accent,'#a54856','#bd726a','#83472f','#b15153'][i],(1,1),12)
  elif k in ['compact','mirror']:
   self.roundbox(0,.007,0,.143,.014,.118,.006,self.dark);self.profile(-.026,.016,.009,[(0,.039),(.008,.039)],'#daaf8f')
   self.roundbox(0,.080,-.047,.139,.140,.012,.005,self.accent);self.panel(0,.085,-.039,.113,.098)
  elif k in ['brushes','pencils']:
   self.profile(0,0,0,[(0,.040),(.093,.047),(.093,.041),(.087,.041)],self.light)
   for i in range(7):
    a=i*TAU/7;x=.021*math.cos(a);z=.021*math.sin(a);y=.16+.032*(i%3)
    self.tube((x,.04,z),(x*1.76,y,z*1.76),.0053,[self.dark,OAK,self.accent][i%3])
    self.ellipsoid(x*1.76,y+.009,z*1.76,.010 if k=='brushes' else .004,.018,.0085,INK,9)
  elif k in ['watch','bangles','necklace','glasses']:
   self.roundbox(0,.01,0,.160,.020,.11,.009,self.dark)
   if k=='glasses':
    for i in [-1,1]:
     self.ring(i*.035,.051,0,.031,.019,0,.0028,BRASS,n=16)
     self.path([(i*.062,.055,0),(i*.068,.057,-.033),(i*.059,.042,-.044)],.0025,INK)
    self.tube((-.009,.055,0),(.009,.055,0),.0028,BRASS)
   elif k=='necklace':
    self.profile(0,.025,0,[(0,.068),(.03,.062),(.088,.035),(.116,.027)],'#bbae92',(1,.60))
    self.path([(-.032,.117,0),(-.049,.084,.018),(0,.047,.035),(.050,.084,.018),(.032,.117,0)],.0028,BRASS,METAL);self.ellipsoid(0,.049,.039,.009,.011,.005,self.accent)
   else:
    for i in range(3):self.ring((i-1)*.043,.053,0,.019,.032,0,.006,BRASS if k=='bangles' else self.accent,n=13)
    if k=='watch':self.wheel(0,.060,.014,.017,.006,WHITE)
  elif k in ['folder','brochures','poster']:
   self.roundbox(0,.010,0,.22,.02,.143,.005,OAK);self.roundbox(0,.149,-.029,.198,.284,.014,.005,INK);self.panel(0,.149,-.020,.186,.267)
  elif k in ['fern','herbs']:
   self.profile(0,0,0,[(0,.041),(.071,.061),(.079,.064),(.084,.054)],self.accent);self.profile(0,.080,0,[(0,.054),(.002,.054)],OAK)
   for i in range(13):
    a=i*2.4;h=.143+(i%4)*.022;x=math.cos(a)*(.048+.014*(i%3));z=math.sin(a)*(.048+.014*(i%3))
    self.path([(0,.080,0),(x*.4,h*.88,z*.4),(x,h,z)],.0027,'#687a4c')
    for j in range(2):
     self.leaf(x*(.60+j*.28),h*(.87+j*.12),z*(.60+j*.28),x*.55+(.018 if j else -.018),.035,z*.53,.015,['#647f4e','#84985d','#597846'][(i+j)%3])
  elif k=='sprayer':
   self.profile(0,0,0,[(0,.043),(.06,.047),(.088,.026),(.106,.018)],self.light);self.roundbox(.022,.112,0,.08,.022,.037,.005,self.accent)
  elif k in ['robot','train','hoops']:
   if k=='train':
    self.roundbox(0,.030,0,.192,.049,.069,.011,self.accent);self.roundbox(-.053,.077,0,.056,.070,.064,.006,self.dark)
    for x in [-.063,0,.065]:
     for sign in [-1,1]:self.wheel(x,.024,sign*.038,.024,.009,INK)
   elif k=='robot':
    self.roundbox(0,.113,0,.104,.094,.056,.015,self.accent);self.roundbox(0,.198,0,.105,.066,.054,.009,self.light)
    for sign in [-1,1]:
     self.wheel(sign*.023,.204,.030,.009,.004,INK);self.roundbox(sign*.027,.034,0,.040,.064,.045,.006,INK)
     self.tube((sign*.056,.127,0),(sign*.082,.082,0),.014,self.dark)
   else:
    for i in range(6):self.profile(0,.016*i,0,[(0,.061-i*.006),(.012,.063-i*.006),(.017,.059-i*.006)],[self.accent,self.dark,self.light][i%3])
  elif k=='guitar':
   self.profile(0,0,0,[(0,.031),(.023,.059),(.072,.055),(.098,.030),(.122,.045),(.147,.021)],OAK,(1,.40),16)
   self.roundbox(0,.204,0,.021,.148,.012,.003,self.dark);self.roundbox(0,.284,0,.033,.039,.018,.003,BRASS)
   self.wheel(0,.087,.026,.013,.002,INK)
  elif k in ['lamp','sculpture']:
   self.profile(0,0,0,[(0,.081),(.012,.081),(.02,.028)],self.dark)
   self.path([(0,.018,0),(.032,.185,0),(-.018,.232,0)],.007,BRASS,METAL)
   if k=='lamp':self.profile(-.018,.155,0,[(0,.085),(.012,.084),(.074,.042),(.079,.039)],self.light)
   else:
    for j in range(3):self.ring(0,.11+j*.045,0,.049+j*.008,.031,.023,.007,self.accent,n=15)
 def make_stock(self,k):
  if k in ['bag','satchel','rucksack','blouse','dress','jacket','trainer','boot','sandal','scarf','swatches','fabric','helmet','hat','ball','bottle']:self.costume(k)
  elif k in ['folio','hardbacks','paperbacks','records','notebooks','openbook','brochures']:self.book(k)
  elif k in ['espresso','grinder','turntable','stereo','terminal','laptop','tablet','phone','speaker','arcade','camera','gamepad','joystick','headphones']:self.equipment(k)
  elif k in ['tea','cups','bowls','pan','pot','vase','carafe','ramen','curry','bento','sushi','fish','baguettes','croissants','sandwich','cake','citrus','peppers','coffee','popcorn']:self.kitchen(k)
  else:self.smalls(k)
  if not self.data:raise ValueError('No merchandise: '+k)
  return self.arrays()
