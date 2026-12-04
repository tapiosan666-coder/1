extends "res://authoring/v42/commons/survey.gd"
## Survey the visitor face of the existing C basement retaining wall using production collision.
const A:=Vector3(-154.351081,-5.35,-337.887295)
const B:=Vector3(-146.599450,-5.35,-303.004954)
func run()->void:
 var args:=OS.get_cmdline_user_args()
 RenderingServer.set_render_loop_enabled(false)
 game=load("res://main.tscn").instantiate();game.mode="commons_survey";root.add_child(game)
 while game.results.is_empty():await process_frame
 game.shoppers_v18.set_enabled(false,true);game.player.set_physics_process(false)
 physics=game.get_node("V30_Runtime");physics.stream_ready=false
 stage=Node3D.new();game.add_child(stage);exceptions=[game.player.get_rid()]
 query.shape=box_shape;query.collision_mask=1;query.exclude=exceptions
 space=game.player.get_world_3d().direct_space_state
 var u:Vector3=(B-A).normalized();var n:=Vector3(-u.z,0,u.x)
 var mid:=(A+B)*.5
 var yaw:=atan2(n.x,n.z);var basis:=Basis(Vector3.UP,yaw);var paths:={}
 for t:float in [0.,12.,24.,35.]:
  for z:Dictionary in physics.needed_zones(A+t*u+n*3):
   if z.tier=="physics":paths[physics.scene_path(z)]=true
 for xx in range(-7,-3):
  for zz in range(-13,-8):
   var path:="res://assets/v38/districts/B1_%d_%d.scn"%[xx,zz]
   if ResourceLoader.exists(path):paths[path]=true
 for catalog:String in ["res://assets/v40/density/cells.json","res://assets/v41/landmarks/index.json","res://assets/v41/frontages/index.json","res://assets/v42/commons/index.json","res://assets/v42/retail/index.json"]:
  for row:Array in JSON.parse_string(FileAccess.get_file_as_string(catalog)):
   if Vector2(row[1]-mid.x,row[3]-mid.z).length()<31.+row[4] and absf(row[2]-mid.y)<11.:paths[row[0]]=true
 for path in paths:install(path)
 for i in 4:await physics_frame
 var extra:=[]
 for site in JSON.parse_string(FileAccess.get_file_as_string(args[1])).sites:
  var pos:=Vector3(site.p[0],site.p[1],site.p[2])
  var check={"site":site.id,"stand":true,"floor":true,"walk_cross":true}
  for offset:float in [-.44,0.,.44]:
   for depth:float in [.12,.6]:
    if is_inf(ground(pos+u*site.w*offset+n*depth)):check.floor=false
   for depth:float in [1.6,2.1,2.7,3.3]:
    var pt:Vector3=pos+u*site.w*offset+n*depth
    if is_inf(ground(pt)) or not empty(pt+Vector3.UP*.96,basis,Vector3(.65,1.8,.65)):check.stand=false
  # Sweep the actual game CharacterBody past the customer face at normal walking speed.
  var distance:float=site.w
  var start:Vector3=pos-u*distance*.5+n*2.18+Vector3.UP*.045
  var goal:Vector3=start+u*distance
  game.player.global_position=start
  game.player.velocity=Vector3.ZERO
  for i in ceili(distance/.03):
   var remain:float=minf(.03,goal.distance_to(game.player.global_position))
   if game.player.move_and_collide(u*remain)!=null:check.walk_cross=false;break
  check["reached_m"]=game.player.global_position.distance_to(start);extra.append(check)
 # A continuous two-way path from before the site's near end to the far side of the retail doors.
 var crossings=[]
 for side:float in [1.,-1.]:
  var start:=A+u*(1.8 if side>0. else 34.0)+n*3.77+Vector3.UP*.044
  game.player.global_position=start
  var blocked:=""
  for i in range(1073):
   var h=game.player.move_and_collide(u*side*.030)
   if h!=null:blocked=str(h.get_collider().name);break
  crossings.append({"walk_m":game.player.global_position.distance_to(start),"blocked":blocked})
 # Isolate only the new fittings on layer 8 for direct differential obstruction tests.
 for child:Node in stage.get_children():
  if child.scene_file_path.contains("/v42/commons/gifts/"):
   for body in child.find_children("*","StaticBody3D",true,false):body.collision_layer=8
 for i in 3:await physics_frame
 var cap:=CapsuleShape3D.new();cap.height=1.79;cap.radius=.36
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=cap;q.collision_mask=8
 var failures=[];var tested=0
 for file in ["physical-routes-v11","v13/public-access-routes","v13/basement-retail-routes","v30/main-routes"]:
  for item in JSON.parse_string(FileAccess.get_file_as_string("res://source/"+file+".json")):
   if item.points.is_empty() or item.points[0][2]>-165. or absf(item.points[0][1]+5.35)>.35:continue
   tested+=audit_route(item.id,item.points,q,failures)
 var iddata:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://source/gameplay/identity-sites.json"))
 var area:Dictionary=iddata.areas["C-B1"]
 for i in range(area.count):
  var r:Array=iddata.records[int(area.start)+i]
  tested+=audit_route("target_"+str(i),[[r[0],r[1],r[2]],[r[0]+r[3],r[1],r[2]+r[4]]],q,failures)
 var data=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v30/world/context.json"))
 for d in data.manifest.staff_doors+data.entrances:
  var p:Vector3=Vector3(d.p[0],d.p[1],d.p[2])
  if p.z> -165. or absf(p.y+5.35)>.4:continue
  var shape:=SphereShape3D.new();shape.radius=1.55;q.shape=shape
  q.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.9);q.motion=Vector3.ZERO;tested+=1
  if not space.intersect_shape(q,1).is_empty():failures.append(d.id)
 var result={"stations":extra,"both_directions":crossings,"reserved_trajectory_and_door_checks":tested,"collisions_with_installation":failures,"real_loaded_context_cells":paths.size()}
 var file:=FileAccess.open(args[0],FileAccess.WRITE);file.store_string(JSON.stringify(result," "));file.close()
 print("C_B1_GIFT_WALK ",result)
 game.queue_free();await process_frame;quit()

func audit_route(id:String,arr:Array,q:PhysicsShapeQueryParameters3D,failures:Array)->int:
 for i in range(arr.size()):
  var a:Array=arr[i];var b:Array=arr[mini(i+1,arr.size()-1)]
  q.transform=Transform3D(Basis.IDENTITY,Vector3(a[0],a[1]+.94,a[2]));q.motion=Vector3.ZERO
  if not space.intersect_shape(q,1).is_empty():failures.append([id,i]);continue
  q.motion=Vector3(b[0]-a[0],b[1]-a[1],b[2]-a[2])
  if q.motion.length_squared()>.00001 and space.cast_motion(q)[0]<.999:failures.append([id,i])
 return arr.size()
