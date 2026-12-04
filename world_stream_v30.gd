extends Node3D
const ImportQueueV40=preload("res://resource_queue_v40.gd")

const TILE_SIZE_M := 48.0
const WalkBudget=preload("res://stream_budget_v40.gd")
const PriorityJob = preload("res://zone_priority_v40.gd")
const CellBuilder = preload("res://zone_builder_v40.gd")
const MAX_STREAM_REQUESTS := 5
const MAX_BUILDERS := 6
const WARM_CACHE_LIMIT := 12
const WARM_CACHE_BYTES := 24 * 1024 * 1024
const ARRIVAL_BUDGET_USEC := 12500
const MAX_RETIREMENTS_PER_FRAME := 5
const HANDOVER_RETIREMENT_DELAY_FRAMES := 2
# X/Z envelope of the v32 B core navigation and replacement geometry.
const B_CORE_MIN := Vector2(-225.0, -32.0)
const B_CORE_MAX := Vector2(-159.0, 6.0)
const B_CORE_LOAD_DISTANCE := 185.0

var game
var profile_spans:Array=[]
var profile_last:int=0
var builders: Dictionary = {}
var warm_cache: Dictionary = {}
var warm_bytes: int = 0
var cell_weights: Dictionary = {}
var stations=preload("res://arrival_cache_v40.gd").new()
var wanted: Dictionary = {}
var transfers: Dictionary = {}
var planner
var planner_task: int = -1
var plan_generation: int = 0
var requested_generation: int = 0
var pending_plan: Dictionary = {}
var last_facing:=Vector3.ZERO
var init_plan: Array = []
var deallocating: Array = []
var slice_last_usec:=0
var slice_peak_usec:=0
var slice_sample_count:=0
var queued_high_water:=0
var walk_budget:Node
var last_cache_sweep:=0

func profile_mark(label:String)->void:
 var now:int=Time.get_ticks_usec()
 if profile_last>0:profile_spans.append({"phase":label,"duration_ms":(now-profile_last)/1000.,"engine_elapsed_ms":now/1000.,"static_memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC)})
 profile_last=now
var definitions:Array=[]
var active:Dictionary={}
var pending: Dictionary = {}
var staged_paths: Dictionary = {}
var final_cells:Dictionary={}
var nav_before_core:=0
var core_nav_ready:=false
var failed_paths: Dictionary = {}
var tile_index: Dictionary = {}
var active_defs: Dictionary = {}
var view_queue: Array = []
var last_scheduled_position := Vector3.INF
var retry_zone_schedule := false
var retirement_queue: Array = []
var hidden_for_retirement: Dictionary = {}
var retirement_resume_frame := 0
var initial_timings: Array[Dictionary] = []
var measure_initial_load := false
var travel: Dictionary = {}
var travel_history: Array = []
var staged_floor_sync := false
var camera_shots: Array = []
var signs_stream
var sun_cover: Node
var mall_art_v35: Node
var exterior_positions: Array[Vector3] = []
var exterior_loaded := false
var cleaned_namespace:String=""
var invalid_v31_scenes:Array=[]
var fair_enabled:bool=true
var fair_zone:Dictionary={}
var elapsed:float=0.
var stream_ready:bool=false
var architecture_ready:bool=false
var initial_render_loop_was_enabled:bool=false
var boot_canvas_mask:int=1
var prepared_signature:String=""
var prepared_world:Dictionary={}
var shell_overrides:Dictionary={}
var movement_cells:Dictionary={}
var corrected_roof_cells:Dictionary={}
var clean_proof:Dictionary={}
var safe_cells:Dictionary={}
var live_bytes:=0
var disposal_bytes:=0
var high_bytes:=256*1024*1024
var pressure_active:=false
var pressure_changes:=0
var pressure_skips:=0
var pressure_peak_bytes:=0
const DISPOSAL_LIMIT:=8
var facility_requests:Dictionary={}
var facility_resources:Dictionary={}
var facility_builders:Dictionary={}
var b_core_patch_queue:Array=[]
var local_scheduled_point:=Vector3.INF
const CORE_FACILITY := "res://assets/v40/stream/b_core.scn"
const CORE_RULES := "res://assets/v40/stream/b_core_rules.res"
const CANOPIES := "res://assets/v40/stream/c_canopies.scn"

var stats:Dictionary={"loads":0,"unloads":0,"max_resident_zones":0,"actual_unload":true,"source_records_preserved":true,"threaded_requests":0}
func visible_level(level:int,y:float)->bool:
 if y< -1:return level in[-1,0]
 if y>15.4:return level in[2,3]
 return level in[0,1,2]or(level==3 and y>9.8)
func tile_distance_squared(d: Dictionary, point: Vector3) -> float:
 var dx := maxf(0.0, absf(point.x - (float(d.x) + 0.5) * TILE_SIZE_M) - TILE_SIZE_M * 0.5)
 var dz := maxf(0.0, absf(point.z - (float(d.z) + 0.5) * TILE_SIZE_M) - TILE_SIZE_M * 0.5)
 return dx * dx + dz * dz

func desired(d: Dictionary, point: Vector3, retention: bool = false) -> bool:
 var distance_squared := tile_distance_squared(d, point)
 var extra := 24.0 if retention else 0.0
 var radius := 75.0
 match d.tier:
  "physics":
   radius = 80.0
  "shell":
   radius = 185.0
  "event":
   if not fair_enabled or point.y <= -1.0 or point.y >= 13.0:
    return false
   radius = 135.0
  _:
   if not visible_level(int(d.level), point.y):
    return false
   if d.tier == "interior":
    radius = 92.0
 return distance_squared < (radius + extra) * (radius + extra)

func build_tile_index() -> void:
 for d: Dictionary in definitions:
  if d.tier=="event":fair_zone=d
  var cell := Vector2i(int(d.x), int(d.z))
  if not tile_index.has(cell):
   tile_index[cell] = []
  tile_index[cell].append(d)

func needed_zones(point: Vector3) -> Array:
 var zones: Array = []
 for x in range(floori((point.x - 185.0) / TILE_SIZE_M), floori((point.x + 185.0) / TILE_SIZE_M) + 1):
  for z in range(floori((point.z - 185.0) / TILE_SIZE_M), floori((point.z + 185.0) / TILE_SIZE_M) + 1):
   for d: Dictionary in tile_index.get(Vector2i(x, z), []):
    if desired(d, point):
     zones.append(d)
 zones.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
  if (a.tier == "physics") != (b.tier == "physics"):
   return a.tier == "physics"
  return tile_distance_squared(a, point) < tile_distance_squared(b, point))
 return zones

func scene_path(d: Dictionary) -> String:
 var id := str(d.id)
 if final_cells.has(id):return final_cells[id]
 if staged_paths.has(id):
  return staged_paths[id]
 var path := str(d.path)
 var cleaned := "res://assets/v31/world/%s/%s.scn" % [cleaned_namespace, id]
 var repaired := "res://assets/v32/world/%s.scn" % id
 if shell_overrides.has(id):
  path=shell_overrides[id]
 elif prepared_world.has(id) and ResourceLoader.exists(prepared_world[id]):
  path = prepared_world[id]
 elif id in invalid_v31_scenes:
  if ResourceLoader.exists(repaired):
   path = repaired
 elif cleaned_namespace != "" and ResourceLoader.exists(cleaned):
  path = cleaned
 if clean_proof.has(id):
  var proof:Array=clean_proof[id]
  if proof[0]==path and FileAccess.get_sha256(path)==proof[2]:
   # Check only the selected source when first resolving a requested cell.
   safe_cells[id]=true
   if str(proof[1])!="":path=proof[1]
 path = movement_cells.get(id,path)
 path = corrected_roof_cells.get(id,path)
 staged_paths[id] = path
 return path

func mark_owner(node:Node,owner:Node)->void:
 for child in node.get_children():child.owner=owner;mark_owner(child,owner)
func cache_cleaned(d:Dictionary,n:Node)->void:
 if not OS.get_cmdline_user_args().has("--bake-clean-cache"):return
 if cleaned_namespace==""or RenderingServer.get_video_adapter_name()==""or n.get_meta("v31_cleaned","")==cleaned_namespace:return
 var path:String=("res://assets/v32/world/"if d.id in invalid_v31_scenes else"res://assets/v31/world/"+cleaned_namespace+"/")+str(d.id)+".scn"
 if ResourceLoader.exists(path):n.set_meta("v31_cleaned",cleaned_namespace);return
 var copy=Node3D.new();copy.name=str(n.name);copy.set_meta("v31_cleaned",cleaned_namespace)
 for source in n.get_children():
  if source.is_queued_for_deletion():continue
  if source is GeometryInstance3D and not source.visible:continue
  if source is StaticBody3D and source.collision_layer==0:continue
  var child:Node=source.duplicate();copy.add_child(child);child.owner=copy;mark_owner(child,copy)
 var packed=PackedScene.new();packed.pack(copy);DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()));var result:int=ResourceSaver.save(packed,path,ResourceSaver.FLAG_COMPRESS);copy.free()
 if result==OK:n.set_meta("v31_cleaned",cleaned_namespace)
 else:push_warning("v31区画キャッシュを保存できません: "+path)
