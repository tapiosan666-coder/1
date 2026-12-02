"""Original illuminated identity, market illustrations and route signage for the basement arcade."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import math,random,sys
ROOT=Path(__file__).resolve().parents[4]
OUT=ROOT/'assets/v40/density/basement'
OUT.mkdir(exist_ok=True,parents=True)
W,H=1024,320
atlas=Image.new('RGB',(W*2,H*6))
sans='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
bold='/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc'
serif='/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf'
def typ(s,sz,k='r'):return ImageFont.truetype({'r':sans,'b':bold,'s':serif}[k],sz,index=0)
def put(d,pos,s,sz,col,k='r',an=None):d.text(pos,s,font=typ(s,sz,k),fill=col,anchor=an)
def circle(d,x,y,r,c):d.ellipse((x-r,y-r,x+r,y+r),fill=c)
def leaves(d,x,y,size,a,color):
 u=(math.cos(a),math.sin(a));v=(-u[1],u[0]);pts=[]
 for t,w in [(0,0),(.25,.17),(.55,.22),(.82,.14),(1,0),(.77,-.16),(.46,-.2),(.18,-.12)]:pts.append((x+size*(u[0]*t+v[0]*w),y+size*(u[1]*t+v[1]*w)))
 d.polygon(pts,fill=color);d.line((x,y,x+size*u[0],y+size*u[1]),fill='#97a886',width=2)
def orange(d,x,y,r,cut=False):
 circle(d,x+2,y+3,r,'#cb6f2c');circle(d,x,y,r,'#eb9640')
 if cut:
  circle(d,x,y,r*.92,'#fff3be');circle(d,x,y,r*.84,'#f4ac49')
  for i in range(10):
   a=i*math.tau/10+.12;d.line((x,y,x+r*.84*math.cos(a),y+r*.84*math.sin(a)),fill='#ffedac',width=4)
   for j in range(2,7):
    b=a+j*.084;d.line((x+r*.25*math.cos(b),y+r*.25*math.sin(b),x+r*.7*math.cos(b+.02),y+r*.7*math.sin(b+.02)),fill='#ffc66c',width=2)
  circle(d,x,y,6,'#fff1be')
 else:
  rr=random.Random(int(x*y));leaves(d,x-5,y-r+8,r*.85,-.45,'#547a53')
  for i in range(int(r**2/14)):
   dx,dy=rr.uniform(-r,r),rr.uniform(-r,r)
   if dx*dx+dy*dy<(r-3)**2:circle(d,x+dx,y+dy,rr.uniform(.4,1.5),'#daa040' if dx<0 else '#d17c33')
def drawing(d,kind):
 if kind=='fruit':
  for x,y,l,a in [(791,291,162,-1.7),(844,190,143,-.87),(786,164,86,-1.93),(886,115,120,-.22),(971,126,86,-1.3)]:leaves(d,x,y,l,a,'#386648')
  orange(d,900,162,98);orange(d,792,230,85,True);orange(d,1011,280,88,True)
 elif kind=='basket':
  d.polygon([(724,125),(966,125),(931,251),(757,251)],fill='#bd7c45')
  for i in range(11):d.line((742+i*20,131,769+i*15,241),fill='#dfad74',width=6)
  for j in range(5):d.line((735+3*j,149+j*19,955-4*j,149+j*19),fill='#9a643c',width=3)
  d.arc((786,61,909,176),180,360,fill='#bd7c45',width=12)
  for x,y in [(784,128),(829,135),(887,128)]:orange(d,x,y,26)
 elif kind=='parcel':
  for x,y,s in [(800,90,70),(864,168,103),(747,203,63)]:
   d.polygon([(x,y),(x+s*.85,y-s*.4),(x+s*1.67,y),(x+s*.84,y+s*.42)],fill='#e5ba84')
   d.polygon([(x,y),(x+s*.84,y+s*.42),(x+s*.84,y+s*1.26),(x,y+s*.83)],fill='#cd9068')
   d.polygon([(x+s*.84,y+s*.42),(x+s*1.67,y),(x+s*1.67,y+s*.82),(x+s*.84,y+s*1.26)],fill='#a8684d')
   d.line((x+s*.37,y-s*.17,x+s*1.2,y+s*.23,x+s*1.2,y+s*.58),fill='#ffe2ab',width=7)
 elif kind=='grain':
  for j in range(7):
   x=745+40*j;h=45+(j*31)%120;d.line((x,318,x-40,h),fill='#64754b',width=4)
   for i in range(7):
    a=x-40+2*i;y=h+i*13;d.ellipse((a-16,y-10,a,y+13),fill='#c99b51');d.ellipse((a,y-14,a+15,y+10),fill='#deb368')
def card(i,eyebrow,jp,en,sub,bg,ink,accent,art=None):
 im=Image.new('RGB',(W,H),bg);d=ImageDraw.Draw(im)
 d.rectangle((0,0,13,H),fill=accent);d.line((35,60,690,60),fill=accent,width=2)
 put(d,(39,14),eyebrow,22,ink,'b');put(d,(41,81),jp,57,ink,'b')
 put(d,(42,172),en,32,ink,'s');put(d,(44,246),sub,21,ink)
 if art:drawing(d,art)
 else:
  for j in range(5):d.arc((755+j*15,36+j*15,1001-j*15,282-j*15),185,350,fill=accent,width=5)
 atlas.paste(im,((i%2)*W,(i//2)*H))
card(0,'B館　地下1階   /   MARKET WALK','地下市場通り','Market Concourse','食品市場　・　大型商品受取','#163e3b','#f5efd6','#b3a275','basket')
card(1,'WEST HALL    /    FRESH FOOD','地下食品市場','NEMORA TOKYO','青果　鮮魚　惣菜　　FOOD MARKET','#f5e8c8','#1b4840','#b8843e','fruit')
card(2,'EAST HALL    /    COLLECTION','大型商品受取','ARVESS TOKYO','注文品受取　・　サービスカウンター','#19354d','#f6ecd5','#e1b17f','parcel')
card(3,'MARKET EDITION    /    PRODUCE','柑橘のある食卓','Citrus Season','食品市場から、旬のひとしな。','#f6eacb','#24543c','#d18641','fruit')
card(4,'MARKET EDITION    /    LOCAL GRAIN','麦と暮らす','Grain & Table','地下食品市場　季節の食材案内','#d9dec9','#364b37','#b08743','grain')
card(5,'B1    /    CUSTOMER SERVICES','お受け取り窓口','Order Collection','ご注文番号と控えをご用意ください','#e9e4d9','#253c4a','#98714f','parcel')
card(6,'NEMORA    /    FRESH DEPARTMENT','青果と惣菜','Produce & Delicatessen','本日のおすすめ　　地下食品市場','#354e3a','#f7eedb','#d9a262','basket')
card(7,'MARKET WALK    /    WEST','食品市場','Fresh Food Market','緑のラインに沿ってお進みください','#1e4d42','#fff5d9','#c3af73','fruit')
card(8,'MARKET WALK    /    EAST','商品受取','Order Collection','青のラインに沿ってお進みください','#223d58','#fff5de','#d7ad7f','parcel')
card(9,'MALL ACCESS    /    B1','館内へ','Lift & Stairs','昇降口まで　　Access lobby','#32453e','#f7e8c8','#baa776')
card(10,'CONCOURSE    /    DESTINATIONS','食品市場   ・   商品受取','Market  /  Collection','緑は食品市場　　青は商品受取へ','#1e3e41','#f7ebcd','#c9a16b')
card(11,'NEMORA    /    SEASONAL DISPLAY','産地だより','Market Journal','旬の作物と食卓をつなぐ展示','#e8d7ac','#334836','#7f975e','grain')
atlas.save(OUT/'market-editions.png',optimize=True)
