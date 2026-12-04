extends SceneTree
## Actual participants in the roof cafe. Keep their normal deterministic
## outing clocks, work positions, bodies, clip choices and F12 controls.
func _initialize()->void:run.call_deferred()
func run()->void:
	var game=load("res://main.tscn").instantiate();root.add_child(game)
	var startup_deadline:=Time.get_ticks_msec()+180000
	while game.results.is_empty():
		if Time.get_ticks_msec()>startup_deadline:
			push_error("Production main scene did not reach its ready state");quit(3);return
		await process_frame
	game.player.set_physics_process(false);game.player.position=Vector3(-46.5,16.42,-177.1)
	var life=game.get_node("VisitorLifeV42")
	var district=game.get_node("V30_Runtime")
	await district.settle()
	while not life.trips_ready:await process_frame
	for n in 80:await process_frame
	var observed:Dictionary={};var contact_seconds:=0.;var facing_samples:=0;var min_facing:=1.
	var pair_eligible:=0;var diner_clock_samples:=0;var poses:Dictionary={}
	var floor_checks:=0;var invalid_floor:=0
	var space:PhysicsDirectSpaceState3D=game.get_world_3d().direct_space_state
	var excluded:Array[RID]=[game.player.get_rid()]
	for block in 360:
		for n in 6:await physics_frame
		var counter:Dictionary={};var order:Dictionary={}
		for r:Dictionary in life.drawable:
			if not str(r.id).begins_with("C_RF_209-"):continue
			if not r.has("ground_pos"):continue
			observed[r.id]={"role":r.role,"wardrobe":r.model,"station":str(r.get("station",""))}
			var pos:Vector3=r.ground_pos
			if r.role=="serve":counter=r
			elif r.role=="order":order=r
			elif r.role=="eat" and r.last_clip==12:diner_clock_samples+=1
			if not poses.has(r.id):poses[r.id]={}
			poses[r.id][r.last_clip]=int(poses[r.id].get(r.last_clip,0))+1
			if block%10!=0 or r.role=="eat":continue
			var floor_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.21,pos-Vector3.UP*.25,1,excluded))
			floor_checks+=1
			if floor_hit.is_empty():invalid_floor+=1
		if counter.is_empty() or order.is_empty():continue
		if counter.last_clip==9 and order.last_clip==11:pair_eligible+=1
		if counter.get("exchange_open",false) and order.get("exchange_open",false):
			contact_seconds+=.1
			if counter.get("engagement",0.)>.95 and order.get("engagement",0.)>.95:
				var dir:Vector3=(order.ground_pos-counter.ground_pos).normalized()
				min_facing=minf(min_facing,minf(dir.dot(counter.facing),-dir.dot(order.facing)))
				facing_samples+=1
	var errors:Array=[]
	if observed.size()<4 or diner_clock_samples<1 or facing_samples<1 or min_facing<.88 or invalid_floor!=0:errors.append("roof cafe")
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"venue":"C roof cafe C_RF_209","mode":"36 s normal simulated physics, production main.tscn, named participants only; no human playtest.","observed":observed,"clip_samples":poses,"eligible_counter_samples":pair_eligible,"paired_seconds":contact_seconds,"aligned_samples":facing_samples,"min_direction_dot_while_engaged":min_facing,"dining_pose_samples":diner_clock_samples,"standing_floor_queries":floor_checks,"unsupported":invalid_floor,"errors":errors},"  "));f.close()
	print("V44 ROOF CAFE ",contact_seconds," s paired, ",facing_samples," alignment samples, ",errors)
	quit(0 if errors.is_empty() else 2)
