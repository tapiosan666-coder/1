extends "res://authoring/v43/resort/check_walk.gd"
func _initialize():call_deferred("edges")
func edges():
	output=OS.get_cmdline_user_args()[0];RenderingServer.set_render_loop_enabled(false)
	game=load("res://main.tscn").instantiate();root.add_child(game)
	while game.results.is_empty():await process_frame
	actor=game.player;world=game.get_node("V30_Runtime");district=game.find_child("V37_Districts",true,false)
	var start:=Vector3(43.55,1.04,-325.18)
	var loaded:bool=await mount(start,"res://assets/v43/resort/ReedBelvedere.scn")
	var samples:=[]
	for dir:Vector3 in [Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
		actor.reset_motion_state();actor.position=start+Vector3.UP*.10;actor.set_physics_process(true);actor.input_enabled=true;actor.rotation.y=atan2(-dir.x,-dir.z)
		for i in 12:await physics_frame
		var air:=0;var rail:=false;key(true)
		for i in 150:
			await physics_frame
			if not actor.is_on_floor():air+=1
			for j in actor.get_slide_collision_count():
				var c:=actor.get_slide_collision(j)
				if "ReedBelvedere" in str(c.get_collider().get_path()) and absf(c.get_normal().y)<.18:rail=true
		key(false);samples.append({"direction":vec(dir),"foot":vec(actor.position),"struck_visible_rail":rail,"airborne_ticks":air,"passed":loaded and rail and air==0 and actor.position.y>=1.00})
	var f:=FileAccess.open(output,FileAccess.WRITE);f.store_string(JSON.stringify(samples," "));f.close();game.queue_free();await process_frame;quit()
