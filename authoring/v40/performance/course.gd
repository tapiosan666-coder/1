extends SceneTree
# Identical driver on both releases. Relocations between scenarios are outside the sample.
var game
var stream
var path_out := ""
var rows: Array = []
var series := PackedFloat64Array()
var sample_start := 0
var last := 0
var sample_id := ""
var shown_loading := false
var sample_mem := 0
var endurance := 0.
var only := ""
var routes := {}
var memory_timeline := []
var physical_ticks := 0
var headless_mode := false
func _initialize() -> void:
 call_deferred("run")
func _physics_process(_delta:float)->bool:
 physical_ticks+=1
 return false
func mem_kib() -> int:
 var file := FileAccess.open("/proc/self/status",FileAccess.READ)
 if file:
  while not file.eof_reached():
   var line:=file.get_line()
   if line.begins_with("VmRSS:"):return int(line.substr(6).strip_edges().get_slice(" ",0))
 return -1
func _process(_delta:float)->bool:
 if sample_start:
  var now:=Time.get_ticks_usec()
  series.append((now-last)*.001)
  last=now
  shown_loading=shown_loading or stream.is_traveling()
 return false
func begin(id:String)->void:
 sample_id=id;series=PackedFloat64Array();sample_start=Time.get_ticks_usec();last=sample_start
 shown_loading=false;sample_mem=mem_kib()
func finish(result:Dictionary)->void:
 var ordered:=series.duplicate()
 ordered.sort()
 var n:=ordered.size()
 var row:={"id":sample_id,"wall_ms":(Time.get_ticks_usec()-sample_start)*.001,"physics":result,"frames":n,"headless":headless_mode,"rss_start_kib":sample_mem,"rss_end_kib":mem_kib(),"travel_gate_seen":shown_loading}
 sample_start=0
 if n:
  row.merge({"p95_ms":ordered[ceili(n*.95)-1],"p99_ms":ordered[ceili(n*.99)-1],"max_ms":ordered[-1],"frame_intervals_ms":Array(series)})
  for pct:float in [.01,.001]:
   var count:=maxi(1,ceili(n*pct))
   var total:=0.
   for i in range(n-count,n):total+=ordered[i]
   row["low_1pct_fps" if pct==.01 else "low_0_1pct_fps"]=1000.*count/maxf(.001,total)
 rows.append(row)
 print("V40_COURSE ",sample_id," pass=",result.get("pass")," frames=",n," wall_ms=",row.wall_ms)
 persist()
func persist()->void:
 var f:=FileAccess.open(path_out,FileAccess.WRITE)
 if f:f.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"viewport":[root.size.x,root.size.y],"headless":headless_mode,"scenarios":rows,"memory_timeline":memory_timeline}, " "))
func stage(p:Vector3)->void:
 game.player.set_physics_process(false)
 game.player.position=p+Vector3.UP*.05
 game.player.velocity=Vector3.ZERO;game.player.auto_active=false
 stream.prepare_position(p)
 if game.animator:game.animator.ensure_near(p)
 game.player.set_physics_process(true)
 for i in range(12):await physics_frame
func walk(id:String,points:Array,speed:float=4.3)->void:
 if not only.is_empty() and only!=id:return
 await stage(game.v3(points[0]))
 begin(id)
 var r:Dictionary=await game.walk_points(points.slice(1),speed)
 finish(r)
func run()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--course-out="):path_out=arg.trim_prefix("--course-out=")
  if arg.begins_with("--course-seconds="):endurance=float(arg.trim_prefix("--course-seconds="))
  if arg.begins_with("--course-only="):only=arg.trim_prefix("--course-only=")
 if path_out.is_empty():push_error("--course-out is required");quit(2);return
 headless_mode=DisplayServer.get_name()=="headless"
 game=load("res://main.tscn").instantiate()
 root.add_child(game)
 while game.results.is_empty():await process_frame
 if game.results.get("startup_failed",false):quit(2);return
 stream=game.get_node("V30_Runtime")
 for r:Dictionary in game.read_json("res://source/physical-routes-v7.json"):routes[r.id]=r.points
 var ab:Array=routes["AB-1-THROUGH-TO-A1F-051"].duplicate()
 ab.reverse()
 await walk("A_corridor",ab.slice(0,2))
 await walk("AB_skybridge",ab)
 await walk("BC_bridge_deck",routes["BC-1-THROUGH-TO-C1F-CSE-2"].slice(0,7))
 await walk("BC_skybridge",routes["BC-1-THROUGH-TO-C1F-CSE-2"])
 for e:Dictionary in game.manifest.escalators:
  if e.id=="B-WEST-V15-0-UP":
   await walk("B_escalator",[e.test_start,e.test_end],2.)
   break
 var anchor:String="A1F-051-ENTRY"
 if routes.has(anchor):await walk("large_shop",routes[anchor],2.5)
 if only.is_empty() or only=="fast_B":
  begin("fast_B");stream.request_travel(1)
  var accepted:bool=stream.is_traveling()
  while stream.is_traveling():await process_frame
  finish({"pass":accepted,"arrival":str(game.player.position)})
 if (only.is_empty() or only=="crowd") and game.identity_game:
  game.identity_game.enter_run(true,73)
  await walk("crowd",ab.slice(0,2))
 if endurance>0:
  # Time is accounted by actual engine physics ticks at the project's 60 Hz, never distance or time scale.
  await stage(game.v3(ab[0]))
  var started:=physical_ticks
  var last_logged:=-3600
  var next:=1
  var incidents:=0
  var start_wall:=Time.get_ticks_usec()
  while physical_ticks-started<ceili(endurance*60.):
   var r:Dictionary=await game.walk_points([ab[next]],3.2)
   if not r.get("pass",false):
    incidents+=1
    await stage(game.v3(ab[1-next]))
   next=1-next
   if physical_ticks-started-last_logged>=3600:
    last_logged=physical_ticks-started
    memory_timeline.append({"sim_seconds":last_logged/60.,"rss_kib":mem_kib(),"wall_seconds":(Time.get_ticks_usec()-start_wall)*.000001,"walk_failures":incidents})
    persist()
  rows.append({"id":"endurance","sim_seconds":(physical_ticks-started)/60.,"wall_seconds":(Time.get_ticks_usec()-start_wall)*.000001,"failures":incidents,"pass":incidents==0})
 persist()
 quit()