func install(d:Dictionary,scene:PackedScene)->void:
 if active.has(d.id):return
 var n:Node=scene.instantiate();add_child(n);active[d.id]=n;active_defs[d.id]=d
 var prepared:bool=prepared_signature!=""and n.get_meta("v33_prepared_signature","")==prepared_signature
 finish_legacy(n,d,prepared)
 if d.tier=="interior":
  apply_stock_ranges(n)
  if sun_cover!=null:sun_cover.prepare(n)
 live_bytes+=int(cell_weights.get(d.id,0))
 stats.loads+=1;stats.max_resident_zones=maxi(stats.max_resident_zones,active.size())
func finish_legacy(n:Node,d:Dictionary,prepared:bool)->void:
 if safe_cells.has(d.id):
  n.set_meta("v32_core",true)
  n.set_meta("v31_cleaned",cleaned_namespace)
  n.set_meta("v32_book_stock",true)
  stats.verified_cell_hits=int(stats.get("verified_cell_hits",0))+1
  return
 if prepared:stats.prepared_hits=int(stats.get("prepared_hits",0))+1
 else:
  if n.get_meta("v31_cleaned","")!=cleaned_namespace:
   if game.has_node("V31_Sales"):game.get_node("V31_Sales").clean_chunk(n,d)
   if game.has_node("V31_Signs"):game.get_node("V31_Signs").clean_chunk(n)
   if game.has_node("V31_Sales"):cache_cleaned(d,n)
  if game.has_node("V31_Sales"):game.get_node("V31_Sales").clean_old_bookstock(n)
  if game.has_node("V32_Architecture"):game.get_node("V32_Architecture").apply_chunk(n) 
 if prepared and game.has_node("V32_Architecture"):game.get_node("V32_Architecture").apply_chunk(n)
# Tiny goods resolve to only a few pixels at mall distances. Keep full-size
# racks, brands, shells and all collision live; only trim the distant stock.
func apply_stock_ranges(chunk:Node) -> void:
 for node in chunk.get_children():
  apply_stock_range(node)

func apply_stock_range(node:Node)->void:
 if not node is MultiMeshInstance3D:return
 var batch:MultiMesh=node.multimesh
 if batch==null or batch.mesh==null or batch.instance_count==0:return
 var extent:float=batch.mesh.get_aabb().size.length()
 if extent>.90:return
 var group_radius:float=batch.get_aabb().size.length()*.5
 var end:float=maxf(22.,extent*55.)+group_radius
 if node.visibility_range_end==0. or node.visibility_range_end>end:
  node.visibility_range_end=end
  node.visibility_range_end_margin=4.

func install_sync(d: Dictionary) -> bool:
 if active.has(d.id):
  return true
 var path := scene_path(d)
 var started := Time.get_ticks_usec() if measure_initial_load else 0
 var packed: PackedScene
 if builders.has(d.id):
  var job = builders[d.id]
  while builders.has(d.id):advance_cell(job)
  return active.has(d.id)
 if warm_cache.has(d.id):
  var entry:Dictionary=warm_cache[d.id]
  packed=entry.scene
  warm_bytes-=int(entry.bytes)
  warm_cache.erase(d.id)
 elif pending.has(d.id):
  # Explicit synchronous authoring warps consume one lease whether the shared
  # queue admitted the native read yet or the resource is already ready.
  packed=ImportQueueV40.take_forced(path) as PackedScene
  pending.erase(d.id)
 else:packed=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_REUSE)
 if packed == null:
  push_error("区画を読み込めません: " + path)
  return false
 var loaded := Time.get_ticks_usec() if measure_initial_load else 0
 install(d, packed)
 if measure_initial_load:
  initial_timings.append({"id":d.id,"load_or_wait_ms":(loaded-started)/1000.,"attach_ms":(Time.get_ticks_usec()-loaded)/1000.})
 return active.has(d.id)

func facility_read(path:String,blocking:bool)->Resource:
 if facility_resources.has(path):return facility_resources[path]
 if not facility_requests.has(path):
  if blocking:
   var file:=ResourceLoader.load(path)
   if file!=null:facility_resources[path]=file
   return file
  if ImportQueueV40.request(path,"",false)!=OK:return null
  facility_requests[path]=true
 var file:Resource
 if blocking:
  file=ImportQueueV40.take_forced(path)
 else:
  var status:=ImportQueueV40.status(path)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return null
  if status==ResourceLoader.THREAD_LOAD_LOADED:file=ImportQueueV40.take(path)
 facility_requests.erase(path)
 if file!=null:facility_resources[path]=file
 return file

func facility_scene(path:String,host:Node3D,deadline:int,blocking:bool)->Node3D:
 var scene:PackedScene=facility_read(path,blocking) as PackedScene
 if scene==null:return null
 if not facility_builders.has(path):
  var job=CellBuilder.new()
  job.start(scene,{})
  facility_builders[path]=job
 var builder=facility_builders[path]
 while builder.cursor<builder.count and (blocking or Time.get_ticks_usec()<deadline):
  var mounted:Node=builder.append_one(host)
  if path==CORE_FACILITY and (mounted is NavigationRegion3D or mounted is NavigationLink3D):
   # The server can publish several map iterations while a large floor
   # assembles. Wait for the iteration following its last navigation part.
   nav_before_core=NavigationServer3D.map_get_iteration_id(game.get_world_3d().navigation_map)
 if builder.cursor<builder.count:return null
 var room:Node3D=builder.root
 builder.release_state()
 facility_builders.erase(path)
 return room

func ensure_local_systems(point:Vector3,deadline:int=0)->bool:
 var blocking:=deadline==0
 var p:=Vector2(point.x,point.z)
 var near_core:=p.distance_squared_to(p.clamp(B_CORE_MIN,B_CORE_MAX))<B_CORE_LOAD_DISTANCE*B_CORE_LOAD_DISTANCE
 if near_core and not architecture_ready:
  var rules:=facility_read(CORE_RULES,blocking)
  if rules==null:return false
  var arch=game.get_node_or_null("V32_Architecture")
  if arch==null:
   arch=load("res://architecture_stream_v40.gd").new()
   arch.name="V32_Architecture"
   game.add_child(arch)
   nav_before_core=NavigationServer3D.map_get_iteration_id(game.get_world_3d().navigation_map)
  var room:=facility_scene(CORE_FACILITY,arch,deadline,blocking)
  if room==null:return false
  arch.setup_baked(game,room,rules)
  var nav:RID=game.get_world_3d().navigation_map
  if blocking:NavigationServer3D.map_force_update(nav)
  stats.B_navigation_iteration=NavigationServer3D.map_get_iteration_id(nav)
  architecture_ready=true
  b_core_patch_queue=active.keys()
 if near_core and architecture_ready and not core_nav_ready:
  var map:RID=game.get_world_3d().navigation_map
  if blocking and NavigationServer3D.map_get_iteration_id(map)==nav_before_core:NavigationServer3D.map_force_update(map)
  var iteration:=NavigationServer3D.map_get_iteration_id(map)
  if iteration==nav_before_core:return false
  core_nav_ready=true
  stats.B_navigation_iteration=iteration
 var arch:Node=game.get_node_or_null("V32_Architecture")
 while not b_core_patch_queue.is_empty() and (blocking or Time.get_ticks_usec()<deadline):
  var id:String=b_core_patch_queue.pop_front()
  if active.has(id):arch.apply_chunk(active[id])
 if not b_core_patch_queue.is_empty():return false
 if game.animator!=null and game.animator.has_method("ensure_near"):
  if blocking:game.animator.ensure_near(point)
  elif not game.animator.ensure_near_budgeted(point,deadline):return false
 if signs_stream!=null:
  if blocking:signs_stream.ensure_near(point)
  elif not signs_stream.ensure_near_budgeted(point,deadline):return false
 if not exterior_loaded and game.has_node("V31_Sales"):
  for site:Vector3 in exterior_positions:
   if p.distance_squared_to(Vector2(site.x,site.z))>=155.*155.:continue
   var exterior=game.get_node_or_null("V32_C_Exterior")
   if exterior==null:
    exterior=load("res://exterior_v32.gd").new()
    exterior.name="V32_C_Exterior"
    game.add_child(exterior)
    exterior.game=game
    exterior.report=game.read_json("res://source/v40_stream/canopies.json")
   var room:=facility_scene(CANOPIES,exterior,deadline,blocking)
   if room==null:return false
   exterior_loaded=true
   break
 return true

func prepare_position(point: Vector3) -> void:
 if is_instance_valid(game.staff): game.staff.prepare_labels(point)
 # Authoring and automated QA can prepare a specific inspection point synchronously.
 if is_traveling():
  cancel_travel()
 ensure_local_systems(point)
 for d: Dictionary in needed_zones(point):
  install_sync(d)
 retire(point)
 if signs_stream != null:
  signs_stream.retire_far(point)
 if is_instance_valid(mall_art_v35) and game.player.position.distance_squared_to(point) < 0.01:
  mall_art_v35.update_near()

