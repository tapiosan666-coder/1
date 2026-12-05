"""Blender batch: derive a two-weight crowd skin and a sampled pose palette from the shipped GLB."""
import bpy
import json
import sys
import math
from pathlib import Path
import numpy as np
from mathutils import Matrix

src, dest=sys.argv[sys.argv.index("--")+1:]
dest=Path(dest);dest.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
bpy.ops.import_scene.gltf(filepath=src)
rig=next(o for o in bpy.context.scene.objects if o.type=="ARMATURE")
meshes=[o for o in bpy.context.scene.objects if o.type=="MESH" and len(o.data.materials)>0]
world=rig.matrix_world.copy()
game=Matrix(((-1,0,0,0),(0,0,1,0),(0,1,0,0),(0,0,0,1)))
frame=game @ world
bones=list(rig.data.bones)
ids={b.name:i for i,b in enumerate(bones)}
tracks={t.name:t.strips[0].action for t in rig.animation_data.nla_tracks}
print("SOURCE_MOTION",tracks.keys(),flush=True)
rig.animation_data.use_nla=False
clips=["Idle","Walk","Browse","Seated","WalkFormal","SitDown","Talk","StandUp","Reach"]
palette=[]
duration=[]
for name in clips:
    act=tracks[name]
    rig.animation_data.action=act
    start,end=act.frame_range
    duration.append((end-start)/bpy.context.scene.render.fps)
    for i in range(16):
        t=start+(end-start)*i/(15 if name in ["StandUp","SitDown","Reach"] else 16)
        bpy.context.scene.frame_set(math.floor(t),subframe=t%1)
        palette.append([np.asarray(frame @ rig.pose.bones[b.name].matrix @ b.matrix_local.inverted() @ frame.inverted())[:3] for b in bones])
np.asarray(palette,dtype="<f2").tofile(dest/"palette.bin")
(dest/"meta.json").write_text(json.dumps({"bones":len(bones),"frames":len(palette),"dur":duration}))
rig.data.pose_position="REST"
cache={}
for detail,goal in [("mid",1.),("far",.34)]:
    pts=[];norms=[];colors=[];joints=[];weights=[];tri=[]; keys={}
    for obj in meshes:
        mat=obj.data.materials[0]
        tag=mat.name.split('.')[0]
        if tag in ["Brows","Lashes"]:continue
        nodes=mat.node_tree.nodes
        tex=next((n.image for n in nodes if n.type=="TEX_IMAGE" and n.image.colorspace_settings.name!="Non-Color"),None)
        if not tex:continue
        if tex.name not in cache:
            a=np.empty(len(tex.pixels),dtype='f');tex.pixels.foreach_get(a);cache[tex.name]=a.reshape(tex.size[1],tex.size[0],4)
        img=cache[tex.name]
        copy=obj.copy();copy.data=obj.data.copy();bpy.context.collection.objects.link(copy)
        for mod in list(copy.modifiers):copy.modifiers.remove(mod)
        if copy.data.shape_keys:copy.shape_key_clear()
        count=sum(len(p.vertices)-2 for p in copy.data.polygons)
        targets={"Tailoring":1050,"Skin":1400,"Hair":560,"Footwear":450,"Iris":110}
        mod=copy.modifiers.new("Silhouette budget","DECIMATE")
        mod.ratio=min(1.,goal*targets.get(tag,160)/max(1,count))
        graph=bpy.context.evaluated_depsgraph_get()
        ready=copy.evaluated_get(graph)
        mesh=ready.to_mesh()
        mesh.calc_loop_triangles()
        xf=game @ obj.matrix_world
        normalxf=xf.to_3x3().inverted().transposed()
        uvs=mesh.uv_layers.active.data
        for face in mesh.loop_triangles:
            uv=np.array([list(uvs[l].uv) for l in face.loops])
            uvcenter=uv.mean(0)
            def pixel(u):
                return img[min(int((u[1]%1)*img.shape[0]),img.shape[0]-1),min(int((u[0]%1)*img.shape[1]),img.shape[1]-1)]
            if tag in ["Hair","Iris"] and pixel(uvcenter)[3]<.29:continue
            for l,u in zip(face.loops,uv):
                v=mesh.vertices[mesh.loops[l].vertex_index]
                key=(obj.name,v.index,round(u[0],3),round(u[1],3))
                if key not in keys:
                    keys[key]=len(pts)
                    pts.append(tuple(xf@v.co));norms.append(tuple((normalxf@v.normal).normalized()))
                    sampled=pixel(u if tag!="Hair" else uvcenter)
                    srgb=np.where(sampled[:3]<=.00313,sampled[:3]*12.92,1.055*np.maximum(sampled[:3],0)**(1/2.4)-.055)
                    colors.append([*np.clip(srgb,0,1),1.])
                    influences=sorted([(g.weight,ids[copy.vertex_groups[g.group].name]) for g in v.groups if copy.vertex_groups[g.group].name in ids],reverse=True)[:2]
                    if not influences:influences=[(1.,ids["head"])]
                    if len(influences)==1:influences.append((0.,influences[0][1]))
                    (w0,i0),(w1,i1)=influences
                    joints.append([i0,i1])
                    weights.append([w1/(w0+w1 or 1),{"Skin":1,"Hair":2,"Tailoring":3}.get(tag,0)])
                tri.append(keys[key])
        ready.to_mesh_clear();bpy.data.objects.remove(copy,do_unlink=True)
    fields=[("pos",pts),("norm",norms),("col",colors),("bone",joints),("weight",weights)]
    for k,v in fields:np.asarray(v,dtype="<f4").tofile(dest/(detail+"-"+k+".bin"))
    # Godot front faces are clockwise, Blender front faces counterclockwise.
    np.asarray(tri,dtype="<i4").reshape(-1,3)[:,::-1].copy().tofile(dest/(detail+"-index.bin"))
    print("DISTANCE",detail,len(pts),len(tri)//3,flush=True)
