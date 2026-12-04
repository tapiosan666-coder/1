extends SceneTree
## Runs offline. Replacement meshes keep their existing path and ResourceUID so
## the spatial scenes, colliders, shop guides and checkout data stay in sync.
const OUT := "res://assets/v43/retail/"
const FITS := "res://assets/v42/retail/models/"
const OLD := "res://assets/v36/studios/"
var scratch: String

func save_finish(res:Resource,path:String)->bool:
	# Tests and the editor may stream this same sheet during an incremental bake.
	var existing:=ResourceLoader.get_resource_uid(path) if FileAccess.file_exists(path) else -1
	var tmp:=path.get_basename()+".building."+path.get_extension()
	if ResourceSaver.save(res,tmp,ResourceSaver.FLAG_COMPRESS)!=OK:
		return false
	if existing>=0:ResourceSaver.set_uid(tmp,existing)
	return DirAccess.rename_absolute(tmp,path)==OK

func texture(name_: String) -> Texture2D:
	var image := Image.load_from_file(scratch.path_join(name_+".png"))
	if image == null:
		return null
	image.generate_mipmaps(name_.ends_with("-normal"))
	var result := PortableCompressedTexture2D.new()
	result.set_keep_compressed_buffer(true)
	result.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_BPTC)
	var path := OUT+name_+".res"
	if not save_finish(result,path):
		return null
	return load(path)

func stone_or_fabric(name_:String) -> Material:
	var result := ORMMaterial3D.new()
	result.resource_name = "Honed aggregate" if name_=="mineral" else ("Woven cotton" if name_=="linen" else "Photographic stock")
	result.vertex_color_use_as_albedo=true
	result.albedo_texture=texture(name_+"-colour")
	result.orm_texture=texture(name_+"-orm")
	result.normal_enabled=true
	result.normal_scale=.60 if name_=="mineral" else .77
	result.normal_texture=texture(name_+"-normal")
	result.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var path:=OUT+name_+".tres"
	if not result.albedo_texture or not result.orm_texture or not result.normal_texture or not save_finish(result,path):
		return null
	return load(path)

func surface(file:FileAccess,mesh:ArrayMesh,mat:Material,count:int,tangents:bool)->void:
	var bytes:=file.get_buffer(count*36)
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colours:=PackedColorArray()
	var uv:=PackedVector2Array()
	points.resize(count);normals.resize(count);colours.resize(count);uv.resize(count)
	for i in count:
		var off:=i*36
		points[i]=Vector3(bytes.decode_float(off),bytes.decode_float(off+4),bytes.decode_float(off+8))
		normals[i]=Vector3(bytes.decode_float(off+12),bytes.decode_float(off+16),bytes.decode_float(off+20))
		colours[i]=Color8(bytes[off+24],bytes[off+25],bytes[off+26],bytes[off+27]).srgb_to_linear()
		uv[i]=Vector2(bytes.decode_float(off+28),bytes.decode_float(off+32))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colours
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	tool.set_material(mat)
	if tangents:
		tool.generate_tangents()
	tool.index()
	tool.commit(mesh)

func _initialize()->void:
	scratch=OS.get_cmdline_user_args()[0]
	var selection:="" if OS.get_cmdline_user_args().size()<2 else OS.get_cmdline_user_args()[1]
	var art_path:=OUT+"collection-campaign.tres"
	if selection.is_empty():
		var image_mat:=StandardMaterial3D.new()
		image_mat.albedo_texture=texture("collections")
		image_mat.roughness=.75
		image_mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if not image_mat.albedo_texture or not save_finish(image_mat,art_path):
			quit(1)
			return
	var mats:Array[Material]=[load(OLD+"veneers.tres"),load(OLD+"metal.tres"),load("res://assets/v39retail/print.tres"),load(OLD+"diffuser.tres"),load(OLD+"grained_oak.tres"),load("res://assets/v42/retail/product-cards.tres"),load("res://assets/v42/retail/packaging.tres"),load(art_path)]
	for name_ in ["mineral","linen","scan"]:
		mats.append(stone_or_fabric(name_) if selection.is_empty() else load(OUT+name_+".tres"))
	if mats.has(null):
		quit(2)
		return
	var stats:Dictionary={}
	var models:=scratch.path_join("model")
	for f in DirAccess.get_files_at(models):
		if not f.ends_with(".bin") or not f.begins_with(selection): continue
		var file:=FileAccess.open(models.path_join(f),FileAccess.READ)
		var mesh:=ArrayMesh.new()
		var high:int=0
		for i in mats.size():
			var n:=file.get_32()
			if n:
				surface(file,mesh,mats[i],n,i>=8)
				high+=n/3
		if file.get_position()!=file.get_length():
			printerr(f," wrong data length")
			quit(3)
			return
		var fac:=ImporterMesh.from_mesh(mesh)
		fac.generate_lods(49.,85.,[])
		mesh=fac.get_mesh()
		mesh.resource_name="V43 atelier "+f.get_basename()
		var path:=FITS+f.get_basename()+".res"
		var uid:=ResourceLoader.get_resource_uid(path)
		var tmp:=FITS+f.get_basename()+".v43.res"
		if ResourceSaver.save(mesh,tmp,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(4)
			return
		if uid>=0: ResourceSaver.set_uid(tmp,uid)
		if DirAccess.rename_absolute(tmp,path)!=OK:
			quit(5)
			return
		var bounds:=mesh.get_aabb()
		stats[f.get_basename()]={"triangles":high,"surfaces":mesh.get_surface_count(),"min":[bounds.position.x,bounds.position.y,bounds.position.z],"max":[bounds.end.x,bounds.end.y,bounds.end.z]}
	var record:=FileAccess.open(scratch.path_join("models-baked"+selection+".json"),FileAccess.WRITE)
	record.store_string(JSON.stringify(stats))
	record.close()
	print("BAKED_V43_TENANT_EQUIPMENT ",stats.size())
	quit()
