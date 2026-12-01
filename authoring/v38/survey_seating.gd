extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
 var g=load("res://main.tscn").instantiate();root.add_child(g)
 while g.results.is_empty():await process_frame
 g.shoppers_v18.set_enabled(false,true);g.player.set_physics_process(false)
 var runtime:Node=g.get_node("V30_Runtime");runtime.stream_ready=false
 var confirmed:Array=[];var rows:Array=g.read_json("res://source/v38/seating-plan.json")
 var space:PhysicsDirectSpaceState3D=g.player.get_world_3d().direct_space_state
 var except:Array[RID]=[g.player.get_rid()]
 var test:=PhysicsShapeQueryParameters3D.new();var shape:=BoxShape3D.new();test.exclude=except;test.shape=shape;test.collision_mask=1
 for row:Array in rows:
  var p:=Vector3(row[3],row[2],row[4]);var a:=Basis(Vector3.UP,row[5])
  g.player.position=p;runtime.prepare_position(p);await physics_frame
  var floors:Array[float]=[]
  for u:float in [-.48,0.,.48]:
   for v:float in [-.48,0.,.48,1.52]:
    var q:=p+a*Vector3(u*float(row[6]),0,v*float(row[7]))
    var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*1.26,q-Vector3.UP*.22,1,except))
    if hit.is_empty() or hit.normal.y<.985 or absf(hit.position.y-q.y)>.16:continue
    floors.append(hit.position.y)
  if floors.size()!=12 or floors.max()-floors.min()>.043:continue
  var ground:float=floors.max();shape.size=Vector3(3.92,2.25,1.57)
  test.transform=Transform3D(a,Vector3(p.x,ground+1.18,p.z))
  if not space.intersect_shape(test,1).is_empty():continue
  shape.size=Vector3(3.85,1.94,2.12)
  test.transform=Transform3D(a,Vector3(p.x,ground+1.025,p.z)+a*Vector3(0,0,1.84))
  if not space.intersect_shape(test,1).is_empty():continue
  confirmed.append(row+[snappedf(ground,.001)])
 var f:=FileAccess.open("res://source/v38/seating-support.json",FileAccess.WRITE);f.store_string(JSON.stringify(confirmed));f.close()
 print("RESTING BAYS supported ",confirmed.size()," of ",rows.size());g.queue_free();await process_frame;quit()
