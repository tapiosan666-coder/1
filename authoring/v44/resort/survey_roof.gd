extends "res://authoring/v43/resort/check_walk.gd"
func _initialize():call_deferred("roof")
func roof():
 var args:=OS.get_cmdline_user_args();RenderingServer.set_render_loop_enabled(false)
 game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 actor=game.player;world=game.get_node("V30_Runtime");actor.set_physics_process(false)
 var rows:={}
 for rec:Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://source/v17/brands.json")):
  if rec.wing!="C" or rec.floor!="RF":continue
  var id:String=rec.store_id;var p0:=Vector3(rec.sign_position[0],16.4,rec.sign_position[2]);var n:=Vector3(rec.normal[0],0,rec.normal[1]);var t:=Vector3(n.z,0,-n.x)
  actor.global_position=p0+Vector3.UP*.08;await world.settle()
  for i in 12:await physics_frame
  var grid:=[]
  for across:float in [-6.,-4.,-2.,0.,2.,4.,6.]:
   var cells:=[]
   for deep:float in [-6.,-3.,-1.35,0.,.4,.7,1.,1.3,1.6,1.9,2.2,2.6,3.,4.,5.,6.]:
    var a:=p0+t*across+n*deep
    var hit:=actor.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a+Vector3.UP*.60,a-Vector3.UP*1.4,1,[actor.get_rid()]))
    cells.append(-1 if not hit else snappedf(hit.position.y,.01))
   grid.append(cells)
  rows[id]=grid
  print("survey ",id," ",grid[3])
 var f:=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(rows," "));f.close()
 game.queue_free();await process_frame;quit()
