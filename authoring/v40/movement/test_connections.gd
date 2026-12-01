extends SceneTree
## Hold physical W, release it on the moving steps, turn on the public floor
## and board the next flight. Only the first start of each trial is positioned.
var game: Node3D
var player: CharacterBody3D
var space: PhysicsDirectSpaceState3D
var excluded: Array[RID] = []
var shape := PhysicsShapeQueryParameters3D.new()
var rows: Array = []
var output: String
var station_filter := ""
var wing_filter := ""
const PITCH := .65

func _initialize() -> void:
 call_deferred("run")

func walk_key(held: bool) -> void:
 var e := InputEventKey.new()
 e.keycode=KEY_W
 e.physical_keycode=KEY_W
 e.pressed=held
 Input.parse_input_event(e)
 Input.flush_buffered_events()

func direction(e: Dictionary) -> Vector3:
 var u := Vector3(e.u[0],0.,e.u[1]).normalized()
 return u if e.direction=="UP" else -u

func apron(e: Dictionary, exit_side: bool) -> Vector3:
 var s := 1. if exit_side else -1.
 var upper: bool = (e.direction=="UP")==exit_side
 return Vector3(e.c[0],e.high_y if upper else e.low_y,e.c[2])+direction(e)*s*(float(e.run_m)*.5+2.60)

func turn(v: Vector3) -> void:
 if v.length_squared()>.0001:player.rotation.y=atan2(-v.x,-v.z)

func ride(e: Dictionary) -> Dictionary:
 var u := direction(e)
 var exit_p := apron(e,true)
 var center := Vector3(e.c[0],0.,e.c[2])
 var half: float=e.run_m*.5
 turn(u)
 walk_key(true)
 var stage := 0
 var no_input_m := 0.0
 var last := player.position
 var max_y_tick:=0.
 var s:=0.
 var last_progress := -INF
 var progress_tick := 0
 for tick in 2600:
  await physics_frame
  s=(player.position-center).dot(u)
  max_y_tick=maxf(max_y_tick,absf(last.y-player.position.y))
  if stage==1:no_input_m+=maxf(0.,(player.position-last).dot(u))
  last=player.position
  if s>last_progress+.04:
   last_progress=s
   progress_tick=tick
  if stage==0:
   var lateral := player.position-center-u*s
   lateral.y=0.
   turn((u-lateral*1.9).normalized())
  elif stage==2:turn(u)
  if stage==0 and player.belt_id==e.id and s>-half-.7:
   walk_key(false)
   stage=1
  elif stage==1 and s>half+.18 and absf(player.position.y-exit_p.y)<.18:
   walk_key(true)
   stage=2
  elif stage==2 and s>half+2.5 and player.belt_id.is_empty() and player.is_on_floor():
   walk_key(false)
   return {"pass":absf(player.position.y-exit_p.y)<.16 and no_input_m>=e.run_m-.55,"no_input_m":no_input_m,"max_dy_tick_m":max_y_tick,"exit_tick":tick}
  if player.position.y<float(e.low_y)-.6 or player.position.y>float(e.high_y)+.65 or tick-progress_tick>210:break
 walk_key(false)
 return {"pass":false,"stage":stage,"s":s,"pos":str(player.position),"belt":player.belt_id,"no_input_m":no_input_m,"max_dy_tick_m":max_y_tick}

func clear_point(p: Vector3) -> bool:
 var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.18,p-Vector3.UP*.18,1,excluded)
 var hit:=space.intersect_ray(q)
 if hit.is_empty() or hit.normal.y<.83:return false
 shape.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.96)
 return space.intersect_shape(shape,1).is_empty()

func passage(a: Vector3,b: Vector3) -> bool:
 var count:=maxi(1,ceili(a.distance_to(b)/.30))
 for i in range(1,count+1):
  if not clear_point(a.lerp(b,float(i)/count)):return false
 shape.transform=Transform3D(Basis.IDENTITY,a+Vector3.UP*.96)
 shape.motion=b-a
 var open:bool=space.cast_motion(shape)[0]>.995
 shape.motion=Vector3.ZERO
 return open

