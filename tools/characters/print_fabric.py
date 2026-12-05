"""Restyle the casual tee's front panel on MakeHuman's supplied 1:1 garment UV."""
from PIL import Image,ImageDraw,ImageFilter
from pathlib import Path
import sys
p=Path(sys.argv[1])
img=Image.open(p).convert("RGB")
s=img.width/260
def pt(x):return round(x*s)
region=tuple(pt(v) for v in (180,35,228,84))
patch=img.crop(tuple(pt(v) for v in (39,35,87,84)))
mask=Image.new("L",patch.size,0)
ImageDraw.Draw(mask).ellipse((pt(2),pt(2),patch.width-pt(2),patch.height-pt(2)),fill=255)
img.paste(patch,region,mask.filter(ImageFilter.GaussianBlur(pt(1))))
# Sideways screen print follows the rotated front-panel UV island.
d=ImageDraw.Draw(img)
for x,length in [(199,17),(203,13),(207,10),(211,6)]:
    d.line([(pt(x),pt(64-length)),(pt(x+2),pt(64))], fill=(209,198,161),width=max(1,pt(.7)))
img.save(p)
