extends SceneTree
## Exercise the shipping MultiMesh controller, full 5,000-ID layout and a real camera. Timings exclude the mall renderer.
class Walker extends Node3D:
 var camera:=Camera3D.new()
class Hall extends Node3D:
 var player:=Walker.new()
 var field_kit=null
 func read_json(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
class Hunt extends RefCounted:
 var game
 var active:=true
 var run
 func active_play()->bool:return true
func _initialize()->void:call_deferred("capture")
func capture()->void:
 var e:=OS.get_cmdline_user_args();var hall:=Hall.new();root.add_child(hall);hall.add_child(hall.player);hall.player.add_child(hall.player.camera);hall.player.camera.position.y=1.65;hall.player.camera.current=true
 var mode:=Hunt.new();mode.game=hall;mode.run=load("res://gameplay_v39_rules.gd").new(5000,361)
 var crowd=load("res://gameplay_v39_crowd.gd").new();hall.add_child(crowd)
 crowd.setup(mode,hall.read_json("res://source/gameplay/identity-sites.json"));crowd.set_process(false)
 var shots:Dictionary={}
 for view:Vector4 in [Vector4(471,0.034,1.5,1.5*PI),Vector4(175.5,0.,-9.,1.5*PI),Vector4(-313.5,5.525,-27.,1.25*PI),Vector4(-115.5,.04,-288.,.5*PI)]:
  var pos:=Vector3(view.x,view.y,view.z)
  var yaw:=view.w
  for touring:bool in [false,true]:
   hall.player.position=pos;hall.player.rotation.y=yaw
   await process_frame
   var times:=PackedInt64Array();var render_time:float=0;var max_instances:=0
   for tick in 1860:
    if touring:
     hall.player.rotation.y=yaw+sin(tick*PI/1800.)*.98
     hall.player.position.x=pos.x+sin(tick*PI/600.)*4.
    hall.player.force_update_transform();hall.player.camera.force_update_transform()
    var start:=Time.get_ticks_usec();crowd._process(1./60.);var duration:=Time.get_ticks_usec()-start
    if tick>=60:times.append(duration)
    if tick%10==0:
     var count:=0;for mm in crowd.batches:count+=mm.visible_instance_count
     max_instances=maxi(max_instances,count)
   for i in times:render_time+=i
   times.sort();var id:=str(pos)+("/walk" if touring else "/still")
   shots[id]={"simulated_frames":times.size(),"total_cpu_ms":render_time/1000.,"mean_cpu_us":render_time/times.size(),"p95_cpu_us":times[1710],"p99_cpu_us":times[1782],"most_submitted_instances":max_instances}
   print("CROWD_BENCH ",id," ",shots[id]);crowd.reset()
 var f:=FileAccess.open(e[0],FileAccess.WRITE);f.store_string(JSON.stringify({"method":"Godot actual 5000-ID crowd CPU render-selection controller, 30 seconds of 60Hz dt per angle, independent of site rendering; rotating/travel variant; physics and GPU frame times excluded.","views":shots}," "));f.close()
 hall.free();quit()
