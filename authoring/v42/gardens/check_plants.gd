extends SceneTree
## Run with the same real rendering device used for the bake, in a fresh process.
## --headless selects Godot's dummy backend, which cannot round-trip MultiMesh arrays.

func _initialize() -> void:
	var paths:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v42/gardens/index.json"))
	var result:Dictionary={"cells":paths.size(),"near":{},"far":{},"bad":[],"groups":0}
	for r:Array in paths:
		var cell:Node=load(r[0]).instantiate()
		for inst:Node in cell.find_children("*","MultiMeshInstance3D",true,false):
			var mm:MultiMesh=inst.multimesh
			var tier:String="far" if str(inst.name).ends_with("_distance") else "near"
			var key:String=str(inst.name).trim_suffix("_distance")
			result[tier][key]=result[tier].get(key,0)+mm.instance_count
			result.groups+=1
			if mm.buffer.size()!=16*mm.instance_count or not mm.custom_aabb.has_volume():
				result.bad.append(r[0]+" "+str(inst.name)+" missing buffer/bounds")
				continue
			for i in mm.instance_count:
				var transform:=mm.get_instance_transform(i)
				var bounds:=transform*mm.mesh.get_aabb()
				if absf(transform.basis.determinant())<.1 or not mm.custom_aabb.encloses(bounds):
					result.bad.append(r[0]+" "+str(inst.name)+" bad transform/bounds")
					break
		cell.free()
	if result.near!=result.far:result.bad.append("The two LOD populations differ")
	var args:=OS.get_cmdline_user_args()
	if args.size()>0:
		var f:=FileAccess.open(args[0],FileAccess.WRITE)
		f.store_string(JSON.stringify(result,"  "))
	print(JSON.stringify(result))
	quit(0 if result.bad.is_empty() else 1)
