extends SceneTree
## Isolated Godot CharacterBody/animated visual integration at the production A, B and C sites.
## Only the terrain is a test fixture. Both builds use the original shopper routes and movement.
class TestGame extends Node3D:
 var player:CharacterBody3D
 var font:Font=ThemeDB.fallback_font
 var ui
 var mode:="interactive"
 var shoppers_v18
 var commons_v16={"fair_enabled":true}
 func developer_mode()->bool:return false
 func v3(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
 func read_json(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))

func _initialize()->void:call_deferred("test")
func test()->void:
 # Geometry submission is measured in whole-mall runs. Here keep the graphical driver's
 # real asynchronous texture loads but omit draws to isolate CPU staging and physics.
 RenderingServer.set_render_loop_enabled(false)
 var game:=TestGame.new();root.add_child(game)
 game.player=CharacterBody3D.new();game.add_child(game.player)
 var cam:=Camera3D.new();game.player.add_child(cam);cam.current=true;cam.position.y=1.65
 var floor:=StaticBody3D.new();var collision:=CollisionShape3D.new();var slab:=BoxShape3D.new()
 slab.size=Vector3(1800,.5,1700);collision.shape=slab;floor.add_child(collision);game.add_child(floor);floor.position.y=-.25
 var manager=load("res://shoppers_stream_v30.gd").new();game.shoppers_v18=manager;game.add_child(manager)
 var points:=[Vector3(325.44,.04,-63.75),Vector3(-8,.04,18),Vector3(-98,.04,-218),Vector3(358,.04,-43),Vector3(358,6.24,-43),Vector3(358,.04,-43)]
 game.player.position=points[0]
 var start:=Time.get_ticks_usec();manager.setup(game)
 var output={"godot":str(Engine.get_version_info().string),"human":false,"adapter":RenderingServer.get_video_adapter_name(),"render_loop":false,"setup_ms":(Time.get_ticks_usec()-start)/1000.,"regions":[]}
 for n in points.size():
  var point:Vector3=points[n]
  var has_lod:bool=manager.has_method("prefetch_near")
  var before:=Time.get_ticks_usec()
  var prep_work:=0
  var worst_slice:=0
  # Actual handover APIs and budget; control resumes only when every destination body is present.
  if has_lod or n>0:
   var done:=false
   while not done:
    var slice:=Time.get_ticks_usec()
    done=manager.prepare_near(point,slice+2200)
    var spent:=Time.get_ticks_usec()-slice
    prep_work+=spent;worst_slice=maxi(worst_slice,spent)
    if not done:await process_frame
   manager.activate_staged()
  var switch_time:=Time.get_ticks_usec()
  game.player.position=point;manager.update_near()
  var phase_ms:float=(Time.get_ticks_usec()-switch_time)/1000.
  var arrivals:int=manager.actors.size()
  var entry_ids:Array=[]
  for a in manager.actors:entry_ids.append(str(a.record.id))
  var prepare_wall:float=(switch_time-before)/1000.
  for i in range(155):await physics_frame
  var counts={}
  var visible:=0
  var bad_floor:Array=[]
  for a in manager.actors:
   if a.visible:visible+=1
   counts[a.record.id]=Vector3(a.position).distance_to(point)
   if absf(float(a.position.y)-float(a.record.p[1]))>.24:bad_floor.append(a.record.id)
  var row={"point":[point.x,point.y,point.z],"prepare_work_ms":prep_work/1000.,"prepare_wall_ms":prepare_wall,"worst_prepare_slice_ms":worst_slice/1000.,"commit_update_near_ms":phase_ms,"immediate_bodies":arrivals,"on_handover_ids":entry_ids,"after_bodies":visible,"native_static_MiB":OS.get_static_memory_usage()/1048576.,"nodes":get_node_count(),"present":counts,"unsupported":bad_floor}
  if manager.has_method("performance_snapshot"):row["details"]=manager.performance_snapshot()
  output.regions.append(row)
 var before_toggle:Array=[]
 for actor in manager.actors:before_toggle.append(str(actor.record.id))
 manager.set_enabled(false,true)
 var off_count:int=manager.actors.size()
 manager.set_enabled(true,true)
 for i in 120:await physics_frame
 var restored:Array=[]
 for actor in manager.actors:restored.append(str(actor.record.id))
 before_toggle.sort();restored.sort()
 output.toggle={"off_count":off_count,"restored_same_ids":restored==before_toggle,"count":restored.size()}
 var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(output," "));f.close();game.queue_free()
 var queue:Script=load("res://resource_queue_v40.gd") if ResourceLoader.exists("res://resource_queue_v40.gd") else null
 for i in 15:
  await process_frame
  if queue:queue.drain_abandoned()
 quit()
