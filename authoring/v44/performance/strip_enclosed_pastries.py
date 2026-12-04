"""Remove inaccessible pastry triangles inside the glazed bakery vitrine.

Input is the original PackedVector3Array exported with get_faces().to_byte_array().
Keep every frame, tray, glazing, cabinet panel, plinth and countertop at its
original position. Never apply the recipe to another fixture or a changed mesh.
"""
from pathlib import Path
import hashlib
import sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

src, dest = map(Path,sys.argv[1:3])
raw=src.read_bytes()
expected="9732061fbf6ea13cb382dddfa3049f579223c4cc1dbc9a901b0e5993a036c6e1"
if hashlib.sha256(raw).hexdigest()!=expected:raise ValueError("Unknown fixture revision")
points=np.frombuffer(raw,dtype="<f4").reshape(-1,3)
welded,remap=np.unique(np.round(points,5),axis=0,return_inverse=True)
tri=remap.reshape(-1,3)
a=tri.ravel()
b=tri[:,[1,2,0]].ravel()
adj=coo_matrix((np.ones(len(a),dtype=bool),(a,b)),shape=(len(welded),len(welded)))
_,vertex_islands=connected_components(adj,directed=False)
islands=vertex_islands[tri[:,0]]
remove=[]
for group,count in zip(*np.unique(islands,return_counts=True)):
    vertices=welded[vertex_islands==group]
    inside=(vertices.min(axis=0)>=[-1.745,.9574,-.54]).all() and (vertices.max(axis=0)<=[1.745,1.35,.56]).all()
    if count>90 and inside:remove.append(group)
keep=~np.isin(islands,remove)
faces=points.reshape(-1,3,3)
np.testing.assert_array_equal(faces[keep].reshape(-1,3).min(0),points.min(0))
np.testing.assert_array_equal(faces[keep].reshape(-1,3).max(0),points.max(0))
dest.write_bytes(faces[keep].tobytes())
print(f"{len(faces)} -> {keep.sum()} triangles; {len(remove)} enclosed product pieces removed")
