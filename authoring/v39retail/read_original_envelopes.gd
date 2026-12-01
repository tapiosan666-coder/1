extends SceneTree
func _initialize():
 var caps:Dictionary = {}
 var dir := "res://assets/v36/studios/"
 var structural:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://source/v36/studio-solids.json"))
 for key:String in structural:
  if not (key.contains("-arrival-") or key.contains("-gallery-")):continue
  var m := load(dir+key+".res") as Mesh
  var b := m.get_aabb()
  caps[key] = [[b.position.x,b.position.y,b.position.z],[b.end.x,b.end.y,b.end.z]]
 var out := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
 out.store_string(JSON.stringify(caps))
 print("Approved host extents ",caps.size())
 quit()
