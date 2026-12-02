extends "res://sales_v39.gd"
const Budget=preload("res://stream_budget_v40.gd")
const ImportQueueV40=preload("res://resource_queue_v40.gd")

## Save room layout/kit assembly during authoring and stream only nearby native
## resources. Do not call the blocking threaded getter until a part is ready.
const DIRECTORY := "res://assets/v40retail/sales/"
const REQUESTS := 8
const WALK_BUDGET_US := 1350
var catalog: Dictionary = {}
var records: Dictionary = {}
var rooms_by_cell: Dictionary = {}
var dependencies: Array = []
var store_inputs: Dictionary = {}
var checked_inputs: Dictionary = {}
var verified_stores: Dictionary = {}
var jobs: Dictionary = {}
var loads: Dictionary = {}
var order: Array[Dictionary] = []
var arrival_point := Vector3.INF
var arrival_facing := Vector3.ZERO
var arrival_ids: Array[Dictionary] = []
var setting_up := true
var native_enabled := false
var initial_stream:Node
var peak_part_usec := 0
var parts_attached := 0
var retiring_rooms: Array[Node3D] = []

func setup(g) -> void:
 var manifest_path := DIRECTORY + "manifest.json"
 var args := OS.get_cmdline_user_args()
 if not (args.has("--v36-dynamic-shops") or args.has("--v31-no-kit-cache") or args.has("--v23-original-material-resources")) and FileAccess.file_exists(manifest_path):
  var manifest = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
  if manifest is Dictionary and manifest.get("format") == 1 and (OS.has_feature("template") or prepared_sales.files_match(manifest.inputs)):
   catalog=manifest.stores
   dependencies=manifest.get("dependencies",[])
   store_inputs=manifest.get("store_inputs",{})
   native_enabled=not store_inputs.is_empty()
 super.setup(g)
 for store: Dictionary in data.stores:
  records[store.id]=store
  if native_enabled:index_room(store)
 setting_up=false
 initial_stream=g.get_node_or_null("V30_Runtime")

func index_room(store:Dictionary)->void:
 var entry:Vector3=game.v3(store.entry)
 near_sales(entry,store)
 var ranges:Array[Rect2]=[Rect2(Vector2(entry.x,entry.z),Vector2.ZERO).grow(78.)]
 for r:Rect2 in fixture_bounds[store.id]:ranges.append(r.grow(14.))
 for r:Rect2 in ranges:
  var low:=Vector2i((r.position/48.).floor())
  var high:=Vector2i((r.end/48.).floor())
  for x in range(low.x,high.x+1):
   for z in range(low.y,high.y+1):
    var cell:=Vector2i(x,z)
    if not rooms_by_cell.has(cell):rooms_by_cell[cell]={}
    rooms_by_cell[cell][store.id]=store

func plan(point: Vector3, facing: Vector3, arrival_only: bool) -> Array[Dictionary]:
 var result: Array[Dictionary]=[]
 if point.y <= -1.0 or point.y >= 5.0: return result
 var cell:=Vector2i(floori(point.x/48.),floori(point.z/48.))
 var possible:Dictionary=rooms_by_cell.get(cell,{})
 for store:Dictionary in possible.values():
  if active.has(store.id): continue
  var near := near_sales(point,store)
  var delta: Vector3=game.v3(store.entry)-point
  if arrival_only:
   if near >= 14.*14. and (delta.dot(facing)<=0. or delta.length_squared()>=54.*54.): continue
  elif delta.length_squared()>=78.*78. and near>=12.*12.:
   continue
  result.append({"store":store,"distance":near})
 result.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.distance<b.distance)
 return result

func part_path(id: String, index: int) -> String:
 if index==0 and id in ["A1F-021","A1F-046","B1-010"]:
  return "res://assets/v40/density/retail/legacy/"+id+"-00.scn"
 return DIRECTORY + id + "-%02d.scn"%index

