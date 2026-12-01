extends "res://authoring/gameplay/qa_identity.gd"
var stream
func arrived()->bool:
 var until:=Time.get_ticks_msec()+180000
 while stream.is_traveling() and Time.get_ticks_msec()<until:await process_frame
 for i in 4:await physics_frame
 return not stream.is_traveling() and game.player.input_enabled
func click_journal(prefix:String)->bool:
 var target_button:Button=null
 for item:Button in mode.journal.content.find_children("*","Button",true,false):
  if item.text.begins_with(prefix) and item.is_visible_in_tree() and not item.disabled:
   target_button=item;break
 if not target_button:return false
 var parent:=target_button.get_parent()
 while parent:
  if parent is ScrollContainer:parent.ensure_control_visible(target_button);break
  parent=parent.get_parent()
 for i in 2:await process_frame
 var point:=target_button.get_global_rect().get_center()
 var m:=InputEventMouseMotion.new();m.position=point;m.global_position=point
 root.push_input(m,true)
 var b:=InputEventMouseButton.new();b.position=point;b.global_position=point;b.button_index=MOUSE_BUTTON_LEFT;b.pressed=true;root.push_input(b,true)
 b=b.duplicate();b.pressed=false;root.push_input(b,true)
 return true
func journal_jump(prefix:String)->bool:
 await key(KEY_J)
 if game.ui.overlay!="identity":return false
 if not await click_journal("館内移動"):return false
 await process_frame
 if mode.journal.page!="travel":return false
 return await click_journal(prefix)
func finish()->void:
 var success:=true
 for r in checks:success=success and r["pass"]
 var f:=FileAccess.open(output.path_join("journal-travel.json"),FileAccess.WRITE)
 f.store_string(JSON.stringify({"pass":success,"actual_human":false,"scenario":"Godot 4.6.3 main.tscn; actual journal Button mouse dispatch, keyboard Escape/Enter, signed save generations, v40 asynchronous cell load and floor handover. Fixture discovery uses a real site visit; AP funded by actual decoy resolutions.", "checks":checks}," "));f.close()
 game.queue_free();await process_frame;quit(0 if success else 1)