func estimated_world_bytes()->int:
 # Input file weights include the transitive resource payload; count every tile
 # conservatively even when geometry is shared. This is a residency estimate,
 # separate from the process working set or the driver's VRAM allocation.
 var scheduled:=0
 for id:String in pending:scheduled+=int(cell_weights.get(id,0))
 for id:String in builders:scheduled+=int(cell_weights.get(id,0))
 return 3*(live_bytes+disposal_bytes+scheduled+warm_bytes+stations.input_bytes())

func sample_pressure()->void:
 var size:=estimated_world_bytes()
 pressure_peak_bytes=maxi(pressure_peak_bytes,size)
 var on:=size>=high_bytes if not pressure_active else size>int(high_bytes*.77)
 if on==pressure_active:return
 pressure_active=on
 pressure_changes+=1
 if on:
  warm_cache.clear()
  warm_bytes=0
 last_scheduled_position=Vector3.INF

func optional_under_pressure(d:Dictionary,point:Vector3)->bool:
 if not pressure_active or d.tier not in ["detail","interior"]:return false
 if tile_distance_squared(d,point)<=60.*60.:return false
 if not desired(d,point):return true
 var f:Vector3=-game.player.global_basis.z
 var v:=Vector3((float(d.x)+.5)*TILE_SIZE_M-point.x,0,(float(d.z)+.5)*TILE_SIZE_M-point.z)
 # The entire tile is behind the camera, allowing for the full half diagonal.
 return v.dot(f)<-35.

func dispose_later(node:Node3D,id:String)->void:
 node.hide()
 var bytes:=int(cell_weights.get(id,0))
 disposal_bytes+=bytes
 node.set_meta("v40_dispose_bytes",bytes)
 deallocating.append(node)

func cache_scene(id:String,scene:PackedScene)->void:
 if pressure_active or warm_cache.has(id):return
 var bytes:=int(cell_weights.get(id,131072))
 warm_cache[id]={"scene":scene,"bytes":bytes,"time":Time.get_ticks_msec()}
 warm_bytes+=bytes
 while warm_cache.size()>WARM_CACHE_LIMIT or warm_bytes>WARM_CACHE_BYTES:
  var oldest:String=warm_cache.keys()[0]
  warm_bytes-=int(warm_cache[oldest].bytes)
  warm_cache.erase(oldest)

func begin_request(d: Dictionary) -> bool:
 var path := scene_path(d)
 var result := ImportQueueV40.request(path, "PackedScene", false, ResourceLoader.CACHE_MODE_REUSE)
 if result != OK:
  failed_paths[d.id]=error_string(result)
  return false
 pending[d.id] = {"definition":d,"path":path,"started":Time.get_ticks_usec()}
 ImportQueueV40.ensure_limit()
 if ImportQueueV40.limit>0:
  stats.threaded_requests+=1
  stats.max_threaded_requests=maxi(int(stats.get("max_threaded_requests",0)),pending.size())
 else:stats.serial_cell_requests=int(stats.get("serial_cell_requests",0))+1
 return true

func drain_requests(_point:Vector3,deadline:int)->void:
 for id:String in pending.keys():
  if Time.get_ticks_usec()>=deadline:break
  var task:Dictionary=pending[id]
  var status:=ImportQueueV40.status(task.path)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  pending.erase(id)
  if status!=ResourceLoader.THREAD_LOAD_LOADED:
   failed_paths[id]="load status %d"%status
   continue
  var packed:PackedScene=ImportQueueV40.take(task.path)
  if packed==null:
   failed_paths[id]="empty PackedScene"
   continue
  if wanted.has(id) and not active.has(id) and not builders.has(id):
   begin_cell(task.definition,packed,task.started)
  elif not active.has(id) and desired(task.definition,_point,true):cache_scene(id,packed)

func begin_cell(d:Dictionary,scene:PackedScene,started:int)->void:
 var job=CellBuilder.new()
 job.start(scene,d)
 builders[d.id]=job
 if measure_initial_load:
  initial_timings.append({"id":d.id,"load_or_wait_ms":(Time.get_ticks_usec()-started)/1000.,"attach_ms":0.})
  job.set_meta("timing",initial_timings.size()-1)

func advance_cell(job)->void:
 var d:Dictionary=job.definition
 var tick:=Time.get_ticks_usec()
 # Native construction is cheaper than per-property GDScript replay. Restrict
 # it to tiny fully verified visual cells, keeping bodies and large chunks on
 # the incremental path even at the entrance.
 if job.cursor==0 and job.count<=9 and d.tier in ["shell","detail"] and safe_cells.has(d.id):
  job.root=job.source.instantiate()
  job.root.scene_file_path=scene_path(d)
  add_child(job.root)
  job.cursor=job.count
  WalkBudget.record_unit(&"small_native_cell",tick)
  job.attach_usec+=Time.get_ticks_usec()-tick
  stats.small_native_cells=int(stats.get("small_native_cells",0))+1
 elif job.cursor<job.count:
  var child:Node=job.append_one(self)
  WalkBudget.record_unit(&"node_mount",tick)
  if job.cursor==1:job.root.scene_file_path=scene_path(d)
  if d.tier=="interior" and child is GeometryInstance3D:
   apply_stock_range(child)
   if sun_cover!=null:sun_cover.prepare_one(child)
  job.attach_usec+=Time.get_ticks_usec()-tick
  if job.cursor<job.count:return
 var n:Node3D=job.root
 var prepared:bool=prepared_signature!="" and n.get_meta("v33_prepared_signature","")==prepared_signature
 var finish_start:=Time.get_ticks_usec()
 # v40 proof uses final native geometry/collision, including signs and the B
 # escalator floor replacement. Other producer cells still follow v39 rules.
 if safe_cells.has(d.id):
  finish_legacy(n,d,prepared)
 elif prepared and not architecture_ready:
  stats.prepared_hits=int(stats.get("prepared_hits",0))+1
 else:
  if job.filter_cursor<0:
   job.live_branches=n.get_children()
   job.staging=Node3D.new()
   job.staging.scene_file_path=n.scene_file_path
   n.add_child(job.staging)
   job.filter_cursor=0
  if job.filter_cursor<job.live_branches.size():
   var branch=job.live_branches[job.filter_cursor]
   job.filter_cursor+=1
   if is_instance_valid(branch):
    branch.reparent(job.staging,false)
    for tag:StringName in [&"v31_cleaned",&"v32_core",&"v32_book_stock"]:
     if n.has_meta(tag):job.staging.set_meta(tag,n.get_meta(tag))
     elif job.staging.has_meta(tag):job.staging.remove_meta(tag)
    clean_one_branch(job.staging,d,prepared)
    for survivor:Node in job.staging.get_children():
     if survivor.is_queued_for_deletion():
      job.staging.remove_child(survivor)
      continue
     survivor.reparent(n,false)
   job.attach_usec+=Time.get_ticks_usec()-finish_start
   return
  job.staging.free()
  if architecture_ready:n.set_meta("v32_core",true)
  if prepared:stats.prepared_hits=int(stats.get("prepared_hits",0))+1
 job.attach_usec+=Time.get_ticks_usec()-finish_start
 if job.has_meta("timing"):initial_timings[job.get_meta("timing")].attach_ms=job.attach_usec/1000.
 active[d.id]=n
 active_defs[d.id]=d
 live_bytes+=int(cell_weights.get(d.id,0))
 builders.erase(d.id)
 job.release_state()
 stats.loads+=1
 stats.max_resident_zones=maxi(stats.max_resident_zones,active.size())

func clean_one_branch(section:Node3D,d:Dictionary,prepared:bool)->void:
 var sales:Node=game.get_node_or_null("V31_Sales")
 if not prepared:
  if section.get_meta("v31_cleaned","")!=cleaned_namespace:
   if sales!=null:sales.clean_chunk(section,d)
   if signs_stream!=null:signs_stream.clean_chunk(section)
  if sales!=null:sales.clean_old_bookstock(section)
 if architecture_ready:game.get_node("V32_Architecture").apply_chunk(section)

func update_wanted(queue:Array)->void:
 wanted.clear()
 for d:Dictionary in queue:wanted[d.id]=true
 # A turn or canceled transfer supersedes unfinished off-route builds. Completed
 # native I/O stays in the bounded cache. Never wait for an obsolete request.
 for id:String in builders.keys():
  if wanted.has(id):continue
  var job=builders[id]
  if is_instance_valid(job.root):
   dispose_later(job.root,id)
  job.release_state()
  builders.erase(id)
  stats.canceled_cells=int(stats.get("canceled_cells",0))+1

