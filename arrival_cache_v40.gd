extends RefCounted

## Small halls enter in one native read, instead of issuing a dependency load on
## a remote renderer thread for every individual tile/shelf/texture. Records keep
## all original tile coordinates and full collision. Normal roaming uses the
## original district cells and shares cached resources from these installations.
const Queue=preload("res://resource_queue_v40.gd")
const REGISTRY:="res://source/v43_stream/arrivals.json"
var stations:Dictionary={}
var loaded:Dictionary={}
var reads:Dictionary={}
var invalid:Dictionary={}
var current:String=""
var queued_at:Dictionary={}
var verified:Dictionary={}
var last_io_ms:=0.
var backlog:Array=[]
var paths_promoted:=0

func setup()->void:
 if FileAccess.file_exists(REGISTRY):
  var source:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(REGISTRY))
  if source.get("format")==2:stations=source.stations

func request(index:int,foreground:bool)->bool:
 var key:=str(index)
 if not stations.has(key) or invalid.has(key):return false
 if foreground:current=key
 if loaded.has(key) or reads.has(key):return true
 # At most one speculative station may compete with first-use district IO.
 if not foreground and (not reads.is_empty() or loaded.size()>=2):return false
 var path:String=stations[key].path
 queued_at[key]=Time.get_ticks_msec()
 if Queue.request(path,"Resource",false)!=OK:
  invalid[key]=true
  return false
 reads[key]=path
 return true

func poll(deadline:int)->void:
 for key:String in reads.keys():
  var path:String=reads[key]
  var status:=Queue.status(path)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  reads.erase(key)
  if status!=ResourceLoader.THREAD_LOAD_LOADED:invalid[key]=true;continue
  var resource:Resource=Queue.take(path)
  if resource==null or not resource.has_meta("tiles"):invalid[key]=true;continue
  if key!=current:continue
  last_io_ms=Time.get_ticks_msec()-int(queued_at[key])
  var aliases:Dictionary=resource.get_meta("external_paths")
  loaded[key]={"tiles":resource.get_meta("tiles"),"aliases":aliases,"keys":aliases.keys(),"cursor":0}
  backlog.append(key)
  trim()
 # Register external dependencies incrementally; subsequent independent cells
 # may then reuse the already-uploaded mesh/texture by its original Godot path.
 while not backlog.is_empty() and Time.get_ticks_usec()<deadline:
  var key:String=backlog.front()
  if not loaded.has(key):backlog.pop_front();continue
  var bank:Dictionary=loaded[key]
  var keys:Array=bank.keys
  var end:=mini(int(bank.cursor)+12,keys.size())
  for i in range(bank.cursor,end):
   var path:String=keys[i]
   if not ResourceLoader.has_cached(path):
    var native:Resource=bank.aliases[path]
    native.take_over_path(path)
    paths_promoted+=1
  bank.cursor=end
  if end==keys.size():
   bank.aliases={}
   bank.keys=[]
   backlog.pop_front()

func trim()->void:
 while loaded.size()>2:
  for key:String in loaded.keys():
   if key==current:continue
   loaded.erase(key)
   break

func matches(id:String,path:String)->bool:
 if current=="" or not stations.has(current):return false
 var def:Dictionary=stations[current].tiles
 if invalid.has(current) or not def.has(id) or def[id][0]!=path:return false
 var cache_key:=current+"/"+id
 if not verified.has(cache_key):verified[cache_key]=OS.has_feature("template") or FileAccess.get_sha256(path)==def[id][1]
 return verified[cache_key]

func scene(id:String)->PackedScene:
 if loaded.has(current):return loaded[current].tiles.get(id)
 return null

func input_bytes()->int:
 var bytes:=0
 for key:String in reads:bytes+=int(stations[key].compressed_bytes)
 for key:String in loaded:bytes+=int(stations[key].compressed_bytes)
 return bytes

func release_target()->void:
 current=""
 # Attached nodes own their geometry. Drop the complete station scene set and
 # all its unused dependencies rather than retaining inactive halls in RAM.
 loaded.clear()
 backlog.clear()

func finish()->void:
 for key:String in reads:Queue.abandon(reads[key])
 reads.clear()
 loaded.clear()
 backlog.clear()
