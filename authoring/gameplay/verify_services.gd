extends SceneTree
## Revisit the small set of identity routes adjusted around the final retail assets.
func _initialize()->void:call_deferred("run")
func run()->void:
 var args:=OS.get_cmdline_user_args()
 var chosen:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
 var layout:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://source/gameplay/identity-sites.json"))
 var game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 game.player.set_physics_process(false)
 var state:PhysicsDirectSpaceState3D=game.player.get_world_3d().direct_space_state
 var q:=PhysicsShapeQueryParameters3D.new()
 var cap:=CapsuleShape3D.new();cap.radius=.34;cap.height=1.70;q.shape=cap
 q.collision_mask=1;q.exclude=[game.player.get_rid()]
 var result:Array=[];var passed:=true
 for level:String in chosen:
  for index in chosen[level]:
   var id:=int(index);var row:Array=layout.records[id]
   var home:=Vector3(row[0],row[1],row[2]);var track:=Vector3(row[3],0,row[4])
   game.player.position=home;game.get_node("V30_Runtime").prepare_position(home)
   game.get_node("V31_Sales").update_near()
   var district=game.get_node_or_null("V37_Districts")
   if district:
    district.schedule(home)
    while not district.queue.is_empty():district.tick()
   game.get_node("V39_Retail_Services").update_near()
   await physics_frame;await physics_frame
   var blocked_at:=[]
   var steps:=maxi(1,ceili(track.length()/.5))
   for i in range(steps+1):
    var pos:=home+track*float(i)/float(steps)
    var support:=state.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.19,pos-Vector3.UP*.19,1,q.exclude))
    q.transform=Transform3D(Basis.IDENTITY,pos+Vector3.UP*.88)
    var obstacles:=state.intersect_shape(q,1)
    if support.is_empty() or support.normal.y<.94 or not obstacles.is_empty():
     blocked_at.append({"phase":i,"floor":not support.is_empty(),"body":str(obstacles[0].collider.name) if not obstacles.is_empty() else ""})
   passed=passed and blocked_at.is_empty()
   result.append({"id":id,"level":level,"sample_count":steps+1,"problems":blocked_at})
 var f=FileAccess.open(args[1],FileAccess.WRITE);f.store_string(JSON.stringify({"pass":passed,"method":"Resident v39 floor, furnishings and body clearance in normal streamed mall. Capsule checks at half-metre intervals.","results":result}," "));f.close()
 print("V39_IDENTITY_SERVICE_PHYSICS ",passed," ",result.size())
 game.queue_free();await process_frame;quit(0 if passed else 2)
