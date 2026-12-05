extends "res://authoring/v44/resort/warp.gd"
## Apply the structural window return to the independent tenant-finish batches.
## Author from the immutable v44 room sources each time. Other furniture is kept.
const ROOM_ROOT := "res://assets/v44/retail/rooms/"
const CORRECTED := "res://assets/arcades/returns/"
func _initialize(): align.call_deferred()
func align():
	setup_bays()
	var windows: Array=[]
	for b: Dictionary in bays:
		if b.has("window"): windows.append(b)
	DirAccess.make_dir_recursive_absolute(CORRECTED)
	var replacements: Dictionary={}
	for row: Array in read_json("res://assets/v44/retail/index.json"):
		var src: String=row[0]
		if not src.begins_with(ROOM_ROOT+"C_1F_"): continue
		var base:=load(src) as PackedScene
		var node:=base.instantiate()
		var layer:=node.get_node_or_null("Joinery") as MeshInstance3D
		if layer:
			var hits:=candidates((layer.transform*layer.mesh.get_aabb()).grow(.005),windows)
			if not hits.is_empty():
				var mesh:=transformed_mesh(layer.mesh,layer.transform,hits)
				if mesh:
					layer.mesh=mesh
					var scene:=PackedScene.new()
					assert(scene.pack(node)==OK)
					var dest:=CORRECTED+src.get_file()
					assert(ResourceSaver.save(scene,dest,ResourceSaver.FLAG_COMPRESS)==OK)
					replacements[src]=dest
		node.free()
	assert(not replacements.is_empty())
	var output:=FileAccess.open("res://assets/arcades/room-returns.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(replacements))
	output.close()
	print("Recess-aligned room finishes ",replacements.size())
	quit()
