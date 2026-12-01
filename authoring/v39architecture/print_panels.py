"""Original architectural print commission: twelve continuous city, woodland and harbour panoramas."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
import numpy as np, random,math
root=Path(__file__).resolve().parents[2];out=root/'assets/v39architecture';W,H=1056,352
color=lambda h:tuple(bytes.fromhex(h.lstrip('#')))
def mix(a,b,u):return tuple(round(x*(1-u)+y*u)for x,y in zip(a,b))
def smooth_line(points,n=8):
 coords=[]
 p=[points[0]]+points+[points[-1]]
 for k in range(1,len(p)-2):
  a,b,c,d=p[k-1:k+3]
  for j in range(n):
   t=j/n
   coords.append(tuple(.5*((2*b[i])+(-a[i]+c[i])*t+(2*a[i]-5*b[i]+4*c[i]-d[i])*t*t+(-a[i]+3*b[i]-3*c[i]+d[i])*t*t*t) for i in [0,1]))
 return coords+[points[-1]]
def leaf(draw,x,y,rad,ang,col):
 dx,dy=math.cos(ang),math.sin(ang);px,py=-dy,dx
 draw.polygon([(x,y),(x+dx*rad*.37+px*rad*.19,y+dy*rad*.37+py*rad*.19),(x+dx*rad,y+dy*rad),(x+dx*rad*.54-px*rad*.16,y+dy*rad*.54-py*rad*.16)],fill=col)
def branch(draw,rng,x,y,L,a,depth,ink,pale):
 tip=(x+math.cos(a)*L,y+math.sin(a)*L)
 bend=(x+math.cos(a+.13)*L*.47,y+math.sin(a+.13)*L*.47)
 draw.line(smooth_line([(x,y),bend,tip]),fill=ink,width=max(1,round(depth*1.05)))
 if depth>0:
  branch(draw,rng,*tip,L*rng.uniform(.61,.76),a+rng.uniform(-.34,.26),depth-1,ink,pale)
  side=rng.choice([-1,1]);branch(draw,rng,*bend,L*rng.uniform(.44,.72),a+side*rng.uniform(.36,.9),depth-1,ink,pale)
 if depth<3:
  for j in range(5):
   t=(j+.5)/5;leaf(draw,x+(tip[0]-x)*t,y+(tip[1]-y)*t,rng.uniform(4.7,9.2)*(1+.14*depth),a+(-1)**j*.66,pale if j%3 else ink)
def panel(wing,v):
 rng=random.Random(2037+wing*461+v*31)
 palettes=[['d0ddd8 f8ecd2 314e59 b35d41 a8bcb6','dbc8b0 efe0c3 4b5363 b57b55 a9a79e','b9c7d0 f7dab5 3d4555 c77b55 a0afb4','c6d6cd f3debd 46524d ac613e a7b3a2'],
 ['b8d3d1 efe4bd 315951 b67e45 86a79a','bbcad4 e9e6c6 344e62 a36c49 889ca3','e2c6af f2dfa6 635c49 b26443 b2ad89','b7c8bc ebddbd 405548 927647 93a38c'],
 ['a7cbd1 f4dbb3 31565c b55c3e 78a8ac','bacad3 f8dfbd 495470 c87745 9aadb9','c7d6bf f6e8c7 526449 b26d47 93ae96','bdcdd2 f0d8c0 36516b b95948 899ba5']]
 sky,paper,ink,clay,soft=map(color,palettes[wing][v].split())
 im=Image.new('RGB',(W,H));d=ImageDraw.Draw(im)
 for y in range(H): d.line((0,y,W,y),fill=mix(sky,paper,min(y/(H*.75),1)))
 sun=(W*(.24 if v%2 else .76),H*(.26 if wing!=1 else .23))
 rr=34 if wing==0 else 27
 d.ellipse([sun[0]-rr,sun[1]-rr,sun[0]+rr,sun[1]+rr],fill=mix(clay,paper,.48))
 for layer in range(3):
  yy=H*(.34+.085*layer);p=[(x,yy+15*math.cos(x*.006+v+layer*.8)+9*math.sin(x*.022+v*1.95)+rng.uniform(-4,4))for x in range(-30,W+50,19)]
  ridge=smooth_line(p);d.polygon(ridge+[(W+50,H),(-30,H)],fill=mix(paper,soft,.38+layer*.21))
  if layer:
   for i in range(7,LEN:=len(ridge),14):
    x,y=ridge[i];d.line((x,y+3,x-6,y+8),fill=mix(soft,paper,.37),width=1)
 if wing==0:
  # Layered masonry and roof silhouettes around a recessed elevated arcade.
  ybase=H*.78
  for layer in range(2):
   x=-20+rng.random()*30
   while x<W:
    w=rng.uniform(29,90)*(1+.2*layer);h=rng.uniform(20,87)*(1+.15*layer);base=ybase+(layer-.5)*23;top=base-h;depth=w*rng.uniform(.14,.37);rise=depth*.48
    face=mix(soft,ink,rng.uniform(.12,.57));shade=mix(face,ink,.34);hi=mix(paper,soft,rng.uniform(.1,.57))
    d.polygon([(x,top),(x+w,top),(x+w,base),(x,base)],fill=hi)
    d.polygon([(x+w,top),(x+w+depth,top-rise),(x+w+depth,base-rise),(x+w,base)],fill=shade)
    if rng.random()<.45: d.polygon([(x,top),(x+w*.5,top-rng.uniform(9,31)),(x+w,top)],fill=face)
    else:d.polygon([(x,top),(x+depth,top-rise),(x+w+depth,top-rise),(x+w,top)],fill=face)
    for k in range(1,max(2,int(w//7))):
     u=x+k*7
     for wy in np.arange(top+6,base-2,9):
      if rng.random()>.28:d.rectangle((u,wy,u+2,wy+4),fill=face)
    x+=w+rng.uniform(3,10)
  # River bridge superstructure, slender lattice and stone lanterns.
  y=H*(.75+.03*(v%2));d.polygon([(0,y+14),(W,y-5),(W,y+7),(0,y+29)],fill=mix(ink,soft,.20))
  for m in range(9):
   x=m*144-55;yy=y+13-x*.018;d.line(smooth_line([(x,yy+1),(x+43,yy-27),(x+83,yy-30),(x+132,yy-3)]),fill=ink,width=3)
   for n in range(1,11):
    xx=x+12*n;hh=math.sin(n/11*math.pi)*29;d.line((xx,yy-3,xx,yy-hh),fill=ink,width=1)
   d.polygon([(x-4,yy+6),(x+4,yy+6),(x+9,H),(x-9,H)],fill=soft)
  for side in [-1,1]:
   branch(d,rng,-16 if side==-1 else W+12,H+10,74,-.93 if side==-1 else -2.3,4,ink,mix(ink,soft,.36))
 else:
  yw=H*.59
  d.polygon([(0,yw+11),(W,yw-6),(W,H),(0,H)],fill=mix(soft,paper,.21))
  for k in range(270):
   y=rng.uniform(yw+10,H);x=rng.uniform(-16,W);w=rng.uniform(4,32)*(y/H);d.line((x,y,x+w,y-1),fill=mix(soft,paper,rng.uniform(.15,.77)))
  if wing==1:
   for k in range(155):
    x=rng.uniform(-10,W+10);y=yw-7+8*math.sin(x*.013);h=rng.uniform(5,23);d.polygon([(x,y+3),(x-h*.22,y),(x-h*.09,y-h*.47),(x-h*.14,y-h*.44),(x,y-h),(x+h*.15,y-h*.36),(x+h*.09,y-h*.38),(x+h*.19,y)],fill=mix(ink,soft,rng.uniform(.25,.74)))
   for k in range(23):
    x=rng.uniform(0,W);y=H*.91+rng.uniform(-19,28);sz=rng.uniform(7,25);d.ellipse((x-sz,y-sz*.16,x+sz,y+sz*.2),fill=mix(ink,soft,.66));d.line((x,y,x+sz*.7,y-2),fill=paper)
   for k in range(8+v*2):
    x=(W*.26 if v%2==0 else W*.73)+rng.uniform(-63,110);y=H*.28+rng.uniform(-22,25);rw=rng.uniform(4,12)
    d.line(smooth_line([(x-rw,y-2),(x-rw*.45,y-4),(x,y),(x+rw*.45,y-7),(x+rw,y-7)]),fill=ink,width=2)
   for k in range(6):
    side=1 if k%2 else -1;branch(d,rng,rng.uniform(-14,W*.19) if side>0 else rng.uniform(W*.77,W+14),H+14,rng.uniform(30,60),rng.uniform(-1.7,-.78) if side>0 else rng.uniform(-2.35,-1.5),4,ink,mix(ink,clay,.31))
  else:
   for k in range(6):
    x=(k+.28+rng.uniform(-.14,.14))*W/6;y=yw+27+rng.uniform(-15,48);sz=rng.uniform(16,34)
    d.line((x,y-2.1*sz,x,y+2),fill=ink,width=2)
    d.polygon([(x-2,y-2*sz),(x-3,y-4),(x-sz*.98,y-5)],fill=paper)
    d.polygon([(x+2,y-1.42*sz),(x+sz*.64,y-5),(x+2,y-3)],fill=mix(clay,paper,.28))
    d.polygon([(x-sz*1.15,y),(x+sz*.79,y-1),(x+sz*.6,y+4),(x-sz*.78,y+5)],fill=ink)
   for y in range(int(H*.83),H,8):
    p=[(x,y+2.4*math.sin(x*.047+y*.03))for x in range(-4,W+7,6)];d.line(p,fill=mix(soft,ink,.17),width=1)
   for side in [-1,1]:
    xx=-15 if side<0 else W+20
    branch(d,rng,xx,H+5,65,-.90 if side<0 else -2.26,4,ink,mix(soft,ink,.5))
 # Each plate has an individual subject at public-gallery reading distance.
 if wing==0 and v==1:
  cx=268;by=258
  d.polygon([(cx-112,by),(cx-112,188),(cx-57,146),(cx-1,188),(cx-1,by)],fill=mix(paper,clay,.36))
  for k in range(5):
   xx=cx-105+k*19;d.rounded_rectangle((xx,193,xx+12,by),radius=6,fill=ink)
  d.rectangle((cx-5,114,cx+55,by),fill=mix(paper,soft,.41));d.polygon([(cx-11,114),(cx+24,62),(cx+61,114)],fill=ink)
  d.rectangle((cx-8,145,cx+57,150),fill=clay);d.ellipse((cx+3,117,cx+47,161),fill=ink);d.ellipse((cx+6,120,cx+44,158),fill=paper)
  for k in range(12):
   ang=k*math.pi/6;d.line((cx+25+15*math.cos(ang),139+15*math.sin(ang),cx+25+17*math.cos(ang),139+17*math.sin(ang)),fill=clay,width=1)
  d.line((cx+18,128,cx+25,139,cx+35,142),fill=ink,width=2)
 elif wing==0 and v==2:
  cx=737;cy=255;d.polygon([(cx-150,cy),(cx-120,cy-32),(cx+132,cy-34),(cx+156,cy)],fill=ink)
  for j in range(4):
   x=cx-140+j*62;h=[72,108,124,85][j];pts=smooth_line([(x,cy-28),(x+34,cy-h*.52),(x+57,cy-h),(x+64,cy-h*.53),(x+79,cy-28)]);d.polygon(pts,fill=mix(paper,soft,.10+j*.15));d.line(pts,fill=ink,width=2)
   for g in range(1,7):
    t=g/7;d.line((x+6+t*70,cy-30,x+56,cy-h+8+12*abs(t-.55)),fill=soft,width=1)
 elif wing==0 and v==3:
  d.polygon([(93,240),(100,180),(176,116),(315,153),(319,244)],fill=ink)
  d.polygon([(103,179),(175,122),(304,155),(178,165)],fill=mix(paper,soft,.43))
  d.polygon([(107,181),(180,169),(179,234),(107,242)],fill=mix(sky,ink,.32));d.polygon([(185,169),(308,160),(311,234),(185,233)],fill=mix(sky,ink,.18))
  for n in range(8):
   x=104+n*26;d.line((x,182-n*3,x+19,236),fill=mix(paper,soft,.35),width=2)
 elif wing==1 and v==1:
  # Two egrets at different depths. A continuous curved neck meets the body and tapered bill.
  for bx,by,scale in [(730,268,1.0),(568,215,.52)]:
   p2=lambda points:[(bx+scale*a,by+scale*b)for a,b in points]
   for dx in [12,18]:d.line(p2([(dx,-10),(dx+2,16),(dx-2,42),(dx+6,43)]),fill=ink,width=max(1,round(2*scale)))
   d.polygon(p2(smooth_line([(-47,-9),(-22,-26),(3,-33),(22,-28),(32,-17),(16,-7),(-14,-4),(-45,2)])),fill=paper)
   d.line(p2(smooth_line([(14,-18),(31,-38),(17,-57),(24,-77),(42,-82)])),fill=paper,width=max(3,round(scale*9)))
   d.ellipse((bx+scale*35,by-scale*88,bx+scale*51,by-scale*77),fill=paper);d.polygon(p2([(49,-85),(73,-80),(50,-80)]),fill=clay)
   d.ellipse((bx+scale*45,by-scale*84,bx+scale*48,by-scale*81),fill=ink)
   for j in range(5):d.line(p2(smooth_line([(-32,-9-j*1.4),(-14,-19-j*.7),(2,-21-j), (14,-23-j)])),fill=mix(paper,soft,.72),width=1)
 elif wing==1 and v==2:
  for k in range(27):
   x=471+147*math.sin(k*7.31)+rng.uniform(-8,8);y=H+4;h=rng.uniform(46,141)
   line=smooth_line([(x,y),(x+6,y-h*.53),(x-5,y-h)]);d.line(line,fill=ink,width=2)
   if k%3:
    d.polygon([(x-5,y-h+1),(x-16,y-h-8),(x-22,y-h-18),(x-12,y-h-14),(x-5,y-h-9),(x,y-h-23),(x+6,y-h-27),(x+6,y-h-13),(x+13,y-h-18),(x+17,y-h-12),(x+4,y-h-3)],fill=clay)
   else:d.line((x-5,y-h,x-8,y-h-19),fill=mix(clay,ink,.32),width=5)
 elif wing==1 and v==3:
  d.polygon(smooth_line([(435,227),(465,215),(488,208),(553,204),(606,215),(656,227)]),fill=mix(soft,ink,.5))
  for x,y,h in [(485,216,79),(523,209,103),(570,215,63)]:
   branch(d,rng,x,y,h*.49,-1.59,4,ink,mix(soft,ink,.62))
   for j in range(15):
    u=(j-7)/7;xx=x+u*h*.36;yy=y-h*(.63+.27*(1-u*u));d.line(smooth_line([(x,y-h*.57),(xx,yy),(xx+5,yy+14),(xx+4,yy+h*.47)]),fill=mix(soft,ink,.41),width=2)
 elif wing==2 and v==1:
  cx=732;d.polygon(smooth_line([(581,242),(621,232),(659,213),(713,207),(751,210),(805,227),(859,237)]),fill=mix(ink,soft,.44))
  d.polygon([(cx-14,213),(cx-7,105),(cx+9,105),(cx+18,213)],fill=paper)
  for dy in [132,173]:d.polygon([(cx-10,dy),(cx+12,dy),(cx+14,dy+13),(cx-11,dy+14)],fill=clay)
  d.rectangle((cx-11,96,cx+13,106),fill=ink);d.rectangle((cx-6,86,cx+8,96),fill=paper);d.polygon([(cx-12,87),(cx+1,75),(cx+14,87)],fill=ink)
 elif wing==2 and v==2:
  for cx,cy,h in [(220,239,75),(281,232,105),(351,226,69)]:
   d.line((cx,cy,cx,cy-h,cx+h*.66,cy-h*.74),fill=ink,width=3);d.line((cx-5,cy,cx-2,cy-h*.84,cx+h*.66,cy-h*.74),fill=ink,width=2)
   d.line((cx+h*.57,cy-h*.76,cx+h*.57,cy-h*.30),fill=clay,width=1)
  d.polygon([(133,245),(385,222),(402,226),(147,255)],fill=ink)
  for k in range(7):
   x=155+30*k;y=247-k*2.4;d.line((x,y,x-1,y+23),fill=ink,width=3)
 elif wing==2 and v==3:
  x=272;y=282;d.line((x,y-165,x,y+8),fill=ink,width=4)
  d.polygon(smooth_line([(x-5,y-159),(x-17,y-104),(x-64,y-38),(x-91,y-11),(x-6,y-15)]),fill=mix(clay,paper,.12))
  d.polygon([(x+5,y-120),(x+71,y-11),(x+5,y-16)],fill=paper)
  for j in range(5):d.line((x-6,y-150+j*27,x-12-j*15,y-124+j*25),fill=mix(clay,paper,.5),width=1)
  d.polygon([(x-102,y-3),(x+86,y-10),(x+72,y+8),(x+4,y+14),(x-79,y+11)],fill=ink)
 # Pigment grain is part of the source art and follows a single paper surface through the composition.
 ar=np.asarray(im).astype(float);noise=np.random.default_rng(9136+15*wing+v).normal(0,1.7,(H,W,1))
 return Image.fromarray(np.uint8(np.clip(ar+noise,0,255)))
G=4
atlas=Image.new('RGB',((W+2*G)*3,(H+2*G)*4))
for w in range(3):
 for v in range(4):
  im=panel(w,v);x=w*(W+2*G)+G;y=v*(H+2*G)+G;atlas.paste(im,(x,y))
  atlas.paste(im.crop((0,0,1,H)).resize((G,H)),(x-G,y));atlas.paste(im.crop((W-1,0,W,H)).resize((G,H)),(x+W,y));atlas.paste(im.crop((0,0,W,1)).resize((W,G)),(x,y-G));atlas.paste(im.crop((0,H-1,W,H)).resize((W,G)),(x,y+H))
atlas.save(out/'city-lake-harbour.webp',method=5,quality=91)
