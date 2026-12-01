extends Node3D
## Near-field shop fitting. The old shell, doors and transport remain available
## while a new display cell is being read. Dynamic geometry is never a floor.
const TILE := 32.
const RADIUS := 65.
const RETAIN := 83.
const DIRECTORY := "res://assets/v38/districts/"
var game:Node3D
var grid:Dictionary={}
var live:Dictionary={}
var pending:Dictionary={}
var wanted:Dictionary={}
var queue:Array[String]=[]
var missing:Dictionary={}
var last:=Vector3.INF
var elapsed:=0.
var loaded_cells:=0
var use_worker:=false
var light_grid:Dictionary={}
var entrance_lights:Array[SpotLight3D]=[]

func setup(scene:Node3D) -> void:
	name="V37_Districts"
	game=scene
	var adapter:=RenderingServer.get_video_adapter_name().to_lower()
	use_worker=not adapter.is_empty() and not adapter.contains("llvmpipe") and not adapter.contains("lavapipe")
	var rows:Dictionary=scene.read_json("res://source/v38/cells.json")
	for key:String in rows:
		var p:Vector3=scene.v3(rows[key])
		var cell:=Vector2i(floori(p.x/TILE),floori(p.z/TILE))
		if not grid.has(cell):grid[cell]=[]
		grid[cell].append([key,p])
	var landscape:=Node3D.new()
	landscape.set_script(load("res://greenbelt_v38.gd"))
	add_child(landscape)
	landscape.call("setup",scene.read_json("res://source/v38/greenbelt.json"))
	prepare_entrance_lights()
	update_near()

func prepare_entrance_lights() -> void:
	for row:Dictionary in game.brand_registry.values():
		if not row.has("sign_position") or not row.has("normal"):continue
		var p:Vector3=game.v3(row.sign_position)
		var inward:Vector3=-Vector3(row.normal[0],0,row.normal[1]).normalized()
		p+=inward*.88
		var cell:=Vector2i(floori(p.x/16.),floori(p.z/16.))
		if not light_grid.has(cell):light_grid[cell]=[]
		light_grid[cell].append([p,inward,str(row.store_id).hash()])
	for emitter:Array in game.read_json("res://source/v38/lighting.json"):
		var p:=Vector3(emitter[0],emitter[1],emitter[2])
		var cell:=Vector2i(floori(p.x/16.),floori(p.z/16.))
		if not light_grid.has(cell):light_grid[cell]=[]
		light_grid[cell].append([p,Vector3.ZERO,int(emitter[3])])
	for i in 4:
		var lamp:=SpotLight3D.new()
		lamp.visible=false
		lamp.spot_range=8.8
		lamp.spot_angle=48.
		lamp.light_energy=2.85
		lamp.shadow_enabled=false
		add_child(lamp)
		entrance_lights.append(lamp)

func aim_entrance_lights(point:Vector3) -> void:
	var cell:=Vector2i(floori(point.x/16.),floori(point.z/16.))
	var nearby:Array=[]
	for x in range(cell.x-1,cell.x+2):
		for z in range(cell.y-1,cell.y+2):
			for r:Array in light_grid.get(Vector2i(x,z),[]):
				var p:Vector3=r[0]
				var dy:=p.y-point.y
				if dy>.8 and dy<6.0 and p.distance_squared_to(point)<210.:nearby.append(r)
	nearby.sort_custom(func(a:Array,b:Array):return point.distance_squared_to(a[0])<point.distance_squared_to(b[0]))
	for i in entrance_lights.size():
		var lamp:=entrance_lights[i]
		lamp.visible=i<nearby.size()
		if lamp.visible:
			var row:Array=nearby[i]
			lamp.position=row[0]
			lamp.look_at(lamp.global_position+Vector3.DOWN+Vector3(row[1])*.24,Vector3.FORWARD)
			lamp.light_color=Color("#ffdfb8") if int(row[2])%2==0 else Color("#fff1e3")

