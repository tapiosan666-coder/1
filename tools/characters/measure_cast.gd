extends SceneTree
## Both revisions run this script with the same camera and isolated test profile.
var g
var out:=OS.get_environment("CAST_OUT")
func _initialize():
 RenderingServer.set_render_loop_enabled(false);run.call_deferred()
func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func run():
 g=load("res://main.tscn").instantiate();root.add_child(g);current_scene=g
 while not is_instance_valid(g.identity_game) or not g.identity_game.ready_game:await process_frame
 g.mall_presentation.finish_arrival()
 g.identity_game.suppress_saves=true
 g.identity_game.enter_run(true,29851)
 g.player.set_physics_process(false)
 var target:=Vector3(334.,0,-45.4)
 var ids:Array=g.identity_game.nearby(target,22.)
 ids.sort_custom(func(a,b):return g.identity_game.person_position(a).distance_squared_to(target)<g.identity_game.person_position(b).distance_squared_to(target))
 target=g.identity_game.person_position(ids[0])
 var eye:=target+Vector3(-1.4,1.65,-4.)
 g.apply_interactive_camera_pose({"eye":xyz(eye),"look":xyz(target+Vector3.UP),"fov":64})
 await g.get_node("V30_Runtime").settle()
 for n in 260:await physics_frame
 root.size=Vector2i(1920,1080)
 RenderingServer.set_render_loop_enabled(true)
 for n in 8:await process_frame
 var times: Array=[]
 var calls: Array=[]
 var triangles:Array=[]
 for n in 18:
  var t:=Time.get_ticks_usec();await process_frame
  times.append((Time.get_ticks_usec()-t)/1000.)
  calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
  triangles.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
 root.get_texture().get_image().save_jpg(out+"/hunt.jpg",.94)
 RenderingServer.set_render_loop_enabled(false)
 var evidence={"adapter":RenderingServer.get_video_adapter_name(),"viewport":str(root.size),"population":g.identity_game.crowd.rows.size(),"visible_shopper_records":g.shoppers_v18.actors.size(),"active_resident_records":g.shoppers_v18.rows_by_id.size(),"frame_ms":times,"draw_calls":calls,"primitives":triangles,"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"render_video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)}
 if "close_cast" in g.identity_game.crowd and g.identity_game.crowd.close_cast!=null:evidence["promoted_scan_targets"]=g.identity_game.crowd.close_cast.live.size()
 var file:=FileAccess.open(out+"/measurement.json",FileAccess.WRITE);file.store_string(JSON.stringify(evidence,"  "));file.close()
 g.queue_free();await process_frame;await process_frame;quit()
