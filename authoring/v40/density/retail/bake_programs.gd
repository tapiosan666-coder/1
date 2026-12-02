extends SceneTree
const FINISHES := ["veneers","metal","paper","diffuser","grained_oak","collection"]
const STUDIO := "res://assets/v36/studios/"
const OUTPUT := "res://assets/v39retail/"
var finishes: Array[Material] = []
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:quit(1);return
	var target_dir:String=args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target_dir))
	var manifest: Dictionary = {}
	for key:String in FINISHES:
		if key == "paper":finishes.append(load(OUTPUT+"print.tres"))
		elif key == "collection":finishes.append(load("res://assets/v40/density/retail/campaign.tres"))
		else:finishes.append(load(STUDIO+key+".tres"))
	var count := 0
	for file_name: String in DirAccess.get_files_at(args[0]):
		if file_name.get_extension() != "bin":
			continue
		var f := FileAccess.open(args[0].path_join(file_name),FileAccess.READ)
		var mesh := ArrayMesh.new()
		for surface in FINISHES.size():
			var count_vertices := f.get_32()
			if count_vertices == 0:
				continue
			var bytes := f.get_buffer(count_vertices * 36)
			var vertices := PackedVector3Array()
			var normals := PackedVector3Array()
			var colors := PackedColorArray()
			var texcoords := PackedVector2Array()
			vertices.resize(count_vertices)
			normals.resize(count_vertices)
			colors.resize(count_vertices)
			texcoords.resize(count_vertices)
			for j in count_vertices:
				var off := j*36
				vertices[j] = Vector3(bytes.decode_float(off),bytes.decode_float(off+4),bytes.decode_float(off+8))
				normals[j] = Vector3(bytes.decode_float(off+12),bytes.decode_float(off+16),bytes.decode_float(off+20))
				colors[j] = Color8(bytes[off+24],bytes[off+25],bytes[off+26],bytes[off+27]).srgb_to_linear()
				texcoords[j] = Vector2(bytes.decode_float(off+28),bytes.decode_float(off+32))
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_TEX_UV] = texcoords
			var tool := SurfaceTool.new()
			tool.create_from_arrays(arrays)
			tool.set_material(finishes[surface])
			tool.index()
			tool.commit(mesh)
		var path := target_dir + file_name.get_basename() + ".res"
		var import_mesh:=ImporterMesh.from_mesh(mesh)
		import_mesh.generate_lods(48.,93.,[])
		mesh=import_mesh.get_mesh()
		manifest[file_name.get_basename()]=path
		var original_uid := ResourceLoader.get_resource_uid(path) if FileAccess.file_exists(path) else -1
		if f.get_position() != f.get_length() or ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS) != OK:
			printerr("Mesh export failed ",path)
			quit(2)
			return
		if original_uid >= 0: ResourceSaver.set_uid(path, original_uid)
		count += 1
	var m:=FileAccess.open(target_dir+"programs.json",FileAccess.WRITE)
	m.store_string(JSON.stringify(manifest));m.close()
	print("BAKED_RETAIL_SERVICES ",count)
	quit(0)
