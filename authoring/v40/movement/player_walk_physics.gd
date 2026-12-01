extends SceneTree
## Exercise the shipped CharacterBody with real Godot collision shapes and keyboard events.
## godot --headless --fixed-fps 60 --script res://authoring/v40/movement/player_walk_physics.gd -- --hz=60 --schedule=60 --require-walk-fix
## Use --out=/absolute/path/result.json to save the readings; --schedule labels the chosen engine --fixed-fps.

var player:CharacterBody3D
var report:Dictionary={}
var output:String
var render_schedule:=60
var require_candidate:=false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--require-walk-fix":require_candidate=true
		if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
		if arg.begins_with("--schedule="):render_schedule=int(arg.trim_prefix("--schedule="))
		if arg.begins_with("--hz="):Engine.physics_ticks_per_second=int(arg.trim_prefix("--hz="))
	call_deferred("run")

func block(center:Vector3, dimensions:Vector3, angle:float=0.0) -> void:
	var body:=StaticBody3D.new()
	var cs:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=dimensions
	cs.shape=box
	body.add_child(cs)
	body.position=center
	body.rotation.x=angle
	root.add_child(body)

func key(code:Key, pressed:bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func ticks(n:int) -> void:
	for i in n:await physics_frame

func place(at:Vector3) -> void:
	player.reset_motion_state()
	player.rotation=Vector3.ZERO
	player.position=at+Vector3.UP*.025
	player.reset_physics_interpolation()
	await ticks(maxi(16,Engine.physics_ticks_per_second/2))

func run() -> void:
	var hz:=Engine.physics_ticks_per_second
	var group:=Node3D.new();root.add_child(group)
	block(Vector3(0,-.5,0),Vector3(120,1,160))
	player=load("res://player.gd").new()
	group.add_child(player)
	await place(Vector3(0,0,20))
	key(KEY_W,true)
	await ticks(hz)
	var start:=player.position
	await ticks(hz)
	report.walk_mps=start.distance_to(player.position)
	var stopped:=player.position
	key(KEY_W,false);await ticks(hz)
	report.coast_after_release_m=player.position.distance_to(stopped)
	await place(Vector3(0,0,20))
	key(KEY_W,true);key(KEY_D,true);await ticks(hz);start=player.position;await ticks(hz)
	report.diagonal_speed_mps=start.distance_to(player.position)
	key(KEY_D,false);key(KEY_SHIFT,true);await ticks(hz);start=player.position;await ticks(hz)
	report.sprint_mps=start.distance_to(player.position)
	key(KEY_SHIFT,false);key(KEY_W,false)
	await place(Vector3(0,0,20))
	key(KEY_W,true);await ticks(hz);var turn:=player.position
	player.rotation.y=PI*.5
	await ticks(hz)
	report.right_angle_old_heading_drift_m=turn.z-player.position.z
	key(KEY_W,false)
	var rows:Array=[]
	for i in 3:
		var rise:float=[.03,.11,.17][i]
		var x:=float(12+8*i)
		block(Vector3(x,rise*.5,0),Vector3(4,rise,4))
		await place(Vector3(x,0,4.0))
		key(KEY_W,true)
		var py:=player.position.y
		var ey:=float(player.camera.global_position.y)
		var max_body_tick:=0.0;var max_eye_tick:=0.0;var max_body_down:=0.0;var max_eye_down:=0.0
		var lowest:=INF;var highest:=-INF;var steps:=0;var airborne:=0
		while player.position.z>0.1 and steps<hz*5:
			await physics_frame
			steps+=1
			highest=maxf(highest,player.position.y);lowest=minf(lowest,player.position.y)
			if not player.is_on_floor():airborne+=1
			max_body_tick=maxf(max_body_tick,player.position.y-py)
			max_body_down=minf(max_body_down,player.position.y-py)
			max_eye_tick=maxf(max_eye_tick,player.camera.global_position.y-ey)
			max_eye_down=minf(max_eye_down,player.camera.global_position.y-ey)
			py=player.position.y;ey=player.camera.global_position.y
		key(KEY_W,false);await ticks(hz/2)
		rows.append({"curb_m":rise,"crossed":player.position.z<.2,"max_body_rise_per_tick_m":max_body_tick,"max_eye_rise_per_tick_m":max_eye_tick,"max_body_drop_per_tick_m":max_body_down,"max_eye_drop_per_tick_m":max_eye_down,"airborne_ticks":airborne,"final_height":player.position.y,"eye_rest_height_m":player.camera.global_position.y-player.position.y,"peak_above_curbs_m":highest-rise})
	report.thresholds=rows
	var blocked:Array=[]
	for obstacle in ["high_wall","low_ceiling"]:
		var x:=40. if obstacle=="high_wall" else 48.
		var rise:=1.3 if obstacle=="high_wall" else .17
		block(Vector3(x,rise*.5,0),Vector3(4,rise,4))
		if obstacle=="low_ceiling":block(Vector3(x,2.04,.12),Vector3(4,.34,4.5))
		await place(Vector3(x,0,4.))
		key(KEY_W,true);await ticks(hz*3);key(KEY_W,false)
		blocked.append({"case":obstacle,"stopped_outside":player.position.z>1.70,"stopped_z":player.position.z})
	report.blocked=blocked
	await place(Vector3(0,0,15));key(KEY_W,true);key(KEY_SHIFT,true)
	player.hunt_sprint_scale=1.25;player.hunt_cart_scale=.8;await ticks(hz)
	start=player.position;await ticks(hz);report.boosted_cart_sprint_mps=start.distance_to(player.position)
	player.hunt_cart_scale=1.
	await ticks(hz);start=player.position;await ticks(hz)
	report.boosted_sprint_without_cart_mps=start.distance_to(player.position)
	player.hunt_sprint_scale=1.;player.hunt_cart_scale=1.
	await ticks(hz)
	key(KEY_SHIFT,false);key(KEY_W,false);start=player.position;await ticks(hz)
	report.sprint_coast_after_release_m=start.distance_to(player.position)
	player.hunt_cart_scale=1.;player.hunt_sprint_scale=1.;key(KEY_W,false);key(KEY_SHIFT,false)
	var p:=player.global_position;player.input_enabled=false;key(KEY_W,true);await ticks(hz)
	report.paused_horizontal_m=Vector2(p.x-player.position.x,p.z-player.position.z).length()
	player.input_enabled=true;key(KEY_W,false)
	await place(Vector3(0,0,10))
	var min_idle:=INF
	var max_idle:=-INF
	var idle_unsupported:=0
	for i in hz:
		await physics_frame
		min_idle=minf(min_idle,player.camera.global_position.y)
		max_idle=maxf(max_idle,player.camera.global_position.y)
		if not player.is_on_floor():idle_unsupported+=1
	report.idle_eye_peak_to_peak_m=max_idle-min_idle
	report.idle_unsupported_ticks=idle_unsupported
	player.hunt_jump_enabled=true;player.hunt_air_jump=true;key(KEY_SPACE,true)
	await ticks(2);var rise_first:=player.position.y
	key(KEY_SPACE,false);key(KEY_SPACE,true);await ticks(2);key(KEY_SPACE,false)
	report.air_jump_consumed=player.used_air_jump and player.velocity.y>5.0 and player.position.y>rise_first
	await ticks(hz*2)
	report.grounded_after_jump=player.is_on_floor()
	player.hunt_jump_enabled=false
	report.physics_hz=hz;report.simulated_render_schedule_hz=render_schedule
	var okay:=absf(float(report.walk_mps)-1.8)<.01 and absf(float(report.sprint_mps)-7.)<.01
	okay=okay and absf(float(report.walk_mps)-float(report.diagonal_speed_mps))<.01
	okay=okay and float(report.coast_after_release_m)<.13 and float(report.right_angle_old_heading_drift_m)<.24
	for row:Dictionary in rows:okay=okay and row.crossed and row.airborne_ticks==0
	for row:Dictionary in blocked:okay=okay and row.stopped_outside
	okay=okay and absf(float(report.boosted_sprint_without_cart_mps)-8.75)<.01
	okay=okay and report.idle_eye_peak_to_peak_m<.002 and report.idle_unsupported_ticks==0
	okay=okay and report.paused_horizontal_m<.001 and report.air_jump_consumed and report.grounded_after_jump
	report.meets_revised_controls=okay
	if output.is_empty():
		print(JSON.stringify(report))
	else:
		var f:=FileAccess.open(output,FileAccess.WRITE)
		if f==null:push_error("Cannot write "+output);quit(2);return
		f.store_string(JSON.stringify(report,"  "));f.close()
	quit(1 if require_candidate and not okay else 0)
