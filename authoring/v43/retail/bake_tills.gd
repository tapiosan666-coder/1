extends "res://authoring/v43/retail/bake.gd"
func _initialize()->void:
	scratch=OS.get_cmdline_user_args()[0]
	var art:=StandardMaterial3D.new()
	art.resource_name="Customer service display"
	art.albedo_texture=texture("service-interfaces")
	art.emission_enabled=true
	art.emission_texture=art.albedo_texture
	art.emission=Color.WHITE
	art.emission_energy_multiplier=.35
	art.roughness=.46
	var screen_path:=OUT+"service-screen.tres"
	if not save_finish(art,screen_path):
		quit(1);return
	var mats:Array[Material]=[load(OLD+"veneers.tres"),load(OLD+"metal.tres"),load("res://assets/v39retail/print.tres"),load(OLD+"diffuser.tres"),load(OLD+"grained_oak.tres"),load("res://assets/v42/retail/product-cards.tres"),load("res://assets/v42/retail/packaging.tres"),load(OUT+"collection-campaign.tres"),load(OUT+"mineral.tres"),load(OUT+"linen.tres"),load(OUT+"scan.tres"),load(screen_path)]
	var source:=scratch.path_join("tills")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"tills"))
	var index_path:="res://assets/v40/density/retail/workshops/programs.json"
	var index:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(index_path))
	var total:=0
	for filename in DirAccess.get_files_at(source):
		if not filename.ends_with(".bin"):continue
		var name_:=filename.get_basename()
		var f:=FileAccess.open(source.path_join(filename),FileAccess.READ)
		var mesh:=ArrayMesh.new()
		for i in mats.size():
			var count:=f.get_32()
			if count:surface(f,mesh,mats[i],count,i>=8 and i<=10)
		var fac:=ImporterMesh.from_mesh(mesh);fac.generate_lods(48.,89.,[])
		mesh=fac.get_mesh();mesh.resource_name="V43 checkout "+name_
		var dest:=OUT+"tills/"+name_+".res"
		if not index.has(name_) or ResourceSaver.save(mesh,dest,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(2);return
		index[name_]=dest;total+=1
	var out:=FileAccess.open(scratch.path_join("programs.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(index));out.close()
	print("NATIVE SERVICE DEVICES ",total)
	quit()
