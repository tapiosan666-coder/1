extends RefCounted
## Detached real fixtures can be prepared while both the source wing and its
## lights remain live. Retargeting retires only resources from the old approach.
const DIRECTORY := "res://assets/v40/public/"
const Loader:=preload("res://resource_queue_v40.gd")
var staged:Dictionary={}
var pending:Dictionary={}
var warm:Dictionary={}
var destination:=Vector3.INF
var sweep_frame:=-1

func begin(point:Vector3)->void:
	if point!=destination:
		destination=point
		for node:Node in staged.values():node.free()
		staged.clear()
	if sweep_frame==Engine.get_process_frames():return
	sweep_frame=Engine.get_process_frames()
	for path:String in pending.keys():
		if pending[path]!=point and Loader.status(path)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if Loader.status(path)==ResourceLoader.THREAD_LOAD_LOADED:Loader.take(path)
			pending.erase(path)

func prepare(id:String,deadline_usec:int)->bool:
	if staged.has(id):return true
	if Time.get_ticks_usec()>=deadline_usec:return false
	var path:=DIRECTORY+id+".scn"
	if not ResourceLoader.exists(path):return true
	var packed:PackedScene
	if warm.has(path):
		packed=warm[path]
		warm.erase(path)
	elif pending.has(path):
		pending[path]=destination
		var state:=Loader.status(path)
		if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return false
		if state==ResourceLoader.THREAD_LOAD_LOADED:packed=Loader.take(path)
		pending.erase(path)
	elif not Loader.dummy:
		if pending.size()>=3:
			for other:String in pending.keys():
				var status:=Loader.status(other)
				if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
				if status==ResourceLoader.THREAD_LOAD_LOADED:
					if warm.size()>=6:warm.erase(warm.keys()[0])
					warm[other]=Loader.take(other)
				pending.erase(other)
				break
			if pending.size()>=3:return false
		if Loader.request(path,"PackedScene")==OK:
			pending[path]=destination
			return false
	if packed==null:packed=load(path) as PackedScene
	if packed!=null:staged[id]=packed.instantiate()
	return true

func loading(id:String)->bool:
	return pending.has(DIRECTORY+id+".scn")

func claim(id:String)->Node3D:
	if staged.has(id):
		var node:Node3D=staged[id]
		staged.erase(id)
		return node
	var path:=DIRECTORY+id+".scn"
	if not ResourceLoader.exists(path):return null
	var packed:PackedScene
	if pending.has(path):
		var state:=Loader.status(path)
		if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return null
		pending.erase(path)
		if state==ResourceLoader.THREAD_LOAD_LOADED:packed=Loader.take(path)
	if packed==null:packed=load(path) as PackedScene
	return packed.instantiate() if packed!=null else null

func clear()->void:
	for node:Node in staged.values():node.free()
	staged.clear()
	warm.clear()
	for path:String in pending:Loader.abandon(path)
	pending.clear()
