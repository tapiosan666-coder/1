extends SceneTree
const FINISHES := ["veneers","metal","paper","diffuser","grained_oak","collection","wraps"]
const STUDIO := "res://assets/v36/studios/"
const OUTPUT := "res://assets/v39retail/"
var finishes: Array[Material] = []
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=3:quit(1);return
	var im:=Image.load_from_file(args[2])
	if im==null:quit(2);return
	im.generate_mipmaps()
	# BC7 preserves small printed type and uploads every mip without a runtime WebP decode.
	var printed:=PortableCompressedTexture2D.new()
	printed.set_keep_compressed_buffer(true)
	printed.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_BPTC)
	if ResourceSaver.save(printed,"res://assets/v42/retail/products.res",ResourceSaver.FLAG_COMPRESS)!=OK:quit(2);return
	var label:=StandardMaterial3D.new()
	label.albedo_texture=load("res://assets/v42/retail/products.res")
	label.roughness=.83
	label.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ResourceSaver.save(label,"res://assets/v42/retail/product-cards.tres")!=OK:quit(2);return
	var paper:=Image.load_from_file(args[2].get_base_dir().path_join("wraps.png"))
	paper.generate_mipmaps()
	var print_atlas:=PortableCompressedTexture2D.new()
	print_atlas.set_keep_compressed_buffer(true)
	print_atlas.create_from_image(paper,PortableCompressedTexture2D.COMPRESSION_MODE_BPTC)
	if ResourceSaver.save(print_atlas,"res://assets/v42/retail/wraps.res",ResourceSaver.FLAG_COMPRESS)!=OK:quit(2);return
	var stock:=StandardMaterial3D.new()
	stock.albedo_texture=load("res://assets/v42/retail/wraps.res")
	stock.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	stock.roughness=.55
	if ResourceSaver.save(stock,"res://assets/v42/retail/packaging.tres")!=OK:quit(2);return
	var target_dir:String=args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target_dir))
	var manifest: Dictionary = {}
	for key:String in FINISHES:
		if key == "paper":finishes.append(load(OUTPUT+"print.tres"))
		elif key == "wraps":finishes.append(load("res://assets/v42/retail/packaging.tres"))
		elif key == "collection":finishes.append(load("res://assets/v42/retail/product-cards.tres"))
		else:finishes.append(load(STUDIO+key+".tres"))
	var count := 0
	# Only ship stock configurations actually ordered by the tenant schedule.
	var needed:Dictionary={}
	var fits:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0].get_base_dir().path_join("cells.json")))
	for cell:Dictionary in fits:
		for row:Dictionary in cell.rows:
			needed[row.model]=true
			if row.get("chilled",false):needed[str(row.model)+"_distance"]=true
	var refits:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v42/retail/existing-islands.json"))
	for option:Dictionary in refits.values():needed[option.mesh.get_file().get_basename()]=true
	for file_name: String in DirAccess.get_files_at(args[0]):
		if not needed.has(file_name.get_basename()):continue
		if file_name.get_extension() != "bin":
			continue
		var f := FileAccess.open(args[0].path_join(file_name),FileAccess.READ)
		var mesh := ArrayMesh.new()
		for surface in (FINISHES.size() if file_name.begins_with("shelf_") else 6):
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
