extends SceneTree
var game:Node3D
var runtime:Node
var space:PhysicsDirectSpaceState3D
var excluded:Array[RID]=[]
var last:=Vector3.INF
var shape:=BoxShape3D.new()
var query:=PhysicsShapeQueryParameters3D.new()
func _initialize()->void:call_deferred("run")
func support(p:Vector3,up:float,down:float)->Dictionary:
 return space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*up,p+Vector3.UP*down,1,excluded))
func empty_box(center:Vector3,orientation:Basis,size:Vector3)->bool:
 shape.size=size
 query.transform=Transform3D(orientation,center)
 return space.intersect_shape(query,1).is_empty()
func ready_near(p:Vector3)->void:
 if last.distance_squared_to(p)<12.*12. and absf(last.y-p.y)<.4:return
 last=p;game.player.position=p;runtime.prepare_position(p)
 var districts:=game.get_node_or_null("V37_Districts")
 if districts!=null:districts.update_near()
 await physics_frame
func stand_height(at:Vector3)->float:
 var hit:=support(at,.40,-.22)
 if hit.is_empty() or hit.normal.y<.978 or absf(hit.position.y-at.y)>.20:return INF
 return hit.position.y
func floor_bay(row:Dictionary,c:Array)->Dictionary:
 var at:=Vector3(c[0],row.y,c[1]);var a:=Basis(Vector3.UP,c[2]);var w:=float(c[3]);var d:=float(c[4])
 await ready_near(at)
 var floors:Array[float]=[]
 for x:float in [-.47,0.,.47]:
  for z:float in [-.47,.47]:
   var y:=stand_height(at+a*Vector3(w*x,0,d*z))
   if is_inf(y):return {}
   floors.append(y)
 if floors.max()-floors.min()>.039:return {}
 var y:float=floors.max()
 at.y=y
 var customer:=at+a*Vector3(0,0,d*.5+.64);var floor_y:=stand_height(customer)
 if is_inf(floor_y):return {}
 customer.y=floor_y
 if not empty_box(at+Vector3.UP*.99,a,Vector3(w+.035,1.91,d+.035)):return {}
 if not empty_box(customer+Vector3.UP*.96,a,Vector3(.78,1.82,.88)):return {}
 return {"p":[at.x,at.y+.003,at.z],"stand":[customer.x,floor_y+.04,customer.z],"yaw":c[2],"width":w,"depth":d,"kind":"floor"}
func checkout_bay(row:Dictionary,c:Array)->Dictionary:
 var base:=Vector3(c[0],row.y,c[1]);var a:=Basis(Vector3.UP,c[2])
 await ready_near(base)
 for dir:float in [1.,-1.]:
  for x:float in [-.49,.49,-.23,.23,0.]:
   var at:=base+a*Vector3(x,0,dir*.05)
   var top_y:Array[float]=[]
   for dx:float in [-.14,.14]:
    for dz:float in [-.080,.080]:
     var hit:=support(at+a*Vector3(dx,0,dz),1.41,.60)
     if hit.is_empty() or hit.normal.y<.993:continue
     top_y.append(hit.position.y)
   if top_y.size()!=4 or top_y.max()-top_y.min()>.016:continue
   at.y=top_y.max()
   # A retail counter range excludes low display plinths and tall display tops.
   if at.y<base.y+.69 or at.y>base.y+1.22:continue
   if not empty_box(at+Vector3.UP*.215,a,Vector3(.29,.408,.17)):continue
   for z:float in [.82,1.09,1.34]:
    var customer:=base+a*Vector3(x,0,dir*z);var y:=stand_height(customer)
    if is_inf(y):continue
    customer.y=y
    if not empty_box(customer+Vector3.UP*.91,a,Vector3(.55,1.73,.55)):continue
    return {"p":[at.x,at.y+.003,at.z],"stand":[customer.x,y+.04,customer.z],"yaw":float(c[2])+(0. if dir>0 else PI),"host":c[3],"width":.28,"depth":.157,"kind":"checkout"}
 return {}
func run()->void:
 var args:=OS.get_cmdline_user_args()
 var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
 game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 game.shoppers_v18.set_enabled(false,true);game.player.set_physics_process(false)
 runtime=game.get_node("V30_Runtime");runtime.stream_ready=false
 space=game.player.get_world_3d().direct_space_state;excluded=[game.player.get_rid()]
 query.shape=shape;query.exclude=excluded;query.collision_mask=1
 var all_sites:Array=[];var count:=0
 for row:Dictionary in rows:
  var accepted:Array=[]
  for c:Array in row.floor_sites:
   var f:=await floor_bay(row,c)
   if f.is_empty():continue
   var nearby:=false
   for prior:Dictionary in accepted:
    if Vector2(prior.p[0],prior.p[2]).distance_to(Vector2(f.p[0],f.p[2]))<6.5:nearby=true
   if nearby:continue
   accepted.append(f)
   if accepted.size()>=int(row.limit):break
  for c:Array in row.checkout:
   var f:=await checkout_bay(row,c)
   if f.is_empty():continue
   accepted.append(f);break
  for site:Dictionary in accepted:
   site.merge({"id":row.id,"wing":row.wing,"floor":row.floor,"category":row.category,"edition":int(row.seed)%3,"index":all_sites.size()})
   all_sites.append(site)
  count+=1
  if count%40==0:print("Service survey ",count," / ",rows.size()," sites ",all_sites.size())
 var out:=FileAccess.open(args[1],FileAccess.WRITE);out.store_string(JSON.stringify(all_sites));out.close()
 print("V39_RETAIL_SERVICE_SURVEY ",count," stores ",all_sites.size()," supported sites")
 game.queue_free();await process_frame;quit()
