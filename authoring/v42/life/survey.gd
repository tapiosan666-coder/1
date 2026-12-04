extends SceneTree
## Accept only routes with level floor support and a swept standing capsule,
## using the same baked world and shop fixtures mounted in the shipping mall.
var space:PhysicsDirectSpaceState3D
var world:World3D
var bodies:Array[RID]=[]
var loaded:Dictionary={}
var shape:=CapsuleShape3D.new()
var query:=PhysicsShapeQueryParameters3D.new()
var reserved:Dictionary={}
var chosen:Array=[]
var failures:Dictionary={}
var sites:Array
var output:String

func _initialize()->void:run.call_deferred()
func js(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
func v(p:Array)->Vector3:return Vector3(p[0],p[1],p[2])
func arr(p:Vector3)->Array:return [snappedf(p.x,.001),snappedf(p.y,.001),snappedf(p.z,.001)]
func key(p:Vector3)->Vector3i:return Vector3i(floori(p.x/12.),roundi(p.y/5.46),floori(p.z/12.))

func reserve(a:Vector3,b:Vector3,r:float)->void:
	var lo:=key(a.min(b)-Vector3(r+1,0,r+1));var hi:=key(a.max(b)+Vector3(r+1,0,r+1))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.z,hi.z+1):
			var k:=Vector3i(x,lo.y,z)
			if not reserved.has(k):reserved[k]=[]
			reserved[k].append([a,b,r])
func apart(a:Vector3,b:Vector3)->bool:
	var lo:=key(a.min(b));var hi:=key(a.max(b))
	for x in range(lo.x,hi.x+1):
		for z in range(lo.z,hi.z+1):
			for other in reserved.get(Vector3i(x,lo.y,z),[]):
				# Geometry3D special-cases neither end at a zero length segment.
				var u:Vector3=other[0];var w:Vector3=other[1]
				var d:float
				if a.distance_squared_to(b)<.0001 and u.distance_squared_to(w)<.0001:d=a.distance_to(u)
				elif a.distance_squared_to(b)<.0001:d=a.distance_to(Geometry3D.get_closest_point_to_segment(a,u,w))
				elif u.distance_squared_to(w)<.0001:d=u.distance_to(Geometry3D.get_closest_point_to_segment(u,a,b))
				else:
					var near:=Geometry3D.get_closest_points_between_segments(a,b,u,w)
					d=near[0].distance_to(near[1])
				if d<float(other[2])+.35:return false
	return true

func copy(n:Node,t:Transform3D,body:RID,pose:Transform3D)->void:
	var xf:=t
	if n is Node3D:xf=t*n.transform
	if n is StaticBody3D:
		body=RID()
		if n.collision_layer&1:
			body=PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body,PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_set_collision_layer(body,1)
			PhysicsServer3D.body_set_state(body,PhysicsServer3D.BODY_STATE_TRANSFORM,xf)
			PhysicsServer3D.body_set_space(body,world.space)
			bodies.append(body);pose=xf.affine_inverse()
	elif n is CollisionObject3D:body=RID()
	if n is CollisionShape3D and n.shape and not n.disabled and body.is_valid():
		PhysicsServer3D.body_add_shape(body,n.shape.get_rid(),pose*xf)
		# Server shape RIDs are owned by these resources.
		shape_refs[n.shape]=true
	for child in n.get_children():copy(child,xf,body,pose)
var shape_refs:Dictionary={}
func install(path:String)->void:
	if loaded.has(path) or not ResourceLoader.exists(path):return
	loaded[path]=true
	var packed:=load(path) as PackedScene
	if packed==null:return
	var n:=packed.instantiate()
	copy(n,Transform3D.IDENTITY,RID(),Transform3D.IDENTITY)
	n.free()

func hit(p:Vector3,up:float,down:float):
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*up,p-Vector3.UP*down,1))

func acceptable(row:Dictionary,option:Array):
	var a:=v(option[0]);var b:=v(option[1])
	if not apart(a,b):return null
	if row.seat:
		var s:Dictionary=hit(b,.69,.05)
		if s.is_empty() or s.normal.y<.88:return null
		var seat_h:float=s.position.y-b.y
		if seat_h<.33 or seat_h>.59:return null
		var n:=Vector3(-sin(row.yaw),0,-cos(row.yaw))
		var f:Dictionary=hit(b+n*.48,.22,.20)
		if f.is_empty() or absf(f.position.y-b.y)>.11:return null
		if not hit(b+Vector3.UP*.68,1.01,-.04).is_empty():return null
		# Pose bank sits at 0.48 metres. Adjust the root to the fitted upholstery.
		b.y=s.position.y-.48;a=b
	else:
		var steps:=maxi(1,ceili(a.distance_to(b)/.38))
		var heights:Array[float]=[]
		for i in steps+1:
			var p:=a.lerp(b,float(i)/steps)
			var ray:Dictionary=hit(p,.24,.23)
			if ray.is_empty() or ray.normal.y<.95 or absf(ray.position.y-p.y)>.12:return null
			heights.append(ray.position.y)
		if heights.max()-heights.min()>.055:return null
		a.y=heights[0];b.y=heights[-1]
		query.motion=Vector3.ZERO
		query.transform=Transform3D(Basis.IDENTITY,a+Vector3.UP*.925)
		if not space.intersect_shape(query,1).is_empty():return null
		query.motion=b-a
		if query.motion.length_squared()>.001 and space.cast_motion(query)[0]<.999:return null
		query.motion=Vector3.ZERO
		query.transform=Transform3D(Basis.IDENTITY,b+Vector3.UP*.925)
		if not space.intersect_shape(query,1).is_empty():return null
	var result:=row.duplicate()
	result.erase("options");result["a"]=arr(a);result["b"]=arr(b)
	return result

