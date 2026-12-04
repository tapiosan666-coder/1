extends RefCounted
## Main-thread admission shared by all mall streams. A path has one native request and
## one interest per consumer. Child resources are loaded without spawning extra subtasks.
const FOREGROUND := 1
const NORMAL := 0
const SPECULATIVE := -1
const WAITING := -1
const READING := -2

class Ticket:
	var hint:String
	var cache:ResourceLoader.CacheMode
	var consumers:=1
	var rank:int
	var serial:int
	var state:=WAITING
	var value:Resource

static var dummy:=DisplayServer.get_name()=="headless" and RenderingServer.get_video_adapter_name().is_empty()
static var entries:Dictionary={}
static var waiting:Array[String]=[]
static var active:Array[String]=[]
# Old consumers already finish on FAILED without taking a Resource. A failure
# therefore has no strong references and the next explicit request may retry.
static var failures:Dictionary={}
static var limit:=-1
static var closing:=false
static var sequence:=0
static var issued:=0
static var serial_reads:=0
static var peak_serial_usec:=0
static var peak_serial_path:=""
static var peak_native:=0
static var sync_fallback_frame:=-1

static func native_capacity(pool:int,adapter:String)->int:
	if pool<=1:return 0
	var device:=adapter.to_lower()
	if pool<=6 or "llvmpipe" in device or "lavapipe" in device or "swiftshader" in device or "software" in device or "basic render" in device:return 1
	return mini(3,mini(pool-3,pool/4))

static func ensure_limit()->void:
	if limit>=0:return
	# Godot 4.6.3 dummy material storage may return an uninitialized RID
	# when a newly read material is instantiated on another thread. The
	# renderless simulation has no render worker: admit one native read
	# per frame on its owning thread. Vulkan and OpenGL keep threaded I/O.
	if dummy:
		limit=0
		return
	var processors:=maxi(1,OS.get_processor_count())
	var setting:=int(ProjectSettings.get_setting("threading/worker_pool/max_threads",-1))
	var pool:=mini(processors,setting) if setting>0 else processors
	limit=native_capacity(pool,RenderingServer.get_video_adapter_name())

static func request(path:String,hint:String="",_subthreads:bool=false,cache:ResourceLoader.CacheMode=ResourceLoader.CACHE_MODE_REUSE,priority:int=NORMAL)->Error:
	if closing:return ERR_UNAVAILABLE
	if path.is_empty():return ERR_INVALID_PARAMETER
	if entries.has(path):
		var existing:Ticket=entries[path]
		existing.consumers+=1
		existing.rank=maxi(existing.rank,clampi(priority,SPECULATIVE,FOREGROUND))
		return OK
	var item:=Ticket.new()
	item.hint=hint
	item.cache=cache
	item.rank=clampi(priority,SPECULATIVE,FOREGROUND)
	item.serial=sequence
	sequence+=1
	failures.erase(path)
	if cache==ResourceLoader.CACHE_MODE_REUSE and ResourceLoader.has_cached(path):
		item.value=ResourceLoader.get_cached_ref(path)
		if item.value!=null:
			item.state=ResourceLoader.THREAD_LOAD_LOADED
			entries[path]=item
			return OK
	entries[path]=item
	waiting.append(path)
	# Actual admission happens on poll/frame. Other demand in this same frame
	# can outrank speculative warming before either consumes a worker.
	return OK

static func prioritize(path:String)->void:
	if entries.has(path):entries[path].rank=FOREGROUND

static func next_waiting()->String:
	var best:=0
	var earliest:=9223372036854775807
	for i in waiting.size():
		var item:Ticket=entries[waiting[i]]
		# Priority can jump four requests per band; a continuous stream of
		# newly urgent tickets still cannot indefinitely bypass old work.
		var order:=item.serial-4*item.rank
		if order<earliest:
			earliest=order
			best=i
	return waiting.pop_at(best)

static func finish(path:String,value:Resource)->void:
	var item:Ticket=entries[path]
	if value==null:
		failures[path]=true
		entries.erase(path)
	elif item.consumers==0:
		entries.erase(path)
	else:
		item.state=ResourceLoader.THREAD_LOAD_LOADED
		item.value=value

