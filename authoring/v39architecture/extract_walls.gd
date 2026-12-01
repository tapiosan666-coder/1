extends SceneTree
## Export real faces from the baked normal-mode structural chunks, preserving original transforms and material identity.
var output:FileAccess
var total := 0
var cache := {}
var mat_count := {}
var elevated := []
func _initialize() -> void:call_deferred("run")
func read_data(path:String)->Variant:return JSON.parse_string(FileAccess.get_file_as_string(path))
func visit(n:Node,x:Transform3D) -> void:
 if n is Node3D:x=x*n.transform
 if n is MeshInstance3D and n.mesh and n.visible:
  var mesh:Mesh=n.mesh
  for s in mesh.get_surface_count():
   var m:Material=n.get_active_material(s)
   if not is_instance_valid(m):continue
   var id:=m.resource_path.get_file()
   var shader_path: String=m.shader.resource_path if m is ShaderMaterial and m.shader!=null else ""
   var is_wall:bool="wall_finish" in shader_path
   if m is StandardMaterial3D and m.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and m.shading_mode!=BaseMaterial3D.SHADING_MODE_UNSHADED and m.albedo_texture==null and not m.emission_enabled: is_wall=true
   if not is_wall:continue
   var a:=mesh.surface_get_arrays(s)
   var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var indices:PackedInt32Array=[]
   if a[Mesh.ARRAY_INDEX]!=null:indices=a[Mesh.ARRAY_INDEX]
   var sz:=indices.size() if not indices.is_empty() else vertices.size()
   for j in range(0,sz-2,3):
    var v0:Vector3=x*vertices[j if indices.is_empty() else indices[j]]
    var v1:Vector3=x*vertices[j+1 if indices.is_empty() else indices[j+1]]
    var v2:Vector3=x*vertices[j+2 if indices.is_empty() else indices[j+2]]
    var normal:Vector3=(v2-v0).cross(v1-v0).normalized()
    if absf(normal.y)>.025 or maxf(v0.y,maxf(v1.y,v2.y))-minf(v0.y,minf(v1.y,v2.y))<.60:continue
    output.store_buffer(PackedFloat32Array([v0.x,v0.y,v0.z,v1.x,v1.y,v1.z,v2.x,v2.y,v2.z,normal.x,normal.z,id.trim_prefix("m").to_int()]).to_byte_array())
    mat_count[id]=int(mat_count.get(id,0))+1
    total+=1
 for child in n.get_children():visit(child,x)
func run()->void:
 var args:=OS.get_cmdline_user_args()
 output=FileAccess.open(args[0],FileAccess.WRITE)
 var override:Dictionary={}
 for row in read_data("res://source/v33/prepared-world.json").rows:override[row.id]=row.path
 var zones:Array=read_data("res://assets/v30/world/index.json").zones
 for z in zones:
  if z.tier not in ["shell","interior"]:continue
  var scene:PackedScene=load(override.get(z.id,z.path))
  var node:=scene.instantiate();visit(node,Transform3D.IDENTITY);node.free()
 output.close()
 print("WALL_ARCH_SOURCE ",total," triangles from ",mat_count.size()," materials")
 quit()
