extends SceneTree
func _initialize()->void:
 call_deferred("run")
func press(code:int,shift:bool=false)->void:
 var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.shift_pressed=shift;event.pressed=true
 Input.parse_input_event(event);await process_frame
 event=event.duplicate();event.pressed=false;Input.parse_input_event(event);await process_frame
func run()->void:
 var game=load("res://main.tscn").instantiate()
 root.add_child(game)
 while game.results.is_empty():await process_frame
 var monitor=game.performance_v40
 var before=game.player.is_physics_processing()
 await press(KEY_F9)
 var opened:bool=is_instance_valid(monitor.window) and monitor.window.visible and game.ui.overlay.is_empty()
 var kept:bool=before and game.player.is_physics_processing()
 await press(KEY_F9)
 var closed:bool=is_instance_valid(monitor.window) and not monitor.window.visible
 var f:String=monitor.log_path
 for i in 15:await process_frame
 game.queue_free()
 for i in 4:await process_frame
 var rows:Array=[]
 var file:=FileAccess.open(f,FileAccess.READ)
 if file:
  while not file.eof_reached():
   var line:=file.get_line()
   if not line.is_empty():rows.append(JSON.parse_string(line))
 var intervals:=0;var launched:=false;var ended:=false;var mem:=false
 for row:Dictionary in rows:
  intervals+=row.get("frame_intervals_us",[]).size()
  if row.get("type")=="session":launched=true
  if row.get("type")=="exit":ended=true
  if row.get("rss_kib",-1)>0:mem=true
 var ok:=opened and kept and closed and launched and ended and intervals>10 and mem
 print("V40_METRICS ",JSON.stringify({"pass":ok,"opened":opened,"closed":closed,"motion":kept,"intervals":intervals,"records":rows.size(),"rss_kib_seen":mem}))
 quit(0 if ok else 1)
