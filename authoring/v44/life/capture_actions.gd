extends SceneTree
## Capture naturally scheduled actions in the active, normally streamed game
## world. Seek the timetable before a clip, then advance using fixed Godot ticks.
var game
var player
var life
var out:String
var clips:Array=[]
var issues:Array=[]
func _initialize()->void:
	RenderingServer.set_render_loop_enabled(false);run.call_deferred()
func vec(p:Vector3)->Array:return [p.x,p.y,p.z]
func look_at_point(p:Vector3)->void:
	var delta:Vector3=(p-player.camera.global_position).normalized()
	player.rotation.y=atan2(-delta.x,-delta.z);player.camera.rotation=Vector3(asin(clampf(delta.y,-1.,1.)),0,0)
	player.camera.force_update_transform()
func trip_test(prefix:String)->Dictionary:
	for i in life.trips.routes.size():
		var record:Dictionary=life.trips.prepared(i)
		if not str(record.get("connector","")).begins_with(prefix):continue
		var route:Dictionary=record.excursion;var cp:Array=record.crossing
		var a:float=route.track[cp[0]];var b:float=route.track[cp[1]]
		var dest:Vector3=life.trips.point(route,lerpf(a,b,.34 if record.mode=="stair" else .52))
		for sample in range(14000):
			var sec:=sample*.5
			var pose:Array=life.trips.pose(record,sec)
			if pose[2]!=1 or pose[0].distance_to(dest)>.60:continue
			var after:Array=life.trips.pose(record,sec+1.5)
			if pose[0].distance_to(after[0])<.9:continue
			return {"id":record.id,"spot":pose[0],"angle":pose[1],"time":sec-1.8,"path":record.connector,"actor":record}
	return {}
func shoot(name:String,test:Dictionary)->void:
	if test.is_empty():issues.append(name+" missing action");return
	var actor_id:String=test.id
	var spot:Vector3=test.spot;var angle:float=test.angle
	var forward:=Vector3(-sin(angle),0,-cos(angle));var right:=Vector3(-forward.z,0,forward.x)
	var distance:=1.95 if name=="counter" else 3.2
	var cam_spot:Vector3=spot+forward*distance+right*(.25 if name=="counter" else 1.25)
	if name=="stair":
		cam_spot=spot+right*.52+forward*3.5;cam_spot.y=spot.y+1.55
	var height:=1.53 if name=="counter" else 1.63
	player.position=cam_spot;player.camera.position=Vector3.UP*height;player.camera.fov=45. if name=="counter" else 60.
	player.reset_physics_interpolation();look_at_point(spot+Vector3.UP*(1.28 if name=="counter" else 1.03))
	await game.get_node("V30_Runtime").settle()
	for f in 155:await process_frame
	if name=="counter":
		var staff:Dictionary={}
		for d:Dictionary in life.selected:
			if d.id==actor_id:staff=d;break
		if staff.is_empty():issues.append("counter outside selected set");return
		var speed:float=staff.travel;var dwell:float=staff.duration
		var cycle:float=2.*speed+.67*4.+dwell+2.4+float(staff.seed%47)*.1
		test.time=fposmod(speed+.67+1.0-float(staff.seed%4639)*.019,cycle)
	life.held.erase(actor_id);life.clock=test.time
	life.last_anchor=Vector3.INF;life.last_scan=-3.;life.last_passing=test.time-.3
	game.shoppers_v18.frozen=true
	# Allow all near variants to finish asynchronous residency before recording.
	for i in 140:await process_frame
	game.shoppers_v18.frozen=false
	var shots:Array=[];var states:Array=[];var positions:Array=[]
	root.disable_3d=false
	var sample_clock:float=life.clock
	for k in 33:
		for j in 3:await process_frame
		var present:Dictionary={}
		for d:Dictionary in life.drawable:
			if d.id==actor_id:present=d;break
		if present.is_empty():issues.append(name+" lost visitor at frame "+str(k));break
		var p:Vector3=present.ground_pos
		var focus:Vector3=p+Vector3.UP*(1.30 if name=="counter" else 1.04)
		look_at_point(focus)
		RenderingServer.force_draw(true)
		var image:=root.get_texture().get_image()
		var path:=name+"-%03d.jpg"%k
		if image.get_width()>1080:image.resize(960,540,Image.INTERPOLATE_LANCZOS)
		image.save_jpg(out+"/"+path,.92);shots.append(path);positions.append(vec(p));states.append([present.last_clip,present.render_lod])
	root.disable_3d=true
	clips.append({"clip":name,"visitor":actor_id,"path":test.get("path","A1F-001/counter"),"camera":vec(player.camera.global_position),"fov":player.camera.fov,"simulation_start":sample_clock,"simulation_end":life.clock,"positions":positions,"states":states,"files":shots})
	print("V44 NPC CLIP ",name," ",shots.size()," ",states[0] if states.size() else "")
func run()->void:
	out=OS.get_cmdline_user_args()[0];DirAccess.make_dir_recursive_absolute(out)
	game=load("res://main.tscn").instantiate();root.add_child(game)
	while game.results.is_empty():await process_frame
	player=game.player;player.set_physics_process(false);player.reset_motion_state()
	root.size=Vector2i(960,540)
	life=game.get_node("VisitorLifeV42")
	while not life.trips_ready:await process_frame
	var day=game.get_node_or_null("MallDayV42")
	if day:day.forced_time={"year":2026,"month":12,"day":4,"hour":13,"minute":25,"second":0};day.update_time()
	var staff:Dictionary={}
	for r:Dictionary in life.sector(Vector2i(13,-1)):
		if r.id=="A1F-001/counter":staff=r
	if not staff.is_empty():await shoot("counter",{"id":staff.id,"angle":staff.yaw,"spot":staff.b})
	await shoot("stair",trip_test("A-A-KW-STAIR-0-UP"))
	await shoot("bridge",trip_test("BC-1-THROUGH"))
	var f:=FileAccess.open(out+"/trace.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"renderer":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"methods":"Production main.tscn, timetable phase selected automatically, stationary inspection camera. Actual submitted visitor IDs/poses. Simulated clock; off-screen renders are not a performance benchmark or human walking.","clips":clips,"problems":issues},"  "));f.close();quit(0 if issues.is_empty() else 2)