func finish_job(store: Dictionary, job: Dictionary) -> void:
 active[store.id]=job.holder
 report.loaded_stores[store.id]=catalog[store.id].report
 if not report.prepared_stores_used.has(store.id): report.prepared_stores_used.append(store.id)
 jobs.erase(store.id)

func attach(store: Dictionary, job: Dictionary, scene: PackedScene, deadline:int=9223372036854775807) -> void:
 var begin:=Time.get_ticks_usec()
 var section:Node3D=job.get("section")
 if section==null:
  section=scene.instantiate() as Node3D
  Budget.record_unit(&"instantiate_room_part",begin)
  for owned:Node in section.find_children("*","",true,false):owned.owner=null
  job.section=section
 if job.holder==null:
  var holder:=Node3D.new()
  holder.name="Sales_"+str(store.id).validate_node_name()
  job.holder=holder
  add_child(holder)
 # Keep original Sales_ID/fixture-ID paths, activate at most one fixture or
 # draw batch beyond the deadline, and only classify newly attached geometry.
 var runtime=game.get_node("V30_Runtime")
 while section.get_child_count()>0:
  if Time.get_ticks_usec()>=deadline:return
  var unit_start:=Time.get_ticks_usec()
  var child:=section.get_child(0)
  section.remove_child(child)
  job.holder.add_child(child)
  if child is MultiMeshInstance3D and runtime.sun_cover!=null:runtime.sun_cover.prepare_one(child)
  Budget.record_unit(&"activate_fixture",unit_start)
 section.free()
 job.section=null
 parts_attached+=1
 peak_part_usec=maxi(peak_part_usec,Time.get_ticks_usec()-begin)
 job.next+=1
 if job.next>=int(catalog[store.id].parts):finish_job(store,job)

func abandon(id: String) -> void:
 var job: Dictionary=jobs[id]
 if is_instance_valid(job.get("section")):job.section.free()
 if is_instance_valid(job.holder):
  remove_child(job.holder)
  job.holder.queue_free()
 jobs.erase(id)

# Source projects allow editing original kit/model files. A stale fitting in
# one wing should fall back for its stores without invalidating other wings.
# Release PCKs contain the verified derived resources used by the exporter.
func verify_room(id:String,deadline:int)->bool:
 if verified_stores.has(id) or OS.has_feature("template"):return true
 for index in store_inputs[id]:
  if not checked_inputs.has(index):
   if Time.get_ticks_usec()>=deadline:return false
   var input:Array=dependencies[index]
   var digest:String
   if input.size()>2:
    var text:=FileAccess.get_file_as_string(input[0]).replace("\r","")
    digest=text.get_slice("[params]",1).strip_edges().sha256_text()
   else:digest=FileAccess.get_sha256(input[0])
   checked_inputs[index]=digest==str(input[1])
  if not checked_inputs[index]:
   catalog.erase(id)
   return true
 verified_stores[id]=true
 return true

