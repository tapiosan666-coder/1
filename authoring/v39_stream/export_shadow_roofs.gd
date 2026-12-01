extends SceneTree
# Inspect the same shell chosen by the game; only fixed opaque geometry with
# actual shadow casting is a proof that a sales fixture is below a roof.
var known: Dictionary = {}
var written: FileAccess
var total := 0
func opaque(m:Material)->bool:
 if m==null:return true
 if known.has(m):return known[m]
 var ok:=false
 if m is BaseMaterial3D:
  ok=m.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and m.cull_mode!=BaseMaterial3D.CULL_FRONT and not m.billboard_mode
 elif m is ShaderMaterial and m.shader:
  var code:=str(m.shader.code)
  ok=not ("ALPHA" in code or "discard" in code or "cull_front" in code or "VERTEX =" in code or "VERTEX=" in code or "VERTEX +=" in code or "POSITION =" in code or "DEPTH =" in code)
 known[m]=ok
 return ok
func scan(mesh:MeshInstance3D,pose:Transform3D)->void:
 if mesh.mesh==null or not mesh.visible or mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or mesh.visibility_range_begin>0. or (mesh.visibility_range_end>0. and mesh.visibility_range_end<145.):return
 if not mesh.mesh is ArrayMesh:return
 var vb:=PackedFloat32Array()
 for s in mesh.mesh.get_surface_count():
  if not opaque(mesh.get_active_material(s)) or mesh.mesh.surface_get_primitive_type(s)!=Mesh.PRIMITIVE_TRIANGLES:continue
  var arrays:=mesh.mesh.surface_get_arrays(s)
  var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  var count:=idx.size() if not idx.is_empty() else vertices.size()
  for i in range(0,count-2,3):
   var a:=pose*vertices[idx[i] if not idx.is_empty() else i]
   var b:=pose*vertices[idx[i+1] if not idx.is_empty() else i+1]
   var c:=pose*vertices[idx[i+2] if not idx.is_empty() else i+2]
   if maxf(a.y,maxf(b.y,c.y))-minf(a.y,minf(b.y,c.y))>.003 or a.y<.85 or a.y>30.:continue
   # Up-facing triangles only (Godot uses clockwise winding).
   if (b.x-a.x)*(c.z-a.z)-(c.x-a.x)*(b.z-a.z)<.12:continue
   var y:=roundf(a.y*100.)/100.
   vb.append_array(PackedFloat32Array([y,a.x,a.z,b.x,b.z,c.x,c.z]));total+=1
 written.store_buffer(vb.to_byte_array())
func _initialize() -> void:
 var args:=OS.get_cmdline_user_args()
 var f:=FileAccess.open(args[0],FileAccess.READ)
 var rows:Array=JSON.parse_string(f.get_as_text())
 written=FileAccess.open(args[1],FileAccess.WRITE)
 for path:String in rows:
  var packed:PackedScene=load(path)
  var node:Node3D=packed.instantiate()
  for m in node.get_children():
   if m is MeshInstance3D:scan(m,node.transform*m.transform)
  node.free()
 written.close()
 print("SHADOW_SLAB_TRIANGLES ",total)
 quit()
