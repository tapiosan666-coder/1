extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	while game.results.is_empty(): await process_frame
	game.player.input_enabled = false
	game.player.set_physics_process(false)
	game.shoppers_v18.set_enabled(false,true)
	var stream = game.get_node("V30_Runtime")
	var result := {}
	for row in JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])):
		var heights := []
		for site in row.sites:
			var at := Vector3(site[0],row.y,site[1])
			game.player.position = at + Vector3.RIGHT * 7.
			stream.prepare_position(game.player.position)
			game.get_node("V31_Sales").update_near()
			await physics_frame
			var space = game.player.get_world_3d().direct_space_state
			var orient := Basis(Vector3.UP,site[2])
			var levels := []
			var good := true
			for offset in [Vector3.ZERO, Vector3(-.46,0,-.40),Vector3(.46,0,-.40),Vector3(-.46,0,.40),Vector3(.46,0,.40)]:
				var point: Vector3 = at + orient * Vector3(offset.x * site[3], 0, offset.z*site[4])
				var query := PhysicsRayQueryParameters3D.create(point+Vector3.UP*2.9,point-Vector3.UP*.30,1,[game.player.get_rid()])
				var hit:Dictionary=space.intersect_ray(query)
				if hit.is_empty() or hit.normal.y<.95 or absf(hit.position.y-at.y)>.15:
					good=false
					break
				levels.append(float(hit.position.y))
			levels.sort()
			heights.append(float(levels.back()) if good and float(levels.back())-float(levels.front())<.055 else null)
		result[row.id]=heights
	var f:=FileAccess.open(OS.get_cmdline_user_args()[1],FileAccess.WRITE)
	f.store_string(JSON.stringify(result))
	f.close()
	print("V37_SITE_SURVEY ",result.size())
	game.queue_free()
	await process_frame
	quit()
