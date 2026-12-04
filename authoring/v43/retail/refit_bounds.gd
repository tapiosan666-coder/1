extends SceneTree
## Refresh conservative culling bounds for the new silhouettes. Keep higher or
## wider original extents if another part of the district still depends on them.
const DIR:="res://assets/v42/retail/"
const NEW:="res://assets/v43/retail/"
func _initialize()->void:
	if RenderingServer.get_video_adapter_name().is_empty():
		printerr("Refit needs the real renderer to round-trip MultiMesh buffers.")
		quit(1)
		return
	var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(DIR+"index.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(NEW+"cells"))
	var changed:=0
	var reboxed:=0
	for row:Array in rows:
		var path:String=row[0]
		var pack:=load(path) as PackedScene
		var node:=pack.instantiate()
		var old_center:=Vector3(row[1],row[2],row[3])
		var lo:=old_center-Vector3(row[4],row[5],row[4])
		var hi:=old_center+Vector3(row[4],row[5],row[4])
		var dirty:=false
		for child in node.get_children():
			if not child is GeometryInstance3D:continue
			var world_box:AABB
			if child is MultiMeshInstance3D:
				var multi:MultiMesh=child.multimesh
				var new_box:AABB
				for k in multi.instance_count:
					var part:AABB=multi.get_instance_transform(k)*multi.mesh.get_aabb()
					new_box=new_box.merge(part) if k else part
				world_box=child.transform*new_box
				if not multi.custom_aabb.grow(.003).encloses(new_box) or not child.custom_aabb.grow(.003).encloses(new_box):
					multi.custom_aabb=multi.custom_aabb.merge(new_box).grow(.003)
					child.custom_aabb=multi.custom_aabb
					dirty=true;reboxed+=1
			elif child is MeshInstance3D:
				var box:AABB=child.mesh.get_aabb()
				world_box=child.transform*box
				if child.custom_aabb.has_volume() and not child.custom_aabb.grow(.003).encloses(box):
					child.custom_aabb=child.custom_aabb.merge(box).grow(.003)
					dirty=true;reboxed+=1
			if world_box.has_surface():
				lo=lo.min(world_box.position);hi=hi.max(world_box.end)
		var c:Vector3=(hi+lo)*.5
		row[1]=c.x;row[2]=c.y;row[3]=c.z;row[4]=maxf(hi.x-lo.x,hi.z-lo.z)*.5;row[5]=(hi.y-lo.y)*.5
		if dirty:
			var result:=PackedScene.new()
			var tmp:=NEW+"cells/"+path.get_file()
			if result.pack(node)!=OK or ResourceSaver.save(result,tmp,ResourceSaver.FLAG_COMPRESS)!=OK:
				quit(2);return
			row[0]=tmp
			changed+=1
		node.free()
	var outfile:=FileAccess.open(NEW+"index.json",FileAccess.WRITE)
	outfile.store_string(JSON.stringify(rows));outfile.close()
	print("V43 DISTRICT EXTENTS ",rows.size()," / REBOXED CELLS ",changed," / CULLED GROUPS ",reboxed)
	quit()
