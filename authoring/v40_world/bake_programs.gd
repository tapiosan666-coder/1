extends "res://authoring/v40_world/bake_public.gd"

class StoreSurvey:
	extends Node3D
	var player:Node3D
	func read_json(path:String)->Variant:return JSON.parse_string(FileAccess.get_file_as_string(path))
	func v3(p:Array)->Vector3:return Vector3(p[0],p[1],p[2])

func run()->void:
	var mock:=StoreSurvey.new()
	mock.player=Node3D.new();mock.player.position=Vector3(1e5,1e5,1e5);mock.add_child(mock.player);root.add_child(mock)
	var stores:=preload("res://store_studios_v36.gd").new()
	var walls:=preload("res://wall_editions_v36.gd").new()
	mock.add_child(stores);mock.add_child(walls)
	stores.setup(mock);walls.setup(mock)
	for directory:String in ["studios","editions","joinery"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST+directory))
	for cell:Array in stores.by_cell.values():
		for bay:Dictionary in cell:
			stores.make_original(bay)
			var node:Node3D=stores.resident[bay.id]
			stores.remove_child(node);stores.resident.erase(bay.id)
			save(stores.prefab_id(bay.id),node)
	for cell:Array in walls.by_cell.values():
		for wall:Dictionary in cell:
			walls.make_original(wall)
			var node:Node3D=walls.active[wall.id]
			walls.remove_child(node);walls.active.erase(wall.id)
			var frame:MeshInstance3D=node.get_child(0)
			var key:="%s-%s" % [floori(float(wall.width)*10.),int(wall.style)]
			var path:=DEST+"joinery/"+key+".res"
			if frame.mesh.resource_path.is_empty():
				if ResourceSaver.save(frame.mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK:quit(2);return
				frame.mesh.take_over_path(path)
			save("editions/"+str(wall.id),node)
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(rows));f.close()
	print("PROGRAM_BAKE ",rows.size())
	mock.free();quit()
