"""Run in Blender before build_wardrobe.py: preserve seams, smooth normals, weights and anatomy."""
import bpy, json, struct, sys
import numpy as np
from pathlib import Path
from mathutils.kdtree import KDTree
P,TMP=map(Path,sys.argv[sys.argv.index('--')+1:]);raw=(P/'assets/v19/character/ReferenceFemale.glb').read_bytes()
n=struct.unpack_from('<I',raw,12)[0];g=json.loads(raw[20:20+n]);bin=raw[28+n:]
def accessor(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];dt=np.dtype({5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]);k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 return np.ndarray((a['count'],k),dtype=dt,buffer=bin,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',k*dt.itemsize),dt.itemsize)).copy()
bpy.ops.wm.read_factory_settings(use_empty=True)
for m in g['meshes']:
 q=m['primitives'][0];att={k:accessor(i)for k,i in q['attributes'].items()};pos=att['POSITION'];nt=att['NORMAL'];idx=accessor(q['indices']).ravel();js=att['JOINTS_0'];ws=att['WEIGHTS_0'];uv=att.get('TEXCOORD_0')
 mesh=bpy.data.meshes.new('original');mesh.from_pydata(pos.tolist(),[],idx.reshape(-1,3).tolist());mesh.update()
 obj=bpy.data.objects.new('retopo',mesh);bpy.context.collection.objects.link(obj)
 if uv is not None:mesh.uv_layers.new(name='tailoring').data.foreach_set('uv',uv[idx].astype(np.float32).ravel())
 groups=[obj.vertex_groups.new(name=str(k))for k in range(int(js.max())+1)]
 for vertex,(bones,weights) in enumerate(zip(js,ws)):
  for bone,wgt in zip(bones,weights):
   if wgt>.00001:groups[int(bone)].add([vertex],float(wgt),'REPLACE')
 tree=KDTree(len(pos))
 for i,xyz in enumerate(pos):tree.insert(xyz,i)
 tree.balance()
 if len(idx)>5500:
  mod=obj.modifiers.new('Preserve silhouette','DECIMATE');mod.ratio=.26 if len(idx)>60000 else .46;mod.use_collapse_triangulate=True
 eval=obj.evaluated_get(bpy.context.evaluated_depsgraph_get());me=eval.to_mesh();me.calc_loop_triangles()
 vertices=[];normals=[];tex=[];joints=[];weights=[];faces=[];keys={}
 for tri in me.loop_triangles:
  for corner in tri.loops:
   v=me.vertices[me.loops[corner].vertex_index];uv2=tuple(me.uv_layers[0].data[corner].uv) if uv is not None else (0,0);key=(v.index,tuple(round(float(k),6) for k in uv2))
   if key not in keys:
    nrm=np.asarray(v.normal);vpos=tuple(v.co);samples=tree.find_n(vpos,6)
    near=min(samples,key=lambda it:it[2]+.005*(1-np.dot(nt[it[1]],nrm)))[1]
    if np.linalg.norm(nrm)<.75:nrm=nt[near]
    keys[key]=len(vertices);vertices.append(vpos);normals.append(nt[near]*.55+nrm*.45);tex.append(uv2)
    influences=sorted([(g.weight,g.group)for g in v.groups if g.weight>0.00001],reverse=True)[:4]
    if not influences:influences=[(float(ws[near,0]),int(js[near,0]))]
    influences+=(4-len(influences))*[(0.,0)];weights.append([w for w,j in influences]);joints.append([j for w,j in influences])
   faces.append(keys[key])
 a={'POSITION':np.array(vertices,dtype='<f4'),'NORMAL':np.array(normals,dtype='<f4'),'JOINTS_0':np.array(joints,dtype='<u2'),'WEIGHTS_0':np.array(weights,dtype='<f4'),'indices':np.array(faces,dtype='<u4')}
 a['NORMAL']/=np.linalg.norm(a['NORMAL'],axis=1,keepdims=True).clip(.001);a['WEIGHTS_0']/=a['WEIGHTS_0'].sum(axis=1,keepdims=True)
 if uv is not None:a['TEXCOORD_0']=np.array(tex,dtype='<f4')
 np.savez(TMP/('retopo-'+m['name']+'.npz'),**a);print(m['name'],len(idx)//3,'→',len(faces)//3,flush=True)
 eval.to_mesh_clear();bpy.data.objects.remove(obj,do_unlink=True);bpy.data.meshes.remove(mesh)
