extends "res://authoring/v43/resort/check_walk.gd"
## Probe both visible sides of the new boardwalk and check the building below the roof footings.
func _initialize():call_deferred("probe")
func probe():
 output=OS.get_cmdline_user_args()[0];RenderingServer.set_render_loop_enabled(false)
 game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 actor=game.player;world=game.get_node("V30_Runtime");district=game.find_child("V37_Districts",true,false)
 var path:Array=JSON.parse_string(FileAccess.get_file_as_string("res://authoring/v44/resort/walks.json")).waterfront[0].points
 report.erase("walks");report.barriers=[]
 for index:int in [7,17,26]:
  var pos:=p(path[index]);var t:=p(path[index+1])-p(path[index-1]);var n:=Vector3(t.z,0,-t.x).normalized()
  var seg:=mini(5,int((index-2)*6/33.0));var name_:="res://assets/v44/resort/EstuaryWalk%02d.scn"%seg
  var resident:bool=await mount(pos,name_)
  for side in [-1.,1.]:
   var d:=n*float(side);actor.reset_motion_state();actor.position=pos+Vector3.UP*.08;actor.rotation.y=atan2(-d.x,-d.z);actor.set_physics_process(true);actor.input_enabled=true
   for i in 22:await physics_frame
   var rail:=false;var air:=0;key(true)
   for i in 72:
    await physics_frame
    if not actor.is_on_floor():air+=1
    for j in actor.get_slide_collision_count():
     var hit:=actor.get_slide_collision(j)
     if "EstuaryWalk" in str(hit.get_collider().get_path()) and absf(hit.get_normal().y)<.20:rail=true
   key(false);report.barriers.append({"station":index,"side":side,"loaded":resident,"pushed_into_visible_railing":rail,"airborne_ticks":air,"passed":rail and resident and air==0})
 await survey("SunsetArbour",[[-60.05,-186.48],[-49.55,-186.48]],16.4)
 var f:=FileAccess.open(output,FileAccess.WRITE);f.store_string(JSON.stringify(report," "));f.close();print("RESORT44 ",JSON.stringify(report))
 game.queue_free();await process_frame;quit()
