extends SceneTree
const PATH:="res://assets/v38/districts/1F_4_1.scn"
func _initialize():
 var original:=load(PATH) as PackedScene
 var district:=original.instantiate() as Node3D
 var at:=Vector3(144.4581,.634,39.2920)
 if district.has_node("OvelisRoastLibrary"):
  var work:MeshInstance3D=district.get_node("OvelisRoastLibrary")
  if district.transform*work.position!=at:print(work.position)
  print("Ovelis existing branch verified")
  district.free();quit();return
 var changed:=0
 for drawing:MultiMeshInstance3D in district.find_children("*","MultiMeshInstance3D",true,false):
  var mesh:=drawing.multimesh
  if mesh.instance_count!=1 or mesh.mesh.resource_path!="res://assets/v38/library/bar-0-0.res":continue
  var frame:=drawing.transform*mesh.get_instance_transform(0)
  if (district.transform*frame.origin).distance_to(at)>.001:continue
  var made:=MeshInstance3D.new()
  made.name="OvelisRoastLibrary";made.mesh=load("res://assets/v39retail/ovelisedit-coffee-wall.res")
  made.transform=Transform3D(frame.basis.orthonormalized(),frame.origin)
  made.visibility_range_end=drawing.visibility_range_end;made.cast_shadow=drawing.cast_shadow
  district.add_child(made);made.owner=district
  district.remove_child(drawing);drawing.free();changed+=1
 if changed!=1:
  print("Expected one physical host; matched ",changed);district.free();quit(1);return
 var output:=PackedScene.new()
 assert(output.pack(district)==OK)
 assert(ResourceSaver.save(output,PATH,ResourceSaver.FLAG_COMPRESS)==OK)
 print("One wall display replaced at ",at,". Existing collider retained.")
 district.free();quit()