func process_zone_queue(queue:Array,point:Vector3,deadline:int)->bool:
 if not deallocating.is_empty():drain_disposals(mini(deadline,Time.get_ticks_usec()+250))
 stations.poll(mini(deadline,Time.get_ticks_usec()+250))
 drain_requests(point,deadline)
 while not queue.is_empty() and Time.get_ticks_usec()<deadline:
  var d:Dictionary=queue.front()
  if not wanted.has(d.id) or active.has(d.id) or pending.has(d.id) or builders.has(d.id):
   queue.pop_front()
   continue
  if failed_paths.has(d.id):return false
  if stream_ready and not is_traveling() and optional_under_pressure(d,point):
   queue.pop_front()
   wanted.erase(d.id)
   pressure_skips+=1
   continue
  if builders.size()+pending.size()>=MAX_BUILDERS or deallocating.size()+builders.size()+pending.size()>=DISPOSAL_LIMIT+MAX_BUILDERS:break
  var module_path:=scene_path(d)
  if stations.matches(d.id,module_path):
   var from_bank:PackedScene=stations.scene(d.id)
   if from_bank==null:break
   queue.pop_front()
   begin_cell(d,from_bank,Time.get_ticks_usec())
   stats.arrival_bundle_hits=int(stats.get("arrival_bundle_hits",0))+1
  elif warm_cache.has(d.id):
   queue.pop_front()
   var hit:Dictionary=warm_cache[d.id]
   warm_cache.erase(d.id)
   warm_bytes-=int(hit.bytes)
   begin_cell(d,hit.scene,Time.get_ticks_usec())
   stats.cached_reads=int(stats.get("cached_reads",0))+1
  elif pending.size()<MAX_STREAM_REQUESTS:
   queue.pop_front()
   if not begin_request(d):return false
  else:break
 # Chronological build order approximates the priority of issued reads; ensure
 # even newly ready collision in the immediate tile overtakes distant goods.
 var work:=builders.values()
 var immediate=Vector2i(floori(point.x/TILE_SIZE_M),floori(point.z/TILE_SIZE_M))
 work.sort_custom(func(a,b):
  var da:Dictionary=a.definition
  var db:Dictionary=b.definition
  var pa:bool=da.tier=="physics" and immediate==Vector2i(da.x,da.z)
  var pb:bool=db.tier=="physics" and immediate==Vector2i(db.x,db.z)
  if pa!=pb:return pa
  return tile_distance_squared(da,point)<tile_distance_squared(db,point))
 for job in work:
  while builders.has(job.definition.id) and Time.get_ticks_usec()<deadline:advance_cell(job)
  if Time.get_ticks_usec()>=deadline:break
 return true

# First occupants need the complete shell and floor, plus the sales area they can
# actually see. Schedule distant or other-storey goods in their usual queues.
func arrival_zones(point: Vector3, facing: Vector3, needed: Array) -> Array:
 var first: Array = []
 var level := 0
 if point.y < -1.: level = -1
 elif point.y > 15.4: level = 3
 elif point.y > 9.8: level = 2
 elif point.y > 4.5: level = 1
 for d: Dictionary in needed:
  var distance2 := tile_distance_squared(d, point)
  var centre := Vector3((float(d.x)+.5)*TILE_SIZE_M,point.y,(float(d.z)+.5)*TILE_SIZE_M)
  var in_front := (centre-point).dot(facing)>0.
  match d.tier:
   "physics":
    if distance2<=32.*32.:first.append(d)
   "shell":
    if distance2<=64.*64. or (in_front and distance2<=106.*106.):first.append(d)
   "event":
    if distance2<=64.*64.:first.append(d)
   "interior","detail":
    if int(d.level)==level and (distance2<=22.*22. or (in_front and distance2<=43.*43.)):first.append(d)
    elif absi(int(d.level)-level)==1 and in_front and distance2<=12.*12.:first.append(d)
 return first

func install_initial(point:Vector3)->bool:
 # Real startup shares the frame-budgeted local facilities path used for
 # accepted station transfers. Synchronous reads remain for explicit QA warps.
 while not ensure_local_systems(point,Time.get_ticks_usec()+ARRIVAL_BUDGET_USEC):
  await get_tree().process_frame
 var tick:=Time.get_ticks_usec()
 var needed:=init_plan
 var queue:=needed.duplicate()
 var old_cap:=Engine.max_fps
 Engine.max_fps=144
 var first_counts:=0
 stats.initial_install_budget_ms=ARRIVAL_BUDGET_USEC/1000.
 stats.initial_install_max_ms=0.
 stats.initial_loader="Threaded local shell, floor collision and first-view stock; remaining cells follow motion and floor-transfer predictions."
 while first_counts<needed.size():
  var slice:=Time.get_ticks_usec()
  if not process_zone_queue(queue,point,slice+ARRIVAL_BUDGET_USEC):
   Engine.max_fps=old_cap
   game.results={"version":"v40","startup_failed":true,"failed_cells":failed_paths.duplicate()}
   push_error("起動区画を読み込めません: "+str(failed_paths))
   return false
  stats.initial_install_max_ms=maxf(stats.initial_install_max_ms,(Time.get_ticks_usec()-slice)/1000.)
  first_counts=0
  for d:Dictionary in needed:
   if active.has(d.id):first_counts+=1
   elif failed_paths.has(d.id):
    Engine.max_fps=old_cap
    game.results={"version":"v40","startup_failed":true,"failed_cells":failed_paths.duplicate()}
    return false
  if first_counts<needed.size():await get_tree().process_frame
 Engine.max_fps=old_cap
 measure_initial_load=false
 if not initial_timings.is_empty():stats.initial_files=initial_timings
 stats.initial_required_zones=needed.size()
 stats.initial_completed_zones=first_counts
 stats.initial_install_wall_ms=(Time.get_ticks_usec()-tick)/1000.
 return true

func detach_chunk(id: String) -> void:
 var node: Node = active[id]
 active.erase(id)
 live_bytes-=int(cell_weights.get(id,0))
 active_defs.erase(id)
 hidden_for_retirement.erase(id)
 dispose_later(node,id)
 stats.unloads += 1

func drain_disposals(deadline:int)->void:
 while not deallocating.is_empty() and Time.get_ticks_usec()<deadline:
  var n:Node=deallocating.front()
  if not is_instance_valid(n):
   deallocating.pop_front()
  elif n.get_child_count()>0:
   n.get_child(n.get_child_count()-1).free()
  else:
   disposal_bytes-=int(n.get_meta("v40_dispose_bytes",0))
   n.free()
   deallocating.pop_front()

func retire(point: Vector3) -> void:
 # Inspection and synchronous API yield a deterministic resident set.
 for id: String in active.keys():
  if not desired(active_defs[id], point, true):
   detach_chunk(id)
 reveal_retained_chunks(point)
 retirement_queue.clear()
 drain_disposals(Time.get_ticks_usec()+10000000)

func reveal_retained_chunks(point: Vector3) -> void:
 for id: String in hidden_for_retirement.keys():
  if desired(active_defs[id],point,true) and not optional_under_pressure(active_defs[id],point):
   active[id].show()
   hidden_for_retirement.erase(id)

func queue_retirements(point: Vector3) -> void:
 reveal_retained_chunks(point)
 retirement_queue.clear()
 for id: String in active.keys():
  if not desired(active_defs[id],point,true) or optional_under_pressure(active_defs[id],point):
   retirement_queue.append(id)
 stats.max_retire_queue = maxi(retirement_queue.size(), int(stats.get("max_retire_queue", 0)))

func hide_retiring_chunks() -> int:
 var count := 0
 for id: String in retirement_queue:
  var chunk: Node3D = active[id]
  if chunk.visible:
   chunk.hide()
   hidden_for_retirement[id] = true
   count += 1
 return count

func drain_retirements(point: Vector3, deadline_usec: int, keep_target: Vector3 = Vector3.INF) -> void:
 if Engine.get_process_frames() < retirement_resume_frame:
  return
 var work := 0
 while not retirement_queue.is_empty() and work < MAX_RETIREMENTS_PER_FRAME and Time.get_ticks_usec() < deadline_usec:
  var id: String = retirement_queue.pop_front()
  if deallocating.size()>=DISPOSAL_LIMIT:
   retirement_queue.push_front(id)
   break
  if active.has(id) and (not desired(active_defs[id],point,true) or optional_under_pressure(active_defs[id],point)):
   if keep_target.is_finite() and desired(active_defs[id], keep_target, true):
    continue
   # Collision shapes and render resources are reclaimed at the end of this frame.
   detach_chunk(id)
   work += 1

func register_transfer(a:Vector3,b:Vector3)->void:
 var cell:=Vector2i(floori(a.x/TILE_SIZE_M),floori(a.z/TILE_SIZE_M))
 if not transfers.has(cell):transfers[cell]=[]
 transfers[cell].append([a,b])

func schedule()->void:
 var point:Vector3=game.player.position
 var direction:Vector3=-game.player.transform.basis.z
 direction.y=0.
 var velocity:Vector3=game.player.velocity
 velocity.y=0.
 last_scheduled_position=point
 last_facing=direction
 retry_zone_schedule=false
 plan_generation+=1
 pending_plan={"point":point,"facing":direction.normalized(),"predicted":point+velocity.limit_length(9.)*3.2,"generation":plan_generation}
 run_planner()
 queue_retirements(point)
 if signs_stream!=null:signs_stream.retire_far(point)

