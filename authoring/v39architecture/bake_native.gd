extends SceneTree
## Convert indexed, unit-scale fabrication meshes to independently streamable Godot native resources.
func _initialize()->void:
 var args:=OS.get_cmdline_user_args();var stage:String=args[0];var out:String=args[1]
 DirAccess.make_dir_recursive_absolute(out)
 var files:=DirAccess.get_files_at(stage);var n:=0
 for fname in files:
  if not fname.ends_with(".bin"):continue
  var file:=FileAccess.open(stage.path_join(fname),FileAccess.READ);var nv:=file.get_32();var ni:=file.get_32()
  var flat:=file.get_buffer(nv*56).to_float32_array();var index:=file.get_buffer(ni*4).to_int32_array();file.close()
  var positions:=PackedVector3Array();positions.resize(nv);var normals:=PackedVector3Array();normals.resize(nv)
  var colors:=PackedColorArray();colors.resize(nv);var uv:=PackedVector2Array();uv.resize(nv);var uv2:=PackedVector2Array();uv2.resize(nv)
  for j in nv:
   var k:=j*14;positions[j]=Vector3(flat[k],flat[k+1],flat[k+2]);normals[j]=Vector3(flat[k+3],flat[k+4],flat[k+5])
   colors[j]=Color(flat[k+6],flat[k+7],flat[k+8],flat[k+9]);uv[j]=Vector2(flat[k+10],flat[k+11]);uv2[j]=Vector2(flat[k+12],flat[k+13])
  var a:=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=positions;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_COLOR]=colors;a[Mesh.ARRAY_TEX_UV]=uv;a[Mesh.ARRAY_TEX_UV2]=uv2;a[Mesh.ARRAY_INDEX]=index
  var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
  var err:=ResourceSaver.save(mesh,out.path_join(fname.get_basename()+".res"),ResourceSaver.FLAG_COMPRESS)
  if err!=OK:push_error("Could not write "+fname);quit(2);return
  n+=1
 print("ARCHITECTURAL CELLS ",n);quit()
