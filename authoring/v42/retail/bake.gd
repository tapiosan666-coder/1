extends SceneTree
const OUT:="res://assets/v42/retail/"
var plate_material:StandardMaterial3D
var index:Array=[]
var model_cache:Dictionary={}
var multi_count:=0
var instances:=0

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var im:=Image.load_from_file(args[0].path_join("identities.png"))
	im.generate_mipmaps()
	# BC7 preserves small printed type and uploads every mip without a runtime WebP decode.
	var tex:=PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_BPTC)
	if ResourceSaver.save(tex,OUT+"stockrooms.res",ResourceSaver.FLAG_COMPRESS)!=OK:return fail("ticket atlas")
	plate_material=StandardMaterial3D.new()
	plate_material.albedo_texture=load(OUT+"stockrooms.res")
	plate_material.roughness=.83
	plate_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ResourceSaver.save(plate_material,OUT+"shop-labels.tres")!=OK:return fail("ticket stock")
	plate_material=load(OUT+"shop-labels.tres")
	for r in JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join("cells.json"))):
		if not write_cell(r):return fail(str(r.name))
	var file:=FileAccess.open(OUT+"index.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(index));file.close()
	print("BAKED RETAIL ",index.size()," cells, ",instances," instances, ",model_cache.size()," shared models, ",multi_count," MultiMesh batches")
	quit(0)

func fail(reason:String):
	printerr("RETAIL BAKE ",reason);quit(3)

func v3(a:Array)->Vector3:
	return Vector3(a[0],a[1],a[2])

func label(st:SurfaceTool,xf:Transform3D,r:Dictionary)->void:
	var center:=Vector3(0,.41,.505)
	var size:=Vector2(.67,.14)
	if r.rail:
		center=Vector3(0,.589,-.158);size=Vector2(1.48,.134)
	elif r.category=="apparel":
		center=Vector3(.69,.58,.447);size=Vector2(.53,.13)
	elif r.category in ["home","furniture","garden","toy","sports"]:
		center=Vector3(-.37,.636,.311);size=Vector2(.53,.12)
	elif r.category=="electronics":
		center=Vector3(.56,.73,.450);size=Vector2(.64,.12)
	elif r.category=="book":
		center=Vector3(0,.25,.505);size=Vector2(.62,.15)
	# Thin laminated card in a projecting ticket holder. Its face lies against the fixture rail.
	var p:=[center+Vector3(-size.x/2,-size.y/2,0),center+Vector3(size.x/2,-size.y/2,0),center+Vector3(size.x/2,size.y/2,0),center+Vector3(-size.x/2,size.y/2,0)]
	var i:int=r.ticket
	var start:=Vector2(i%16/16.,floorf(i/16.)/64.)
	var uv:=[Vector2(.014,.967),Vector2(.986,.967),Vector2(.986,.033),Vector2(.014,.033)]
	var normal:Vector3=(xf.basis*Vector3.BACK).normalized()
	for j:int in [0,2,1,0,3,2]:
		st.set_normal(normal);st.set_uv(start+uv[j]/Vector2(16,64));st.add_vertex(xf*p[j])

func write_cell(r:Dictionary)->bool:
	var scene:=Node3D.new();scene.name="TenantDepartment"
	var groups:Dictionary={}
	var lo:=Vector3(INF,INF,INF);var hi:=-lo
	var labels:=0
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(plate_material)
	var body:=StaticBody3D.new();body.name="FixedEquipment";scene.add_child(body);body.owner=scene
	for row:Dictionary in r.rows:
		var p:Array=row.p
		var pos:=v3(p)
		var sx:float=float(p[4])/(3.34 if row.rail else 2.64)
		var sz:float=float(p[5])/(.44 if row.rail else 1.02)
		var sy:=1.
		if row.get("chilled",false):
			sx=p[4];sy=p[5];sz=p[5]
		var rotation:=Basis(Vector3.UP,float(p[3]))
		var basis:=rotation.scaled_local(Vector3(sx,sy,sz))
		var xf:=Transform3D(basis,pos)
		if not model_cache.has(row.model):model_cache[row.model]=load(OUT+"models/"+str(row.model)+".res")
		if model_cache[row.model]==null:return false
		if not groups.has(row.model):groups[row.model]=[]
		groups[row.model].append(xf);instances+=1
		if not row.get("chilled",false):
			label(st,xf,row);labels+=1
		var bounds:AABB=xf*(model_cache[row.model] as Mesh).get_aabb()
		lo=lo.min(bounds.position);hi=hi.max(bounds.end)
		for part:Array in row.solids:
			var collider:=CollisionShape3D.new();var box:=BoxShape3D.new()
			box.size=Vector3(part[3]*sx,part[4],part[5]*sz)
			collider.shape=box
			collider.rotation.y=float(p[3])
			collider.position=xf*v3(part)
			body.add_child(collider);collider.owner=scene
	for key:String in groups:
		var transforms:Array=groups[key]
		var inst:GeometryInstance3D
		if transforms.size()==1:
			var single:=MeshInstance3D.new();single.mesh=model_cache[key];single.transform=transforms[0];inst=single
		else:
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=model_cache[key];mm.instance_count=transforms.size()
			var pivot:Vector3=transforms[0].origin
			var data:=PackedFloat32Array()
			var bounds:AABB
			for j in transforms.size():
				var xf:Transform3D=transforms[j];xf.origin-=pivot
				var a:=xf.basis.x;var b:=xf.basis.y;var c:=xf.basis.z;var o:=xf.origin
				data.append_array(PackedFloat32Array([a.x,b.x,c.x,o.x,a.y,b.y,c.y,o.y,a.z,b.z,c.z,o.z]))
				var box:AABB=xf*(mm.mesh.get_aabb())
				bounds=bounds.merge(box) if j>0 else box
			mm.buffer=data;mm.custom_aabb=bounds
			var group:=MultiMeshInstance3D.new();group.multimesh=mm;group.position=pivot;group.custom_aabb=bounds;inst=group;multi_count+=1
		inst.name=key
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Resource LOD and natural district retention handle long views. Individual fixtures
		# use the renderer's AABB centre for distance, with an outer range beyond the browse zone.
		inst.visibility_range_end=58.0;inst.visibility_range_end_margin=3.
		scene.add_child(inst);inst.owner=scene
		if key.begins_with("shelf_"):
			var distant_mesh:=load(OUT+"models/"+key+"_distance.res") as Mesh
			if not distant_mesh:return false
			var silhouette:GeometryInstance3D
			if inst is MultiMeshInstance3D:
				var mm_far:MultiMesh=inst.multimesh.duplicate()
				mm_far.mesh=distant_mesh
				var far_instances:=MultiMeshInstance3D.new();far_instances.multimesh=mm_far;silhouette=far_instances
			else:
				var far_instance:=MeshInstance3D.new();far_instance.mesh=distant_mesh;silhouette=far_instance
			silhouette.transform=inst.transform
			silhouette.custom_aabb=inst.get_aabb();inst.custom_aabb=silhouette.custom_aabb
			silhouette.name=key+"_distance"
			silhouette.visibility_range_begin=32.;silhouette.visibility_range_end=58.
			silhouette.visibility_range_begin_margin=0.;inst.visibility_range_end_margin=0.;inst.visibility_range_end=32.
			silhouette.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			scene.add_child(silhouette);silhouette.owner=scene
	if body.get_child_count()==0:scene.remove_child(body);body.free()
	if labels>0:
		st.index()
		var mesh:=st.commit();var tags:=MeshInstance3D.new();tags.name="EditionPlates";tags.mesh=mesh
		tags.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;tags.visibility_range_end=38.
		scene.add_child(tags);tags.owner=scene
	var pack:=PackedScene.new();var path:=OUT+str(r.name)+".scn"
	var ok:=pack.pack(scene)==OK and ResourceSaver.save(pack,path,ResourceSaver.FLAG_COMPRESS)==OK
	scene.free()
	var center:Vector3=(lo+hi)*.5
	if ok:index.append([path,center.x,center.y,center.z,maxf(hi.x-lo.x,hi.z-lo.z)*.5,(hi.y-lo.y)*.5,0])
	return ok
