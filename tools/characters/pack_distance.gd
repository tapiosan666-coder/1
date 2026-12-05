extends SceneTree
const DIR="res://assets/characters/"
func _initialize():
 var base=OS.get_cmdline_user_args()[0]
 for style in ["linen","terrace","denim"]:
  var source:String=base+"/"+style+"/"
  var meta=JSON.parse_string(FileAccess.get_file_as_string(source+"meta.json"))
  var image=Image.create_from_data(meta.bones*3,meta.frames,false,Image.FORMAT_RGBAH,FileAccess.get_file_as_bytes(source+"palette.bin"))
  var tex:=ImageTexture.create_from_image(image)
  var path:String=DIR+style+"-poses.res"
  assert(ResourceSaver.save(tex,path,ResourceSaver.FLAG_COMPRESS)==OK);tex.take_over_path(path)
  var material:=ShaderMaterial.new();material.shader=preload("res://assets/characters/visitors.gdshader")
  material.set_shader_parameter("pose_palette",tex)
  path=DIR+style+"-distance.tres"
  assert(ResourceSaver.save(material,path)==OK);material.take_over_path(path)
  for level in ["mid","far"]:
   var prefix:String=source+level+"-"
   var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
   arrays[Mesh.ARRAY_VERTEX]=FileAccess.get_file_as_bytes(prefix+"pos.bin").to_vector3_array()
   arrays[Mesh.ARRAY_NORMAL]=FileAccess.get_file_as_bytes(prefix+"norm.bin").to_vector3_array()
   arrays[Mesh.ARRAY_COLOR]=FileAccess.get_file_as_bytes(prefix+"col.bin").to_color_array()
   arrays[Mesh.ARRAY_TEX_UV]=FileAccess.get_file_as_bytes(prefix+"bone.bin").to_vector2_array()
   arrays[Mesh.ARRAY_TEX_UV2]=FileAccess.get_file_as_bytes(prefix+"weight.bin").to_vector2_array()
   arrays[Mesh.ARRAY_INDEX]=FileAccess.get_file_as_bytes(prefix+"index.bin").to_int32_array()
   var mesh:=ArrayMesh.new()
   mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
   mesh.surface_set_material(0,material)
   mesh.custom_aabb=AABB(Vector3(-.65,-.18,-.85),Vector3(1.3,2.35,1.70))
   assert(ResourceSaver.save(mesh,DIR+style+"-"+level+".res",ResourceSaver.FLAG_COMPRESS)==OK)
 quit()