func run_planner()->void:
 if planner_task>=0:
  if not WorkerThreadPool.is_task_completed(planner_task):return
  WorkerThreadPool.wait_for_task_completion(planner_task)
  planner_task=-1
  if requested_generation==plan_generation and not is_traveling():
   view_queue=planner.result
   update_wanted(view_queue)
   queued_high_water=maxi(queued_high_water,view_queue.size())
  planner=null
 if pending_plan.is_empty():return
 planner=PriorityJob.new()
 planner.index=tile_index
 planner.transfers=transfers
 planner.point=pending_plan.point
 planner.facing=pending_plan.facing
 planner.predicted=pending_plan.predicted
 planner.fair=fair_enabled
 requested_generation=pending_plan.generation
 pending_plan={}
 planner_task=WorkerThreadPool.add_task(Callable(planner,"run"),false,"v40 nearby floors and transfer approach")

func release_old_reads()->void:
 var now:=Time.get_ticks_msec()
 if now-last_cache_sweep<2000:return
 last_cache_sweep=now
 for id:String in warm_cache.keys():
  var entry:Dictionary=warm_cache[id]
  if now-int(entry.time)>7500:
   warm_bytes-=int(entry.bytes)
   warm_cache.erase(id)

func collision_due(point:Vector3)->bool:
 var tile:=Vector2i(floori(point.x/TILE_SIZE_M),floori(point.z/TILE_SIZE_M))
 for x in range(tile.x-1,tile.x+2):
  for z in range(tile.y-1,tile.y+2):
   var id:="physics_-9_%d_%d"%[x,z]
   if active.has(id):continue
   var dx:=maxf(0.,absf(point.x-(x+.5)*TILE_SIZE_M)-24.)
   var dz:=maxf(0.,absf(point.z-(z+.5)*TILE_SIZE_M)-24.)
   if dx*dx+dz*dz<81. and wanted.has(id):return true
 return false

func perf_snapshot()->Dictionary:
 return {"native_io":ImportQueueV40.metrics(),"world_estimated_bytes":estimated_world_bytes(),"world_estimate_peak_bytes":pressure_peak_bytes,"world_soft_limit_bytes":high_bytes,"pressure":pressure_active,"pressure_state_changes":pressure_changes,"pressure_skips":pressure_skips,"pending_disposal_input_bytes":disposal_bytes,"shared_walk_budget":walk_budget.snapshot() if walk_budget else {},"cell_resident_estimated_bytes":live_bytes,"resident_cells":active.size(),"warm_resources":warm_cache.size(),"arrival_bundles":stations.loaded.size(),"station_reads":stations.reads.size(),"reused_external_paths":stations.paths_promoted,"warm_estimated_bytes":warm_bytes,"reading":pending.size(),"assembling":builders.size(),"queue":view_queue.size(),"retiring":deallocating.size()+retirement_queue.size(),"queue_high_water":queued_high_water,"last_main_stream_usec":slice_last_usec,"peak_main_stream_usec":slice_peak_usec,"slice_samples":slice_sample_count,"planning_worker":planner_task>=0,"cache_hits":stats.get("cached_reads",0),"threaded_reads":stats.threaded_requests,"canceled_cells":stats.get("canceled_cells",0)}

func is_traveling() -> bool:
 return not travel.is_empty()

func request_travel(index: int) -> void:
 if not stream_ready or index<0 or index>=3:return
 if is_traveling():
  if travel.get("station",-1)==index:return
  cancel_travel()
 var shot: Dictionary = camera_shots[[0, 2, 4][index]]
 begin_transfer(shot,["A館","B館","C館"][index],index)

func request_location(point:Vector3,yaw:float,pitch:float,label:String)->bool:
 if not stream_ready or is_traveling() or not point.is_finite() or not is_finite(yaw) or not is_finite(pitch):return false
 var eye:=point+Vector3.UP*1.65
 var dir:=Vector3(-sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch))
 var target:=eye+dir
 var shot:Dictionary={"eye":[eye.x,eye.y,eye.z],"look":[target.x,target.y,target.z],"fov":game.player.camera.fov}
 return begin_transfer(shot,label,-1)

func checked_floor(point:Vector3)->Dictionary:
 var space:PhysicsDirectSpaceState3D=game.player.get_world_3d().direct_space_state
 var query:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.24,point-Vector3.UP*.52,1,[game.player.get_rid()])
 var hit:=space.intersect_ray(query)
 if hit.is_empty() or hit.normal.y<.58:return {}
 return hit

func begin_transfer(shot:Dictionary,label:String,station:int)->bool:
 var transfer_started:=Time.get_ticks_usec()
 var point:Vector3=game.v3(shot.get("walk_eye",shot.eye))-Vector3.UP*1.65
 if game.player.position.distance_squared_to(point)<.09 and not checked_floor(point).is_empty():
  game.apply_interactive_camera_pose(shot)
  return true
 var look:Vector3=game.v3(shot.look)-(point+Vector3.UP*1.65)
 look.y=0.
 if station<0:
  for i in 3:
   var cs:Dictionary=camera_shots[i*2]
   var landing:Vector3=game.v3(cs.get("walk_eye",cs.eye))-Vector3.UP*1.65
   if point.distance_squared_to(landing)<2.25:
    station=i
    break
 if is_instance_valid(mall_art_v35):mall_art_v35.arrival_peaks.clear()
 if station>=0:stations.request(station,true)
 else:stations.release_target()
 var all_zones := needed_zones(point)
 var needed := arrival_zones(point, look.normalized(), all_zones)
 plan_generation+=1
 pending_plan={}
 update_wanted(needed)
 var sales = game.get_node("V31_Sales")
 travel = {
  "station":station, "art_ready":false,
  "wing": label, "point": point, "shot": shot, "facing": look.normalized(), "deferred_goods": all_zones.size()-needed.size(),
  "started": transfer_started, "queue": needed.duplicate(), "needed": needed,
  "player_physics": game.player.is_physics_processing(), "player_input": game.player.input_enabled,
  "elevator_physics": game.elevators.is_physics_processing(), "sales_process": sales.is_processing(),
  "phase_peaks_ms": {}, "local_ready": false, "local_ms": 0.0, "zones_ms": 0.0, "sales_prepare_ms": 0.0, "crowd_prepare_ms": 0.0,
  "max_slice_ms": 0.0, "sales_ready": false, "customers_ready": false,
  "paused_source_render": RenderingServer.is_render_loop_enabled() and DisplayServer.get_name() != "headless", "original_3d_state": get_viewport().disable_3d
 }
 # The player is paused during transfer. Rendering the source wing competes
 # with the deferred resource queue, and recent 2D FPS is not a valid 3D load estimate.
 if travel.paused_source_render:
  get_viewport().disable_3d = true
 if game.shoppers_v18.has_method("prefetch_near"):game.shoppers_v18.prefetch_near(point,true)
 if sales.has_method("prefetch_arrival"):sales.prefetch_arrival(point,look.normalized())
 game.player.reset_motion_state()
 game.player.input_enabled = false
 game.player.set_physics_process(false)
 game.elevators.set_physics_process(false)
 sales.set_process(false)
 staged_floor_sync = false
 game.interaction_notice = travel.wing + "を準備中  |  Escで中止"
 game.notice_seconds = 0.5
 return true

func cancel_travel() -> void:
 if travel.is_empty():
  return
 var progress := travel
 travel = {}
 stations.release_target()
 plan_generation+=1
 pending_plan={}
 update_wanted(needed_zones(game.player.position))
 last_scheduled_position=Vector3.INF
 staged_floor_sync = false
 get_viewport().disable_3d = progress.original_3d_state
 game.shoppers_v18.discard_staged()
 queue_retirements(game.player.position)
 if signs_stream != null:
  signs_stream.retire_far(game.player.position)
 var sales = game.get_node("V31_Sales")
 if sales.has_method("commit_arrival"):sales.commit_arrival(game.player.global_position,-game.player.global_basis.z)
 else:sales.update_near()
 sales.set_process(progress.sales_process)
 game.player.input_enabled = progress.player_input
 game.player.set_physics_process(progress.player_physics)
 game.elevators.set_physics_process(progress.elevator_physics)
 game.interaction_notice = "館の移動を中止しました"
 game.notice_seconds = 2.0

