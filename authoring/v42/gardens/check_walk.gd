extends SceneTree
## Automated gamepad-equivalent W and steering along each branch of the production rain court.
var game:Node3D
var actor:CharacterBody3D
var district:Node
var report:Dictionary={"engine":Engine.get_version_info().string,"walks":[],"human_operated":false}
var save_path:String
const DAT := "res://authoring/v42/gardens/walk-routes.json"

func _initialize():call_deferred("run")

func key(down:bool):
	var event:=InputEventKey.new()
	event.keycode=KEY_W; event.physical_keycode=KEY_W; event.pressed=down
	Input.parse_input_event(event);Input.flush_buffered_events()

func pos3(p:Array)->Vector3:return Vector3(p[0],p[1],p[2])
func arr(p:Vector3)->Array:return [p.x,p.y,p.z]

func walk(points:Array,label:String)->Dictionary:
	var start:=pos3(points[0])
	actor.reset_motion_state();actor.global_position=start+Vector3.UP*.18
	actor.set_physics_process(true);actor.input_enabled=true
	for i in 18:await physics_frame
	var airborne:=0;var max_error:=0.;var max_tick_y:=0.;var distance:=0.
	var ticks:=0;var results:Array=[]
	var last:=actor.global_position
	key(true)
	for step in range(1,points.size()):
		var dest:=pos3(points[step])
		var okay:=false
		for frame in 170:
			var delta:=dest-actor.global_position
			if Vector2(delta.x,delta.z).length()<.18:okay=true;break
			actor.rotation.y=atan2(-delta.x,-delta.z)
			await physics_frame
			var current:=actor.global_position
			distance+=Vector2(current.x-last.x,current.z-last.z).length()
			max_tick_y=maxf(max_tick_y,absf(current.y-last.y));last=current
			if not actor.is_on_floor():airborne+=1
			ticks+=1
		max_error=maxf(max_error,absf(actor.global_position.y-dest.y))
		results.append(okay)
		if not okay:break
	key(false)
	var all_pass:bool=results.size()==points.size()-1 and results.all(func(x):return x) and airborne==0 and max_error<.16
	return {"id":label,"passed":all_pass,"points":points.size(),"reached":results.size(),"last_ok":results[-1],
		"final":arr(actor.global_position),"distance_m":distance,"physics_ticks":ticks,"not_grounded_ticks":airborne,
		"maximum_height_delta_per_tick_m":max_tick_y,"maximum_endpoint_height_error_m":max_error}

func run():
	save_path=OS.get_cmdline_user_args()[0]
	RenderingServer.set_render_loop_enabled(false)
	game=load("res://main.tscn").instantiate();root.add_child(game)
	while game.results.is_empty():await process_frame
	actor=game.player;actor.set_physics_process(false);actor.position=Vector3(73.25,.1,-343.3)
	var world:Node=game.get_node("V30_Runtime")
	await world.settle()
	for c in game.find_children("*","Node",true,false):
		if c.has_method("density_status"):district=c;break
	var t:=Time.get_ticks_msec()+45000
	var expected:Array=game.read_json("res://assets/v42/gardens/index.json")
	var found:=0
	while Time.get_ticks_msec()<t:
		found=0
		for row:Array in expected:
			if district.live.has(row[0]):found+=1
		if found==expected.size():break
		await process_frame
	report.mounted_cells=found;report.expected_cells=expected.size()
	var source:Dictionary=game.read_json(DAT)
	for pair:Array in [["main",false],["east",false],["main",true],["east",true]]:
		var path:Array=source[pair[0]].duplicate()
		if pair[1]:path.reverse()
		var row:=await walk(path,str(pair[0])+("-return" if pair[1] else "-out"))
		report.walks.append(row)
		print("GARDEN ",row)
	var space:=actor.get_world_3d().direct_space_state
	var seats:Array=[]
	for s:Dictionary in source.seats:
		var foot:=pos3(s.p)
		var q:=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.7,foot+Vector3.UP*.08,1,[actor.get_rid()])
		var hit:=space.intersect_ray(q)
		seats.append({"id":s.id,"support":str(hit.collider.get_path()) if hit else "",
			"seat_error_m":absf(hit.position.y-(foot.y+float(s.seat_height))) if hit else null})
	report.seats=seats
	report.passed=found==expected.size() and report.walks.all(func(x):return x.passed) and seats.all(func(s):return s.seat_error_m!=null and s.seat_error_m<.04)
	var f:=FileAccess.open(save_path,FileAccess.WRITE);f.store_string(JSON.stringify(report," "));f.close()
	game.queue_free();await process_frame;quit(0 if report.passed else 2)