static func collect_completed()->void:
	for i in range(active.size()-1,-1,-1):
		var path:=active[i]
		var native_state:=ResourceLoader.load_threaded_get_status(path)
		if native_state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		active.remove_at(i)
		# Godot requires the one matching get even for a completed failed load.
		# INVALID has no native handle; never get an in-progress request here.
		var resource:Resource
		if native_state==ResourceLoader.THREAD_LOAD_LOADED or native_state==ResourceLoader.THREAD_LOAD_FAILED:
			resource=ResourceLoader.load_threaded_get(path)
		finish(path,resource)

static func pump()->void:
	if closing:return
	if not active.is_empty():collect_completed()
	if waiting.is_empty():return
	ensure_limit()
	# A sole worker must remain available to the renderer. Service one sync
	# read per frame on this exceptional configuration rather than deadlock.
	if limit==0:
		var frame:=Engine.get_process_frames()
		if frame==sync_fallback_frame:return
		sync_fallback_frame=frame
		var path:=next_waiting()
		var item:Ticket=entries[path]
		var started:=Time.get_ticks_usec()
		var resource:=ResourceLoader.load(path,item.hint,item.cache)
		finish(path,resource)
		serial_reads+=1
		var elapsed:=Time.get_ticks_usec()-started
		if elapsed>peak_serial_usec:
			peak_serial_usec=elapsed
			peak_serial_path=path
		return
	while active.size()<limit and not waiting.is_empty():
		var path:=next_waiting()
		var item:Ticket=entries[path]
		var err:=ResourceLoader.load_threaded_request(path,item.hint,false,item.cache)
		if err==OK:
			item.state=READING
			active.append(path)
			issued+=1
			peak_native=maxi(peak_native,active.size())
		else:
			finish(path,null)

static func status(path:String)->ResourceLoader.ThreadLoadStatus:
	if not entries.has(path):
		return ResourceLoader.THREAD_LOAD_FAILED if failures.has(path) else ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	if entries[path].state!=ResourceLoader.THREAD_LOAD_LOADED:pump()
	if not entries.has(path):
		return ResourceLoader.THREAD_LOAD_FAILED if failures.has(path) else ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	if entries[path].state==ResourceLoader.THREAD_LOAD_LOADED:return ResourceLoader.THREAD_LOAD_LOADED
	return ResourceLoader.THREAD_LOAD_IN_PROGRESS

static func take(path:String)->Resource:
	if status(path)!=ResourceLoader.THREAD_LOAD_LOADED:return null
	var item:Ticket=entries[path]
	var result:=item.value
	item.consumers-=1
	if item.consumers==0:entries.erase(path)
	return result

static func take_forced(path:String)->Resource:
	# Only explicit blocking authoring/capture warps call this. Do not spin on
	# render-thread work or turn a queue entry into a second native request.
	if not entries.has(path):return null
	var item:Ticket=entries[path]
	if item.state==ResourceLoader.THREAD_LOAD_LOADED:return take(path)
	var result:=ResourceLoader.load(path,item.hint,item.cache)
	if item.state==WAITING:
		waiting.erase(path)
		finish(path,result)
		if result!=null:return take(path)
	else:
		collect_completed()
		if entries.has(path) and item.state==ResourceLoader.THREAD_LOAD_LOADED:return take(path)
		abandon(path)
	return result

static func abandon(path:String)->void:
	if not entries.has(path):return
	var item:Ticket=entries[path]
	if item.consumers<=0:return
	item.consumers-=1
	if item.consumers!=0:return
	if item.state==WAITING:waiting.erase(path)
	if item.state!=READING:entries.erase(path)
	# A running native load cannot be canceled. The reaper consumes it only
	# after completion. Another same-path consumer may rejoin it beforehand.

static func drain_abandoned(maximum:int=3)->void:
	if maximum>=10000:
		# SceneTree teardown: never start queued work while owners are exiting.
		collect_completed()
	else:pump()

static func shutdown()->void:
	closing=true
	waiting.clear()
	# Only the final autoload calls this, after scene consumers left the tree.
	# The main-thread synchronous loader can service renderer jobs while joining
	# an already-issued dependency. Never launch another queued worker on exit.
	for path:String in active:
		if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var item:Ticket=entries[path]
			ResourceLoader.load(path,item.hint,item.cache)
	collect_completed()
	for path:String in entries.keys():
		if not active.has(path):entries.erase(path)
	failures.clear()

static func metrics()->Dictionary:
	return {"waiting":waiting.size(),"native":active.size(),"entries":entries.size(),"peak_native":peak_native,"issued":issued,"serial_native_reads":serial_reads,"peak_serial_read_usec":peak_serial_usec,"peak_serial_path":peak_serial_path,"capacity":limit}
