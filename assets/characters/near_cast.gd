extends Node3D
## GPU crowds keep their authoritative lanes. Borrow a skinned actor only when its
## resource is ready and return it when its ID leaves the local set.
const Cast=preload("res://assets/characters/performer.gd")
const Stream=preload("res://resource_queue_v40.gd")
var live:Dictionary={}
var idle:Dictionary={}
var scenes:Dictionary={}
var waiting:Dictionary={}
var touched:Dictionary={}
var limit:=6
var spawned_frame:=-1
func begin()->void:
	touched.clear()
	for cut:String in waiting.keys():
		var path:=Cast.scene_path(cut)
		match Stream.status(path):
			ResourceLoader.THREAD_LOAD_LOADED:
				scenes[cut]=Stream.take(path)
				waiting.erase(cut)
			ResourceLoader.THREAD_LOAD_FAILED:
				Stream.abandon(path)
				waiting.erase(cut)
func borrow(id:Variant,cut:String,distance_squared:float)->Cast:
	if Cast.use_original():return null
	if distance_squared>(196. if live.has(id) else 132.):return null
	if live.has(id):
		touched[id]=true
		return live[id]
	if live.size()>=limit:return null
	if not scenes.has(cut):
		if not waiting.has(cut) and Stream.request(Cast.scene_path(cut),"PackedScene")==OK:waiting[cut]=true
		return null
	var actor:Cast
	if idle.has(cut) and not idle[cut].is_empty():
		actor=idle[cut].pop_back()
	elif spawned_frame!=Engine.get_process_frames():
		spawned_frame=Engine.get_process_frames()
		actor=Cast.new()
		actor.fit(scenes[cut],cut,hash(id))
		add_child(actor)
	else:return null
	actor.have_feet=false
	actor.phase_offset=float(absi(hash(id))%997)/997.
	actor.show()
	live[id]=actor
	touched[id]=true
	return actor
func finish()->void:
	for id:Variant in live.keys():
		if touched.has(id):continue
		var actor:Cast=live[id]
		actor.hide()
		if not idle.has(actor.style):idle[actor.style]=[]
		# Retain one warm skeleton for each cut; geometry and clips remain shared.
		if idle[actor.style].is_empty():idle[actor.style].append(actor)
		else:actor.queue_free()
		live.erase(id)
func clear_cast()->void:
	touched.clear()
	finish()
func _exit_tree()->void:
	for cut:String in waiting:Stream.abandon(Cast.scene_path(cut))
