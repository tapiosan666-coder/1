extends "res://authoring/v40retail/bake.gd"
func generate()->void:
 var census_path:=""
 for argument:String in OS.get_cmdline_user_args():
  if argument.begins_with("--census="):census_path=argument.trim_prefix("--census=")
 if census_path.is_empty() or RenderingServer.get_video_adapter_name().is_empty():quit(2);return
 var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(census_path))
 var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY+"manifest.json"))
 var problems:Array=[]
 var total:=0
 var counts:={"bodies":0,"instances":0,"labels":0,"batches":0}
 for id:String in manifest.stores:
  for i in int(manifest.stores[id].parts):
   var path:=DIRECTORY+id+"-%02d.scn"%i
   var native:PackedScene=load(path)
   if native==null:
    problems.append(path)
    continue
   var node:=native.instantiate()
   var match_data:=fingerprint(node)
   var reference:Dictionary=expected.stores[id][i]
   var matches:bool=str(match_data.hash)==str(reference.hash)
   for key:String in counts:matches=matches and int(match_data[key])==int(reference[key])
   if not matches:
    problems.append(path)
    if problems.size()<4:print("FINGERPRINT ",id," ",i," ",match_data," expected ",reference)
   for key:String in counts:counts[key]+=int(match_data[key])
   total+=1
   node.free()
 print("NATIVE_STORE_ROUNDTRIP ",manifest.stores.size()," ",total," ",counts," problems=",problems)
 quit(1 if not problems.is_empty() else 0)
