extends RefCounted
## Alternate snapshots. A crash during an update leaves the other complete generation readable.
var directory: String
var generation:=0
var damaged:=false
func _init(path:String="user://identity-v39")->void:directory=path
func latest()->Dictionary:
 var best:Dictionary={};generation=0;damaged=false
 for name:String in ["a.json","b.json"]:
  var path=directory.path_join(name)
  if not FileAccess.file_exists(path):continue
  var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
  if not data is Dictionary or not data.get("body") is String or str(data.get("checksum",""))!=data.body.sha256_text():
   damaged=true;continue
  var state:Variant=JSON.parse_string(data.body)
  if not state is Dictionary or state.get("schema",0)!=1 or state.get("true_id",-1)<0 or state.true_id>=5000 or state.get("population",0)!=5000:
   damaged=true;continue
  var seq:=int(data.get("generation",-1))
  if seq>generation:generation=seq;best=state
 return best
func write(state:Dictionary)->bool:
 var dir:=ProjectSettings.globalize_path(directory)
 if DirAccess.make_dir_recursive_absolute(dir)!=OK:return false
 var next:=generation+1
 var path:=dir.path_join("a.json" if next%2==1 else "b.json")
 var tmp:=path+".writing"
 var body:=JSON.stringify(state)
 var file:=FileAccess.open(tmp,FileAccess.WRITE)
 if file==null:return false
 file.store_string(JSON.stringify({"generation":next,"checksum":body.sha256_text(),"body":body}))
 file.flush();var err:=file.get_error();file.close()
 if err!=OK:return false
 # Windows cannot atomically replace an existing destination with DirAccess.rename.
 if FileAccess.file_exists(path) and DirAccess.remove_absolute(path)!=OK:return false
 if DirAccess.rename_absolute(tmp,path)!=OK:return false
 generation=next;damaged=false;return true
