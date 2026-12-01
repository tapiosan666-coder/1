extends SceneTree
var points:Array=[]
var coverage:Dictionary={}
func _initialize()->void:call_deferred("run")
func data(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
func mesh_sample(mesh:Mesh,xf:Transform3D,over:Material,rows:Array)->void:
 var box:AABB=(xf*mesh.get_aabb()).grow(.13)
 var subset:Array=[]
 for r:Dictionary in rows:
  if box.intersects(r.bounds):subset.append(r)
 if subset.is_empty():return
 for surf in mesh.get_surface_count():
  var mat:Material=over if over!=null else mesh.surface_get_material(surf)
  if mat==null:continue
  var arr:Array=mesh.surface_get_arrays(surf)
  var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  var n:=idx.size() if not idx.is_empty() else v.size()
  for i:int in range(0,n-2,3):
   var a:=i if idx.is_empty() else idx[i]
   var b:=i+1 if idx.is_empty() else idx[i+1];var c:=i+2 if idx.is_empty() else idx[i+2]
   var av:Vector3=xf*v[a];var bv:Vector3=xf*v[b];var cv:Vector3=xf*v[c]
   if absf(av.y-bv.y)>.003 or absf(av.y-cv.y)>.003:continue
   if (cv-av).cross(bv-av).y<.00004:continue
   var bbox:=Rect2(Vector2(av.x,av.z),Vector2.ZERO).expand(Vector2(bv.x,bv.z)).expand(Vector2(cv.x,cv.z)).grow(.001)
   for r:Dictionary in subset:
    if mat.resource_path!=r.mat or absf(av.y-r.y)>.0012 or not bbox.intersects(r.rect):continue
    coverage[r.id].append([av.x,av.z,bv.x,bv.z,cv.x,cv.z])
func run()->void:
 var finishes:Dictionary=data("res://source/v40_stream/es_floor_finishes.json")
 for row:Dictionary in data("res://source/v40_stream/es_floor_surfaces.json"):
  if not finishes.has(row.id):continue
  var f:Dictionary=finishes[row.id];var x:float=row.anchor[0];var z:float=row.anchor[1];var y:float=row.y+f.height_m
  var rect:=Rect2(x-16,z-16,32,32)
  coverage[row.id]=[]
  points.append({"id":row.id,"mat":f.material,"y":y,"rect":rect,"bounds":AABB(Vector3(x-16,y-.04,z-16),Vector3(32.,.08,32.))})
 var override:Dictionary=data("res://assets/v40/stream/world-overrides.json")
 var clean:Dictionary=data("res://source/v40_stream/clean.json").rows
 var moves:Dictionary=data("res://assets/v40/stream/es_cells/index.json")
 var prep:Dictionary={}
 for row:Dictionary in data("res://source/v33/prepared-world.json").rows:prep[row.id]=row.path
 for z:Dictionary in data("res://assets/v30/world/index.json").zones:
  if z.tier not in ["shell","detail"]:continue
  var subs:Array=[]
  for r:Dictionary in points:
   if r.rect.intersects(Rect2(z.x*48,z.z*48,48.,48.)):subs.append(r)
  if subs.is_empty():continue
  var path:String=override.get(z.id,prep.get(z.id,z.path))
  if clean.has(z.id):
   var proof:Array=clean[z.id]
   if path==z.path or path==proof[0]:path=proof[1] if not str(proof[1]).is_empty() else proof[0]
  path=moves.get(z.id,path)
  var scene=load(path)
  if scene==null:continue
  var here=scene.instantiate()
  for item in here.get_children():
   if not item is VisualInstance3D or not item.visible:continue
   if item is MeshInstance3D and item.mesh!=null:mesh_sample(item.mesh,item.transform,item.material_override,subs)
   elif item is MultiMeshInstance3D and item.multimesh and item.multimesh.mesh!=null:
    var bounds:AABB=(item.transform*item.get_aabb()).grow(.14)
    var hits:=false
    for r:Dictionary in subs:
     if bounds.intersects(r.bounds):hits=true;break
    if not hits:continue
    for j:int in item.multimesh.instance_count:
     mesh_sample(item.multimesh.mesh,item.transform*item.multimesh.get_instance_transform(j),item.material_override,subs)
  here.free()
 var args:=OS.get_cmdline_user_args()
 if args.size()!=1:push_error("Specify the output JSON path after --");quit(2);return
 FileAccess.open(args[0],FileAccess.WRITE).store_string(JSON.stringify(coverage))
 print("FINISH_COVERAGE ",coverage.size());quit()