func path_between(a: Vector3,b: Vector3) -> PackedVector3Array:
 if passage(a,b):return PackedVector3Array([b])
 for pad:float in [4.,10.,20.]:
  var origin:=Vector2(minf(a.x,b.x)-pad,minf(a.z,b.z)-pad)
  var grid:=AStarGrid2D.new()
  var size:=Vector2i(ceili((absf(a.x-b.x)+2.*pad)/PITCH)+1,ceili((absf(a.z-b.z)+2.*pad)/PITCH)+1)
  grid.region=Rect2i(Vector2i.ZERO,size)
  grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
  grid.update()
  var ends:Array[Vector2i]=[]
  for p:Vector3 in [a,b]:
   ends.append(Vector2i(((Vector2(p.x,p.z)-origin)/PITCH).round()))
  for x in size.x:
   for y in size.y:
    var p:=Vector3(origin.x+x*PITCH,b.y,origin.y+y*PITCH)
    grid.set_point_solid(Vector2i(x,y),not clear_point(p))
  var best: Array[Vector2i] = []
  for index in 2:
   var exact:=a if index==0 else b
   var nearest:=INF
   var found:=Vector2i(-1,-1)
   for x in range(-2,3):
    for y in range(-2,3):
     var cell:=ends[index]+Vector2i(x,y)
     var p:=Vector3(origin.x+cell.x*PITCH,b.y,origin.y+cell.y*PITCH)
     var d:=exact.distance_to(p)
     if grid.region.has_point(cell) and not grid.is_point_solid(cell) and d<nearest and passage(exact,p):
      found=cell
      nearest=d
   if found.x<0:break
   best.append(found)
  if best.size()!=2:continue
  var cells:=grid.get_id_path(best[0],best[1])
  if cells.is_empty():continue
  var rough:=PackedVector3Array([a])
  for cell:Vector2i in cells:rough.append(Vector3(origin.x+cell.x*PITCH,b.y,origin.y+cell.y*PITCH))
  rough.append(b)
  var smooth:=PackedVector3Array()
  var at:=0
  while at<rough.size()-1:
   var last:=rough.size()-1
   while last>at and not passage(rough[at],rough[last]):last-=1
   if last==at:break
   smooth.append(rough[last])
   at=last
  if at==rough.size()-1:return smooth
 return PackedVector3Array()

func path_walk(path: PackedVector3Array,y: float) -> Dictionary:
 if path.is_empty():return {"pass":false,"reason":"No public-floor capsule route found"}
 var length:=0.
 var last:=player.position
 var airborne:=0
 var feet_yerr:=0.
 for target:Vector3 in path:
  var ticks:=ceili(player.position.distance_to(target)*90.)+120
  var initial_distance:=player.position.distance_to(target)
  var arrived:=false
  walk_key(true)
  for i in ticks:
   var delta:=target-player.position
   delta.y=0.
   if delta.length()<=.055:
    arrived=true
    break
   turn(delta)
   await physics_frame
   length+=Vector2(player.position.x-last.x,player.position.z-last.z).length()
   feet_yerr=maxf(feet_yerr,absf(player.position.y-y))
   last=player.position
   if not player.is_on_floor():airborne+=1
   if feet_yerr>.23:break
   if i==100 and initial_distance-player.position.distance_to(target)<.035:break
  walk_key(false)
  if not arrived:return {"pass":false,"reason":"Blocked or left the landing","at":str(last),"aim":str(target),"walked_m":length,"max_y_error_m":feet_yerr}
 return {"pass":true,"walked_m":length,"waypoints":path.size(),"max_y_error_m":feet_yerr,"airborne_ticks":airborne}

func station(e: Dictionary) -> String:
 var id:=str(e.id)
 if id.begins_with("A-E1-") or id.begins_with("A-WEST-"):return "A-west"
 if id.begins_with("A-E2-"):return "A-east"
 if id.begins_with("A-E3-"):return "A-south"
 if id.begins_with("B-WEST-"):return "B-west"
 if id.begins_with("E2-"):return "B-time"
 if id.begins_with("E3-"):return "B-east"
 return "C-outlet"

