extends SceneTree
func _initialize()->void:
 var model:Node3D=load("res://assets/v19/character/shopper-motion.scn").instantiate()
 root.add_child(model)
 var sk=model.get_node("Skeleton3D") as Skeleton3D
 for b in sk.get_bone_count():print(b, " ", sk.get_bone_name(b)," ", sk.get_bone_rest(b))
 for m in model.find_children("*","MeshInstance3D",true,false):
  print(m.name," ",m.mesh.get_aabb()," ",m.transform, " / ",m.mesh.get_surface_count())
 var gltf:=GLTFDocument.new()
 var state:=GLTFState.new()
 var err=gltf.append_from_scene(model,state)
 if err==OK:err=gltf.write_to_filesystem(state,OS.get_cmdline_user_args()[0].path_join("native_v19.glb"))
 print(err);model.free();quit(0 if err==OK else 1)
