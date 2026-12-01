extends SceneTree
## Ground support and overhead soffit measurement for the compiled shop envelope.
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var g=load("res://main.tscn").instantiate()
 root.add_child(g)
 while g.results.is_empty():await process_frame
 g.shoppers_v18.set_enabled(false,true)
 g.player.set_physics_process(false)
 var stream:Node=g.get_node("V30_Runtime")
 stream.stream_ready=false
 var batches:Dictionary={}
 var catalog:Array=g.read_json("res://source/v38/room-plan.json")
 var result:Dictionary={}
 for s:Dictionary in catalog:
  result[s.id]={"suites":[],"ceiling":[]}
  for field:String in ["suites","ceiling"]:
   result[s.id][field].resize(s[field].size())
   for i in s[field].size():
    var r:Array=s[field][i]
    var p:=Vector3(r[0],s.y,r[1])
    var key:=Vector3i(floori(p.x/28.),roundi(p.y),floori(p.z/28.))
    if not batches.has(key):batches[key]=[]
    batches[key].append([s.id,field,i,r,p])
 var space:PhysicsDirectSpaceState3D=g.player.get_world_3d().direct_space_state
 var include:Array[RID]=[g.player.get_rid()]
 var body:=BoxShape3D.new()
 var box:=PhysicsShapeQueryParameters3D.new()
 box.shape=body;box.exclude=include;box.collision_mask=1
 var totals:=[0,0];var cells:=0
 for key in batches:
  var rows:Array=batches[key]
  var at:Vector3=rows[0][4]
  g.player.position=at
  stream.prepare_position(at)
  g.get_node("V31_Sales").update_near()
  await physics_frame
  for row:Array in rows:
   var site:Array=row[3];var p:Vector3=row[4];var basis:=Basis(Vector3.UP,site[2])
   var roof:bool=row[1]=="ceiling"
   var heights:Array[float]=[]
   var good:=true
   for u:float in [-.49,0.,.49]:
    for v:float in [-.49,0.,.49]:
     var point:=p+basis*Vector3(u*float(site[3]),0,v*float(site[4]))
     var from:=point+Vector3.UP*(2.58 if roof else 2.0)
     var to:=point+Vector3.UP*(6.9 if roof else -.32)
     var ray:=PhysicsRayQueryParameters3D.create(from,to,1,include)
     var hit:=space.intersect_ray(ray)
     if hit.is_empty() or absf(hit.normal.y)<.96:good=false;break
     if not roof and absf(hit.position.y-p.y)>.15:good=false;break
     if roof and not str(hit.collider.name).begins_with("WorldCollision_"):good=false;break
     heights.append(hit.position.y)
    if not good:break
   if not good or heights.max()-heights.min()>(.09 if roof else .06):continue
   if not roof:
    body.size=Vector3(site[3]-.08,1.85,site[4]-.08)
    box.transform=Transform3D(basis,Vector3(p.x,heights.max()+1.035,p.z))
    if not space.intersect_shape(box,1).is_empty():continue
   result[row[0]][row[1]][row[2]]=snappedf(heights.min() if roof else heights.max(),.001)
   totals[1 if roof else 0]+=1
  cells+=1
  if cells%100==0:print("SURVEY_CELL ",cells," / ",batches.size()," ",totals)
 var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
 f.store_string(JSON.stringify(result));f.close()
 print("V38_SURVEY ",totals)
 g.queue_free();await process_frame;quit()
