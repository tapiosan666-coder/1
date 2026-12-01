extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
 var g=load("res://main.tscn").instantiate();root.add_child(g)
 while g.results.is_empty():await process_frame
 var runtime:Node=g.get_node("V30_Runtime");runtime.stream_ready=false
 g.player.set_physics_process(false);g.shoppers_v18.set_enabled(false,true)
 var rows:Array=g.read_json("res://source/v38/greenbelt-plan.json");var result:Array=[]
 var space:PhysicsDirectSpaceState3D=g.player.get_world_3d().direct_space_state;var except:Array[RID]=[g.player.get_rid()]
 var last:=Vector3.INF
 for r:Array in rows:
  var p:=Vector3(r[0],0,r[1])
  if p.distance_squared_to(last)>30.*30.:
   g.player.position=p;runtime.prepare_position(p);await physics_frame;last=p
  var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*2,p-Vector3.UP*.75,1,except))
  if hit.is_empty() or hit.normal.y<.91 or absf(hit.position.y)>.43:continue
  result.append(r+[snappedf(hit.position.y,.001)])
 var f:=FileAccess.open("res://source/v38/greenbelt.json",FileAccess.WRITE);f.store_string(JSON.stringify(result));f.close()
 print("GREENBELT verified ",result.size()," of ",rows.size());g.queue_free();await process_frame;quit()
