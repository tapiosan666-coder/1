extends SceneTree

func _initialize() -> void:call_deferred("run")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var root_scene:Node3D=load("res://main.tscn").instantiate()
	root.add_child(root_scene)
	while root_scene.results.is_empty():await process_frame
	var journal:RefCounted=root_scene.mall_presentation.journal
	var probes:Array=root_scene.read_json(args[0])
	var wrong:Array=[]
	var seen:Dictionary={}
	var point:=Vector3.ZERO
	for row:Array in probes:
		point=root_scene.v3(row[1])
		var hit:String=journal.store_at(point)
		if hit!=row[0]:wrong.append([row[0],hit])
		seen[row[0]]=true
	var last_id:String=probes.back()[0]
	journal.sample(Vector3(2000,20,2000),1.)
	journal.sample(point,0.)
	journal.sample(point,.5)
	var premature:bool=journal.current_id==last_id
	journal.sample(point,.5)
	var actual:bool=journal.current_id==last_id and journal.visits.has(last_id)
	var copy=load("res://shop_journal_v37.gd").new()
	copy.setup(root_scene)
	var data:={"sampled_shop_ids":seen.size(),"sales_polygon_components":probes.size(),"wrong_store":wrong,"credited_too_soon":premature,"visit_recorded":actual,"restored":copy.visits.has(last_id),"outside_id":journal.store_at(Vector3(2000,20,2000))}
	var f:=FileAccess.open(args[1],FileAccess.WRITE)
	f.store_string(JSON.stringify(data," "))
	f.close()
	print("V37_EXPLORATION ",JSON.stringify(data))
	root_scene.queue_free()
	await process_frame
	quit(0 if wrong.is_empty() and not premature and actual and copy.visits.has(last_id) else 1)
