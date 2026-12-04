"""Fabricate the service wing's original tea, wrapping and collection shop windows.

World coordinates follow the visitor face of the v11 retaining wall. Three selected bays
leave the old service doors, central browsing route, sitting zones and target 79 clear.
"""
from pathlib import Path
import math,sys,json
from PIL import Image, ImageDraw, ImageFont
from furniture import Shop,Builder,v,WOOD,LIGHTWOOD,DARKWOOD,BRASS,STEEL,MILK,INK,SAGE,CLAY,WARM

stage=Path(sys.argv[1]);stage.mkdir(parents=True,exist_ok=True)
W,H=640,342
font='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
def text(d,p,s,sz,c):
 d.text(p,s,font=ImageFont.truetype(font,sz),fill=c,stroke_width=0)
def atlas():
 cards=[('贈りもの仕立て','お茶と、土地の焼き菓子','TEA   /   PATISSERIE','315e59','e3ca93','a85743'),
        ('紙と結び','包む紙とリボンの仕立て','PAPER   /   RIBBON','785457','e9d4ab','58776a'),
        ('お渡し窓口','ご用途に合わせた贈りもの','COLLECTION   /   GIFT','465867','e5d3b1','aa764d')]
 sheet=Image.new('RGB',(W,3*H))
 for i,(name,sub,foot,base,bg,ac) in enumerate(cards):
  a=Image.new('RGB',(W,H),'#'+bg);d=ImageDraw.Draw(a);base='#'+base;ac='#'+ac
  d.rectangle((0,0,W-1,H-1),fill=base);d.rounded_rectangle((14,14,W-15,H-15),radius=17,outline='#'+bg,width=2)
  text(d,(38,23),'COVE   /   GIFT  ATELIER',19,'#'+bg);text(d,(36,85),name,51,'#f5e7ce')
  text(d,(40,165),sub,21,'#'+bg);d.line((38,238,393,238),fill='#'+bg,width=2);text(d,(40,259),foot,18,'#'+bg)
  if i==0:
   for j in range(3):
    x=458+(j%2)*65;y=135+j*28;r=29 if j!=1 else 36
    d.ellipse((x-r,y-r,x+r,y+r),fill=ac,outline='#f1ddb2',width=3);d.line((x,y-r+4,x+6,y-r-11),fill='#f1ddb2',width=4)
    d.polygon([(x+5,y-r-7),(x+27,y-r-15),(x+19,y-r-4)],fill='#a7b494')
  elif i==1:
   for j in range(3):
    x=438+j*40;y=115+j*19
    d.polygon([(x,y),(x+63,y-28),(x+85,y+36),(x+18,y+68)],fill=ac if j%2==0 else '#ccb27d',outline='#f1ddb2',width=3)
    for k in range(3): d.line((x+10+9*k,y+11,x+24+9*k,y+42),fill='#f1ddb2',width=3)
  else:
   d.polygon([(445,158),(493,133),(549,150),(548,198),(499,226),(445,208)],fill='#ccb785',outline='#f1ddb2',width=3)
   d.line([(445,160),(499,178),(548,151)],fill=ac,width=8);d.line([(474,147),(528,164),(528,207)],fill=ac,width=6)
  sheet.paste(a,(0,H*i))
 sheet.save(stage/'gift-prints.png')

PINE='345c53';PLUM='735157';NAVY='3b505a';CU='b38d5b';PARCH='e7d2ac';CERAM='a2b5aa';CIN='995f4a';COAL='374441'
def panel(s,x,y,z,w,h,row,side=0):
 top=row/3+.001;bottom=(row+1)/3-.001
 if side==0:pts=[v(x-w/2,y,z),v(x+w/2,y,z),v(x+w/2,y+h,z),v(x-w/2,y+h,z)]
 elif side==-1:pts=[v(x,y,z-w/2),v(x,y,z+w/2),v(x,y+h,z+w/2),v(x,y+h,z-w/2)]
 else:pts=[v(x,y,z+w/2),v(x,y,z-w/2),v(x,y+h,z-w/2),v(x,y+h,z+w/2)]
 s.b.face(pts,'ffffff','gprint',uv=[(.001,bottom),(.999,bottom),(.999,top),(.001,top)])
def backboard(s,x,y,z,w,h,col):
 s.box(x,y,z,w,h,.10,col,ch=.045)
