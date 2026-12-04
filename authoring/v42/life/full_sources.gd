extends "res://authoring/v40/people/bake_lod.gd"
## Rig-space costume at the player's eye distance. Retain original garment and
## shoe topology and the source eye surfaces. Counter staff leave handbags off duty.
const WARDROBE:=["V18-A-17","V18-C-06","V18-B-22","V18-A-31","V18-C-24","V18-A-19","V18-A-12","V18-B-35","V18-B-03"]
func native_mesh(a)->ArrayMesh:
 var rig:Skeleton3D=a.rig
 var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
 var points:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray()
 var uv:=PackedVector2Array();var uv2:=PackedVector2Array();var indices:=PackedInt32Array()
 for mi:MeshInstance3D in a.visual.find_children("*","MeshInstance3D",true,false):
  if mi.mesh==null or not mi.is_visible_in_tree() or "crossbody_bag" in str(mi.get_path()):continue
  var rigid:=0;var n:=mi.get_parent()
  while n!=null and n!=a:
   if n is BoneAttachment3D:
    rigid=maxi(0,rig.find_bone(n.bone_name));break
   n=n.get_parent()
  var xf:=rig.global_transform.affine_inverse()*mi.global_transform
  var bones:Array[int]=[];var bind:Array[Transform3D]=[]
  if mi.skin:
   for k in mi.skin.get_bind_count():
    var b:=mi.skin.get_bind_bone(k)
    if b<0:b=rig.find_bone(mi.skin.get_bind_name(k))
    b=maxi(0,b);bones.append(b);bind.append(rig.get_bone_global_rest(b)*mi.skin.get_bind_pose(k))
  for surface in mi.mesh.get_surface_count():
   var ar:=mi.mesh.surface_get_arrays(surface)
   var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ns:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
   var col:=mesh_color(mi.get_active_material(surface))
   var count:int=ar[Mesh.ARRAY_BONES].size()/vs.size() if ar[Mesh.ARRAY_BONES]!=null else 0
   var t:Image=col[1];var start:=points.size()
   for i in vs.size():
    var p:=vs[i];var normal:=ns[i];var first:=rigid;var second:=rigid;var weight:=0.
    if count>0:
     var w0:=-1.;var w1:=0.;var ix:=0
     for j in count:
      var k:int=ar[Mesh.ARRAY_BONES][i*count+j];var w:float=ar[Mesh.ARRAY_WEIGHTS][i*count+j]
      var b:int=bones[k] if k<bones.size() else k
      if w>w0:w1=w0;second=first;w0=w;first=b;ix=k
      elif w>w1:w1=w;second=b
     if ix<bind.size():p=bind[ix]*p;normal=(bind[ix].basis*normal).normalized()
     weight=maxf(0.,w1)/maxf(.001,w0+maxf(0.,w1))
    else:p=xf*p;normal=(xf.basis*normal).normalized()
    var pigment:Color=col[0]
    if t!=null and ar[Mesh.ARRAY_TEX_UV]!=null:
     var q:Vector2=ar[Mesh.ARRAY_TEX_UV][i].posmod(1.)*Vector2(t.get_size())
     pigment*=t.get_pixelv(Vector2i(q))
    if col[2] and ar[Mesh.ARRAY_COLOR]!=null:pigment*=ar[Mesh.ARRAY_COLOR][i]
    if mi.name=="ContinuousClothing" and surface==0 and (p.y>1.04 or absf(p.x)>.24 and p.y>.87):
     # Employee shirts and the cafe sweater are cut from dyed cloth. Keeping
     # the original mixed swatches exposes seams from the discarded bag straps.
     var dyes:Dictionary={"V18-C-06":"#789683","V18-A-17":"#c2d2ca","V18-B-22":"#52738b","V18-A-31":"#849077","V18-C-24":"#b46653"}
     if dyes.has(a.record.id):
      var dyed:=Color(str(dyes[a.record.id]));var ink:=clampf(.88+.12*pigment.get_luminance(),.88,1.)
      pigment=Color(dyed.r*ink,dyed.g*ink,dyed.b*ink)
    pigment.a=1.
    points.append(p);normals.append(normal);colors.append(pigment);uv.append(Vector2(first,second));uv2.append(Vector2(weight,0))
   if ar[Mesh.ARRAY_INDEX]!=null:
    for j:int in ar[Mesh.ARRAY_INDEX]:indices.append(start+j)
   else:
    for j in vs.size():indices.append(start+j)
 arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=uv2;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=indices
 var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return m
func run()->void:
 var out:=OS.get_cmdline_user_args()[0];DirAccess.make_dir_recursive_absolute(out)
 for r:Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://source/v19/shoppers.json")).people:
  if not r.id in WARDROBE:continue
  var d:=r.duplicate(true);d.erase("seat_body");d.erase("seat_cycle");d.erase("browse_cycle");d.p=[0.,0.,0.];d.yaw=0.;d.role="waiting"
  var actor=load("res://shopper_actor_v20.gd").new()
  root.add_child(actor);actor.setup(null,d);actor.set_physics_process(false);actor.rig.reset_bone_poses();actor.rig.force_update_all_bone_transforms()
  await process_frame
  var m:=native_mesh(actor);assert(ResourceSaver.save(m,out+"/"+d.id+".res",ResourceSaver.FLAG_COMPRESS)==OK)
  print(d.id," full triangles ",m.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3)
  actor.free()
 quit()
