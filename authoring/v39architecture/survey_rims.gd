extends SceneTree
func _initialize():call_deferred("run")
func run()->void:
 RenderingServer.set_render_loop_enabled(false)
 var g=load("res://main.tscn").instantiate();root.add_child(g)
 while g.results.is_empty():await process_frame
 var st:Node=g.get_node("V30_Runtime");st.stream_ready=false
 g.player.set_physics_process(false);g.shoppers_v18.set_enabled(false,true)
 var ignore:Array[RID]=[g.player.get_rid()];var space:PhysicsDirectSpaceState3D=g.player.get_world_3d().direct_space_state
 var dir:String=OS.get_cmdline_user_args()[0];var accepted:Array=[];var groups:Dictionary={}
 var last:=Vector3.INF
 for row:Array in JSON.parse_string(FileAccess.get_file_as_string(dir+"/rim-options.json")):
  var key:String=row[0]+row[1]+row[2]
  if groups.get(key,0)>=2:continue
  var p:=Vector3(row[3],row[5],row[4]);var b:=Basis(Vector3.UP,row[6]);var used:=false
  for earlier:Array in accepted:
   if earlier[2]==row[2] and Vector2(p.x,p.z).distance_to(Vector2(earlier[3],earlier[4]))<13.5:used=true;break
  if used:continue
  if p.distance_squared_to(last)>20.*20. or absf(last.y-p.y)>1.:
   g.player.position=p;st.prepare_position(p);await physics_frame;last=p
  var heights:Array[float]=[]
  for x:float in [-1.85,1.85]:
   for z:float in [-.36,.24]:
    var q:=p+b*Vector3(x,0,z);var h:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q-Vector3.UP*.85,q+Vector3.UP*.12,1,ignore))
    if not h.is_empty() and h.normal.y<-.95 and str(h.collider.name).begins_with("WorldCollision_"):heights.append(snappedf(h.position.y,.001))
  if heights.size()!=4 or heights.max()-heights.min()>.08:continue
  var clear:=true
  for x:float in [-1.55,0.,1.55]:
   for z:float in [1.60,2.12]:
    var q:=p+b*Vector3(x,0,z);var h:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q-Vector3.UP*.39,q-Vector3.UP*2.8,1,ignore))
    if not h.is_empty():clear=false;break
  if clear:accepted.append(row+[heights]);groups[key]=int(groups.get(key,0))+1
 var f:=FileAccess.open(dir+"/rims.json",FileAccess.WRITE);f.store_string(JSON.stringify(accepted));f.close();print("VERIFIED SLAB EDGE SUPPORTS ",accepted.size());g.queue_free();await process_frame;quit()
