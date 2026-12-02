extends SceneTree
func _initialize():call_deferred("run")
func run():
 var stage=OS.get_cmdline_user_args()[0];RenderingServer.set_render_loop_enabled(false)
 var game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 var district:Node
 for candidate in game.find_children("*","Node",true,false):
  if candidate.has_method("density_status"):district=candidate;break
 if not is_instance_valid(district):quit(2);return
 var world=game.get_node("V30_Runtime")
 game.player.set_physics_process(false);game.player.position=Vector3(71.97,0,-344.96)
 await world.settle()
 var until=Time.get_ticks_msec()+90000
 var loaded=[]
 while Time.get_ticks_msec()<until:
  loaded=[]
  for p in district.live:
   if "landmarks/C_rainbed_" in p:loaded.append(p)
  if loaded.size()==3:break
  await process_frame;await physics_frame
 var space=game.get_world_3d().direct_space_state;var output=[]
 for xz in [[71.97,-344.96],[92.93,-319.75],[6.1,-279.07],[33.41,-362.32],[22.,-325.],[35.,-322.],[47.,-319.],[64.,-316.],[72.,-310.],[23.,-311.],[37.,-310.],[49.,-310.],[54.,-322.],[37.,-327.]]:
  var p=Vector3(xz[0],0,xz[1]);var h=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.,p-Vector3.UP*.24,1,[game.player.get_rid()]))
  var rest={}
  if not h.is_empty():rest={"body":str(h.collider.name),"height":snappedf(h.position.y,.001),"up":snappedf(h.normal.y,.001)}
  output.append({"xz":xz,"contact":rest})
 var status={"loaded_garden_chunks":loaded,"world_contacts":output,"method":"Production streamed world, Godot Jolt vertical probes from grade. First 4 samples on public approach, remaining 10 on planted ground."}
 var f=FileAccess.open(stage.path_join("rainbed-physical.json"),FileAccess.WRITE);f.store_string(JSON.stringify(status));f.close();print("GARDEN STREAM ",loaded.size(),"/3 / support ",output.size())
 game.queue_free();await process_frame;quit()
