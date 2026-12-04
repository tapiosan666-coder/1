"""Original commercial environments: each programme has its own silhouette and use."""
from furniture import *
def canopy(s,x,z,w,d,h):
 for a in [-1,1]:
  xx=x+a*(w/2-.10)
  s.pipe((xx,.02,z-.16),(xx,h,z-.16),.044,STEEL)
  s.solid(xx,0,z-.16,.09,h,.09)
  s.pipe((xx,h-.37,z-.15),(xx,h+.03,z+d*.63),.033,BRASS)
 for j in range(7):
  xmin=x-w/2+j*w/7;xmax=xmin+w/7
  cloth=[s.tint,s.tint,MILK][(j+s.v)%3]
  s.b.blade([v(xmin,h,z-.34),v(xmax,h,z-.34),v(xmax,h+.03,z+d*.63),v(xmin,h+.03,z+d*.63)],cloth,thick=.025)
  s.cloth((xmin+xmax)/2,h-.18,z+d*.63,w/7,.21,cloth)
 s.pipe((x-w*.48,h-.02,z-.15),(x+w*.48,h-.02,z-.15),.035,STEEL)
def print_rack(s,x,z,w,seed=0):
 s.pedestal(x,z,w,.55,.62)
 for tier in range(3):
  y=.64+tier*.31;zz=z+.15-tier*.13
  s.box(x,y,zz,w,.03,.22,LIGHTWOOD)
  n=max(3,int(w/.29))
  for k in range(n):
   xx=x-w*.45+(k+.5)*w*.90/n
   width=min(.245,w*.84/n);h=.23+.05*((k+seed+tier)%3)
   col=[s.tint,CLAY,'d4bb8a','708879'][(k+seed+tier)%4]
   s.box(xx,y+.025,zz-.025,width,h,.032,col)
   s.plate(xx,y+.034,zz-.007,width*.84,h*.88,['FIELD','PAPER','JOURNAL','PRESS'][(k+tier+seed)%4])
  s.pipe((x-w*.48,y+.095,zz+.095),(x+w*.48,y+.095,zz+.095),.011)
def design(s,w,d,h):
 # Timber truss shopfront, hands-on textile tray, stepped pottery plinth and illustrated paper rack.
 z=-d*(.22 if w>4 else .12);cx=-w*.21;ww=w*.45
 canopy(s,cx,z,ww+.14,d*.44,h-.30)
 s.pedestal(cx,z,ww,.78,.86)
 for row in range(2):
  for j in range(4 if w>4 else 2):
   xx=cx-ww*.39+(j+.5)*ww*.78/(4 if w>4 else 2)
   zz=z-.15+row*.28
   if s.v==0:
    s.vessel(xx,.88,zz,.09+.015*((j+row)%2),.17+.055*((j+row)%3),j%3,['c58b70','c6c9ac',MILK,s.tint][(row+j)%4])
   elif s.v==1:
    s.lathe(xx,.88,zz,[(0,.058),(.022,.062),(.030,.050),(.14,.050),(.15,.063),(.163,.061)],['bc8756',SAGE,BERRY,CLAY][j%4],12)
    for k in range(4):s.lathe(xx,.919+k*.022,zz,[(0,.052),(.010,.051)],['c5a27e','a5ac73','b58182','d69b73'][j%4],10)
   else:
    s.box(xx,.88,zz,.23,.025,.215,['a07e78',s.tint,CLAY,MILK][(row+j)%4])
    s.box(xx+.012,.906,zz+.012,.166,.014,.16,'e4d4b3')
 s.backdrop(cx,z-.34,ww*.65,min(1.99,h-.46),'POT')
 # A replaceable seasonal poster mounts onto the rear frame above the goods.
 if w>4:
  sh=min(1.99,h-.46);s.calendar(cx,sh*.34,z-.287,ww*.65*.90,sh*.57,0)
 s.stand_here(cx,z+.98,'browse')
 if w>=4:
  xx=w*.26;zz=z+.09
  print_rack(s,xx,zz,w*.34,s.v)
  if w>6:
   s.pedestal(w*.19,d*.27,w*.36,.75,.74)
   xx=w*.19;zz=d*.27
   for i in range(4):
    for layer in range(2+(i%2)):
     s.box(xx+(i-1.5)*.29,.767+layer*.035,zz,.25,.034,.38,[s.tint,'bd9c65',SAGE,BERRY][i],ch=.045)
   s.cloth(xx-.23,.30,zz+.387,.49,.44,s.tint)
 elif w<4:s.leafy(w*.30,0,z,.18,1.0)
