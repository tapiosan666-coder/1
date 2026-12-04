extends "res://authoring/v43/retail/bake.gd"
## Keep the existing district keys. Only the joinery around a verified board is
## replaced; its own brand artwork and the underlying architectural wall remain.
func _initialize()->void:
	scratch=OS.get_cmdline_user_args()[0]
	var mats:Array[Material]=[load(OLD+"veneers.tres"),load(OLD+"metal.tres"),load("res://assets/v39retail/print.tres"),load(OLD+"diffuser.tres"),load(OLD+"grained_oak.tres"),load("res://assets/v42/retail/product-cards.tres"),load("res://assets/v42/retail/packaging.tres"),load(OUT+"collection-campaign.tres"),load(OUT+"mineral.tres"),load(OUT+"linen.tres")]
	var total:=0
	const DIR:="res://assets/v41/frontages/"
	var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(DIR+"index.json"))
	for row:Array in rows:
		var path:String=row[0]
		var file:=FileAccess.open(scratch.path_join("fronts").path_join(path.get_file().get_basename()+".bin"),FileAccess.READ)
		if not file:
			quit(3)
			return
		var mesh:=ArrayMesh.new()
		for i in mats.size():
			var count:=file.get_32()
			if count:surface(file,mesh,mats[i],count,i==8 or i==9)
		var fac:=ImporterMesh.from_mesh(mesh)
		fac.generate_lods(48.,89.,[])
		var root:=Node3D.new()
		root.name="Shopfront"
		root.position=Vector3(row[1],row[2],row[3])
		var art:=MeshInstance3D.new()
		art.name="TenantCanopies"
		art.mesh=fac.get_mesh();art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(art);art.owner=root
		var packed:=PackedScene.new()
		var uid:=ResourceLoader.get_resource_uid(path)
		var tmp:=path.get_basename()+".v43.scn"
		if packed.pack(root)!=OK or ResourceSaver.save(packed,tmp,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(4)
			return
		if uid>=0:ResourceSaver.set_uid(tmp,uid)
		if DirAccess.rename_absolute(tmp,path)!=OK:
			quit(5)
			return
		root.free()
		total+=1
	print("BAKED_V43_FACADES ",total)
	quit()
