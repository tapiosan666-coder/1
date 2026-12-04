extends "res://authoring/v40/density/retail/survey.gd"
## Work only on sales envelopes and existing, solid vertical wall faces.
func accept_floor(site:Array, y:float):
	var point:=Vector3(site[0],y,site[1])
	var ground:=floor_at(point)
	if absf(ground-y)>.34:return null
	var basis:=Basis(Vector3.UP,float(site[2]))
	for sx in [-.46,.46]:
		for sz in [-.44,.44]:
			if absf(floor_at(point+basis*Vector3(site[3]*sx,0.,site[4]*sz))-ground)>.065:return null
	point.y=ground
	# Includes the tallest operating silhouette and both flanks of the island.
	if not clear_box(point+Vector3.UP*1.23,site[2],Vector3(site[3]+.22,2.40,site[4]+.21)):return null
	var stand:=point+basis*Vector3(0,0,site[4]*.5+.76)
	if absf(floor_at(stand)-ground)>.075 or not clear_box(stand+Vector3.UP*.99,site[2],Vector3(1.24,1.86,.92)):return null
	return [site[0],snappedf(ground,.001),site[1],site[2],site[3],site[4]]

func face_hit(p:Vector3,normal:Vector3)->Dictionary:
	return world_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+normal*.39,p-normal*1.09,1))

func accept_wall(site:Array, y:float):
	var basis:=Basis(Vector3.UP,float(site[2]))
	var n:=basis.z
	var tangent:=basis.x
	var probe:=Vector3(site[0],y+2.47,site[1])
	var hit:=face_hit(probe,n)
	if hit.is_empty() or Vector3(hit.normal).dot(n)<.93:return null
	var face:Vector3=hit.position
	for hz in [-.10,.40]:
		for sx in [-.475,.475]:
			var h:=face_hit(probe+tangent*float(site[3])*sx+Vector3.UP*hz,n)
			if h.is_empty() or absf((Vector3(h.position)-face).dot(n))>.09 or Vector3(h.normal).dot(n)<.93:return null
	var w:float=site[3];var depth:float=site[4]
	var center:=face+n*(.022+depth/2.)
	center.y=y+2.24
	if not clear_box(center+Vector3.UP*.392,site[2],Vector3(w,.78,depth-.01)):return null
	var browse:=center+n*1.5
	browse.y=y
	var ground:=floor_at(browse)
	if absf(ground-y)>.21:return null
	return [snappedf(center.x,.001),snappedf(center.y,.001),snappedf(center.z,.001),site[2],w,depth]

func separate(p:Array, installed:Array, d:float)->bool:
	for q in installed:
		if Vector2(p[0],p[1]).distance_to(Vector2(q[0],q[2]))<d:return false
	return true

