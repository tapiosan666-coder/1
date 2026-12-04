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
 var points:=[]
 for j in range(1,72):
  var t:=float(j)*.5;var p:=A+u*t
  var sample:={"m":t,"free":[],"level":[],"wall":[]}
  for off:float in [.16,.44,.74,1.1,1.5,2.,2.5,3.,3.5,4.,4.5,5.,5.5,6.]:
   var pos:=p+off*n
   sample.level.append(not is_inf(ground(pos)))
   sample.free.append(empty(pos+Vector3.UP*1.47,basis,Vector3(.49,2.8,.23 if off<1 else .47)))
  for h:float in [.2,1.1,2.6,4.2]:
   var from:=p+n*1.25+Vector3.UP*h;var to:=p-n*.25+Vector3.UP*h
   var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1,exceptions))
   sample.wall.append(null if hit.is_empty() else snappedf((hit.position-p).dot(n),.001))
  var hi:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+n*.7+Vector3.UP*2.9,p+n*.7+Vector3.UP*6.4,1,exceptions))
  sample["soffit"]=null if hi.is_empty() else hi.position.y-p.y
  points.append(sample)
 var file:=FileAccess.open(args[0],FileAccess.WRITE);file.store_string(JSON.stringify({"samples":points,"loaded":paths.size()}));file.close()
 print("C_B1_WALL_NATIVE ",points.size()," real retaining-wall stations")
 game.queue_free();await process_frame;quit()
