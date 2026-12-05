"""Blender 4.3+ production bake. See assets/characters/SOURCES.md for inputs."""
import argparse
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector, Quaternion
sys.path.insert(0,str(Path(__file__).parent))
import face_shapes

parser = argparse.ArgumentParser()
parser.add_argument("--assets", type=Path, required=True)
parser.add_argument("--fbx", required=True)
parser.add_argument("--face-units",type=Path,required=True)
parser.add_argument("--output", type=Path, required=True)
parser.add_argument("--style", choices=["linen", "denim", "terrace"], required=True)
args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.services.locationservice import LocationService
from bl_ext.user_default.mpfb.entities.rig import Rig

STYLES = {
    "linen": (0.04, .43, .49, "young_asian_female", "female_elegantsuit01", "ponytail01", "shoes03"),
    "terrace": (.08, .60, .42, "young_caucasian_female", "female_casualsuit01", "bob02", "shoes05"),
    "denim": (.94, .47, .64, "young_african_male", "male_casualsuit05", "short04", "shoes01"),
}
gender, weight, height, skin, clothing, hair, shoes = STYLES[args.style]
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
params = TargetService.get_default_macro_info_dict()
params.update(gender=gender, weight=weight, height=height, age=.38, muscle=.44)
params["race"] = dict(asian=.72, caucasian=.20, african=.08) if args.style=="linen" else dict(asian=.10, caucasian=.22, african=.68) if args.style=="denim" else dict(asian=.20,caucasian=.70,african=.10)
body = HumanService.create_human(macro_detail_dict=params)
rig_dir=Path(LocationService.get_mpfb_data("rigs"))/"standard"
face_rig=Rig.from_json_file_and_basemesh(str(rig_dir/"rig.default.json"),body).create_armature_and_fit_to_basemesh()
ids=body.data.attributes.new("vertex_id","INT","POINT")
ids.data.foreach_set("value",list(range(len(body.data.vertices))))
HumanService.add_builtin_rig(body, "game_engine", import_weights=True)
rig = body.parent
parts = [body]

def value(path, key):
    for line in path.read_text().splitlines():
        fields = line.split()
        if fields and fields[0].lower() == key.lower():
            return " ".join(fields[1:])
    return ""

def material(obj, name, mhmat, roughness, transparent=False):
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    nodes=mat.node_tree.nodes
    links=mat.node_tree.links
    shader=nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value=roughness
    shader.inputs["Specular IOR Level"].default_value=.27 if name=="Skin" else .4
    path=mhmat.parent/value(mhmat,"diffuseTexture")
    tex=nodes.new("ShaderNodeTexImage")
    tex.image=bpy.data.images.load(str(path),check_existing=True)
    links.new(tex.outputs["Color"],shader.inputs["Base Color"])
    if transparent:
        links.new(tex.outputs["Alpha"],shader.inputs["Alpha"])
        mat.surface_render_method='DITHERED'
    n=value(mhmat,"normalmapTexture")
    if n and name in ["Tailoring","Footwear"]:
        node=nodes.new("ShaderNodeTexImage")
        node.image=bpy.data.images.load(str(mhmat.parent/n),check_existing=True)
        node.image.colorspace_settings.name="Non-Color"
        normal=nodes.new("ShaderNodeNormalMap")
        normal.inputs["Strength"].default_value=.62
        links.new(node.outputs["Color"],normal.inputs["Color"])
        links.new(normal.outputs["Normal"],shader.inputs["Normal"])

material(body,"Skin",args.assets/"skins"/skin/(skin+".mhmat"),.60)
for folder, asset, role, label, rough, alpha in [
    ("clothes",clothing,"Clothes","Tailoring",.77,False),
    ("clothes",shoes,"Clothes","Footwear",.48,False),
    ("eyes","high-poly","Eyes","Iris",.23,True),
    ("eyebrows","eyebrow001","Eyebrows","Brows",.78,True),
    ("eyelashes","eyelashes01","Eyelashes","Lashes",.73,True),
    ("hair",hair,"Hair","Hair",.51,True),
]:
    path=args.assets/folder/asset/(asset+".mhclo")
    obj=HumanService.add_mhclo_asset(str(path),body,role,subdiv_levels=0,material_type="NONE")
    material(obj,label,(path.parent/value(path,"material")).resolve(),rough,alpha)
    obj.name=label
    parts.append(obj)

# Collapse MPFB's fitted morphs, helper and outfit masks in bind pose.
# Preserve interpolated group indices on the evaluated mesh before skinning.
rig.data.pose_position='REST'
for obj in parts:
    for mod in list(obj.modifiers):
        if mod.type=="ARMATURE":obj.modifiers.remove(mod)
    bpy.context.view_layer.update()
    deps=bpy.context.evaluated_depsgraph_get()
    mesh=bpy.data.meshes.new_from_object(obj.evaluated_get(deps),preserve_all_data_layers=True,depsgraph=deps)
    obj.modifiers.clear()
    obj.data=mesh
    mw=obj.matrix_world.copy()
    obj.parent=rig
    obj.matrix_world=mw
    arm=obj.modifiers.new("Shared game skeleton","ARMATURE")
    arm.object=rig
    for poly in mesh.polygons:poly.use_smooth=True
    for vg in list(obj.vertex_groups)[::-1]:
        if vg.name not in rig.data.bones:obj.vertex_groups.remove(vg)
    print("CAST_PART",obj.name,len(mesh.vertices),tuple(round(x,3) for x in obj.dimensions))