func complete_travel() -> void:
 # Physics bodies are synchronized before the camera is handed to the destination.
 staged_floor_sync = true
 var token: int = travel.started
 await get_tree().physics_frame
 await get_tree().physics_frame
 if travel.is_empty() or int(travel.started) != token:
  return
 var progress := travel
 var point: Vector3 = progress.point
 if checked_floor(point).is_empty():
  cancel_travel()
  game.interaction_notice = "移動先の床を確認できませんでした"
  return
 var commit_start := Time.get_ticks_usec()
 game.apply_interactive_camera_pose(progress.shot)
 game.staff.prepare_labels(point)
 queue_retirements(point)
 # Retire rendering before exposing the destination view. Keep the existing
 # collision bodies alive until the normal bounded retirement queue drains.
 var hidden_count := hide_retiring_chunks()
 retirement_resume_frame = Engine.get_process_frames() + HANDOVER_RETIREMENT_DELAY_FRAMES
 if signs_stream != null:
  signs_stream.retire_far(point)
 var retire_done := Time.get_ticks_usec()
 game.shoppers_v18.activate_staged()
 game.shoppers_v18.update_near()
 var crowd_done := Time.get_ticks_usec()
 var sales = game.get_node("V31_Sales")
 if sales.has_method("commit_arrival"):sales.commit_arrival(point,progress.facing)
 else:sales.update_near()
 sales.set_process(progress.sales_process)
 var sale_done := Time.get_ticks_usec()
 var art: Node = game.get_node_or_null("V34_Mall_Art")
 for layer in [art,mall_art_v35]:
  if not is_instance_valid(layer):continue
  if layer.has_method("commit_arrival"):layer.commit_arrival(point)
  elif layer.has_method("update_near"):layer.update_near()
 game.player.input_enabled = progress.player_input
 game.player.set_physics_process(progress.player_physics)
 game.elevators.set_physics_process(progress.elevator_physics)
 travel_history.append({
  "wing": progress.wing,
  "loaded_chunks_at_handover": progress.needed.size(),
  "deferred_merchandise": progress.deferred_goods,
  "prepare_ms": (Time.get_ticks_usec() - token) / 1000.0,
  "arrival_archive_io_ms": stations.last_io_ms if progress.station>=0 else null,
  "local_system_ms": progress.local_ms,
  "peak_main_thread_by_phase_ms":progress.phase_peaks_ms,
  "peak_public_installation_ms":mall_art_v35.arrival_peaks.duplicate() if is_instance_valid(mall_art_v35) else {},
  "zone_queue_main_thread_ms": progress.zones_ms,
  "sales_prepare_main_thread_ms": progress.sales_prepare_ms,
  "crowd_prepare_main_thread_ms": progress.crowd_prepare_ms,
  "old_visual_chunks_hidden_at_handover": hidden_count,
  "longest_measured_install_or_local_slice_ms": progress.max_slice_ms,
  "commit_retirement_ms": (retire_done - commit_start) / 1000.0,
  "commit_crowd_ms": (crowd_done - retire_done) / 1000.0,
  "commit_sales_ms": (sale_done - crowd_done) / 1000.0,
  "commit_finish_ms": (Time.get_ticks_usec() - sale_done) / 1000.0,
  "low_fps_source_3d_pause": progress.paused_source_render
 })
 if travel_history.size() > 32:
  travel_history.pop_front()
 get_viewport().disable_3d = progress.original_3d_state
 game.notice_seconds = 0.0
 travel.clear()
 stations.release_target()
 staged_floor_sync = false
 last_scheduled_position=Vector3.INF
 elapsed = 0.25

func report_phase(label:String,started:int)->float:
 var elapsed_ms:=(Time.get_ticks_usec()-started)*.001
 travel.phase_peaks_ms[label]=maxf(float(travel.phase_peaks_ms.get(label,0.)),elapsed_ms)
 return elapsed_ms

func progress_travel() -> void:
 if staged_floor_sync:
  return
 var point: Vector3 = travel.point
 var begin := Time.get_ticks_usec()
 drain_retirements(game.player.position, begin + 1500, point)
 var phase_start := Time.get_ticks_usec()
 if not travel.local_ready:
  travel.local_ready=ensure_local_systems(point,begin+ARRIVAL_BUDGET_USEC)
  travel.local_ms += report_phase("navigation_es_and_signs",phase_start)
 else:
  if not process_zone_queue(travel.queue, point, begin + ARRIVAL_BUDGET_USEC):
   cancel_travel()
   game.interaction_notice = "移動先の区画を読み込めませんでした"
   return
  travel.zones_ms += report_phase("native_tiles",phase_start)
 travel.max_slice_ms = maxf(travel.max_slice_ms, (Time.get_ticks_usec() - begin) / 1000.0)
 var loaded := 0
 for d: Dictionary in travel.needed:
  if active.has(d.id):
   loaded += 1
 game.interaction_notice = "%sを準備中 %d / %d  |  Escで中止" % [travel.wing, loaded, travel.needed.size()]
 game.notice_seconds = 0.5
 if loaded == travel.needed.size():
  game.interaction_notice = travel.wing + "の店舗・来館者を準備中  |  Escで中止"
  var sales = game.get_node("V31_Sales")
  if not travel.sales_ready:
   phase_start = Time.get_ticks_usec()
   travel.sales_ready = not sales.has_method("prepare_near") or sales.prepare_arrival(point, travel.facing, begin + ARRIVAL_BUDGET_USEC)
   travel.sales_prepare_ms += report_phase("retail",phase_start)
  if travel.sales_ready and not travel.customers_ready:
   phase_start = Time.get_ticks_usec()
   travel.customers_ready = game.shoppers_v18.prepare_near(point, begin + ARRIVAL_BUDGET_USEC)
   travel.crowd_prepare_ms += report_phase("visitors",phase_start)
  travel.max_slice_ms = maxf(travel.max_slice_ms, (Time.get_ticks_usec() - begin) / 1000.0)
  if travel.sales_ready and travel.customers_ready:
   var art_start:=Time.get_ticks_usec()
   travel.art_ready=prepare_arrival_art(point,begin+ARRIVAL_BUDGET_USEC)
   report_phase("public_space",art_start)
   travel.max_slice_ms=maxf(travel.max_slice_ms,(Time.get_ticks_usec()-begin)*.001)
   if travel.art_ready:complete_travel()
 elif travel.queue.is_empty() and pending.is_empty() and builders.is_empty():
  # Failed requests receive one synchronous retry. A missing file leaves the player at the original floor.
  for d: Dictionary in travel.needed:
   if not active.has(d.id):
    travel.queue.append(d)

func prepare_arrival_art(point:Vector3,deadline:int)->bool:
 for layer in [game.get_node_or_null("V34_Mall_Art"),mall_art_v35]:
  if is_instance_valid(layer) and layer.has_method("prepare_arrival"):
   if Time.get_ticks_usec()>=deadline or not layer.prepare_arrival(point,deadline):return false
 return true

func _process(dt: float) -> void:
 if not stream_ready:
  return
 if is_traveling():
  progress_travel()
  return
 var submission:=Time.get_ticks_usec()
 walk_budget.offer(&"world",_walk_stream_step,dt,collision_due(game.player.position),submission)

func _walk_stream_step(dt:float,deadline:int)->void:
 var start:=Time.get_ticks_usec()
 var point:Vector3=game.player.position
 var facing:Vector3=-game.player.transform.basis.z
 elapsed+=dt
 if elapsed>.19:
  elapsed=0.
  if retry_zone_schedule or not last_scheduled_position.is_finite() or point.distance_squared_to(last_scheduled_position)>3.24 or absf(point.y-last_scheduled_position.y)>.40 or facing.dot(last_facing)<.87:
   schedule()
   local_scheduled_point=point
 sample_pressure()
 if deallocating.size()>=DISPOSAL_LIMIT and not collision_due(point):
  drain_disposals(deadline)
  if Time.get_ticks_usec()>=deadline:return
 if local_scheduled_point.is_finite() and ensure_local_systems(local_scheduled_point,deadline):local_scheduled_point=Vector3.INF
 run_planner()
 if not process_zone_queue(view_queue,point,deadline):retry_zone_schedule=true
 drain_retirements(point,deadline)
 drain_disposals(deadline)
 if Time.get_ticks_usec()<deadline:release_old_reads()
 slice_last_usec=Time.get_ticks_usec()-start
 slice_peak_usec=maxi(slice_peak_usec,slice_last_usec)
 slice_sample_count+=1

func settle()->void:
 var point:Vector3=game.player.position
 prepare_position(point)
 var sales:Node=game.get_node_or_null("V31_Sales")
 if sales!=null and sales.has_method("prepare_arrival"):
  var facing:Vector3=-game.player.global_basis.z
  while not sales.prepare_arrival(point,facing,Time.get_ticks_usec()+ARRIVAL_BUDGET_USEC):await get_tree().process_frame
 while not prepare_arrival_art(point,Time.get_ticks_usec()+ARRIVAL_BUDGET_USEC):await get_tree().process_frame
 for layer in [game.get_node_or_null("V34_Mall_Art"),mall_art_v35]:
  if is_instance_valid(layer) and layer.has_method("commit_arrival"):layer.commit_arrival(point)
 for i in 3:await get_tree().physics_frame
func set_fair(value:bool)->void:
 if fair_enabled==value:return
 fair_enabled=value
 var id:="event_0_0_0"
 if not value:
  if active.has(id):
   # The event is one authored group. Remove its collisions and visuals
   # together on the developer toggle, without rebuilding every nearby tile.
   var event:Node=active[id]
   active.erase(id);active_defs.erase(id);hidden_for_retirement.erase(id)
   live_bytes-=int(cell_weights.get(id,0))
   event.get_parent().remove_child(event)
   event.queue_free()
   stats.unloads+=1
  if builders.has(id):
   var job=builders[id]
   if is_instance_valid(job.root):
    job.root.get_parent().remove_child(job.root)
    job.root.queue_free()
   builders.erase(id)
   job.release_state()
 wanted.erase(id)
 schedule()
 if value and not fair_zone.is_empty() and desired(fair_zone,game.player.position):
  wanted[id]=true
  view_queue.push_front(fair_zone)
