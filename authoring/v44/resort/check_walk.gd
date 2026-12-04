extends "res://authoring/v43/resort/check_walk.gd"
## Uses W input and the shipped player on the production streamed collision tree.
## Store entrances are individual threshold traversals. The full wing tour is separate.
func _initialize():call_deferred("verify")
func visit(points:Array,id:String,path:String,shop:bool):
 var begin:=p(points[0])
 actor.set_physics_process(false);actor.reset_motion_state();actor.global_position=begin+Vector3.UP*.08
 await world.settle()
 if not shop:
  var start:=Time.get_ticks_msec()
  while not district.live.has(path) and Time.get_ticks_msec()-start<9000:await process_frame
 for i in 8:await physics_frame
 actor.global_position=begin+Vector3.UP*.08;actor.set_physics_process(true);actor.input_enabled=true
 for i in 16:await physics_frame
 var feet:=actor.global_position;var moved:=0.;var air:=0;var passed:=0;var worst_y:=0.;var contacts:=[]
 key(true)
 for i in range(1,points.size()):
  var dest:=p(points[i]);var ok:=false
  for t in range(34+int(38.*Vector2(dest.x-feet.x,dest.z-feet.z).length())):
   var delta:=dest-actor.global_position
   if Vector2(delta.x,delta.z).length()<.14:ok=true;break
   actor.rotation.y=atan2(-delta.x,-delta.z);await physics_frame
   var now:=actor.global_position;moved+=Vector2(now.x-feet.x,now.z-feet.z).length();feet=now
   if not actor.is_on_floor():air+=1
  if not ok:
   for j in actor.get_slide_collision_count():
    var c:=actor.get_slide_collision(j);contacts.append([str(c.get_collider().get_path()),vec(c.get_normal())])
   break
  passed+=1;worst_y=maxf(worst_y,absf(feet.y-dest.y))
 key(false)
 var row={"id":id,"passed":passed==points.size()-1 and air==0 and worst_y<.21 and (shop or district.live.has(path)),"airborne_ticks":air,"checkpoints":points.size()-1,"reached":passed,"maximum_height_error_m":worst_y,"metres":snappedf(moved,.01),"end":vec(feet),"contacts_if_stuck":contacts}
 report.walks.append(row);print("INPUT44 ",JSON.stringify(row))
 var f:=FileAccess.open(output,FileAccess.WRITE);f.store_string(JSON.stringify(report," "));f.close()
func verify():
 var args:=OS.get_cmdline_user_args();output=args[0]
 RenderingServer.set_render_loop_enabled(false);game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 actor=game.player;world=game.get_node("V30_Runtime");district=game.find_child("V37_Districts",true,false)
 var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://authoring/v44/resort/walks.json"))
 for row:Dictionary in data[args[1]]:
  await visit(row.points,row.id,row.get("path",""),args[1]=="stores")
 game.queue_free();await process_frame;quit()
