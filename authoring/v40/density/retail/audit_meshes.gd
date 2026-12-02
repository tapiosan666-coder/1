extends SceneTree
const DIR:="res://assets/v40/density/retail/"
func _initialize()->void:
	var invalid: Array=[]
	var count:=0;var lods:=0
	var coverage:Dictionary={}
	var mesh_issues:Array=[]
	for file in DirAccess.get_files_at(DIR+"workshops"):
		if not file.ends_with(".res"):continue
		var a:ArrayMesh=load("res://assets/v39retail/"+file);var b:ArrayMesh=load(DIR+"workshops/"+file)
		if not a or not b: invalid.append(file);continue
		var source:=a.get_aabb();var dest:=b.get_aabb()
		if not source.grow(.023).encloses(dest):mesh_issues.append({"model":file,"old":str(source),"new":str(dest)})
		count+=1
		for s in b.get("_surfaces"):if s.has("lods"): lods+=1
	var fixture_count:=0;var renders:=0;var tris:=0
	for row in JSON.parse_string(FileAccess.get_file_as_string(DIR+"index.json")):
		var cell:Node3D=load(row.path).instantiate()
		var body:Node=cell.get_node("DisplayCabinets")
		for shape in body.get_children():
			if not shape is CollisionShape3D or not shape.shape:invalid.append(row.path);continue
			var name:=String(shape.name).rsplit("_",true,1)[0];coverage[name]=true;fixture_count+=1
		var inst:MeshInstance3D=cell.get_node("ProductGallery")
		if inst.mesh.get_surface_count()>6 or inst.visibility_range_end<=50:invalid.append(row.path)
		for surf in inst.mesh.get("_surfaces"):tris+=int(surf.get("index_count",surf.vertex_count))/3
		cell.free();renders+=1
	print("PROGRAMS ",count," program surfaces with LOD ",lods," fitout cells ",renders," fixtures ",fixture_count," shops ",coverage.size()," triangles ",tris," invalid ",invalid.size()," changed service bounds ",mesh_issues.size())
	var f:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"programs":count,"workshop_surfaces_lod":lods,"packed_cells":renders,"artwork_sets":fixture_count,"stores":coverage.size(),"cell_triangles":tris,"invalid":invalid,"envelope_exceptions":mesh_issues}));f.close()
	quit(1 if invalid.size() else 0)