def clock(s,w,d,h):
 # A freestanding shaped vitrine with actual shaft, escapement wheel and dial, seen from two sides.
 x=-w*.16;z=-d*.14;sw=min(w*.53,2.54)
 s.pedestal(x,z,sw,.73,.81)
 s.box(x,.85,z,sw-.12,.026,.57,s.ink)
 for sx in [-1,1]:s.pipe((x+sx*sw*.41,.876,z),(x+sx*sw*.41,h-.35,z),.035)
 rr=min(sw*.315,(h-.98)*.38);yy=min(h-.45,.90+1.18*rr)
 s.b.ring(v(x,yy,z),v(0,0,1),rr,.075,.065,BRASS,36)
 for i in range(12):
  t=i*math.tau/12;sn=math.sin(t);co=math.cos(t)
  s.pipe((x+rr*.77*sn,yy+rr*.77*co,z+.075),(x+rr*.90*sn,yy+rr*.90*co,z+.075),.018 if i%3==0 else .011,BRASS,6)
 # Keep the polished dial, its supports and the small back pin plates in the fixed mesh.
 for gx,gy in [(-.26,-.18),(.1895,-.18),(.1895,.168)]:
  g=v(x+gx*rr,yy+gy*rr,z-.06)
  s.b.beam(g,g+v(0,0,.15),.022,.022,BRASS,'metal',10)
 s.solid(x,.83,z,sw*.87,yy+rr-.83,.15)
 s.box(x,.55,z+.37,sw*.59,.23,.02,s.tint)
 s.calendar(x,.575,z+.382,sw*.53,.18,2)
 # This exhibit describes the gear train. The v41 live master clock remains visible across the opening.
 if w>4:
  xx=w*.30
  s.lounge(xx,d*.14,w*.27)
  s.leafy(xx,0,-d*.28,.27,1.22)
 s.stand_here(x,z+1.00,'browse')
def terrace(s,w,d,h):
 # An off-centre sunshade covers the cafe table and the accessible side of the bench.
 z=-d*.25
 if w>4:
  s.shade(-w*.24,z+1.18,w*.20,h-.38)
  s.lounge(-w*.16,z,w*.43)
  s.cafe_table(-w*.24,z+1.18,.39)
  s.barrel_chair(w*.14,z+.10)
  s.cafe_table(w*.22,z+1.08,.35)
  s.leafy(w*.37,0,z+.03,.26,1.2)
  if w>6:
   s.pedestal(w*.29,d*.26,1.72,.76,.93)
   s.cup(w*.29-.19,.952,d*.26)
   s.lathe(w*.29+.23,.952,d*.26,[(0,.11),(.21,.13),(.28,.07)],STEEL,10,'metal')
   s.box(w*.29-.42,.95,d*.26-.21,.42,.45,.028,s.ink)
   s.plate(w*.29-.42,1.0,d*.26-.193,.34,.33,'CAFE')
   s.stand_here(w*.29,d*.26+.89,'order');s.stand_here(w*.29+.64,d*.26-.86,'serve',-.38,.925)
 else:
  s.lounge(-w*.12,z+.14,w*.60);s.leafy(w*.33,0,z+.11,.24,.98)
