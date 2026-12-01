extends SceneTree
func _initialize():
 var bounds:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://source/v39retail/host-bounds.json"))
 var assemblies:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v36/spawn-sales/verified.json"))
 var failure:Array=[];var meshes:=0;var stores:Dictionary={}
 for k:String in bounds:
  var m:=load("res://assets/v36/studios/"+k+".res") as Mesh
  var b:=m.get_aabb();var lo:Array=bounds[k][0];var hi:Array=bounds[k][1]
  var region:=AABB(Vector3(lo[0],lo[1],lo[2]),Vector3(hi[0]-lo[0],hi[1]-lo[1],hi[2]-lo[2]))
  if not region.grow(.002).encloses(b) or m.get_surface_count()==0:failure.append(k)
  var print_ok:=false
  for i in m.get_surface_count():
   var mat:=m.surface_get_material(i)
   if mat!=null and mat.resource_path=="res://assets/v39retail/print.tres":
    if not mat is ShaderMaterial or mat.get_shader_parameter("editions").get_width()<256:failure.append(k+" / texture empty")
    print_ok=true
  meshes+=1
 for k:String in assemblies.stores:
  var deps:=ResourceLoader.get_dependencies(assemblies.stores[k].file)
  var used:Array=[]
  for dep:String in deps:
   if dep.contains("assets/v36/studios/"):used.append(dep)
  var expected:Array=[]
  for path:String in assemblies.stores[k].files:
   if path.contains("/studios/"):expected.append(path)
  var matched:=0
  for path:String in expected:
   for dep:String in used:
    if dep.ends_with(path):matched+=1;break
  if matched!=expected.size():failure.append(k+" / lost dependency")
  stores[k]=[matched,expected.size()]
 print(JSON.stringify({"cases":meshes,"fail":failure,"prepared_sales_refs":stores}))
 quit(0 if failure.is_empty() else 1)
