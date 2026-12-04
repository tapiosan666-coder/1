"""Blender build step. Decimate original verified scans while keeping UVs and seams."""
from pathlib import Path
import math,sys
import bpy
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from scan_sources import OBJECTS
from mathutils import Vector
base=Path(__file__).resolve().parents[3]/'assets/v38/models'
out=Path(sys.argv[-1])/'scans'
out.mkdir(exist_ok=True)
for key,limit in OBJECTS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(base/(key+'.glb')))
    data={}
    for obj in bpy.context.selected_objects:
        if obj.type!='MESH':continue
        old=obj.data
        old.calc_loop_triangles()
        dec=obj.modifiers.new('Retail shelf LOD','DECIMATE')
        dec.ratio=min(1.,limit/max(1,len(old.loop_triangles)))
        dep=bpy.context.evaluated_depsgraph_get();ob=obj.evaluated_get(dep);mesh=ob.to_mesh()
        mesh.calc_loop_triangles();mat=ob.matrix_world;nm=mat.to_3x3().inverted().transposed()
        uv=mesh.uv_layers.active.data
        for tri in mesh.loop_triangles:
            material=mesh.materials[tri.material_index].name
            dest=data.setdefault(material,[])
            for li in reversed(tri.loops):
                loop=mesh.loops[li];v=mesh.vertices[loop.vertex_index]
                p=mat@v.co;n=(nm@mesh.corner_normals[li].vector).normalized();t=uv[li].uv
                dest.append((p.x,p.z,-p.y,n.x,n.z,-n.y,t.x,1-t.y))
        ob.to_mesh_clear()
    np.savez_compressed(out/(key+'.npz'),**{k:np.array(v,dtype='float32')for k,v in data.items()})
    print('STOCK_SCAN',key,sum(len(v)//3 for v in data.values()),flush=True)
