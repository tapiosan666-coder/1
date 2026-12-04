extends SceneTree

## Merge the static visible shaft pieces in the shaft's original local space.
## Collision shapes, moving leaves, cabin, displays and named roof stay live.
func _initialize()->void:call_deferred("bake")

func bake()->void:
 var lifts=load("res://elevators_v11.gd").new()
 root.add_child(lifts)
 var metal:=StandardMaterial3D.new()
 var wall:=StandardMaterial3D.new()
 lifts.mats={"metal":metal,"wall_taupe":wall}
 lifts.font=load("res://assets/NotoSansCJKjp-Regular.otf")
 var definitions:Array=JSON.parse_string(FileAccess.get_file_as_string("res://source/elevators-v7.json"))
 var bank:=Resource.new()
 var meshes:Dictionary={}
 for d:Dictionary in definitions:
  var normal:=Vector3(d.inside[0],0,d.inside[1])
  var tangent:=Vector3(-normal.z,0,normal.x)
  lifts.build_shaft(d,tangent,normal)
  var shaft:Node3D=lifts.get_node("EnclosedShaft_"+str(d.id))
  var groups:=[[],[],[]]
  for child in shaft.get_children():
   if child is MeshInstance3D and child.name!="ShaftRoof":
    var mat:Material=child.mesh.surface_get_material(0)
    var id:=0 if mat==wall else (1 if mat==metal else 2)
    groups[id].append(child)
  var combined:=ArrayMesh.new()
  for surfaces:Array in groups:
   if surfaces.is_empty():
    push_error("Missing a shaft material for "+str(d.id));quit(2);return
   var builder:=SurfaceTool.new()
   builder.begin(Mesh.PRIMITIVE_TRIANGLES)
   for piece:MeshInstance3D in surfaces:builder.append_from(piece.mesh,0,piece.transform)
   builder.commit(combined)
  meshes[str(d.id)]=combined
  shaft.free()
 bank.set_meta("meshes",meshes)
 bank.set_meta("input_sha256",FileAccess.get_sha256("res://source/elevators-v7.json"))
 var ok:=ResourceSaver.save(bank,"res://assets/v43/stream/shafts.res",ResourceSaver.FLAG_COMPRESS)
 print("COMBINED_SHAFTS ",meshes.size()," ",error_string(ok))
 lifts.free()
 quit(0 if ok==OK else 2)
