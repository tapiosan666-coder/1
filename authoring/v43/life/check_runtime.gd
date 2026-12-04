extends SceneTree
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await process_frame
func run()->void:
	var game=load("res://main.tscn").instantiate();root.add_child(game)
	while game.results.is_empty():await process_frame
	var life=game.get_node("VisitorLifeV42");game.player.set_physics_process(false)
	var report:={"engine":Engine.get_version_info().string,"mode":"Automated production main scene / headless; rendered-buffer counts are submitted MultiMesh instances, not counted visible pixels. Script runtime is isolated per-manager CPU, not GPU FPS.","existing_cast":game.shoppers_v18.data.people.size(),"hunt":game.read_json("res://source/gameplay/identity-sites.json").records.size(),"sites":[],"errors":[]}
	while not life.trips_ready:await process_frame
	var coords:Array=[["A food checker",Vector3(445.99,.01,-6.5)],["A west second",Vector3(361.45,5.6,-45.2)],["B clock third",Vector3(18.9,10.96,8.4)],["B basement frontage",Vector3(-14.5,-5.27,24.)],["C rain court",Vector3(42.1,.88,-334.2)],["A roof",Vector3(347.2,16.48,-42.6)]]
	for idx in life.trips.routes.size():
		var d:Dictionary=life.trips.prepared(idx)
		if str(d.id).begins_with("trip/C-RF/"):
			coords.append(["C rooftop visitor",d.a+Vector3(0,.10,1.8)]);break
	for site:Array in coords:
		game.player.position=site[1];game.player.velocity=Vector3.ZERO
		await frames(58)
		var snapshots:Array=[];life.record_performance_poses=true
		var peak:=0;var peak_moving:=0;var peak_traveling:=0;var peak_near:=0
		var min_drawn:=52;var peak_shopping:=0;var peak_shared:=0;var peak_old:=0;var peak_targets:=0
		var usec:=PackedInt64Array()
		for block in 10:
			await frames(10)
			for f in 120:
				life.inspected_poses.clear();var start:=Time.get_ticks_usec();life._process(1./60.);usec.append(Time.get_ticks_usec()-start)
				if f%15!=0:continue
				var moving:=0;var roaming:=0
				for id:String in life.inspected_poses:
					if int(life.inspected_poses[id][1])!=1:continue
					moving+=1
					if id.begins_with("trip/"):roaming+=1
				peak=maxi(peak,life.drawn);min_drawn=mini(min_drawn,life.drawn);peak_near=maxi(peak_near,life.near_count)
				peak_moving=maxi(peak_moving,moving);peak_traveling=maxi(peak_traveling,roaming)
				peak_shopping=maxi(peak_shopping,life.drawable.filter(func(r):return r.role=="shopping_trip").size())
				var old:=0
				for actor in game.shoppers_v18.actors:
					if actor.is_visible_in_tree():old+=1
				var targets:=0
				if is_instance_valid(game.identity_game) and is_instance_valid(game.identity_game.crowd):
					for batch:MultiMesh in game.identity_game.crowd.batches:targets+=maxi(0,batch.visible_instance_count)
				peak_old=maxi(peak_old,old);peak_targets=maxi(peak_targets,targets)
				peak_shared=maxi(peak_shared,life.drawn+old+targets)
		life.record_performance_poses=false
		var before:Dictionary=life.snapshot()
		game.shoppers_v18.set_enabled(false,true);await frames(4);var off:int=life.drawn
		game.shoppers_v18.set_enabled(true,true);await frames(17)
		usec.sort();report.sites.append({"site":site[0],"ambient_drawn_min":min_drawn,"ambient_drawn_max":peak,"near_max":peak_near,"walking_max":peak_moving,"travelers_advancing_max":peak_traveling,"travelers_visible_max":peak_shopping,"authored43_drawn_max":peak_old,"search_drawn_max":peak_targets,"simultaneous_all_groups_max":peak_shared,"F12_off":off,"F12_restored":life.drawn,"exclusive_manager_p50_us":usec[usec.size()/2],"exclusive_manager_p95_us":usec[int(usec.size()*.95)],"snapshot":before})
		if peak==0 or peak>52 or off!=0 or life.drawn==0:report.errors.append(site[0])
		print("PEOPLE43 main ",site[0]," ",peak," ambient, up to ",peak_traveling," traveling")
	# Start a fresh hunt inside a temporary user-data directory, to make the
	# separate 5,000-target visible set measurable as well as its registry.
	game.identity_game.suppress_saves=true
	if game.identity_game.enter_run(true,674301):
		await frames(85)
		var target_peak:=0;var active_peak:=0;var ordinary_peak:=0;var roster_peak:=0
		for t in 42:
			await frames(2)
			var showing:=0
			for batch:MultiMesh in game.identity_game.crowd.batches:showing+=maxi(0,batch.visible_instance_count)
			var legacy:=0
			for actor in game.shoppers_v18.actors:
				if actor.is_visible_in_tree():legacy+=1
			target_peak=maxi(target_peak,showing);ordinary_peak=maxi(ordinary_peak,life.drawn);roster_peak=maxi(roster_peak,legacy)
			active_peak=maxi(active_peak,showing+life.drawn+legacy)
		report["hunt_started"]={"search_registry":game.identity_game.crowd.rows.size(),"max_drawn_targets":target_peak,"ambient_max":ordinary_peak,"retained_cast_max":roster_peak,"max_submitted_all_groups_same_frame":active_peak}
		if target_peak==0:report.errors.append("no targets after run start")
	else:report.errors.append("hunt start failed")
	var file:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"  "));file.close();quit(0 if report.errors.is_empty() else 2)
