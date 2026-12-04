extends SceneTree
## Let ordinary residents trigger the existing two sliding leaf banks. Observer
## stands outside detector range. No force_open or relocation of any visitor.
var game
var life
var issues:Array=[]
func _initialize():run.call_deferred()
func vec(p:Vector3)->Array:return [p.x,p.y,p.z]
func run():
	game=load("res://main.tscn").instantiate();root.add_child(game)
	var startup_deadline:=Time.get_ticks_msec()+180000
	while game.results.is_empty():
		if Time.get_ticks_msec()>startup_deadline:
			push_error("Production main scene did not reach its ready state");quit(3);return
		await process_frame
	game.player.set_physics_process(false);life=game.get_node("VisitorLifeV42")
	while not life.trips_ready:await process_frame
	var results:Array=[]
	var solids:=CapsuleShape3D.new();solids.radius=.30;solids.height=1.70
	for wing:String in ["A","B"]:
		var row:Dictionary={}
		for i in life.trips.routes.size():
			var d:Dictionary=life.trips.prepared(i)
			if d.get("connector","")==wing+"-ENTRANCE-01":row=d;break
		if row.is_empty():issues.append(wing+" no travelers");continue
		var x:Dictionary=row.excursion
		var end:Vector3=x.points[-1];var inside:Vector3=x.points[row.crossing[0]]
		var dir:Vector3=(inside-end).normalized();var right:=Vector3(-dir.z,0.,dir.x)
		var center:Vector3=end.lerp(inside,.5)
		game.player.position=center+right*7.5
		game.player.reset_physics_interpolation()
		await game.get_node("V30_Runtime").settle()
		for t in 60:await physics_frame
		var doors:Array=[]
		for node in game.find_children("*","Node3D",true,false):
			if not node.get_script() or not str(node.get_script().resource_path).ends_with("automatic_door_v26.gd"):continue
			if node.global_position.distance_to(center)<8.:doors.append(node)
		if doors.size()!=2:issues.append(wing+" found %s doors"%doors.size());continue
		var seeking:=-1.
		for n in 24000:
			var t:=float(n)*.25
			var pose:Array=life.trips.pose(row,t);var next:Array=life.trips.pose(row,t+.7)
			if pose[2]==1 and pose[0].distance_to(inside)<.4 and dir.dot(next[0]-pose[0])<-.28:seeking=t-1.35;break
		if seeking<0:issues.append(wing+" no outgoing crossing");continue
		life.clock=seeking;life.last_scan=-1.;life.last_passing=seeking-.20;life.last_anchor=Vector3.INF;life.held.erase(row.id)
		var minimum:=[1.,1.];var crossings:=[0,0];var nearest:=[INF,INF]
		var floor_samples:=0;var floorless:=0;var overlapping_leaf:=0;var active_senses:=[0,0];var submitted:=0
		var before:Vector3=inside;var after:Vector3=inside;var sampled:=0
		var space:PhysicsDirectSpaceState3D=game.get_world_3d().direct_space_state
		var q:=PhysicsShapeQueryParameters3D.new();q.shape=solids;q.collision_mask=1;q.exclude=[game.player.get_rid()]
		for tick in 900:
			await physics_frame
			if not row.has("ground_pos") or not life.view_ids.has(row.id):continue
			var p:Vector3=row.ground_pos
			if tick%4!=0:continue
			submitted+=1
			for j in doors.size():
				var door=doors[j];var relative:Vector3=door.to_local(p)
				if absf(relative.x)>.7 or absf(relative.y)>1.:continue
				var dz:=absf(relative.z);nearest[j]=minf(nearest[j],dz)
				if dz<3.0 and life.sensed_at(door,door.trigger_radius):active_senses[j]+=1
				if dz>.38:continue
				minimum[j]=minf(minimum[j],door.progress);crossings[j]+=1
				q.transform.origin=p+Vector3.UP*.9
				for h in space.intersect_shape(q,12):
					if h.collider in door.leaves:overlapping_leaf+=1
			if p.distance_to(center)<5.3:
				var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.25,p-Vector3.UP*.25,1,[game.player.get_rid()])
				if space.intersect_ray(ray).is_empty():floorless+=1
				floor_samples+=1
			if sampled==0:before=p
			after=p;sampled+=1
		results.append({"wing":wing,"visitor":row.id,"camera":vec(game.player.position),"door_centers":[vec(doors[0].global_position),vec(doors[1].global_position)],"samples_at_leaves":crossings,"min_open_at_leaves":minimum,"nearest_m":nearest,"active_visitors_detected":active_senses,"visible_samples":submitted,"capsule_leaf_contacts":overlapping_leaf,"floor_samples":floor_samples,"unsupported":floorless,"track_start":vec(before),"track_end":vec(after)})
		if mini(crossings[0],crossings[1])==0 or minf(minimum[0],minimum[1])<.88 or floorless>0 or overlapping_leaf>0:issues.append(wing+" physical crossing")
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"entrances":results,"issues":issues,"setup":"Standard main scene, observer beyond door sensors, resident clock aligned to an outing, Jolt tests at active leaves, fixed 60 ticks. No human interaction."},"  "));f.close()
	print("ENTRANCE44 ",issues,results.size());quit(0 if issues.is_empty() else 2)
