extends RefCounted
## Records shops only after the player remains inside their sales polygon.
## This belongs to the standalone mall and has a separate user-data filename.
const CELL:=32.
const SAVE_PATH:="user://mall-exploration-v37.cfg"
var shops:Dictionary={}
var grid:Dictionary={}
var parts:Array=[]
var visits:Dictionary={}
var totals:Dictionary={}
var wing_visits:Dictionary={}
var current_id:=""
var candidate:=""
var dwell:=0.
var current_caption:=""

func setup(game:Node3D) -> void:
	var baked:Dictionary={}
	var cache=preload("res://atlas_cache_v40.gd")
	if cache.matches("res://source/v37/departments.json") and cache.matches("res://shop_journal_v37.gd"):
		baked=cache.read("journal")
	if baked.is_empty():build_departments(game.read_json("res://source/v37/departments.json"))
	else:
		shops=baked.shops;totals=baked.totals;grid=baked.grid;parts=baked.parts
	var cfg:=ConfigFile.new()
	var path:=SAVE_PATH
	if not FileAccess.file_exists(path):
		path=previous_settings_file("mall-exploration-v37.cfg")
	if cfg.load(path)==OK:
		for id in cfg.get_value("walk","visits",[]):
			if shops.has(id) and not visits.has(id):register(id)

func build_departments(departments:Array)->void:
	for row:Dictionary in departments:
		var record:Dictionary={"id":row.id,"name":row.brand,"sector":row.sector,"wing":row.wing,"y":row.y}
		shops[row.id]=record
		totals[row.wing]=int(totals.get(row.wing,0))+1
		for polygon:Array in row.plots:
			var rings:Array[PackedVector2Array]=[]
			for outline:Array in polygon:
				var ring:=PackedVector2Array()
				for pair:Array in outline:ring.append(Vector2(pair[0],pair[1]))
				rings.append(ring)
			if rings.is_empty():continue
			var bounds:=Rect2(rings[0][0],Vector2.ZERO)
			for p:Vector2 in rings[0]:bounds=bounds.expand(p)
			var part:=record.merged({"bounds":bounds,"rings":rings})
			var index:=parts.size()
			parts.append(part)
			for x in range(floori(bounds.position.x/CELL),floori(bounds.end.x/CELL)+1):
				for z in range(floori(bounds.position.y/CELL),floori(bounds.end.y/CELL)+1):
					var key:=Vector2i(x,z)
					if not grid.has(key):grid[key]=[]
					grid[key].append(index)

func register(id:String) -> void:
	visits[id]=true
	var wing:String=shops[id].wing
	wing_visits[wing]=int(wing_visits.get(wing,0))+1

func store_at(world:Vector3) -> String:
	var p:=Vector2(world.x,world.z)
	for idx:int in grid.get(Vector2i(floori(p.x/CELL),floori(p.y/CELL)),[]):
		var row:Dictionary=parts[idx]
		if absf(world.y-float(row.y))>1.3 or not row.bounds.has_point(p):continue
		var rings:Array=row.rings
		if not Geometry2D.is_point_in_polygon(p,rings[0]):continue
		var in_hole:=false
		for i in range(1,rings.size()):
			if Geometry2D.is_point_in_polygon(p,rings[i]):in_hole=true;break
		if not in_hole:return row.id
	return ""

func sample(world:Vector3,seconds:float) -> bool:
	var hit:=store_at(world)
	if hit!=candidate:
		candidate=hit
		dwell=0.
		current_caption=""
		current_id=""
		return false
	dwell+=seconds
	if candidate=="" or dwell<.9:return false
	current_id=candidate
	var row:Dictionary=shops[current_id]
	current_caption=str(row.name)+"　·　"+str(row.sector)
	if visits.has(current_id):return false
	register(current_id)
	var cfg:=ConfigFile.new()
	cfg.set_value("walk","visits",PackedStringArray(visits.keys()))
	if cfg.save(SAVE_PATH)!=OK:push_warning("探訪記録を保存できませんでした。")
	return true

func previous_settings_file(filename:String)->String:
	for version:String in ["v38","v37"]:
		var previous_file:=OS.get_user_data_dir().get_base_dir().path_join("FIND YOURSELF - "+version).path_join(filename)
		if FileAccess.file_exists(previous_file):return previous_file
	return "user://"+filename
