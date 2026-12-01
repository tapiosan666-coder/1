extends SceneTree
## Convert source patterns into directly loadable, skinned Godot geometry and screen-size LODs.
func array_bytes(f: FileAccess) -> PackedByteArray:
 return f.get_buffer(f.get_32())
func _initialize() -> void:
 var pattern_directory:String=OS.get_cmdline_user_args()[0]
 for cut in ["field","blazer","bomber","rugby"]:
  for palette in 2:
   var key:String=cut+str(palette)
   var f:=FileAccess.open(pattern_directory.path_join(key+".meshdata"),FileAccess.READ)
   var a:=[];a.resize(Mesh.ARRAY_MAX)
   a[Mesh.ARRAY_VERTEX]=array_bytes(f).to_vector3_array()
   a[Mesh.ARRAY_NORMAL]=array_bytes(f).to_vector3_array()
   var rgba:=array_bytes(f).to_float32_array();var cols:=PackedColorArray();cols.resize(rgba.size()/4)
   for i in cols.size():cols[i]=Color(rgba[4*i],rgba[4*i+1],rgba[4*i+2],rgba[4*i+3])
   a[Mesh.ARRAY_COLOR]=cols;a[Mesh.ARRAY_BONES]=array_bytes(f).to_int32_array();a[Mesh.ARRAY_WEIGHTS]=array_bytes(f).to_float32_array();a[Mesh.ARRAY_INDEX]=array_bytes(f).to_int32_array()
   var fabric:=StandardMaterial3D.new();fabric.resource_name="Woven outerwear";fabric.vertex_color_use_as_albedo=true;fabric.vertex_color_is_srgb=true;fabric.roughness=.84;fabric.cull_mode=BaseMaterial3D.CULL_DISABLED
   var imp:=ImporterMesh.new()
   imp.add_surface(Mesh.PRIMITIVE_TRIANGLES,a,[],{},fabric,"Tailored garment")
   imp.generate_lods(35.,68.,[])
   var mesh:=imp.get_mesh();mesh.custom_aabb=AABB(Vector3(-.67,-.23,-.94),Vector3(1.34,2.4,1.88))
   var err:=ResourceSaver.save(mesh,"res://assets/v39/people/"+key+".res",ResourceSaver.FLAG_COMPRESS)
   if err!=OK:push_error(key);quit(1);return
 quit()
