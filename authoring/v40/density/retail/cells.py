"""Batch a floor's fitted wall-bays by spatial tile and shared finish."""
import json, math, struct, sys
from collections import defaultdict
from functools import lru_cache
from pathlib import Path
import numpy as np
from showcases import DT

def make(src,out):
    src=Path(src);out=Path(out);out.mkdir(exist_ok=True)
    rows=json.loads((src/'sites.json').read_text())
    @lru_cache(None)
    def meshes(name):
        sections=[]
        with open(src/(name+'.bin'),'rb') as f:
            for _ in range(6):
                n,=struct.unpack('<I',f.read(4))
                sections.append(np.frombuffer(f.read(n*36),DT))
        return sections
    cells=defaultdict(list)
    for r in rows:
        x,y,z=r['p'];cells[(r['wing'],r['floor'],math.floor(x/32),math.floor(z/32))].append(r)
    manifest=[]
    for (wing,floor,ix,iz),sites in sorted(cells.items()):
        name=f'{wing}_{floor}_{ix}_{iz}';data=defaultdict(list);coords=[]
        offset=np.array([ix*32+16,sites[0]['p'][1],iz*32+16],dtype='f')
        for row in sites:
            yaw=row['yaw'];c,s=math.cos(yaw),math.sin(yaw);rot=np.array([[c,0,s],[0,1,0],[-s,0,c]],dtype='f')
            for mat,arr in enumerate(meshes(row['model'])):
                if len(arr)==0:continue
                a=arr.copy();a['p']=a['p']@rot.T+(np.array(row['p'])-offset)
                a['n']=a['n']@rot.T;data[mat].append(a);coords.append(a['p'][:,[0,2]])
        vertices=np.concatenate(coords);mid=(vertices.max(0)+vertices.min(0))*.5
        radius=np.linalg.norm(vertices-mid,axis=1).max()+.005
        with open(out/(name+'.bin'),'wb') as f:
            for mat in range(6):
                parts=data.get(mat)
                if not parts:f.write(struct.pack('<II',0,0));continue
                verts=np.concatenate(parts);raw=verts.view(np.dtype((np.void,verts.dtype.itemsize)))
                _,idx,indices=np.unique(raw,return_index=True,return_inverse=True)
                unique=verts[idx];f.write(struct.pack('<II',len(unique),len(indices)))
                f.write(unique.tobytes());f.write(indices.astype('<i4').tobytes())
        manifest.append(dict(wing=wing,floor=floor,name=name,origin=offset.tolist(),center=(mid+offset[[0,2]]).round(4).tolist(),radius=round(float(radius),3),sites=sites))
    (out/'cells.json').write_text(json.dumps(manifest,ensure_ascii=False,separators=(',',':')))
    print('spatial cells',len(manifest))
if __name__=='__main__':make(*sys.argv[1:])
