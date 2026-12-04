"""Editorial covers, counter menus and shop illustrations for the v42 public workshops."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import math,sys
S=2;W,H=512,320
cards=[
 ('FIBRE','紙のおくゆき','PAPER / JOURNAL',('354e59','ede5d2','d08c62'),'paper'),
 ('WRAP','包む手しごと','WRAPPING STUDIO',('97604f','f1deb7','5d7d6d'),'paper'),
 ('ALMANAC','週末の小さな庭','THE FIELD JOURNAL',('456557','e8e4c5','dbaa70'),'plant'),
 ('BAKE','季節の焼き菓子','PASTRY COLLECTION',('9c6760','f0dfc2','d49c60'),'cake'),
 ('HARVEST','今朝の収穫','FRUIT & PRESERVES',('386759','efdcb0','e5a553'),'fruit'),
 ('SECONDS','秒を刻む機構','THE ESCAPEMENT',('365257','e2dfc5','c5a66e'),'clock'),
 ('BOTANY','香りを育てる','HERB NURSERY',('4c6c51','efebcd','caa375'),'plant'),
 ('TERRACE','庭の喫茶室','TEA  520   /   CAKE  440',('326357','eee3c7','d5a572'),'tea'),
 ('SHAPES','うつわと手ざわり','CERAMICS & TEXTILE',('b26f54','eee2c9','5d7771'),'pot'),
 ('BOUND','版と余白','SMALL PRESS EDITION',('525e74','e9dcc3','c59179'),'paper'),
 ('TRAIL','森と街のフィールドノート','FIELD NOTES',('5b6e5b','e8ddc0','b7a079'),'plant'),
 ('LEAVES','茶葉のテイスティング','SENCHA   /   HOUJICHA',('6c6452','f3e3c4','879b6c'),'tea')]
font='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
serif='/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf'
def edition(i,card):
 en,ja,tag,colors,style=card
 col,paper,acc=['#'+v for v in colors];im=Image.new('RGB',(W*S,H*S),paper);d=ImageDraw.Draw(im)
 def coords(q):return [int(v*S) for v in q]
 def ell(b,c,outline=None,width=1): d.ellipse(coords(b),fill=c,outline=outline,width=int(width*S))
 def poly(pts,c): d.polygon([(x*S,y*S) for x,y in pts],fill=c)
 def line(pts,c,width=2):d.line([(x*S,y*S) for x,y in pts],fill=c,width=int(width*S))
 def label(x,y,t,sz,c,f=font):d.text((x*S,y*S),t,font=ImageFont.truetype(f,sz*S),fill=c,stroke_width=0)
 d.rectangle(coords((0,0,13,H)),fill=col);line([(31,31),(477,31)],col,1)
 label(33,42,'FIND YOURSELF   /   MARKET EDITIONS',13,col)
 label(31,69,en,int(49 if len(en)<7 else 40),col,serif)
 label(34,143,ja,22,col)
 label(34,251,tag,13,col)
 line([(32,242),(478,242)],col,1);label(399,268,f'NO.  {i+1:02}',15,col)
 if style=='pot':
  for j,(x,y,r,h) in enumerate(((335,215,25,64),(394,216,30,91),(452,214,21,49))):
   poly([(x-r*.65,y),(x-r,y-h*.55),(x-r*.72,y-h*.8),(x-r*.4,y-h),(x+r*.4,y-h),(x+r*.72,y-h*.8),(x+r,y-h*.55),(x+r*.65,y)],col if j%2 else acc)
   ell((x-r*.40,y-h-2,x+r*.40,y-h+2),paper)
 elif style in ('fruit','cake'):
  for j in range(7):
   x=318+(j%3)*50+(j//3)*11;y=125+(j//3)*34;r=18+(j%3)*2
   if style=='fruit':
    ell((x-r,y-r,x+r,y+r),acc,col,2);line([(x,y-r+2),(x+5,y-r-9)],col,3)
    poly([(x+4,y-r-6),(x+12,y-r-14),(x+18,y-r-14),(x+11,y-r-6)],col)
   else:
    poly([(x-r,y),(x,y-r),(x+r,y),(x+r,y+14),(x-r,y+14)],acc);line([(x-r,y+5),(x+r,y+5)],paper,3);ell((x-4,y-r-3,x+4,y-r+3),col)
 elif style=='clock':
  for j,(x,y,r) in enumerate([(387,153,57),(339,194,29),(445,188,27)]):
   ell((x-r,y-r,x+r,y+r),None,col,5)
   for k in range(12):
    a=math.tau*k/12;line([(x+math.sin(a)*r*.79,y+math.cos(a)*r*.79),(x+math.sin(a)*r*1.02,y+math.cos(a)*r*1.02)],acc,4)
   if j==0:line([(x+15,y-30),(x,y),(x+36,y+15)],col,4)
 elif style=='plant':
  for j in range(3):
   x=330+j*48;y=219;dx=(-1)**j
   line([(x,y),(x+dx*13,y-107-j*6)],col,3)
   for k in range(5):
    a=x+dx*k*2.5;b=y-k*17-16;hand=(-1)**k
    poly([(a,b),(a+hand*14,b-1),(a+hand*28,b-23),(a+hand*12,b-21)],col if k%2 else acc)
 elif style=='tea':
  ell((311,196,448,220),acc);ell((404,134,462,181),None,col,8)
  poly([(318,127),(435,127),(419,192),(404,201),(348,201),(334,193)],col)
  ell((318,118,435,138),paper,col,3);ell((327,124,426,133),acc)
  for j in range(2):line([(350+j*29,109),(345+j*29,95),(354+j*29,77)],col,2)
 else:
  for j in range(3):
   x=299+j*44;y=152+j*13
   poly([(x,y),(x+58,y-30),(x+76,y+25),(x+17,y+62)],acc if j%2 else col)
   for k in range(4):line([(x+12+k*7,y+2-k*3),(x+20+k*7,y+34-k*3)],paper,2)
 return im.resize((W,H),Image.Resampling.LANCZOS)
sheet=Image.new('RGB',(W*4,H*3))
for i,card in enumerate(cards):sheet.paste(edition(i,card),(W*(i%4),H*(i//4)))
sheet.save(Path(sys.argv[1])/'prints.png')

# Editions are printed into the same boards year-round, independently of shop branding.
spring=('e6888a','344e54','c97987'); summer=('366b70','ffecbd','dd9c49')
autumn=('864533','f0dfbf','9b873e'); winter=('3a5266','e2ecdf','7995a3')
season_names=['春','夏','秋','冬']; titles=[
 [('KILN','陶の小径','pot'),('WEAVE','夏の織り市','paper'),('FORM','うつわの秋市','pot'),('BOUND','冬の手製本市','paper')],
 [('BLOOM','いちごの焼き菓子','cake'),('PRESS','夏みかんの果汁','fruit'),('PEAR','洋梨の収穫','fruit'),('BAKE','林檎とシナモン','cake')],
 [('BLOOM','花時計の仕組み','clock'),('SUN','夏の日の長さ','clock'),('HOURS','秋の夜長','clock'),('ORBIT','星を刻む時計','clock')]]
colors=[('885462','f8e9d4','e59e91'),summer,autumn,winter]
seasonal=Image.new('RGB',(4*W,3*H))
for i,row in enumerate(titles):
 for j,(en,ja,art) in enumerate(row):
  card=(en,ja,'SEASONAL EDITION   /   '+['SPRING','SUMMER','AUTUMN','WINTER'][j],colors[j],art)
  seasonal.paste(edition(i*4+j,card),(j*W,i*H))
seasonal.save(Path(sys.argv[1])/'seasons.png')
