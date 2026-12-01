extends RefCounted
## Dummy rendering has no thread-safe texture storage. Physics-only runs use
## the actual packed scenes and meshes, with their imports on the main thread.
## Software Vulkan and hardware rendering continue using Godot's work queue.
static var dummy:=DisplayServer.get_name()=="headless" and RenderingServer.get_video_adapter_name().is_empty()
static var immediate:Dictionary={}

static func request(path:String,hint:String="",subthreads:bool=false,cache:ResourceLoader.CacheMode=ResourceLoader.CACHE_MODE_REUSE)->Error:
	if not dummy:return ResourceLoader.load_threaded_request(path,hint,subthreads,cache)
	if immediate.has(path):
		immediate[path].users+=1
		return OK
	var resource:=ResourceLoader.load(path,hint,cache)
	if resource==null:return ERR_CANT_OPEN
	immediate[path]={"resource":resource,"users":1}
	return OK

static func status(path:String)->ResourceLoader.ThreadLoadStatus:
	if not dummy:return ResourceLoader.load_threaded_get_status(path)
	return ResourceLoader.THREAD_LOAD_LOADED if immediate.has(path) else ResourceLoader.THREAD_LOAD_INVALID_RESOURCE

static func take(path:String)->Resource:
	if not dummy:return ResourceLoader.load_threaded_get(path)
	if not immediate.has(path):return null
	var entry:Dictionary=immediate[path]
	var resource:Resource=entry.resource
	entry.users-=1
	if entry.users<=0:immediate.erase(path)
	return resource

# ResourceLoader cannot cancel its worker. Release its request count on a later main-thread
# frame even if the district/owner that submitted it has been removed from the scene.
static var abandoned:Dictionary={}
static func abandon(path:String)->void:
	var state:=status(path)
	if state==ResourceLoader.THREAD_LOAD_LOADED:
		take(path)
	elif state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		abandoned[path]=int(abandoned.get(path,0))+1

static func drain_abandoned(maximum:int=3)->void:
	if abandoned.is_empty():return
	var released:=0
	for path:String in abandoned.keys():
		var state:=status(path)
		if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		if state==ResourceLoader.THREAD_LOAD_LOADED:
			take(path)
			abandoned[path]-=1
			if abandoned[path]<=0:abandoned.erase(path)
		else:abandoned.erase(path)
		released+=1
		if released>=maximum:return