func near_cell(point:Vector3,p:Vector3,limit:float,dy:float) -> bool:
	var dx:=maxf(0.,absf(p.x-point.x)-TILE*.5)
	var dz:=maxf(0.,absf(p.z-point.z)-TILE*.5)
	return absf(point.y-p.y)<dy and dx*dx+dz*dz<limit*limit

func schedule(point:Vector3) -> void:
	last=point
	aim_entrance_lights(point)
	wanted.clear()
	queue.clear()
	for key:String in live.keys():
		var node:Node3D=live[key]
		if not near_cell(point,node.position,RETAIN,10.8):
			live.erase(key)
			remove_child(node)
			node.queue_free()
	var at:=Vector2i(floori(point.x/TILE),floori(point.z/TILE))
	for x:int in range(at.x-3,at.x+4):
		for z:int in range(at.y-3,at.y+4):
			for row:Array in grid.get(Vector2i(x,z),[]):
				var p:Vector3=row[1]
				if near_cell(point,p,RADIUS,8.2):
					wanted[row[0]]=p
					if not live.has(row[0]) and not pending.has(row[0]) and not missing.has(row[0]):
						queue.append(str(row[0]))
	queue.sort_custom(func(a:String,b:String):return priority(point,wanted[a])<priority(point,wanted[b]))

func priority(point:Vector3,p:Vector3) -> float:
	var d:=p-point
	return d.x*d.x+d.z*d.z+24.*d.y*d.y

func attach(key:String,packed:PackedScene) -> void:
	if not wanted.has(key) or live.has(key):return
	if packed==null:
		missing[key]=true
		push_error("売場区画を開けません: "+key)
		return
	var node:Node3D=packed.instantiate()
	add_child(node)
	var runtime:Node=game.get_node("V30_Runtime")
	if runtime.sun_cover!=null:runtime.sun_cover.prepare(node)
	live[key]=node
	loaded_cells+=1

func update_near() -> void:
	if not is_instance_valid(game.player):return
	var point:Vector3=game.player.position
	schedule(point)
	# A fast-travel arrival or authoring capture must have the same occupied
	# room and physical footprint as a player walking in normally.
	for key:String in wanted.keys():
		if live.has(key) or not near_cell(point,wanted[key],24.,4.5):continue
		var path:=DIRECTORY+key+".scn"
		var packed:PackedScene
		if pending.erase(key):packed=ResourceLoader.load_threaded_get(path)
		else:packed=load(path)
		attach(key,packed)
	tick()

func tick() -> void:
	var start:=Time.get_ticks_usec()
	for key:String in pending.keys():
		var path:=DIRECTORY+key+".scn"
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		pending.erase(key)
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			attach(key,ResourceLoader.load_threaded_get(path))
		elif wanted.has(key):attach(key,load(path))
		if Time.get_ticks_usec()-start>2300:return
	while not queue.is_empty() and pending.size()<2 and Time.get_ticks_usec()-start<2300:
		var key:String=queue.pop_front()
		if live.has(key) or not wanted.has(key) or missing.has(key):continue
		var path:=DIRECTORY+key+".scn"
		if use_worker and ResourceLoader.load_threaded_request(path,"PackedScene")==OK:
			pending[key]=true
		else:
			attach(key,load(path))

func _process(dt:float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.player):return
	elapsed+=dt
	var p:Vector3=game.player.position
	if elapsed>.18 and last.distance_squared_to(p)>1.0:
		elapsed=0.
		if last.distance_squared_to(p)>24.*24.:update_near()
		else:schedule(p)
	if not pending.is_empty() or not queue.is_empty():tick()


func _exit_tree() -> void:
	set_process(false)
	for key:String in pending:
		var path:=DIRECTORY+key+".scn"
		var state:=ResourceLoader.load_threaded_get_status(path)
		if state in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(path)
	pending.clear()
