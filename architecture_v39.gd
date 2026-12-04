extends Node3D
const Loader:=preload("res://resource_queue_v40.gd")
## Measured public elevations, cantilevered outdoor shelters and art at the actual atrium slab edges.
const INDEX := "res://source/v39architecture/chunks.json"
const DIRECTORY := "res://assets/v39architecture/cells/"
const FINISH := "res://assets/v39architecture/elevation.tres"
const CELL := 40.0
const ENTER := 110.0
const LEAVE := 139.0

var player: Node3D
var scene: Node3D
var lift_architecture:RefCounted
var spatial: Dictionary = {}
var desired: Dictionary = {}
var live: Dictionary = {}
var requests: Dictionary = {}
var retiring:Array[String]=[]
var pending: Array[Dictionary] = []
var arrival_point:=Vector3.INF
var arrival_regions:Dictionary={}
var arrival_meshes:Dictionary={}
var finish: Material
var last_cell := Vector3i(99999, 99999, 99999)
var threaded := false
var started := false
var elapsed := 0.0

func setup(game: Node3D) -> void:
 name="PublicArchitectureV39"
 player=game.player
 scene=game
 var adapter:=RenderingServer.get_video_adapter_name().to_lower()
 threaded=not adapter.is_empty()
 # Keep already-loaded architecture available while boot resources finish.
 call_deferred("open_index")

func open_index() -> void:
 if started or not is_instance_valid(player):return
 var record_file:=FileAccess.open(INDEX,FileAccess.READ)
 if record_file==null:return
 var records:Array=JSON.parse_string(record_file.get_as_text())
 record_file.close()
 for r:Dictionary in records:
  # The complete bridge soffits are now native passage sections, with independent culling.
  if str(r.id).begins_with("arch_"):continue
  var center:=Vector3(r.p[0],r.p[1],r.p[2])
  var cell:=Vector2i(floori(center.x/CELL),floori(center.z/CELL))
  r["position"]=center
  if not spatial.has(cell):spatial[cell]=[]
  spatial[cell].append(r)
 finish=load(FINISH)
 lift_architecture=load("res://lift_architecture_v39.gd").new()
 lift_architecture.setup(scene,finish)
 started=true
 refresh()
 tick()

func near_distance(p:Vector3,r:Dictionary)->float:
 var c:Vector3=r.position
 var u:=maxf(absf(p.x-c.x)-CELL*.5,0.)
 var v:=maxf(absf(p.z-c.z)-CELL*.5,0.)
 return u*u+v*v

func refresh()->void:
 if not started or not is_instance_valid(player):return
 var p:=player.global_position
 var sample:=Vector3i(floori(p.x/6.),floori(p.y/2.),floori(p.z/6.))
 if sample==last_cell:return
 last_cell=sample
 desired.clear()
 pending.clear()
 retiring.clear()
 for key:String in live.keys():
  var n:MeshInstance3D=live[key]
  var c:=n.position
  if Vector2(c.x-p.x,c.z-p.z).length_squared()>(LEAVE+CELL*.71)*(LEAVE+CELL*.71) or absf(c.y-p.y)>19.5:
   retiring.append(key)
 var origin:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
 for x in range(origin.x-4,origin.x+5):
  for z in range(origin.y-4,origin.y+5):
   for r:Dictionary in spatial.get(Vector2i(x,z),[]):
    var center:Vector3=r.position
    if absf(center.y-p.y)>16.8 or near_distance(p,r)>ENTER*ENTER:continue
    var id:String=r.id;desired[id]=true
    if not live.has(id) and not requests.has(id):pending.append(r)
 pending.sort_custom(func(a:Dictionary,b:Dictionary):return p.distance_squared_to(a.position)<p.distance_squared_to(b.position))

func prepare_arrival(point:Vector3,deadline_usec:int)->bool:
 if not started:return true
 if arrival_point!=point:
  arrival_point=point
  arrival_regions.clear()
  var origin:=Vector2i(floori(point.x/CELL),floori(point.z/CELL))
  for x in range(origin.x-2,origin.x+3):
   for z in range(origin.y-2,origin.y+3):
    for record:Dictionary in spatial.get(Vector2i(x,z),[]):
     if absf(record.position.y-point.y)<16.8 and near_distance(point,record)<42.*42.:
      arrival_regions[record.id]=record
  for key:String in arrival_meshes.keys():
   if not arrival_regions.has(key):arrival_meshes.erase(key)
 for key:String in arrival_regions:
  if live.has(key) or arrival_meshes.has(key):continue
  if Time.get_ticks_usec()>=deadline_usec:return false
  var path:=DIRECTORY+key+".res"
  if requests.has(key):
   Loader.prioritize(path)
   var status:=Loader.status(path)
   if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
   requests.erase(key)
   if status==ResourceLoader.THREAD_LOAD_LOADED:
    arrival_meshes[key]=Loader.take(path)
   else:arrival_meshes[key]=load(path)
  elif threaded and requests.size()<2 and Loader.request(path,"ArrayMesh",false,ResourceLoader.CACHE_MODE_REUSE,Loader.FOREGROUND)==OK:
   requests[key]=arrival_regions[key]
  elif not threaded or requests.size()<2:arrival_meshes[key]=load(path)
 for key:String in arrival_regions:
  if not live.has(key) and not arrival_meshes.has(key):return false
 return true

