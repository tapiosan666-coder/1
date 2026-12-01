extends Node3D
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
var pending: Array[Dictionary] = []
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
 threaded=not adapter.is_empty() and not adapter.contains("llvmpipe") and not adapter.contains("lavapipe")
 # Keep already-loaded architecture available while boot resources finish.
 call_deferred("open_index")

func open_index() -> void:
 if started or not is_instance_valid(player):return
 var record_file:=FileAccess.open(INDEX,FileAccess.READ)
 if record_file==null:return
 var records:Array=JSON.parse_string(record_file.get_as_text())
 record_file.close()
 for r:Dictionary in records:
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
 for key:String in live.keys():
  var n:MeshInstance3D=live[key]
  var c:=n.position
  if Vector2(c.x-p.x,c.z-p.z).length_squared()>(LEAVE+CELL*.71)*(LEAVE+CELL*.71) or absf(c.y-p.y)>19.5:
   live.erase(key);n.queue_free()
 var origin:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
 for x in range(origin.x-4,origin.x+5):
  for z in range(origin.y-4,origin.y+5):
   for r:Dictionary in spatial.get(Vector2i(x,z),[]):
    var center:Vector3=r.position
    if absf(center.y-p.y)>16.8 or near_distance(p,r)>ENTER*ENTER:continue
    var id:String=r.id;desired[id]=true
    if not live.has(id) and not requests.has(id):pending.append(r)
 pending.sort_custom(func(a:Dictionary,b:Dictionary):return p.distance_squared_to(a.position)<p.distance_squared_to(b.position))

func attach(r:Dictionary,mesh:Mesh)->void:
 if mesh==null or not desired.has(r.id) or live.has(r.id):return
 var n:=MeshInstance3D.new()
 n.name="Architecture_"+str(r.id)
 n.position=r.position
 n.mesh=mesh
 n.material_override=finish
 if not r.shadows:n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 n.visibility_range_end=122.0
 n.visibility_range_end_margin=4.0
 add_child(n)
 live[r.id]=n

func tick()->void:
 var start:=Time.get_ticks_usec()
 for key:String in requests.keys():
  var item:Dictionary=requests[key]
  var path:String=DIRECTORY+key+".res"
  var status:=ResourceLoader.load_threaded_get_status(path)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  requests.erase(key)
  if status==ResourceLoader.THREAD_LOAD_LOADED:attach(item,ResourceLoader.load_threaded_get(path))
  if Time.get_ticks_usec()-start>1600:return
 var count:=0
 while not pending.is_empty() and requests.size()<2 and count<2:
  var r:Dictionary=pending.pop_front();var path:String=DIRECTORY+str(r.id)+".res"
  if live.has(r.id):continue
  if threaded and ResourceLoader.load_threaded_request(path,"ArrayMesh")==OK:requests[r.id]=r
  else:attach(r,load(path))
  count+=1
  if Time.get_ticks_usec()-start>1600:return

func update_near()->void:
 if not started:open_index()
 if lift_architecture!=null and is_instance_valid(player):
  lift_architecture.update(player.global_position)
 refresh()
 tick()

func _process(dt:float)->void:
 if not started or not is_instance_valid(player):return
 elapsed+=dt
 if elapsed>=.22:
  elapsed=0.
  refresh()
  lift_architecture.update(player.global_position)
 if not pending.is_empty() or not requests.is_empty():tick()

func _exit_tree()->void:
 for key:String in requests.keys():
  var path:=DIRECTORY+key+".res"
  if ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:ResourceLoader.load_threaded_get(path)
 requests.clear()
