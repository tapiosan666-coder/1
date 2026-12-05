extends SceneTree
## Convert the metre-based workshop meshes to native streamed resources.
const DEST := "res://assets/arcades/"
const LOD := preload("res://authoring/v40retail/mesh_lods.gd")
var materials: Dictionary
var stage: String

func _initialize() -> void:
	bake.call_deferred()

func vec(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func paint(roughness: float, double_sided: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = roughness
	if double_sided: m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func build_mesh(spec: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for s: Array in spec.surfaces:
		var f := FileAccess.open(stage.path_join(s[1]), FileAccess.READ)
		var nv := f.get_32()
		var ni := f.get_32()
		var bytes := f.get_buffer(nv*36)
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		for i in nv:
			var o := i*36
			verts.append(Vector3(bytes.decode_float(o),bytes.decode_float(o+4),bytes.decode_float(o+8)))
			normals.append(Vector3(bytes.decode_float(o+12),bytes.decode_float(o+16),bytes.decode_float(o+20)))
			uvs.append(Vector2(bytes.decode_float(o+24),bytes.decode_float(o+28)))
			colors.append(Color8(bytes[o+32],bytes[o+33],bytes[o+34]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=verts
		arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_TEX_UV]=uvs
		arrays[Mesh.ARRAY_COLOR]=colors
		arrays[Mesh.ARRAY_INDEX]=f.get_buffer(ni*4).to_int32_array()
		if s[0]=="metal":
			var surface:=SurfaceTool.new()
			surface.create_from_arrays(arrays)
			surface.generate_tangents()
			arrays=surface.commit_to_arrays()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(mesh.get_surface_count()-1,materials[s[0]])
		mesh.surface_set_name(mesh.get_surface_count()-1,s[0])
	LOD.append_for_distance(mesh)
	return mesh

func own(cell: Node, parent: Node, child: Node, title: String) -> void:
	child.name=title
	parent.add_child(child,true)
	child.owner=cell

func bake() -> void:
	stage=OS.get_cmdline_user_args()[0]
	var paper:=paint(.81)
	paper.albedo_texture=load(DEST+"printed-editions.webp")
	paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var parchment:=paint(.73,true)
	parchment.emission_enabled=true
	parchment.emission=Color("#d6a875")
	parchment.emission_energy_multiplier=.16
	materials={"parchment":parchment,"matte":paint(.72),"silk":paint(.69,true),"fruit":paint(.41),"print":paper,
		"wood":load("res://assets/v44/architecture/wood.tres"),"metal":load("res://assets/v43/horology/metal.tres"),
		"stone":load("res://assets/v43/horology/stone.tres"),"lamp":load("res://assets/v43/horology/opal.tres"),
		"glaze":load("res://assets/v43/horology/glaze.tres"),"glass":load("res://assets/v44/resort/low-iron-glass.tres")}
	var catalog: Array=[]
	var specs: Array=JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("works.json")))
	for spec: Dictionary in specs:
		var cell:=Node3D.new()
		cell.name=spec.id
		var datum:=Node3D.new()
		datum.position=vec(spec.pos)
		datum.rotation.y=spec.yaw
		own(cell,cell,datum,"Datum")
		var model:=MeshInstance3D.new()
		model.mesh=build_mesh(spec)
		own(cell,datum,model,"Joinery")
		if not spec.boxes.is_empty():
			var body:=StaticBody3D.new()
			own(cell,datum,body,"FixedCasework")
			for b: Array in spec.boxes:
				var c:=CollisionShape3D.new()
				var shape:=BoxShape3D.new()
				shape.size=Vector3(b[3],b[4],b[5])
				c.position=vec(b)
				c.shape=shape
				own(cell,body,c,"Envelope")
		for source: Array in spec.spots:
			var spot:=SpotLight3D.new()
			spot.position=vec(source)
			spot.basis=Basis.looking_at(Vector3(source[3],source[4],source[5])-spot.position,Vector3.UP)
			spot.light_color=Color("#ffe1b2")
			spot.light_energy=.78
			spot.spot_range=3.15
			spot.spot_angle=43
			spot.distance_fade_enabled=true
			spot.distance_fade_begin=13.
			spot.distance_fade_length=8.
			own(cell,datum,spot,"ShelfLight")
		var bounds:AABB=datum.transform*model.get_aabb()
		# Sightline through the B atrium includes its ground floor. The mesh
		# bounds alone would discard the overhead work from the ground camera.
		if spec.id=="MeridianWeave":
			bounds=bounds.expand(Vector3(0,0,5.51))
		var centre:=bounds.get_center()
		var filename:=DEST+str(spec.id)+".scn"
		var packed:=PackedScene.new()
		assert(packed.pack(cell)==OK)
		assert(ResourceSaver.save(packed,filename,ResourceSaver.FLAG_COMPRESS)==OK)
		catalog.append([filename,centre.x,centre.y,centre.z,Vector2(bounds.size.x,bounds.size.z).length()*.5+.35,bounds.size.y*.5+.15,spec.reach])
		cell.free()
	var file:=FileAccess.open(DEST+"index.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(catalog))
	file.close()
	print("Baked ",catalog.size()," architectural districts")
	quit()
