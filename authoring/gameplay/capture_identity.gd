extends "res://authoring/gameplay/qa_identity.gd"
## Capture each plate from the actual playable mall, with the normal renderer.
func plate(label:String)->void:
 RenderingServer.set_render_loop_enabled(true)
 for i in 2:
  await process_frame
  await RenderingServer.frame_post_draw
 var shot:Image=root.get_texture().get_image()
 shot.save_jpg(output.path_join(label+".jpg"),.92)
 print("IDENTITY_PLATE ",label," ",shot.get_size())
 RenderingServer.set_render_loop_enabled(false)
func run()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
 DirAccess.make_dir_recursive_absolute(output)
 RenderingServer.set_render_loop_enabled(false)
 game=load("res://main.tscn").instantiate()
 root.add_child(game)
 while game.results.is_empty():await process_frame
 mode=game.identity_game
 mode.store=preload("res://gameplay_v39_save.gd").new(output.path_join("round"))
 mode.pending={}
 await key(KEY_J)
 await plate("01-journal")
 mode.journal.open("appearance")
 await plate("02-appearance")
 mode.enter_run(true,361)
 var area:Dictionary=mode.crowd.areas["A-1F"]
 for i in range(area.start,area.start+area.count):
  if mode.crowd.rows[i][6] != 1 and await frame_person(i):
   mode.crowd.near_ids=mode.crowd.seek_area(game.player.position,62.)
   mode.crowd.render_near(game.player.position)
   await plate("03-handheld")
   break
 var id:int=mode.run.true_id
 if await frame_person(id):
  mode.resolve(id,Rules.Source.HANDHELD)
  await plate("04-found")
 mode.leave_run()
 game.queue_free()
 await process_frame
 quit()
