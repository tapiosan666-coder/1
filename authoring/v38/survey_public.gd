extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
 var g=load("res://main.tscn").instantiate();root.add_child(g)
 while g.results.is_empty():await process_frame
 g.shoppers_v18.set_enabled(false,true);g.player.set_physics_process(false)
 var stream:Node=g.get_node("V30_Runtime");stream.stream_ready=false
 var buckets:Dictionary={}
 for r:Array in g.read_json("res://source/v38/public-plan.json"):
  var k:=Vector3i(floori(r[3]/30.),roundi(r[2]),floori(r[4]/30.))
  if not buckets.has(k):buckets[k]=[]
  buckets[k].append(r)
 var ok:Array=[];var space:PhysicsDirectSpaceState3D=g.player.get_world_3d().direct_space_state
 var excluded:Array[RID]=[g.player.get_rid()]
 for key in buckets:
  var rows:Array=buckets[key]
  var at:=Vector3(rows[0][3],rows[0][2],rows[0][4])
  g.player.position=at;stream.prepare_position(at);await physics_frame
  for r:Array in rows:
   var a:=Basis(Vector3.UP,r[5]);var elevations:Array[float]=[]
   for u:float in [-.5,0.,.5]:
    for v:float in [-.5,0.,.5]:
     var p:=Vector3(r[3],r[2],r[4])+a*Vector3(u*float(r[6]),0,v*float(r[7]))
     var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.85,p+Vector3.UP*6.2,1,excluded)
     var hit:=space.intersect_ray(ray)
     if hit.is_empty() or hit.normal.y>-.96 or not str(hit.collider.name).begins_with("WorldCollision_"):continue
     elevations.append(hit.position.y)
   if elevations.size()==9 and elevations.max()-elevations.min()<.065:
    ok.append(r+[snappedf(elevations.min(),.001)])
 var f:=FileAccess.open("res://source/v38/public-support.json",FileAccess.WRITE);f.store_string(JSON.stringify(ok));f.close()
 print("PUBLIC V38 supported ",ok.size());g.queue_free();await process_frame;quit()