func run()->void:
 output=OS.get_cmdline_user_args()[0];DirAccess.make_dir_recursive_absolute(output)
 RenderingServer.set_render_loop_enabled(false);game=load("res://main.tscn").instantiate();root.add_child(game)
 while game.results.is_empty():await process_frame
 stream=game.get_node("V30_Runtime");mode=game.identity_game
 mode.store=preload("res://gameplay_v39_save.gd").new(output.path_join("round"));mode.pending={}
 await key(KEY_J);await key(KEY_ENTER)
 check("normal J -> Enter starts identity hunt",mode.active)
 if not mode.active:await finish();return
 var true_id:int=mode.run.true_id
 var fake:=0 if true_id!=0 else 1
 var id:=0
 while mode.run.cleared<11:
  if id!=true_id:mode.resolve(id,Rules.Source.SPECIAL)
  id+=1
 mode.unlock("travel")
 var earned:int=mode.run.ap
 var dest:=Vector3.ZERO
 var a_point:=Vector3.ZERO
 var marker:=""
 for way in mode.layout.destinations:
  if way.wing=="B" and way.floor=="1F":
   dest=game.v3(way.p);marker="B館 1F　"+str(way.store)
  if way.wing=="A" and way.floor=="1F":a_point=game.v3(way.p)
 var staged:bool=mode.request_player_location(dest,.45,.1,"検査・B館訪問")
 await arrived();mode.visit()
 check("physical B-1F site visit records and enables the journal store",staged and mode.run.can_travel("B-1F") and game.player.position.distance_to(dest)<.15,{"location":str(game.player.position),"station":str(dest)})
 if not mode.run.can_travel("B-1F"):await finish();return
 mode.request_player_location(a_point,1.13,-.19,"検査・A館訪問")
 await arrived();mode.visit()
 var source:Vector3=game.player.position
 var started:bool=await journal_jump(marker)
 check("clicking the discovery's journal button starts asynchronous handover",started and stream.is_traveling() and not game.player.input_enabled)
 await key(KEY_ESCAPE);await arrived()
 check("Esc leaves source, controls, facing and discoveries intact",game.player.position.distance_to(source)<.08 and absf(angle_difference(game.player.rotation.y,1.13))<.003 and absf(game.player.camera.rotation.x+.19)<.003 and game.player.input_enabled and mode.run.true_id==true_id and mode.run.eliminated[fake],{"source_drift_m":game.player.position.distance_to(source)})
 started=await journal_jump(marker)
 var normal:bool=await arrived()
 var yaw_error:=absf(angle_difference(game.player.rotation.y,1.13))
 check("second journal click completes on the physical B-1F store floor",started and normal and game.player.position.distance_to(dest)<.12 and not stream.checked_floor(dest).is_empty() and yaw_error<.003 and absf(game.player.camera.rotation.x)<.003,{"landed":str(game.player.position),"floor_target":str(dest),"yaw_error":yaw_error})
 game.player.rotation.y=-1.207;game.player.camera.rotation.x=.249
 for i in 6:await physics_frame
 mode.save_progress()
 await key(KEY_J);var leave:bool=await click_journal("保存して自由散策へ")
 await process_frame
 var disk:Dictionary=mode.store.latest()
 var place:Array=disk.get("place",[])
 check("actual save-and-leave button retains signed generation and camera",leave and not mode.active and place.size()==5 and absf(place[3]+1.207)<.002 and absf(place[4]-.249)<.002)
 if place.size()!=5:await finish();return
 await key(KEY_F1);await arrived()
 var free_origin:Vector3=game.player.position
 await key(KEY_J);await key(KEY_ENTER)
 var resuming:bool=stream.is_traveling()
 normal=await arrived()
 var saved:=Vector3(place[0],place[1],place[2])
 var delta_m:float=game.player.position.distance_to(saved)
 var delta_yaw:=absf(angle_difference(game.player.rotation.y,place[3]));var delta_pitch:=absf(game.player.camera.rotation.x-place[4])
 check("J -> Resume reconstructs saved position and yaw/pitch after asynchronous handover",resuming and normal and free_origin.distance_to(saved)>10. and delta_m<.08 and delta_yaw<.002 and delta_pitch<.002,{"free_origin":str(free_origin),"saved":str(saved),"arrival":str(game.player.position),"delta_m":delta_m,"yaw_error_rad":delta_yaw,"pitch_error_rad":delta_pitch})
 check("identity and progress survive journal cancel, transfer, free roam and resume",mode.run.true_id==true_id and mode.run.eliminated[fake] and mode.run.cleared==11 and mode.run.ap==earned and mode.run.can_travel("B-1F"),{"true_id":true_id,"eliminated":mode.run.cleared,"ap":mode.run.ap})
 await key(KEY_J);await click_journal("保存して自由散策へ");await process_frame
 await key(KEY_F1);await arrived()
 free_origin=game.player.position
 var free_yaw:float=game.player.rotation.y;var free_pitch:float=game.player.camera.rotation.x
 await key(KEY_J);await key(KEY_ENTER)
 var interrupted_resume:bool=stream.is_traveling()
 await key(KEY_ESCAPE);await arrived()
 check("Escape during signed-save restore preserves the free-roam source and controls",interrupted_resume and game.player.position.distance_to(free_origin)<.08 and absf(angle_difference(game.player.rotation.y,free_yaw))<.002 and absf(game.player.camera.rotation.x-free_pitch)<.002 and mode.run.true_id==true_id and mode.run.cleared==11 and mode.run.ap==earned,{"drift_m":game.player.position.distance_to(free_origin),"ap":mode.run.ap})
 await finish()
