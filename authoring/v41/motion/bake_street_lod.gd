extends "res://authoring/v40/people/bake_lod.gd"
## Reuse the original distance decoder, rebaking only this family's geometry and pose bank.
func run()->void:
 dest=OS.get_cmdline_user_args()[0];DirAccess.make_dir_recursive_absolute(dest)
 var rows:Array=JSON.parse_string(FileAccess.get_file_as_string("res://source/v19/shoppers.json")).people
 var wardrobe=load("res://shopper_wardrobe_v39.gd")
 for original:Dictionary in rows:
  if original.get("female_reference",false) or not wardrobe.studio_cut(str(original.id)).is_empty():continue
  var d:=original.duplicate(true);d.erase("seat_body");d.erase("seat_cycle");d.erase("browse_cycle");d.p=[0,0,0];d.yaw=0.;d.role="waiting"
  var actor=load("res://shopper_actor_v20.gd").new()
  root.add_child(actor);actor.setup(null,d);actor.set_physics_process(false)
  actor.rig.reset_bone_poses();actor.rig.force_update_all_bone_transforms()
  await process_frame
  bake_mesh(actor,"street")
  simplify_proxy(str(d.id))
  if families.is_empty():bake_clips(actor,"street");families["street"]=true
  actor.free()
 var f:=FileAccess.open(dest+"/street-profiles.json",FileAccess.WRITE);f.store_string(JSON.stringify(stats));f.close();quit()


func simplify_proxy(id:String)->void:
 var path:=dest+"/"+id+".res"
 var m:=ResourceLoader.load(path,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
 var source:=m.surface_get_arrays(0);var optimizer:=ImporterMesh.new()
 optimizer.add_surface(Mesh.PRIMITIVE_TRIANGLES,source);optimizer.generate_lods(35.,65.,[])
 var reference:PackedInt32Array=source[Mesh.ARRAY_INDEX]
 var use:PackedInt32Array=reference
 for level in optimizer.get_surface_lod_count(0):
  var candidate:=optimizer.get_surface_lod_indices(0,level)
  if candidate.size()/3<1400:break
  use=candidate
  if use.size()/3<5500:break
 if use.size()==reference.size():return
 var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
 var v:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array();var uv2:=PackedVector2Array();var c:=PackedColorArray();var indices:=PackedInt32Array();var mapping:Dictionary={}
 for j in use:
  if not mapping.has(j):
   mapping[j]=v.size();v.append(source[Mesh.ARRAY_VERTEX][j]);n.append(source[Mesh.ARRAY_NORMAL][j]);uv.append(source[Mesh.ARRAY_TEX_UV][j]);uv2.append(source[Mesh.ARRAY_TEX_UV2][j]);c.append(source[Mesh.ARRAY_COLOR][j])
  indices.append(mapping[j])
 arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=uv2;arrays[Mesh.ARRAY_COLOR]=c;arrays[Mesh.ARRAY_INDEX]=indices
 var reduced:=ArrayMesh.new();reduced.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 assert(ResourceSaver.save(reduced,path,ResourceSaver.FLAG_COMPRESS)==OK)
 stats[id].triangles=indices.size()/3
