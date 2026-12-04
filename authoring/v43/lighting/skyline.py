"""Distant forest, habitation and evening windows in an angular horizon strip."""
import math
import sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter1d

out=Path(sys.argv[1]);out.mkdir(exist_ok=True,parents=True)
w,h=2048,128
rng=np.random.default_rng(4300)
x=np.arange(w)
def noise(s):
    a=gaussian_filter1d(rng.normal(size=w),s,mode='wrap')
    return a/max(a.std(),1e-6)
def surface(level,amp,s):
    return np.asarray(level+amp*(noise(s)+.35*noise(s*.29)),dtype=int)
# Encoded RGBA: lit windows, atmospheric depth, warm/cool facade, coverage.
im=Image.new('RGBA',(w,h),(0,0,0,0));d=ImageDraw.Draw(im)
for ys,depth,leaf in [(surface(68,8,68),56,100),(surface(83,4.3,28),116,117)]:
    for i,y in enumerate(ys):d.line((i,y,i,h),fill=(0,depth,leaf,255))
# Uneven distant communities separated by real stretches of open hills.
for k in range(12):
    centre=(k*173+int(rng.integers(0,70)))%w
    for i in range(int(rng.integers(7,25))):
        cx=(centre+int(rng.normal(0,28)))%w
        half=int(rng.integers(1,6));top=int(rng.integers(64,91))
        col=(0,int(rng.integers(122,166)),int(rng.integers(64,150)),255)
        d.rectangle([cx-half,top,cx+half,110],fill=col)
        if half>3 and top<73:d.rectangle((cx-2,top-2,cx+2,top),fill=col)
        for yy in range(top+2,98,3):
            for xx in range(cx-half+1,cx+half,3):
                if rng.random()<.27:d.point((xx,yy),fill=(int(rng.integers(85,246)),col[1],210,255))
ys=surface(97,4.6,16)-np.minimum(6,abs(noise(1.7))*1.7).astype(int)
for i,y in enumerate(ys):d.line((i,y,i,h),fill=(0,207,157,255))
im.save(out/'silhouette.png')
