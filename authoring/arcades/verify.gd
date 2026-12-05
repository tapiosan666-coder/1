extends "res://authoring/v44/resort/check_walk.gd"
## Verify the normal production player and district loader, plus actual triangle hits
## on the original and corrected tenant lining. Supply a JSON output path after --.
const DIR := "res://assets/arcades/"
func _initialize(): run_arcades.call_deferred()

func lining_hits(paths: Array, starts: Array, direction: Vector3) -> Array:
	var best: Array = []
	best.resize(starts.size())
	best.fill(25.0)
	for path: String in paths:
		var node: Node3D = load(path).instantiate()
		var surface: MeshInstance3D = node.get_node("Joinery")
		var xform := node.transform * surface.transform
		var inv := xform.affine_inverse()
		var bounds := (xform * surface.mesh.get_aabb()).grow(.002)
		var helper: TriangleMesh
		for i in starts.size():
			var start: Vector3 = starts[i]
			if bounds.intersects_ray(start, direction) == null: continue
			if not helper: helper = surface.mesh.generate_triangle_mesh()
			var hit := helper.intersect_ray(inv * start, inv.basis * direction)
			if hit.has("position"):
				var metres := (xform * Vector3(hit.position) - start).dot(direction)
				best[i] = minf(best[i], snappedf(metres, .001))
		node.free()
	return best

func run_arcades():
	output = OS.get_cmdline_user_args()[0]
	RenderingServer.set_render_loop_enabled(false)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	while not is_instance_valid(game.identity_game) or not game.identity_game.ready_game: await process_frame
	actor = game.player
	world = game.get_node("V30_Runtime")
	district = game.find_child("V37_Districts", true, false)
	await visit([[325.5,0,-62.0],[325.5,0,-67.2]],"A-bookshop-threshold",DIR+"OriennePortal.scn",false)
	await visit([[36.3,0,-198.45],[36.3,0,-195.95],[36.3,0,-194.5]],"C-market-entrance",DIR+"OrchardWindow.scn",false)
	await visit([[26.4,0,-188.05],[26.4,0,-181.5]],"C-market-display-aisle",DIR+"OrchardWindow.scn",false)
	await visit([[15.8,0,-178.8],[18.8,0,-181.0]],"C-market-window-approach",DIR+"OrchardWindow.scn",false)
	var glass := game.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(23.13,2.0,-183.675),Vector3(24.75,2.0,-183.675),1,[actor.get_rid()]))
	report["glass"] = {"blocking_body":str(glass.collider.get_path()) if glass.has("collider") else "",
		"x_m":snappedf(glass.position.x,.001) if glass.has("position") else null}
	report["old_window_loaded"] = district.live.has("res://assets/v44/resort/ReturnWindowCSE.scn")
	report["native_sales_loaded"] = game.get_node("V31_Sales").native_enabled
	var paths: Dictionary = game.read_json(DIR+"room-returns.json")
	var profiles: Array = game.read_json("res://authoring/v44/resort/returns.json")
	report["window_lining"] = {}
	for bay: Dictionary in profiles:
		var outside := Vector3(bay.normal[0], 0, bay.normal[1]).normalized()
		var tangent := Vector3(outside.z,0,-outside.x)
		var centre := Vector3(bay.centre[0], 0, bay.centre[1])
		var starts := []
		for side: float in [-3.6,-2.8,-2.0,-1.25,-.6,.4,1.2,2.,2.7,3.5]:
			for h: float in [1.6,2.02]:
				starts.append(centre+tangent*side+Vector3.UP*h-outside*.05)
		var original := lining_hits(paths.keys(),starts,-outside)
		var corrected := lining_hits(paths.values(),starts,-outside)
		var previously_blocked := 0
		var cleared := 0
		for i in starts.size():
			if original[i] < .7:
				previously_blocked += 1
				if corrected[i] >= .7: cleared += 1
		report.window_lining[bay.id] = {"previously_obstructed":previously_blocked,"now_clear":cleared,
			"n":starts.size(),"old_m":original,"new_m":corrected,"origin_m_inside_glazing":.05,"no_hit_value":25}
	var f := FileAccess.open(output,FileAccess.WRITE)
	f.store_string(JSON.stringify(report," "))
	f.close()
	print("ARCADES ",JSON.stringify(report.glass)," ",report.walks)
	game.queue_free()
	await process_frame
	quit()
