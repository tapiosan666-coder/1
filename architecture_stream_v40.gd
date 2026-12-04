extends "res://architecture_v32.gd"

## The same source-generated mesh arrays, navigation regions, collision faces
## and authored links as v32. Packed ahead of time to avoid parsing 10.8 MB of
## JSON and building triangles on entry to the B escalator hall.
func setup_baked(g,room:Node3D,rules:Resource)->void:
 game=g
 name="V32_Architecture"
 native_render=RenderingServer.get_video_adapter_name()!=""
 data=rules.get_meta("data")
 planes=rules.get_meta("planes")
 finish_offset=rules.get_meta("finish_offset")
 floor_mesh=room.get_node("FinishedCentralFloor")
 if room.get_parent()!=self:add_child(room)

func apply_chunk(chunk:Node)->void:
 if not is_instance_valid(floor_mesh) or chunk.has_meta("v32_core"):return
 # Test compound bounds before iterating individual stock transforms. Many
 # batches contain hundreds of repeats in unrelated wings.
 for node in chunk.find_children("*","",true,false):
  if node is GeometryInstance3D and native_render:
   if not (node is MultiMeshInstance3D or node is MeshInstance3D):continue
   var bounds:AABB=node.global_transform*node.get_aabb()
   if not may_touch_core(bounds):continue
   # Reuse original clipping/replacement code for exactly the instances that
   # can intersect the authored B opening.
   var parent:Node=node.get_parent()
   var staging:=Node3D.new()
   parent.add_child(staging)
   node.reparent(staging,false)
   super.apply_chunk(staging)
   for part in staging.get_children():part.reparent(parent,false)
   staging.free()
  elif node is CollisionShape3D and node.shape is ConcavePolygonShape3D:
   node.shape=shape_for(node.shape,node.global_transform)
 chunk.set_meta("v32_core",true)

func may_touch_core(b:AABB)->bool:
 return b.end.x>=-223 and b.position.x<=-160 and b.end.z>=-31 and b.position.z<=3 and b.end.y>=-.5 and b.position.y<=17.8
