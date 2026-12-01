extends SceneTree
## Dump/restore the native packed arrays; serialize the re-indexed data through
## Godot to keep material, lightmap hints, exact AABBs and resource paths.
func _initialize()->void:call_deferred("run")
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var dir:=args[1]
	var manifest:=dir.path_join("records.json")
	if args[0]=="dump":
		var paths:Array=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
		var records:Array=[]
		for path:String in paths:
			var mesh:=load(path) as ArrayMesh
			if mesh==null or mesh.get_blend_shape_count() or mesh.shadow_mesh!=null:continue
			var surfaces:Array=mesh.get("_surfaces")
			for index:int in surfaces.size():
				var s:Dictionary=surfaces[index]
				if s.primitive!=Mesh.PRIMITIVE_TRIANGLES or s.has("index_data") or s.has("skin_data") or s.has("lods") or s.vertex_count<12:continue
				var mat:Material=s.get("material")
				if mat is ShaderMaterial and mat.shader!=null and "VERTEX_ID" in mat.shader.code:continue
				var n:int=s.vertex_count
				var a:=RenderingServer.mesh_surface_get_format_vertex_stride(s.format,n)
				var b:=RenderingServer.mesh_surface_get_format_normal_tangent_stride(s.format,n)
				var c:=RenderingServer.mesh_surface_get_format_attribute_stride(s.format,n)
				var attrs:PackedByteArray=s.get("attribute_data",PackedByteArray())
				if s.vertex_data.size()!=n*(a+b) or attrs.size()!=n*c or a==0:continue
				var output:=dir.path_join(str(records.size()))
				var f:=FileAccess.open(output+".bin",FileAccess.WRITE)
				f.store_buffer(s.vertex_data);f.store_buffer(attrs);f.close()
				records.append([path,index,n,a,b,c])
		var report:=FileAccess.open(manifest,FileAccess.WRITE)
		report.store_string(JSON.stringify(records));report.close()
		print("PACKED VERTICES ",records.size())
	else:
		var records:Array=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("apply.json")))
		var total:=0
		for record:Array in records:
			var path:String=record[0]
			var m:=load(path) as ArrayMesh
			var surfaces:Array=m.get("_surfaces")
			for item:Array in record[1]:
				var id:=int(item[0]);var si:=int(item[1]);var n:=int(item[2]);var a:=int(item[3]);var b:=int(item[4]);var c:=int(item[5])
				var s:Dictionary=surfaces[si]
				var f:=FileAccess.open(dir.path_join(str(id)+".new"),FileAccess.READ)
				s.index_count=s.vertex_count
				s.vertex_count=n
				s.format=int(s.format)|Mesh.ARRAY_FORMAT_INDEX
				s.vertex_data=f.get_buffer(n*(a+b))
				if c:s.attribute_data=f.get_buffer(n*c)
				s.index_data=f.get_buffer(f.get_length()-f.get_position())
				f.close()
			m.clear_surfaces()
			m.set("_surfaces",surfaces)
			if m.get_surface_count()!=surfaces.size() or ResourceSaver.save(m,path,ResourceSaver.FLAG_COMPRESS)!=OK:
				push_error(path);quit(2);return
			total+=1
		print("INDEXED RESOURCES ",total)
	quit()