def frame(s,w,id):
 color=[PINE,PLUM,NAVY][id];end=w*.5-.076
 # Feet on the face of the existing floor; two return cheeks conceal the fitting ends.
 s.block(0,.008,.31,w,.124,.626,DARKWOOD,ch=.075)
 s.block(0,.13,.29,w-.09,.55,.53,color)
 for side in [-1,1]:
  x=side*end;s.box(x,.12,.116,.11,2.52,.245,LIGHTWOOD);s.pipe((x,.135,.216),(x,2.75,.216),.020,BRASS)
 # Steel stand-offs span the real 84mm service reveal to the recessed limestone finish.
 for ax in [-w*.36,0,w*.36]:
  for ay in [.92,2.54]:
   s.pipe((ax,ay,-.087),(ax,ay,.079),.034,STEEL)
   s.box(ax,ay-.068,-.075,.145,.136,.027,STEEL,'metal')
 # Lower and upper equipment mounted to metal rails on the retaining-wall face.
 s.box(0,.69,.325,w+.015,.089,.706,PARCH,ch=.065)
 s.box(0,.783,.029,w-.15,1.89,.062,color)
 s.solid(0,.69,.325,w+.015,.089,.706)
 for x in [-w*.365,0,w*.365]:s.box(x,.801,.078,.052,1.79,.056,CU,'metal')
 # Wall-washer lip over each cabinet and a fold-out double-sided perpendicular sign.
 s.box(0,2.68,.255,w+.040,.128,.544,LIGHTWOOD,ch=.054);s.box(0,2.663,.431,w-.16,.018,.095,WARM,'lamp')
 s.box(0,2.74,.27,w+.06,.081,.52,color)
 x=-w*.5+.27
 s.pipe((x,2.96,.04),(x,2.96,.82),.027,CU)
 s.pipe((x,3.20,.04),(x,2.96,.295),.021,CU)
 s.box(x,2.38,.52,.062,.53,.614,color)
 panel(s,x-.033,2.409,.52,.582,.469,id,-1);panel(s,x+.033,2.409,.52,.582,.469,id,1)
 for off in [.27,.76]:s.pipe((x,2.90,off),(x,2.97,off),.015,BRASS)
 # Main bilingual identity high enough to read behind the demonstration tools.
 backboard(s,0,2.12,.115,w-.39,.44,DARKWOOD);panel(s,0,2.14,.168,min(w-1.,2.05),.399,id)
 s.solid(0,.783,.071,w-.09,1.94,.215)
def slatted(s,x,y,z,w,h):
 for i in range(1,max(6,int(w/.12))):
  xx=x-w/2+w*i/max(6,int(w/.12));s.box(xx,y,z,.014,h,.019,LIGHTWOOD)
