"""Millwork for real service functions. Local X spans the counter; customers stand at +Z."""
from merchandise import *
from refit_cases import species
import struct,json
TRADES={
 'apparel':('fitting','スタイリング・採寸','blouse','jacket','scarf','bag'),'shoes':('fitting','試し履き','trainer','boot','sandal','bag'),
 'sports':('fitting','フィッティング','trainer','helmet','rucksack','bottle'),'beauty':('vanity','タッチアップ','brushes','lipstick','compact','perfume'),
 'optics':('vanity','フレーム調整','glasses','mirror','glasses','folder'),'accessories':('vanity','試着・サイズ相談','watch','bangles','necklace','watch'),
 'pharmacy':('vanity','ケア相談','care','cream','balm','folder'),'cafe':('kitchen','ハンドドリップ・受取','espresso','grinder','cups','cake'),
 'food':('kitchen','試食カウンター','bento','fish','baguettes','citrus'),'restaurant':('kitchen','料理受取','ramen','bento','curry','sushi'),
 'electronics':('demo','機器の体験・相談','speaker','laptop','headphones','camera'),'mobile':('demo','スマートフォン体験','phone','tablet','headphones','phone'),
 'music':('listen','試聴ブース','turntable','headphones','records','guitar'),'arcade':('demo','プレイ案内','joystick','arcade','gamepad','stereo'),
 'cinema':('listen','上映プログラム','poster','popcorn','camera','stereo'),'book':('library','見本誌・選書','openbook','hardbacks','folio','openbook'),
 'stationery':('library','試し書き','pencils','ink','notebooks','pencils'),'gallery':('library','作品資料室','sculpture','folio','openbook','poster'),
 'home':('workshop','テーブルコーディネート','tea','carafe','bowls','pan'),'furniture':('workshop','生地・仕上げ相談','lamp','swatches','fabric','vase'),
 'garden':('workshop','植え替え相談','fern','herbs','sprayer','vase'),'toy':('demo','プレイテーブル','train','robot','hoops','train'),
 'service':('library','手続き・ご相談','terminal','folder','tablet','brochures')}
