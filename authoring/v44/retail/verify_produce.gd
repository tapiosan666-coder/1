extends SceneTree
## Read persisted native MultiMesh transforms and compare to the actual matched table instances.
func _initialize():
	RenderingServer.set_render_loop_enabled(false)
	var scratch:=OS.get_cmdline_user_args()[0]
	var all:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(scratch.path_join("produce-instances.json")))
	var errors:Array=[];var confirmed:int=0;var batches:int=0
	for key:String in all:
		var p:PackedScene=load("res://assets/v44/retail/rooms/"+key+".scn")
		if not p:errors.append(key);continue
		var node:=p.instantiate()
		var actual:Array=[]
		for child in node.get_children():
			if not child is MultiMeshInstance3D:continue
			var mm:MultiMesh=child.multimesh;batches+=1
			for i in mm.instance_count:
				var tr:=mm.get_instance_transform(i)
				actual.append([int(str(child.name).trim_prefix("VegetableTrays")),tr])
				if not mm.custom_aabb.grow(.01).encloses(tr*mm.mesh.get_aabb()):errors.append([key,"culling"])
		for src:Array in all[key]:
			var expected:=Transform3D(Basis(Vector3.UP,src[4]).scaled_local(Vector3(src[5],src[6],src[6])),Vector3(src[1],src[2],src[3]))
			var n:=0
			for q:Array in actual:
				var tr:Transform3D=q[1]
				if q[0]==int(src[0]) and tr.is_equal_approx(expected):n+=1
			if n!=1:errors.append([key,"support",src])
			else:confirmed+=1
		node.free()
	var file:=FileAccess.open(scratch.path_join("produce-verify.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"confirmed_tables":confirmed,"batches":batches,"cells":all.size(),"errors":errors}));file.close()
	print("CHECKED STOCKED TABLES ",confirmed," batches ",batches," errors ",errors.size())
	quit(0 if errors.is_empty() else 2)
