extends SceneTree

## Partition only LOD0. Preserve the distant canopy, exact instance buffers,
## authored placement, materials, shadows and near/far crossover distances.
const DEST := "res://assets/v44/stream/woodland/"
const ORIGINAL := "res://assets/v40/public/greenbelt.scn"
const SPAN := 128.0
var roots := {}
var bounds := {}

func _initialize() -> void:
 if RenderingServer.get_video_adapter_name().is_empty():
  push_error("Run with an actual renderer to preserve native MultiMesh buffers.")
  quit(1)
  return
 var source: Node3D = load(ORIGINAL).instantiate()
 var horizon := Node3D.new()
 horizon.name = "WoodlandHorizon"
 var count := 0
 for node: MultiMeshInstance3D in source.get_children():
  var old := node.multimesh
  var mesh := old.duplicate(false) as MultiMesh
  mesh.mesh = old.mesh
  mesh.buffer = old.buffer
  assert(mesh.buffer.size() == old.buffer.size() and mesh.buffer.size() >= 12 * old.instance_count)
  mesh.custom_aabb = old.custom_aabb
  var placement := node.transform
  var aabb: AABB = placement * old.custom_aabb
  var centre := aabb.get_center()
  var cell := Vector2i(floori(centre.x/SPAN), floori(centre.z/SPAN))
  var holder: Node3D = horizon
  if node.visibility_range_begin < 1.0:
   if not roots.has(cell):
    roots[cell] = Node3D.new()
    roots[cell].name = "WoodlandDetail"
    bounds[cell] = aabb
   else: bounds[cell] = bounds[cell].merge(aabb)
   holder = roots[cell]
  node.owner=null
  source.remove_child(node)
  node.multimesh = mesh
  holder.add_child(node)
  node.owner = holder
  count += old.instance_count
 var index := []
 save(horizon, DEST + "horizon.scn")
 for cell: Vector2i in roots:
  var aabb: AABB = bounds[cell]
  var c := aabb.get_center()
  var path := DEST + "trees_%d_%d.scn" % [cell.x,cell.y]
  save(roots[cell], path)
  # Arrival tests use 24 m; add the remaining LOD0 radius so a close
  # canopy at the edge is available even before the first walking update.
  index.append([path,c.x,c.y,c.z,maxf(aabb.size.x,aabb.size.z)*.5+36.,aabb.size.y*.5+52.,0])
 var out := FileAccess.open(DEST + "index.json", FileAccess.WRITE)
 out.store_string(JSON.stringify(index))
 out.close()
 print("Saved ", index.size(), " woodland cells with original native buffers for ", count, " instances including distant representations")
 source.free()
 quit()

func save(node:Node3D,path:String)->void:
 var scene := PackedScene.new()
 assert(scene.pack(node)==OK)
 assert(ResourceSaver.save(scene,path,ResourceSaver.FLAG_COMPRESS)==OK)
 node.free()
