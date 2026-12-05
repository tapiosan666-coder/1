extends Node3D
const ImportQueueV40=preload("res://resource_queue_v40.gd")
var game
const WalkBudget=preload("res://stream_budget_v40.gd")
var data:Dictionary
var actors: Array = []
var staged: Dictionary = {}
var retired_actors: Array[Node] = []
var retiring_people:Dictionary={}
const ShopperActor = preload("res://shopper_actor_v20.gd")
var states:Dictionary={}
# Hysteresis prevents repeated rig rebuilds at a distance threshold. Geometry remains 3D in every band.
const FULL_IN := 18.0
const FULL_OUT := 23.0
const PREFETCH := 24.0
var requested:Dictionary={}
var available_assets:Dictionary={}
var eligible:Array=[]
var needed:Dictionary={}
var demoted:Array=[]
var detailed_promotions:=0
var peak_promote_usec:=0
var off_floor_count:=0
var startup_staging:=false
var preparing_destination:=false
var waiting_detail:Dictionary={}
var fill_active:=false
var prefetch_point:=Vector3.INF
var proxy_needed:Dictionary={}
var proxy_pending:Dictionary={}
var proxy_assets:Dictionary={}
var rows_by_id:Dictionary={}
var nearby_rows:Array[Dictionary]=[]
var sleepy_distance_count:=0
var seat_refs:Dictionary={}
var enabled:bool=true
var frozen:bool=false
var comparison_mode:String="v20"
var simulated_seconds:float=0.
var elapsed:float=0.
func setup(g)->void:
 game=g;name="V30_Streamed_Shoppers";data=g.read_json("res://source/v19/shoppers.json");game.player.collision_mask|=4
 for row:Dictionary in data.people:rows_by_id[str(row.id)]=row
 if OS.get_cmdline_user_args().has("--shoppers-off"):enabled=false
 var speech:=preload("res://shopper_speech_v39.gd").new()
 add_child(speech)
 speech.setup(self,g.font)
 var stairs:=preload("res://assets/characters/stair_walkers.gd").new()
 add_child(stairs)
 stairs.setup(g)
 startup_staging=g.has_method("install_v39")
 if enabled:prefetch_near(g.player.position)
func active_actor(id:String)->CharacterBody3D:
 if enabled and not staged.has(id):
  for actor in actors:
   if is_instance_valid(actor) and actor.enabled and str(actor.record.id)==id:
    return actor
 return null

func state_of(a)->Dictionary:
 var row:Dictionary={"p":[a.position.x,a.position.y,a.position.z],"yaw":a.rotation.y,"clock":a.clock,"point_index":a.point_index}
 for key:String in ["seat_phase","browse_phase","gait_phase","pivot_phase","pivot_weight","motion_weight","speed_current","wait_time","last_travel_direction","activity_time"]:row[key]=a.get(key)
 return row
func despawn(actor) -> void:
 var id := str(actor.record.id)
 if not staged.has(id):
  states[id] = state_of(actor)
 staged.erase(id)
 release_seat(actor)
 actors.erase(actor)
 # Clearing interaction and visibility is immediate; detach/free expensive rigs one per frame.
 actor.name="RetiringShopper_"+str(actor.get_instance_id());actor.enabled=false
 if actor.is_in_group("mall_shopper"):actor.remove_from_group("mall_shopper")
 actor.collision_layer=0;actor.collision_mask=0
 actor.set_physics_process(false);actor.hide()
 if actor.gestures!=null:actor.gestures.active=false
 retiring_people[id]=actor
 retired_actors.append(actor)

func near_destination(p: Vector3, centre: Vector3, radius: float, height: float) -> bool:
 return Vector2(p.x - centre.x, p.z - centre.z).length_squared() <= radius * radius and absf(p.y - centre.y) <= height

