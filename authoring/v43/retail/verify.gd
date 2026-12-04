extends SceneTree
## Reopen each saved spatial cell with an actual rendering device. The world-space
## basis and bounds must agree with the placement ledger, including instanced stock.
const ROOT_DIR:="res://assets/v42/retail/"
func same(t:Transform3D, site:Dictionary)->bool:
	var p:Array=site.p
	var origin:=Vector3(p[0],p[1],p[2])
	var scale_x:float=p[4]/(3.34 if site.rail else 2.64)
	var scale_z:float=p[5]/(.44 if site.rail else 1.02)
	var sy:=1.
	if site.get("chilled",false):scale_x=p[4];sy=p[5];scale_z=p[5]
	var b:=Basis(Vector3.UP,p[3]).scaled_local(Vector3(scale_x,sy,scale_z))
	return t.origin.distance_to(origin)<.0015 and t.basis.x.distance_to(b.x)<.0015 and t.basis.z.distance_to(b.z)<.0015
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var cells:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var lookup:Dictionary={}
	for row:Array in JSON.parse_string(FileAccess.get_file_as_string("res://assets/v43/retail/index.json")):
		lookup[String(row[0]).get_file().get_basename()]=row[0]
	var errors:Array=[]
	var instances:=0;var multi_surfaces:=0
	var shared:Dictionary={};var per_floor:Dictionary={}
	for cell:Dictionary in cells:
		var path:String=lookup[cell.name]
		var loaded:=load(path) as PackedScene
		if not loaded:errors.append(path+" missing");continue
		var node:=loaded.instantiate()
		var expected:Dictionary={}
		var key:String=cell.wing+cell.floor
		per_floor[key]=per_floor.get(key,0)+cell.rows.size()
		for row:Dictionary in cell.rows:
			if not expected.has(row.model): expected[row.model]=[]
			expected[row.model].append(row)
		for name:String in expected:
			var frame:=node.get_node(name) as Node3D
			if not frame:errors.append(path+"/"+name+" missing mesh");continue
			var items:Array=expected[name];var mesh:Mesh
			if frame is MeshInstance3D:
				mesh=frame.mesh
				if items.size()!=1 or not same(frame.transform,items[0]):errors.append(path+"/"+name+" matrix")
			elif frame is MultiMeshInstance3D:
				var mm:MultiMesh=frame.multimesh;mesh=mm.mesh;multi_surfaces+=1
				if mm.instance_count!=items.size() or mm.buffer.size()!=12*items.size() or not mm.custom_aabb.has_volume():
					errors.append(path+"/"+name+" incomplete bounds or buffer");continue
				for i in items.size():
					if not same(frame.transform*mm.get_instance_transform(i),items[i]):
						errors.append(path+"/"+name+" matrix #"+str(i))
			if name.begins_with("shelf_"):
				var far:=node.get_node_or_null(name+"_distance") as GeometryInstance3D
				if not far or not is_equal_approx(frame.visibility_range_end,far.visibility_range_begin):
					errors.append(path+"/"+name+" HLOD distance")
				elif frame is MultiMeshInstance3D and (not far is MultiMeshInstance3D or far.multimesh.buffer!=frame.multimesh.buffer):
					errors.append(path+"/"+name+" HLOD positions")
			if not mesh or not mesh.get_aabb().has_volume() or mesh.get_surface_count()==0:
				errors.append(path+"/"+name+" empty surface")
			elif not mesh.resource_name.begins_with("V43 atelier "):errors.append(name+" did not load the v43 authored resource")
			elif not shared.has(name):
				var tri:=0
				for i in mesh.get_surface_count():
					if not mesh.surface_get_material(i):errors.append(name+" missing material")
					tri+=mesh.surface_get_array_index_len(i)/3
				shared[name]={"triangles_lod0":tri,"surfaces":mesh.get_surface_count()}
			instances+=items.size()
		node.free()
	var file:=FileAccess.open(args[1],FileAccess.WRITE)
	file.store_string(JSON.stringify({"renderer":RenderingServer.get_video_adapter_name(),"cells":cells.size(),"fixtures":instances,"multimesh_batches":multi_surfaces,"cell_fixtures_by_floor":per_floor,"meshes":shared,"errors":errors}));file.close()
	print("Retail raster resource checks ",cells.size()," cells ",instances," fixtures ",errors.size()," errors")
	quit(0 if errors.is_empty() else 2)
