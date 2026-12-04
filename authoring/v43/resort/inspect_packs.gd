extends SceneTree
func _initialize():
	var parsed:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v43/resort/index.json"))
	var totals:={"cells":parsed.size(),"lod0_triangles":0,"native_lods":0,"distance_lights":0,"shapes":0,"material_paths":{}}
	for row:Array in parsed:
		var cell:Node=load(row[0]).instantiate()
		for mi:MeshInstance3D in cell.find_children("*","MeshInstance3D",true,false):
			var mesh:=mi.mesh;var variants:=false
			for s:Dictionary in mesh.get("_surfaces"):
				if s.has("lods") and s.lods.size():variants=true
				totals.lod0_triangles+=int(s.get("index_count",0))/3
			totals.native_lods+=int(variants)
			for i in mesh.get_surface_count():totals.material_paths[mesh.surface_get_material(i).resource_path]=true
		totals.distance_lights+=cell.find_children("*","SpotLight3D",true,false).size()
		totals.shapes+=cell.find_children("*","CollisionShape3D",true,false).size()
		cell.free()
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(totals," "));f.close();quit()
