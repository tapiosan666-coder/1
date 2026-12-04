extends "res://authoring/v42/commons/survey.gd"

## Sweep a full-size standing player across the customer edge of each installed fixture.
## This separate pass includes the new shelves and seats in the physical space.
var capsule := CapsuleShape3D.new()
var contacts := PhysicsShapeQueryParameters3D.new()

func can_stand(at:Vector3)->bool:
 if is_inf(ground(at)):return false
 contacts.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.97)
 return space.intersect_shape(contacts,1).is_empty()

func pass_across(at:Vector3,side:Vector3)->bool:
 var a:=at-side*1.05
 if not can_stand(a) or not can_stand(at) or not can_stand(at+side*1.05):return false
 contacts.transform=Transform3D(Basis.IDENTITY,a+Vector3.UP*.97)
 contacts.motion=side*2.1
 var hit:=space.cast_motion(contacts)
 contacts.motion=Vector3.ZERO
 return hit.size()==2 and hit[0]>.998

func run()->void:
 var args:=OS.get_cmdline_user_args()
 var dir:=args[0]
 var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("sites.json")))
 var actors:Array=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("activities.json")))
 RenderingServer.set_render_loop_enabled(false)
 game=load("res://main.tscn").instantiate();game.mode="commons_survey";root.add_child(game)
 while game.results.is_empty():await process_frame
 game.shoppers_v18.set_enabled(false,true);game.player.set_physics_process(false)
 physics=game.get_node("V30_Runtime");physics.stream_ready=false
 stage=Node3D.new();game.add_child(stage);exceptions=[game.player.get_rid()]
 capsule.height=1.79;capsule.radius=.32
 contacts.shape=capsule;contacts.collision_mask=1;contacts.exclude=exceptions
 space=game.player.get_world_3d().direct_space_state
 var locations:Dictionary={}
 for row:Dictionary in rows:
  var p=Vector3(row.x,row.y,row.z)
  for z:Dictionary in physics.needed_zones(p):
   if z.tier=="physics":locations[physics.scene_path(z)]=true
  var cx:=floori(p.x/32.);var cz:=floori(p.z/32.)
  for xx in range(cx-1,cx+2):
   for zz in range(cz-1,cz+2):
    var path:="res://assets/v38/districts/%s_%d_%d.scn" % [row.floor,xx,zz]
    if ResourceLoader.exists(path):locations[path]=true
 for catalog in ["res://assets/v40/density/cells.json","res://assets/v41/landmarks/index.json","res://assets/v41/frontages/index.json","res://assets/v41/roof-rest/index.json","res://assets/v42/commons/index.json","res://assets/v42/retail/index.json","res://assets/v42/gardens/index.json"]:
  if not FileAccess.file_exists(catalog):continue
  for entry:Array in JSON.parse_string(FileAccess.get_file_as_string(catalog)):
   var c:=Vector2(entry[1],entry[3])
   var reach:=float(entry[4])+15.
   var half_y:=float(entry[5]) if entry.size()>5 and typeof(entry[5]) in [TYPE_INT,TYPE_FLOAT] else 7.
   for r:Dictionary in rows:
    if absf(r.ground-entry[2])<half_y+5. and c.distance_squared_to(Vector2(r.x,r.z))<reach*reach:
     locations[entry[0]]=true;break
 for path:String in locations:install(path)
 for node:Node in stage.find_children("*","",true,false):
  if node.get_script()!=null:node.set_process(false);node.set_physics_process(false)
 for i in 4:await physics_frame
 var output={"floors":{},"sites":{},"actions":{}}
 for row:Dictionary in rows:
  var xform:=Basis(Vector3.UP,row.yaw)
  var stand:=Vector3(row.stand[0],row.stand[1],row.stand[2])
  var side:Vector3=xform.x
  if row.program=="orchard":
   var loc=Vector3(row.x,row.ground,row.z)+xform*Vector3(0,0,-3.25)
   stand=loc
   for u in [0.,-1.3,1.3,-3.,3.]:
    var s:Vector3=loc+xform*Vector3(u,0,0)
    if pass_across(s,side):stand=s;break
  var ok:=pass_across(stand,side)
  if not ok:
   var initial:=stand
   for dv:float in [-.45,-.75,-1.0,-1.25,-1.48,.45,.8]:
    for du:float in [0.,.35,-.35,.78,-.78,1.12,-1.12]:
     var candidate:Vector3=initial+xform*Vector3(du,0,dv)
     if pass_across(candidate,side):
      ok=true;stand=candidate;break
    if ok:break
  var k:String=row.wing+"-"+row.floor
  if not output.floors.has(k):output.floors[k]={"pass":0,"fail":0}
  if ok:output.floors[k]["pass"]+=1
  else:output.floors[k]["fail"]+=1
  output.sites[row.id]={"sweep_2_1m":ok,"standing":can_stand(stand),"p":[stand.x,stand.y,stand.z]}
 for a:Dictionary in actors:
  var p:=Vector3(a.p[0],a.p[1],a.p[2])
  var ok:bool
  if a.role=="sit":
   var h:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*(a.seat_height+.08),p+Vector3.UP*(a.seat_height-.07),1,exceptions))
   ok=not h.is_empty() and absf(h.position.y-p.y-a.seat_height)<.035 and h.normal.y>.95
  else:ok=can_stand(p)
  output.actions[a.id]=ok
 output["loaded_cells"]=locations.size()
 var out:=FileAccess.open(dir.path_join("physical-verify.json"),FileAccess.WRITE);out.store_string(JSON.stringify(output));out.close()
 print("COMMONS_NATIVE_VERIFY ",output.floors)
 game.queue_free();await process_frame;quit()
