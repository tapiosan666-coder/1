extends "res://authoring/v43/retail/bake.gd"
## Native indexed meshes, BC7 mipmapped stock and real, streamed spatial scenes.
const NEW:="res://assets/v44/retail/"
var mats:Array[Material]
var stats:Dictionary={}
var crate_models:Dictionary={}
var crate_instances:Dictionary={}

func print_material(label:String) -> Material:
	var image:=Image.load_from_file(scratch.path_join(label+".png"))
	if image==null:return null
	image.generate_mipmaps()
	var tex:=PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_BPTC)
	var path:=NEW+label+".res"
	if not save_finish(tex,path):return null
	var paper:=StandardMaterial3D.new()
	paper.resource_name="V44 print / "+label
	paper.albedo_texture=load(path)
	paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paper.roughness=.71 if label=="jackets" else .58
	path=NEW+label+".tres"
	if not save_finish(paper,path):return null
	return load(path)

func model(file_path:String,lod:bool) -> ArrayMesh:
	var f:=FileAccess.open(file_path,FileAccess.READ)
	var mesh:=ArrayMesh.new()
	var triangles:int=0
	for i in mats.size():
		var n:=f.get_32()
		if n:
			surface(f,mesh,mats[i],n,i>=8 and i<=10)
			triangles+=n/3
	if f.get_position()!=f.get_length():return null
	if lod:
		var fac:=ImporterMesh.from_mesh(mesh)
		fac.generate_lods(46.,84.,[])
		mesh=fac.get_mesh()
	mesh.resource_name="V44 "+file_path.get_file().get_basename()
	var bounds:=mesh.get_aabb()
	stats[mesh.resource_name]={"triangles":triangles,"surfaces":mesh.get_surface_count(),"aabb_min":[bounds.position.x,bounds.position.y,bounds.position.z],"aabb_max":[bounds.end.x,bounds.end.y,bounds.end.z]}
	return mesh

func write_index(rows:Array) -> bool:
	var path:=NEW+"index.json"
	var f:=FileAccess.open(path+".building",FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(rows));f.close()
	return DirAccess.rename_absolute(path+".building",path)==OK

## Native sales kits are referenced by both the normal loader and the older prepared
## floor plans. Preserve their measured frame and use the same key for replacement.
func replace_stock() -> bool:
	var notes:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(scratch.path_join("stock-build.json")))
	for key:String in notes:
		var path:="res://assets/v40retail/sales/shared/"+key+".res"
		var old:=ResourceLoader.load(path,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		if not old:return false
		var built:=model(scratch.path_join("native-stock").path_join(key+".bin"),true)
		if not built:return false
		var mesh:=ArrayMesh.new()
		for src:ArrayMesh in [old,built]:
			for i in src.get_surface_count():
				var mat:=src.surface_get_material(i)
				if src==old and not mat.resource_name in notes[key].kept_materials:continue
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src.surface_get_arrays(i))
				mesh.surface_set_material(mesh.get_surface_count()-1,mat)
		var imp:=ImporterMesh.from_mesh(mesh)
		imp.generate_lods(49.,84.,[])
		mesh=imp.get_mesh();mesh.resource_name="V44 supported stock "+key
		if not save_finish(mesh,path):return false
	return true

func crate_library() -> bool:
	crate_instances=JSON.parse_string(FileAccess.get_file_as_string(scratch.path_join("produce-instances.json")))
	for design in 4:
		var mesh:=model(scratch.path_join("produce-library/produce-case-%d.bin"%design),true)
		var dest:=NEW+"produce-case-%d.res"%design
		if not mesh or not save_finish(mesh,dest):return false
		crate_models[design]=load(dest)
	return true

