extends SceneTree
## Bake the shop layouts, crop marks and architectural blades into 32 m cells.
## All local points and physical shape extents share the same transform.
const DIR := "res://assets/v37/"
const CELL := 32.
const PALETTES := ["#a99b87","#8e9f9e","#a38f83","#959980","#a08e98"]
var cells := {}
var trims := {}
var rooms := 0
var index := {}
var materials := {}
var positions := {}
var boxes := {}
var shared_boxes := {}
var floor_meshes := {}
var shadow_boxes := {}
var source := "res://source/v37/"

func read_json(path:String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func holder(p:Vector3,floor_name:String) -> Node3D:
	var cell := Vector2i(floori(p.x/CELL),floori(p.z/CELL))
	var key := "%s_%d_%d" % [floor_name,cell.x,cell.y]
	if not cells.has(key):
		var root_node := Node3D.new()
		root_node.name = "District_"+key
		root_node.position = Vector3((cell.x+.5)*CELL,p.y,(cell.y+.5)*CELL)
		cells[key] = root_node
		positions[key] = [root_node.position.x,root_node.position.y,root_node.position.z]
	return cells[key]

func child(root_node:Node3D,n:Node3D) -> void:
	root_node.add_child(n)
	n.owner=root_node

func solid(size:Vector3) -> BoxShape3D:
	if not shared_boxes.has(size):
		var shape := BoxShape3D.new()
		shape.size=size
		shared_boxes[size]=shape
	return shared_boxes[size]

func print_finish(number:int) -> StandardMaterial3D:
	if materials.has(number):return materials[number]
	var mat:=StandardMaterial3D.new()
	var page:=floori(number/24.)
	var tile:=number%24
	mat.albedo_texture=load(DIR+"edition-%02d.webp"%page)
	mat.uv1_scale=Vector3(.2485,1./6.-.0015,1)
	mat.uv1_offset=Vector3((tile%4)/4.+.00075,floori(tile/4.)/6.+.00075,0)
	mat.roughness=.59
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.emission_enabled=true
	mat.emission_texture=mat.albedo_texture
	mat.emission=Color.WHITE
	mat.emission_energy_multiplier=.14
	materials[number]=mat
	return mat

func install_rooms(s:Dictionary, number:int, heights:Array) -> void:
	if s.sites.size()!=heights.size():push_error("Floor survey is stale for "+str(s.id));return
	for i in s.sites.size():
		if heights[i]==null:continue
		var site:Array=s.sites[i]
		var p:=Vector3(site[0],float(heights[i])+.002,site[1])
		var parent:=holder(Vector3(p.x,s.y,p.z),s.floor)
		var pose:=Transform3D(Basis(Vector3.UP,site[2]),p-parent.position)
		var scale_v:=Vector3(float(site[3])/3.20,1,float(site[4])/1.1)
		var key:String="%s-%d" % [s.category,int(site[5])]
		var res_mesh:Mesh=load(DIR+key+".res")
		var geo:=MeshInstance3D.new()
		geo.name="%s_%d"%[s.id,i]
		geo.mesh=res_mesh
		# The interior shelves receive ambient shading. Low-frequency shadows
		# outdoors use a separate silhouette instead of drawing every product.
		geo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if s.wing=="C" or s.floor=="RF":
			var size:=Vector3(float(site[3])*.93,.80,float(site[4])*.77)
			if not shadow_boxes.has(size):
				var shadow_box:=BoxMesh.new()
				shadow_box.size=size
				shadow_boxes[size]=shadow_box
			var proxy:=MeshInstance3D.new()
			proxy.mesh=shadow_boxes[size]
			proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			proxy.transform=pose.translated_local(Vector3.UP*.42)
			proxy.visibility_range_end=40.
			child(parent,proxy)
		geo.transform=pose.scaled_local(scale_v)
		for surface in res_mesh.get_surface_count():
			if res_mesh.surface_get_name(surface)=="paper":geo.set_surface_override_material(surface,print_finish(number))
		geo.visibility_range_end=65.
		geo.visibility_range_end_margin=5.
		child(parent,geo)
		# The kickplate physically defines the whole stand. Preserve standing access
		# along its four sides; the tall poster has its own narrow solid.
		var collider:=StaticBody3D.new()
		collider.name=geo.name+"_base"
		collider.transform=pose
		child(parent,collider)
		var hand:=1. if int(site[5])%2==1 else -1.
		var hero:=hand*.97
		var h:float=[2.19,1.98,2.42][int(site[5])]
		var parts_list:Array=[]
		if s.category in ["restaurant","cafe","furniture"]:
			parts_list=[[Vector3(hero,.382,-.04),Vector3(1.02,.764,.83)],
				[Vector3(hero,.78,-.45),Vector3(1.02,1.56,.09)],
				[Vector3(-hand*.55,.302,-.10),Vector3(1.92,.605,.65)],
				[Vector3(-hand*.55,.79,-.38),Vector3(1.92,.52,.16)]]
			for x:float in [.04,1.]:parts_list.append([Vector3(-hand*x,.835,.22),Vector3(.63,.04,.51)])
		else:
			if s.category in ["food","apparel","sports","book","stationery","music","arcade"]:
				h={"food":1.95,"apparel":1.94,"sports":1.94,"book":1.875,"stationery":1.875,"music":1.875,"arcade":1.95}.get(s.category)
			parts_list=[[Vector3(0,.085,0),Vector3(3.16,.17,1.08)],
				[Vector3(0,.49,-.02),Vector3(3.10,.62,.70)],
				[Vector3(hero,(.17+h)*.5,-.40),Vector3(1.,h-.17,.14)]]
		for parts:Array in parts_list:
			var shape:=CollisionShape3D.new()
			shape.position=parts[0]*scale_v
			shape.shape=solid(parts[1]*scale_v)
			collider.add_child(shape)
			shape.owner=parent
		rooms+=1

func add_blade(s:Dictionary,brand:Dictionary,num:int) -> void:
	var n:=Vector3(brand.normal[0],0,brand.normal[1]).normalized()
	var right:=Vector3.UP.cross(n)
	var sign_p:=Vector3(brand.sign_position[0],brand.sign_position[1],brand.sign_position[2])
	var p:=sign_p+right*minf(float(brand.max_width_m)*.40,2.08)
	var parent:=holder(Vector3(p.x,s.y,p.z),s.floor)
	# A cheek-mounted flag with a shoe fixed to the side of the existing lintel.
	# Its larger face runs along the approaching shopper's line of sight.
	var orient:=Basis(n,Vector3.UP,-right)
	var hardware:=MeshInstance3D.new()
	var style:=int(s.concept)
	if not boxes.has(style):
		var frame:=SurfaceTool.new()
		frame.begin(Mesh.PRIMITIVE_TRIANGLES)
		frame.set_material(load(DIR+"metal.tres"))
		var w:float=[.86,.72,.92,.78][style]
		var h:float=[.49,.63,.44,.54][style]
		for r:Array in [[Vector3(.06,0.,0),Vector3(.12,.21,.08)],[Vector3(.20,.13,0),Vector3(.34,.036,.046)],[Vector3(.25+w*.5,-.035,0),Vector3(w+.036,h+.036,.052)]]:
			var shape:=BoxMesh.new()
			shape.size=r[1]
			frame.append_from(shape,0,Transform3D(Basis.IDENTITY,r[0]))
		var mesh:=frame.commit()
		var face:=SurfaceTool.new()
		face.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [-1,1]:
			var q:=QuadMesh.new()
			q.size=Vector2(w,h)
			face.append_from(q,0,Transform3D(Basis(Vector3.UP,0. if side==1 else PI),Vector3(.25+w*.5,-.035,.027*side)))
		face.commit(mesh)
		boxes[style]=mesh
	hardware.name="Campaign_"+str(s.id)
	hardware.mesh=boxes[style]
	hardware.set_surface_override_material(1,print_finish(num))
	hardware.transform=Transform3D(orient,p-parent.position)
	hardware.visibility_range_end=52.
	hardware.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	child(parent,hardware)

func add_ribbon(s:Dictionary,threshold:Dictionary) -> void:
	var y:float=s.y+.027
	if not threshold.is_empty():y=threshold.placements[0].p[1]-.007
	var key:int=int(s.concept)*5+int(s.seed)%5
	if not trims.has(key):
		var mat:=StandardMaterial3D.new()
		mat.albedo_texture=load(DIR+"fabric-%d.webp"%int(s.concept))
		mat.albedo_color=Color(PALETTES[int(s.seed)%5])
		mat.roughness=.78 if int(s.concept) in [0,2] else .49
		trims[key]=mat
	for tri:Array in s.ribbon:
		var a:=Vector3(tri[0][0],y,tri[0][1])
		var b:=Vector3(tri[1][0],y,tri[1][1])
		var c:=Vector3(tri[2][0],y,tri[2][1])
		var p:Vector3=(a+b+c)/3.
		var parent:=holder(Vector3(p.x,s.y,p.z),s.floor)
		var mesh_key:=str(parent.name)+"/"+str(key)
		if not floor_meshes.has(mesh_key):
			var st:=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_material(trims[key])
			floor_meshes[mesh_key]=[st,parent]
		var st:SurfaceTool=floor_meshes[mesh_key][0]
		for v:Vector3 in ([a,b,c] if (b-a).cross(c-a).y<0 else [a,c,b]):
			st.set_uv(Vector2(v.x,v.z)*.66)
			st.set_normal(Vector3.UP)
			st.add_vertex(v-parent.position)

func fitting(tool:SurfaceTool, p:Vector3, size:Vector3) -> void:
	var b:=BoxMesh.new()
	b.size=size
	tool.append_from(b,0,Transform3D(Basis.IDENTITY,p))

func portal(s:Dictionary,brand:Dictionary,num:int) -> void:
	var p:=Vector3(brand.sign_position[0],brand.sign_position[1],brand.sign_position[2])
	if p.y-float(s.y)<2.54:return
	var n:=Vector3(brand.normal[0],0,brand.normal[1]).normalized()
	var right:=Vector3.UP.cross(n)
	var width:=clampf(floor(float(brand.max_width_m)*2.)*.5,1.5,6.)
	var mood:=0 if s.category in ["book","cafe","restaurant","furniture","home"] else (1 if s.category in ["food","garden","sports","shoes"] else 2)
	var key:="portal/%s/%d/%d"%[width,mood,int(s.concept)%2]
	if not boxes.has(key):
		var shell:=SurfaceTool.new()
		shell.begin(Mesh.PRIMITIVE_TRIANGLES)
		shell.set_material(load(DIR+("grained_oak.tres" if mood==0 else "metal.tres")))
		shell.set_color(Color("#a58662") if mood==0 else Color("#686e70"))
		var lamp:=SurfaceTool.new()
		lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
		lamp.set_material(load(DIR+"diffuser.tres"))
		lamp.set_color(Color("#ffedd6"))
		# Galvanised brackets return to the lintel. Bulk of the canopy projects
		# into the shop; the entire clear opening below the transom stays usable.
		fitting(shell,Vector3(0,.216,-.12),Vector3(width,.14,.25))
		for side:float in [-1.,1.]:
			fitting(shell,Vector3(side*width*.43,.213,-.59),Vector3(.061,.082,1.18))
		if mood==0:
			var slats:=maxi(7,int(width/.19))
			for j in slats:
				var x:=((j+.5)/slats-.5)*width
				fitting(shell,Vector3(x,.25,-.62),Vector3(.066,.09,1.13))
			fitting(shell,Vector3(0,.21,-1.11),Vector3(width,.065,.084))
			fitting(lamp,Vector3(0,.174,-1.11),Vector3(width-.06,.014,.038))
		elif mood==1:
			for j in 3:
				var z:float=-.30-j*.38
				fitting(shell,Vector3(0,.22,z),Vector3(width,.10,.16))
				fitting(lamp,Vector3(0,.162,z),Vector3(width*.91,.013,.040))
		else:
			fitting(shell,Vector3(0,.21,-.91),Vector3(width,.07,.06))
			for j in maxi(2,roundi(width)):
				var x:=((j+.5)/maxi(2,roundi(width))-.5)*width
				fitting(shell,Vector3(x,.12,-.90),Vector3(.06,.17,.06))
				var cylinder:=CylinderMesh.new()
				cylinder.top_radius=.070
				cylinder.bottom_radius=.11
				cylinder.height=.18
				cylinder.radial_segments=12
				cylinder.rings=0
				shell.append_from(cylinder,0,Transform3D(Basis(Vector3.RIGHT,-.25),Vector3(x,.036,-.91)))
				fitting(lamp,Vector3(x,-.058,-.89),Vector3(.133,.014,.121))
		var mesh:=shell.commit()
		lamp.commit(mesh)
		boxes[key]=mesh
	var parent:=holder(Vector3(p.x,s.y,p.z),s.floor)
	var node:=MeshInstance3D.new()
	node.name="IlluminatedTransom_"+str(s.id)
	node.mesh=boxes[key]
	node.transform=Transform3D(Basis(right,Vector3.UP,n),p-parent.position)
	node.visibility_range_end=60.
	child(parent,node)

func install_wall_bays(stores:Array) -> void:
	var lookup:Dictionary={}
	for i in stores.size():lookup[stores[i].id]=i
	for row:Array in read_json(source+"wall-bays.json"):
		var number:int=lookup[str(row[0])]
		var store:Dictionary=stores[number]
		var p:=Vector3(row[2][0],row[2][1],row[2][2])
		var n:=Vector3(row[3][0],0,row[3][1]).normalized()
		var parent:=holder(Vector3(p.x,store.y,p.z),store.floor)
		var pose:=Transform3D(Basis(Vector3.UP.cross(n),Vector3.UP,n),p-parent.position)
		var geo:=MeshInstance3D.new()
		geo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geo.name="WallCollection_%s_%d"%[row[0],int(row[1])]
		geo.mesh=load(DIR+"wall-%s-%d.res"%[store.category,(int(row[1])+int(store.concept))%2])
		for i in geo.mesh.get_surface_count():
			if geo.mesh.surface_get_name(i)=="paper":geo.set_surface_override_material(i,print_finish(number))
		geo.transform=pose
		geo.visibility_range_end=49.
		geo.visibility_range_end_margin=4.
		child(parent,geo)
		var body:=StaticBody3D.new()
		body.name=geo.name+"_solid"
		body.transform=pose
		child(parent,body)
		var shape:=CollisionShape3D.new()
		shape.shape=solid(Vector3(1.57,1.66,.294))
		shape.position=Vector3(0,1.49,.149)
		body.add_child(shape)
		shape.owner=parent

func install_paving() -> void:
	for record:Array in read_json(source+"paving.json"):
		var p:=Vector3(record[1],record[2],record[3])
		var floor_name:=str(record[0]).get_slice("_",0)
		var parent:=holder(p,floor_name)
		var d:=Decal.new()
		d.name="SalesFloor_"+str(record[0])
		d.texture_albedo=load(DIR+"paving/"+str(record[0])+".webp")
		d.size=Vector3(32.,.22,32.)
		d.position=p-parent.position+Vector3.UP*.024
		d.normal_fade=.85
		d.upper_fade=.05
		d.lower_fade=.05
		d.distance_fade_enabled=true
		d.distance_fade_begin=50.
		d.distance_fade_length=16.
		child(parent,d)

func _initialize() -> void:
	var stores:Array=read_json(source+"departments.json")
	var heights:Dictionary=read_json(source+"support.json")
	var brands:Dictionary={}
	var thresholds:Dictionary={}
	for row in read_json("res://source/v17/brands.json"):brands[row.store_id]=row
	for row in read_json("res://source/v36/thresholds.json"):thresholds[row.id]=row
	for i in stores.size():
		var s:Dictionary=stores[i]
		add_blade(s,brands[s.id],i)
		portal(s,brands[s.id],i)
		add_ribbon(s,thresholds.get(s.id,{}))
		install_rooms(s,i,heights[s.id])
	install_wall_bays(stores)
	install_paving()
	for pair:Array in floor_meshes.values():
		var node:=MeshInstance3D.new()
		node.mesh=pair[0].commit()
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end=55.
		child(pair[1],node)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR+"districts"))
	for key:String in cells:
		var packed:=PackedScene.new()
		if packed.pack(cells[key])!=OK or ResourceSaver.save(packed,DIR+"districts/"+key+".scn",ResourceSaver.FLAG_COMPRESS)!=OK:quit(2);return
		cells[key].free()
	var output:=FileAccess.open(source+"cells.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(positions))
	output.close()
	print("V37_BAKE ",rooms," shop-in-shops; ",positions.size()," cells; ",materials.size()," shop campaigns")
	quit()
