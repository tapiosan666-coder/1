extends SceneTree
## Read the real UV-mapped sign faces from the active world-cell paths.
## Use scene state, so the survey never activates physics or alters the mall.
const CATALOG="res://source/v17/brands.json"
const MATERIALS="res://assets/v30/world/materials/"
var sign_mats: Dictionary={}
var faces: Dictionary={}
func read(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
func gather(mesh:Mesh,pose:Transform3D,override:Material,b):
 for i:int in mesh.get_surface_count():
  var m:Material=override if override!=null else mesh.surface_get_material(i)
  if not is_instance_valid(m) or not sign_mats.has(m.resource_path):continue
  var page:int=sign_mats[m.resource_path]
  var arr:Array=mesh.surface_get_arrays(i)
  var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
  var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var indices:=PackedInt32Array() if arr[Mesh.ARRAY_INDEX]==null else PackedInt32Array(arr[Mesh.ARRAY_INDEX])
  var count:int=indices.size() if not indices.is_empty() else verts.size()
  for j:int in range(0,count-2,3):
   var a:int=indices[j] if not indices.is_empty() else j
   var c:int=indices[j+1] if not indices.is_empty() else j+1
   var d:int=indices[j+2] if not indices.is_empty() else j+2
   var mid:Vector2=(uv[a]+uv[c]+uv[d])/3.
   var slot:int=page*64+floori(mid.x*4.)+4*floori(mid.y*16.)
   if slot<0 or slot>=b.size():continue
   var id:String=b[slot].store_id
   var center:=Vector3(b[slot].sign_position[0],b[slot].sign_position[1],b[slot].sign_position[2])
   var points:PackedVector3Array=PackedVector3Array([pose*verts[a],pose*verts[c],pose*verts[d]])
   if center.distance_to((points[0]+points[1]+points[2])/3.)>6.:continue
   if not faces.has(id):faces[id]=[]
   for p in points:
    var xyz:Array=[snappedf(p.x,.0001),snappedf(p.y,.0001),snappedf(p.z,.0001)]
    if xyz not in faces[id]:faces[id].append(xyz)
func run()->void:
 if DisplayServer.get_name()=="headless":
  push_error("Use a rendering device to read packed MultiMesh transforms.");quit(2);return
 RenderingServer.set_render_loop_enabled(false)
 var out:String=OS.get_cmdline_user_args()[0]
 var b:Array=read(CATALOG)
 for k in DirAccess.get_files_at(MATERIALS):
  for x in ResourceLoader.get_dependencies(MATERIALS+k):
   if "v17/signs/brands-" in x:sign_mats[MATERIALS+k]=x.split("brands-")[1].to_int()
 var sign_meshes:Dictionary={}
 var mesh_dir:="res://assets/v30/world/meshes/"
 for file in DirAccess.get_files_at(mesh_dir):
  for dep in ResourceLoader.get_dependencies(mesh_dir+file):
   if sign_mats.has(dep.get_slice("::",dep.get_slice_count("::")-1)):
    sign_meshes[mesh_dir+file]=true
    break
 var clean:Dictionary=read("res://source/v40_stream/clean.json").rows
 var moves:Dictionary=read("res://assets/v40/stream/es_cells/index.json")
 var count:=0
 for id in clean:
  var paths:Array=clean[id]
  var path:String=moves.get(id,paths[0] if str(paths[1])=="" else paths[1])
  var deps:PackedStringArray=ResourceLoader.get_dependencies(path)
  var relevant:=false
  for v in deps:
   var ref:=v.get_slice("::",v.get_slice_count("::")-1)
   if sign_mats.has(ref) or sign_meshes.has(ref):relevant=true;break
  if not relevant:continue
  var scene:PackedScene=load(path)
  var world:Node3D=scene.instantiate()
  for item in world.find_children("*","VisualInstance3D",true,false):
   var pose:Transform3D=item.transform
   var parent=item.get_parent()
   while parent!=null:
    if parent is Node3D:pose=parent.transform*pose
    parent=parent.get_parent()
   if item is MeshInstance3D and item.mesh:gather(item.mesh,pose,item.material_override,b)
   elif item is MultiMeshInstance3D and item.multimesh and item.multimesh.mesh:
    for k in item.multimesh.instance_count:gather(item.multimesh.mesh,pose*item.multimesh.get_instance_transform(k),item.material_override,b)
  world.free()
  count+=1
 var f:=FileAccess.open(out,FileAccess.WRITE)
 f.store_string(JSON.stringify(faces));f.close()
 print("NAMEBOARD SURVEY ",faces.size()," tenants, ",count," final-world cells.")
 quit()
func _initialize()->void:call_deferred("run")