class Station(Goods):
 def __init__(self,category,edition):
  super().__init__(category,edition);self.parts=[];self.products=[]
 def solid(self,x,y,z,w,h,d,color,mat=MATT,rad=.012):
  self.roundbox(x,y,z,w,h,d,rad,color,mat);self.parts.append([x,y,z,w,h,d])
 def item(self,kind,x,y,z,max_width,max_height,max_depth,spin=0,cap=1.3,variant=None):
  v=self.v if variant is None else variant;data,lo,hi=species(self.cat,kind,v);delta=hi-lo;c,s=math.cos(spin),math.sin(spin)
  width=abs(c)*delta[0]+abs(s)*delta[2];depth=abs(c)*delta[2]+abs(s)*delta[0];scale=min(cap,max_width/max(.001,width),max_height/max(.001,delta[1]),max_depth/max(.001,depth))
  tr=np.array([[c,0,-s],[0,1,0],[s,0,c]],dtype='f')
  for mat,arr in data.items():
   out=arr.copy();out['p']=(out['p']-np.array([(lo[0]+hi[0])*.5,lo[1],(lo[2]+hi[2])*.5]))@tr*scale+[x,y,z];out['n']=out['n']@tr;self.data[mat].extend(out.tobytes())
  self.products.append(kind)
 def cardholder(self,x,y,z,w,h):
  self.roundbox(x,y+.007,z,w*.94,.014,.075,.005,OAK)
  self.roundbox(x,y+h*.5+.009,z,w,h,.019,.006,self.dark);self.panel(x,y+h*.5+.009,z+.010,w*.93,h*.90)
 def corpus(self,x,z,w,h,d):
  self.solid(x,.048,z,w-.10,.096,d-.06,self.dark)
  self.solid(x,.093+(h-.137)/2,z,w-.054,h-.137,d-.038,OAK,VENEER)
  for i in range(9):
   xx=x+((i+.5)/9-.5)*(w-.11);self.box(xx,h*.51,z+d*.5-.020,.018,h-.23,.015,self.accent if i in (3,4) else self.light)
  self.solid(x,h-.024,z,w,.048,d,self.light)
 def standing_desk(self,x,z,w,h,d):
  self.solid(x,h-.027,z,w,.054,d,OAK,VENEER)
  for side in [-1,1]:
   for dep in [-1,1]:
    self.solid(x+side*(w*.5-.059),(h-.054)/2,z+dep*(d*.5-.052),.034,h-.054,.034,self.dark,METAL,.003)
 def mirror(self,x,h,w,z):
  self.solid(x,h*.5,z,w,h,.036,self.dark)
  self.roundbox(x,h*.58,z+.022,w*.90,h*.71,.014,.005,'#b3c8c5',METAL)
  for sign in [-1,1]:self.box(x+sign*w*.47,h*.54,z+.026,.009,h*.86,.005,WHITE,LAMP)
  self.panel(x,h*.11,z+.021,w*.76,h*.136)
 def build_floor(self):
  mode,title,*items=TRADES[self.cat];v=self.v
  if mode=='fitting':
   self.solid(-.32,.05,0,.95,.10,.45,self.dark)
   self.solid(-.32,.226,0,1.06,.252,.43,OAK,VENEER)
   self.solid(-.32,.411,0,1.09,.126,.48,self.accent,rad=.04)
   for j in range(8):self.box(-.77+j*.131,.467,.017,.004,.007,.426,self.light)
   self.mirror(.65,1.58,.38,-.15);self.standing_desk(.425,.017,.40,.49,.47)
   self.item(items[(v+1)%len(items)] if self.cat!='apparel' else 'bag',.426,.491,.012,.35,.39,.36,-.10)
   self.cardholder(-.58,.475,-.121,.268,.134)
  elif mode=='vanity':
   self.corpus(.04,.017,1.59,.814,.49);self.mirror(-.48,1.53,.51,-.244)
   for j in range(3):self.item(items[(v+j)%4],-.36+j*.40,.816,.022,.342,.38,.291,.055*j)
   self.cardholder(.64,.815,-.117,.273,.184)
  elif mode=='kitchen':
   self.corpus(0,.016,1.75,.866,.565)
   # Stainless drainboard and low back rail, with a cantilever heat lamp over prepared food.
   self.solid(-.02,1.006,-.237,1.64,.237,.050,SILVER,METAL)
   for j in range(8):self.box(-.690+j*.044,.869,.013,.011,.004,.249,self.dark)
   if self.cat=='cafe':
    self.item('espresso',-.425,.870,.001,.70,.515,.409);self.item('grinder',.030,.870,-.053,.255,.456,.292)
    self.item('cups',.395,.870,.045,.355,.250,.278);self.cardholder(.695,.870,-.045,.18,.177)
   else:
    for x in [-.753,.753]:self.solid(x,1.145,-.152,.031,.56,.031,BRASS,METAL,.004)
    self.solid(0,1.44,-.079,1.56,.074,.194,self.dark);self.box(0,1.399,-.072,1.45,.009,.106,WHITE,LAMP)
    for j in range(4):self.item(items[(j+v)%4],-.61+j*.399,.869,.026,.363,.325,.355)
  elif mode in ['demo','listen']:
   self.standing_desk(0,-.012,1.73,.824,.55)
   if self.cat=='cinema':
    self.solid(-.52,.808,-.171,.64,1.52,.078,self.dark);self.panel(-.52,.974,-.130,.567,.899)
    self.item('popcorn',.20,.827,.024,.35,.41,.31)
   else:
    self.solid(.54,1.122,-.170,.54,.54,.057,self.dark)
    self.panel(.54,1.126,-.138,.486,.421)
    self.item(items[v%3],-.505,.825,.008,.58,.495,.40,spin=.11,cap=1.55)
    self.item(items[(v+1)%4],.015,.825,.008,.325,.324,.355,-.08)
    self.item(items[(v+2)%4],.516,.825,.044,.36,.264,.25)
   self.box(0,.78,.246,1.56,.008,.010,WHITE,LAMP)
  elif mode=='library':
   self.corpus(-.61,0,.474,.905,.53)
   self.standing_desk(.235,-.008,1.20,.716,.548)
   self.item(items[(v+1)%4],-.60,.907,-.032,.399,.333,.316)
   self.item(items[0],.243,.719,.040,.52,.36,.34,spin=-.19)
   self.cardholder(.667,.719,-.131,.237,.25)
   self.path([(-.753,.907,-.188),(-.753,1.46,-.188),(-.60,1.49,-.188),(-.269,1.41,-.11)],.009,BRASS,METAL)
   self.roundbox(-.221,1.405,-.110,.17,.05,.059,.010,self.dark);self.box(-.221,1.379,-.110,.16,.003,.043,WHITE,LAMP)
  else:
   self.standing_desk(0,-.015,1.72,.757,.554);self.solid(-.485,.45,-.03,.56,.46,.42,self.accent)
   self.solid(-.566,1.09,-.220,.54,.64,.034,OAK,VENEER);self.panel(-.566,1.153,-.201,.447,.383)
   for j in range(4):self.item(items[(v+j)%4],-.565+j*.367,.758,.008,.335,.48,.28,.055*(j-1))
 def build_small(self,checkout=False):
  # Compact consultation podium uses the same unscaled card/keypad layout throughout.
  top=0.0
  if not checkout:
   self.solid(0,.038,0,.46,.076,.34,self.dark);self.solid(0,.483,-.016,.255,.814,.223,OAK,VENEER)
   self.solid(0,.913,0,.49,.050,.39,self.light);top=.938
  width=.273 if checkout else .427
  self.item('terminal' if self.cat in ['service','cinema','arcade']else 'tablet',-.045,top+.002,.007,width*.46,.124,width*.51,spin=-.08)
  self.cardholder(width*.22,top+.003,-.017,width*.42,width*.47)
  self.roundbox(-width*.040,top+.006,width*.154,width*.34,.012,.032,.003,self.dark)
 def save_bin(self,path):
  with path.open('wb') as f:
   for i in range(5):b=self.data[i];f.write(struct.pack('<I',len(b)//36));f.write(b)
def build():
 tmp=Path(sys.argv[1]);tmp.mkdir(parents=True,exist_ok=True)
 rows=json.loads((ROOT/'source/v39retail/stations.json').read_text());cols={};recs={}
 for row in rows:
  cat=row['category'];v=row['edition'];kind=('podium' if row['kind']=='floor' and row['width']<.65 else row['kind']);key=f'{kind}-{cat}-{v}'
  if key not in cols:
   s=Station(cat,v)
   if kind=='floor':s.build_floor()
   else:s.build_small(kind=='checkout')
   s.save_bin(tmp/(key+'.bin'));cols[key]=s.parts;recs[key]=s.products
  row['program']=key
  row['title']=TRADES[cat][1] if kind=='floor' else ('商品案内・受取' if kind=='checkout' else '商品相談')
  row['base_width']=1.8 if kind=='floor' else (.50 if kind=='podium' else .28)
  row['base_depth']=.62 if kind=='floor' else (.40 if kind=='podium' else .16)
 place=ROOT/'source/v39retail'
 (place/'service-solids.json').write_text(json.dumps(cols,separators=(',',':')))
 (place/'service-programs.json').write_text(json.dumps(recs,separators=(',',':')))
 (place/'stations.json').write_text(json.dumps(rows,separators=(',',':'),ensure_ascii=False))
 print('Service workshops',len(cols),'placements',len(rows),flush=True)
if __name__=='__main__':build()
