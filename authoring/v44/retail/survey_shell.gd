extends "res://authoring/v40/density/retail/survey.gd"
## Prove that a full-height finish is on one solid facade, never across an opening.
func measure(row:Array,y:float) -> Array:
	var p:=Vector3(row[0],y,row[1])
	var b:=Basis(Vector3.UP,row[2])
	var face:=Vector3.ZERO
	var least:=INF
	for i in 7:
		var frac:float=(i/6.0-.5)*.99
		for level in [.32,1.34,2.12,3.03]:
			var at:Vector3=p+frac*float(row[3])*b.x+Vector3.UP*level
			var hit:=world_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+b.z*.76,at-b.z*.74,1))
			if hit.is_empty() or Vector3(hit.normal).dot(b.z)<.976:return []
			var dist:float=Vector3(hit.position-at).dot(b.z)
			if i==0 and level==.32:face=p+dist*b.z
			elif absf(Vector3(hit.position-face).dot(b.z))>.079:return []
			least=minf(least,dist)
	for edge in [-.48,0.,.48]:
		var at:Vector3=p+b.x*float(row[3])*edge+b.z*.92
		var down:=floor_at(at)
		if absf(down-y)>.24:return []
	var start:=p+b.z*(least+.14)+Vector3.UP*2.84
	var up:=world_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+Vector3.UP*3.25,1))
	var height:=Vector3(up.position).y-y if not up.is_empty() and Vector3(up.normal).y<-.90 else 3.055
	return [snappedf(face.x,.001),y,snappedf(face.z,.001),row[2],row[3],snappedf(height,.001),row[4]]

## An occupied market wall can have a cold cabinet, or a real door, below its solid head.
## Sample only the clerestory when the full-height bay fails. Never span the door.
func measure_upper(row:Array,y:float) -> Array:
	var p:=Vector3(row[0],y,row[1])
	var b:=Basis(Vector3.UP,row[2])
	var offset:float=-INF
	var initial:float=-INF
	var height:=INF
	for i in 13:
		var u:float=(i/12.0-.5)*.994
		var q:Vector3=p+b.x*float(row[3])*u
		for yy in [3.0,3.52,4.10]:
			var a:=q+Vector3.UP*float(yy)
			var h:=world_state.intersect_ray(PhysicsRayQueryParameters3D.create(a+b.z*.55,a-b.z*.55,1))
			if h.is_empty() or Vector3(h.normal).dot(b.z)<.978:return []
			var along:float=Vector3(h.position-a).dot(b.z)
			if is_inf(initial):initial=along
			if absf(along-initial)>.035:return []
			offset=maxf(offset,along)
		if i%6==0:
			var ceil_at:=q+b.z*(offset+.16)+Vector3.UP*3.28
			var roof:=world_state.intersect_ray(PhysicsRayQueryParameters3D.create(ceil_at,ceil_at+Vector3.UP*3.,1))
			if roof.is_empty() or Vector3(roof.normal).y>-.93:return []
			height=minf(height,Vector3(roof.position).y-y)
	if height<4.1:return []
	var face:=p+b.z*offset
	return [snappedf(face.x,.001),y,snappedf(face.z,.001),row[2],row[3],snappedf(height,.001),row[4],3.0]

func run()->void:
	var argv:=OS.get_cmdline_user_args()
	var candidates:Array=json_data(argv[0])
	var zones:Array=json_data("res://assets/v30/world/index.json").zones
	var clean:Dictionary=json_data("res://source/v40_stream/clean.json")
	var changes:Dictionary=json_data("res://assets/v40/stream/world-overrides.json")
	changes.merge(json_data("res://assets/v40/stream/es_cells/index.json"),true)
	var output:Dictionary={}
	for wing in ["A","B","C"]:
		for floor_id:String in ["B1","1F","2F","3F","RF"]:
			arena=Node3D.new();root.add_child(arena);used.clear()
			var tiles:Dictionary={};var subset:Array=[]
			for row:Dictionary in candidates:
				if row.wing!=wing or row.floor!=floor_id:continue
				subset.append(row)
				for candidate:Array in row.walls:
					for sx in [-4.,4.]:
						for sz in [-4.,4.]:tiles[Vector2i(floori((candidate[0]+sx)/48.),floori((candidate[1]+sz)/48.))]=true
			for zone:Dictionary in zones:
				if zone.tier!="physics" or not tiles.has(Vector2i(int(zone.x),int(zone.z))):continue
				var resolved:String=zone.path
				var repair:="res://assets/v32/world/"+str(zone.id)+".scn"
				var prev:="res://assets/v31/world/"+str(clean.namespace)+"/"+str(zone.id)+".scn"
				if ResourceLoader.exists(repair):resolved=repair
				elif ResourceLoader.exists(prev):resolved=prev
				if clean.rows.has(zone.id) and clean.rows[zone.id][0]==resolved and clean.rows[zone.id][1]!="":resolved=clean.rows[zone.id][1]
				install(changes.get(zone.id,resolved))
			for i in 3:await physics_frame
			world_state=arena.get_world_3d().direct_space_state
			for row:Dictionary in subset:
				var accepted:Array=[]
				for candidate:Array in row.walls:
					var bay:=measure(candidate,float(row.y))
					if bay.is_empty() and row.id in ["B1-AE1","BB1-MARKET","AB1-001","A1F-001"]:
						bay=measure_upper(candidate,float(row.y))
					if not bay.is_empty():accepted.append(bay)
				output[row.id]=accepted
			arena.free();await physics_frame
	var f:=FileAccess.open(argv[1],FileAccess.WRITE);f.store_string(JSON.stringify(output));f.close()
	print("V44 shell survey ",output.size());quit()
