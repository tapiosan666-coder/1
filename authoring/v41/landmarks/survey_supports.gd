extends SceneTree
## Offline survey of existing structural bodies; does not add nodes to the shipped world.
var game
var stream
var space:PhysicsDirectSpaceState3D
var stage:String
func _initialize()->void:call_deferred("run")
func save_rows(name:String,rows:Variant)->void:
 var file:=FileAccess.open(stage.path_join(name),FileAccess.WRITE)
 file.store_string(JSON.stringify(rows));file.close()
func visit(p:Vector3)->void:
 game.player.position=p;stream.prepare_position(p)
 await physics_frame;await physics_frame
func cast(a:Vector3,b:Vector3)->Dictionary:
 return space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1,[game.player.get_rid()]))
func vertical(samples:Array)->Array:
 var rows:Array=[]
 for sample:Vector2 in samples:
  var above:=33.;var hits:Array=[]
  for j in 5:
   var hit=cast(Vector3(sample.x,above,sample.y),Vector3(sample.x,15.9,sample.y))
   if hit.is_empty():break
   hits.append([snappedf(hit.position.y,.001),str(hit.collider.name)]);above=hit.position.y-.15
  rows.append([sample.x,sample.y,hits])
 return rows
func run()->void:
 stage=OS.get_cmdline_user_args()[0]
 RenderingServer.set_render_loop_enabled(false)
 game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 stream=game.get_node("V30_Runtime");stream.stream_ready=false;game.player.set_physics_process(false)
 space=game.player.get_world_3d().direct_space_state
 var maps=JSON.parse_string(FileAccess.get_file_as_string("res://source/v32/map-data.json"))
 var floors:Dictionary={};var walls:Dictionary={}
 for d in maps.slice(0,15):
  if d.wing!="C" or d.label!="RF":continue
  for item in d.items:
   if item.kind!="店舗":continue
   var co:Array=[];var center:=Vector2.ZERO
   for p in item.geometry[0][0].slice(0,4):
    var s:=Vector2(p[0]+429,p[1]-46);co.append(s);center+=s*.25
   await visit(Vector3(center.x,16.4,center.y))
   var base_samples:Array=[center];var edge_samples:Array=[center]
   for j in 4:
    var a:Vector2=co[j];var b:Vector2=co[(j+1)%4]
    var n:Vector2=(b-a).normalized().orthogonal()
    base_samples.append(center.lerp(a,.85))
    for f in [.02,.06,.12,.20,.80,.88,.94,.98]:
     for offset in [-.12,0.,.12]:edge_samples.append(a.lerp(b,f)+n*offset)
   floors[item.id]=vertical(base_samples);walls[item.id]=vertical(edge_samples)
 save_rows("roof-floor-probes.json",floors);save_rows("roof-wall-probes.json",walls)
 var skywalks:Array=[];var brands=JSON.parse_string(FileAccess.get_file_as_string("res://source/v17/brands.json"))
 for b in brands:
  if b.wing!="C" or not b.floor in ["1F","2F","3F"]:continue
  var floor_y:float={"1F":0.,"2F":5.525,"3F":10.875}[b.floor]
  var p:=Vector3(b.sign_position[0],floor_y,b.sign_position[2]);var n:=Vector3(b.normal[0],0,b.normal[1]);var lat:=Vector3(n.z,0,-n.x)
  await visit(p+n*5.)
  var marks:Dictionary={}
  for dep in [2.,3.5,5.,6.5,8.,9.5,11.,12.5]:
   var support:Array=[]
   for t in [-6.,-3.,0.,3.,6.]:
    var q=p+n*dep+lat*t;var h=cast(q+Vector3.UP*4.3,q+Vector3.UP*5.65)
    if h.is_empty() or not str(h.collider.name).begins_with("WorldCollision") or h.normal.y>-.95:continue
    support.append(snappedf(h.position.y-floor_y,.001))
   if support.size()==5 and support.max()-support.min()<.08:marks[str(dep)]=support.min()
  skywalks.append({"id":b.store_id,"p":[p.x,p.y,p.z],"yaw":atan2(n.x,n.z),"offsets":marks})
 save_rows("outlet-undercroft-probes.json",skywalks);save_rows("active-es.json",game.manifest.escalators)
 var atria:Array=[]
 var geometry=JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("geometry.json")))
 for spec in geometry:
  if not spec.notes.has("support") or spec.notes.get("floor","")!="1F,2F,3F":continue
  var p:=Vector3(spec.pos[0],8.7,spec.pos[2]);await visit(p)
  var checked:Array=[]
  for side in [0,1]:
   var sign:float=-1. if side==0 else 1.
   var endpoint_x:float=spec.pos[0]+spec.bounds[side][0]-sign*.08
   var q:=Vector3(endpoint_x,10.38,p.z-.16)
   var h=cast(q,q+Vector3.UP*.39)
   checked.append({"x":q.x,"z":q.z,"underside":null if h.is_empty() else snappedf(h.position.y,.001),"body":"" if h.is_empty() else str(h.collider.name)})
  atria.append({"id":spec.id,"underside_anchors":checked})
 save_rows("atrium-anchor-probes.json",atria)
 print("Surveyed ",floori(walls.size())," roof tenancies, ",skywalks.size()," shopfront envelopes, ",atria.size()," voids.")
 game.queue_free();await process_frame;quit()