func seat_for(id:String)->PhysicsBody3D:
 var existing:PhysicsBody3D=seat_refs[id].get_ref() if seat_refs.has(id) else null
 if is_instance_valid(existing) and existing.is_inside_tree():return existing
 var node=game.find_child(id.validate_node_name(),true,false)
 if node is PhysicsBody3D:
  seat_refs[id]=weakref(node)
  return node
 return null

# Remove the exception while both physics bodies still exist. A streamed seat
# can leave the tree before the shopper is retired, or survive a quick F12 toggle.
func release_seat(actor:PhysicsBody3D)->void:
 if not actor.has_meta("streamed_seat"):return
 var seat_ref:WeakRef=actor.get_meta("streamed_seat")
 actor.remove_meta("streamed_seat")
 var seat:=seat_ref.get_ref() as PhysicsBody3D
 if not is_instance_valid(seat):return
 var detach:=actor.remove_collision_exception_with.bind(seat)
 if seat.tree_exiting.is_connected(detach):
  seat.tree_exiting.disconnect(detach)
  actor.remove_collision_exception_with(seat)

func spawn_shopper(d: Dictionary, pre_stage: bool) -> void:
 var id:=str(d.id)
 var actor=retiring_people.get(id)
 var reused:=is_instance_valid(actor)
 if reused:
  # A quick F12 cycle or return trip can reclaim the same original body before its disposal slice.
  retired_actors.erase(actor);retiring_people.erase(id)
  actor.name=id;actor.enabled=true;actor.add_to_group("mall_shopper");actor.show()
  actor.collision_layer=4;actor.collision_mask=5;actor.set_physics_process(true)
 else:
  actor=ShopperActor.new()
  add_child(actor)
  actor.setup_streamed(game,d,true)
 if d.get("seat_body")!=null:
  var seat:=seat_for(str(d.seat_body))
  if seat!=null:
   # A fresh actor registers its seat during setup_streamed.
   if reused:actor.add_collision_exception_with(seat)
   var detach:=Callable(actor,"remove_collision_exception_with").bind(seat)
   seat.tree_exiting.connect(detach,CONNECT_ONE_SHOT)
   actor.set_meta("streamed_seat",weakref(seat))
 actor.frozen=frozen
 if states.has(id):
  var saved: Dictionary = states[id]
  actor.position = game.v3(saved.p)
  actor.rotation.y = saved.yaw
  actor.clock = saved.clock
  actor.point_index = saved.point_index
  for key: String in ["seat_phase", "browse_phase", "gait_phase", "pivot_phase", "pivot_weight", "motion_weight", "speed_current", "wait_time", "last_travel_direction", "activity_time"]:
   if saved.get(key) != null:
    actor.set(key, saved[key])
  actor.last_position = actor.position
  actor.update_activity()
  actor.pose(actor.clock,actor.speed_current>.08)
  actor.reset_physics_interpolation()
 if pre_stage:
  staged[id] = actor
  actor.hide()
  actor.set_physics_process(false)
  actor.collision_layer=0;actor.collision_mask=0
 actors.append(actor)

func prefetch_near(point:Vector3,for_transfer:bool=false,deadline:int=9223372036854775807)->void:
 if for_transfer:preparing_destination=true
 if not enabled:return
 if not prefetch_point.is_finite() or prefetch_point.distance_squared_to(point)>4.:
  prefetch_point=point
  var candidates:Array=[]
  var arrivals:Array=[]
  for row:Dictionary in data.people:
   var id:=str(row.id)
   var p:Vector3=game.v3(states[id].p) if states.has(id) else game.v3(row.p)
   var dist:=p.distance_squared_to(point)
   if near_destination(p,point,86.,10.):candidates.append([dist,id])
   if (startup_staging or preparing_destination) and dist<FULL_IN*FULL_IN:arrivals.append([dist,row])
  if startup_staging or preparing_destination:
   arrivals.sort_custom(func(a,b):return a[0]<b[0])
   waiting_detail.clear()
   for arrival in arrivals:
    for path in ShopperActor.source_paths(arrival[1]):waiting_detail[path]=true
  candidates.sort_custom(func(a,b):return a[0]<b[0])
  proxy_needed.clear();nearby_rows.clear()
  for row in candidates:
   nearby_rows.append(rows_by_id[row[1]])
   for path in ShopperActor.DistantVisual.lightweight_paths(row[1]):proxy_needed[path]=true
  abandon_outside(proxy_pending,proxy_needed)
  if startup_staging or preparing_destination:abandon_outside(requested,waiting_detail)
  for path in proxy_assets.keys():
   if not proxy_needed.has(path):proxy_assets.erase(path)
 poll_proxy_assets(deadline)
