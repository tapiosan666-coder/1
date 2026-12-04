"""Re-atlas original CC0 materials into a single mipmapped draw surface."""
from pathlib import Path
from functools import lru_cache
from io import BytesIO
import json,struct,sys
import numpy as np
from PIL import Image,ImageOps
from scan_sources import OBJECTS
ROOT=Path(__file__).resolve().parents[3]
TILE=256
COLS,ROWS=6,5
PADDING=3
@lru_cache(None)
def mapping():
    return {name:i for i,name in enumerate(sorted({m['name'] for k in OBJECTS for m in gltf(k)[0]['materials']}))}
@lru_cache(None)
def gltf(key):
    raw=(ROOT/'assets/v38/models'/(key+'.glb')).read_bytes()
    n=struct.unpack_from('<I',raw,12)[0]
    return json.loads(raw[20:20+n]),raw[28+n:]

def make(scratch):
    out=scratch/'scans'
    out.mkdir(exist_ok=True)
    atlases=[Image.new('RGB',(COLS*TILE,ROWS*TILE),rgb) for rgb in [(255,255,255),(128,128,255),(255,178,0)]]
    for k in OBJECTS:
        gl,binary=gltf(k)
        def image_or_solid(info,default):
            if info:
                source=gl['textures'][info['index']]['source']
                bv=gl['bufferViews'][gl['images'][source]['bufferView']]
                start=bv.get('byteOffset',0)
                img=Image.open(BytesIO(binary[start:start+bv['byteLength']])).convert('RGB')
                return img.resize((TILE-PADDING*2,)*2,Image.Resampling.LANCZOS)
            return Image.new('RGB',(TILE-PADDING*2,)*2,default)
        for m in gl['materials']:
            pbr=m.get('pbrMetallicRoughness',{});j=mapping()[m['name']]
            x=j%COLS*TILE;y=j//COLS*TILE
            factor=np.array(pbr.get('baseColorFactor',[1.,1.,1.,1.])[:3])
            photo=image_or_solid(pbr.get('baseColorTexture'),(255,255,255))
            photo=Image.fromarray(np.uint8(np.clip(np.asarray(photo)*np.power(factor,1/2.2),0,255)))
            normal=image_or_solid(m.get('normalTexture'),(128,128,255))
            combined=np.array(image_or_solid(pbr.get('metallicRoughnessTexture'),(255,255,255)))
            combined[:,:,0]=255
            combined[:,:,1]=combined[:,:,1]*pbr.get('roughnessFactor',1.)
            combined[:,:,2]=combined[:,:,2]*pbr.get('metallicFactor',1.)
            for atlas,tex in zip(atlases,[photo,normal,Image.fromarray(combined)]):
                # Edge padding keeps mip levels and grazing samples out of adjacent stock.
                arr=np.pad(np.asarray(tex),((PADDING,PADDING),(PADDING,PADDING),(0,0)),mode='edge')
                atlas.paste(Image.fromarray(arr),(x,y))
    for im,key in zip(atlases,['colour','normal','orm']):im.save(scratch/('scan-'+key+'.png'))

@lru_cache(None)
def prototype(key,local):
    parts=[];materials=mapping()
    with np.load(Path(local)/'scans'/(key+'.npz')) as data:
        for slot in data.files:
            j=materials[slot];piece=data[slot].copy()
            if piece[:,6:].min() < -.025 or piece[:,6:].max()>1.025:
                # The selected products use individual atlased UV islands.
                raise ValueError(f'Unwrapped UV outside scan tile: {key} / {slot}')
            uv=np.clip(piece[:,6:],0,1)
            piece[:,6]=(j%COLS+(PADDING+uv[:,0]*(TILE-2*PADDING))/TILE)/COLS
            piece[:,7]=(j//COLS+(PADDING+uv[:,1]*(TILE-2*PADDING))/TILE)/ROWS
            parts.append(piece)
    return np.concatenate(parts)
if __name__=='__main__':make(Path(sys.argv[1]))
