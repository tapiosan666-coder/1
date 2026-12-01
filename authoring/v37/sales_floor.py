"""Composite the actual surveyed sales polygons into small local floor-decal maps.
Images project only onto existing geometry at the corresponding storey elevation.
"""
from pathlib import Path
from collections import defaultdict
from PIL import Image, ImageDraw
import json,math
import numpy as np
ROOT=Path(__file__).resolve().parents[2]
stores=json.loads((ROOT/'source/v37/departments.json').read_text())
dest=ROOT/'assets/v37/paving';dest.mkdir(exist_ok=True)
brands={s['store_id']:s for s in json.loads((ROOT/'source/v17/brands.json').read_text())}
out=defaultdict(list);N=384
def floor_program(category):
 for key,cats in [('parquet',['apparel','shoes','home','book','furniture','stationery','gallery']),
                  ('stone',['beauty','optics','accessories','mobile','service','pharmacy']),
                  ('terrazzo',['food','cafe','restaurant','garden']),
                  ('carpet',['cinema','music','arcade','electronics'])]:
  if category in cats:return key
 return 'rubber'
for s in stores:
 if not s['plots']:continue
 r=np.array([p for polygon in s['plots'] for p in polygon[0]]);low=np.floor(r.min(axis=0)/32).astype(int);high=np.floor(r.max(axis=0)/32).astype(int)
 for cx in range(low[0],high[0]+1):
  for cz in range(low[1],high[1]+1):out[(s['floor'],cx,cz)].append(s)
labels=[];coverage=set(); yy,xx=np.indices((N,N))
for (floor,cx,cz),rows in out.items():
 image=np.zeros((N,N,4),np.uint8);xworld=cx*32+(xx+.5)*32/N;zworld=cz*32+(yy+.5)*32/N
 for s in rows:
  mask=Image.new('L',(N,N));d=ImageDraw.Draw(mask)
  for polygon in s['plots']:
   for i,r in enumerate(polygon):
    pts=[((x-cx*32)*N/32,(z-cz*32)*N/32) for x,z in r];d.polygon(pts,fill=255 if i==0 else 0)
    d.line(pts,fill=0,width=3)
  choose=np.asarray(mask)>0
  if not np.any(choose):continue
  coverage.add(s['id']);s1=s['seed']; var=s['concept'];nx,nz=brands[s['id']]['normal']
  u=(xworld-s['entry'][0])*nz-(zworld-s['entry'][1])*nx
  v=(xworld-s['entry'][0])*nx+(zworld-s['entry'][1])*nz
  program=floor_program(s['category'])
  alpha=174
  if program=='parquet':
   a=(u+v)*.7071;b=(u-v)*.7071;tile=(np.floor(a/1.8)+np.floor(b/1.8))%2==0
   across=np.where(tile,a,b);along=np.where(tile,b,a)
   joint=(across%.30<.045)|(along%1.8<.045)
   grain=4*np.sin(across*43+.65*np.sin(along*4))+5*np.cos(np.floor(across/.30)*7.77)
   base=[[155,121,89],[145,117,90],[176,147,115],[161,133,108]][var]
  elif program=='carpet':
   a=np.floor(u/.62);b=np.floor(v/.62); grid=(a+b)%2
   grain=6*np.where(grid==0,np.sin(u*27),np.sin(v*24))+3*np.sin(3.2*a+5.8*b)
   joint=(u%.62<.032)|(v%.62<.032);base=[[104,116,119],[112,102,110],[134,123,112],[114,124,115]][var]
  else:
   scale=.88 if program=='terrazzo' else 1.18 if program=='stone' else .65
   a=u+(np.floor(v/scale)%2)*scale*.5 if var%2 else u
   joint=(a%scale<.035)|(v%scale<.035)
   grain=3*np.sin(9.7*u+7*v)*np.cos(4.3*v)+4*np.cos(np.floor(a/scale)*2.91+np.floor(v/scale)*1.28)
   base=({'stone':[[198,188,171],[185,185,172],[201,185,173],[188,187,180]],
          'terrazzo':[[187,169,139],[191,174,151],[166,158,139],[182,165,152]],
          'rubber':[[146,154,144],[155,150,136],[136,147,153],[149,137,137]]})[program][var]
  metal=(np.abs(np.abs(u)-2.42)<.055)&(v<.75)&(v>-22)
  lane=(np.abs(u)<2.39)&(v<.75)&(v>-22)
  for ci in range(3):
   colour=base[ci]+grain-22*joint+lane*6
   colour=np.where(metal,[136,119,83][ci],colour)
   image[:,:,ci][choose]=np.uint8(np.clip(colour[choose],0,255))
  image[:,:,3][choose]=alpha if s['floor']!='RF' else 149
 if not image[:,:,3].any():continue
 key=f'{floor}_{cx}_{cz}'
 Image.fromarray(image).save(dest/(key+'.webp'),quality=80,method=3)
 labels.append([key,cx*32+16,rows[0]['y'],cz*32+16])
(ROOT/'source/v37/paving.json').write_text(json.dumps(labels,separators=(',',':')))
print(len(labels),'paving tiles;',len(coverage),'shops with projected finishes')
