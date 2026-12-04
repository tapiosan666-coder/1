extends "res://retail_v39.gd"
const Budget=preload("res://stream_budget_v40.gd")
const ImportQueueV40=preload("res://resource_queue_v40.gd")

## Stream the existing service furnishings by actual floor and world cell.
## Meshes are held by the installed fixture, not by a second lifetime cache.
const IN_FLIGHT := 4
const ATTACH_BUDGET_US := 850
var pending_sites: Array[Dictionary]=[]
var requested: Dictionary={}
var ready_meshes: Dictionary={}
var fitted_programs: Dictionary={}

func program_path(key:String)->String:
 return fitted_programs.get(key,SERVICES+key+".res")
var scanned := false
var next_service_scan:=false

func setup(scene:Node3D)->void:
 fitted_programs=scene.read_json("res://assets/v40/density/retail/workshops/programs.json")
 super.setup(scene)
 var refits:Dictionary=scene.read_json("res://assets/v42/retail/existing-islands.json")
 if not cells.is_empty():
  var floors:Dictionary={}
  for stations:Array in cells.values():
   for site:Dictionary in stations:
    # Small, occupied tenants reuse their existing service and approach position.
    # Change its fabricated model and matching shell exactly once during registration.
    var refit:Dictionary=refits.get(str(int(site.index)),{})
    if not refit.is_empty() and refit.id==site.id and site.kind=="floor":
     var service_key:="v42-fixture-%d"%int(site.index)
     fitted_programs[service_key]=refit.mesh
     shapes[service_key]=refit.shapes
     site.program=service_key
     site.base_width=refit.width
     site.base_depth=refit.depth
    var point:Vector3=site.at
    var key:=tile(point)
    if not floors.has(key):floors[key]=[]
    floors[key].append(site)
  cells=floors
 scanned=true
 previous=Vector3.INF
 if is_instance_valid(player):schedule(player.global_position)

func tile(p:Vector3)->Vector3i:
 return Vector3i(floori(p.x/CELL),floori(p.y/3.5),floori(p.z/CELL))

func mesh_for(key:String)->Mesh:
 if ready_meshes.has(key):return ready_meshes[key]
 return load(program_path(key)) as Mesh

func schedule(point:Vector3)->void:
 pending_sites.clear()
 for index:Variant in live.keys():
  var node:Node3D=live[index]
  if absf(node.position.y-point.y)>6.1 or node.position.distance_squared_to(point)>48.*48.:
   live.erase(index)
   remove_child(node)
   node.queue_free()
 var base:=tile(point)
 for ix in range(base.x-2,base.x+3):
  for iz in range(base.z-2,base.z+3):
   for layer in range(base.y-1,base.y+2):
    for site:Dictionary in cells.get(Vector3i(ix,layer,iz),[]):
     if live.has(site.index):continue
     var p:Vector3=site.at
     var radius:=38. if site.kind=="floor" else 18.
     if absf(p.y-point.y)<3.5 and p.distance_squared_to(point)<radius*radius:
      pending_sites.append(site)
 pending_sites.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return point.distance_squared_to(a.at)<point.distance_squared_to(b.at))
 var desired_meshes:Dictionary={}
 for site:Dictionary in pending_sites:desired_meshes[site.program]=true
 for key:String in requested.keys():
  if not desired_meshes.has(key):
   ImportQueueV40.abandon(program_path(key))
   requested.erase(key)
 previous=point

func run_sites(deadline:int)->void:
 # Drain all completed requests, including obsolete requests after a cancelled
 # warp. Never access a pending resource through the blocking getter.
 for key:String in requested.keys():
  var path:=program_path(key)
  var status:=ImportQueueV40.status(path)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  if status==ResourceLoader.THREAD_LOAD_LOADED:ready_meshes[key]=ImportQueueV40.take(path)
  requested.erase(key)
 var leftover:Array[Dictionary]=[]
 for site:Dictionary in pending_sites:
  var key:String=site.program
  if Time.get_ticks_usec()<deadline:
   if ready_meshes.has(key):
    var began:=Time.get_ticks_usec()
    install(site)
    Budget.record_unit(&"activate_service",began)
    # Once attached, StaticBody and CollisionShape3D hold their own shape
    # resources. Never retain custom fitted sizes across retired wings.
    collision_cache.clear()
    continue
   if not requested.has(key) and requested.size()<IN_FLIGHT:
    var began:=Time.get_ticks_usec()
    var err:=ImportQueueV40.request(program_path(key),"Mesh")
    Budget.record_unit(&"request_service_mesh",began)
    if err==OK:requested[key]=true
    else:
     push_error("Unavailable retail mesh "+key)
     continue
  leftover.append(site)
 pending_sites=leftover
 for key:String in ready_meshes.keys():
  if not pending_sites.any(func(site):return site.program==key):ready_meshes.erase(key)

func update_near()->void:
 # Explicit QA reposition keeps immediate fixture collision and interaction
 # targets. setup() staging and ordinary walking instead use run_sites().
 if not scanned or not is_instance_valid(player):return
 schedule(player.global_position)
 for site in pending_sites:
  var key:String=site.program
  if requested.has(key):
   ready_meshes[key]=ImportQueueV40.take_forced(program_path(key))
   requested.erase(key)
  install(site)
  collision_cache.clear()
 pending_sites.clear()
 ready_meshes.clear()

func prepare_arrival(point:Vector3,deadline:int)->bool:
 if not scanned:return true
 if not point.is_equal_approx(previous):schedule(point)
 run_sites(deadline)
 return pending_sites.is_empty()

func _process(delta:float)->void:
 if not scanned or not is_instance_valid(player):return
 elapsed+=delta
 if elapsed>=.20:
  elapsed=0.
  if player.global_position.distance_squared_to(previous)>1.:next_service_scan=true
  refresh_offer()
 if not next_service_scan and pending_sites.is_empty() and requested.is_empty():return
 if Budget.submit(game,&"services",_walk_stream_step,delta):return
 _walk_stream_step(delta,Time.get_ticks_usec()+ATTACH_BUDGET_US)

func _walk_stream_step(_dt:float,deadline:int)->void:
 if next_service_scan:
  schedule(player.global_position)
  next_service_scan=false
 if Time.get_ticks_usec()<deadline and (not pending_sites.is_empty() or not requested.is_empty()):
  run_sites(deadline)


func _exit_tree()->void:
 for key:String in requested:ImportQueueV40.abandon(program_path(key))
 requested.clear()
 ready_meshes.clear()
