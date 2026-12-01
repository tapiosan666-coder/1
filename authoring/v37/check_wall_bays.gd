extends SceneTree
## Confirm solid backing and an empty, shallow display volume beneath existing fascia.
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var game:Node3D=load("res://main.tscn").instantiate()
	root.add_child(game)
	while game.results.is_empty():await process_frame
	game.player.set_physics_process(false)
	game.shoppers_v18.set_enabled(false,true)
	var stream:Node=game.get_node("V30_Runtime")
	var space:PhysicsDirectSpaceState3D=game.player.get_world_3d().direct_space_state
	var accepted:Array=[]
	for record:Dictionary in game.read_json("res://source/v36/wall-editions.json"):
		var anchor:Vector3=game.v3(record.p)-Vector3.UP*2.45
		game.player.position=anchor
		stream.prepare_position(anchor)
		await physics_frame
		var n:=Vector3(record.normal[0],0,record.normal[1]).normalized()
		var tangent:=Vector3.UP.cross(n)
		var count:=clampi(floori(float(record.width)/1.63),1,4)
		for i in count:
			var centre:=anchor+tangent*(i-.5*(count-1))*1.65
			var clear:=true
			var offsets:Array[float]=[]
			for x:float in [-.78,0.,.78]:
				if not clear:break
				for y:float in [.68,1.33,1.95,2.33]:
					var p:=centre+tangent*x+Vector3.UP*y
					var ray:=PhysicsRayQueryParameters3D.create(p+n*.63,p-n*.25,1,[game.player.get_rid()])
					var hit:=space.intersect_ray(ray)
					if hit.is_empty() or hit.normal.dot(n)<.97 or not str(hit.collider.name).begins_with("WorldCollision_3") or (hit.collider.collision_layer&2)==0:
						clear=false
						break
					offsets.append((hit.position-p).dot(n))
			if clear and offsets.max()-offsets.min()<.03 and absf(offsets.max())<.10:
				var p:Vector3=centre+n*(offsets.max()+.008)
				accepted.append([str(record.id),i,[p.x,p.y,p.z],record.normal])
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(accepted))
	print("V37_WALL_BACKING ",accepted.size())
	game.queue_free()
	await process_frame
	quit()
