extends SceneTree
## Hold the production player's movement control through visitor aisles with the live streamed world.
var game:Node3D
var actor:CharacterBody3D
var world:Node
var district:Node
var report:Dictionary={"engine":Engine.get_version_info().string,"human_operated":false,"walks":[],"support":[]}
var output:String
func _initialize():call_deferred("run")
func p(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func vec(a:Vector3)->Array:return [snappedf(a.x,.001),snappedf(a.y,.001),snappedf(a.z,.001)]
func key(down:bool):
	var e:=InputEventKey.new();e.keycode=KEY_W;e.physical_keycode=KEY_W;e.pressed=down;Input.parse_input_event(e);Input.flush_buffered_events()
func mount(a:Vector3,path:String):
	actor.set_physics_process(false);actor.reset_motion_state();actor.global_position=a+Vector3.UP*.05
	await world.settle()
	var start:=Time.get_ticks_msec()
	while not district.live.has(path) and Time.get_ticks_msec()-start<40000:await process_frame
	for j in 4:await physics_frame
	return district.live.has(path)
func walk(points:Array,id:String,model:String):
	var start:=p(points[0]);var loaded:bool=await mount(start,"res://assets/v43/resort/"+model+".scn")
	actor.global_position=start+Vector3.UP*.12
	actor.set_physics_process(true);actor.input_enabled=true
	for j in 22:await physics_frame
	key(true)
	var dist:=0.;var ticks:=0;var air:=0;var reached:=0;var contacts:=[];var error:=0.;var max_step:=0.
	var last:=actor.global_position
	for i in range(1,points.size()):
		var dest:=p(points[i]);var ok:=false
		for j in range(int(last.distance_to(dest)*30+120)):
			var delta:=dest-actor.global_position
			if Vector2(delta.x,delta.z).length()<.18:ok=true;break
			actor.rotation.y=atan2(-delta.x,-delta.z);await physics_frame
			ticks+=1;var now:=actor.global_position;dist+=Vector2(now.x-last.x,now.z-last.z).length();max_step=maxf(max_step,absf(now.y-last.y));last=now
			if not actor.is_on_floor():air+=1
		if not ok:
			for n in actor.get_slide_collision_count():
				var collision:=actor.get_slide_collision(n);contacts.append([str(collision.get_collider().get_path()),vec(collision.get_normal())])
			break
		reached+=1;error=maxf(error,absf(actor.global_position.y-dest.y))
	key(false)
	var row:={"id":id,"mounted":loaded,"passed":loaded and reached==points.size()-1 and air==0 and error<.17,"checkpoints":points.size()-1,"reached":reached,"metres":snappedf(dist,.01),"physics_ticks":ticks,"airborne_ticks":air,"largest_y_change_m":max_step,"maximum_height_error_m":error,"end":vec(actor.global_position),"contacts_if_stuck":contacts,"camera_height":1.65}
	print("RESORT_WALK ",JSON.stringify(row));report.walks.append(row)
func survey(model:String,xy:Array,h:float):
	var loaded:bool=await mount(Vector3(xy[0][0],h,xy[0][1]),"res://assets/v43/resort/"+model+".scn")
	var ex:Array[RID]=[actor.get_rid()]
	for link:String in district.live:
		if not link.begins_with("res://assets/v43/resort/"):continue
		for b:CollisionObject3D in district.live[link].find_children("*","CollisionObject3D",true,false):ex.append(b.get_rid())
	for pt:Array in xy:
		var base:=Vector3(pt[0],h,pt[1]);var q:=PhysicsRayQueryParameters3D.create(base+Vector3.UP*.12,base-Vector3.UP*.35,1,ex)
		var hit:=actor.get_world_3d().direct_space_state.intersect_ray(q)
		report.support.append({"model":model,"at":vec(base),"mounted":loaded,"underlying_surface":null if not hit else str(hit.collider.get_path()),"height":null if not hit else snappedf(hit.position.y,.001)})
func run():
	output=OS.get_cmdline_user_args()[0];RenderingServer.set_render_loop_enabled(false)
	game=load("res://main.tscn").instantiate();root.add_child(game)
	while game.results.is_empty():await process_frame
	actor=game.player;world=game.get_node("V30_Runtime");district=game.find_child("V37_Districts",true,false)
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://authoring/v43/resort/routes.json"))
	for row:Dictionary in data.walks:await walk(row.points,row.id,row.cell)
	for s:Array in data.supports:await survey(s[0],s[1],s[2])
	var file:=FileAccess.open(output,FileAccess.WRITE);file.store_string(JSON.stringify(report," "));file.close()
	game.queue_free();await process_frame;quit()