face_shapes.bake(body,[o for o in parts if o.name in ["Brows","Lashes"]],face_rig,rig_dir/"weights.default.json",args.face_units)
body.name="FaceAndBody"
rig.name="ShopperRig"
rig.data.pose_position="POSE"

bpy.ops.import_scene.fbx(filepath=args.fbx)
src=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE' and o not in [rig,face_rig])
clips={
    "Idle":"Idle_Loop","Walk":"Walk_Loop","WalkFormal":"Walk_Formal_Loop",
    "Talk":"Idle_Talking_Loop","Browse":"Interact","Reach":"PickUp_Table",
    "SitDown":"Sitting_Enter","Seated":"Sitting_Idle_Loop","StandUp":"Sitting_Exit",
}
actions={a.name.split("|")[-1]:a for a in bpy.data.actions}
src.animation_data.use_nla=False
rig.animation_data_create()
sd={b.name.lower():b for b in src.data.bones}
sp={b.name.lower():b for b in src.pose.bones}
bones=list(rig.data.bones)
for pb in rig.pose.bones:pb.rotation_mode="QUATERNION"
# FBX armature local axes already point forward along -Y like MPFB.
# Preserve the source's swing/twist; compensate the T-to-A bind angle and
# different leg splay using anatomical segments, rather than Euler channels.
def segment(b):
    if b.name.lower() in ["root","pelvis","spine_01","spine_02","spine_03","neck_01","head"]:
        return None
    if b.children:
        child=next((c for c in b.children if "middle_01" in c.name),b.children[0])
        return (child.head_local-b.head_local).normalized()
    return (b.tail_local-b.head_local).normalized()

def correction(b):
    s=sd.get(b.name.lower())
    tdir=segment(b)
    if s is None or tdir is None:return Quaternion()
    return tdir.rotation_difference(segment(s))

rest={b.name:b.matrix_local.to_quaternion() for b in bones}
corr={b.name:correction(b) for b in bones}
scale=rig.data.bones["pelvis"].head_local.z/sd["pelvis"].head_local.z
for dest,original in clips.items():
    action=actions[original]
    src.animation_data.action=action
    out=bpy.data.actions.new(dest)
    rig.animation_data.action=out
    hip=rig.pose.bones["pelvis"]
    last={}
    start,end=map(int,action.frame_range)
    for frame in sorted(set(range(start,end+1,2))|{end}):
        bpy.context.scene.frame_set(frame)
        rotations={}
        for b in bones:
            pb=rig.pose.bones[b.name]
            key=b.name.lower()
            q=rest[b.name]
            if key in sp:
                src_delta=sp[key].matrix.to_quaternion() @ sd[key].matrix_local.to_quaternion().inverted()
                q=src_delta @ corr[b.name] @ rest[b.name]
            rotations[b.name]=q
            parent=b.parent
            if parent:
                bind=rest[parent.name].inverted() @ rest[b.name]
                local=bind.inverted() @ rotations[parent.name].inverted() @ q
            else:local=rest[b.name].inverted() @ q
            if b.name in last:local.make_compatible(last[b.name])
            last[b.name]=local.copy()
            pb.rotation_quaternion=local
            pb.keyframe_insert(data_path="rotation_quaternion",frame=frame-start,group=b.name)
        translation=(sp["pelvis"].head-sd["pelvis"].head_local)*scale
        hip.location=rest["pelvis"].inverted() @ translation
        hip.keyframe_insert(data_path="location",frame=frame-start,group="pelvis")
    for fc in out.fcurves:
        for k in fc.keyframe_points:k.interpolation="LINEAR"
    rig.animation_data.action=None
    track=rig.animation_data.nla_tracks.new()
    track.name=dest
    track.strips.new(dest,0,out)
    track.mute=True
    print("BAKED",dest,end-start)
# glTF NLA track export keeps only the tagged source motions on our skeleton.
for t in rig.animation_data.nla_tracks:t.mute=False
rig.data.pose_position="REST"
bpy.context.view_layer.update()
crown=max((o.matrix_world @ v.co).z for o in parts for v in o.data.vertices)
rig.scale*=dict(linen=1.67,terrace=1.64,denim=1.79)[args.style]/crown
rig.data.pose_position="POSE"
print("CAST_HEIGHT",args.style,crown,rig.scale[:])
bpy.ops.object.select_all(action="DESELECT")
for obj in [rig,*parts]:obj.select_set(True)
bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=str(args.output),use_selection=True,export_format="GLB",
    export_animation_mode="NLA_TRACKS",export_force_sampling=True,export_frame_step=2,
    export_morph=True,export_morph_normal=False,export_yup=True,export_skins=True,export_texcoords=True)
