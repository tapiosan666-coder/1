extends SceneTree
## Headless regression of the normal main scene: activity states, F12 backing
## switch, tenancy/identity preservation, CPU scheduling and occupied terraces.
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
 for i in n:await process_frame
func run()->void:
 var game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 if game.results.get("startup_failed",false):quit(2);return
 var life=game.get_node("VisitorLifeV42")
 game.player.set_physics_process(false)
 var doc={"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),
  "device":RenderingServer.get_video_adapter_name(),"method":"Production main scene, automated visits, then fixed-delta activity updates. F12 backing controller toggled via its public method. CPU fields exclude unrelated mall management and rendering.",
  "old_ordinary_shoppers":game.shoppers_v18.data.people.size(),"hunt_ids":game.read_json("res://source/gameplay/identity-sites.json").records.size(),
  "runs":[],"pass":true}
 for p:Vector3 in [Vector3(361.45,5.6,-45.2),Vector3(18.9,10.96,8.4),Vector3(-14.5,-5.27,24.),Vector3(42.1,.88,-334.2),Vector3(347.2,16.48,-42.6)]:
  game.player.position=p;game.player.velocity=Vector3.ZERO
  await frames(40)
  # Advance both walking and transaction cycles; do not equate this with
  # human walking or hardware graphics performance.
  life.record_performance_poses=true
  var held_positions:Dictionary={};var clips:Dictionary={};var maximum_travel:=0.
  for tick in 1500:
   life._process(1./60.)
   if tick%12!=0:continue
   for id:String in life.inspected_poses:
    var sample:Array=life.inspected_poses[id];var point:Vector3=sample[0];var clip:int=sample[1]
    if not held_positions.has(id):held_positions[id]=point
    maximum_travel=maxf(maximum_travel,point.distance_to(held_positions[id]))
    clips[clip]=true
  life.record_performance_poses=false;life.inspected_poses.clear()
  var us:=PackedInt64Array()
  for i in 240:
   var begin:=Time.get_ticks_usec();life._process(1./60.);us.append(Time.get_ticks_usec()-begin)
  us.sort()
  var run=life.snapshot()
  var has_solids:bool=not life.find_children("*","CollisionObject3D",true,false).is_empty()
  game.shoppers_v18.set_enabled(false,true);await frames(2)
  var switched_off:bool=not life.visible and life.snapshot().visible==0
  game.shoppers_v18.set_enabled(true,true);await frames(8)
  var switched_on:bool=life.visible and life.snapshot().visible>0
  var ok:bool=(run.visible>0 and run.near<=5 and run.visible<=life.LIMIT and not has_solids and switched_off and switched_on)
  doc.runs.append({"site":[p.x,p.y,p.z],"residents":run,"moving_track_span_m":maximum_travel,"clips_sampled":clips.keys(),
   "exclusive_cpu_median_usec":us[120],"exclusive_cpu_p95_usec":us[228],"exclusive_cpu_max_usec":us[239],
   "adds_solid_bodies":has_solids,"toggle_off":switched_off,"toggle_on":switched_on,"pass":ok})
  doc.pass=doc.pass and ok
  print("VISITOR CHECK ",p," ",ok," visible ",run.visible," motion span ",maximum_travel," clips ",clips.keys())
 game.player.position=Vector3(11.8,.075,19.5)
 await frames(60)
 var fair_before:int=life.selected.filter(func(r):return r.fair).size()
 var off_fair:bool=game.commons_v16.set_fair(false)
 await frames(3)
 var fair_closed:int=life.selected.filter(func(r):return r.fair).size()
 var on_fair:bool=game.commons_v16.set_fair(true)
 await frames(6)
 var fair_reopened:int=life.selected.filter(func(r):return r.fair).size()
 doc["fair_switch"]={"before":fair_before,"closed":fair_closed,"reopened":fair_reopened,
 "pass":off_fair and on_fair and fair_before>0 and fair_closed==0 and fair_reopened==fair_before}
 doc.pass=doc.pass and doc.fair_switch.pass
 var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
 f.store_string(JSON.stringify(doc," ",false,true));f.close()
 quit(0 if doc.pass else 2)
