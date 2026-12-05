extends SceneTree
var out:=OS.get_environment("CAST_OUT")
var selection:=OS.get_environment("CAST_SHOTS").split(",")
var game
var camera:Camera3D
var actors:Array=[]
var rows:Array=[]
var is_new:=FileAccess.file_exists("res://assets/characters/performer.gd") and not OS.get_cmdline_user_args().has("--original-people")
func _initialize():
 if out.is_empty():
  push_error("Set CAST_OUT to the output directory for review frames.");quit(1);return
 DirAccess.make_dir_recursive_absolute(out)
 RenderingServer.set_render_loop_enabled(false)
 run.call_deferred()
func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func setup_actor(id:String,feet:Vector3,target:Vector3,angle:float,style:int):
 var rec={"id":id,"p":xyz(feet),"yaw":angle,"role":"walking","wing":"A","floor":"1F","path":[xyz(feet),xyz(target)],"scale":.97,"style":style,"phase":.1,"speed":1.00,"seat_height":.49}
 var actor=load("res://shopper_actor_v20.gd").new()
 game.add_child(actor)
 actor.setup(game,rec);actor.point_index=1
 actors.append(actor)
 return actor
func area(center:Vector3):
 camera.current=false
 game.apply_interactive_camera_pose({"eye":xyz(center+Vector3(0,1.65,3.9)),"look":xyz(center+Vector3(0,1.,0))})
 var stream=game.get_node("V30_Runtime")
 await stream.settle()
 for i in 15:await physics_frame
 camera.current=true
func clear_actors():
 for actor in actors:actor.queue_free()
 actors.clear()
func shot(name_:String,num:int):
 RenderingServer.force_draw(false)
 var img=root.get_texture().get_image()
 img.save_jpg(out+"/%s-%04d.jpg"%[name_,num],.91)
func aim(eye:Vector3,look:Vector3,fov:float):
 camera.global_position=eye
 camera.look_at(look)
 camera.fov=fov
 camera.reset_physics_interpolation()
func log_state(name_:String,n:int,actor):
 var row={"scene":name_,"frame":n,"feet":xyz(actor.position),"yaw":actor.rotation.y,"floor":actor.is_on_floor(),"motion":actor.activity}
 if is_new and actor.cast_visual:
  var c=actor.cast_visual
  row.clip=str(c.current_clip);row.phase=actor.gait_phase
  for key:String in ["pelvis","head","foot_l","foot_r","ball_l","ball_r"]:
   row[key]=xyz(c.rig.to_global(c.rig.get_bone_global_pose(c.rig.find_bone(key)).origin))
 rows.append(row)
