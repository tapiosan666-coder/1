extends Node3D
## Near-field shop fitting. The old shell, doors and transport remain available
## while a new display cell is being read. Dynamic geometry is never a floor.
const TILE := 32.
const RADIUS := 65.
const RETAIN := 83.
const DIRECTORY := "res://assets/v38/districts/"
const Loader:=preload("res://resource_queue_v40.gd")
const FOREST:="res://assets/v44/stream/woodland/horizon.scn"
var greenbelt_ready:=false
var greenbelt_requested:=false
var game:Node3D
var grid:Dictionary={}
# Ordinary shops and long-distance landmarks have different horizontal search radii.
var band_limits:Dictionary={}
# New public spaces and tenant displays share the district request budget, queue,
# and arrival barrier. Their roots use site coordinates; index their footprint,
# not the scene root at (0,0,0).
const FITOUT_CATALOG := "res://assets/v40/density/cells.json"
var fitout_extents:Dictionary={}
const GALLERY_CATALOGS := [
 "res://assets/v41/landmarks/index.json", "res://assets/v41/frontages/index.json", "res://assets/v41/roof-rest/index.json",
 "res://assets/v42/commons/index.json", "res://assets/v43/retail/index.json", "res://assets/v42/gardens/index.json",
 "res://assets/v43/resort/index.json", "res://assets/v44/resort/index.json", "res://assets/v44/stream/woodland/index.json",
 "res://assets/v44/retail/index.json","res://assets/v44/passages/index.json", "res://assets/arcades/index.json"
]
var gallery_heights:Dictionary={}
var gallery_vistas:Dictionary={}
var cell_centres:Dictionary={}
var largest_extent:=TILE*.5
var largest_sightline:=TILE*.5
var live:Dictionary={}
var pending:Dictionary={}
var wanted:Dictionary={}
var queue:Array[String]=[]
var retiring:Array[String]=[]
var missing:Dictionary={}
# Detached roots retain their actual geometry and collision shapes while the
# current wing remains playable. Registration occurs at the regular attach().
var arrival_point := Vector3.INF
var arrival_cells: Dictionary = {}
var staged: Dictionary = {}
var last:=Vector3.INF
var elapsed:=0.
var loaded_cells:=0
var use_worker:=true
var staging_jobs:Dictionary={}
var light_grid:Dictionary={}
var entrance_lights:Array[SpotLight3D]=[]
const TASK_CATALOG := "res://assets/v43/lighting/shelf-sources.json"
const TASK_COLOURS := ["#ffd1a0","#e4f3ff","#ffebdf","#ffe2be","#f4eada"]
var shelf_sources:Dictionary={}
var task_lights_pending:=false
var task_lights_requested:=false

func setup(scene:Node3D) -> void:
	name="V37_Districts"
	game=scene
	var rows:Dictionary=scene.read_json("res://source/v38/cells.json")
	for key:String in rows:
		register_cell(key,scene.v3(rows[key]))
	for row:Array in scene.read_json(FITOUT_CATALOG):
		var path:String=row[0]
		register_cell(path,Vector3(row[1],row[2],row[3]),row[4])
		fitout_extents[path]=float(row[4])
		largest_extent=maxf(largest_extent,row[4])
		if row.size()>5:
			for light:Array in row[5]:
				var source:Vector3=scene.v3(light[0])
				register_light(source,source.direction_to(scene.v3(light[1])),Color(light[2]))
	var room_returns:Dictionary=scene.read_json("res://assets/arcades/room-returns.json")
	for catalog:String in GALLERY_CATALOGS:
		if not FileAccess.file_exists(catalog):continue
		for row:Array in scene.read_json(catalog):
			var path:String=room_returns.get(row[0],row[0])
			# The fitted orchard window replaces the v44 glazing, produce and collision together.
			if path == "res://assets/v44/resort/ReturnWindowCSE.scn" and ResourceLoader.exists("res://assets/arcades/OrchardWindow.scn"):
				continue
			var extent:=float(row[4])
			fitout_extents[path]=extent
			gallery_heights[path]=float(row[5]) if row.size()>5 else 0.
			gallery_vistas[path]=float(row[6]) if row.size()>6 else 0.
			register_cell(path,Vector3(row[1],row[2],row[3]),extent,gallery_heights[path],gallery_vistas[path])
			largest_sightline=maxf(largest_sightline,extent+float(gallery_vistas[path]))
			largest_extent=maxf(largest_extent,extent)
	prepare_entrance_lights()
	if is_instance_valid(game.player):schedule(game.player.position)

