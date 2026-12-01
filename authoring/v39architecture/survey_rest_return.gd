extends SceneTree
## This store return is visible on the player view, but the shipping renderer's individual surface is not queryable in a headless triangle survey.
## Only fit confirmed, individually reviewed blind returns, and require a continuous five-height solid wall matching the original shop edge.
func _initialize():call_deferred("run")
func run()->void:
 RenderingServer.set_render_loop_enabled(false)
 var game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 var stream=game.get_node("V30_Runtime");stream.stream_ready=false
 game.player.set_physics_process(false);game.shoppers_v18.set_enabled(false,true)
 var shops:Array=game.read_json("res://source/v37/departments.json")
 var benches:Array=game.read_json("res://source/v38/seating-support.json")
 var measured:=[]
 var evidence:=[]
 for bench:Array in benches:
  if bench[9]!="A2F-017" or absf(float(bench[3])-544.477)>.03:continue
  var shop:Dictionary=shops.filter(func(s):return s.id==bench[9])[0]
  var pos:=Vector3(bench[3],bench[2],bench[4]);var b:=Basis(Vector3.UP,float(bench[5]))
  game.player.position=pos+b.z;stream.prepare_position(pos);await physics_frame
  var space:PhysicsDirectSpaceState3D=game.player.get_world_3d().direct_space_state
  var exclusions:Array[RID]=[game.player.get_rid()]
  var near:=pos+Vector3.UP*1.75
  var center_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(near+b.z*.45,near-b.z*3.,1,exclusions))
  if center_hit.is_empty():continue
  var middle:Vector3=center_hit.position+b.x*.60;middle.y=pos.y
  var edge_ok:=false;var center:=Vector2(middle.x,middle.z)
  for plot:Array in shop.plots:
   var ring:Array=plot[0]
   for i in ring.size():
    var a:=Vector2(ring[i][0],ring[i][1]);var c:=Vector2(ring[(i+1)%ring.size()][0],ring[(i+1)%ring.size()][1])
    if a.distance_squared_to(c)<1.:continue
    var left:=center-Vector2(b.x.x,b.x.z)*4.25;var right:=center+Vector2(b.x.x,b.x.z)*4.25
    if left.distance_to(Geometry2D.get_closest_point_to_segment(left,a,c))<.025 and right.distance_to(Geometry2D.get_closest_point_to_segment(right,a,c))<.025:edge_ok=true
  var entry:=Vector2(shop.entry[0],shop.entry[1]);var left_end:=center-Vector2(b.x.x,b.x.z)*4.25;var right_end:=center+Vector2(b.x.x,b.x.z)*4.25
  var door_clear:=entry.distance_to(Geometry2D.get_closest_point_to_segment(entry,left_end,right_end))
  if not edge_ok or door_clear<4.0:continue
  var samples:=0
  for i in 21:
   var col:=middle+b.x*(8.50*(float(i)/20.-.5))
   for h:float in [.49,1.18,1.98,2.57,3.04]:
    var q:=col+Vector3.UP*h
    var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q+b.z*.24,q-b.z*.24,1,exclusions))
    if hit.is_empty() or not str(hit.collider.name).begins_with("WorldCollision") or hit.normal.dot(b.z)<.994 or q.distance_to(hit.position)>.022:continue
    samples+=1
  if samples!=105:continue
  measured.append([bench[0],bench[1],bench[2],snappedf(middle.x,.001),snappedf(middle.z,.001),bench[5],8.50,.49,3.04,77129,"reviewed-blind-tenant-return"])
  evidence.append({"shop":shop.id,"bench":[pos.x,pos.z],"wall_samples":samples,"samples_expected":105,"door_clearance_m":door_clear,"plotted_return_coincident":edge_ok,"customer_view":"A-2F-rest"})
 var args:=OS.get_cmdline_user_args();var out:=FileAccess.open(args[0],FileAccess.WRITE);out.store_string(JSON.stringify(measured));out.close()
 var logf:=FileAccess.open(args[1],FileAccess.WRITE);logf.store_string(JSON.stringify(evidence));logf.close()
 print("INSPECTED BENCH RETURN ",evidence);game.queue_free();await process_frame;quit(0 if measured.size()==1 else 1)