func abandon_outside(pending:Dictionary,wanted:Dictionary)->void:
 for path:String in pending.keys():
  if not wanted.has(path):
   ImportQueueV40.abandon(path)
   pending.erase(path)
func poll_proxy_assets(deadline:int=9223372036854775807)->void:
 for path:String in proxy_pending.keys():
  if Time.get_ticks_usec()>=deadline:return
  var status:=ImportQueueV40.status(path)
  if status==ResourceLoader.THREAD_LOAD_LOADED:
   var asset:=ImportQueueV40.take(path)
   if proxy_needed.has(path):proxy_assets[path]=asset
   proxy_pending.erase(path)
  elif status!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
   proxy_pending.erase(path)
 for path:String in proxy_needed:
  if Time.get_ticks_usec()>=deadline:return
  if proxy_assets.has(path) or proxy_pending.has(path):continue
  if ResourceLoader.has_cached(path):
   proxy_assets[path]=ResourceLoader.get_cached_ref(path)
   continue
  if proxy_pending.size()>=3:break
  if ImportQueueV40.request(path)==OK:proxy_pending[path]=true
func proxy_is_ready(id:String)->bool:
 for path in ShopperActor.DistantVisual.lightweight_paths(id):
  if not proxy_assets.has(path):return false
 return true
func populate(centre: Vector3, deadline_usec: int, pre_stage: bool) -> bool:
 if not enabled:
  return true
 var complete:=true
 var live: Dictionary = {}
 for actor in actors:
  live[str(actor.record.id)] = true
 for d: Dictionary in nearby_rows:
  var id := str(d.id)
  if live.has(id):
   continue
  var p: Vector3 = game.v3(states[id].p) if states.has(id) else game.v3(d.p)
  if not near_destination(p, centre, 72.0, 7.0):
   continue
  if not retiring_people.has(id) and not proxy_is_ready(id):
   complete=false;continue
  if Time.get_ticks_usec() >= deadline_usec:
   return false
  spawn_shopper(d, pre_stage)
 return complete

func prepare_near(point: Vector3, deadline_usec: int) -> bool:
 preparing_destination=true
 prefetch_near(point,false,deadline_usec)
 return populate(point, deadline_usec, true)

func discard_staged() -> void:
 preparing_destination=false;waiting_detail.clear()
 prefetch_point=Vector3.INF
 if enabled:prefetch_near(game.player.position)
 for actor in staged.values():
  despawn(actor)

func activate_staged() -> void:
 preparing_destination=false;waiting_detail.clear()
 for actor in staged.values():
  actor.show()
  actor.set_physics_process(true)
  actor.collision_layer=4;actor.collision_mask=5
 staged.clear()

func update_near(deadline:int=9223372036854775807) -> void:
 if game == null:
  return
 startup_staging=false
 var centre: Vector3 = game.player.position
 for actor in actors.duplicate():
  var id := str(actor.record.id)
  if staged.has(id):
   continue
  if not enabled or not near_destination(actor.position, centre, 95.0, 10.0):
   despawn(actor)
 if enabled and not preparing_destination:prefetch_near(centre,false,deadline)
 fill_active=not populate(centre,mini(deadline,Time.get_ticks_usec()+1400),false)
 refresh_detail(centre)