func register_cell(key:String,centre:Vector3,extent:float=TILE*.5,height:float=0.,vista:float=0.) -> void:
	cell_centres[key]=centre
	var band:=floori((extent+vista)/TILE)
	var tile:=Vector3i(floori(centre.x/TILE),band,floori(centre.z/TILE))
	if not grid.has(tile):grid[tile]=[]
	grid[tile].append([key,centre,extent,height,vista])
	var limits:Vector2=band_limits.get(band,Vector2.ZERO)
	band_limits[band]=Vector2(maxf(limits.x,extent),maxf(limits.y,extent+vista))

func nearby(point:Vector3,radius:float,height:float,vistas:bool) -> Dictionary:
	var found:Dictionary={}
	for band:int in band_limits:
		var limits:Vector2=band_limits[band]
		var search:=radius+(limits.y if vistas else limits.x)
		for x in range(floori((point.x-search)/TILE),floori((point.x+search)/TILE)+1):
			for z in range(floori((point.z-search)/TILE),floori((point.z+search)/TILE)+1):
				var tile:=Vector3i(x,band,z)
				if not grid.has(tile):continue
				for row:Array in grid[tile]:
					var p:Vector3=row[1]
					if absf(point.y-p.y)>=height+float(row[3]):continue
					var reach:=radius+(float(row[4]) if vistas else 0.)
					var dx:=maxf(0.,absf(point.x-p.x)-float(row[2]))
					var dz:=maxf(0.,absf(point.z-p.z)-float(row[2]))
					if dx*dx+dz*dz<reach*reach:found[row[0]]=p
	return found

func cell_scene(key:String) -> String:
	if fitout_extents.has(key):return key
	return DIRECTORY+key+".scn"

func register_light(position_world:Vector3,aim:Vector3,tint:Color) -> void:
	var tile:=Vector2i(floori(position_world.x/16.),floori(position_world.z/16.))
	if not light_grid.has(tile):light_grid[tile]=[]
	light_grid[tile].append([position_world,aim,tint])

func entrance_colour(seed_value:int) -> Color:
	return Color("#ffdfb8") if seed_value%2==0 else Color("#fff1e3")

# Spot colours come from the storefront program. Warm bread and textiles,
# neutral electronics and cooler cosmetic counters remain readable from the arcade.
func display_colour(category:String,seed_value:int) -> Color:
	for word:String in ["カフェ","ベーカリー","飲食","レストラン","フード","食品"]:
		if category.contains(word):return Color("#ffd8a7")
	for word:String in ["家電","モバイル","眼鏡","医薬","スポーツ"]:
		if category.contains(word):return Color("#e5f4ff")
	for word:String in ["ケア","化粧","美容","服飾","ファッション"]:
		if category.contains(word):return Color("#ffede7")
	if category.contains("書") or category.contains("家具"):return Color("#ffe2bf")
	return entrance_colour(seed_value)

func prepare_entrance_lights() -> void:
	for row:Dictionary in game.brand_registry.values():
		if not row.has("sign_position") or not row.has("normal"):continue
		var p:Vector3=game.v3(row.sign_position)
		var inward:Vector3=-Vector3(row.normal[0],0,row.normal[1]).normalized()
		p+=inward*.88
		register_light(p,Vector3.DOWN+inward*.47,display_colour(str(row.category),str(row.store_id).hash()))
	for emitter:Array in game.read_json("res://source/v38/lighting.json"):
		var p:=Vector3(emitter[0],emitter[1],emitter[2])
		register_light(p,Vector3.DOWN,entrance_colour(int(emitter[3])))
	for i in 4:
		var lamp:=SpotLight3D.new()
		lamp.visible=false
		lamp.spot_range=8.8
		lamp.spot_angle=48.
		lamp.light_energy=2.85
		lamp.shadow_enabled=false
		add_child(lamp)
		entrance_lights.append(lamp)

