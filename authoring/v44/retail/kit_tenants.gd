extends SceneTree
func _initialize():
 var scratch:=OS.get_cmdline_user_args()[0]
 var dir:="res://assets/v40retail/sales/"
 var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(dir+"manifest.json"))
 var target:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(scratch.path_join("stock-build.json")))
 var result:Dictionary={}
 for k:String in catalog.stores:
  var found:Dictionary={}
  for j in int(catalog.stores[k].parts):
   for dep in ResourceLoader.get_dependencies(dir+k+"-%02d.scn"%j):
    var p:=dep.split("::")[-1].get_file().get_basename()
    if target.has(p):found[p]=true
  if not found.is_empty():result[k]=found.keys()
 var f:=FileAccess.open(scratch.path_join("kit-shops.json"),FileAccess.WRITE);f.store_string(JSON.stringify(result));f.close();print("Native kit tenants: ",result.size());quit()
