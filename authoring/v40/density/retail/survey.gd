extends SceneTree
# Sample the same packed physics cells used by the world streamer, in a scratch World3D.
var arena: Node3D
var used := {}
var installing: String
var actor: CharacterBody3D
var after_install:=false
var rejections := {}
var world_state: PhysicsDirectSpaceState3D
var rows: Array
var args: PackedStringArray
func _initialize() -> void:
	call_deferred("run")

func json_data(path: String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func note(why: String) -> bool:
	rejections[why] = rejections.get(why, 0) + 1
	return false

func copy_shapes(n: Node, base: Transform3D, parent_layer: int) -> void:
	var frame := base
	if n is Node3D:
		frame = base * n.transform
	var layer := parent_layer
	if n is CollisionObject3D:
		layer = n.collision_layer if n is StaticBody3D else 0
	if n is CollisionShape3D and n.shape and not n.disabled and layer != 0:
		var body := StaticBody3D.new()
		body.collision_layer = layer
		body.set_meta("baked_path",installing)
		body.transform = frame
		var collider := CollisionShape3D.new()
		collider.shape = n.shape
		body.add_child(collider)
		arena.add_child(body)
	for child in n.get_children():
		copy_shapes(child, frame, layer)

func install(path: String) -> void:
	if used.has(path) or not ResourceLoader.exists(path):
		return
	used[path] = true
	installing=path
	var packed := load(path) as PackedScene
	if packed:
		var obj := packed.instantiate()
		copy_shapes(obj, Transform3D.IDENTITY, 0)
		obj.free()

func clear_box(pos: Vector3, yaw: float, size: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	q.shape = box
	q.collision_mask = 1
	q.transform = Transform3D(Basis(Vector3.UP,yaw),pos)
	return world_state.intersect_shape(q,1).is_empty()

func floor_at(pos: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP*.46, pos - Vector3.UP*.48, 1)
	var hit := world_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < .88: return -1000
	return hit.position.y

func check(p: Array, y: float):
	var x: float=p[0]; var z: float=p[1]; var yaw: float=p[2]; var w: float=p[3];var d: float=p[4]
	var place := Vector3(x,y,z)
	var basis := Basis(Vector3.UP,yaw)
	var ground := floor_at(place)
	if absf(ground-y)>.42:
		note("floor");return null
	for dx in [-.46*w,.46*w]:
		for dz in [-.44*d,.44*d]:
			if absf(floor_at(place+basis*Vector3(dx,0,dz))-ground)>.065:
				note("corner");return null
	place.y = ground
	if not clear_box(place+Vector3.UP*1.16,yaw,Vector3(w+.02,2.22,d+.02)):
		note("occupied");return null
	var stand := place+basis*Vector3(0,0,d/2+.60)
	if absf(floor_at(stand)-ground)>.10 or not clear_box(stand+Vector3.UP*.94,yaw,Vector3(minf(w*.72,.95),1.78,.96)):
		note("browse");return null
	return ground

func check_installed(p:Array, floor_y:float)->Dictionary:
	var n:=Vector3(sin(p[2]),0,cos(p[2]))
	var stand:Vector3=Vector3(p[0],floor_y,p[1])+n*(p[4]/2.+.60)
	var ground:=floor_at(stand)
	var start:=Transform3D(Basis.IDENTITY,stand+Vector3.UP*.048+n*.18)
	var enters:=not actor.test_move(start,-n*.18,null,.001)
	var hit:=KinematicCollision3D.new()
	var collides:=actor.test_move(Transform3D(Basis.IDENTITY,stand+Vector3.UP*.048),-n*.72,hit,.001)
	var host:=""
	if collides and hit.get_collider()!=null:host=hit.get_collider().get_meta("baked_path","")
	return {"floor":absf(ground-floor_y)<.115,"approach_18cm":enters,"visible_cabinet_stops_capsule":host.begins_with("res://assets/v40/density/retail/"),"blocking_scene":host}

func run() -> void:
	args=OS.get_cmdline_user_args()
	rows = json_data(args[0])
	after_install=args.size()>2
	var density=[]
	if after_install:density=json_data("res://assets/v40/density/retail/index.json")
	var zones: Array=json_data("res://assets/v30/world/index.json")["zones"]
	var clean: Dictionary=json_data("res://source/v40_stream/clean.json")
	var changes: Dictionary=json_data("res://assets/v40/stream/world-overrides.json")
	changes.merge(json_data("res://assets/v40/stream/es_cells/index.json"), true)
	var sales: Dictionary=json_data("res://assets/v40retail/sales/manifest.json")["stores"]
	var results: Array=[]
	for wing in ["A","B","C"]:
		for floor_id: String in ["B1","1F","2F","3F","RF"]:
			arena=Node3D.new();root.add_child(arena);used.clear()
			var native_cells: Dictionary={}
			var districts: Dictionary={}
			for row in rows:
				if row.wing!=wing or row.floor!=floor_id:continue
				if not row.sites.is_empty() and sales.has(row.id):
					for part in int(sales[row.id].parts):
						install("res://assets/v40retail/sales/%s-%02d.scn"%[row.id,part])
				for p in row.sites:
					for dx in [-2.,2.]:
						for dz in [-2.,2.]:
							native_cells[Vector2i(floori((p[0]+dx)/48.),floori((p[1]+dz)/48.))]=true
							districts["%s_%d_%d"%[floor_id,floori((p[0]+dx)/32.),floori((p[1]+dz)/32.)]]=true
			for row in zones:
				if row.tier=="physics" and native_cells.has(Vector2i(int(row.x),int(row.z))):
					var resolved:String=row.path
					var repaired:="res://assets/v32/world/"+str(row.id)+".scn"
					var previous:="res://assets/v31/world/"+str(clean.namespace)+"/"+str(row.id)+".scn"
					if ResourceLoader.exists(repaired):resolved=repaired
					elif ResourceLoader.exists(previous):resolved=previous
					if clean.rows.has(row.id) and clean.rows[row.id][0]==resolved and clean.rows[row.id][1]!="":resolved=clean.rows[row.id][1]
					install(changes.get(row.id,resolved))
			for id in districts:
				install("res://assets/v38/districts/"+id+".scn")
			install("res://assets/v40/stream/es_floor_sleeves.scn")
			install("res://assets/v40/stream/lift_stair_guards.scn")
			if after_install:
				for row in density:
					if row.wing==wing and row.floor==floor_id:install(row.path)
				actor=CharacterBody3D.new()
				arena.add_child(actor)
				var cap:=CapsuleShape3D.new();cap.height=1.8;cap.radius=.30
				var col:=CollisionShape3D.new();col.shape=cap;col.position.y=.90;actor.add_child(col)
				actor.position=Vector3(0,16000,0)
			await physics_frame
			await physics_frame
			world_state=root.world_3d.direct_space_state
			for row in rows:
				if row.wing!=wing or row.floor!=floor_id:continue
				var chosen: Array=[]
				for p in row.sites:
					if after_install:
						chosen.append(check_installed(p,p[8]))
						continue
					var separated:=true
					for prev in chosen:
						if Vector2(p[0],p[1]).distance_to(Vector2(prev[0],prev[1]))<6.:separated=false
					if not separated:continue
					var height=check(p,row.y)
					if height==null:continue
					var loc:Array=p.duplicate();loc.append(snappedf(height,.001))
					chosen.append(loc)
					if chosen.size()>=(2 if row.area>=600. else 1):break
				results.append({"id":row.id,"sites":chosen})
			print(wing," ",floor_id," shapes ",arena.get_child_count()," checked ",results.size())
			arena.free()
			await physics_frame
	var out:=FileAccess.open(args[1],FileAccess.WRITE)
	out.store_string(JSON.stringify({"results":results,"rejections":rejections}))
	out.close()
	quit()