func keep(row:Dictionary)->void:
	chosen.append(row);reserve(v(row.a),v(row.b),.43)

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:quit(2);return
	sites=js(args[0]);output=args[1];world=root.world_3d
	RenderingServer.set_render_loop_enabled(false)
	shape.height=1.77;shape.radius=.32;query.shape=shape;query.collision_mask=1
	for r in js("res://source/gameplay/identity-sites.json").records:
		var a:=Vector3(r[0],r[1],r[2]);reserve(a,a+Vector3(r[3],0,r[4]),.31)
	for r:Dictionary in js("res://source/v19/shoppers.json").people:
		var ps:Array=r.get("path",[r.p])
		if ps.is_empty():ps=[r.p]
		for i in ps.size():reserve(v(ps[i]),v(ps[(i+1)%ps.size()]),.36)
		for dest:String in ["home_point","seat_point","browse_point","stand_point"]:
			if r.has(dest):reserve(v(r.p),v(r[dest]),.36)
	var zones:Array=js("res://assets/v30/world/index.json").zones
	var clean:Dictionary=js("res://source/v40_stream/clean.json")
	var overrides:Dictionary=js("res://assets/v40/stream/world-overrides.json")
	overrides.merge(js("res://assets/v40/stream/es_cells/index.json"),true)
	var sales:Dictionary=js("res://assets/v40retail/sales/manifest.json").stores
	var catalogs:Array=js("res://assets/v40/density/cells.json")
	var extra_catalogs:Array=preload("res://district_stream_v37.gd").GALLERY_CATALOGS.duplicate()
	for f in ["commons","gardens","retail"]:
		var path:="res://assets/v42/"+str(f)+"/index.json"
		if FileAccess.file_exists(path) and not path in extra_catalogs:extra_catalogs.append(path)
	for c in extra_catalogs:catalogs.append_array(js(c))
	for wing:String in ["A","B","C"]:
		for level:String in ["B1","1F","2F","3F","RF"]:
			var rows:=sites.filter(func(r):return r.wing==wing and r.floor==level)
			var cells:Dictionary={};var districts:Dictionary={};var stores:Dictionary={}
			for r:Dictionary in rows:
				stores[str(r.id).get_slice("/",0)]=true
				var p:=v(r.focus)
				for dx in [-8.,8.,0.]:
					for dz in [-8.,8.,0.]:
						cells[Vector2i(floori((p.x+dx)/48.),floori((p.z+dz)/48.))]=true
						districts["%s_%d_%d"%[level,floori((p.x+dx)/32.),floori((p.z+dz)/32.)]]=true
			for s:String in stores:
				if sales.has(s):
					for part:int in int(sales[s].parts):install("res://assets/v40retail/sales/%s-%02d.scn"%[s,part])
			for d:Dictionary in zones:
				if d.tier!="physics" or not cells.has(Vector2i(d.x,d.z)):continue
				var p:String=d.path;var fixed:="res://assets/v32/world/"+str(d.id)+".scn"
				var old:="res://assets/v31/world/"+str(clean.namespace)+"/"+str(d.id)+".scn"
				if ResourceLoader.exists(fixed):p=fixed
				elif ResourceLoader.exists(old):p=old
				if clean.rows.has(d.id) and clean.rows[d.id][0]==p and clean.rows[d.id][1]!="":p=clean.rows[d.id][1]
				install(overrides.get(d.id,p))
			for d:String in districts:
				for rev in ["v37","v38"]:install("res://assets/"+rev+"/districts/"+d+".scn")
			for c:Array in catalogs:
				var coord:=Vector2i(floori(float(c[1])/48.),floori(float(c[3])/48.))
				if cells.has(coord):install(c[0])
			install("res://assets/v40/stream/es_floor_sleeves.scn")
			install("res://assets/v40/stream/lift_stair_guards.scn")
			await physics_frame;await physics_frame
			space=world.direct_space_state
			var accepted:Dictionary={};var pairs:Dictionary={}
			for r:Dictionary in rows:
				if accepted.has(r.id):continue
				var success:Variant=null
				for option:Array in r.options:
					success=acceptable(r,option)
					if success!=null:break
				if success==null:
					failures[r.role]=failures.get(r.role,0)+1;continue
				if not str(r.group).is_empty():
					if not pairs.has(r.group):pairs[r.group]=success;continue
					var partner:Dictionary=pairs[r.group]
					if accepted.has(partner.id):continue
					keep(partner);accepted[partner.id]=true
				keep(success);accepted[r.id]=true
			print("LIFE42 ",wing," ",level," ",accepted.size()," actors; ",loaded.size()," geometry cells")
			for body:RID in bodies:PhysicsServer3D.free_rid(body)
			bodies.clear();shape_refs.clear();loaded.clear()
			await physics_frame
	var file:=FileAccess.open(output,FileAccess.WRITE)
	file.store_string(JSON.stringify(chosen))
	file.close();print("LIFE42 total ",chosen.size()," rejected ",failures);quit()