func poll_shelf_lighting() -> void:
	if not use_worker:return
	if not task_lights_requested:
		task_lights_requested=true
		task_lights_pending=Loader.request(TASK_CATALOG,"JSON")==OK
		return
	if not task_lights_pending or Loader.status(TASK_CATALOG)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
	var catalog:=Loader.take(TASK_CATALOG) as JSON
	task_lights_pending=false
	if catalog:
		shelf_sources=catalog.data
		aim_entrance_lights(game.player.position)

func aim_entrance_lights(point:Vector3) -> void:
	var cell:=Vector2i(floori(point.x/16.),floori(point.z/16.))
	var nearby:Array=[]
	for x in range(cell.x-1,cell.x+2):
		for z in range(cell.y-1,cell.y+2):
			for source:Array in shelf_sources.get("%d,%d"%[x,z],[]):
				var emitter:=Vector3(source[0],source[1],source[2])
				var dy:=emitter.y-point.y
				if dy<.85 or dy>4.4 or emitter.distance_squared_to(point)>73.:continue
				var angle:float=source[3]
				var aim:=Vector3(-sin(angle)*.20,-1.,-cos(angle)*.20)
				nearby.append([emitter,aim,Color(TASK_COLOURS[int(source[4])]),true])
			for r:Array in light_grid.get(Vector2i(x,z),[]):
				var p:Vector3=r[0]
				var dy:=p.y-point.y
				if dy>.8 and dy<6.0 and p.distance_squared_to(point)<210.:nearby.append(r)
	nearby.sort_custom(func(a:Array,b:Array):return point.distance_squared_to(a[0])<point.distance_squared_to(b[0]))
	# Keep overhead circulation lighting when several shelving bars flank one aisle.
	var accepted:Array=[]
	var case_count:=0
	for row:Array in nearby:
		if row.size()>3:
			if case_count==2:continue
			case_count+=1
		accepted.append(row)
		if accepted.size()==entrance_lights.size():break
	for i in entrance_lights.size():
		var lamp:=entrance_lights[i]
		lamp.visible=i<accepted.size()
		if lamp.visible:
			var row:Array=accepted[i]
			var display_bar:=row.size()>3
			lamp.spot_range=4.25 if display_bar else 8.8
			lamp.spot_angle=48. if display_bar else 46.
			lamp.light_energy=1.55 if display_bar else 2.85
			lamp.light_specular=.42 if display_bar else .67
			lamp.position=row[0]
			var aim:Vector3=row[1]
			var up:=Vector3.RIGHT if absf(aim.normalized().dot(Vector3.FORWARD))>.99 else Vector3.FORWARD
			lamp.look_at(lamp.global_position+aim,up)
			lamp.light_color=row[2]

func near_cell(point:Vector3,p:Vector3,limit:float,dy:float,key:String,vista:bool=true) -> bool:
	var extent:=float(fitout_extents.get(key,TILE*.5))
	if vista:limit+=float(gallery_vistas.get(key,0.))
	dy+=float(gallery_heights.get(key,0.))
	var dx:=maxf(0.,absf(p.x-point.x)-extent)
	var dz:=maxf(0.,absf(p.z-point.z)-extent)
	return absf(point.y-p.y)<dy and dx*dx+dz*dz<limit*limit

func schedule(point:Vector3) -> void:
	last=point
	aim_entrance_lights(point)
	wanted.clear()
	queue.clear()
	retiring.clear()
	for key:String in live.keys():
		if not near_cell(point,cell_centres[key],RETAIN,10.8,key):
			retiring.append(key)
	wanted=nearby(point,RADIUS,8.2,true)
	var priorities:Array=[]
	for key:String in wanted:
		if not live.has(key) and not pending.has(key) and not missing.has(key):
			priorities.append([priority(point,wanted[key]),key])
	priorities.sort()
	for i in range(priorities.size()-1,-1,-1):
		queue.append(priorities[i][1])

func priority(point:Vector3,p:Vector3) -> float:
	var d:=p-point
	return d.x*d.x+d.z*d.z+24.*d.y*d.y