func refresh_detail(centre:Vector3)->void:
 eligible.clear();needed.clear();demoted.clear();off_floor_count=0;sleepy_distance_count=0
 var cam:=get_viewport().get_camera_3d()
 for a in actors:
  if staged.has(str(a.record.id)):continue
  var height:=absf(float(a.position.y)-centre.y)
  var distance_sq:float=a.position.distance_squared_to(centre)
  # All 43 authored shopper paths are level. Neighbouring storeys stay visible across the atrium,
  # while CPU collision, gait, blend shapes and gestures sleep until the player returns to reach.
  var other_floor:=height>3.3
  if other_floor:off_floor_count+=1
  var offscreen_far:bool=distance_sq>35.0*35.0 and cam!=null and not cam.is_position_in_frustum(a.global_position+Vector3.UP*.95)
  if offscreen_far:sleepy_distance_count+=1
  a.set_physics_process(not other_floor and not offscreen_far)
  a.collision_layer=0 if other_floor else 4
  a.collision_mask=0 if other_floor else 5
  if other_floor or distance_sq>FULL_OUT*FULL_OUT:
   if a.rig!=null or a.mounting_stage!=0:demoted.append(a)
  elif (distance_sq<=FULL_IN*FULL_IN or a.mounting_stage!=0) and a.rig==null:
   eligible.append(a)
  if not other_floor and distance_sq<=PREFETCH*PREFETCH:
   for path in a.resource_paths():needed[path]=true
 eligible.sort_custom(func(a,b):return a.position.distance_squared_to(centre)<b.position.distance_squared_to(centre))
 # Load nearest costumes before sharing the loader with the speculative outer ring.
 var ordered:Dictionary={}
 for a in eligible:
  for path in a.resource_paths():ordered[path]=true
 ordered.merge(needed);needed=ordered
 abandon_outside(requested,needed)
 for path in available_assets.keys():
  if not needed.has(path):available_assets.erase(path)
func process_detail_resources(paths:Dictionary,deadline:int=9223372036854775807)->void:
 # Poll before getting: load_threaded_get on an in-flight import would block the main thread.
 for path:String in requested.keys():
  if Time.get_ticks_usec()>=deadline:return
  var progress:=ImportQueueV40.status(path)
  if progress==ResourceLoader.THREAD_LOAD_LOADED:
   var resource:=ImportQueueV40.take(path)
   if paths.has(path) or needed.has(path):available_assets[path]=resource
   requested.erase(path)
  elif progress==ResourceLoader.THREAD_LOAD_FAILED or progress==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
   requested.erase(path)
 for path:String in paths:
  if Time.get_ticks_usec()>=deadline:return
  if available_assets.has(path) or requested.has(path):continue
  if ResourceLoader.has_cached(path):
   available_assets[path]=ResourceLoader.get_cached_ref(path)
   continue
  if requested.size()>=2:break
  if ImportQueueV40.request(path,"",false)==OK:requested[path]=true
func stream_detail(deadline:int)->void:
 if Time.get_ticks_usec()>=deadline:return
 process_detail_resources(needed,deadline)
 if Time.get_ticks_usec()>=deadline:return
 if not demoted.is_empty():
  var outgoing=demoted.pop_back()
  if is_instance_valid(outgoing) and outgoing.enabled and outgoing.get_parent()==self:outgoing.discard_detail()
  return
 for a in eligible.duplicate():
  if not is_instance_valid(a) or not a.enabled or a.get_parent()!=self or staged.has(str(a.record.id)) or a.rig!=null:
   eligible.erase(a);continue
  var can_mount:=true
  for path in a.resource_paths():
   if not available_assets.has(path):can_mount=false;break
  if can_mount:
   var started:=Time.get_ticks_usec()
   var stage:int=a.mounting_stage
   var complete:bool=a.advance_detail(deadline)
   WalkBudget.record_unit([&"rig_instantiate",&"rig_costume",&"rig_attach"][stage],started)
   peak_promote_usec=maxi(peak_promote_usec,Time.get_ticks_usec()-started)
   if complete:
    detailed_promotions+=1
    eligible.erase(a)
   break