def tea(s,w):
 frame(s,w,0);slatted(s,0,.19,.572,w-.21,.45)
 # Tall stepped tins and paper-wrapped tea; a separate serving board with a handled pot.
 for level in range(2):
  y=.86+level*.45;s.box(.43,y,.237,w-.97,.057,.41,LIGHTWOOD)
  for j in range(10):
   x=-.90+j*.286
   if j%5<3:
    s.lathe(x,y+.060,.255,[(0,.068),(.029,.081),(.213,.081),(.241,.078)],['bc785a','c3a26f','87a58d'][(level+j//3)%3],14)
    s.lathe(x,y+.286,.255,[(0,.081),(.029,.084)],BRASS,14,'metal');s.box(x,y+.123,.333,.088,.076,.009,MILK)
   else:
    s.box(x,y+.058,.242,.151,.245,.125,['a4ac87',PARCH][level]);s.box(x,y+.258,.242,.157,.040,.131,PINE)
 s.box(-1.47,1.27,.224,.56,.042,.40,PARCH)
 s.vessel(-1.48,1.318,.24,.126,.234,0,CERAM)
 s.b.beam(v(-1.371,1.44,.24),v(-1.256,1.55,.24),.041,.052,CERAM,'enamel',10)
 s.b.ring(v(-1.611,1.458,.24),v(0,0,1),.083,.022,.017,CERAM,14,'enamel')
 for j in range(3):s.vessel(-1.71+j*.22,.80,.47,.073,.109,1,['c59b79',CERAM,MILK][j])
 # Angled sweet trays sit at the leading end. Each confection sits in its own paper cup.
 for j in range(3):
  x=-.24+j*.66;s.box(x,.789,.548,.615,.041,.22,DARKWOOD)
  for k in range(4):
   xx=x+(k-1.5)*.135
   s.lathe(xx,.83,.545,[(0,.046),(.027,.063),(.048,.067)],PARCH,10)
   s.lathe(xx,.866,.545,[(0,.051),(.022,.062),(.054,.047),(.068,.018)],['b27a53','d2a36b','a57062'][j],10)
 s.stand_here(-.18,1.38,'browse')
def wrap(s,w):
 frame(s,w,1);slatted(s,0,.19,.556,w-.18,.42)
 # Rolls of packaging paper sit in a cut-and-fold cradle. Their edges visibly expose the card cores.
 for i in range(4):
  x=-w*.33+i*.38;col=[PARCH,'a9ac85','bb7e6e','8a9d9a'][i]
  a=v(x-.16,1.61,.270);b=v(x+.16,1.61,.270)
  s.b.beam(a-v(.035,0,0),b+v(.035,0,0),.062,.062,DARKWOOD,'enamel',10)
  s.b.beam(a,b,.115,.115,col,'enamel',16)
  s.cloth(x,1.10-i*.055,.390,.301,.52+i*.055,col)
  s.cloth(x,1.115-i*.055,.394,.301,.037,MILK)
  s.pipe((x,1.71,.28),(x,1.93,.13),.014,BRASS)
 for row in range(2):
  for col in range(4):
   x=.48+col*.30;y=1.16+row*.34;z=.24
   s.pipe((x,y,.082),(x,y,.348),.025,BRASS)
   s.b.beam(v(x,y,.15),v(x,y,.29),.105,.105,['a86f79','d0ad64','899da4','938d69'][col],'enamel',14)
   for dd in [.145,.286]:s.b.beam(v(x,y,dd),v(x,y,dd+.015),.119,.119,PARCH,'enamel',14)
 # Real worktop, marked cutting mat, straightedge, a weighted tape stand and a parcel in progress.
 s.box(-.34,.786,.43,.96,.012,.37,'748e81')
 for j in range(8):s.box(-.70+j*.11,.799,.43,.006,.004,.31,'b4bc9e')
 s.box(-.32,.805,.47,.67,.012,.040,BRASS,'metal')
 s.box(.54,.792,.424,.45,.145,.29,PARCH)
 s.box(.54,.938,.424,.067,.009,.293,PLUM)
 s.b.ring(v(1.12,.921,.43),v(1,0,0),.104,.035,.038,'c3ab80',20,'enamel')
 s.box(1.13,.787,.43,.245,.052,.31,COAL)
 s.stand_here(-.28,1.35,'browse')
def parcel(s,x,y,z,l,h,d,col,ribbon):
 s.box(x,y,z,l,h,d,col,ch=.017);s.box(x,y+h-.015,z,l+.015,.044,d+.014,col,ch=.014)
 s.box(x,y+h+.031,z,.053,.010,d+.015,ribbon);s.box(x,y+.014,z+d*.5+.003,.053,h+.01,.011,ribbon)
 # Knot and two wrapping loops.
 for side in (-1,1):
  pts=[v(x,y+h+.047,z),v(x+side*.072,y+h+.091,z+.017),v(x+side*.104,y+h+.070,z+.037),v(x+side*.035,y+h+.048,z+.025)]
  s.b.path(pts,.009,ribbon,'enamel',6)
def collection(s,w):
 frame(s,w,2);slatted(s,0,.19,.555,w-.22,.425)
 # Individual open collection cubbies at the two ends. The middle bay is a countertop with wrapping and carry bags.
 for sign in [-1,1]:
  x=sign*w*.318;ww=w*.295
  s.box(x,.808,.10,ww,1.225,.028,DARKWOOD)
  for j in range(4):s.box(x-ww*.5+j*ww/3,.805,.225,.041,1.20,.34,LIGHTWOOD)
  for row in range(3):s.box(x,.812+row*.46,.239,ww+.06,.043,.375,LIGHTWOOD)
  for row in range(2):
   for j in range(3):
    if (row+j+sign)%4==0:continue
    px=x-ww/3+j*ww/3;h=.14+(.052*((j+row)%2))
    parcel(s,px,.865+row*.46,.243,ww*.23,h,.24,[PLUM,PARCH,'909e8b'][j],['ddd6ad','98724f',PARCH][j])
 for j in range(3):
  x=-.59+j*.43;h=.27+j*.065;margin=.135
  s.box(x,.795,.457,.295,h,.164,['bd9266','aeb59b',PARCH][j]);s.box(x,.795+h-.018,.457,.244,.025,.108,DARKWOOD)
  pts=[v(x-margin,.79+h,.51),v(x-margin*.80,.80+h+.095,.51),v(x+margin*.55,.80+h+.095,.51),v(x+margin,.79+h,.51)]
  s.b.path(pts,.008,CU,'enamel',6)
 s.stand_here(0,1.41,'order')
anchor=(-154.3510814678582,-337.88729498302234);a=(-146.59945014700668,-303.0049540391905);length=math.dist(a,anchor)
u=((a[0]-anchor[0])/length,(a[1]-anchor[1])/length);n=(-u[1],u[0]);yaw=math.atan2(n[0],n[1])
inventory=[];kits={};atlas()
for key,t,width,make in [('Tea',15.45,4.25,tea),('Paper',21.55,4.05,wrap),('Collect',30.72,5.60,collection)]:
 b=Builder(stage,key,(0,0,0));s=Shop(b,0,0);make(s,width)
 model=b.write();model['colliders']=s.hit;kits[key]=model
 x,z=anchor[0]+u[0]*t,anchor[1]+u[1]*t
 item={'id':'C_B1_GIFT_'+key.upper(),'model':key,'t':t,'w':width,'p':[x,-5.35,z],'yaw':yaw,'activities':s.roles,'wing':'C','floor':'B1','stand':[x+1.8*n[0],-5.35,z+1.8*n[1]]}
 inventory.append(item)
 if key=='Paper':
  # Position the discovery pin on the visitor floor and direct the gaze at the ribbon samples.
  target=[round(x-.57*u[0]+.33*n[0],3),-3.830,round(z-.57*u[1]+.33*n[1],3)]
  stop=dict(id=item['id'],wing='C',floor='B1',stand=[round(i,3) for i in item['stand']],look=target)
  Path(__file__).with_name('gift-stop.json').write_text(json.dumps(stop,separators=(',',':'))+'\n')
(stage/'gifts.json').write_text(json.dumps({'sites':inventory,'kits':kits},indent=1))
