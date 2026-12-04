extends CanvasLayer
## Passive wall-clock measurements collected on every normal launch. Files are written on a worker.
const PERIOD_USEC := 2_000_000
var game:Node3D
var window:Label
var stream:Node
var folder:String
var log_path:String
var created_usec:int
var previous:int
var due:int
var first_ready:int
var first_present:int
var input_start:=0
var input_camera:=Transform3D.IDENTITY
var input_kind:=""
var input_presented:=false
var input_to_display_us:=0
var intervals:=PackedInt32Array()
var backlog:Array=[]
var accumulator:=preload("res://performance_summary_v40.gd").new()
# Resource IO and Vulkan shader jobs share Godot's global worker pool. A
# dedicated sleeping writer can still publish evidence while that pool is full.
var writer:=Thread.new()
var writer_lock:=Mutex.new()
var writer_wake:=Semaphore.new()
var queued_rows:Array=[]
var writer_stopping:=false
var use_viewport_timing:=false
var last_row:Dictionary
var last_rss_kib:int=-1
var working_set_file:String
var meter_started:=false
var disabled:=false
var interval_phase:="launch"
var sensor_view:RID
var last_gpu_frame:int
func setup(scene:Node3D)->void:
 game=scene
 name="PerformanceMetrics"
 layer=118
 process_mode=Node.PROCESS_MODE_ALWAYS
 created_usec=Time.get_ticks_usec()
 previous=created_usec
 due=created_usec+PERIOD_USEC
 var time_name:=Time.get_datetime_string_from_system().replace(":","-")
 folder=ProjectSettings.globalize_path("user://performance/v40").path_join("%s-%d-%d"%[time_name,OS.get_process_id(),created_usec])
 if DirAccess.make_dir_recursive_absolute(folder)!=OK:
  push_warning("Performance log directory unavailable: "+folder);disabled=true;return
 log_path=folder.path_join("frames.jsonl")
 working_set_file=folder.path_join("process.csv")
 sensor_view=get_viewport().get_viewport_rid()
 use_viewport_timing=DisplayServer.get_name()!="headless" and RenderingServer.get_rendering_device()!=null
 if use_viewport_timing:
  RenderingServer.viewport_set_measure_render_time(sensor_view,true)
 if DisplayServer.get_name()!="headless":RenderingServer.frame_post_draw.connect(presented)
 backlog.append({"type":"session","build":ProjectSettings.get_setting("application/config/version"),"wall_utc":Time.get_datetime_string_from_system(true),"godot":Engine.get_version_info().string,"os":OS.get_name(),"cpu":OS.get_processor_name(),"adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"viewport":str(get_viewport().get_visible_rect().size),"physics_hz":Engine.physics_ticks_per_second,"fps_cap":Engine.max_fps,"vsync":DisplayServer.window_get_vsync_mode() if DisplayServer.get_name()!="headless" else -1,"metrics_begin_since_engine_start_us":created_usec,"interval_units":"microseconds; process frame intervals include CPU, GPU waits, VSync and system load","viewport_timing":use_viewport_timing})
 if DisplayServer.get_name()!="headless":DisplayServer.window_set_title("FIND YOURSELF v%s" % ProjectSettings.get_setting("application/config/version"))
 var writer_result:=writer.start(writer_loop,Thread.PRIORITY_LOW)
 if writer_result!=OK:push_warning("Performance writer unavailable: "+error_string(writer_result))
 start_meter()
func start_meter()->void:
 if OS.get_name()!="Windows":return
 var executable:=OS.get_executable_path().get_base_dir().path_join("process-meter.exe")
 if not FileAccess.file_exists(executable):
  executable=ProjectSettings.globalize_path("res://platform/v40/process-meter.exe")
 if FileAccess.file_exists(executable):
  meter_started=OS.create_process(executable,[str(OS.get_process_id()),working_set_file])>0
func _input(event:InputEvent)->void:
 if first_present==0 or input_start>0 or not is_instance_valid(game.player) or not game.player.input_enabled:return
 if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and event.screen_relative.length_squared()>0.:
  input_kind="camera"
 elif event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode in [KEY_W,KEY_S,KEY_A,KEY_D] or event.keycode in [KEY_W,KEY_S,KEY_A,KEY_D]):
  input_kind="walk"
 else:return
 input_start=Time.get_ticks_usec()
 input_camera=game.player.camera.global_transform

func presented()->void:
 if first_ready==0 or not game.visible or get_viewport().disable_3d:return
 var now:=Time.get_ticks_usec()
 if first_present==0:
  first_present=now
  backlog.append({"type":"first_present_after_ready","engine_us":now,"startup_timeline":stream.profile_spans if is_instance_valid(stream) else []})
  flush()
 if input_start==0 or input_presented:return
 var current:Transform3D=game.player.camera.global_transform
 var turned:=input_camera.basis.get_rotation_quaternion().angle_to(current.basis.get_rotation_quaternion())>.0001
 var delta:=current.origin-input_camera.origin
 if (turned if input_kind=="camera" else Vector2(delta.x,delta.z).length()>.001):
  input_presented=true
  input_to_display_us=now-input_start
  backlog.append({"type":"first_player_input_presented","kind":input_kind,"input_engine_us":input_start,"engine_us":now,"input_to_present_us":now-input_start})
  flush()
  RenderingServer.frame_post_draw.disconnect(presented)
 elif now-input_start>3000000:
  # A movement key against a wall cannot establish a visible response.
  input_start=0
func toggle()->void:
 if not is_instance_valid(window):
  window=Label.new()
  window.mouse_filter=Control.MOUSE_FILTER_IGNORE
  window.position=Vector2(16,105)
  window.add_theme_font_size_override("font_size",18)
  window.add_theme_color_override("font_color",Color("#e5f2ef"))
  var bg:=StyleBoxFlat.new();bg.bg_color=Color("#122322ee")
  for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:bg.set_content_margin(side,10.)
  window.add_theme_stylebox_override("normal",bg)
  add_child(window)
  window.visible=false
 window.visible=not window.visible
 if window.visible:draw_readout()
func pipes()->Array:
 return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)]
