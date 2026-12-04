extends "res://authoring/v40/stream/bake_arrivals.gd"

## Never require the first shop's meshes/textures to read an entrance floor.
## A page contains cells of the same use. Bundled native meshes and materials
## carry their external paths for sharing with normal walking cells.
const TARGET := "res://assets/v44/stream/arrivals/"
const REGISTRY := "res://source/v44_stream/arrivals.json"

func run()->void:
 var game=load("res://main.tscn").instantiate()
 var stream=load("res://world_stream_v30.gd").new()
 game.runtime_catalogs_v36=game.read_json("res://assets/v36/catalog-index.json")
 stream.definitions=json("res://assets/v30/world/index.json").zones
 stream.prepare_source_routes(game)
 stream.build_tile_index()
 if FileAccess.file_exists("res://assets/v44/resort/shell-index.json"):
  stream.final_cells=json("res://assets/v44/resort/shell-index.json")
 var cameras:Array=json("res://source/cameras-v8.json")
 var index:Dictionary={}
 for wing in 3:
  var shot:Dictionary=cameras[wing*2]
  var eye:Vector3=game.v3(shot.get("walk_eye",shot.eye))
  var foot:=eye-Vector3.UP*1.65
  var direction:Vector3=game.v3(shot.look)-eye
  direction.y=0.
  var needed:Array=stream.arrival_zones(foot,direction.normalized(),stream.needed_zones(foot))
  var records:Dictionary={}
  var groups:Dictionary={}
  var pages:Dictionary={}
  for d:Dictionary in needed:
   var tier:String=d.tier
   if not groups.has(tier):groups[tier]=[]
   groups[tier].append(d)
  for tier:String in groups:
   var tiles:Array=groups[tier]
   var cap:=12 if tier=="shell" else 8
   for first in range(0,tiles.size(),cap):
    var page:="%d-%s-%d"%[wing,tier,first/cap]
    var scenes:Dictionary={}
    aliases.clear();pins.clear();clones.clear()
    for d:Dictionary in tiles.slice(first,first+cap):
     var original:String=stream.scene_path(d)
     scenes[d.id]=repack(load(original))
     records[d.id]=[original,FileAccess.get_sha256(original),page]
    var bank:=Resource.new()
    bank.set_meta("tiles",scenes)
    bank.set_meta("external_paths",aliases.duplicate())
    var dest:=TARGET+page+".res"
    if ResourceSaver.save(bank,dest,ResourceSaver.FLAG_COMPRESS)!=OK:
     push_error("Failed to save "+dest);quit(2);return
    var fin:=FileAccess.open(dest,FileAccess.READ)
    pages[page]={"path":dest,"bytes":fin.get_length()}
  index[str(wing)]={"pages":pages,"tiles":records,"first_page":records[needed[0].id][2]}
  print("Arrival ",wing," tiles ",records.size()," pages ",pages.size())
 var out:=FileAccess.open(REGISTRY,FileAccess.WRITE)
 out.store_string(JSON.stringify({"format":4,"stations":index}));out.close()
 game.free();stream.free();quit()
