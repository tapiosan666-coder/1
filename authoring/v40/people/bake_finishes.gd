extends SceneTree
## Serialise the original rendering resources, including texture links, uniforms and outline passes.
## This lets the graphical threaded loader prepare near-character materials alongside its scene.
func _initialize()->void:call_deferred("run")
func run()->void:
 var path:String=OS.get_cmdline_user_args()[0]
 var done:Dictionary={}
 var rows:Array=JSON.parse_string(FileAccess.get_file_as_string("res://source/v19/shoppers.json")).people
 for d:Dictionary in rows:
  var costume:String="reference" if d.get("female_reference",false) else load("res://shopper_wardrobe_v39.gd").studio_cut(d.id)
  if costume.is_empty() or done.has(costume):continue
  var actor=load("res://shopper_actor_v20.gd").new()
  root.add_child(actor);actor.setup(null,d)
  var material_map:Dictionary={}
  for n:MeshInstance3D in actor.visual.find_children("*","MeshInstance3D",true,false):
   for i in n.mesh.get_surface_count():
    var finish:=n.get_surface_override_material(i)
    if finish!=null:material_map[str(n.name)+"/"+str(i)]=finish
  var lib:=Resource.new()
  lib.set_meta("materials",material_map)
  var code:=ResourceSaver.save(lib,path+"/finish-"+costume+".res",ResourceSaver.FLAG_COMPRESS)
  print(costume," ",material_map.size()," ",code)
  done[costume]=true;actor.free()
 quit()
