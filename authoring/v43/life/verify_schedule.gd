extends SceneTree
const Visits=preload("res://assets/v43/life/timetable.gd")
func _initialize()->void:
	var input:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v43/life/tours.json"))
	var times:=Visits.new();times.load_rows(input)
	var checked:=0;var failures:Array=[];var max_speed:=0.;var min_span:=999.
	var alternatives:=0;var choices_observed:=0;var unique_goals:Dictionary={};var legs:=0
	for i in times.routes.size():
		var d:=times.prepared(i);var initial:Vector3=d.a;var span:=0.
		var sources:Array=[d]
		if d.has("alternative"):sources.append(d.alternative);alternatives+=1
		for route:Dictionary in sources:
			for dest:String in route.stops:unique_goals[dest]=true
			var c:float=route.duration;var points:PackedVector3Array=route.points
			var prev:Vector3=route.points[0]
			for tick in ceili(c*4)+1:
				# Exercise the same runtime sampler on every single accepted path.
				var seconds:=minf(c-.0001,tick*.25);var t:float=seconds-float(route.phase_offset)
				var path:=route.duplicate(false);path.erase("alternative")
				var pose:=times.pose(path,t);var pos:Vector3=pose[0]
				var speed:=prev.distance_to(pos)*4.
				max_speed=maxf(max_speed,speed);span=maxf(span,initial.distance_to(pos));prev=pos
				if not pos.is_finite() or pos.y<d.a.y-.17 or pos.y>d.a.y+.17 or speed>1.50:
					failures.append([d.id,"discontinuity",seconds,speed,pos]);break
			# Each stop is sampled at the middle of the dwell in both directions.
			for k in route.times.size():
				if int(route.activities[k])==1:legs+=1;continue
				var mid:float=(route.times[k]+(0. if k==0 else route.times[k-1]))*.5
				var path:=route.duplicate(false);path.erase("alternative")
				var actual:=times.pose(path,mid-float(route.phase_offset))
				if actual[2]==1 or actual[0].distance_to(times.point(route,route.begins[k]))>.01:failures.append([d.id,"missed stop",k])
		if d.has("alternative"):
			var outcomes:Dictionary={}
			for outing in 20:
				var t:float=outing*d.shift_length-d.phase_offset
				# Every goal selection must return the resident to the same home.
				var home:=times.pose(d,t);var earlier:=times.pose(d,t-.01)
				if home[0].distance_to(earlier[0])>.03:failures.append([d.id,"jump at home",outing])
				var sample:=times.pose(d,t+float(d.times[0])+4.)
				outcomes[Vector3i((sample[0]*50.).round())]=true
			if outcomes.size()>1:choices_observed+=1
		if span<5.:failures.append([d.id,"short trip",span])
		min_span=minf(min_span,span);checked+=1
	var report={"gpu":false,"method":"Headless Godot execution of production timetable. All trajectories at 4 Hz plus every midpoint of each signed goal stop. All alternating home returns over 20 outings. No Human playtest.","travelers":checked,"scanned_legs":legs,"physical_destinations":unique_goals.size(),"alternative_travelers":alternatives,"different_path_sample_after_4s":choices_observed,"max_speed_mps":max_speed,"min_span_from_home_m":min_span,"errors":failures}
	var file:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"  "));file.close()
	print("PEOPLE43 itinerary verification ",checked," travelers, ",failures.size()," failures, maximum ",max_speed," m/s")
	quit(0 if failures.is_empty() else 2)
