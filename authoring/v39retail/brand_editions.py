"""Brand mastheads and an address map derived from the actual tenancy polygons."""
from pathlib import Path
from PIL import Image, ImageFont, ImageDraw
import json,random
root=Path(__file__).resolve().parents[2]
shops=json.loads((root/'source/v37/departments.json').read_text());out=root/'assets/v39retail';table={}
origin=(-320,-424);width,height=968,592
wing_colors={'A':[(46,48,47),(55,65,70),(73,56,51)],'B':[(50,62,53),(68,56,46),(61,67,52)],'C':[(45,69,72),(82,56,50),(67,71,56)]}
lookup=Image.new('RGB',(width,height*5));labels=Image.new('RGB',(192*16,40*30))
face=ImageDraw.Draw(labels)
for slot,s in enumerate(shops):
 i=slot+1;floor=['B1','1F','2F','3F','RF'].index(s['floor']);color=(i%256,i//256,0)
 xyz=lambda ring:[(round(x-origin[0]),round(z-origin[1])+floor*height)for x,z in ring]
 # Polygon holes are cleared on this shop's mask, preserving a neighbour in a courtyard.
 mask=Image.new('1',lookup.size);d=ImageDraw.Draw(mask)
 for poly in s['plots']:
  if len(poly[0])<3:continue
  d.polygon(xyz(poly[0]),fill=1)
  for hole in poly[1:]:
   if len(hole)>=3:d.polygon(xyz(hole),fill=0)
 lookup.paste(color,mask=mask)
 u=slot%16*192;v=slot//16*40;seed=s['seed'];base=wing_colors[s['wing']][seed%3];accent=((218,185,136),(195,191,160),(239,200,162))[(seed//11)%3];face.rectangle((u,v,u+191,v+39),fill=base)
 for f in ['Serif','SansCondensed','Sans'][seed%3:seed%3+1]:
  title=s['brand'];pt=24;path='/usr/share/fonts/truetype/dejavu/DejaVu'+f+('-Bold' if seed%4==0 else '')+'.ttf'
  while pt>8:
   font=ImageFont.truetype(path,pt)
   if face.textlength(title,font=font)<171:break
   pt-=1
 face.text((u+96,v+20),title,fill=(246,239,220),font=font,anchor='mm')
 face.line((u+11,v+36,u+180,v+36),fill=accent,width=1);table[s['id']]=slot
labels.save(out/'mastheads.webp',quality=93,method=5);lookup.save(out/'addresses.png',optimize=True)
(root/'source/v39retail/brand-index.json').write_text(json.dumps(table,separators=(',',':')))
