"""Blender background job: fit scans to one metre, optimise, retain original UVs/PBR."""
import bpy, json, sys, math, traceback
from pathlib import Path
from mathutils import Vector
src, dest, output = map(Path,sys.argv[sys.argv.index('--')+1:]);dest.mkdir(exist_ok=True,parents=True)
ledger=[]
for gltf in sorted(src.glob('*/*.gltf')):
 name=gltf.stem
 try:
  bpy.ops.wm.read_factory_settings(use_empty=True)
  bpy.ops.import_scene.gltf(filepath=str(gltf))
  meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
  # Author some glTFs supply a second reduced mesh; use the primary LOD.
  active=[o for o in meshes if not any(k in o.name.lower() for k in ['lod1','lod2','lod3','lod4','_proxy','collision'])]
  if active:meshes=active
  xyz=[o.matrix_world @ Vector(v) for o in meshes for v in o.bound_box]
  lo=Vector([min(v[i] for v in xyz) for i in range(3)]); hi=Vector([max(v[i] for v in xyz) for i in range(3)])
  span=hi-lo;mid=(hi+lo)*.5;mid.z=lo.z;unit=max(span)
  cap=6500 if name.startswith(('potted','tree','sofa','outdoor')) else 3800 if 'chair' in name else 2300
  if name.startswith('food_') or name in ['baseball_01','football','american_football','rubber_duck_toy']:cap=440
  if name in ['wooden_bowl_01','carved_wooden_plate','long_life_food','ceramic_vase_01','ceramic_vase_03']:cap=760
  if name=='tree_small_02':cap=1100
  total=sum(max(len(f.vertices)-2,1) for o in meshes for f in o.data.polygons)
  for o in meshes:
   m=o.matrix_world.copy();o.parent=None;o.matrix_world=m
   if total>cap*1.18:
    mod=o.modifiers.new('Game silhouette','DECIMATE');mod.ratio=cap/total
    bpy.context.view_layer.objects.active=o;bpy.ops.object.modifier_apply(modifier=mod.name)
  bpy.ops.object.select_all(action='DESELECT')
  for o in meshes:o.select_set(True)
  bpy.context.view_layer.objects.active=meshes[0]
  if len(meshes)>1:bpy.ops.object.join()
  obj=bpy.context.view_layer.objects.active
  bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
  for v in obj.data.vertices:v.co=(v.co-mid)/unit
  obj.name=name;obj.data.name=name
  for im in bpy.data.images:
   w,h=im.size
   longest=768 if name.startswith(('book','decorative','potted','tree','sofa','chair')) else 512
   if w>0 and h>0 and max(w,h)>longest:
    r=longest/max(w,h);im.scale(max(1,round(w*r)),max(1,round(h*r)));im.pack()
  bpy.ops.export_scene.gltf(filepath=str(dest/(name+'.glb')),use_selection=True,export_format='GLB',export_animations=False,export_yup=True,export_texcoords=True,export_normals=True,export_tangents=False,export_cameras=False,export_lights=False,export_image_format='AUTO')
  obj.data.calc_loop_triangles();ledger.append({'id':name,'meters_original_blender':list(span),'normalized_godot':[span.x/unit,span.z/unit,span.y/unit],'original_triangles':total,'game_triangles':len(obj.data.loop_triangles)})
 except Exception:traceback.print_exc()
output.write_text(json.dumps(ledger,indent=1))
