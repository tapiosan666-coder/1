extends "res://authoring/v40/people/bake_lod.gd"
## Refresh the four shared one-draw portrait meshes. Recorded rig
## pose palettes, ID and streaming paths are shared with the original actor.
func mesh_color(material:Material)->Array:
 if material is ShaderMaterial and material.shader==preload("res://atelier_portrait_v41.gdshader"):
  var col:Color=material.get_shader_parameter("dye")
  var tex:Texture2D=material.get_shader_parameter("albedo_map")
  if material.get_shader_parameter("chroma_from_luma")==true:
   tex=null
  return [col,source_image(tex),false]
 return super.mesh_color(material)

func run()->void:
 dest=ProjectSettings.globalize_path("res://assets/v40/people")
 var rows=JSON.parse_string(FileAccess.get_file_as_string("res://source/v19/shoppers.json")).people
 var path=dest+"/profiles.json"
 var profiles:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
 for row in rows:
  var id:String=row.id
  var entry:Dictionary=profiles[id]
  var family:String=entry.family
  if family=="street" or entry.has("mesh"):
   continue
  var d:Dictionary=row.duplicate(true)
  for key in ["seat_body","seat_cycle","browse_cycle"]:
   d.erase(key)
  d.p=[0,0,0]
  d.yaw=0.
  d.role="waiting"
  var actor=load("res://shopper_actor_v20.gd").new()
  root.add_child(actor)
  actor.setup(null,d)
  actor.set_physics_process(false)
  actor.rig.reset_bone_poses()
  actor.rig.force_update_all_bone_transforms()
  await process_frame
  bake_mesh(actor,family)
  print("DISTANCE_PROFILE ",id," ",JSON.stringify(stats[id]))
  actor.free()
  profiles[id]=stats[id]
  for peer:Dictionary in profiles.values():
   if peer.get("mesh","")==id:
    peer.triangles=stats[id].triangles
    peer.source_triangles=stats[id].source_triangles
 var file=FileAccess.open(path,FileAccess.WRITE)
 file.store_string(JSON.stringify(profiles))
 file.close()
 quit()