func run_jobs(wanted: Array[Dictionary], until_usec: int) -> bool:
 var needs: Dictionary={}
 for row: Dictionary in wanted:
  if not active.has(row.store.id):needs[row.store.id]=true
 for id: String in jobs.keys():
  if not needs.has(id):abandon(id)
 for path: String in loads.keys():
  var id: String=loads[path]
  if needs.has(id):continue
  ImportQueueV40.abandon(path)
  loads.erase(path)
 if needs.is_empty():return true
 for row: Dictionary in wanted:
  var store: Dictionary=row.store
  if active.has(store.id):continue
  if Time.get_ticks_usec() >= until_usec:return false
  if catalog.has(store.id) and not verify_room(store.id,until_usec):return false
  if not catalog.has(store.id):
   super.install_store(store)
   continue
  if not jobs.has(store.id):jobs[store.id]={"next":0,"holder":null}
  var job: Dictionary=jobs[store.id]
  var count:=int(catalog[store.id].parts)
  if count==0:
   var empty:=Node3D.new()
   empty.name="Sales_"+str(store.id).validate_node_name()
   add_child(empty)
   job.holder=empty
   finish_job(store,job)
   continue
  var ahead:=int(job.next)+int(is_instance_valid(job.get("section")))
  for i in range(ahead,count):
   var path:=part_path(store.id,i)
   if not loads.has(path):
    if loads.size()>=REQUESTS:break
    var issued:=Time.get_ticks_usec()
    var err:=ImportQueueV40.request(path,"PackedScene")
    Budget.record_unit(&"request_native_part",issued)
    if err!=OK:
     # A removed scene must not turn into an infinite arrival wait.
     push_warning("Rebuilding unavailable native shop "+str(store.id))
     abandon(store.id)
     catalog.erase(store.id)
     break
    loads[path]=store.id
   if Time.get_ticks_usec()>=until_usec:return false
  if not jobs.has(store.id):continue
  while int(job.next)<count:
   if is_instance_valid(job.get("section")):
    attach(store,job,null,until_usec)
    if Time.get_ticks_usec()>=until_usec:return false
    continue
   var path:=part_path(store.id,job.next)
   if not loads.has(path):break
   var state:=ImportQueueV40.status(path)
   if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:break
   var packed:PackedScene
   if state==ResourceLoader.THREAD_LOAD_LOADED:packed=ImportQueueV40.take(path)
   loads.erase(path)
   if packed==null:
    abandon(store.id)
    catalog.erase(store.id)
    break
   attach(store,job,packed,until_usec)
   if Time.get_ticks_usec()>=until_usec:return false
  if loads.size()>=REQUESTS:break
 return needs.keys().all(func(id):return active.has(id))

func prefetch_arrival(point:Vector3,facing:Vector3)->void:
 # Start destination stock I/O with the world/floor request. The tail part
 # carries render meshes; reserve at least half of the queue for the ordered
 # collider installation once the public floor is ready.
 if not native_enabled or ImportQueueV40.dummy:return
 arrival_point=point
 arrival_facing=facing
 arrival_ids=plan(point,facing,true)
 var deadline:=Time.get_ticks_usec()+650
 for row:Dictionary in arrival_ids:
  var id:String=row.store.id
  if not catalog.has(id):continue
  var count:=int(catalog[id].parts)
  if count==0:continue
  for i:int in [count-1,0]:
   if loads.size()>=REQUESTS/2 or Time.get_ticks_usec()>=deadline:return
   var path:=part_path(id,i)
   if not loads.has(path) and ImportQueueV40.request(path,"PackedScene")==OK:loads[path]=id

func prepare_arrival(point:Vector3,facing:Vector3,deadline_usec:int)->bool:
 if not native_enabled:return super.prepare_arrival(point,facing,deadline_usec)
 if not point.is_equal_approx(arrival_point) or not facing.is_equal_approx(arrival_facing):
  arrival_point=point
  arrival_facing=facing
  arrival_ids=plan(point,facing,true)
 return run_jobs(arrival_ids,deadline_usec)

func prepare_near(point:Vector3,deadline_usec:int)->bool:
 if not native_enabled:return super.prepare_near(point,deadline_usec)
 return run_jobs(plan(point,Vector3.ZERO,false),deadline_usec)

func queue_walk(point:Vector3,facing:Vector3)->void:
 order=plan(point,facing,false)
 last_position=point
 last_facing=facing
 arrival_point=Vector3.INF

