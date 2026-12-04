extends SceneTree

## Split expensive, spatially broad display batches along real shop depth.
## Retain the original per-instance transform, colour, custom data, materials
## and physical fixtures; bounded bays permit renderer frustum/occlusion tests.
const SOURCE := "res://assets/v40retail/sales/"
const TARGET := "res://assets/v44/stream/shop-bays/"
var bay_bounds:Dictionary={}
var report := {"scanned":0,"split_batches":0,"source_instances":0,"result_instances":0,"written_parts":0}
func _initialize()->void:call_deferred("run")

func run()->void:
 if RenderingServer.get_video_adapter_name().is_empty():quit(2);return
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET))
 var shop_data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"manifest.json"))
 var entries:Dictionary={}
 for row:Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://source/v32/sales-design.json")).stores:
  entries[row.id]=Vector3(row.entry[0],row.entry[1],row.entry[2])
 var paths:Dictionary={}
 for id:String in shop_data.stores:
  var section_paths:Array=[]
  var changed:=false
  var parts:int=shop_data.stores[id].parts
  for i in parts:
   var source:=SOURCE+id+"-%02d.scn"%i
   if i==0 and id in ["A1F-021","A1F-046","B1-010"]:source="res://assets/v40/density/retail/legacy/"+id+"-00.scn"
   var native:PackedScene=load(source) as PackedScene
   var state:=native.get_state()
   var mm:=false
   for k in state.get_node_count():
    if state.get_node_type(k)==&"MultiMeshInstance3D":mm=true;break
   if not mm:
    section_paths.append(source);continue
   var root:=native.instantiate() as Node3D
   var split_count:int=report.split_batches
   var displays:Dictionary={}
   var entry:Vector3=entries[id]
   for child:Node in root.get_children():
    if not child is MultiMeshInstance3D or child.get_child_count()>0:continue
    if not slice_batch(child,entry,displays):continue
    child.free()
   if split_count==int(report.split_batches):
    section_paths.append(source)
   else:
    changed=true
    if root.get_child_count():
     var keep:=TARGET+id+"-%02d-base.scn"%i
     pack(root,keep)
     section_paths.append(keep)
    var keys:=displays.keys()
    keys.sort()
    for depth:int in keys:
     var part:String=TARGET+id+"-%02d-%02d.scn"%[i,depth]
     var display:Node3D=displays[depth]
     var bounds:AABB=display.get_child(0).transform*display.get_child(0).get_aabb()
     for item:MultiMeshInstance3D in display.get_children():bounds=bounds.merge(item.transform*item.get_aabb())
     var centre:=bounds.get_center()
     bay_bounds[part]=[centre.x,centre.z,Vector2(bounds.size.x,bounds.size.z).length()*.5]
     pack(display,part)
     section_paths.append(part)
     display.free()
   root.free()
  if changed:paths[id]=section_paths
  report.scanned+=1
 var out:=FileAccess.open(TARGET+"index.json",FileAccess.WRITE)
 out.store_string(JSON.stringify({"paths":paths,"bounds":bay_bounds,"stats":report}));out.close()
 print("SHOP_BAYS ",paths.size()," shops ",report)
 assert(report.source_instances==report.result_instances)
 quit()

func slice_batch(node:MultiMeshInstance3D,entry:Vector3,displays:Dictionary)->bool:
 var mm:=node.multimesh
 if mm==null or mm.mesh==null or mm.instance_count<8 or mm.visible_instance_count>=0:return false
 var tris:=0
 if mm.mesh is ArrayMesh:
  for i in mm.mesh.get_surface_count():tris+=maxi(mm.mesh.surface_get_array_len(i),mm.mesh.surface_get_array_index_len(i))/3
 if tris*mm.instance_count<11000:return false
 var all:PackedFloat32Array=mm.buffer
 var stride:=all.size()/mm.instance_count
 if stride<12:return false
 var groups:Dictionary={}
 for i in mm.instance_count:
  var transform:Transform3D=node.transform*mm.get_instance_transform(i)
  var p:Vector3=transform*mm.mesh.get_aabb().get_center()
  # Seven-metre depth bands would split many facing fixtures. Sixteen
  # metres keeps an aisle of stock together and preserves instancing.
  var depth:=floori(Vector2(p.x-entry.x,p.z-entry.z).length()/16.)
  if not groups.has(depth):groups[depth]=[]
  groups[depth].append(i)
 if groups.size()<2:return false
 for depth:int in groups:
  if not displays.has(depth):
   displays[depth]=Node3D.new()
   displays[depth].name="DisplayBay%d"%depth
  var copy:=node.duplicate() as MultiMeshInstance3D
  copy.owner=null
  var instances:Array=groups[depth]
  var batch:=MultiMesh.new()
  batch.transform_format=mm.transform_format
  batch.use_colors=mm.use_colors
  batch.use_custom_data=mm.use_custom_data
  batch.mesh=mm.mesh
  batch.instance_count=instances.size()
  var subset:=PackedFloat32Array()
  subset.resize(instances.size()*stride)
  var bounds:AABB
  for j in instances.size():
   var old:int=instances[j]
   for k in stride:subset[j*stride+k]=all[old*stride+k]
   var extent:AABB=mm.get_instance_transform(old)*mm.mesh.get_aabb()
   bounds=extent if j==0 else bounds.merge(extent)
  batch.buffer=subset
  batch.custom_aabb=bounds.grow(.05)
  copy.multimesh=batch
  copy.custom_aabb=AABB()
  # Original range used the original batch centre. Never drop a bay
  # sooner merely because its new centre lies farther from the player.
  if copy.visibility_range_end>0.:
   var offset:Vector3=node.transform.basis*(bounds.get_center()-mm.get_aabb().get_center())
   copy.visibility_range_end+=offset.length()
  displays[depth].add_child(copy)
  copy.owner=displays[depth]
  report.result_instances+=instances.size()
 report.source_instances+=mm.instance_count
 report.split_batches+=1
 return true

func pack(root:Node3D,path:String)->void:
 root.scene_file_path=""
 var scene:=PackedScene.new()
 assert(scene.pack(root)==OK)
 assert(ResourceSaver.save(scene,path,ResourceSaver.FLAG_COMPRESS)==OK)
 report.written_parts+=1