func collect_arrival(point:Vector3) -> void:
	arrival_point=point
	arrival_cells=nearby(point,24.,4.5,false)
	# During fast travel the old player can stay motionless until the new
	# landing is ready. Do not let old pending tickets monopolize both slots.
	if last.is_finite() and last.distance_to(point)>RETAIN:
		for key:String in pending.keys():
			if not arrival_cells.has(key):
				Loader.abandon(cell_scene(key))
				pending.erase(key)
	for key:String in staging_jobs.keys():
		if not arrival_cells.has(key):
			var job=staging_jobs[key]
			if is_instance_valid(job.root):job.root.queue_free()
			job.release_state()
			staging_jobs.erase(key)
	for key:String in staged.keys():
		if not arrival_cells.has(key):
			staged[key].free()
			staged.erase(key)

func prepare_greenbelt()->bool:
	if greenbelt_ready:return true
	var scene:PackedScene
	if greenbelt_requested:
		var state:=Loader.status(FOREST)
		if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return false
		if state==ResourceLoader.THREAD_LOAD_LOADED:scene=Loader.take(FOREST)
		greenbelt_requested=false
	elif Loader.request(FOREST,"PackedScene")==OK:
		greenbelt_requested=true
		return false
	if scene==null:scene=load(FOREST)
	add_child(scene.instantiate())
	greenbelt_ready=true
	return true

func stage_native(key:String,scene:PackedScene,deadline:int)->bool:
	var job=staging_jobs.get(key)
	if job==null:
		job=preload("res://zone_builder_v40.gd").new()
		job.start(scene,{})
		staging_jobs[key]=job
	var runtime:=game.get_node("V30_Runtime")
	while job.cursor<job.count and Time.get_ticks_usec()<deadline:
		var node:Node=job.append_one(self)
		if node is GeometryInstance3D and runtime.sun_cover!=null:runtime.sun_cover.prepare_one(node)
	if job.cursor<job.count:return false
	staged[key]=job.root
	job.root.set_meta("v44_native_mount",true)
	job.release_state()
	staging_jobs.erase(key)
	return true

func prepare_arrival(point:Vector3,deadline_usec:int) -> bool:
	var forest_ready:=prepare_greenbelt()
	if arrival_point!=point:
		collect_arrival(point)
	for key:String in arrival_cells:
		if live.has(key) or staged.has(key) or missing.has(key):continue
		if Time.get_ticks_usec()>=deadline_usec:return false
		if staging_jobs.has(key):
			stage_native(key,null,deadline_usec)
			continue
		var path:=cell_scene(key)
		var packed:PackedScene
		if pending.has(key):
			Loader.prioritize(path)
			var status:=Loader.status(path)
			if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
			pending.erase(key)
			if status==ResourceLoader.THREAD_LOAD_LOADED:
				packed=Loader.take(path)
			else:packed=load(path)
		elif use_worker and pending.size()<2 and Loader.request(path,"PackedScene",false,ResourceLoader.CACHE_MODE_REUSE,Loader.FOREGROUND)==OK:
			pending[key]=true
			continue
		elif use_worker and pending.size()>=2:
			continue
		else:packed=load(path)
		if packed!=null:
			stage_native(key,packed,deadline_usec)
		else:
			push_error("売場区画を開けません: "+key)
			missing[key]=true
	for key:String in arrival_cells:
		if not live.has(key) and not staged.has(key):
			if missing.has(key) and fitout_extents.has(key):continue
			return false
	return forest_ready

func read_scene(path:String)->PackedScene:
	var started:=Time.get_ticks_usec()
	var packed:PackedScene=load(path)
	preload("res://stream_budget_v40.gd").record_unit(&"district_read",started)
	return packed

func attach(key:String,packed:PackedScene) -> void:
	if not wanted.has(key) or live.has(key):return
	if packed==null and not staged.has(key):
		missing[key]=true
		push_error("売場区画を開けません: "+key)
		return
	var started:=Time.get_ticks_usec()
	var node:Node3D
	if staged.has(key):
		node=staged[key]
		staged.erase(key)
	else:node=packed.instantiate()
	if node.get_parent()==null:add_child(node)
	var runtime:Node=game.get_node("V30_Runtime")
	if not node.has_meta("v44_native_mount") and runtime.sun_cover!=null:runtime.sun_cover.prepare(node)
	live[key]=node
	loaded_cells+=1
	preload("res://stream_budget_v40.gd").record_unit(&"district_mount",started)