func resident_kib()->int:
 if OS.get_name()=="Linux" or OS.get_name()=="FreeBSD":
  var f:=FileAccess.open("/proc/self/status",FileAccess.READ)
  if f:
   while not f.eof_reached():
    var line:=f.get_line()
    if line.begins_with("VmRSS:"):return int(line.substr(6).strip_edges().get_slice(" ",0))
 elif meter_started:
  var f:=FileAccess.open(working_set_file,FileAccess.READ)
  if f:
   f.seek(maxi(0,f.get_length()-450))
   var rows:=f.get_as_text().strip_edges().split("\n",false) if f.get_position()==0 else f.get_buffer(f.get_length()-f.get_position()).get_string_from_ascii().strip_edges().split("\n",false)
   for i in range(rows.size()-1,-1,-1):
    var cols:=rows[i].split(",")
    if cols.size()==8 and cols[1].is_valid_int():return int(cols[1])/1024
 return -1
func snapshot()->Dictionary:
 var cells:=0;var waiting:=0;var queued:=0
 if is_instance_valid(stream):
  cells=stream.active.size();waiting=stream.pending.size();queued=stream.view_queue.size()
 var gpu_ms:float=RenderingServer.viewport_get_measured_render_time_gpu(sensor_view) if use_viewport_timing else -1.
 var cpu_ms:float=RenderingServer.viewport_get_measured_render_time_cpu(sensor_view) if use_viewport_timing else -1.
 last_rss_kib=resident_kib()
 var r:={"type":"interval","phase":interval_phase,"engine_us":Time.get_ticks_usec(),"process_us":roundi(Performance.get_monitor(Performance.TIME_PROCESS)*1000000.),"physics_us":roundi(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000000.),"viewport_render_cpu_ms":cpu_ms,"viewport_gpu_ms":gpu_ms,"rss_kib":last_rss_kib,"engine_static_B":roundi(Performance.get_monitor(Performance.MEMORY_STATIC)),"video_allocated_B":roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),"draw_calls":roundi(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),"primitives":roundi(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),"resident_cells":cells,"pending_io":waiting,"queued_cells":queued,"pipeline_counts_canvas_mesh_surface_draw_specialization":pipes()}
 if game!=null and is_instance_valid(game.player):
  var p:Vector3=game.player.global_position
  r["xyz_m"]=[snappedf(p.x,.1),snappedf(p.y,.1),snappedf(p.z,.1)]
 if is_instance_valid(stream) and stream.has_method("perf_snapshot"):r["stream"]=stream.perf_snapshot()
 return r