def tea(s,w,d,h):
 # Open tea kitchen. Working side is behind the ledge; customer service and cup saucers in front.
 z=-d*.08;ww=w*.56;x=-w*.17
 s.pedestal(x,z,ww,.78,.97)
 s.backdrop(x,z-.38,ww*.63,h-.35,'TEA')
 for j in range(3):
  xx=x+(j-1)*ww*.24
  if s.v==0:
   s.lathe(xx,.994,z-.1,[(0,.117),(.07,.128),(.19,.14),(.245,.093),(.265,.078)],['765346',STEEL,s.tint][j],14)
   s.pipe((xx-.10,1.15,z-.1),(xx-.19,1.26,z-.1),.034,BRASS)
  elif s.v==1 and j==1:
   s.box(xx,.994,z-.12,.54,.32,.29,'a4a9a3','metal',.065);s.box(xx,1.29,z-.02,.52,.09,.26,s.tint)
   for off in [-.13,.13]:
    s.pipe((xx+off,1.30,z+.07),(xx+off,1.20,z+.07),.035,STEEL)
    s.pipe((xx+off,1.22,z+.07),(xx+off+.095,1.22,z+.13),.021,DARKWOOD)
   s.lathe(xx,1.33,z-.18,[(0,.07),(.11,.10),(.19,.09)],DARKWOOD,12)
  else:
   for col in range(2):
    px=xx-.09+col*.18
    s.lathe(px,.995,z-.08,[(0,.066),(.045,.070),(.21,.058),(.26,.036),(.29,.034)],['b29563','996e50','707a57'][(j+col)%3],12)
    s.lathe(px,1.282,z-.08,[(0,.038),(.027,.04)],BRASS,10,'metal')
  s.cup(xx,1.000,z+.19)
 if w>4:
  xx=w*.30;s.lounge(xx,z-.01,w*.27);s.cafe_table(xx+.10,z+1.04,.31)
 if w>6:s.leafy(-w*.39,0,d*.26,.25,1.24)
 s.stand_here(x,z+1.0,'order')
def press(s,w,d,h):
 print_rack(s,-w*.13,-d*.21,w*.60,s.v)
 if w>4:
  s.lounge(w*.31,-d*.09,w*.27)
  if w>6:s.cafe_table(w*.23,d*.25,.34)
 s.stand_here(-w*.13,-d*.21+.91,'browse')
def market(s,w,d,h):
 z=-d*.12; ww=w*.58; x=-w*.13
 s.pedestal(x,z,ww,.86,.67)
 for tier in range(2):
  zz=z+.22-tier*.42;y=.69+tier*.11
  s.box(x,y,zz,ww-.1,.08,.36,DARKWOOD)
  for j in range(4):
   xx=x-ww*.35+j*ww*.23
   for k in range(3):
    px=xx+(k-1)*.10
    if tier:s.vessel(px,y+.09,zz,.045,.18,2,['7b5145','a6a576','a48c4f'][k])
    else:s.lathe(px,y+.07,zz,[(0,.045),(.05,.084),(.12,.074),(.15,.025)],['e5a447','a5aa60','bf6b4b'][j%3],9)
  s.box(x,y+.08,zz+.17,ww-.1,.06,.025,LIGHTWOOD)
 if w>=4:
  canopy(s,x,z,ww+.1,d*.4,h-.28)
  s.backdrop(w*.29,z-.1,w*.25,h-.32,'SEASON')
 s.stand_here(x,z+1.12,'browse')
def botany(s,w,d,h):
 z=-d*.19;s.pedestal(-w*.18,z,w*.50,.75,.68)
 for j in range(3):
  s.leafy(-w*.37+j*w*.16,.70,z,.12+.017*j,.45+.16*j)
 if w>4:
  # Bent metal frame supports a field guide and a pair of trellis climbers.
  s.backdrop(w*.22,z-.04,w*.34,h-.22,'HERB')
  s.leafy(w*.35,0,z+.15,.24,.95)
  if w>6:s.lounge(-w*.15,d*.27,w*.43)
 s.stand_here(-w*.17,z+.98,'browse')
def reading(s,w,d,h):
 z=-d*.22; sw=w*.48
 s.lounge(-w*.16,z,sw)
 if w>4:s.cafe_table(-w*.2,z+1.1,.39)
 s.backdrop(w*.29,z,w*.26,min(h-.26,1.86),'JOURNAL')
 if w>6:s.leafy(w*.33,0,d*.26,.28,1.50)