func update_near() -> void:
	if not is_instance_valid(game.player):return
	var point:Vector3=game.player.position
	schedule(point)
	# A fast-travel arrival or authoring capture must have the same occupied
	# room and physical footprint as a player walking in normally.
	for key:String in wanted.keys():
		if live.has(key) or staging_jobs.has(key) or not near_cell(point,wanted[key],24.,4.5,key,false):continue
		var path:=cell_scene(key)
		var packed:PackedScene
		if staged.has(key):pass
		elif pending.has(key):
			var state:=Loader.status(path)
			if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
			pending.erase(key)
			if state==ResourceLoader.THREAD_LOAD_LOADED:packed=Loader.take(path)
			else:packed=read_scene(path)
		else:packed=load(path)
		attach(key,packed)
	tick()

func tick(deadline:int=0) -> void:
	if deadline==0:deadline=Time.get_ticks_usec()+2300
	for key:String in pending.keys():
		if Time.get_ticks_usec()>=deadline:return
		var path:=cell_scene(key)
		var status:=Loader.status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		pending.erase(key)
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			var packed:PackedScene=Loader.take(path)
			if wanted.has(key):attach(key,packed)
			elif arrival_cells.has(key) and not staged.has(key) and packed!=null:staged[key]=packed.instantiate()
		elif wanted.has(key):attach(key,read_scene(path))
		if Time.get_ticks_usec()>=deadline:return
	while not queue.is_empty() and pending.size()<2 and Time.get_ticks_usec()<deadline:
		var key:String=queue.pop_back()
		if live.has(key) or staging_jobs.has(key) or not wanted.has(key) or missing.has(key):continue
		var path:=cell_scene(key)
		if staged.has(key):attach(key,null)
		elif use_worker and Loader.request(path,"PackedScene")==OK:
			pending[key]=true
		else:
			attach(key,read_scene(path))

	while not retiring.is_empty() and Time.get_ticks_usec()<deadline:
		var key:String=retiring.pop_back()
		if not live.has(key) or wanted.has(key):continue
		var node:Node3D=live[key]
		live.erase(key)
		remove_child(node)
		node.queue_free()

func _process(dt:float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.player):return
	if preload("res://stream_budget_v40.gd").submit(game,&"districts",_walk_stream_step,dt):return
	_walk_stream_step(dt,Time.get_ticks_usec()+2300)

func _walk_stream_step(dt:float,deadline:int)->void:
	elapsed+=dt
	if Time.get_ticks_usec()>=deadline:return
	if not task_lights_requested or task_lights_pending:poll_shelf_lighting()
	var p:Vector3=game.player.position
	if elapsed>.18 and last.distance_squared_to(p)>1.0:
		elapsed=0.
		var query_started:=Time.get_ticks_usec()
		schedule(p)
		preload("res://stream_budget_v40.gd").record_unit(&"district_schedule",query_started)
	if not pending.is_empty() or not queue.is_empty() or not retiring.is_empty():tick(deadline)

## Inspection of the district stream for the player's current view.
func density_status() -> Dictionary:
	var paths:Array[String]=[]
	var live_wanted:=0
	var near_count:=0
	var live_near:=0
	for key:String in wanted:
		if not fitout_extents.has(key):continue
		paths.append(key)
		if live.has(key):live_wanted+=1
		if near_cell(last,wanted[key],24.,4.5,key,false):
			near_count+=1
			if live.has(key):live_near+=1
	return {"wanted":paths.size(),"live_wanted":live_wanted,"near":near_count,"live_near":live_near,"paths":paths}

func _exit_tree() -> void:
	set_process(false)
	if greenbelt_requested:Loader.abandon(FOREST)
	if task_lights_pending:Loader.abandon(TASK_CATALOG)
	for node:Node in staged.values():node.free()
	staged.clear()
	for key:String in pending:
		var path:=cell_scene(key)
		Loader.abandon(path)
	pending.clear()
