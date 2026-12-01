"""Photograph the new product meshes in a virtual softbox and lay out printed store collections."""
from merchandise import *
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np
from functools import lru_cache

def font(f,size):return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVu'+f+'.ttf',size)
def rgb(hex):return tuple(bytes.fromhex(hex.lstrip('#')))
def photo(arrays,side,colors):
 # Orthographic 3/4 studio view with diffuse key, sky fill and projected contact shadow.
 right=np.array([.88,0,-.48]);right/=np.linalg.norm(right);toward=np.array([.43,.43,.79]);toward/=np.linalg.norm(toward)
 up=np.cross(toward,right);up/=np.linalg.norm(up);pt=[];norm=[];pal=[]
 for mat,a in arrays.items():
  pt.append(a['p'].reshape((-1,3,3)));norm.append(a['n'][::3]);pal.append(a['rgba'][::3,:3])
 pts=np.concatenate(pt);normal=np.concatenate(norm);cols=np.concatenate(pal).astype(float)
 coords=np.stack((pts@right,-pts@up),axis=-1);extent=np.ptp(coords.reshape(-1,2),axis=0);scale=side*.84/max(extent);xy=(coords-coords.reshape(-1,2).min(axis=0))*scale+(side-extent*scale)*.5
 depth=(pts@toward).mean(axis=1);light=np.array([-.4,.85,.37]);factor=.59+.51*np.maximum(0,normal@light)+.07*np.maximum(0,normal@toward);cols=np.clip(cols*factor[:,None]+6,0,255).astype('uint8')
 bg=Image.new('RGB',(side,side),colors[0]);sh=Image.new('RGBA',bg.size);d=ImageDraw.Draw(sh);d.ellipse((side*.14,side*.72,side*.90,side*.86),fill=colors[1]+(57,));bg.paste(sh.filter(ImageFilter.GaussianBlur(5)),mask=sh.filter(ImageFilter.GaussianBlur(5)).getchannel('A'));draw=ImageDraw.Draw(bg)
 for i in np.argsort(depth):
  if normal[i]@toward>-.04:draw.polygon([tuple(x) for x in xy[i]],fill=tuple(cols[i]))
 return bg
def build():
 tile=264;atlas=Image.new('RGB',(tile*8,tile*9),'#dddbcf')
 for j,cat in enumerate(CATEGORIES):
  for v in range(3):
   g=Goods(cat,v);k=ASSORTMENT[cat][v*2];obj=g.make_stock(k)
   dark,accent,light=map(rgb,PAL[(j+v)%3]);offwhite=(241,235,220)
   img=Image.new('RGB',(tile,tile),offwhite);draw=ImageDraw.Draw(img)
   label=CATEGORIES[cat][0].upper();draw.rectangle((0,0,tile,37),fill=dark);draw.text((10,9),label,font=font('Sans-Bold',15),fill=offwhite)
   shot=photo(obj,158,(offwhite,dark));img.paste(shot,(51,40))
   draw=ImageDraw.Draw(img);draw.line((12,199,250,199),fill=accent,width=3);draw.text((11,207),k.replace('openbook','OPEN EDITION').replace('hardbacks','HARD COVER').upper(),font=font('Serif',24),fill=dark)
   draw.text((12,244),'SELECTION   /   '+('MATERIAL','STUDIO','COLLECTION')[v],font=font('Sans',9),fill=dark);draw.text((222,242),str(v+1).zfill(2),font=font('Sans-Bold',12),fill=accent)
   atlas.paste(img,((3*j+v)%8*tile,(3*j+v)//8*tile))
 atlas=atlas.resize((2048,2304),Image.Resampling.LANCZOS)
 atlas.save(ROOT/'assets/v39retail/editions.webp',quality=93,method=5)
if __name__=='__main__':build()