def orchard(s,w,d,h):
 # Packing / refrigeration island added to the *rear* of the existing B1 market case.
 # Raw v40 coordinates: plinth spans x +/−5.45 and z +/−.71, y=.32.
 for side in (-1,1):
  x=side*3.73; ww=1.77;z=-.592
  s.box(x,.321,z,ww,.17,.215,STEEL)
  for tier in range(3):
   y=.50+tier*.33
   s.box(x,y,z,ww,.042,.223,LIGHTWOOD)
   for j in range(6):
    xx=x+(j-2.5)*.255
    if side<0:
     for yy,rr,cc in [(0,.087,'b38058'),(.087,.094,'e0c6a2'),(.115,.058,'b57150')]:
      s.lathe(xx,y+.043+yy,z-.012,[(0,rr),(.035,rr*.98)],cc,8)
    else:
     s.lathe(xx,y+.044,z-.012,[(0,.045),(.036,.057),(.168,.055),(.194,.037),(.224,.032)],['b57154','b4b678','c89b51'][tier],10)
   s.box(x,y+.01,z-.12,ww,.044,.018,BRASS,'metal')
  for fx in (-1,1):s.box(x+fx*(ww*.50),.32,z,.038,1.42,.264,STEEL,'metal')
  s.box(x,1.70,z,ww+.045,.085,.30,STEEL,'metal')
  for j in range(4):s.box(x+(j-1.5)*.395,1.68,z-.13,.3,.021,.033,WARM,'lamp')
  # Cantilevered seasonal print and price strip bolted to the upper rail.
  s.box(x,1.79,z,1.62,.50,.20,s.ink)
  s.calendar(x,1.815,z-.103,1.55,.45,1,True)
 # Parallel loop of merchant pennants below the existing oak canopy.
 for j in range(13):
  xx=(j-6)*.87
  s.pipe((xx,3.16,-1.51),(xx,3.31,-1.51),.012,BRASS,5)
  s.cloth(xx,2.91,-1.51,.55,.26,[s.tint,MILK,CLAY][j%3])
 s.roles+= [dict(role='browse',p=[3.72,0,-1.55],dir=[0,1])]
