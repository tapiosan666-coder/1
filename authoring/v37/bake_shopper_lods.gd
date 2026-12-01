extends SceneTree

func bake(mesh:ArrayMesh, key:String) -> void:
	var maker:=ImporterMesh.new()
	var source:Array=mesh.get("_surfaces")
	for i in mesh.get_surface_count():
		maker.add_surface(mesh.surface_get_primitive_type(i),mesh.surface_get_arrays(i),[],{},mesh.surface_get_material(i),mesh.surface_get_name(i))
	maker.generate_lods(30.,70.,[])
	var reduced:=maker.get_mesh()
	var target:Array=reduced.get("_surfaces")
	var count:=0
	for i in source.size():
		var a:=mesh.surface_get_arrays(i)
		var b:=reduced.surface_get_arrays(i)
		if a[Mesh.ARRAY_VERTEX]!=b[Mesh.ARRAY_VERTEX] or a[Mesh.ARRAY_INDEX]!=b[Mesh.ARRAY_INDEX]:continue
		var levels:Array=target[i].get("lods",[])
		if not levels.is_empty():
			source[i].lods=levels
			count+=levels.size()/2
	if count==0:return
	var out:=ArrayMesh.new()
	out.set("_surfaces",source)
	out.custom_aabb=mesh.custom_aabb
	for i in source.size():
		out.surface_set_material(i,mesh.surface_get_material(i))
		out.surface_set_name(i,mesh.surface_get_name(i))
	var file:="res://assets/v37/npc-"+key+".res"
	if ResourceSaver.save(out,file,ResourceSaver.FLAG_COMPRESS)!=OK:push_error(file);return
	print(key," ",count," LOD levels")

func _initialize()->void:
	var scene:=load("res://assets/v19/character/shopper-motion.scn").instantiate() as Node3D
	var head:=scene.find_child("head",true,false) as MeshInstance3D
	bake(head.mesh,"head")
	for i in 6:bake(load("res://assets/v36/shopper-clothing-%d.res"%i),"clothing-%d"%i)
	scene.free()
	quit()
