extends SceneTree

func _initialize():
 call_deferred("run")

func run():
 var g=load("res://main.tscn").instantiate()
 root.add_child(g)
 while g.results.is_empty():await process_frame
 var module=g.get_node("V39_Retail_Services")
 var stream=g.get_node("V30_Runtime")
 stream.stream_ready=false
 var p=g.player
 p.set_physics_process(false)
 p.camera.make_current()
 var rows:Array=g.read_json("res://source/v39retail/stations.json")
 var used:Array=[]
 for site:Dictionary in rows:
  if site.kind!="floor" or used.has(site.wing):continue
  p.global_position=g.v3(site.stand)
  p.camera.look_at(g.v3(site.p)+Vector3.UP*.92)
  stream.prepare_position(p.position);module.update_near()
  await physics_frame
  var result:Dictionary=module.focused_service()
  if result.get("index",-1)!=site.index:continue
  var key:=InputEventKey.new()
  key.pressed=true;key.keycode=KEY_U
  module._unhandled_key_input(key)
  if not module.guide_panel.visible or not module.shop_location.text.contains(str(site.id)) or module.shop_heading.text.is_empty() or module.shelf.text.is_empty():quit(2);return
  module._unhandled_key_input(key)
  if module.guide_panel.visible:quit(3);return
  print("PLAYER SHOP GUIDE ",site.wing," ",site.id," ",site.title)
  used.append(site.wing)
  if used.size()==3:break
 g.queue_free();await process_frame
 quit(0 if used.size()==3 else 4)
