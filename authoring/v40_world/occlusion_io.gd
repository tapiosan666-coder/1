extends SceneTree

# The binary intermediate lists native Vector3 float triplets with indices
# expanded. It does not contain any render mesh or physics resource.
func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(1)
		return
	var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v30/occlusion/index.json")).resources
	var changed:=0
	var original_triangles:=0
	var final_triangles:=0
	for id:String in catalog:
		var resource_path:String=catalog[id]
		var source:=load(resource_path) as ArrayOccluder3D
		if source==null:
			quit(2)
			return
		var path:=args[1].path_join(id+".bin")
		if args[0]=="dump":
			var vertices:=source.vertices
			var expanded:=PackedVector3Array()
			expanded.resize(source.indices.size())
			var n:=0
			for index in source.indices:
				expanded[n]=vertices[index]
				n+=1
			var file:=FileAccess.open(path,FileAccess.WRITE)
			file.store_buffer(expanded.to_byte_array())
			file.close()
		elif FileAccess.file_exists(path):
			var vertices:=FileAccess.get_file_as_bytes(path).to_vector3_array()
			if vertices.is_empty() or vertices.size()%3!=0:
				quit(3)
				return
			original_triangles+=source.indices.size()/3
			final_triangles+=vertices.size()/3
			var lookup:Dictionary={}
			var shared:=PackedVector3Array()
			var indices:=PackedInt32Array()
			indices.resize(vertices.size())
			for i in vertices.size():
				if not lookup.has(vertices[i]):
					lookup[vertices[i]]=shared.size()
					shared.append(vertices[i])
				indices[i]=lookup[vertices[i]]
			source.set_arrays(shared,indices)
			if ResourceSaver.save(source,resource_path,ResourceSaver.FLAG_COMPRESS)!=OK:
				quit(4)
				return
			changed+=1
	print("OCCLUSION ",args[0]," changed=",changed," triangles=",original_triangles," -> ",final_triangles)
	quit()