func run():
 game=load("res://main.tscn").instantiate();root.add_child(game);current_scene=game
 while not is_instance_valid(game.identity_game) or not game.identity_game.ready_game:await process_frame
 print("GAME_READY")
 game.mall_presentation.finish_arrival();game.mall_presentation.controls_until=0;game.mall_presentation.refresh()
 var day=game.get_node_or_null("MallDayV42")
 if day:day.forced_time={"year":2026,"month":6,"day":18,"hour":12,"minute":18,"second":10};day.update_time()
 game.shoppers_v18.set_enabled(false,true)
 game.player.set_physics_process(false)
 root.size=Vector2i(848,480)
 root.content_scale_size=Vector2i(848,480)
 camera=Camera3D.new();game.add_child(camera)
 for ui in game.find_children("*","CanvasLayer",true,false):ui.visible=false
 var center:=Vector3(334.2,0,-45.4)
 var district_pos:=Vector3.INF
 for label:String in ["face","male","terrace","full","walk","turn","pass","chair","stairs"]:
  if not selection.has(label):continue
  clear_actors();await physics_frame
  var origin:=center
  var rise:=Vector3.ZERO
  var flights:Array=[]
  var end:=origin+Vector3(5,0,0)
  if label=="stairs":
   for r in game.read_json("res://source/physical-routes-v11.json"):
    if r.id=="A-A-KW-STAIR-0-UP":
     flights=[r.points[2],r.points[3],r.points[5],r.points[6]];origin=game.v3(r.points[2]);end=game.v3(r.points[3]);rise=(end-origin).normalized();origin-=Vector3(rise.x,0,rise.z)*.90;break
  if label=="pass":end=origin+Vector3.RIGHT*6.
  if label=="chair":origin=Vector3(355.56,0,-20.52)
  if district_pos.distance_squared_to(origin)>100.:
   await area(origin)
   district_pos=origin
  var actor=setup_actor("V18-A-32" if label not in ["male","stairs","terrace"] else "V18-A-31" if label=="terrace" else "V18-A-29",origin,end,-PI/2,4)
  if label=="stairs":
   actor.rotation.y=atan2(-(end-origin).x,-(end-origin).z)
   actor.record.uses_stairs=true
   actor.record.step_flights=flights
  if label=="turn":
   actor.record.path=[xyz(origin-Vector3.RIGHT*2.0),xyz(origin+Vector3.RIGHT*.80)];actor.point_index=1
  if label=="pass":
   var other=setup_actor("V18-A-30",origin+Vector3(4,0,.66),origin+Vector3(-2,0,.66),PI/2,5)
  if label=="chair":
   var rec=game.shoppers_v18.rows_by_id["V18-A-01"]
   actor.queue_free();actors.erase(actor)
   actor=load("res://shopper_actor_v20.gd").new();game.add_child(actor);actor.setup(game,rec);actors.append(actor)
   actor.seat_phase=4.9;actor.rotation.y=rec.yaw
  if label in ["face","male","terrace","full"]:
   actor.record.role="waiting";actor.record.yaw=.12;actor.rotation.y=.12
  var count:int={"face":20,"male":18,"terrace":18,"full":22,"walk":38,"turn":62,"pass":68,"chair":57,"stairs":100}[label]
  print("FILM_START ",label," ",origin)
  for frame in count:
   if label in ["face","terrace"] and is_new and frame==3:actor.cast_visual.set_expression("smile")
   if label=="chair" and frame==32:actor.seat_phase=18.55
   for tick in 5:await physics_frame
   var p:Vector3=actor.position
   match label:
    "face","male","terrace":aim(origin+Vector3(-.14,1.56,-1.12),origin+Vector3(0,1.53,0),32.)
    "full":aim(origin+Vector3(-.62,1.16,-3.5),origin+Vector3(0,.86,0),36.)
    "walk":aim(p+Vector3(2.35,1.17,-2.9),p+Vector3(0,.90,0),35.)
    "turn":aim(origin+Vector3(1.25,1.22,-4.05),origin+Vector3(0,.85,0),37.)
    "pass":aim(origin+Vector3(2.28,1.22,-4.26),origin+Vector3(2.,.91,.30),39.)
    "chair":aim(origin+Vector3(-2.65,1.23,-2.18),origin+Vector3(.19,.82,0),37.)
    "stairs":aim(p+Vector3(1.95,1.22,-1.62),p+Vector3(0,.83,0),48.)
   if not OS.get_environment("CAST_NO_RENDER")=="1":
    if frame==0:RenderingServer.force_draw(false)
    shot(label,frame)
    if frame==10 and label in ["face","male","terrace"] and OS.get_environment("CAST_HD")=="1":
     root.size=Vector2i(1920,1080);RenderingServer.force_draw(false);RenderingServer.force_draw(false)
     root.get_texture().get_image().save_jpg(out+"/portrait-"+label+".jpg",.95)
     root.size=Vector2i(848,480);RenderingServer.force_draw(false)
   log_state(label,frame,actor)
   if label=="pass":rows[-1]["other"]=xyz(actors[1].position)
  print("FILM_DONE ",label," ",actor.position)
  var file:=FileAccess.open(out+"/samples.json",FileAccess.WRITE);file.store_string(JSON.stringify(rows));file.close()
 clear_actors()
 game.queue_free();await process_frame;await process_frame;quit()