func attempt(first: Dictionary,second: Dictionary) -> Dictionary:
 var start:=apron(first,false)
 var result:={"first":first.id,"second":second.id,"station":station(first),"direction":first.direction}
 walk_key(false)
 player.input_enabled=false
 player.set_physics_process(false)
 player.reset_motion_state()
 player.position=start+Vector3.UP*.05
 player.reset_physics_interpolation()
 turn(direction(first))
 player.input_enabled=true
 player.set_physics_process(true)
 for i in 12:await physics_frame
 if not player.is_on_floor() or absf(player.position.y-start.y)>.18:
  result.fail="Unsupported first approach"
  return result
 result.first_ride=await ride(first)
 if not result.first_ride.pass:return result
 for i in 12:await physics_frame
 var from:Vector3=player.position
 var to:=apron(second,false)
 from.y=to.y
 result.apron_straight_m=from.distance_to(to)
 result.transfer=await path_walk(path_between(from,to),to.y)
 if not result.transfer.pass:return result
 for i in 14:await physics_frame
 result.second_ride=await ride(second)
 result.pass=result.second_ride.pass
 return result

func save() -> void:
 var file:=FileAccess.open(output,FileAccess.WRITE)
 file.store_string(JSON.stringify({"method":"Godot main scene, installed collision sectors, default capsule, physical W then automatic transport; route between consecutive flights via checked public slab, no teleport in either ride or between them","rows":rows}," "))
 file.close()

func run() -> void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
  if arg.begins_with("--station="):station_filter=arg.trim_prefix("--station=")
  if arg.begins_with("--wing="):wing_filter=arg.trim_prefix("--wing=")
 if output.is_empty():push_error("--out= required");quit(2);return
 RenderingServer.set_render_loop_enabled(false)
 game=load("res://main.tscn").instantiate()
 game.mode="v40-transfer-qa"
 root.add_child(game)
 while game.results.is_empty():await process_frame
 player=game.player
 var stream=game.get_node("V30_Runtime")
 stream.set_process(false)
 stream.stream_ready=false
 game.shoppers_v18.set_enabled(false,true)
 game.shoppers_v18.set_frozen(true)
 game.elevators.set_physics_process(false)
 game.animator.set_process(false)
 var flights:Array=game.manifest.escalators
 var seen:Dictionary={}
 for e:Dictionary in flights:
  if not station(e).begins_with(wing_filter) or (not station_filter.is_empty() and not station(e).contains(station_filter)):continue
  stream.ensure_local_systems(apron(e,false))
  for p in [apron(e,false),apron(e,true)]:
   for zone in stream.needed_zones(p):
    if zone.tier=="physics" and not seen.has(zone.id):
     if not stream.install_sync(zone):quit(2);return
     seen[zone.id]=true
 for i in 5:await physics_frame
 space=player.get_world_3d().direct_space_state
 excluded=[player.get_rid()]
 var capsule:=CapsuleShape3D.new()
 capsule.radius=.31
 capsule.height=1.78
 shape.shape=capsule
 shape.exclude=excluded
 shape.collision_mask=1
 var failed:=0
 for first:Dictionary in flights:
  if not station(first).begins_with(wing_filter) or (not station_filter.is_empty() and not station(first).contains(station_filter)):continue
  var up:bool=first.direction=="UP"
  for second:Dictionary in flights:
   if station(first)!=station(second) or first.direction!=second.direction or first.levels[1 if up else 0]!=second.levels[0 if up else 1]:continue
   var row:=await attempt(first,second)
   rows.append(row)
   if not row.get("pass",false):failed+=1
   print("CONNECTION ",first.id," -> ",second.id," ",row.get("pass",false)," ",row.get("transfer",row.get("fail","")))
   save()
 game.queue_free()
 await process_frame
 quit(0 if failed==0 and not rows.is_empty() else 1)
