"""Original illustrated book jackets. Paint all art at publishing aspect ratio."""
import math, random, sys
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
S=192;H=256
titles=['花の採集帳','雲を渡る','珈琲と朝','草木のかたち','夜明けの波','小さな旅','器をめぐる','街の灯り','窓辺の音','読書散歩','昼の月','海辺の手紙','都市の歩幅','木漏れ日','香りの記憶','陶土の色']
cols=[('#ede2cb','#31494a','#a35c43'),('#b7c7be','#3f4c68','#c08d59'),('#d1ac91','#513b47','#f1d3ac'),('#ddddbf','#425940','#bf9761'),('#253c52','#d1c9a8','#d5997d'),('#e2d9bf','#52573d','#917357'),('#bbd5c9','#49646b','#ad645b'),('#dfb78f','#514545','#b8654a')]
js='/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc'
if not Path(js).exists():js='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
f=ImageFont.truetype(js,23,index=0)
fm=ImageFont.truetype(js,10,index=0)
small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',9)
def build(path):
 sheet=Image.new('RGB',(4*S,4*H))
 for k,title in enumerate(titles):
  rng=random.Random(45113+k); bg,ink,ac=cols[k%8]; im=Image.new('RGB',(S,H),bg);d=ImageDraw.Draw(im)
  c=k%8
  if c in (0,3):
   for j in range(8):
    x=rng.randint(24,166);y=rng.randint(59,157);d.line((83,204,x,y),fill=ink,width=2)
    for m in range(5):
     a=m*math.tau/5;cx=x+8*math.cos(a);cy=y+8*math.sin(a);d.ellipse((cx-4,cy-7,cx+4,cy+7),fill=ac if j%3 else ink)
    d.ellipse((x-3,y-3,x+3,y+3),fill=ink)
  elif c in (1,4):
   d.ellipse((93,49,139,95),fill=ac)
   for j in range(13):
    pts=[(x,99+j*7+14*math.sin(x/36+j*.23)+4*math.sin(x/11+j*.41)) for x in range(-2,199,3)]
    if j%3==0:d.polygon(pts+[(198,240),(-2,240)],fill=ink)
    else:d.line(pts,fill=ac if j%4 else bg,width=2)
  elif c in (2,6):
   for j in range(3):
    x=36+j*53;y=155-j*13;sc=1-j*.14
    d.polygon([(x+sc*u,y+sc*v) for u,v in [(-9,-26),(-7,-15),(-23,0),(-14,28),(13,28),(21,-2),(6,-15),(9,-26)]],fill=ink if j!=1 else ac)
    for i in range(4):d.line((x-13,y+i*3,x+14,y+i*3),fill=bg,width=1)
  elif c==5:
   for j in range(6):
    xx=8+j*33; yy=110+rng.randrange(32)
    d.polygon([(xx-14,yy),(xx+15,yy-37),(xx+43,yy),(xx+44,195),(xx-14,195)],fill=ink if j%2 else ac)
    for t in range(3):d.rectangle((xx+2+t*10,yy+9,xx+5+t*10,yy+15),fill=bg)
  else:
   for j in range(14):
    x=-3+j*15;yy=rng.randrange(70,150);d.rectangle((x,yy,x+17,200),fill=ac if j%4 else ink)
    for v in range(yy+8,192,10):
     if rng.random()<.7:d.rectangle((x+4,v,x+8,v+4),fill=bg)
  d.rectangle((0,0,S-1,47),fill=bg);d.text((12,11),title,font=f,fill=ink)
  d.line((11,45,S-12,45),fill=ink,width=1)
  d.rectangle((0,215,S-1,255),fill=ink);d.text((12,220),'月灯出版    '+str(k+1).zfill(2),font=fm,fill=bg);d.text((12,237),'MALL EDITIONS  /  PAPER SERIES',font=small,fill=bg)
  sheet.paste(im,(k%4*S,k//4*H))
 sheet.save(path)
if __name__=='__main__':build(Path(sys.argv[1]))
