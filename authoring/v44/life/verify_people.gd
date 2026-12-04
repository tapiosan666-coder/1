extends SceneTree
## Runtime reconstruction plus a passing encounter on the shipping A1F floor.
const Timetable:=preload("res://assets/v44/life/timetable.gd")
var errors:Array=[]
var result:Dictionary={}
func _initialize()->void:run.call_deferred()
func vec(p:Vector3)->Array:return [p.x,p.y,p.z]
func schedule()->void:
	var table:=Timetable.new()
	table.load_rows(JSON.parse_string(FileAccess.get_file_as_string("res://assets/v44/life/tours.json")))
	var positions:=0;var max_speed:=0.;var departure_edges:=0;var longest_home_rest:=0.;var max_jump:=0.;var data:Dictionary={};var behaviors:Dictionary={}
	var codes:Dictionary={}
	for idx in table.routes.size():
		var row:Dictionary=table.prepared(idx)
		if not row.has("excursion"):continue
		var x:Dictionary=row.excursion;var cp:Array=row.crossing;var c:String=row.connector
		for edge:int in row.codes.size():
			var when:float=row.departures[edge]-row.phase_offset
			var before:Array=table.pose(row,when-.001);var after:Array=table.pose(row,when+.001)
			max_jump=maxf(max_jump,before[0].distance_to(after[0]));departure_edges+=1
			longest_home_rest=maxf(longest_home_rest,float(row.home_rests[edge]))
		var seen:=false;var chosen:int=row.codes.find(1)
		if chosen<0:errors.append("never chose "+c);continue
		var start:float=row.departures[chosen]-row.phase_offset;var step:=.20
		var cross:=[x.track[int(cp[0])],x.track[int(cp[1])]]
		var center:Vector3=table.point(x,(cross[0]+cross[1])*.5)
		var near_center:=INF;var prev:=Vector3.INF
		var peak:=0.;var y_range:=Vector2(INF,-INF)
		for it in ceili(float(x.duration)/step)+1:
			var t:float=minf(float(x.duration)-.0005,it*step)
			var val:Array=table.pose(row,start+t);var p:Vector3=val[0]
			if prev!=Vector3.INF:peak=maxf(peak,prev.distance_to(p)/step)
			prev=p;y_range.x=minf(y_range.x,p.y);y_range.y=maxf(y_range.y,p.y)
			near_center=minf(near_center,p.distance_to(center));positions+=1
			if val[2]==1 and near_center<.20:seen=true
		if not seen or peak>1.7 or row.mode=="stair" and y_range.y-y_range.x<5.0:errors.append(row.id)
		max_speed=maxf(max_speed,peak)
		data[c]=int(data.get(c,0))+1;behaviors[row.mode]=int(behaviors.get(row.mode,0))+1
		if not codes.has(c):codes[c]={"traveler":row.id,"origin_and_dest":x.stops,"midpoint":vec(center),"minimum_sample_distance_to_midpoint_m":near_center}
	if max_jump>.005:errors.append("outing boundary discontinuity")
	result["schedule"]={"departures_checked":departure_edges,"max_jump_at_outing_change_m":max_jump,"longest_home_rest_s":longest_home_rest,"total_existing_visitor_trips":table.routes.size(),"scheduled_transfer_visitors":behaviors,"links_in_timetable":data,"examples":codes,"poses_sampled":positions,"largest_step_speed_m_s":max_speed}
func passing_check(game,life)->void:
	var base:=Vector3(456.,0.,-2.1);var axis:=Vector3.BACK
	game.player.position=base+Vector3(2.4,.06,0);game.player.reset_physics_interpolation()
	await game.get_node("V30_Runtime").settle()
	for tick in 70:await physics_frame
	var space:PhysicsDirectSpaceState3D=game.get_world_3d().direct_space_state
	var ignore:Array[RID]=[game.player.get_rid()]
	var q:=PhysicsRayQueryParameters3D.create(base+Vector3.UP*.19,base-Vector3.UP*.2,1,ignore)
	var floor_ground:=space.intersect_ray(q)
	var passing:=preload("res://assets/v44/life/passing.gd").new()
	var walkers:Array[Dictionary]=[]
	for sign in [-1,1]:
		var p:Vector3=base+axis*2.15*float(sign)
		walkers.append({"base_pos":p,"ground_pos":p,"facing":-axis*float(sign),"last_clip":1,"id":str(sign),"offset":Vector3.ZERO,"passing_target":Vector3.ZERO,"wait_for_person":false})
	var min_spacing:=10.;var no_avoidance:=10.;var farthest:=0.;var trace:Array=[]
	for i in 320:
		if i%7==0:passing.update(walkers,base,space,ignore)
		for w:Dictionary in walkers:
			if not w.wait_for_person:w.base_pos+=w.facing*(1./60.)
			w.offset=w.offset.move_toward(w.passing_target,1.7/60.);w.ground_pos=w.base_pos+w.offset
		min_spacing=minf(min_spacing,walkers[0].ground_pos.distance_to(walkers[1].ground_pos))
		no_avoidance=minf(no_avoidance,absf(4.3-2.*float(i+1)/60.));farthest=maxf(farthest,walkers[0].offset.length())
		if i%20==0:trace.append([vec(walkers[0].ground_pos),vec(walkers[1].ground_pos)])
	result["passing_encounter"]={"case":"Controlled opposing trajectories at A-1F, within normal scene and collision world. Separate from actual timetable observations.","floor_probe":not floor_ground.is_empty(),"minimum_center_distance_no_steering_m":no_avoidance,"minimum_center_distance_m":min_spacing,"largest_side_step_m":farthest,"side_decisions":passing.sidesteps,"yield_decisions":passing.yielded,"trace":trace}
	if floor_ground.is_empty() or min_spacing<.56 or farthest<.15:errors.append("passing encounter")
func run()->void:
	schedule()
	var game=load("res://main.tscn").instantiate();root.add_child(game)
	var startup_deadline:=Time.get_ticks_msec()+180000
	while game.results.is_empty():
		if Time.get_ticks_msec()>startup_deadline:
			push_error("Production main scene did not reach its ready state");quit(3);return
		await process_frame
	var life=game.get_node("VisitorLifeV42")
	game.player.set_physics_process(false)
	while not life.trips_ready:await process_frame
	await passing_check(game,life)
	result["engine"]=Engine.get_version_info().string;result["errors"]=errors;result["human_playtest"]=false
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(result,"  "));f.close()
	print("CROWD44 ",result.schedule.scheduled_transfer_visitors," speed ",result.schedule.largest_step_speed_m_s," avoidance ",result.passing_encounter.minimum_center_distance_m," issues ",errors.size())
	quit(0 if errors.is_empty() else 2)
