extends RefCounted
## A native library keeps the finishes alongside the asynchronous model request.
const PORTRAIT_LIBRARY := "res://assets/v41/people/shoppers/atelier-character.res"

static func meshes(node:Node) -> Array:
 var result:Array=[]
 if node is MeshInstance3D:
  result.append(node)
 for child in node.get_children():
  result.append_array(meshes(child))
 return result

static func apply(model:Node) -> void:
 var library := load(PORTRAIT_LIBRARY)
 var finishes:Dictionary = library.get_meta("materials")
 for piece:MeshInstance3D in meshes(model):
  for surface in piece.mesh.get_surface_count():
   var slot := "%s/%d" % [piece.name,surface]
   if finishes.has(slot):
    piece.set_surface_override_material(surface,finishes[slot])
   else:
    push_warning("Portrait has an unbaked surface " + slot)
  piece.custom_aabb = AABB(Vector3(-.85,-.3,-.95),Vector3(1.7,2.5,1.9))
  piece.visibility_range_end = 65
  piece.visibility_range_end_margin = 5