func fit_crates(scene:Node3D,label:String,world_box:AABB) -> AABB:
	var grouped:Dictionary={}
	for slot:Array in crate_instances.get(label,[]):
		var i:=int(slot[0]);var xf:=Transform3D(Basis(Vector3.UP,slot[4]).scaled_local(Vector3(slot[5],slot[6],slot[6])),Vector3(slot[1],slot[2],slot[3]))
		if not grouped.has(i):grouped[i]=[]
		grouped[i].append(xf)
	for i:int in grouped:
		var copies:Array=grouped[i]
		var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.mesh=crate_models[i]
		multi.instance_count=copies.size()
		var box:AABB
		for k in copies.size():
			var tr:Transform3D=copies[k];multi.set_instance_transform(k,tr)
			var part:AABB=tr*multi.mesh.get_aabb()
			box=part if k==0 else box.merge(part)
		multi.custom_aabb=box
		var mm:=MultiMeshInstance3D.new();mm.name="VegetableTrays%d"%i;mm.multimesh=multi
		mm.custom_aabb=box;mm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scene.add_child(mm);mm.owner=scene
		world_box=world_box.merge(box)
	return world_box

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	scratch=args[0]
	var tag:=args[1]
	var fixtures:=tag=="pilot" or "--fixtures" in args
	mats=[load(OLD+"veneers.tres"),load(OLD+"metal.tres"),load("res://assets/v39retail/print.tres"),load(OLD+"diffuser.tres"),load(OLD+"grained_oak.tres"),load("res://assets/v42/retail/product-cards.tres"),load("res://assets/v42/retail/packaging.tres"),load(OUT+"collection-campaign.tres"),load(OUT+"mineral.tres"),load(OUT+"linen.tres"),load(OUT+"scan.tres")]
	for label:String in ["jackets","directories"]:
		var m:Material=print_material(label) if "--prints" in args or not ResourceLoader.exists(NEW+label+".tres") else load(NEW+label+".tres")
		if m==null:
			printerr("Missing print material ",label);quit(1);return
		mats.append(m)
	if fixtures:
		for filename in DirAccess.get_files_at(scratch.path_join("model")):
			if not filename.ends_with(".bin"):continue
			var mesh:=model(scratch.path_join("model").path_join(filename),true)
			if mesh==null or not save_finish(mesh,FITS+filename.get_basename()+".res"):
				printerr(filename);quit(2);return
	if tag=="stock":
		if not replace_stock():
			quit(8);return
		var data:=FileAccess.open(scratch.path_join("stock-baked.json"),FileAccess.WRITE)
		data.store_string(JSON.stringify(stats));data.close()
		print("V44 RESTOCK ",stats.size());quit();return
	if tag=="produce" and not crate_library():
		quit(9);return
	var index:Array=[]
	var cells:Array=JSON.parse_string(FileAccess.get_file_as_string(scratch.path_join(tag+"-cells.json")))
	for row:Array in cells:
		var label:String=row[0];var path:=NEW+"rooms/"+label+".scn"
		var mesh:=model(scratch.path_join(tag+"-rooms").path_join(label+".bin"),true)
		if mesh==null:
			printerr(label);quit(3);return
		var scene:=Node3D.new();scene.name="SalesFloorFinish"
		var layer:=MeshInstance3D.new();layer.name="Joinery"
		layer.mesh=mesh;layer.position=Vector3(row[1],row[2],row[3])
		layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scene.add_child(layer);layer.owner=scene
		var bounds:=layer.transform*mesh.get_aabb()
		if tag=="produce":bounds=fit_crates(scene,label,bounds)
		var packed:=PackedScene.new();var ok:=packed.pack(scene)
		var centre:Vector3=bounds.get_center()
		var extent:=Vector2(bounds.size.x,bounds.size.z).length()*.5
		index.append([path,centre.x,centre.y,centre.z,extent,bounds.size.y*.5,3.0])
		scene.free()
		if ok!=OK or not save_finish(packed,path):
			printerr(path);quit(4);return
	if tag=="produce":
		var existing:Array=JSON.parse_string(FileAccess.get_file_as_string(NEW+"index.json"))
		for row:Array in existing:
			if not str(row[0]).get_file().begins_with("crop_"):index.append(row)
	if not write_index(index):
		quit(5);return
	var f:=FileAccess.open(scratch.path_join(tag+"-baked.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(stats));f.close()
	print("V44 RETAIL ",tag," / ",index.size()," streamed rooms / ",stats.size()," meshes")
	quit()
