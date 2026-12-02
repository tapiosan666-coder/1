"""Paint a seamless linear-light sky for the mall's fixed 49 degree sun.

Cloud banks use overlapping, contoured towers and a shared lifted condensation
line. Two distant ridges supply atmospheric perspective at the level horizon.
The authored panorama supplies both the visible sky and the specular cubemap.
"""
from pathlib import Path
import math

import numpy as np
from scipy.ndimage import map_coordinates

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'assets/v41/daylight/courtyard.hdr'
W, H = 2048, 1024
rng = np.random.default_rng(4137)
longitude, altitude = np.meshgrid((np.arange(W) + .5) * 360/W, 90 - (np.arange(H) + .5) * 180/H)


def wave(angle, frequency, phase):
    return np.sin(np.radians(angle * frequency + phase))


def noise(cells):
    # Reuse the first column across the meridian. Bicubic interpolation keeps the
    # high-frequency finish continuous between the left and right image edges.
    field = rng.uniform(-1., 1., (cells // 2 + 3, cells))
    coords = [(90-altitude)*cells/360 + 1, longitude*cells/360]
    return map_coordinates(field, coords, order=3, mode='grid-wrap').astype('float32')


def blend(canvas, target, weight):
    return canvas * (1-weight[...,None]) + target * weight[...,None]


def delta(angle, center):
    return (angle - center + 180.) % 360. - 180.


def color(r,g,b):
    return np.asarray([r,g,b], dtype='float32')


def distant_cloud_relief():
    # Poly Haven's CC0 Kloofendal pure sky supplies fine optical relief;
    # only a bounded cloud-coverage mask is reused. The palette, banks, ridge
    # and sun are authored here and the source sun is excluded.
    src=ROOT/'assets/v38/surfaces/daylight.hdr'
    with src.open('rb') as f:
        line=f.readline()
        while line.strip():line=f.readline()
        _,hh,_,ww=f.readline().split()
        hh,ww=int(hh),int(ww)
        pixels=np.empty((hh,ww,4),np.uint8)
        for y in range(hh):
            prefix=f.read(4)
            if prefix[:2]!=bytes((2,2)):raise ValueError('Expected scanline Radiance RGBE')
            for channel in range(4):
                x=0
                while x<ww:
                    code=f.read(1)[0]
                    if code>128:
                        n=code-128
                        pixels[y,x:x+n,channel]=f.read(1)[0]
                    else:
                        n=code
                        pixels[y,x:x+n,channel]=np.frombuffer(f.read(n),dtype=np.uint8)
                    x+=n
    rgb=np.ldexp(pixels[:,:,:3].astype('float32'),pixels[:,:,3,None].astype('int16')-136)
    # Measure neutral sunlit vapour against the local blue skylight.
    ratio=rgb[:,:,0]/np.maximum(.001,rgb[:,:,2])
    neutral=np.clip((ratio-.49)/.52,0.,1.)
    from scipy.ndimage import gaussian_filter
    form=np.log1p(rgb.mean(axis=2))
    high=np.clip(form-gaussian_filter(form,3.2,mode='wrap'),-.7,.7)
    elev=np.maximum(0.,altitude)
    coords=[(90-elev)*hh/180, (longitude+73.)*ww/360%ww]
    layer=map_coordinates(neutral,coords,order=1,mode='grid-wrap')
    relief=map_coordinates(high,coords,order=1,mode='grid-wrap')
    weight=np.clip((elev-1.8)/7.,0,1)*np.clip((79.-elev)/24.,0,1)
    return layer*weight,relief


def render():
    lo, mid, fine = noise(56), noise(155), noise(453)
    # Godot's panorama texture uses atan(x,z). The authored solar azimuth matches
    # the DirectionalLight3D in main.gd; no additional environment rotation.
    sun_az, sun_alt = 325., 49.
    sun_dist = np.degrees(np.arccos(np.clip(
        np.sin(np.radians(altitude))*math.sin(math.radians(sun_alt)) +
        np.cos(np.radians(altitude))*math.cos(math.radians(sun_alt))*np.cos(np.radians(delta(longitude,sun_az))),-1,1)))
    h = np.maximum(0., np.sin(np.radians(altitude)))**.62
    sky = blend(color(.62,.88,1.06), color(.055,.255,.62), h)
    sky += np.exp(-(sun_dist/26.)**2)[...,None]*color(.4,.27,.10)
    # Dry, thin streaks at high altitude leave most of the zenith blue.
    trail = 34 + 8*wave(longitude,2,32) + 4*wave(longitude,3,120)
    cirrus = np.exp(-((altitude-trail-.9*lo-.15*fine)/1.7)**2)*(.45+.4*wave(longitude,3,19))**2
    sky = blend(sky, color(1.46,1.62,1.67), cirrus*.32)
    veil, relief=distant_cloud_relief()
    sky=blend(sky, color(.88,1.07,1.25), veil*.49)
    sky+=relief[...,None]*veil[...,None]*color(.16,.18,.19)
    # Each row lays out one bank: azimuth, angular half-width, cloud base,
    # apparent height. Large distinct banks leave open sightlines to the sky.
    banks = [(17,25,3.1,10),(61,17,6,9),(109,32,3.3,14),(161,23,4.2,7.8),
             (204,37,3.4,13),(248,19,8.2,11),(291,15,3.1,6.5),(343,22,6.7,13.4),
             (78,8,21.8,3.1),(255,6,27,2.3)]
    for center,width,base,height in banks:
        dx=delta(longitude,center)
        # Only touch this bank's equirectangular rectangle.
        cols=np.flatnonzero(np.abs(dx[0])<width*1.28+2.)
        rows=np.flatnonzero((altitude[:,0]>base-3.) & (altitude[:,0]<base+height*1.5+3.))
        ix=np.ix_(rows,cols)
        x,y=dx[ix],altitude[ix]
        n=lo[ix]*.57+mid[ix]*.23+fine[ix]*.10
        floor=base+.65*np.sin(x/width*2.)+.35*n
        roof=np.zeros_like(x)
        lobe_radii=np.array([.32,.34,.31,.27,.22,.20,.16,.15,.16])
        for t,r in zip(np.linspace(-.85,.86,len(lobe_radii)),lobe_radii):
            pos=t*width+rng.uniform(-.05,.05)*width
            radius=width*r*rng.uniform(.77,1.14)
            amp=height*(.24+.78*math.exp(-((t+.13)/.57)**2))*rng.uniform(.75,1.12)
            roof=np.maximum(roof,amp*np.sqrt(np.maximum(0.,1.-((x-pos)/radius)**2)))
        above=y-floor
        edge=roof + n*(.6+height*.075) - above
        coverage=np.clip(np.minimum(edge,above+.2)*1.85+.42,0,1)*np.clip(roof,0,1)
        lift=np.clip(above/height,0,1)
        lum=np.clip(lift*1.02+.23*np.cos(x/width*4-.2)+.12*lo[ix]+.1*mid[ix],0,1)
        shade=blend(color(.52,.70,.87),color(1.39,1.50,1.57),lum)
        lit=np.exp(-np.maximum(0.,edge)/1.05)*np.clip(lift*1.7,0,1)
        shade+=lit[...,None]*color(.42,.33,.19)
        shade+=relief[ix][...,None]*color(.36,.38,.31)
        shade+=(mid[ix]*.033+fine[ix]*.012)[...,None]
        sky[ix]=blend(sky[ix],shade,coverage*.92)
    # Near-horizontal detail remains low contrast behind the actual 3D trees.
    for level,offset,tint in [(2.2,40,color(.45,.69,.86)),(.78,88,color(.39,.60,.69))]:
        ridge=level*(.42+.37*wave(longitude,5,offset)+.25*wave(longitude,9,offset*2)
                    +.10*wave(longitude,21,9)+.04*wave(longitude,60,110))
        sky=blend(sky,tint,np.clip((ridge-altitude)*3.6+.3,0,1))
    sky=blend(sky,color(.28,.34,.32),np.clip(-altitude/18.,0,1))
    sky+=np.exp(-(sun_dist/2.5)**1.3)[...,None]*color(1.2,1.,.71)
    disk=np.clip((.52-sun_dist)*17.,0,1)
    sky+=disk[...,None]*color(12.,10.,7.4)
    return sky


def write_rgbe(path, pixels):
    mantissa,exp=np.frexp(np.maximum(pixels.max(axis=2),1e-16))
    raw=np.zeros((H,W,4),np.uint8)
    raw[:,:,:3]=np.minimum(255,pixels*(mantissa*256/np.maximum(pixels.max(axis=2),1e-16))[...,None]).astype(np.uint8)
    raw[:,:,3]=(exp+128).astype(np.uint8)
    with path.open('wb') as f:
        f.write(f'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y {H} +X {W}\n'.encode())
        for row in raw:
            f.write(bytes((2,2,W>>8,W&255)))
            for col in row.T:
                i=0
                while i<len(col):
                    run=1
                    while i+run<len(col) and col[i+run]==col[i] and run<127: run+=1
                    if run>=4:
                        f.write(bytes((128+run,int(col[i]))))
                        i+=run
                    else:
                        start=i
                        while i<len(col) and i-start<128:
                            if i+4<=len(col) and len(set(col[i:i+4]))==1:break
                            i+=1
                        if i==start:continue
                        f.write(bytes((i-start,))+col[start:i].tobytes())
    return path


if __name__=='__main__':
    print(write_rgbe(OUT,render()))
