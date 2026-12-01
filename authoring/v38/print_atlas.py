from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageOps
import math,random
root=Path(__file__).resolve().parents[2]; dest=root/'assets/v38/surfaces'
src=Image.open(root/'authoring/v37/art/original-campaign.png').convert('RGB')
titles=['AFTER RAIN','ATELIER','SUNDAY TABLE','SPECIMEN','PAST FORM','HOLLOW CITY','EDITION 04','THE ORCHARD','EQUINOX','NORTH WINDOW','LIGHT STUDIES','NIGHT ARCADE','FIELD NOTES','LAND & SEA','EARLY LIGHT','CROSSFADE']
font=lambda s,serif=False:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/'+('DejaVuSerif' if serif else 'DejaVuSansCondensed-Bold')+'.ttf',s)
im=Image.new('RGB',(1536,1536))
for i,t in enumerate(titles):
 x=(i%4)*384;y=(i//4)*384;sw,sh=src.size
 photo=src.crop(((i%4)*sw//4+3,(i//4)*sh//4+3,(i%4+1)*sw//4-3,(i//4+1)*sh//4-3))
 tile=ImageOps.fit(photo,(384,384));d=ImageDraw.Draw(tile);tone=['#143c3a','#efe3ce','#632c25','#252f40'][i%4];ink=['#f2dfba','#26373d','#fff0d3','#f1ddcc'][i%4]
 d.rectangle((0,252,384,384),fill=tone);d.text((16,264),t,font=font(32 if len(t)>10 else 39,i%2==0),fill=ink)
 d.line((16,333,367,333),fill=ink,width=2);d.text((17,344),'MALL EDITIONS   /   '+str(i+1).zfill(2),font=font(17),fill=ink)
 im.paste(tile,(x,y))
im.save(dest/'editions.jpg',quality=91)
