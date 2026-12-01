extends RefCounted
## Keep the exact packed lod0 vertex streams, including compressed normals,
## material assignments and UVs. Only append index buffers for lower detail.
static func append_for_distance(mesh: ArrayMesh) -> bool:
 var original: Array=mesh.get("_surfaces")
 var count:=0
 for surface:Dictionary in original:
  count+=int(surface.get("index_count",surface.get("vertex_count",0)))/3
  if surface.has("lods"): return false
 if count<750:return false
 var source:=ImporterMesh.from_mesh(mesh)
 source.generate_lods(60.,120.,[])
 var alternate:=source.get_mesh()
 if alternate==null:return false
 var variants:Array=alternate.get("_surfaces")
 var any:=false
 for i in original.size():
  if not variants[i].has("lods"):continue
  # generate_lods may split vertices on some sources. Keep authoring detail
  # intact and decline all such alternate indices for that surface.
  if original[i].vertex_count!=variants[i].vertex_count or original[i].get("index_data")!=variants[i].get("index_data"):continue
  var src_arrays:=mesh.surface_get_arrays(i)
  var copied:=source.get_surface_arrays(i)
  if src_arrays[Mesh.ARRAY_VERTEX]!=copied[Mesh.ARRAY_VERTEX]:continue
  original[i].lods=variants[i].lods
  any=true
 if any:
  mesh.clear_surfaces()
  mesh.set("_surfaces",original)
 return any
