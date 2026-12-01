extends SceneTree
func bytes(f:FileAccess)->PackedByteArray:return f.get_buffer(f.get_32())
func _initialize()->void:
 for key in ["sidepart","crop","curtains"]:
  var f:=FileAccess.open(OS.get_cmdline_user_args()[0].path_join("groom-"+key+".meshdata"),FileAccess.READ)
  var a:=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=bytes(f).to_vector3_array();a[Mesh.ARRAY_NORMAL]=bytes(f).to_vector3_array()
  var c:=bytes(f).to_float32_array();var colors:=PackedColorArray();colors.resize(c.size()/4)
  for i in colors.size():colors[i]=Color(c[i*4],c[i*4+1],c[i*4+2],1)
  a[Mesh.ARRAY_COLOR]=colors;a[Mesh.ARRAY_INDEX]=bytes(f).to_int32_array()
  var m:=StandardMaterial3D.new();m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true;m.roughness=.83;m.metallic_specular=.17;m.cull_mode=BaseMaterial3D.CULL_DISABLED
  var builder:=ImporterMesh.new();builder.add_surface(Mesh.PRIMITIVE_TRIANGLES,a,[],{},m,"Combed groom");builder.generate_lods(40.,65.,[])
  if ResourceSaver.save(builder.get_mesh(),"res://assets/v39/people/groom-"+key+".res",ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
 quit()
