extends "res://authoring/v43/resort/check_walk.gd"
func run():
	var args:=OS.get_cmdline_user_args()
	RenderingServer.set_render_loop_enabled(false);game=load("res://main.tscn").instantiate();root.add_child(game)
	while game.results.is_empty():await process_frame
	actor=game.player;world=game.get_node("V30_Runtime");district=game.find_child("V37_Districts",true,false)
	var groups:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0]));var valid:=[]
	for group:Dictionary in groups:
		var previous:=Vector3.INF
		for row:Dictionary in group.options:
			var at:=Vector3(row.x,row.y,row.z);var basis:=Basis(Vector3.UP,row.yaw)
			if previous.distance_to(at)>15:
				actor.set_physics_process(false);actor.position=at+basis.z*1.55+Vector3.UP*.04;await world.settle()
				for i in 32:await process_frame
				for i in 2:await physics_frame
				previous=at
			var small:=PhysicsShapeQueryParameters3D.new();var b:=BoxShape3D.new();b.size=Vector3(3.69,2.64,1.32);small.shape=b;small.transform=Transform3D(basis,at+Vector3.UP*1.39);small.collision_mask=1;small.exclude=[actor.get_rid()]
			var space:=actor.get_world_3d().direct_space_state
			if space.intersect_shape(small,1).size():continue
			var allowed:=true;var samples:=[]
			for x in [-1.78,-.89,0.,.89,1.78]:
				for z in [-.60,0,.60,1.23]:
					var q:=at+basis*Vector3(x,0,z);var h:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*.12,q-Vector3.UP*.12,1,[actor.get_rid()]))
					if not h or absf(h.position.y-at.y)>.035:allowed=false;break
					samples.append(snappedf(h.position.y,.001))
				if not allowed:break
			if not allowed:continue
			b.size=Vector3(4.25,1.73,1.37);small.transform=Transform3D(basis,at+basis.z*1.50+Vector3.UP*.93)
			if space.intersect_shape(small,1).size():continue
			row["id"]=group.id;row["datum_samples"]=samples;valid.append(row);break
	var file:=FileAccess.open(args[1],FileAccess.WRITE);file.store_string(JSON.stringify(valid));file.close()
	print("PROSPECTS ",valid.size()," of ",groups.size()," groups")
	game.queue_free();await process_frame;quit()
