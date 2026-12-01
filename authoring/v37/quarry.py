"""Generate periodic swatches of honed marble, terrazzo and fired pavers.
RGB carries the finished stone colour; alpha carries the clearcoat roughness."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
root=Path(__file__).resolve().parents[2]/'assets/v37'
N=1024; y,x=np.indices((N,N));u=x/N;v=y/N
rng=np.random.default_rng(3702)
for wing in range(3):
    ripple=sum((.53**j)*np.sin(2*np.pi*(a*u+b*v)+rng.random()*5) for j,(a,b) in enumerate([(1,2),(3,-2),(5,3),(9,11),(21,-19),(41,26)]))
    grain=rng.normal(0,1.7,(N,N))
    if wing==0:
        joint=np.minimum(np.minimum(x%256,256-x%256),np.minimum(y%512,512-y%512))
        vein=np.exp(-((np.sin(2*np.pi*(u-v)+ripple*.8))/.065)**2)
        cloud=5*ripple-20*vein+grain
        base=np.array([194,189,178])+cloud[...,None]*[1,1.03,1.16]
        inlay=(np.abs(y-511)<2)|(np.abs(x-767)<2)
        base[inlay]=[155,132,92];rough=96+grain*2.+vein*21
    elif wing==1:
        joint=np.minimum(np.minimum(x%512,512-x%512),np.minimum(y%512,512-y%512))
        base=np.array([191,174,153])+ (2*ripple+grain)[...,None]
        chips=Image.new('RGBA',(N,N));d=ImageDraw.Draw(chips)
        for k in range(20000):
            xx,yy=rng.integers(0,N,2);r=float(rng.uniform(.65,4.6));a=rng.uniform(0,np.pi*2)
            pts=[(xx+r*np.cos(a+i*2.094),yy+r*.65*np.sin(a+i*2.094)) for i in range(3)]
            d.polygon(pts,fill=[(108,102,91,195),(144,134,120,160),(231,219,195,245),(184,151,129,220)][k%4])
        ar=np.asarray(chips);t=ar[:,:,3:]/255.;base=base*(1-t)+ar[:,:,:3]*t
        rough=117+grain*1.5
    else:
        row=y//128;xp=(x+(row%2)*128)%256;yp=y%128
        joint=np.minimum(np.minimum(xp,256-xp),np.minimum(yp,128-yp))
        variation=np.array([[-8,6,-3,4],[3,-6,4,-2],[5,-3,8,0],[-4,3,-3,4]])[row%4,((x+(row%2)*128)//256)%4]
        base=np.array([178,164,140])+(grain*1.3+5*ripple+variation)[...,None]
        rough=171+grain*3.
    bed=np.clip(joint/(2.7 if wing<2 else 4.0),0,1)
    base=base*bed[...,None]+np.array([108,105,96])*(1-bed[...,None])
    ar=np.dstack((np.clip(base,0,255),np.clip(rough+40*(1-bed),0,255))).astype('uint8')
    Image.fromarray(ar).save(root/('quarry-'+str(wing)+'.png'),optimize=True)
