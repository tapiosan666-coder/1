extends "res://authoring/v42/life/survey.gd"
## Actual baked normal-variant floors, bridge deck, stairs and railings. A
## broken edge remains out of the build. W detours never jump across a void.
func valid(a:Vector3,b:Vector3,stairs:bool)->bool:
	var lift:=.15 if stairs else .045
	query.motion=Vector3.ZERO;query.transform=Transform3D(Basis.IDENTITY,a+Vector3.UP*(.885+lift))
	if not space.intersect_shape(query,1).is_empty():return false
	query.motion=b-a
	if query.motion.length_squared()>.0001 and space.cast_motion(query)[0]<.9998:return false
	var n:=maxi(1,ceili(a.distance_to(b)/.4))
	for i in n+1:
		var p:=a.lerp(b,float(i)/n)
		var h:Dictionary=hit(p,.24,.22)
		if h.is_empty() or h.normal.y<(.68 if stairs else .87) or absf(h.position.y-p.y)>(.20 if stairs else .13):return false
	return true
func detour(a:Vector3,b:Vector3)->Array:
	# Local A* around a blocked planter, kiosk or wall nib on a bridge approach.
	# Each edge is validated against the present collision world, including floor.
	if valid(a,b,false):return [b]
	var direction:=(b-a).normalized();var side:=Vector3(-direction.z,0.,direction.x)
	var hops:=maxi(2,ceili(a.distance_to(b)/1.5));var width:=10
	var previous:={0:[0.,[]]}
	for step in range(1,hops+1):
		var next:Dictionary={};var last:=step==hops
		for k in ([0] if last else range(-width,width+1)):
			var end:=a.lerp(b,float(step)/hops)+side*float(k)*.6
			var winner:=INF;var via:Array
			for j:int in previous:
				if abs(j-k)>3:continue
				var from:=a.lerp(b,float(step-1)/hops)+side*float(j)*.6
				var price:float=previous[j][0]+from.distance_to(end)+.024*abs(k)
				if price>=winner or not valid(from,end,false):continue
				winner=price;via=previous[j][1]
			if not is_inf(winner):next[k]=[winner,via+[end]]
		previous=next
		if previous.is_empty():return []
	return previous[0][1]
func stair_line(source:Array)->Array:
	# The return flight of a scissor stair can be closer to its central
	# stringer than the design centerline. Try parallel lanes on each flight.
	for low_shift:float in [0.,.18,-.18,.31,-.31]:
		for high_shift:float in [0.,.18,-.18,.31,-.31]:
			var points:Array=source.duplicate(true)
			var side:=Vector3.UP.cross(v(points[3])-v(points[2])).normalized()
			for i in range(1,points.size()-1):
				points[i]=arr(v(points[i])+side*(low_shift if i<4 else high_shift if i>4 else (low_shift+high_shift)*.5))
			var clear:=true
			for i in range(1,points.size()):
				if not valid(v(points[i-1]),v(points[i]),true):clear=false;break
			if clear:return points
	return []
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var links:Dictionary=js(args[0])
	var world_data:Dictionary=js("res://assets/v30/world/index.json")
	var clean:Dictionary=js("res://source/v40_stream/clean.json")
	var aliases:Dictionary=js("res://assets/v40/stream/world-overrides.json")
	aliases.merge(js("res://assets/v40/stream/es_cells/index.json"),true)
	world=root.world_3d
	shape.height=1.77;shape.radius=.32;query.shape=shape;query.collision_mask=1
	var corridor_cells:Dictionary={}
	for d:Dictionary in links.values():
		for i in range(1,d.path.size()):
			var a:=v(d.path[i-1]);var b:=v(d.path[i])
			for j in ceili(a.distance_to(b)/6.)+1:
				var q:=a.lerp(b,float(j)/maxi(1,ceili(a.distance_to(b)/6.)))
				var k:=Vector2i(floori(q.x/48.),floori(q.z/48.))
				for x in range(-1,2):
					for z in range(-1,2):corridor_cells[k+Vector2i(x,z)]=true
	for zone:Dictionary in world_data.zones:
		if zone.tier!="physics" or not corridor_cells.has(Vector2i(zone.x,zone.z)):continue
		var p:String=zone.path
		var newer:="res://assets/v32/world/"+str(zone.id)+".scn";var old:="res://assets/v31/world/"+str(clean.namespace)+"/"+str(zone.id)+".scn"
		if ResourceLoader.exists(newer):p=newer
		elif ResourceLoader.exists(old):p=old
		if clean.rows.has(zone.id) and clean.rows[zone.id][0]==p and clean.rows[zone.id][1]!="":p=clean.rows[zone.id][1]
		install(aliases.get(zone.id,p))
	for guard:String in ["es_floor_sleeves","lift_stair_guards"]:install("res://assets/v40/stream/"+guard+".scn")
	var cat_paths:=preload("res://district_stream_v37.gd").GALLERY_CATALOGS.duplicate()
	for folder:String in ["retail","commons","gardens","resort","horology"]:
		var path:="res://assets/v43/"+folder+"/index.json"
		if FileAccess.file_exists(path) and not path in cat_paths:cat_paths.append(path)
	for path:String in cat_paths:
		var catalog=js(path)
		if not catalog is Array:continue
		for c in catalog:
			if c is Array and c.size()>3 and corridor_cells.has(Vector2i(floori(c[1]/48.),floori(c[3]/48.))):install(c[0])
	await physics_frame;await physics_frame
	space=world.direct_space_state
	var rejected:={};var final:={}
	for id:String in links:
		var d:Dictionary=links[id];var pts:Array=d.path
		if d.type=="stair":
			var staircase:=stair_line(pts)
			if not staircase.is_empty():d.path=staircase;final[id]=d
			else:rejected[id]="no supported parallel lane"
			continue
		var line:Array=[pts[0]]
		for i in range(1,pts.size()):
			var a:=v(pts[i-1]);var b:=v(pts[i])
			if valid(a,b,d.type=="stair"):line.append(pts[i])
			elif d.type=="bridge":
				var extra:=detour(a,b)
				if extra.is_empty():rejected[id]=i;break
				for q:Vector3 in extra:line.append(arr(q))
			else:rejected[id]=i;break
		if not rejected.has(id):d.path=line;final[id]=d
	var f:=FileAccess.open(args[1],FileAccess.WRITE)
	f.store_string(JSON.stringify({"links":final,"rejected_edges":rejected}));f.close()
	print("TRANSFER LINKS ",final.size(),"/",links.size()," rejects ",rejected)
	for body:RID in bodies:PhysicsServer3D.free_rid(body)
	bodies.clear();shape_refs.clear();quit()
