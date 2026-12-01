extends SceneTree
func _initialize():call_deferred("run")
func run():
 var args:=OS.get_cmdline_user_args()
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 while g.results.is_empty():await process_frame
 var integration:Node=g.get_node("V39_Retail_Services")
 var stream:Node=g.get_node("V30_Runtime");stream.stream_ready=false
 g.shoppers_v18.set_enabled(false,true);g.player.set_physics_process(false)
 var rows:Array=g.read_json("res://source/v39retail/stations.json");var out:Array=[];var previous:=Vector3.INF
 var world:PhysicsDirectSpaceState3D=g.player.get_world_3d().direct_space_state
 var req:=PhysicsShapeQueryParameters3D.new();var cap:=CapsuleShape3D.new();cap.radius=.28;cap.height=1.72;req.shape=cap;req.collision_mask=1
 var exc:Array[RID]=[g.player.get_rid()];req.exclude=exc;var floor_errors:=0;var occupied:=0;var unavailable:=0
 for site:Dictionary in rows:
  var at:Vector3=g.v3(site.stand)
  if at.distance_squared_to(previous)>8.*8. or absf(at.y-previous.y)>.5:
   g.player.position=at;stream.prepare_position(at);integration.update_near();await physics_frame;previous=at
  var surface:=world.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.25,at-Vector3.UP*.30,1,exc))
  var bad_ground:bool=surface.is_empty() or surface.normal.y<.97 or absf(surface.position.y-at.y)>.15
  req.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.89)
  var hits:=world.intersect_shape(req,1);var collider:="" if hits.is_empty() else str(hits[0].collider.name)
  var serving:bool=integration.live.has(site.index)
  if not serving:
   g.player.position=at;integration.update_near();await physics_frame
   serving=integration.live.has(site.index);previous=at
  if bad_ground:floor_errors+=1
  if not collider.is_empty():occupied+=1
  if not serving:unavailable+=1
  if bad_ground or not collider.is_empty() or not serving:out.append({"id":site.id,"index":site.index,"ground_failure":bad_ground,"obstructed_by":collider,"render_node_installed":serving})
 var result:={"stations":rows.size(),"supported_customers":rows.size()-floor_errors,"unobstructed_customer_capsules":rows.size()-occupied,"installed_nodes":rows.size()-unavailable,"flags":out,"human_playtest":false}
 var f:=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(result));f.close()
 print("V39_RETAIL_ACCESS ",rows.size()," flagged ",out.size())
 g.queue_free();await process_frame;quit()
