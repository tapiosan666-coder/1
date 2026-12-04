extends SceneTree
func _initialize()->void:call_deferred("bake")
func bake()->void:
 var game=load("res://main.tscn").instantiate()
 var stream=load("res://world_stream_v30.gd").new()
 game.runtime_catalogs_v36=game.read_json("res://assets/v36/catalog-index.json")
 stream.definitions=game.read_json("res://assets/v30/world/index.json").zones
 stream.prepare_source_routes(game)
 for row:Dictionary in stream.definitions:
  var path:String=stream.scene_path(row)
  if not ResourceLoader.exists(path):
   push_error("Missing final geometry for "+str(row.id));quit(2);return
 var f:=FileAccess.open_compressed("res://assets/v43/stream/world-routes.dat",FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
 f.store_var({"format":1,"paths":stream.staged_paths,"safe":stream.safe_cells,"namespace":stream.cleaned_namespace,"signature":stream.prepared_signature})
 f.close()
 print("COMPILED_WORLD_ROUTES ",stream.staged_paths.size()," safe ",stream.safe_cells.size())
 game.free();stream.free();quit()