func resident_counts()->Dictionary:
 var result:Dictionary={"resident_zones":active.size(),"available_zones":definitions.size(),"pending":pending.size(),"retirement_queue":retirement_queue.size(),"nodes":0,"physics_bodies":0,"render_nodes":0}
 for n in active.values():
  var nodes:Array=n.find_children("*","",true,false);result.nodes+=nodes.size()
  for child in nodes:
   if child is PhysicsBody3D:result.physics_bodies+=1
   if child is GeometryInstance3D:result.render_nodes+=1
 return result
## The export has immutable inputs already checked at build time. Resolve all
## native cell paths from the baked selector instead of scanning up to five
## catalogs and repeatedly hashing meshes on the render thread during travel.
## F5/editor mode retains the source-sensitive selector when a designer edits a cell.
func use_export_routes()->bool:
 if not OS.has_feature("template") or not FileAccess.file_exists("res://assets/v43/stream/world-routes.dat"):return false
 var f:=FileAccess.open_compressed("res://assets/v43/stream/world-routes.dat",FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
 if f==null:return false
 var bank=f.get_var(false)
 if not bank is Dictionary or bank.get("format",0)!=1:return false
 var paths:Dictionary=bank.get("paths",{})
 if paths.size()!=definitions.size() or bank.get("safe",{}).is_empty():return false
 for row:Dictionary in definitions:
  if not paths.has(row.id):return false
 staged_paths=paths
 safe_cells=bank.safe
 cleaned_namespace=bank.namespace
 prepared_signature=bank.signature
 stats.baked_export_routes=paths.size()
 return true

func prepare_source_routes(g)->void:
 invalid_v31_scenes=g.read_json("res://source/v32/cache-policy.json").invalid_v31_scene_ids
 var profile: Dictionary = g.read_json("res://source/v31/cache-profile.json")
 var stamps: Dictionary = g.runtime_catalogs_v36.get("validated_scope_files", {})
 var verified_scopes := stamps.size() == 2
 for source: String in stamps:
  verified_scopes = verified_scopes and FileAccess.get_sha256(source) == stamps[source]
 var scopes: Array = []
 if not verified_scopes:
  var design: Dictionary = g.read_json("res://source/v31/sales-design.json")
  scopes = design.stores.map(func(s): return [s.id,s.scope])
  verified_scopes = scopes == profile.get("scope_data",[])
 if profile.get("retirement_policy","") == "r7" and verified_scopes and profile.get("base_index_sha256","") == FileAccess.get_sha256("res://assets/v30/world/index.json"):
  cleaned_namespace = str(profile.namespace)
 else:
  if scopes.is_empty():
   scopes = g.read_json("res://source/v31/sales-design.json").stores.map(func(s): return [s.id,s.scope])
  cleaned_namespace = ("v31-r7|" + JSON.stringify(scopes) + FileAccess.get_sha256("res://sales_v31.gd") + FileAccess.get_sha256("res://signs_v31.gd")).sha256_text().substr(0,16)
 profile_mark("cache_profile_and_source_validation")
 if FileAccess.file_exists("res://assets/v40/stream/world-overrides.json"):shell_overrides=g.read_json("res://assets/v40/stream/world-overrides.json")
 corrected_roof_cells=g.read_json("res://assets/v41/roof-rest/cells.json")
 if FileAccess.file_exists("res://assets/v40/stream/es_cells/index.json"):movement_cells=g.read_json("res://assets/v40/stream/es_cells/index.json")
 if FileAccess.file_exists("res://source/v33/prepared-world.json"):
  var pre:Dictionary=g.read_json("res://source/v33/prepared-world.json");var signature:String="prepared-v33-r1"
  for path:String in ["source/v32/sales-design.json","sales_v32.gd","architecture_v32.gd","signs_v32.gd","assets/v30/world/index.json"]:signature+="|"+FileAccess.get_sha256("res://"+path)
  signature=signature.sha256_text()
  if pre.signature==signature:
   prepared_signature=signature
   for row:Dictionary in pre.rows:prepared_world[row.id]=row.path

 if FileAccess.file_exists("res://source/v40_stream/clean.json"):
  var proof:Dictionary=g.read_json("res://source/v40_stream/clean.json")
  if proof.get("format")==1 and proof.get("namespace")==cleaned_namespace and proof.get("signature")==prepared_signature:clean_proof=proof.rows
func boot(g)->void:
 var begin:=Time.get_ticks_usec()
 profile_last=begin
 high_bytes=maxi(16,int(ProjectSettings.get_setting("streaming/world/soft_limit_mib",256)))*1024*1024
 walk_budget=WalkBudget.new()
 walk_budget.name="WalkStreamBudget"
 add_child(walk_budget)
 # Godot can submit a non-presenting draw to flush native resources even with
 # the automatic render loop stopped. Prevent the loading canvas from asking
 # that same worker pool to synchronously compile a first-use 2D pipeline.
 game=g
 name="V30_Runtime"
 initial_render_loop_was_enabled=RenderingServer.is_render_loop_enabled()
 boot_canvas_mask=get_viewport().canvas_cull_mask
 get_viewport().canvas_cull_mask=0
 get_viewport().disable_3d=true
 get_viewport().use_occlusion_culling=true
 RenderingServer.set_render_loop_enabled(false)
 game.hide()
 stations.setup()
 stations.request(0,true)
 # Start the sole entrance read now so its driver preparation overlaps catalog IO.
 # Admission normally happens on the first consumer poll after catalog validation.
 ImportQueueV40.pump()
 g.runtime_catalogs_v36 = g.read_json("res://assets/v36/catalog-index.json")
 var context:Dictionary=g.read_json("res://assets/v30/world/context.json");definitions=g.read_json("res://assets/v30/world/index.json").zones
 build_tile_index()
 if FileAccess.file_exists("res://assets/v44/resort/shell-index.json"):final_cells=g.read_json("res://assets/v44/resort/shell-index.json")
 if FileAccess.file_exists("res://assets/v40/stream/world-overrides.json"):
  var overrides:Dictionary=g.read_json("res://assets/v40/stream/world-overrides.json")
  for id:String in overrides:
   if str(overrides[id]).begins_with("res://assets/v44/"):final_cells[id]=overrides[id]
 if FileAccess.file_exists("res://source/v40_stream/cell-weights.json"):cell_weights=g.read_json("res://source/v40_stream/cell-weights.json")
 if not use_export_routes():
  prepare_source_routes(g)
 profile_mark("native_cell_routing")
 # Keep the A entrance read exclusive. During this interval the main thread
 # can parse raw catalog data; it must not start other native mesh/material
 # reads while the archive's worker is waiting on shader-compilation tasks.
 var station_wait_begin:=Time.get_ticks_usec()
 while not stations.reads.is_empty() or not stations.backlog.is_empty():
  stations.poll(Time.get_ticks_usec()+1200)
  if not stations.reads.is_empty() or not stations.backlog.is_empty():
   await get_tree().process_frame
 stats.initial_exclusive_station_ms=(Time.get_ticks_usec()-station_wait_begin)/1000.
 profile_mark("exclusive_station_bank")
 g.manifest=context.manifest;g.font=load("res://assets/NotoSansCJKjp-Regular.otf");g.retail_v18_plan=g.read_json("res://source/v19/retail-plan.json") # Full legacy product plan remains available on demand through read_json, not decoded for baked-runtime startup.
 profile_mark("metadata_and_retail_plan")
 g.build_environment()
 sun_cover=load("res://sun_cover_v39.gd").new()
 add_child(sun_cover)
 sun_cover.setup(g)
 # Apply the selected renderer profile before creating the thousands of first-view
 # geometry instances, so driver preparation sees the actual MSAA/effect settings.
 var display_settings = load("res://settings_v7.gd").new()
 display_settings.restore()
 # Static chunks own their baked finishes. Load the final materials for live assemblies directly.
 g.mats = load("res://assets/v36/runtime-palette.tres").get_meta("materials")
 for brand:Dictionary in g.read_json("res://source/v17/brands.json"):g.brand_registry[brand.store_id]=brand
 profile_mark("environment_materials_and_brands")
 # Remote B-only floor reconstruction is prepared before entering its streamed area, not at the A entrance.
 profile_mark("B_architecture_floor_nav")
 g.player=load("res://player.gd").new();g.player.name="WalkCapsule";g.add_child(g.player);g.player.input_enabled=false;g.player.set_physics_process(false)
 g.player.escalators=g.manifest.escalators
 camera_shots=g.read_json("res://source/cameras-v8.json")
 var first:Dictionary=camera_shots[0]
 # Prime first-view shell, goods and floor concurrently while assembling the remaining live systems.
 g.player.camera.fov=float(first.get("fov",75.));var eye:Vector3=g.v3(first.get("walk_eye",first.eye));var direction:Vector3=g.v3(first.look)-eye;g.player.position=eye-Vector3.UP*1.65;g.player.rotation=Vector3(0,atan2(-direction.x,-direction.z),0);g.player.camera.rotation=Vector3(atan2(direction.y,Vector2(direction.x,direction.z).length()),0,0)
 var all_initial:=needed_zones(g.player.position)
 init_plan=arrival_zones(g.player.position,-g.player.global_transform.basis.z,all_initial)
 update_wanted(init_plan)
 measure_initial_load=OS.get_cmdline_user_args().has("--startup-profile")
 stats.initial_deferred_merchandise=all_initial.size()-init_plan.size()
 # First-view shell and stock have many more dependencies than collision.
 # Issue one of each before filling the IO window with cheap neighboring floors.
 for tier:String in ["shell","interior","physics","detail"]:
  for row:Dictionary in init_plan:
   if row.tier==tier:
    if not stations.matches(row.id,scene_path(row)):begin_request(row)
    break
 profile_mark("initial_zone_IO_dispatched")
 g.staff=load("res://staff_doors.gd").new();g.add_child(g.staff);g.staff.setup(g.manifest.staff_doors,g.mats,g.player)
 g.animator=load("res://escalator_v2.gd").new();g.add_child(g.animator);g.animator.setup(g.manifest,g.mats,load("res://assets/v40/stream/es_machines.res"))
 for mesh in g.animator.find_children("*","GeometryInstance3D",true,false):mesh.visibility_range_end=125.;mesh.visibility_range_end_margin=15.
 profile_mark("doors_and_42_ES_assemblies")
 var lifts:Array=g.read_json("res://source/elevators-v7.json")
 for corridor:Array in g.read_json("res://source/v40_stream/bridge-approaches.json"):
  for i in range(corridor.size()-1):
   var a:Vector3=g.v3(corridor[i]);var b:Vector3=g.v3(corridor[i+1])
   register_transfer(a,b)
   register_transfer(b,a)
 for e:Dictionary in g.manifest.escalators:
  register_transfer(g.v3(e.test_start),g.v3(e.test_end))
  register_transfer(g.v3(e.test_end),g.v3(e.test_start))
 for lift:Dictionary in lifts:
  var door:Vector3=g.v3(lift.door_xz)
  for floor:Dictionary in lift.stops:
   var entry:=Vector3(door.x,float(floor.y),door.z)
   for next:Dictionary in lift.stops:
    if floor.level!=next.level:register_transfer(entry,Vector3(door.x,float(next.y),door.z))
 g.elevators=load("res://elevators_v11.gd").new();g.add_child(g.elevators);g.elevators.setup(lifts,g.player,g.mats,g.font)
 g.shoppers_v18=load("res://shoppers_stream_v30.gd").new();g.add_child(g.shoppers_v18);g.shoppers_v18.setup(g)
 var dynamic:Node3D=load("res://assets/v30/world/interactive.scn").instantiate();g.add_child(dynamic)
 for door in dynamic.find_children("*","Node3D",true,false):
  if door.get_script()!=null and str(door.get_script().resource_path).ends_with("automatic_door_v26.gd"):
   door.player=g.player;door.actors=g.shoppers_v18.actors;door.leaves=door.get_children().filter(func(n):return n is AnimatableBody3D);door.sense_npcs=true
 g.commons_v16=load("res://runtime_commons_v30.gd").new();g.add_child(g.commons_v16);g.commons_v16.game=g;g.commons_v16.stream=self
 for d:Dictionary in context.gates:g.commons_v16.gates[d.id]={"body":dynamic.get_node(d.body),"angle":d.angle,"target":d.target}
 profile_mark("EV_and_interactive_facilities")
 var es_finish=load("res://es_finish_v33.gd").new();g.add_child(es_finish);es_finish.setup(g)
 signs_stream=load("res://signs_stream_v34.gd").new();g.add_child(signs_stream);signs_stream.setup(g)
 for chunk in active.values():signs_stream.clean_chunk(chunk)
 profile_mark("ES_finish_and_signs")
 var sales=load("res://sales_v40.gd" if ResourceLoader.exists("res://sales_v40.gd") else "res://sales_v39.gd").new();g.add_child(sales);sales.setup(g)
 if sales.has_method("prefetch_arrival"):sales.prefetch_arrival(g.player.position,-g.player.global_basis.z)
 profile_mark("sales_stock_and_retirement")
 for row: Dictionary in g.read_json("res://source/v32/C-exterior.json").entries:
  exterior_positions.append(g.v3(row.p))
 var mall_art=load("res://mall_art_v34.gd").new()
 mall_art.name="V34_Mall_Art"
 g.add_child(mall_art)
 mall_art.setup(g)
 if ResourceLoader.exists("res://mall_art_v35.gd"):
  mall_art_v35 = load("res://mall_art_v35.gd").new()
  mall_art_v35.name = "V35_Mall_Art"
  g.add_child(mall_art_v35)
  mall_art_v35.setup(g)
 profile_mark("public_space_art")
 g.ui=load("res://ui_v7.gd").new();g.add_child(g.ui);g.ui.setup(g, display_settings)
 var layer=CanvasLayer.new();g.add_child(layer);g.hud=Label.new();g.hud.add_theme_font_override("font",g.font);g.hud.add_theme_font_size_override("font_size",18);g.hud.position=Vector2(22,22);layer.add_child(g.hud)
 var footer=Label.new();footer.text="F1 A館 / F2 B館 / F3 C館  |  WASD 移動 / Shift 速歩 / F 扉・EV / M 館内マップ / Esc 設定";footer.add_theme_font_override("font",g.font);footer.add_theme_font_size_override("font_size",16);footer.position=Vector2(22,1030);layer.add_child(footer)
 if g.has_method("setup_presentation"):
  g.setup_presentation()
 profile_mark("exterior_and_UI")
 var initial_ok:bool=await install_initial(g.player.position)
 if not initial_ok:
  get_viewport().canvas_cull_mask=boot_canvas_mask
  RenderingServer.set_render_loop_enabled(initial_render_loop_was_enabled)
  return
 profile_mark("initial_zone_load")
 var initial_point:Vector3=g.player.position
 var initial_direction:Vector3=-g.player.global_transform.basis.z
 if sales.has_method("streaming_ready") or sales.get_script().resource_path.ends_with("sales_v40.gd"):
  while not sales.prepare_arrival(initial_point,initial_direction,Time.get_ticks_usec()+ARRIVAL_BUDGET_USEC):await get_tree().process_frame
 while not prepare_arrival_art(initial_point,Time.get_ticks_usec()+ARRIVAL_BUDGET_USEC):await get_tree().process_frame
 for layer_art in [mall_art,mall_art_v35]:
  if is_instance_valid(layer_art) and layer_art.has_method("commit_arrival"):layer_art.commit_arrival(initial_point)
 stations.release_target()
 if game.shoppers_v18.has_method("prefetch_near"):
  while not game.shoppers_v18.prepare_near(initial_point,Time.get_ticks_usec()+ARRIVAL_BUDGET_USEC):await get_tree().process_frame
  game.shoppers_v18.activate_staged()
 profile_mark("first_view_residency")
 await get_tree().physics_frame;await get_tree().physics_frame
 g.player.set_physics_process(true);g.player.input_enabled=g.mode=="interactive";stream_ready=true;g.shoppers_v18.update_near()
 get_viewport().canvas_cull_mask=boot_canvas_mask
 get_viewport().disable_3d=false;game.show();RenderingServer.set_render_loop_enabled(initial_render_loop_was_enabled);DisplayServer.window_set_title("FIND YOURSELF v%s" % ProjectSettings.get_setting("application/config/version"))
 profile_mark("physics_sync_and_nearby_NPC")
 stats.initial_wayfinding_resident = signs_stream.active_mounts.size()
 stats.available_wayfinding_signs = signs_stream.definitions.size()
 stats.C_canopies_deferred_at_boot = not exterior_loaded
 g.results={"version":"v"+str(ProjectSettings.get_setting("application/config/version")),"streaming":true,"all_building_layers":15,"stores":480,"NPC_records":43,"startup_ms":(Time.get_ticks_usec()-begin)/1000.,"adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"main_game_loaded":false,"Windows_GPU_tested":false};g.results.ES_models_at_start=g.animator.banks.size();g.results.ES_definitions=g.animator.definitions.size();g.results.startup_profile=profile_spans;g.results.startup_zone_stats=stats.duplicate();print("V30_STREAM_READY ",JSON.stringify(g.results)," ",JSON.stringify(resident_counts()))

func _exit_tree() -> void:
 stream_ready = false
 stations.finish()
 for task:Dictionary in pending.values():ImportQueueV40.abandon(task.path)
 for path:String in facility_requests:ImportQueueV40.abandon(path)
 facility_requests.clear()
 pending.clear()

 if planner_task>=0:
  WorkerThreadPool.wait_for_task_completion(planner_task)
  planner_task=-1