func draw_readout()->void:
 if not is_instance_valid(window) or not window.visible:return
 window.text="F9   PERFORMANCE   ·   %s\n%5.1f FPS    %6.1f ms   ·   P99 %6.1f ms\nRSS %s MiB   ·   Cells %d   ·   Queue %d + %d\nDraws %d   ·   GPU %s ms   ·   P95 %6.1f ms\nFirst world %.2f s   ·   Input→camera %s"%[
  interval_phase,Engine.get_frames_per_second(),float(last_row.get("mean_us",0))*.001,float(last_row.get("p99_us",0))*.001,
  str(roundi(last_rss_kib/1024.)) if last_rss_kib>=0 else "—",last_row.get("resident_cells",0),last_row.get("queued_cells",0),last_row.get("pending_io",0),last_row.get("draw_calls",0),
  "%.2f"%last_row.viewport_gpu_ms if last_row.get("viewport_gpu_ms",-1.)>0. else "—",float(last_row.get("p95_us",0))*.001,first_present*.000001,"%.1f ms"%(input_to_display_us*.001) if input_presented else "待機中"]
func collect()->void:
 var r:=snapshot()
 var ordered:=intervals.duplicate()
 ordered.sort()
 if ordered.size():
  var sum:=0
  for t:int in ordered:sum+=t
  r.mean_us=float(sum)/ordered.size()
  r.p95_us=ordered[ceili(ordered.size()*.95)-1]
  r.p99_us=ordered[ceili(ordered.size()*.99)-1]
  r.sample_count=ordered.size()
  r.max_us=ordered[-1]
 last_row=r.duplicate()
 r.frame_intervals_us=Array(intervals)
 backlog.append(r)
 intervals=PackedInt32Array()
 draw_readout()
func flush()->void:
 if backlog.is_empty():return
 if not writer.is_started():
  var local_rows:=backlog
  backlog=[]
  write_rows(log_path,local_rows,accumulator)
  return
 writer_lock.lock()
 var wake_needed:=queued_rows.is_empty()
 queued_rows.append_array(backlog)
 backlog=[]
 writer_lock.unlock()
 if wake_needed:writer_wake.post()

func writer_loop()->void:
 while true:
  writer_wake.wait()
  writer_lock.lock()
  var closing:=writer_stopping
  var rows:=queued_rows
  queued_rows=[]
  writer_lock.unlock()
  if not rows.is_empty():write_rows(log_path,rows,accumulator,closing)
  if closing:return

static func write_rows(path:String,rows:Array,totals:RefCounted,force:bool=false)->void:
 var exists:=FileAccess.file_exists(path)
 var f:=FileAccess.open(path,FileAccess.READ_WRITE if exists else FileAccess.WRITE)
 if f==null:return
 f.seek_end()
 for row:Dictionary in rows:f.store_line(JSON.stringify(row))
 f.close()
 totals.add(rows)
 totals.save(path.get_base_dir(),force)
func _process(_delta:float)->void:
 if disabled or log_path.is_empty():return
 var now:=Time.get_ticks_usec()
 intervals.append(clampi(now-previous,1,2147483647))
 previous=now
 if not is_instance_valid(stream):stream=game.get_node_or_null("V30_Runtime")
 var phase:="launch"
 if is_instance_valid(stream) and not game.results.is_empty() and is_instance_valid(game.player) and not game.results.get("startup_failed",false):
  if first_ready==0:
   first_ready=now;backlog.append({"type":"logical_ready","engine_us":now})
  phase="fast_travel" if stream.is_traveling() else "walking"
 if phase!=interval_phase or now>=due or intervals.size()>=1200:
  collect();interval_phase=phase;due=now+PERIOD_USEC
  flush()
func _exit_tree()->void:
 if disabled or log_path.is_empty():return
 if intervals.size():backlog.append({"type":"last_intervals","phase":interval_phase,"frame_intervals_us":Array(intervals)})
 backlog.append({"type":"exit","engine_us":Time.get_ticks_usec()})
 if writer.is_started():
  writer_lock.lock()
  queued_rows.append_array(backlog)
  backlog=[]
  writer_stopping=true
  writer_lock.unlock()
  writer_wake.post()
  writer.wait_to_finish()
 else:
  write_rows(log_path,backlog,accumulator,true)
