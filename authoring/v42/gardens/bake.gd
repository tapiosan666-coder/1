extends SceneTree

const DEST := "res://assets/v42/gardens/"
const GARDEN_LEAF := "res://assets/v41/landmarks/leaf-spray.res"
const SEASONS := "res://assets/v42/gardens/phenology.gdshader"
var shared:Dictionary
var species:Dictionary

func xyz(p:Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

func save_resource(res: Resource,path:String) -> Resource:
	if ResourceSaver.save(res,path,ResourceSaver.FLAG_COMPRESS)!=OK:
		push_error("Could not write "+path)
		quit(2)
		return null
	return load(path)

func materials(stage:String):
	for key:String in ["stone","gravel","timber","soil","metal","turf"]:
		var m:=StandardMaterial3D.new()
		m.vertex_color_use_as_albedo=true
		m.vertex_color_is_srgb=true
		m.roughness={"stone":.83,"gravel":.96,"timber":.57,"soil":1.,"metal":.41,"turf":.96}[key]
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		if key=="metal":
			m.metallic=.49
		elif key in ["timber","gravel","turf"]:
			var grain:String={"timber":"timber.png","gravel":"aggregate.png","turf":"turf.png"}[key]
			var image:=Image.load_from_file(stage.path_join(grain))
			image.generate_mipmaps()
			m.albedo_texture=save_resource(ImageTexture.create_from_image(image),DEST+key+"_grain.res")
		shared[key]=save_resource(m,DEST+key+".tres")
	for key:String in ["enamel","foliage"]:
		var m:=ShaderMaterial.new()
		m.shader=load(SEASONS)
		m.set_shader_parameter("leaf_sheet",key=="foliage")
		if key=="foliage":
			m.set_shader_parameter("foliage_print",load(GARDEN_LEAF))
		shared[key]=save_resource(m,DEST+key+".tres")

func make_mesh(s:Dictionary,stage:String,hard:bool) -> ArrayMesh:
	var mesh:=ArrayMesh.new()
	mesh.resource_name=s.id
	for surface:Array in s.surfaces:
		var f:=FileAccess.open(stage.path_join(surface[1]),FileAccess.READ)
		var nv:=f.get_32()
		var ni:=f.get_32()
		var data:=f.get_buffer(nv*36)
		var verts:=PackedVector3Array()
		var norms:=PackedVector3Array()
		var uv:=PackedVector2Array()
		var colours:=PackedColorArray()
		verts.resize(nv);norms.resize(nv);uv.resize(nv);colours.resize(nv)
		for j in nv:
			var o:=j*36
			verts[j]=Vector3(data.decode_float(o),data.decode_float(o+4),data.decode_float(o+8))
			norms[j]=Vector3(data.decode_float(o+12),data.decode_float(o+16),data.decode_float(o+20))
			uv[j]=Vector2(data.decode_float(o+24),data.decode_float(o+28))
			var colour:=Color8(data[o+32],data[o+33],data[o+34])
			if surface[0] in ["enamel","foliage"]:
				colour=colour.srgb_to_linear()
				if surface[0]=="enamel":
					var tree:bool=String(s.id).begins_with("serviceberry")
					uv[j].x=0. if tree else clampf(verts[j].y,0.,1.)
					uv[j].y=0. if tree else .30 if String(s.id).begins_with("sedge") or String(s.id).begins_with("rush") else .55
			colours[j]=colour
		var arr:Array=[];arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX]=verts;arr[Mesh.ARRAY_NORMAL]=norms;arr[Mesh.ARRAY_TEX_UV]=uv
		arr[Mesh.ARRAY_COLOR]=colours;arr[Mesh.ARRAY_INDEX]=f.get_buffer(ni*4).to_int32_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		mesh.surface_set_material(mesh.get_surface_count()-1,shared[surface[0]])
	if hard:
		preload("res://authoring/v40retail/mesh_lods.gd").append_for_distance(mesh)
	return mesh

func child(root_node:Node,parent:Node,node:Node,title:String):
	node.name=title;parent.add_child(node);node.owner=root_node

