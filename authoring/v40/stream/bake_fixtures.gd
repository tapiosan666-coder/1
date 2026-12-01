extends SceneTree
class BakeHost extends Node3D:
 var mats:Dictionary
 func read_json(path:String):
  return JSON.parse_string(FileAccess.get_file_as_string(path))
 func v3(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func own(parent:Node,owner:Node):
 for c in parent.get_children():
  c.owner=owner
  own(c,owner)
func bake_scene(source:Node,out:String):
 var n=Node3D.new()
 n.name=source.name
 for child in source.get_children():
  var part=child.duplicate()
  part.name=child.name
  n.add_child(part)
 own(n,n)
 var scene:=PackedScene.new()
 var err:=scene.pack(n)
 if err==OK:err=ResourceSaver.save(scene,out,ResourceSaver.FLAG_COMPRESS)
 print("BAKED ",out," ",err," children ",n.get_child_count())
 n.free()
 assert(err==OK)
func _initialize():call_deferred("run")
func run():
 var host=BakeHost.new()
 root.add_child(host)
 host.mats=load("res://assets/v36/runtime-palette.tres").get_meta("materials")
 var arch=load("res://architecture_v32.gd").new()
 host.add_child(arch);arch.setup(host)
 arch.floor_mesh.name="FinishedCentralFloor"
 bake_scene(arch,"res://assets/v40/stream/b_core.scn")
 var r=Resource.new()
 r.set_meta("planes",arch.planes)
 r.set_meta("data",{"replacement_masks":arch.data.replacement_masks,"support_protection_boxes":arch.data.support_protection_boxes})
 r.set_meta("finish_offset",arch.finish_offset)
 assert(ResourceSaver.save(r,"res://assets/v40/stream/b_core_rules.res",ResourceSaver.FLAG_COMPRESS)==OK)
 var sales=load("res://sales_v39.gd").new()
 sales.name="V31_Sales";host.add_child(sales)
 var ext=load("res://exterior_v32.gd").new()
 host.add_child(ext);ext.setup(host)
 bake_scene(ext,"res://assets/v40/stream/c_canopies.scn")
 var info=FileAccess.open("res://source/v40_stream/canopies.json",FileAccess.WRITE)
 info.store_string(JSON.stringify(ext.report))
 info.close()
 quit()
