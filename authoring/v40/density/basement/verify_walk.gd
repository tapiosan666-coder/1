extends SceneTree
func _initialize():call_deferred("survey")
func js(f:String):return JSON.parse_string(FileAccess.get_file_as_string(f))
var player
var min_y:float
var max_y:float
func press_w(on:bool):
 var event:=InputEventKey.new()
 event.keycode=KEY_W
 event.physical_keycode=KEY_W
 event.pressed=on
 Input.parse_input_event(event)
 Input.flush_buffered_events()
func run_route(poly:Array)->Dictionary:
 press_w(false)
 await physics_frame
 player.reset_motion_state()
 player.global_position=Vector3(poly[0][0],-5.285,poly[0][1])
 player.previous=player.global_position
 for i in 10:await physics_frame
 min_y=player.global_position.y
 max_y=min_y
 press_w(true)
 var legs:Array=[]
 var ticks:int=0
 var travelled:=0.
 for i in range(1,poly.size()):
  var target:=Vector2(poly[i][0],poly[i][1])
  var st:Vector2=Vector2(player.position.x,player.position.z)
  var d:float=target.distance_to(st)
  var ok:bool=false
  var prev:Vector3=player.position
  var ln:=0.
  for step in int(70.*d/1.8+200):
   var pos:Vector3=player.position
   min_y=minf(min_y,pos.y);max_y=maxf(max_y,pos.y)
   var delta:=target-Vector2(pos.x,pos.z)
   if delta.length()<.13:
    ok=true;break
   if pos.y< -5.82 or pos.y> -4.99:break
   player.rotation.y=atan2(-delta.x,-delta.y)
   await physics_frame
   ticks+=1
   ln+=player.position.distance_to(prev)
   prev=player.position
  travelled+=ln
  legs.append({"to":poly[i],"arrived":ok,"actual_m":snappedf(ln,.01),"stop":[snappedf(player.position.x,.01),snappedf(player.position.y,.01),snappedf(player.position.z,.01)]})
  if not ok:break
 press_w(false)
 return {"complete":legs.size()==poly.size()-1 and legs[-1].arrived,"ticks":ticks,"travel_m":snappedf(travelled,.01),"floor_y_min":snappedf(min_y,.001),"floor_y_max":snappedf(max_y,.001),"legs":legs}
func survey():
 var world=Node3D.new()
 root.add_child(world)
 var ov=js("res://assets/v40/stream/es_cells/index.json")
 var cl=js("res://source/v40_stream/clean.json").rows
 var cells=0
 for d in js("res://assets/v30/world/index.json").zones:
  if d.tier!="physics" or not d.level in [-9.,-1.,0.] or d.x < -8 or d.x>5 or d.z < -3 or d.z>3:continue
  var path=d.path
  var cleaned="res://assets/v31/world/c72169aa67e05357/"+d.id+".scn"
  if FileAccess.file_exists(cleaned):path=cleaned
  if cl.has(d.id) and cl[d.id][0]==path and cl[d.id][1]!="":path=cl[d.id][1]
  path=ov.get(d.id,path)
  world.add_child(load(path).instantiate());cells+=1
 for path in ["res://assets/v40/stream/es_floor_sleeves.scn","res://assets/v40/stream/lift_stair_guards.scn"]:
  world.add_child(load(path).instantiate())
 for a in ["v37","v38"]:
  var dir="res://assets/"+a+"/districts/"
  for token in DirAccess.get_files_at(dir):
   if not token.begins_with("B1_"):continue
   var name=token.get_basename().split("_")
   if int(name[1]) < -10 or int(name[1])>8 or int(name[2])< -3 or int(name[2])>3:continue
   var sector=load(dir+token).instantiate()
   world.add_child(sector)
   for n in sector.get_children():
    if n is VisualInstance3D:n.queue_free()
 for c in js("res://assets/v40/density/basement/index.json"):
  world.add_child(load(c.path).instantiate())
 player=load("res://player.gd").new()
 world.add_child(player)
 for i in 4:await physics_frame
 var paths:Dictionary=js("res://authoring/v40/density/basement/routes.json")
 paths.west.append([-283,-9])
 paths.east.append([198,-16])
 var results:={}
 for key in paths:
  var poly:Array=paths[key]
  var forward=await run_route(poly)
  poly=poly.duplicate();poly.reverse()
  var backward=await run_route(poly)
  results[key]={"forward":forward,"return":backward}
  print("B1 WALK ",key," ",forward.complete," / ",backward.complete," ",forward.travel_m)
 var output=OS.get_cmdline_user_args()
 if output.is_empty():quit(2);return
 var file:=FileAccess.open(output[0],FileAccess.WRITE)
 file.store_string(JSON.stringify({"physics_backend":ProjectSettings.get_setting("physics/3d/physics_engine"),"method":"Shipping player.gd, artificial W events and waypoint steering for each uninterrupted journey, static hall/fixture Jolt physics, no shoppers.","timestep_s":1./Engine.physics_ticks_per_second,"base_physics_chunks":cells,"runs":results},"  "))
 file.close()
 quit()
