"""Original civic floor mosaics and exhibition standards. Motifs are stone
cutting templates, never directional instructions."""
import math, json, random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageChops
import numpy as np
ROOT=Path(__file__).resolve().parents[2]
master=Image.open(ROOT/'authoring/v37/art/original-campaign.png').convert('RGB')
pal={'A':('#d9d4c7','#5d7171','#ae8859','#e6ddc8'),
     'B':('#c9bda7','#557369','#ad725c','#e9e0cc'),
     'C':('#bfac90','#7d8267','#925f4f','#dfd2b5')}
labels={'A':['THE CITY EDIT','FORM & LIGHT','STUDIO WALK'],'B':['GARDEN HOURS','THE SEASONAL EDIT','MARKET HALL'],'C':['OPEN AIR','COURTYARD WALK','WEEKEND MARKET']}
def font(n,b=False):
 return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/'+('DejaVuSansCondensed-Bold' if b else 'DejaVuSerif')+'.ttf',n)
out=ROOT/'assets/v37/courts';out.mkdir(exist_ok=True)
for i,r in enumerate(json.load(open(ROOT/'source/v36/public-courts.json'))):
 wing=r['wing'];district=int(r['district'])-1; floor=r['floor']; key=r['zone'];bg,ink,brass,cream=pal[wing]
 img=Image.new('RGB',(640,640),bg);d=ImageDraw.Draw(img)
 if wing=='A':
  for size in [124,133,182,192,247]:
   d.polygon([(320,320-size),(320+1.02*size,320),(320,320+size),(320-1.02*size,320)],outline=brass if size%2 else ink,width=3 if size%2 else 8)
  for p in range(-4,5):
   d.line((p*84,0,p*84+640,640),fill=cream,width=1)
 elif wing=='B':
  for rad in [173,183,221,230,268]:
   d.ellipse((320-rad,320-rad,320+rad,320+rad),outline=brass if rad%2 else ink,width=3 if rad%2 else 9)
  for a in range(0,360,30):
   q=math.radians(a); p=lambda r,angle:(320+r*math.cos(angle),320+r*math.sin(angle))
   d.polygon([p(176,q-.05),p(243,q+.09),p(206,q+.01)],fill=ink)
 else:
  for y in range(0,641,40):
   d.line((0,y,640,y),fill=cream,width=2)
   for x in range((y//40%2)*40,641,80):d.line((x,y,x,y+40),fill=cream,width=2)
  for k in range(5):
   left=56+k*13; right=584-k*13
   d.rounded_rectangle((left,left,right,right),radius=42,outline=[ink,brass,cream][k%3],width=7 if k%2==0 else 4)
 d.rounded_rectangle((215,251,425,391),radius=40,fill=bg,outline=brass,width=4)
 d.text((320,309),wing+' / '+floor,font=font(42,True),fill=ink,anchor='mm')
 d.text((320,352),('GALLERY' if wing=='A' else 'COURT' if wing=='B' else 'PROMENADE'),font=font(16,True),fill=ink,anchor='mm')
 raw=np.asarray(img).astype(float);rng=np.random.default_rng(i);noise=rng.normal(0,3,(640,640,1))
 Image.fromarray(np.uint8(np.clip(raw+noise,0,255))).save(out/(key+'-stone.webp'),quality=84)
 if not r['canopy']:continue
 k=({'A':[0,7,15],'B':[4,6,13],'C':[9,12,5]}[wing])[district%3]
 w,h=master.size; photo=master.crop(((k%4)*w//4+4,(k//4)*h//4+4,(k%4+1)*w//4-4,(k//4+1)*h//4-4))
 poster=Image.new('RGB',(384,640),ink);poster.paste(ImageOps.fit(photo,(384,384)),(0,0));d=ImageDraw.Draw(poster)
 d.text((24,410),wing+' / '+floor,font=font(17,True),fill=cream)
 words=labels[wing][district%3].split()
 for j,word in enumerate(words):d.text((24,450+45*j),word,font=font(40),fill=cream)
 d.line((24,604,360,604),fill=brass,width=2)
 poster.save(out/(key+'-standard.webp'),quality=89)
