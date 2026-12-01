"""Index complete Godot vertex records byte-for-byte, preserving triangle/corner order."""
from collections import defaultdict
from pathlib import Path
import numpy as np
import sys,json

directory=Path(sys.argv[1])
rows=json.loads((directory/'records.json').read_text())
changed=defaultdict(list)
summary={'before_vertices':0,'after_vertices':0,'before_buffer_bytes':0,'after_buffer_bytes':0,'surfaces':0}
for i,(path,si,n,a,b,c) in enumerate(rows):
    raw=np.fromfile(directory/f'{i}.bin',np.uint8)
    pos=raw[:a*n].reshape(n,a)
    norm=raw[a*n:(a+b)*n].reshape(n,b)
    attrs=raw[(a+b)*n:].reshape(n,c)
    full=np.concatenate((pos,norm,attrs),axis=1)
    keys=full.view(np.dtype(f'V{a+b+c}')).ravel()
    _,selector,indices=np.unique(keys,return_index=True,return_inverse=True)
    unique=len(selector)
    index_width=2 if unique<=65536 else 4
    size=unique*(a+b+c)+n*index_width
    if size>=raw.size:continue
    # Order the unique vertices by first use to improve post-transform locality.
    order=np.argsort(selector)
    mapping=np.empty(len(order),dtype=np.intp)
    mapping[order]=np.arange(len(order))
    ids=mapping[indices].astype('<u2' if index_width==2 else '<u4')
    selector=selector[order]
    assert np.array_equal(full[selector][ids],full)
    with (directory/f'{i}.new').open('wb') as f:
        for column in (pos,norm,attrs):f.write(column[selector].tobytes())
        f.write(ids.tobytes())
    changed[path].append((i,si,unique,a,b,c))
    summary['before_vertices']+=n;summary['after_vertices']+=unique
    summary['before_buffer_bytes']+=raw.size;summary['after_buffer_bytes']+=size;summary['surfaces']+=1
summary['resources']=len(changed)
print(summary,flush=True)
(directory/'apply.json').write_text(json.dumps(list(changed.items())))
Path(sys.argv[2]).write_text(json.dumps(summary,indent=1))
