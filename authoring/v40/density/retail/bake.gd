extends SceneTree
const OUT := "res://assets/v40/density/retail/"
const STUDIO := "res://assets/v36/studios/"
var materials: Array[Material] = []
var indexes: Array=[]
var triangles := 0
var lod_surfaces := 0
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var dir:=ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	var im:=Image.load_from_file(args[1])
	if im==null:return failed("atlas")
	im.generate_mipmaps()
	var tex:=PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.93)
	if ResourceSaver.save(tex,OUT+"collection.res",ResourceSaver.FLAG_COMPRESS)!=OK:return failed("texture")
	var print_stock:=StandardMaterial3D.new()
	print_stock.albedo_texture=load(OUT+"collection.res")
	print_stock.roughness=.82
	print_stock.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ResourceSaver.save(print_stock,OUT+"campaign.tres")!=OK:return failed("ink")
	for key in ["veneers","metal","paper","diffuser","grained_oak","campaign"]:
		if key=="paper":materials.append(load("res://assets/v39retail/print.tres"))
		elif key=="campaign":materials.append(load(OUT+"campaign.tres"))
		else: materials.append(load(STUDIO+key+".tres"))
	if materials.has(null):return failed("finishes")
	var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join("cells.json")))
	for row in rows:
		if not save_scene(row,args[0]):return failed(str(row.name))
	var out:=FileAccess.open(OUT+"index.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(indexes));out.close()
	print("RETAIL_CELLS ",indexes.size()," triangles ",triangles," surfaces with distance LOD ",lod_surfaces)
	quit(0)

func failed(value: String):
	printerr("BAKE FAILED "+value)
	quit(4)

func v3(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])

func save_scene(r: Dictionary, folder:String)->bool:
	var file:=FileAccess.open(folder.path_join(r.name+".bin"),FileAccess.READ)
	var staging:=ImporterMesh.new()
	var expected:=0
	for surface in 6:
		var count:=file.get_32();var ic:=file.get_32()
		if count==0:continue
		var bytes:=file.get_buffer(count*36)
		var idx:=file.get_buffer(ic*4).to_int32_array()
		var pos:=PackedVector3Array();pos.resize(count)
		var norm:=PackedVector3Array();norm.resize(count)
		var uv:=PackedVector2Array();uv.resize(count)
		var color:=PackedColorArray();color.resize(count)
		for j in count:
			var off:=j*36
			pos[j]=Vector3(bytes.decode_float(off),bytes.decode_float(off+4),bytes.decode_float(off+8))
			norm[j]=Vector3(bytes.decode_float(off+12),bytes.decode_float(off+16),bytes.decode_float(off+20))
			uv[j]=Vector2(bytes.decode_float(off+28),bytes.decode_float(off+32))
			color[j]=Color8(bytes[off+24],bytes[off+25],bytes[off+26],bytes[off+27]).srgb_to_linear()
		var ar:=[];ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX]=pos;ar[Mesh.ARRAY_NORMAL]=norm;ar[Mesh.ARRAY_COLOR]=color;ar[Mesh.ARRAY_TEX_UV]=uv;ar[Mesh.ARRAY_INDEX]=idx
		staging.add_surface(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},materials[surface])
		triangles+=ic/3
		expected+=1
	if file.get_length()!=file.get_position():return false
	staging.generate_lods(50.,105.,[])
	for i in staging.get_surface_count():
		if staging.get_surface_lod_count(i)>0:lod_surfaces+=1
	var mesh:=staging.get_mesh()
	if mesh==null or mesh.get_surface_count()!=expected:return false
	var scene:=Node3D.new();scene.name="TenantInteriors"
	var inst:=MeshInstance3D.new(); inst.mesh=mesh;inst.name="ProductGallery"
	inst.position=v3(r.origin)
	inst.visibility_range_end=76+r.radius;inst.visibility_range_end_margin=4.
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(inst);inst.owner=scene
	var body:=StaticBody3D.new();body.name="DisplayCabinets"
	scene.add_child(body);body.owner=scene
	for site in r.sites:
		var collision:=CollisionShape3D.new()
		collision.name=site.id+"_"+str(body.get_child_count())
		var shape:=BoxShape3D.new()
		# Customer-side cabinets use a collidable toe kick; nothing protrudes beyond it.
		shape.size=Vector3(site.w-.045,1.14,site.d-.035);collision.shape=shape
		collision.rotation.y=site.yaw;collision.position=v3(site.p)+Vector3.UP*.57
		body.add_child(collision);collision.owner=scene
	var path:String=OUT+r.name+".scn"
	var pack:=PackedScene.new();var ok:=pack.pack(scene)==OK and ResourceSaver.save(pack,path,ResourceSaver.FLAG_COMPRESS)==OK
	scene.free()
	if ok:indexes.append({"wing":r.wing,"floor":r.floor,"center":r.center,"radius":r.radius,"path":path})
	return ok