def pantry(s,w,d,h):
 # Shop-in-shop shelving occupies the existing lining between cornice and trolley rail.
 x=0; shelfz=.213
 for x in [-1.81,1.81,-.59,.59]:
  s.box(x,1.34,.169,.045,1.80,.09,BRASS,'metal')
 for n in range(3):
  y=1.45+n*.44;s.box(0,y,shelfz,3.62,.045,.22,LIGHTWOOD)
  for j in range(11):
   x=(j-5)*.30
   if (s.v+n)%3==0:
    s.box(x,y+.048,shelfz,.18,.202,.098,[CLAY,SAGE,'d9ab74'][(n+j//4)%3],ch=.013)
    s.box(x,y+.253,shelfz,.11,.030,.106,MILK)
    s.plate(x,y+.073,shelfz+.050,.11,.13,'BISCUIT')
   elif (s.v+n)%3==1:
    s.lathe(x,y+.046,shelfz,[(0,.055),(.04,.072),(.17,.071),(.215,.052)],['bc8558','92985e','9d6f57'][j//4],12)
    s.lathe(x,y+.252,shelfz,[(0,.055),(.025,.056)],BRASS,12,'metal')
    s.box(x,y+.111,shelfz+.057,.059,.048,.013,MILK)
   else:
    s.box(x,y+.046,shelfz,.17,.235,.107,['997a62','d4c096','677e6b'][j//4],ch=.023)
    s.box(x,y+.26,shelfz,.155,.043,.08,DARKWOOD)
    s.box(x,y+.10,shelfz+.051,.14,.072,.008,MILK)
  s.pipe((-1.79,y+.08,.321),(1.79,y+.08,.321),.009,BRASS)
  for x in [-1.72,1.72]:s.pipe((x,y,.30),(x,y-.095,.126),.014)
 s.box(0,2.83,.15,3.52,.29,.10,s.ink)
 s.calendar(0,2.85,.202,2.11,.25,1)
 s.box(0,3.117,.233,3.63,.04,.167,BRASS,'metal')
 s.box(0,3.112,.291,3.18,.01,.054,WARM,'lamp')
 s.stand_here(0,1.08,'browse')
PROGRAMS={'pantry':pantry,'design':design,'clock':clock,'terrace':terrace,'tea':tea,'press':press,'market':market,'botany':botany,'reading':reading,'orchard':orchard}

def west_atelier(s,w,d,h):
 """A commissioned booth for the west atrium. Fired wares grade into woven cloth across the counter."""
 x=-w*.21;z=-d*.22
 canopy(s,x,z,3.26,2.08,h-.32)
 s.pedestal(x,z,2.94,.90,.83)
 s.backdrop(x,z-.37,1.92,2.16,'POT')
 s.calendar(x,2.16*.34,z-.316,1.92*.90,2.16*.57,0)
 # A turntable on one end lets visitors see an original blue-glazed serving pitcher in the round.
 wheel=x-.98
 s.lathe(wheel,.86,z+.08,[(0,.30),(.042,.35),(.09,.33),(.104,.32)],STEEL,24,'metal')
 s.vessel(wheel,.967,z+.08,.175,.44,0,'699197')
 s.b.beam(v(wheel+.124,1.30,z+.08),v(wheel+.207,1.38,z+.08),.060,.080,'699197','enamel',12)
 s.b.ring(v(wheel-.168,1.195,z+.08),v(0,0,1),.120,.033,.023,'699197',22,'enamel')
 # A tall foot, rolled lip and dark interior separate shallow plates from glazed cups.
 for j in range(3):
  xx=x-.34+j*.48;shelf=.86+.06*j
  s.box(xx,.85,z,.44,.065*(j+1),.46,['b18a64','c4a078','b18a64'][j])
  if j!=1:
   for k in range(2+j):
    s.lathe(xx,shelf+.033*k,z+.015,[(0,.090),(.018,.094),(.023,.126),(.041,.171),(.046,.171)],['e2cfa8','8b9d8d'][j//2],22)
  else:s.vessel(xx,shelf+.055,z,.119,.19,1,'dbcba5')
  s.box(xx,shelf+.013,z+.216,.20,.088,.014,MILK)
 # Fabric bolts have cardboard cores and bands, with draping colourways underneath.
 rx=1.64;rz=-.82
 s.block(rx,0,rz,2.18,.24,.76,s.ink)
 for a in [-1,1]:
  xx=rx+a*.94;s.pipe((xx,.20,rz),(xx,2.24,rz),.045,STEEL)
  s.pipe((xx,.23,rz-.20),(xx,1.10,rz),.031,BRASS)
 s.pipe((rx-.98,2.23,rz),(rx+.98,2.23,rz),.036,BRASS)
 shades=['a76d67','688675','d0ad79','697d96','c78863']
 for i in range(5):
  xx=rx-.76+i*.38;rr=.115;col=shades[i];height=.70+(i%3)*.17
  a=v(xx-.162,1.77,rz+.08);b=v(xx+.162,1.77,rz+.08)
  s.b.beam(a-v(.035,0,0),b+v(.035,0,0),.068,.068,DARKWOOD,'enamel',12)
  s.b.beam(a,b,rr,rr,col,'enamel',18)
  # Bent hanging surface, finished hems and contrasting weave stripe.
  s.cloth(xx,1.77-height,rz+rr+.055,.31,height,col)
  s.cloth(xx,1.78-height,rz+rr+.060,.31,.038,MILK)
  s.pipe((xx,1.88,rz),(xx,2.23,rz),.018,BRASS)
 s.solid(rx,.24,rz,2.10,2.02,.36)
 # Cutting desk has a shallow rack and merchant tools, suitable from the atrium edge.
 xx=1.05;zz=1.09;s.pedestal(xx,zz,2.02,.76,.79)
 for j in range(3):
  for k in range(3+j%2):
   s.box(xx-.65+j*.54,.815+k*.042,zz-.04,.42,.039,.42,[shades[j],MILK,shades[(j+1)%5],LIGHTWOOD][k],ch=.04)
 s.cloth(xx+.46,.44,zz+.391,.48,.35,shades[1])
 s.box(xx+.10,.814,zz+.23,.55,.014,.045,LIGHTWOOD)
 for j in range(8):s.box(xx-.13+j*.063,.829,zz+.23,.007,.004,.029,s.ink)
 s.stand_here(x,z+.98,'browse')
