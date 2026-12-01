extends "res://authoring/v36/bake_spawn_sales.gd"

## Run using the actual rendering backend. Convert the authored v39 sales rooms
## to small native scene parts, with shared meshes and fixture collision.
const DIRECTORY := "res://assets/v40retail/sales/"
const LIMIT := 14
var shared: Dictionary = {}
var verification: Dictionary = {}
var errors: Array = []

func externalize(resource: Resource, kind: String) -> Resource:
 var existing := resource.resource_path
 var studio_mesh:=kind=="mesh" and existing.begins_with("res://assets/v36/studios/")
 if not studio_mesh and existing.begins_with("res://") and not existing.contains("::") and existing.ends_with(".res"):
  return resource
 var key := resource.get_instance_id()
 if shared.has(key): return shared[key]
 var path := DIRECTORY + "shared/%s-%04d.res" % [kind,shared.size()]
 var copy := resource.duplicate(false)
 if copy is ArrayMesh:
  var changed:=preload("res://authoring/v40retail/mesh_lods.gd").append_for_distance(copy)
  if studio_mesh and not changed:
   shared[key]=resource
   return resource
 var err := ResourceSaver.save(copy,path,ResourceSaver.FLAG_COMPRESS)
 if err != OK:
  errors.append([path,error_string(err)])
  return resource
 var result := ResourceLoader.load(path)
 if result == null:
  errors.append([path,"load"])
  return resource
 shared[key] = result
 return result

func census(item: Node, state: Dictionary) -> void:
 if item is StaticBody3D:
  state.bodies += 1
  state.hash.update(var_to_bytes([item.transform,item.get_meta("v31_fixture")]))
 elif item is CollisionShape3D:
  state.hash.update(item.shape.get_faces().to_byte_array())
 elif item is MultiMeshInstance3D:
  var mm: MultiMesh = item.multimesh
  state.batches += 1
  state.instances += mm.instance_count
  state.hash.update(mm.buffer.to_byte_array())
  state.hash.update(var_to_bytes([mm.mesh.get_aabb(),mm.mesh.get_surface_count(),item.visibility_range_end,item.visibility_range_end_margin]))
 elif item is Label3D:
  state.labels += 1
  state.hash.update(var_to_bytes([item.text,item.transform,item.font.resource_path,item.modulate,item.pixel_size]))
 for child in item.get_children(): census(child,state)

func fingerprint(section: Node) -> Dictionary:
 var h := HashingContext.new()
 h.start(HashingContext.HASH_SHA256)
 var state := {"bodies":0,"batches":0,"labels":0,"instances":0,"hash":h}
 census(section,state)
 state.hash=h.finish().hex_encode()
 return state

func generate() -> void:
 if not OS.get_cmdline_user_args().has("--v36-dynamic-shops") or RenderingServer.get_video_adapter_name().is_empty():
  push_error("Run bake on a real renderer with -- --v36-dynamic-shops"); quit(2); return
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY + "shared"))
 var g := BakeMall.new()
 root.add_child(g)
 g.player=Node3D.new()
 g.add_child(g.player)
 g.player.position=Vector3(0.,1000.,0.)
 g.font=load("res://assets/NotoSansCJKjp-Regular.otf")
 var registry:=EmptyAreaRegistry.new()
 registry.name="V30_Runtime"
 g.add_child(registry)
 var sales=load("res://sales_v34.gd").new()
 g.add_child(sales)
 sales.setup(g)
 sales.set_process(false)
 var catalog: Dictionary={}
 for store: Dictionary in sales.data.stores:
  var id: String=store.id
  sales.install_store(store)
  var original: Node3D=sales.active[id]
  var parts := 0
  var signatures: Array=[]
  while original.get_child_count()>0:
   var section:=Node3D.new()
   section.name="Section%d"%parts
   for n in mini(LIMIT,original.get_child_count()):
    var child:=original.get_child(0)
    original.remove_child(child)
    section.add_child(child)
    if child is MultiMeshInstance3D: child.multimesh.mesh=externalize(child.multimesh.mesh,"mesh")
    if child is StaticBody3D:
     var collider:=child.get_child(0) as CollisionShape3D
     collider.shape=externalize(collider.shape,"shape")
   set_owners(section,section)
   var source_fingerprint:=fingerprint(section)
   var packed:=PackedScene.new()
   var path:=DIRECTORY+id+"-%02d.scn"%parts
   if packed.pack(section)!=OK or ResourceSaver.save(packed,path,ResourceSaver.FLAG_COMPRESS)!=OK:
    errors.append([id,"pack",parts])
   else:
    var fresh:Node=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE).instantiate()
    if fingerprint(fresh)!=source_fingerprint: errors.append([id,"fingerprint",parts])
    fresh.free()
   signatures.append(source_fingerprint)
   section.free()
   parts+=1
  catalog[id]={"parts":parts,"report":sales.report.loaded_stores[id]}
  verification[id]=signatures
  original.free()
  sales.active.erase(id)
  print("RETAIL_BAKE ",id," ",parts)
 var hashes: Dictionary={}
 for path: String in GENERATORS+["res://source/v32/sales-design.json","res://source/v34/retail-edit.json","res://source/v36/orienne.json","res://source/v36/store-refits.json"]:
  add_hash(hashes,path)
 var manifest:=FileAccess.open(DIRECTORY+"manifest.json",FileAccess.WRITE)
 manifest.store_string(JSON.stringify({"format":1,"stores":catalog,"inputs":hashes}))
 manifest.close()
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--result="):
   var check:=FileAccess.open(arg.trim_prefix("--result="),FileAccess.WRITE)
   check.store_string(JSON.stringify({"stores":verification,"errors":errors,"shared":shared.size()}))
 print("RETAIL_BAKE_RESULT ",catalog.size()," ",shared.size()," ",errors)
 g.free()
 quit(0 if errors.is_empty() else 1)
