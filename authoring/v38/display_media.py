"""Original arcade screen art, counters' menu cards, and device demonstration interfaces."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from math import sin,cos,pi
from random import Random
p=Path(__file__).resolve().parents[2]/'assets/v38/surfaces';u=384
def font(size,bold=True):
 return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/'+('DejaVuSansCondensed-Bold' if bold else 'DejaVuSerif')+'.ttf',size)
for media in ['arcade','service','device']:
 page=Image.new('RGB',(u*4,u*4))
 for i in range(16):
  rng=Random(8441+i);t=Image.new('RGB',(u,u));d=ImageDraw.Draw(t)
  if media=='arcade':
   theme=i%3;sw=[('#101634','#804eb9','#00e6da'),('#171d32','#dc8a49','#fbdba8'),('#211834','#e05a9a','#65ecd7')][theme]
   for y in range(u):
    k=y/u;b=[int((1-k)*int(sw[0][1+j:3+j],16)+k*int(sw[1][1+j:3+j],16)) for j in [0,2,4]];d.line((0,y,u,y),fill=tuple(b))
   if theme==0:
    for j in range(94):
     x,y=rng.randrange(u),rng.randrange(352);d.ellipse((x,y,x+1+(j%3),y+1+(j%3)),fill='#e9e6ff')
    for j in range(12):
     x,y=rng.randrange(30,355),rng.randrange(100,245);d.polygon([(x,y),(x-12,y-4),(x-7,y+5),(x,y+9),(x+9,y+4),(x+12,y-5)],fill='#fa766b')
    d.polygon([(175,260),(149,320),(173,310),(179,322),(184,308),(207,314)],fill=sw[2]);d.ellipse((164,222,219,277),outline='#fdca69',width=3)
   elif theme==1:
    d.ellipse((138,71,243,177),fill='#ff923f')
    for j in range(21):
     x=j*20-5;h=rng.randrange(13,84);d.rectangle((x,165-h,x+15,170),fill='#39375d')
    d.polygon([(173,154),(206,154),(428,384),(-26,384)],fill='#262e46')
    for j in range(8):
     y=156+j*j*4;d.line((180-j*j*3.1,y,207+j*j*3.4,y),fill='#c27e88',width=2)
    x=136+(i%3)*20;d.polygon([(x,290),(x+13,245),(x+63,245),(x+84,290),(x+75,312),(x+4,312)],fill='#13a0ac');d.rectangle((x+8,284,x+28,292),fill='#ff7462')
   else:
    for j in range(4):
     x=37+j*90;d.line((x,80,x,355),fill='#886992',width=2)
     for k in range(4):
      yy=92+k*64+(j*13+i*5)%26
      d.polygon([(x,yy-9),(x-19,yy+9),(x-10,yy+9),(x-10,yy+18),(x+9,yy+18),(x+9,yy+9),(x+18,yy+9)],fill=sw[2] if (k+j)%2 else '#f390cd')
   d.rectangle((0,0,u,45),fill='#151d32');d.text((12,8),['ORBIT COURIER','DUSK RALLY','PULSE PARADE'][theme],font=font(24),fill='#f5f3e5')
   d.text((15,348),'1P   '+str(12250+i*315)+'                 STAGE  0'+str(1+i%5),font=font(16),fill='#feefd3')
  elif media=='service':
   d.rectangle((0,0,u,u),fill=['#f2dfbf','#f3e9cf','#eadac6'][i%3]);d.rectangle((9,9,u-9,u-9),outline='#765332',width=2)
   d.text((29,26),['COFFEE BAR','BAKE & BREW','TERRACE CAFE'][i%3],font=font(37,False),fill='#482c22');d.line((30,85,348,85),fill='#ad6f3c',width=2)
   for j,(name,price) in enumerate([('House blend','450'),('Cafe latte','520'),('Citrus soda','480'),('Slice of the day','620')]):
    y=116+j*49;d.text((29,y),name,font=font(21,False),fill='#412d21');d.text((291,y),price,font=font(22),fill='#72412c')
   d.rectangle((30,319,354,351),fill='#4d5946');d.text((42,326),'ORDER HERE       /       TAKE AWAY',font=font(15),fill='#fff4e0')
  else:
   for y in range(u):
    for x in range(0,u,4):
     t0=sin(x*.012+y*.01+i*.55);t1=sin(y*.025-x*.009+i);d.line((x,y,x+3,y),fill=(int(77+45*t0),int(117+70*t1),int(149+58*sin(t0-t1))))
   d.text((23,34),'09:41',font=font(60,False),fill='white')
   d.text((28,115),'SOUND LAB' if i%2 else 'STUDIO DISPLAY',font=font(19),fill='#e7faf9')
   for j in range(10):d.rounded_rectangle((27+33*j,309-(j*23+i*11)%85,44+j*33,311),5,fill='#e8e8d8')
  page.paste(t,((i%4)*u,(i//4)*u))
 page.save(p/(media+'-editions.jpg'),quality=90)
