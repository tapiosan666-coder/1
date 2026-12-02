extends SceneTree
const RETAIL := "res://assets/v40/density/retail/legacy/"
const ORIGINAL := "res://assets/v40retail/sales/"
const KEYS := {"A1F-021":"mesh-0008.res","A1F-046":"mesh-0035.res","B1-010":"mesh-0035.res"}
func _initialize()->void:
	call_deferred("refit")

func layout_proof(section: Node)->Dictionary:
	var proof:={}
	for part in section.get_children():
		if part is StaticBody3D:
			var p:Array=[part.transform]
			for shape in part.get_children():if shape is CollisionShape3D:p.append_array([shape.transform,shape.shape.resource_path])
			proof[String(part.name)] = var_to_bytes(p).hex_encode().sha256_text()
		elif part is MultiMeshInstance3D:
			var p:Array=[part.transform,part.multimesh.transform_format,part.multimesh.instance_count,part.multimesh.buffer]
			proof[String(part.name)]=var_to_bytes(p).hex_encode().sha256_text()
	return proof

func bad(why:String)->void:
	printerr("LEGACY REFIT FAILED ",why)
	quit(3)

func refit()->void:
	if RenderingServer.get_video_adapter_name().is_empty():return bad("GPU buffer reads require a rendering backend")
	var report: Dictionary={}
	for id:String in KEYS:
		var name:=id+"-00.scn"
		var src=load(ORIGINAL+name)
		var section:Node3D=src.instantiate()
		var before:=layout_proof(section)
		var changed:=0
		var absbox:AABB
		for part in section.get_children():
			if not part is MultiMeshInstance3D or part.multimesh.mesh.resource_path.get_file()!=KEYS[id]:continue
			if part.multimesh.instance_count!=1:return bad("unexpected batch "+id)
			var old: ArrayMesh=part.multimesh.mesh
			var fresh: ArrayMesh=load(RETAIL+id+".res")
			if not old.get_aabb().grow(.0025).encloses(fresh.get_aabb()):return bad("changed host envelope "+id)
			var local:=MultiMesh.new()
			local.transform_format=part.multimesh.transform_format;local.use_colors=part.multimesh.use_colors;local.use_custom_data=part.multimesh.use_custom_data
			local.instance_count=part.multimesh.instance_count;local.mesh=fresh;local.buffer=part.multimesh.buffer
			absbox=part.transform*local.get_instance_transform(0)*fresh.get_aabb()
			if absbox.get_center().length()<50.:return bad("missing world transforms "+id)
			part.multimesh=local;changed+=1
		var scene:=PackedScene.new()
		if changed!=1 or scene.pack(section)!=OK or ResourceSaver.save(scene,RETAIL+name,ResourceSaver.FLAG_COMPRESS)!=OK:return bad("pack "+id)
		var actual:Node3D=(ResourceLoader.load(RETAIL+name,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
		if layout_proof(actual)!=before:return bad("registration or transform changed "+id)
		var minp:=absbox.position;var maxp:=absbox.end
		report[id]={"unchanged_transforms_and_shapes":before.size(),"bounds":[[minp.x,minp.y,minp.z],[maxp.x,maxp.y,maxp.z]]}
		actual.free();section.free()
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report));f.close()
	print("LEGACY CHECKOUTS ",report)
	quit()
