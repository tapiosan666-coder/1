extends SceneTree
## Run in an isolated user profile. Tests the live mall's actors and identity game.
var game
var result:={}
var out:=OS.get_environment("CAST_QA")
func _initialize():
 RenderingServer.set_render_loop_enabled(false)
 run.call_deferred()
func tick(count:int):
 for n in count:await physics_frame
func run():
 var boot:=Time.get_ticks_msec()
 game=load("res://main.tscn").instantiate()
 root.add_child(game)
 current_scene=game
 while not is_instance_valid(game.identity_game) or not game.identity_game.ready_game:await process_frame
 result.boot_to_rules_ms=Time.get_ticks_msec()-boot
 game.player.set_physics_process(false)
 game.mall_presentation.finish_arrival()
 var mode=game.identity_game
 mode.suppress_saves=true
 result.entered=mode.enter_run(true,29851)
 result.identities=mode.crowd.rows.size()
 result.regular_shoppers=game.shoppers_v18.rows_by_id.size()
 var truth:int=mode.run.true_id
 var camera:Camera3D=game.player.camera
 var p:=Vector3(334.,0,-45.4)
 var candidates:Array=mode.nearby(p,22.)
 candidates.sort_custom(func(a,b):return mode.person_position(a).distance_squared_to(p)<mode.person_position(b).distance_squared_to(p))
 var id:int=candidates[0]
 var target:Vector3=mode.person_position(id)
 var eye:=target+Vector3(-1.4,1.65,-4.0)
 game.apply_interactive_camera_pose({"eye":[eye.x,eye.y,eye.z],"look":[target.x,target.y+1.1,target.z]})
 await game.get_node("V30_Runtime").settle()
 var near_peak:=0
 for n in 240:
  await physics_frame
  near_peak=maxi(near_peak,mode.crowd.close_cast.live.size())
 result.promoted_near_targets=near_peak
 result.cap=mode.crowd.close_cast.limit
 var original_positions:PackedVector3Array=mode.crowd.homes.duplicate()
 var target_clock:float=mode.crowd.clock
 mode.crowd.set_process(false)
 var location:Vector3=mode.person_position(id)
 var retained:int=mode.run.eliminated.count(1)
 game.shoppers_v18.set_enabled(false,true)
 mode.clear_lock()
 mode.crowd.refresh_visibility(p+Vector3(150,0,0),camera)
 mode.crowd.render_near(p+Vector3(150,0,0))
 result.high_detail_after_leave=mode.crowd.close_cast.live.size()
 game.shoppers_v18.set_enabled(true,true)
 mode.crowd.refresh_visibility(eye,camera);mode.crowd.render_near(eye)
 result.identity_invariant=(truth==mode.run.true_id and original_positions==mode.crowd.homes and mode.person_position(id).is_equal_approx(location) and target_clock==mode.crowd.clock and retained==mode.run.eliminated.count(1))
 var scan_id:=id if id!=truth else int(candidates[1])
 for strike in mode.run.required_hits():result.scan_result=mode.resolve(scan_id,0)
 result.scanned_cleared=bool(mode.run.eliminated[scan_id])
 mode.crowd.set_process(true)
 await tick(65)
 result.cleared_stays_hidden=not mode.crowd.close_cast.live.has(scan_id)
 mode.leave_run()
 result.stairs=await stairs()
 result.complete=true
 var file:=FileAccess.open(out,FileAccess.WRITE)
 file.store_string(JSON.stringify(result,"  "));file.close()
 print("CAST_QA ",JSON.stringify(result))
 game.queue_free();await process_frame;await process_frame;quit()
func stairs()->Dictionary:
 var route:Dictionary={}
 for r:Dictionary in game.read_json("res://source/physical-routes-v11.json"):
  if r.id=="A-A-KW-STAIR-0-UP":route=r;break
 var p:Vector3=game.v3(route.points[1])
 game.apply_interactive_camera_pose({"eye":[p.x+1.,p.y+1.65,p.z+3.8],"look":[p.x-2.,p.y+1.,p.z]})
 await game.get_node("V30_Runtime").settle()
 var director=game.shoppers_v18.find_children("*","",false,false).filter(func(n):return n.get_script()!=null and n.get_script().resource_path.ends_with("stair_walkers.gd"))[0]
 for i in 300:
  if director.actor!=null:break
  await physics_frame
 if director.actor==null:return {"spawn":false}
 var a=director.actor
 var low:float=a.position.y
 var peak:float=low
 var fell:=false
 var returned:=false
 var steps:=0
 var top:float=game.v3(route.points[-1]).y
 var reached:=false
 var support_ticks:=0
 for i in 6300:
  await physics_frame
  if not is_instance_valid(a):break
  peak=maxf(peak,a.position.y);steps+=1
  if a.is_on_floor():support_ticks+=1
  if a.position.y<low-.35:fell=true;break
  if peak>=top-.20:reached=true
  if reached and a.position.y<low+.18:
   returned=true;break
 return {"spawn":true,"route":route.id,"base_m":low,"destination_m":top,"highest_m":peak,"landed_up":reached,"returned_down":returned,"fell":fell,"ticks":steps,"supported_ticks":support_ticks}
