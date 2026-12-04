"""Original eye, brow and lip paint for the street cast's fitted head surface."""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT=Path(__file__).resolve().parents[3]
N=1024
im=Image.new('RGBA',(N,N))
d=ImageDraw.Draw(im)
# Projection in rest-pose metres. Coordinates follow the nose tip, chin and
# eye sockets of the existing mesh, including when the head joint turns.
def uv(x,y):return ((x+.085)/.17*N,(1.755-y)/.19*N)
def eyelid(side,t,upper):
    x=.032+(.0172*t)
    center=1.6948+.0016*t+.00065*side
    bulge=math.sin(math.pi*(t+1)/2)**.72
    return uv(x*side,center+(.0067 if upper else -.0047)*bulge)
for side in [-1,1]:
    upper=[eyelid(side,i/30,True) for i in range(-30,31)]
    lower=[eyelid(side,i/30,False) for i in range(30,-31,-1)]
    eye=Image.new('L',im.size)
    ImageDraw.Draw(eye).polygon(upper+lower,fill=255)
    paint=Image.new('RGBA',im.size,(233,225,211,255));p=ImageDraw.Draw(paint)
    x,y=uv(.0317*side,1.6951+.00065*side)
    rx=.00625/.17*N;ry=.00615/.19*N
    p.ellipse((x-rx,y-ry,x+rx,y+ry),fill='#3f352f')
    p.ellipse((x-rx*.76,y-ry*.70,x+rx*.78,y+ry*.84),fill='#847259')
    p.ellipse((x-rx*.42,y-ry*.49,x+rx*.42,y+ry*.45),fill='#302c2b')
    p.ellipse((x-rx*.48,y-ry*.58,x-rx*.12,y-ry*.22),fill='#faf2db')
    im.paste(paint,(0,0),eye)
    d.line(upper,fill=(70,51,49,235),width=7,joint='curve')
    d.line(lower[:40],fill=(128,90,77,185),width=4,joint='curve')
    crease=[(x,y-8-3*math.sin(i/len(upper)*math.pi)) for i,(x,y) in enumerate(upper)]
    d.line(crease[10:-5],fill=(146,96,78,125),width=3,joint='curve')
    brow=[]
    for i in range(31):
        t=i/30
        brow.append(uv(side*(.013+.041*t),1.713+math.sin(math.pi*t)*.004-t*.001+side*.0005))
    shape=brow+[(x,y+max(2,14*(1-(i/30)**2))) for i,(x,y) in reversed(list(enumerate(brow)))]
    d.polygon(shape,fill=(80,59,48,214))
    for i in range(2,25,2):
        bx,by=brow[i];d.line([(bx,by+9),(bx+side*4,by+1)],fill=(115,81,59,155),width=2)
    c=uv(side*.0064,1.6462);d.ellipse((c[0]-8,c[1]-3,c[0]+8,c[1]+4),fill=(142,92,78,138))
xs=[i/32 for i in range(-32,33)]
seam=[uv(x*.022,1.6232+.0016*x*x+.0007*x) for x in xs]
d.polygon(seam+[(x,y+11*math.sin(math.pi*i/64)) for i,(x,y) in reversed(list(enumerate(seam)))],fill=(194,115,108,150))
d.line(seam,fill=(138,78,71,222),width=4,joint='curve')
im=im.resize((512,512),Image.Resampling.LANCZOS)
im.save(ROOT/'assets/v42/life/portrait.png')