func read_mesh(path:String)->Mesh:
 var started:=Time.get_ticks_usec()
 var mesh:Mesh=load(path)
 preload("res://stream_budget_v40.gd").record_unit(&"facade_read",started)
 return mesh

func attach(r:Dictionary,mesh:Mesh)->void:
 if mesh==null or not desired.has(r.id) or live.has(r.id):return
 var started_usec:=Time.get_ticks_usec()
 var n:=MeshInstance3D.new()
 n.name="Architecture_"+str(r.id)
 n.position=r.position
 n.mesh=mesh
 n.material_override=finish
 if not r.shadows:n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 n.visibility_range_end=122.0
 n.visibility_range_end_margin=4.0
 add_child(n)
 if r.shadows:
  var runtime:=scene.get_node_or_null("V30_Runtime")
  if runtime!=null and runtime.sun_cover!=null:runtime.sun_cover.prepare_one(n)
 live[r.id]=n
 preload("res://stream_budget_v40.gd").record_unit(&"facade_mount",started_usec)

func tick(deadline:int=0)->void:
 if deadline==0:deadline=Time.get_ticks_usec()+1600
 for key:String in requests.keys():
  if Time.get_ticks_usec()>=deadline:return
  var item:Dictionary=requests[key]
  var path:String=DIRECTORY+key+".res"
  var status:=Loader.status(path)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  requests.erase(key)
  if status==ResourceLoader.THREAD_LOAD_LOADED:
   var resource:Mesh=Loader.take(path)
   if desired.has(key):attach(item,resource)
   elif arrival_regions.has(key):arrival_meshes[key]=resource
  if Time.get_ticks_usec()>=deadline:return
 var count:=0
 while not pending.is_empty() and requests.size()<2 and count<2 and Time.get_ticks_usec()<deadline:
  var r:Dictionary=pending.pop_front();var path:String=DIRECTORY+str(r.id)+".res"
  if live.has(r.id):continue
  if arrival_meshes.has(r.id):
   attach(r,arrival_meshes[r.id]);arrival_meshes.erase(r.id)
  elif threaded and Loader.request(path,"ArrayMesh")==OK:requests[r.id]=r
  else:attach(r,read_mesh(path))
  count+=1
  if Time.get_ticks_usec()>=deadline:return

 while not retiring.is_empty() and Time.get_ticks_usec()<deadline:
  var key:String=retiring.pop_back()
  if not live.has(key) or desired.has(key):continue
  var node:MeshInstance3D=live[key]
  live.erase(key);node.queue_free()

func update_near()->void:
 if not started:open_index()
 if lift_architecture!=null and is_instance_valid(player):
  lift_architecture.update(player.global_position)
 refresh()
 if player.global_position.distance_squared_to(arrival_point)<1.:
  for key:String in arrival_meshes.keys():
   if desired.has(key):attach(arrival_regions[key],arrival_meshes[key]);arrival_meshes.erase(key)
 tick()

func _process(dt:float)->void:
 if not started or not is_instance_valid(player):return
 if preload("res://stream_budget_v40.gd").submit(scene,&"architecture",_walk_stream_step,dt):return
 _walk_stream_step(dt,Time.get_ticks_usec()+1600)

func _walk_stream_step(dt:float,deadline:int)->void:
 elapsed+=dt
 if Time.get_ticks_usec()>=deadline:return
 if elapsed>=.22:
  elapsed=0.
  refresh()
  if Time.get_ticks_usec()<deadline:lift_architecture.update(player.global_position,deadline)
 if not pending.is_empty() or not requests.is_empty() or not retiring.is_empty():tick(deadline)

func _exit_tree()->void:
 for key:String in requests.keys():
  var path:=DIRECTORY+key+".res"
  Loader.abandon(path)
 requests.clear()