func run()->void:
	args=OS.get_cmdline_user_args()
	rows=json_data(args[0])
	var catalog:Array=json_data("res://assets/v40/density/cells.json")
	var landmarks:Array=json_data("res://assets/v41/landmarks/index.json")
	var zones: Array=json_data("res://assets/v30/world/index.json")["zones"]
	var clean: Dictionary=json_data("res://source/v40_stream/clean.json")
	var changes: Dictionary=json_data("res://assets/v40/stream/world-overrides.json")
	changes.merge(json_data("res://assets/v40/stream/es_cells/index.json"),true)
	var sales:Dictionary=json_data("res://assets/v40retail/sales/manifest.json")["stores"]
	var results: Array=[]
	var installed:=args.size()>2
	var fitted:Dictionary={};var stations:Dictionary={};var refits:Dictionary={}
	if installed:
		for row in json_data("res://authoring/v42/retail/sites.json"):fitted[row.id]=row
		refits=json_data("res://assets/v42/retail/existing-islands.json")
		for site in json_data("res://source/v39retail/stations.json"):
			var key:=str(int(site.index))
			if refits.has(key):stations[key]=site
		for dir in ["commons","gardens","retail"]:
			catalog+=json_data("res://assets/v42/"+dir+"/index.json")
	for wing in ["A","B","C"]:
		for floor_id:String in ["B1","1F","2F","3F","RF"]:
			arena=Node3D.new();root.add_child(arena);used.clear()
			var native_cells:Dictionary={};var districts:Dictionary={};var group:Array=[]
			for r in rows:
				if r.wing!=wing or r.floor!=floor_id:continue
				group.append(r)
				if sales.has(r.id):
					for part in int(sales[r.id].parts):install("res://assets/v40retail/sales/%s-%02d.scn"%[r.id,part])
				for p in r.floor_sites+r.wall_sites:
					for dx in [-4.,4.]:
						for dz in [-4.,4.]:
							native_cells[Vector2i(floori((p[0]+dx)/48.),floori((p[1]+dz)/48.))]=true
							districts[Vector2i(floori((p[0]+dx)/32.),floori((p[1]+dz)/32.))]=true
			for r in zones:
				if r.tier!="physics" or not native_cells.has(Vector2i(int(r.x),int(r.z))):continue
				var resolved:String=r.path
				var repaired:="res://assets/v32/world/"+str(r.id)+".scn"
				var prev:="res://assets/v31/world/"+str(clean.namespace)+"/"+str(r.id)+".scn"
				if ResourceLoader.exists(repaired):resolved=repaired
				elif ResourceLoader.exists(prev):resolved=prev
				if clean.rows.has(r.id) and clean.rows[r.id][0]==resolved and clean.rows[r.id][1]!="":resolved=clean.rows[r.id][1]
				install(changes.get(r.id,resolved))
			for key in districts:install("res://assets/v38/districts/%s_%d_%d.scn"%[floor_id,key.x,key.y])
			var y:float=group[0].y
			for r in catalog+landmarks:
				if absf(float(r[2])-y)>3.2:continue
				if native_cells.has(Vector2i(floori(r[1]/48.),floori(r[3]/48.))):install(r[0])
			install("res://assets/v40/stream/es_floor_sleeves.scn")
			install("res://assets/v40/stream/lift_stair_guards.scn")
			if installed:
				actor=CharacterBody3D.new()
				actor.collision_layer=0
				actor.collision_mask=1
				var capsule:=CapsuleShape3D.new();capsule.height=1.78;capsule.radius=.30
				var shoulder:=CollisionShape3D.new();shoulder.shape=capsule;shoulder.position.y=.89
				actor.add_child(shoulder);arena.add_child(actor)
				for row in group:
					var key:String=fitted[row.id].refit
					if key.is_empty():continue
					var spec:Dictionary=refits[key];var site:Dictionary=stations[key]
					var basis:=Basis(Vector3.UP,site.yaw)
					var origin:=Vector3(site.p[0],site.p[1],site.p[2])
					var body:=StaticBody3D.new();body.set_meta("baked_path","refit-"+key)
					for shape:Array in spec.shapes:
						var box:=BoxShape3D.new()
						var sx:float=site.width/spec.width;var sz:float=site.depth/spec.depth
						box.size=Vector3(shape[3]*sx,shape[4],shape[5]*sz)
						var c:=CollisionShape3D.new();c.shape=box;c.rotation.y=site.yaw
						c.position=origin+basis*Vector3(shape[0]*sx,shape[1],shape[2]*sz);body.add_child(c)
					arena.add_child(body)
			await physics_frame
			await physics_frame
			world_state=root.world_3d.direct_space_state
			for row in group:
				if installed:
					var f:Dictionary=fitted[row.id]
					var checks:Array=[];var browse:Array=[]
					for p:Array in f.islands:checks.append(stop_on_fixture(p,"res://assets/v42/retail/"))
					for p:Array in f.wall_bays:browse.append(visible_wall(p))
					var repl={}
					if not str(f.refit).is_empty():
						var site:Dictionary=stations[f.refit]
						var p:Array=site.p.duplicate();p.append_array([site.yaw,site.width,site.depth])
						repl=stop_on_fixture(p,"refit-"+f.refit)
					results.append({"id":row.id,"islands":checks,"wall_bays":browse,"refit":repl})
					continue
				var ground:Array=[];var wall:Array=[]
				for p in row.floor_sites:
					if not separate(p,ground,5.6):continue
					var chosen=accept_floor(p,row.y)
					if chosen!=null:ground.append(chosen)
					if ground.size()>=row.quota:break
				for p in row.wall_sites:
					if not separate(p,wall,6.) or not separate(p,ground,3.2):continue
					var chosen=accept_wall(p,row.y)
					if chosen!=null:wall.append(chosen)
					if wall.size()>=maxi(1,ceili(row.quota*.45)):break
				results.append({"id":row.id,"floor_sites":ground,"wall_sites":wall})
			var out:=FileAccess.open(args[1],FileAccess.WRITE)
			out.store_string(JSON.stringify(results));out.close()
			print("Survey ",wing,floor_id," stores ",results.size()," physical shapes ",arena.get_child_count())
			arena.free();await physics_frame
	quit()

func stop_on_fixture(p:Array, expected:String)->Dictionary:
	var n:=Vector3(sin(p[3]),0.,cos(p[3]))
	var pos:=Vector3(p[0],p[1],p[2])
	var results:Array=[]
	for flank in [0.,.19,-.19]:
		var stand:Vector3=pos+n*(p[5]*.5+.68)+Vector3(n.z,0,-n.x)*flank*p[4]
		var ground:=floor_at(stand)
		var hit:=KinematicCollision3D.new()
		var start:=Transform3D(Basis.IDENTITY,stand+Vector3.UP*.05)
		var clear:=not actor.test_move(Transform3D(Basis.IDENTITY,start.origin+n*.14),-n*.14,null,.001)
		var stopped:=actor.test_move(start,-n*(p[5]+.76),hit,.001)
		var host:String=hit.get_collider().get_meta("baked_path","") if stopped and hit.get_collider() else ""
		var check:={"support":absf(ground-p[1])<.14,"approach":clear,"contact":host.begins_with(expected)}
		results.append(check)
		if check.support and check.approach and check.contact:return check
	return results[0]

func visible_wall(p:Array)->Dictionary:
	var n:=Vector3(sin(p[3]),0.,cos(p[3]))
	var back:=Vector3(p[0],p[1],p[2])
	var target:=back+n*.217+Vector3.UP*.39
	for distance in [1.6,2.,2.55,1.1,3.2]:
		for side in [0.,.55,-.55]:
			var pos:Vector3=back+n*distance+Vector3(n.z,0.,-n.x)*side
			pos.y=p[1]-2.24
			var ground:=floor_at(pos)
			if absf(ground-pos.y)>.18:continue
			if not clear_box(pos+Vector3.UP*.95,p[3],Vector3(.62,1.78,.62)):continue
			var hit:=world_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*1.61,target,1))
			if hit.is_empty():return {"visible":true,"eye_distance":distance,"lateral":side}
	return {"visible":false}
