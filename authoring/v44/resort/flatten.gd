extends SceneTree
## Save explicit new scenes beside the source. Staged variants are retained for comparison.
static func flatten(index:Dictionary)->Dictionary:
 var result:Dictionary={}
 for id:String in index:
  var src:String=index[id]
  if src.ends_with(".scn"):result[id]=src;continue
  var cell:Node=load(src).instantiate()
  var fresh:=cell.duplicate(7)
  fresh.scene_file_path=""
  var descendants:=fresh.find_children("*","",true,false)
  for n:Node in descendants:n.scene_file_path="";n.owner=fresh
  var pack:=PackedScene.new()
  assert(pack.pack(fresh)==OK and pack.get_state().get_node_count()==descendants.size()+1)
  var fname:=src.get_basename()+".scn"
  assert(ResourceSaver.save(pack,fname,ResourceSaver.FLAG_COMPRESS)==OK)
  result[id]=fname;fresh.free();cell.free()
 return result
func _initialize():
 var path:="res://assets/v44/resort/shell-index.json"
 var index:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
 var next:=flatten(index);var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(next));file.close()
 print("Explicit native scene hierarchy ",next.size());quit()
