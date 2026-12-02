extends SceneTree
## Exercise the new installation alone, so a failed sweep names its actual asset.
## Godot --headless --script res://authoring/v40/density/check_npc_paths.gd -- /path/to/result.json
var space:PhysicsDirectSpaceState3D
var capsule:=PhysicsShapeQueryParameters3D.new()
var failures:Array=[]
var queries:=0

func _initialize()->void:
 call_deferred("run")

func v(p:Array)->Vector3:
 return Vector3(p[0],p[1],p[2])

func test_segment(id, start:Vector3, end:Vector3)->void:
 queries+=1
 capsule.transform=Transform3D(Basis.IDENTITY,start+Vector3.UP*.92)
 capsule.motion=Vector3.ZERO
 var contact:=space.intersect_shape(capsule,1)
 var t:=0.
 if contact.is_empty():
  if start.is_equal_approx(end):return
  capsule.motion=end-start
  var fraction:=space.cast_motion(capsule)
  if fraction[0]>=1.:return
  t=minf(1.,fraction[1]+.001)
  capsule.transform.origin=start.lerp(end,t)+Vector3.UP*.92
  capsule.motion=Vector3.ZERO
  contact=space.intersect_shape(capsule,1)
 var asset:=""
 if not contact.is_empty():
  var node:Node=contact[0].collider
  while node!=null and asset.is_empty():
   asset=node.scene_file_path
   node=node.get_parent()
 failures.append({"id":id,"asset":asset,"fraction":t,"point":[start.lerp(end,t).x,start.y,start.lerp(end,t).z]})

func run()->void:
 var assembly:=Node3D.new()
 root.add_child(assembly)
 var cells:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v40/density/cells.json"))
 for catalog:String in preload("res://district_stream_v37.gd").GALLERY_CATALOGS:
  cells.append_array(JSON.parse_string(FileAccess.get_file_as_string(catalog)))
 for row:Array in cells:
  var scene:PackedScene=load(row[0])
  if scene==null:quit(2);return
  assembly.add_child(scene.instantiate())
 for i in 3:await physics_frame
 space=assembly.get_world_3d().direct_space_state
 var shape:=CapsuleShape3D.new()
 shape.height=1.78
 shape.radius=.31
 capsule.shape=shape
 capsule.collision_mask=1
 var population:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://source/gameplay/identity-sites.json"))
 for id in population.records.size():
  var r:Array=population.records[id]
  var start:=Vector3(r[0],r[1],r[2])
  test_segment(id,start,start+Vector3(r[3],0,r[4]))
 var people:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://source/v19/shoppers.json"))
 for person:Dictionary in people.people:
  var points:Array=[]
  if person.has("route") and not person.route.is_empty():
   points=person.route
  elif person.has("path") and not person.path.is_empty():
   points=person.path
  elif person.has("seat_point"):
   points=[person.home_point,person.stand_point,person.seat_point]
  elif person.has("home_point"):
   points=[person.home_point,person.p]
  else:points=[person.p]
  for i in points.size():
   test_segment(person.id,v(points[i]),v(points[mini(i+1,points.size()-1)]))
 var args:=OS.get_cmdline_user_args()
 var file:=FileAccess.open(args[0] if not args.is_empty() else "user://fitout-paths.json",FileAccess.WRITE)
 file.store_string(JSON.stringify({"identity_records":population.records.size(),"shopping_visitors":people.people.size(),"cells":cells.size(),"capsule_sweeps_or_overlap_checks":queries,"failures":failures,"scope":"Godot physics sweeps against the added district fixtures, with pre-existing architecture excluded."}," "))
 file.close()
 print("SHOPPING_PATH_QA ",queries," checks; ",failures.size()," blocked")
 quit(0 if failures.is_empty() else 1)