func retire_far(point:Vector3,until_usec:int)->void:
 var retired:=0
 for id:String in active.keys():
  if Time.get_ticks_usec()>=until_usec:break
  var store:Dictionary=records[id]
  if not beyond_resident_range(point,game.v3(store.entry)):continue
  if point.y>=-2. and point.y<=9. and near_sales(point,store)<24.*24.:continue
  var node:Node3D=active[id]
  active.erase(id)
  node.hide()
  node.name="Retiring"+str(node.get_instance_id())
  retiring_rooms.append(node)
  retired+=1
  if retired>=MAX_RETIREMENTS_PER_FRAME:break
 report.v34_retirements=int(report.get("v34_retirements",0))+retired
 while not retiring_rooms.is_empty() and Time.get_ticks_usec()<until_usec:
  var node:Node3D=retiring_rooms.front()
  if node.get_child_count()>0:
   var fixture:=node.get_child(-1)
   node.remove_child(fixture)
   fixture.queue_free()
  else:
   retiring_rooms.pop_front()
   remove_child(node)
   node.queue_free()

func update_near()->void:
 if not native_enabled:
  super.update_near()
  return
 if setting_up:return
 var point:Vector3=game.player.position
 var facing:Vector3=-game.player.global_basis.z
 # Explicit authoring/QA warps require immediate fixture collision. Normal
 # travel calls prepare_arrival over frames and has nothing to install here.
 for row:Dictionary in plan(point,facing,true):
  install_store(row.store)
 queue_walk(point,facing)

func install_store(store:Dictionary)->void:
 if native_enabled and catalog.has(store.id):verify_room(store.id,9223372036854775807)
 if not native_enabled or not catalog.has(store.id) or not is_same(records.get(store.id),store):
  super.install_store(store)
  return
 if active.has(store.id):return
 if not jobs.has(store.id):jobs[store.id]={"next":0,"holder":null}
 var job:Dictionary=jobs[store.id]
 var count:=int(catalog[store.id].parts)
 if count==0:
  var empty:=Node3D.new()
  empty.name="Sales_"+str(store.id).validate_node_name()
  add_child(empty)
  job.holder=empty
  finish_job(store,job)
  return
 if is_instance_valid(job.get("section")):attach(store,job,null)
 for i in range(job.next,count):
  var path:=part_path(store.id,i)
  var packed:PackedScene
  if loads.has(path):
   packed=ImportQueueV40.take_forced(path)
   loads.erase(path)
  else:packed=load(path)
  if packed==null:
   abandon(store.id)
   super.install_store(store)
   return
  attach(store,job,packed)

func _process(delta:float)->void:
 if not native_enabled:
  super._process(delta)
  return
 if not is_instance_valid(game) or not is_instance_valid(game.player):return
 var point:Vector3=game.player.position
 var facing:Vector3=-game.player.global_basis.z
 if initial_stream!=null:
  if initial_stream.get("stream_ready")==false:
   prepare_arrival(point,facing,Time.get_ticks_usec()+WALK_BUDGET_US)
   return
  initial_stream=null
 if Budget.submit(game,&"sales",_walk_stream_step,delta):return
 _walk_stream_step(delta,Time.get_ticks_usec()+WALK_BUDGET_US)

func _walk_stream_step(delta:float,deadline:int)->void:
 var point:Vector3=game.player.position
 var facing:Vector3=-game.player.global_basis.z
 elapsed+=delta
 if not last_position.is_finite() or elapsed>=.2:
  elapsed=0.
  if not last_position.is_finite() or point.distance_squared_to(last_position)>=1. or absf(point.y-last_position.y)>.3 or last_facing.dot(facing)<.93:
   queue_walk(point,facing)
 var now:=Time.get_ticks_usec()
 retire_far(point,mini(deadline,now+mini(550,maxi(0,deadline-now)/3)))
 if Time.get_ticks_usec()<deadline and (not order.is_empty() or not loads.is_empty()):
  if run_jobs(order,deadline):order.clear()


func _exit_tree()->void:
 for path:String in loads:ImportQueueV40.abandon(path)
 loads.clear()
 for job:Dictionary in jobs.values():
  if is_instance_valid(job.get("section")):job.section.free()
 super._exit_tree()
