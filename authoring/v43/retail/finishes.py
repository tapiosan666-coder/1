"""Original product photography-style illustrations rendered from the project's own meshes."""
from pathlib import Path
import sys
import math
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
from scipy.ndimage import gaussian_filter
from showrooms import stock,PROGRAMS

def campaign():
    w,h=320,200
    atlas=Image.new('RGB',(8*w,9*h),'#e8e1d1')
    fonts=Path('/usr/share/fonts')
    face=fonts/'opentype/noto/NotoSansCJK-Regular.ttc'
    serif=fonts/'truetype/dejavu/DejaVuSerif.ttf'
    sans=fonts/'truetype/dejavu/DejaVuSans.ttf'
    def font(path,size):return ImageFont.truetype(str(path),size)
    jp=font(face,16);cap=font(sans,10);typeface=font(serif,33)
    direction=np.array([.36,.27,1.]);direction/=np.linalg.norm(direction)
    right=np.array([direction[2],0.,-direction[0]]);right/=np.linalg.norm(right)
    up=np.cross(direction,right)
    key=np.array([-.34,.81,.47]);key/=np.linalg.norm(key)
    for idx,(cat,(name,jpname,subtitle,family,items,base,gilt)) in enumerate(PROGRAMS.items()):
        for v,product in enumerate(items.split()):
            source=stock(cat,v,product)
            triangles=np.concatenate(list(source.values())).reshape(-1,3)
            pos=triangles['p']
            normal=triangles['n'].mean(1)
            good=normal@direction>.005
            if good.sum()>4:
                pos=pos[good]; normal=normal[good];triangles=triangles[good]
            pts=np.stack((pos@right,-(pos@up)),axis=-1)
            lo=pts.min((0,1));hi=pts.max((0,1))
            target=(228,112);scale=min(153/max(hi[0]-lo[0],.001),135/max(hi[1]-lo[1],.001))
            pts=(pts-(lo+hi)/2)*scale+target
            # Broad photographic lighting and coloured bouncing fill. Book marks
            # and sky reflected in the headphone shells remain legible in the atlas.
            base_rgb=np.array(tuple(bytes.fromhex(base[1:])))
            accent=np.array(tuple(bytes.fromhex(gilt[1:])))
            rgb=np.array([244,237,220])
            y,x=np.mgrid[0:h,0:w];falloff=np.exp(-((x-226)/148)**2-((y-95)/123)**2)
            field=np.clip((.21+falloff*.28)[:,:,None]*(rgb-base_rgb)[None,None,:]+base_rgb,0,255).astype('uint8')
            sheet=Image.fromarray(field)
            d=ImageDraw.Draw(sheet)
            d.ellipse((161,38,310,187),outline=tuple(map(int,(base_rgb*.40+rgb*.60))),width=1)
            shadow=Image.new('RGBA',(w,h));s=ImageDraw.Draw(shadow)
            s.ellipse((162,159,303,181),fill=(9,9,12,105));sheet.paste(shadow.filter(ImageFilter.GaussianBlur(5)),(0,0),shadow.filter(ImageFilter.GaussianBlur(5)))
            d=ImageDraw.Draw(sheet)
            light=np.clip(.56+.58*(normal@key).clip(0,1)+.10*normal[:,1],.40,1.24)
            c=np.clip(triangles['rgba'][:,0,:3].astype(float)*light[:,None],0,255).astype('uint8')
            for j in np.argsort((pos@direction).mean(1)):
                d.polygon([tuple(a) for a in pts[j]], fill=tuple(map(int,c[j])))
            ivory='#fbf3d8';d.text((15,10),'COLLECTION  /  '+str(v+1).zfill(2),font=cap,fill=ivory)
            d.text((14,46),name,font=typeface,fill=ivory,stroke_width=0)
            d.line((16,101,130,101),fill=tuple(map(int,accent)),width=2)
            d.text((15,111),jpname,font=jp,fill=ivory)
            for j,word in enumerate(subtitle.split(' ')):
                d.text((15,145+13*j),word,font=cap,fill=ivory)
            atlas.paste(sheet,(w*((idx*3+v)%8),h*((idx*3+v)//8)))
    # Six produce tickets occupy a free corner, sharing the existing atlas and SKU
    # descriptions without inventing a sellable price in the gameplay register.
    d=ImageDraw.Draw(atlas)
    fresh=[('りんご','APPLE'),('和梨','ASIAN PEAR'),('ライム','LIME'),('アボカド','AVOCADO'),('彩りピーマン','SWEET PEPPERS'),('彩り野菜','SEASONAL')]
    for i,(ja,en) in enumerate(fresh):
        x=5*w+i%3*160;y=8*h+i//3*100
        d.rectangle((x+1,y+1,x+158,y+98),fill='#f5e8c9',outline='#364d3e',width=3)
        d.rectangle((x+4,y+4,x+156,y+24),fill='#435f4c')
        d.text((x+9,y+4),'青果市場',font=font(face,12),fill='#fff1d2')
        d.text((x+8,y+24),ja,font=font(face,22),fill='#253e34')
        d.text((x+9,y+67),en,font=font(sans,13),fill='#655339')
    return atlas

def physical_surfaces(out):
    n=256
    rng=np.random.default_rng(16324)
    y,x=np.mgrid[0:n,0:n]
    grain=rng.normal(size=(n,n))
    cloud=gaussian_filter(grain,3,mode='wrap')
    stone=.18*cloud+grain*.022
    # Aggregate sizes vary rather than occupying a uniform dot grid.
    for _ in range(1150):
        cx,cy=rng.integers(0,n,2);rx,ry=rng.uniform(.65,3.3,2)
        shear=rng.uniform(-.68,.68);tone=rng.uniform(-.18,.12)
        for a in range(-4,5):
            for b in range(-4,5):
                if ((a+b*shear)/rx)**2+(b/ry)**2<1:stone[(cy+b)%n,(cx+a)%n]+=tone
    weave=(np.cos(x*math.tau/8)+np.cos(y*math.tau/8))*.037 + np.cos((x-y)*math.tau/16)*.016+grain*.009
    for k,height,rough,tint in [('mineral',stone,.50,[236,233,225]),('linen',weave,.82,[223,219,202])]:
        col=np.clip(np.array(tint)*(1+height[:,:,None]*.54),0,255).astype('uint8')
        dx=(np.roll(height,-1,1)-np.roll(height,1,1))*.67
        dy=(np.roll(height,-1,0)-np.roll(height,1,0))*.67
        normal=np.stack((-dx,dy,np.ones_like(dx)),axis=-1)
        normal/=np.linalg.norm(normal,axis=2,keepdims=True)
        packed=np.zeros((n,n,3),dtype='uint8');packed[:,:,0]=255;packed[:,:,1]=np.clip((rough+height*.56)*255,0,255)
        Image.fromarray(col).save(out/(k+'-colour.png'))
        Image.fromarray((127.5+normal*127.5).astype('uint8')).save(out/(k+'-normal.png'))
        Image.fromarray(packed).save(out/(k+'-orm.png'))
if __name__=='__main__':
    out=Path(sys.argv[1]);campaign().save(out/'collections.png');physical_surfaces(out)
