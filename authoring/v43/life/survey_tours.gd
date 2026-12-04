extends "res://authoring/v42/life/survey.gd"
## Uses the shipping world, actual shop fixtures and nav grid. The path solver
## tests its expanded edges against Jolt rather than assuming polygon coverage.
const Graph = preload("res://nav_live_v21.gd")
var capsule: CapsuleShape3D
var floor_height:float
var route_rows:Array=[]
var counters:Dictionary={}
func get_world_3d()->World3D:return world
func floor_y(p:Vector3)->float:
	var h:Dictionary=hit(p,.26,.25)
	return NAN if h.is_empty() or h.normal.y<.94 or absf(h.position.y-floor_height)>.14 else float(h.position.y)
func floor_hit(p:Vector3)->bool:return not is_nan(floor_y(p))
func sweep(a:Vector3,b:Vector3)->bool:
	query.motion=Vector3.ZERO
	query.transform=Transform3D(Basis.IDENTITY,a+Vector3.UP*.925)
	if not space.intersect_shape(query,1).is_empty():return false
	query.motion=b-a
	if query.motion.length_squared()>.00001 and space.cast_motion(query)[0]<.9999:return false
	query.motion=Vector3.ZERO
	query.transform.origin=b+Vector3.UP*.925
	return space.intersect_shape(query,1).is_empty()
func supported(a:Vector3,b:Vector3)->bool:
	if not sweep(a,b):return false
	var n:=maxi(1,ceili(a.distance_to(b)/.50))
	for i in n+1:
		if not floor_hit(a.lerp(b,float(i)/n)):return false
	return true
func anchor(graph:Graph,site:Dictionary)->Dictionary:
	var e:=v(site.entry);e.y=floor_height
	var d:=Vector3(site.direction[0],0,site.direction[1]).normalized()
	var t:=Vector3(d.z,0,-d.x)
	var offsets:=[1.45,-1.45,.85,-.85]
	for depth:float in ([1.05,-.62,-1.42] if site.kind=="shop" else [0.,-.8]):
		for side:float in offsets:
			var p:=e+d*depth+t*side
			if not floor_hit(p) or not sweep(p,p):continue
			var outside:=p-d*2.6
			var i:int=graph.nearest_clear(Vector2(outside.x,outside.z))
			if i>=0 and supported(graph.world(i),p):
				p.y=floor_y(p)
				return {"id":site.id,"p":p,"node":i,"look":atan2(-d.x,-d.z),"kind":site.kind}
	return {}