func plant_groups(scene:Node3D,group:Node3D,items:Dictionary) -> bool:
	for plant:String in items:
		var positions:Array=items[plant]
		for tier in ["","_distance"]:
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D; mm.use_colors=true
			mm.mesh=species[plant+tier]
			mm.instance_count=positions.size()
			var bounds:=AABB()
			for i in positions.size():
				var r:Array=positions[i]
				var basis:=Basis(Vector3.UP,r[3]).scaled(Vector3(r[4],r[5],r[4]))
				var tr:=Transform3D(basis,Vector3(r[0],r[1],r[2])-group.position)
				mm.set_instance_transform(i,tr)
				var box:AABB=tr*mm.mesh.get_aabb()
				bounds=box if i==0 else bounds.merge(box)
				mm.set_instance_color(i,Color(r[6]))
			mm.custom_aabb=bounds.grow(.15)
			if mm.buffer.size()!=16*positions.size():
				push_error("Garden baking needs a rendering device for MultiMesh serialization. Use Xvfb and Forward+ on Linux.")
				return false
			var mmi:=MultiMeshInstance3D.new();mmi.multimesh=mm
			child(scene,group,mmi,plant+tier)
			var transition:=47.0 if plant=="serviceberry" else 35.0
			if tier.is_empty():
				mmi.visibility_range_end=transition;mmi.visibility_range_end_margin=0.0
			else:
				mmi.visibility_range_begin=transition;mmi.visibility_range_begin_margin=0.0
			if plant!="serviceberry": mmi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return true

func _initialize():
	var stage:String=OS.get_cmdline_user_args()[0]
	var specs:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("geometry.json")))
	materials(stage)
	for record:Dictionary in specs.species:
		var mesh:=make_mesh(record,stage,false)
		species[record.id]=save_resource(mesh,DEST+str(record.id)+".res")
	var index:Array=[]
	for record:Dictionary in specs.cells:
		var scene:=Node3D.new()
		scene.name=record.id
		var group:=Node3D.new()
		child(scene,scene,group,"Landscape")
		group.position=xyz(record.pos)
		var node:=MeshInstance3D.new();node.mesh=make_mesh(record,stage,true)
		child(scene,group,node,"TerraceAndArchitecture")
		var triangles:=PackedVector3Array()
		for p:Array in record.ground:triangles.push_back(xyz(p))
		if triangles.size():
			var shape:=ConcavePolygonShape3D.new();shape.set_faces(triangles)
			shape.backface_collision=true
			var body:=StaticBody3D.new();child(scene,group,body,"WalkAndFittings")
			var collision:=CollisionShape3D.new();collision.shape=shape;child(scene,body,collision,"Surface")
		if not plant_groups(scene,group,record.plants):
			scene.free();quit(4);return
		var bb:AABB=node.mesh.get_aabb()
		# Include actual plant crowns and instances whose origin is just beyond a mesh edge.
		for plant:String in record.plants:
			var plant_bounds:AABB=species[plant].get_aabb()
			for r:Array in record.plants[plant]:
				var basis:=Basis(Vector3.UP,r[3]).scaled(Vector3(r[4],r[5],r[4]))
				var tr:=Transform3D(basis,Vector3(r[0],r[1],r[2])-group.position)
				bb=bb.merge(tr*plant_bounds)
		var pack:=PackedScene.new()
		if pack.pack(scene)!=OK:
			push_error("Pack failed "+str(record.id));quit(3);return
		var path:String=DEST+record.id+".scn"
		if ResourceSaver.save(pack,path,ResourceSaver.FLAG_COMPRESS)!=OK:quit(3);return
		var centre:=group.position+bb.get_center()
		index.append([path,snappedf(centre.x,.01),snappedf(centre.y,.01),snappedf(centre.z,.01),snappedf(Vector2(bb.size.x,bb.size.z).length()*.5+.15,.01),snappedf(bb.size.y*.5+.15,.01),110.])
		scene.free()
	var f:=FileAccess.open(DEST+"index.json",FileAccess.WRITE);f.store_string(JSON.stringify(index))
	print("Saved ",index.size()," rain court cells and ",species.size()," authored plant meshes.")
	quit()
