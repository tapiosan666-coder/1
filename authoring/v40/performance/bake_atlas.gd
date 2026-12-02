extends SceneTree
const Cache=preload("res://atlas_cache_v40.gd")
const Foot=preload("res://shop_journal_v37.gd")
const Map=preload("res://map_v7.gd")
func _initialize()->void:
 call_deferred("bake")
func store(name_:String,data:Dictionary)->void:
 var f:=FileAccess.open_compressed(Cache.BASE+name_+".dat",FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
 f.store_var(data);f.close()
func bake()->void:
 var inputs:Dictionary
 for file:String in ["assets/v30/world/context.json","es_mechanical_mesh_v34.gd","source/v37/departments.json","map_v7.gd","assets/v41/roof-rest/mounts.json","source/v32/map-data.json","shop_journal_v37.gd","assets/NotoSansCJKjp-Regular.otf","authoring/v40/performance/bake_atlas.gd"]:
  inputs["res://"+file]=FileAccess.get_sha256("res://"+file)
 if FileAccess.file_exists(Cache.BASE+"index.json") and not OS.get_cmdline_user_args().has("--force-bake"):
  var old=JSON.parse_string(FileAccess.get_file_as_string(Cache.BASE+"index.json"))
  if old.get("inputs",{})==inputs and old.get("files",{}).size()==33:
   var intact:=true
   for path:String in old.files:
    intact=intact and FileAccess.file_exists(Cache.BASE+path) and FileAccess.get_sha256(Cache.BASE+path)==old.files[path]
   if intact:print("ATLAS40 up to date");quit();return
 var map:=Map.new();map.font=load("res://assets/NotoSansCJKjp-Regular.otf")
 var floors:Array=JSON.parse_string(FileAccess.get_file_as_string("res://source/v32/map-data.json"))
 var world:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/v30/world/context.json"))
 floors=Map.with_escalator_landings(floors,world.manifest.escalators)
 for floor_:Dictionary in floors:
  map.wing=floor_.wing;map.floor_label=floor_.label;map.selected=floor_
  var bb:Array=floor_.bounds
  map.scale_m=minf(map.map_rect.size.x/(float(bb[2])-bb[0]+24.),map.map_rect.size.y/(float(bb[3])-bb[1]+24.))
  map.offset=map.map_rect.get_center()-Vector2((bb[0]+bb[2])*.5,(bb[1]+bb[3])*.5)*map.scale_m
  map.bake_selected_floor()
  var data:Dictionary=map.geometry_cache[map.wing+":"+map.floor_label]
  data["scale"]=map.scale_m;data["offset"]=map.offset
  store(map.wing+"-"+map.floor_label,data)
  var readback:=Cache.read(map.wing+"-"+map.floor_label)
  if readback!=data:push_error("Floor differs on readback: "+map.wing+map.floor_label);quit(2);return
 var j:=Foot.new()
 j.build_departments(JSON.parse_string(FileAccess.get_file_as_string("res://source/v37/departments.json")))
 var spatial:={"shops":j.shops,"totals":j.totals,"grid":j.grid,"parts":j.parts}
 store("journal",spatial)
 if Cache.read("journal")!=spatial or j.shops.size()!=480:push_error("Shop index verification failed");quit(2);return
 var files:Dictionary
 for entry:String in DirAccess.get_files_at(Cache.BASE):
  if entry.ends_with(".dat"):files[entry]=FileAccess.get_sha256(Cache.BASE+entry)
 var f:=FileAccess.open(Cache.BASE+"index.json",FileAccess.WRITE);f.store_string(JSON.stringify({"inputs":inputs,"files":files}," "));f.close()
 print("ATLAS40 verified ",floors.size()," matching floor shape/label caches; ",j.shops.size()," shop records, ",j.parts.size()," exact polygons, ",j.grid.size()," cells")
 map.free();quit()
