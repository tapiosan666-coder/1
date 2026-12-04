extends RefCounted

## Keep floor and display pages separate. Opening the station first requests
## only the nearby collision page; each required scene requests its own page.
## Promote bundled meshes and materials to their source paths so subsequent
## unbundled cells can reuse the live resources. Drop pages after handover.
const Queue=preload("res://resource_queue_v40.gd")
const REGISTRY:="res://source/v44_stream/arrivals.json"
var stations:Dictionary={}
var pages:Dictionary={}
var loaded:Dictionary={}
var reads:Dictionary={}
var invalid:Dictionary={}
var current:=""
var verified:Dictionary={}
var last_io_ms:=0.
var started:int
var backlog:Array=[]
var paths_promoted:=0
var peak_page_io_ms:=0.

func setup()->void:
 if not FileAccess.file_exists(REGISTRY):return
 var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(REGISTRY))
 if catalog.get("format")!=4:return
 stations=catalog.stations
 for station:Dictionary in stations.values():pages.merge(station.pages)

func request(index:int,foreground:bool)->bool:
 var key:=str(index)
 if not stations.has(key):return false
 if not foreground:return false
 if current!=key:release_target()
 current=key
 started=Time.get_ticks_usec()
 last_io_ms=0.
 return request_page(stations[key].first_page)

func request_page(page:String)->bool:
 if loaded.has(page) or reads.has(page):return true
 if invalid.has(page) or not pages.has(page):return false
 var path:String=pages[page].path
 if Queue.request(path,"Resource",false,ResourceLoader.CACHE_MODE_REUSE,Queue.FOREGROUND)!=OK:
  invalid[page]=true
  return false
 reads[page]=Time.get_ticks_usec()
 return true

func poll(deadline:int)->void:
 for page:String in reads.keys():
  if Time.get_ticks_usec()>=deadline:return
  var path:String=pages[page].path
  var status:=Queue.status(path)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  var began:int=reads[page]
  reads.erase(page)
  if status!=ResourceLoader.THREAD_LOAD_LOADED:
   invalid[page]=true
   continue
  var bank:Resource=Queue.take(path)
  if bank==null or not bank.has_meta("tiles"):
   invalid[page]=true
   continue
  loaded[page]=bank.get_meta("tiles")
  var aliases:Dictionary=bank.get_meta("external_paths",{})
  if not aliases.is_empty():backlog.append({"paths":aliases.keys(),"aliases":aliases,"cursor":0})
  var now:=Time.get_ticks_usec()
  peak_page_io_ms=maxf(peak_page_io_ms,(now-began)*.001)
  last_io_ms=(now-started)*.001

 while not backlog.is_empty() and Time.get_ticks_usec()<deadline:
  var job:Dictionary=backlog[0]
  while job.cursor<job.paths.size() and Time.get_ticks_usec()<deadline:
   var path:String=job.paths[job.cursor]
   if not ResourceLoader.has_cached(path):
    var resource:Resource=job.aliases[path]
    resource.take_over_path(path)
    paths_promoted+=1
   job.cursor+=1
  if job.cursor==job.paths.size():backlog.pop_front()

func matches(id:String,path:String)->bool:
 if current.is_empty() or not stations[current].tiles.has(id):return false
 var row:Array=stations[current].tiles[id]
 if row[0]!=path or invalid.has(row[2]):return false
 var key:=current+"/"+id
 if not verified.has(key):verified[key]=OS.has_feature("template") or FileAccess.get_sha256(path)==row[1]
 return verified[key]

func scene(id:String)->PackedScene:
 var page:String=stations[current].tiles[id][2]
 if loaded.has(page):return loaded[page].get(id)
 request_page(page)
 return null

func input_bytes()->int:
 var total:=0
 for k:String in loaded:total+=int(pages[k].bytes)
 for k:String in reads:total+=int(pages[k].bytes)
 return total

func release_target()->void:
 for page:String in reads:Queue.abandon(pages[page].path)
 reads.clear()
 loaded.clear()
 backlog.clear()
 current=""

func finish()->void:release_target()
