extends SceneTree
## Render only the shipping identity crowd. This isolates its GPU cost from geometry/streaming.
class Walker extends Node3D:
 var camera:=Camera3D.new()
class Hall extends Node3D:
 var player:=Walker.new()
 var field_kit=null
 func read_json(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
class Hunt extends RefCounted:
 var game
 var active:=true
 var run
 func active_play()->bool:return true

func _initialize()->void:call_deferred("capture")
func capture()->void:
 var args:=OS.get_cmdline_user_args()
 var file_base:String=args[0]
 Engine.max_fps=0
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 root.size=Vector2i(1920,1080)
 var hall:=Hall.new();root.add_child(hall)
 hall.add_child(hall.player);hall.player.add_child(hall.player.camera)
 var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#19232b");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_energy=1.;env.ambient_light_color=Color.WHITE
 hall.player.camera.environment=env
 hall.player.position=Vector3(175.5,0.,-9.);hall.player.rotation.y=1.5*PI
 hall.player.camera.position.y=1.65;hall.player.camera.current=true
 var light:=DirectionalLight3D.new();hall.add_child(light);light.rotation=Vector3(-1.,-.5,0.)
 var mode:=Hunt.new();mode.game=hall;mode.run=load("res://gameplay_v39_rules.gd").new(5000,361)
 var crowd=load("res://gameplay_v39_crowd.gd").new();hall.add_child(crowd)
 crowd.setup(mode,hall.read_json("res://source/gameplay/identity-sites.json"));crowd.set_process(false)
 for t in 10:
  crowd._process(1./60.);await process_frame;await RenderingServer.frame_post_draw
 var counts:Array=[];for mm in crowd.batches:counts.append(mm.visible_instance_count)
 var times:=PackedFloat64Array()
 var gpu:=PackedFloat64Array();var cpu:=PackedFloat64Array()
 var rid:=root.get_viewport_rid()
 RenderingServer.viewport_set_measure_render_time(rid,true)
 for t in 65:
  var before:=Time.get_ticks_usec()
  crowd._process(1./60.)
  await process_frame;await RenderingServer.frame_post_draw
  times.append((Time.get_ticks_usec()-before)*.001)
  if t>=4:
   gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid));cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
 var metric:Dictionary={"draw_calls":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),"primitives":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),"video_mem":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}
 var img:=root.get_texture().get_image();img.save_jpg(file_base+".jpg",.91)
 times.sort();var sum:=0.;for t in times:sum+=t
 var result:={"environment":RenderingServer.get_video_adapter_name(),"resolution":str(img.get_size()),"camera":"B-1F (175.5, 1.65, -9), yaw 270 degrees","submitted_bodies_and_accessories":counts,"seconds_of_test":sum*.001,"frames":times.size(),"frame_ms_mean":sum/times.size(),"frame_ms_p50":times[32],"frame_ms_p95":times[61],"draw":metric,"scope":"Isolated real Forward+ renders, identity mesh-only fixture, identical lighting and simulation steps, no mall stream, software GPU. Other system tasks may affect wall time."}
 gpu.sort();cpu.sort()
 result["llvmpipe_threads"]=OS.get_environment("LP_NUM_THREADS");result["viewport_gpu_measure_ms_p50"]=gpu[30];result["viewport_cpu_measure_ms_p50"]=cpu[30]
 var f:=FileAccess.open(file_base+".json",FileAccess.WRITE);f.store_string(JSON.stringify(result," "));f.close();print("CROWD_RENDER ",result)
 hall.free();quit()