func make_route(graph:Graph,a:Dictionary,b:Dictionary)->Dictionary:
	var ids:=graph.get_id_path(a.node,b.node)
	if ids.is_empty():return {}
	var points:Array[Vector3]=[a.p]
	for id:int in ids:points.append(graph.world(id))
	points.append(b.p)
	var line:Array=[arr(a.p)];var k:=0;var metres:=0.
	while k<points.size()-1:
		var j:=mini(k+12,points.size()-1)
		while j>k and not supported(points[k],points[j]):j-=1
		if j==k:return {}
		var pos:=points[j];pos.y=floor_y(pos)
		metres+=points[k].distance_to(pos)
		line.append(arr(pos));k=j
	if metres<12. or metres>125.:return {}
	return {"stops":[a.id,b.id],"kinds":[a.kind,b.kind],"look":[a.look,b.look],"points":line,"metres":snappedf(metres,.01)}
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:quit(2);return
	var groups:Dictionary=js(args[0]);world=root.world_3d
	prepare_survey(groups)
	RenderingServer.set_render_loop_enabled(false)
	capsule=shape;shape.height=1.77;shape.radius=.32;query.shape=shape;query.collision_mask=1
	var zones:Array=js("res://assets/v30/world/index.json").zones
	var clean:Dictionary=js("res://source/v40_stream/clean.json")
	var overrides:Dictionary=js("res://assets/v40/stream/world-overrides.json")
	overrides.merge(js("res://assets/v40/stream/es_cells/index.json"),true)
	var sales:Dictionary=js("res://assets/v40retail/sales/manifest.json").stores
	var cats:Array=js("res://assets/v40/density/cells.json")
	var catfiles:Array=preload("res://district_stream_v37.gd").GALLERY_CATALOGS.duplicate()
	for f in ["v42/commons","v42/gardens","v42/retail","v43/retail","v43/commons","v43/gardens","v43/horology","v43/resort"]:
		var path:="res://assets/"+str(f)+"/index.json"
		if FileAccess.file_exists(path) and not path in catfiles:catfiles.append(path)
	if "res://assets/v43/retail/index.json" in catfiles:
		catfiles.erase("res://assets/v42/retail/index.json")
	for f:String in catfiles:
		var cat=js(f)
		if cat is Array:cats.append_array(cat)
	var nav:Dictionary=js("res://source/v32/navigation-index.json")
	for key:String in groups:
		var rows:Array=groups[key];var level:=key.get_slice("-",1)
		var grid:Dictionary=js(nav["normal-"+key]);floor_height=grid.height
		# Basement galleries and RF terraces were extended after the v22 grid.
		# Offer samples around their public service anchors; clearance and support
		# still pass through the same Jolt filter for every candidate edge.
		if key in ["B-B1","B-RF","C-RF"]:
			var origin:=Vector2(grid.origin[0],grid.origin[1]);var step:float=grid.step_m
			var occupied:Dictionary={}
			for cell:Array in grid.cells:occupied[Vector2i(cell[0],cell[1])]=true
			for s:Dictionary in rows:
				for t:Dictionary in rows:
					var a:=Vector2(s.entry[0],s.entry[2]);var b:=Vector2(t.entry[0],t.entry[2])
					if a.distance_to(b)>78.:continue
					var n:=maxi(1,ceili(a.distance_to(b)/4.))
					for i in n+1:
						var center:=Vector2i(((a.lerp(b,float(i)/n)-origin)/step).round())
						for dx in range(-6,7):
							for dz in range(-6,7):
								var coord:=center+Vector2i(dx,dz)
								if occupied.has(coord):continue
								occupied[coord]=true;grid.cells.append([coord.x,coord.y])
		var bounds:=Rect2(Vector2(grid.origin[0],grid.origin[1]),Vector2.ZERO)
		for cell:Array in grid.cells:bounds=bounds.expand(Vector2(grid.origin[0]+cell[0]*grid.step_m,grid.origin[1]+cell[1]*grid.step_m))
		bounds=bounds.grow(30.)
		for s:Dictionary in rows:
			if sales.has(s.id):
				for part:int in int(sales[s.id].parts):install("res://assets/v40retail/sales/%s-%02d.scn"%[s.id,part])
		for d:Dictionary in zones:
			if d.tier!="physics" or not bounds.grow(35.).has_point(Vector2(d.x*48+24,d.z*48+24)):continue
			var p:String=d.path;var fixed:="res://assets/v32/world/"+str(d.id)+".scn"
			var old:="res://assets/v31/world/"+str(clean.namespace)+"/"+str(d.id)+".scn"
			if ResourceLoader.exists(fixed):p=fixed
			elif ResourceLoader.exists(old):p=old
			if clean.rows.has(d.id) and clean.rows[d.id][0]==p and clean.rows[d.id][1]!="":p=clean.rows[d.id][1]
			install(overrides.get(d.id,p))
		for x in range(floori(bounds.position.x/32.),ceili(bounds.end.x/32.)+1):
			for z in range(floori(bounds.position.y/32.),ceili(bounds.end.y/32.)+1):
				for rev in ["v37","v38"]:install("res://assets/%s/districts/%s_%d_%d.scn"%[rev,level,x,z])
		for c in cats:
			if c is Array and c.size()>3 and absf(c[2]-floor_height)<6. and bounds.has_point(Vector2(c[1],c[3])):install(c[0])
		for guard in ["es_floor_sleeves","lift_stair_guards"]:install("res://assets/v40/stream/"+guard+".scn")
		await physics_frame;await physics_frame
		space=world.direct_space_state
		process_floor(key,rows,grid)
		for body:RID in bodies:PhysicsServer3D.free_rid(body)
		bodies.clear();shape_refs.clear();loaded.clear()
		await physics_frame
	var f:=FileAccess.open(args[1],FileAccess.WRITE);f.store_string(JSON.stringify(result_doc()));f.close()
	quit()

func result_doc()->Dictionary:return {"routes":route_rows,"floor_counts":counters}
func prepare_survey(_groups:Dictionary)->void:pass
func process_floor(key:String,rows:Array,grid:Dictionary)->void:
	var graph:=Graph.new();graph.setup(grid,self)
	var anchors:Array=[]
	for s:Dictionary in rows:
		var a:=anchor(graph,s)
		if not a.is_empty():anchors.append(a)
	var seen:Dictionary={};var prev:=route_rows.size()
	for a:Dictionary in anchors:
		var opts:Array=anchors.filter(func(b):return a.id!=b.id and a.p.distance_to(b.p)>11 and a.p.distance_to(b.p)<76)
		opts.sort_custom(func(b,c):return a.p.distance_squared_to(b.p)<a.p.distance_squared_to(c.p))
		var count:=0
		for b:Dictionary in opts.slice(0,6):
			var pair:Array[String]=[a.id,b.id];pair.sort()
			var pair_id:String="~".join(pair)
			if seen.has(pair_id):continue
			seen[pair_id]=true
			var trip:=make_route(graph,a,b)
			if trip.is_empty():continue
			trip["wing_floor"]=key;route_rows.append(trip);count+=1
			if count>=2:break
	counters[key]=[rows.size(),anchors.size(),route_rows.size()-prev]
	print("TOURS ",key," ",counters[key])