func performance_snapshot()->Dictionary:
 var full:=0
 var low:=0
 var sleeping:=0
 for a in actors:
  if a.rig!=null:full+=1
  else:low+=1
  if not a.is_physics_processing():sleeping+=1
 return {"full_rigs":full,"animated_mesh_lods":low,"simulation_sleeping":sleeping,"suspended_different_floor":off_floor_count,"suspended_far_offscreen":sleepy_distance_count,"assets_in_flight":requested.size(),"retained_near_asset_refs":available_assets.size(),"promotions":detailed_promotions,"slowest_rig_mount_slice_ms":peak_promote_usec/1000.}
func set_enabled(value:bool,force:bool=false)->bool:
 if value and not enabled and not force:
  for d:Dictionary in data.people:
   var p:Vector3=game.v3(states[str(d.id)].p)if states.has(str(d.id))else game.v3(d.p)
   if game.player.position.distance_to(p)<.9:return false
 enabled=value
 if not enabled:
  needed.clear();waiting_detail.clear();available_assets.clear();proxy_needed.clear();proxy_assets.clear();prefetch_point=Vector3.INF
  abandon_outside(requested,{});abandon_outside(proxy_pending,{})
 update_near();return true
func set_frozen(value:bool)->void:
 frozen=value
 for a in actors:a.frozen=value
func _process(dt:float)->void:
 elapsed+=dt
 if not frozen:simulated_seconds+=dt
 if startup_staging or preparing_destination:
  poll_proxy_assets()
  if not waiting_detail.is_empty():process_detail_resources(waiting_detail)
  return
 if WalkBudget.submit(game,&"shoppers",_walk_stream_step,dt):return
 _walk_stream_step(dt,Time.get_ticks_usec()+1800)

func _walk_stream_step(_dt:float,deadline:int)->void:
 if Time.get_ticks_usec()>=deadline:return
 if not retired_actors.is_empty():
  var start:=Time.get_ticks_usec()
  var departing:Node=retired_actors.pop_front()
  if is_instance_valid(departing):
   if departing is ShopperActor:retiring_people.erase(str(departing.record.id))
   departing.free()
  WalkBudget.record_unit(&"resident_disposal",start)
 poll_proxy_assets(deadline)
 if Time.get_ticks_usec()>=deadline:return
 if fill_active and staged.is_empty():
  fill_active=not populate(game.player.position,deadline,false)
  if not fill_active:refresh_detail(game.player.position)
 if elapsed>.32:
  elapsed=0.
  if staged.is_empty():update_near(deadline)
 stream_detail(deadline)
func _unhandled_key_input(e:InputEvent)->void:
 if game.developer_mode()and e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F12:set_enabled(not enabled);get_viewport().set_input_as_handled()
func snapshot()->Dictionary:return {"planned_records":data.people.size(),"active_actors":actors.size(),"enabled":enabled,"simulated_seconds":simulated_seconds,"saved_states":states}

func _exit_tree() -> void:
 # Balance outstanding threaded resource requests on scene shutdown. Travel never waits here.
 abandon_outside(requested,{})
 abandon_outside(proxy_pending,{})
 available_assets.clear();proxy_assets.clear();eligible.clear();demoted.clear()
 ShopperActor.DistantVisual.palettes.clear()
 ShopperActor.costume_materials.clear()
 ShopperActor.Gait.libraries.clear()
 preload("res://shopper_face_v39.gd").material_cache.clear()
 for actor in retired_actors:
  if is_instance_valid(actor):actor.queue_free()
 retired_actors.clear();retiring_people.clear()
