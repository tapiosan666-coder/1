extends SceneTree
const OUT := "res://assets/v43/resort/"
const Garden := "res://assets/v42/gardens/"
const Lod := preload("res://authoring/v40retail/mesh_lods.gd")
var mats := {}
func v(p:Array)->Vector3:return Vector3(p[0],p[1],p[2])
func _initialize():call_deferred("bake")
func save(res:Resource,path:String)->Resource:
	assert(ResourceSaver.save(res,path,ResourceSaver.FLAG_COMPRESS)==OK,path)
	return load(path)
func attach(root_node:Node,parent:Node,n:Node,title:String):
	n.name=title
	parent.add_child(n,true)
	n.owner=root_node
func bake():
	var path:=OS.get_cmdline_user_args()[0]
	var specs:Array=JSON.parse_string(FileAccess.get_file_as_string(path+"/works.json"))
	for id:String in ["stone","timber","metal","soil","gravel"]:mats[id]=load(Garden+id+".tres")
	mats["enamel"]=load("res://assets/v42/commons/enamel.tres")
	mats["lamp"]=load("res://assets/v42/commons/lamp.tres")
	var pigment:=StandardMaterial3D.new()
	pigment.vertex_color_use_as_albedo=true;pigment.vertex_color_is_srgb=true;pigment.cull_mode=BaseMaterial3D.CULL_DISABLED;pigment.roughness=.75
	mats["pigment"]=save(pigment,OUT+"pigment.tres")
	var im:=Image.load_from_file(path+"/prints.png");im.generate_mipmaps()
	var ink:=StandardMaterial3D.new()
	ink.albedo_texture=save(ImageTexture.create_from_image(im),OUT+"print-sheet.res");ink.roughness=.68;ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mats["print"]=save(ink,OUT+"prints.tres")
	for id:String in ["water","spray"]:
		var water:=ShaderMaterial.new();water.shader=load(OUT+id+".gdshader");mats[id]=save(water,OUT+id+".tres")
	var limestone:=StandardMaterial3D.new()
	limestone.vertex_color_use_as_albedo=true;limestone.vertex_color_is_srgb=true;limestone.cull_mode=BaseMaterial3D.CULL_DISABLED
	var maps:={}
	for kind in ["color","normal","rough"]:
		var image:=Image.load_from_file(path+"/stone_"+kind+".png");image.generate_mipmaps()
		maps[kind]=save(ImageTexture.create_from_image(image),OUT+"limestone-"+kind+".res")
	limestone.albedo_texture=maps.color;limestone.normal_enabled=true;limestone.normal_texture=maps.normal;limestone.normal_scale=.45
	limestone.roughness_texture=maps.rough;limestone.roughness=.91;limestone.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var wear=save(limestone,OUT+"honed-limestone.tres")
	var index:Array=[];var total:=0
	for spec:Dictionary in specs:
		var mesh:=ArrayMesh.new();mesh.resource_name=spec.id
		for surface:Array in spec.surfaces:
			var f:=FileAccess.open(path.path_join(surface[1]),FileAccess.READ)
			var nv:=f.get_32();var ni:=f.get_32();total+=ni/3;var raw:=f.get_buffer(nv*36)
			var stone:bool=surface[0]=="stone" and (String(spec.id).begins_with("WearingCourse") or String(spec.id).begins_with("BakerArcade"))
			var tangents:=PackedFloat32Array()
			if stone:tangents.resize(nv*4)
			var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var uvs:=PackedVector2Array();var colors:=PackedColorArray()
			vertices.resize(nv);normals.resize(nv);uvs.resize(nv);colors.resize(nv)
			for i in nv:
				var o:=i*36;vertices[i]=Vector3(raw.decode_float(o),raw.decode_float(o+4),raw.decode_float(o+8));normals[i]=Vector3(raw.decode_float(o+12),raw.decode_float(o+16),raw.decode_float(o+20))
				uvs[i]=Vector2(raw.decode_float(o+24),raw.decode_float(o+28));colors[i]=Color8(raw[o+32],raw[o+33],raw[o+34])
				if stone:
					var n:Vector3=normals[i].abs();var q:Vector3=vertices[i]
					var from_above:=n.y>maxf(n.x,n.z)
					var from_side:=not from_above and n.x>n.z
					uvs[i]=Vector2(q.x,q.z)*.74 if from_above else Vector2(q.z,q.y)*.74 if from_side else Vector2(q.x,q.y)*.74
					var along:=Vector3.BACK if from_side else Vector3.RIGHT
					along=(along-normals[i]*along.dot(normals[i])).normalized()
					tangents[4*i]=along.x;tangents[4*i+1]=along.y;tangents[4*i+2]=along.z
					tangents[4*i+3]=signf(normals[i].cross(along).dot(Vector3.BACK if from_above else Vector3.UP))
			var arr:=[];arr.resize(Mesh.ARRAY_MAX);arr[Mesh.ARRAY_VERTEX]=vertices;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_COLOR]=colors;arr[Mesh.ARRAY_TEX_UV]=uvs;arr[Mesh.ARRAY_INDEX]=f.get_buffer(ni*4).to_int32_array()
			if stone:arr[Mesh.ARRAY_TANGENT]=tangents
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);mesh.surface_set_material(mesh.get_surface_count()-1,wear if stone else mats[surface[0]]);mesh.surface_set_name(mesh.get_surface_count()-1,surface[0])
		Lod.append_for_distance(mesh)
		var cell:=Node3D.new();cell.name=spec.id
		var anchor:=Node3D.new();anchor.position=v(spec.pos);anchor.rotation.y=spec.yaw;attach(cell,cell,anchor,"Datum")
		var visual:=MeshInstance3D.new();visual.mesh=mesh;attach(cell,anchor,visual,"Architecture")
		var phys:=StaticBody3D.new()
		if spec.boxes.size()+spec.round.size()+spec.ground.size()>0:attach(cell,anchor,phys,"Built_fabric")
		else:phys.free()
		if not spec.ground.is_empty():
			var faces:=PackedVector3Array()
			for pt:Array in spec.ground:faces.append(v(pt))
			var shell:=ConcavePolygonShape3D.new();shell.backface_collision=true;shell.set_faces(faces)
			var coll:=CollisionShape3D.new();coll.shape=shell;attach(cell,phys,coll,"Cast_shell")
		for box:Array in spec.boxes:
			var c:=CollisionShape3D.new();c.position=v(box);var shape:=BoxShape3D.new();shape.size=Vector3(box[3],box[4],box[5]);c.shape=shape;attach(cell,phys,c,"Solid")
		for cyl:Array in spec.round:
			var shape:=CylinderShape3D.new();shape.radius=cyl[3];shape.height=cyl[4]
			var c:=CollisionShape3D.new();c.position=v(cyl);c.shape=shape;attach(cell,phys,c,"Drum")
		if spec.id in ["KilnCounter","PatisserieWindow"]:
			for x in [-1.22,1.22]:
				var lamp:=SpotLight3D.new();lamp.position=Vector3(x,2.90,.77);lamp.rotation_degrees.x=-73.;lamp.spot_angle=39.;lamp.spot_range=3.9
				lamp.light_energy=1.12;lamp.light_color=Color("#ffd29e" if spec.id=="KilnCounter" else "#ffe7cb")
				lamp.shadow_enabled=false;lamp.distance_fade_enabled=true;lamp.distance_fade_begin=18.;lamp.distance_fade_length=12.
				attach(cell,anchor,lamp,"Display_spot")
		var bounds:AABB=anchor.transform*mesh.get_aabb();var center:=bounds.get_center()
		var filename:=OUT+str(spec.id)+".scn";var pack:=PackedScene.new();assert(pack.pack(cell)==OK);save(pack,filename)
		index.append([filename,snappedf(center.x,.01),snappedf(center.y,.01),snappedf(center.z,.01),snappedf(Vector2(bounds.size.x,bounds.size.z).length()*.5+.32,.01),snappedf(bounds.size.y*.5+.12,.01),spec.reach])
		cell.free()
	var file:=FileAccess.open(OUT+"index.json",FileAccess.WRITE);file.store_string(JSON.stringify(index));file.close()
	print("RESORT ",index.size()," districts; ",total," authored triangles")
	quit()
