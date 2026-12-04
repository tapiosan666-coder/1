extends SceneTree

const DEST:="res://assets/v40/stream/arrivals/"
func json(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
var clones:Dictionary={}
var aliases:Dictionary={}
var pins:Array=[]
func capture(src:Resource)->Resource:
 if src==null:return null
 if clones.has(src.get_instance_id()):return clones[src.get_instance_id()]
 var copy:Resource
 if src is MultiMesh:
  copy=src.duplicate(false)
  copy.mesh=capture(src.mesh)
 elif src is Mesh:
  copy=src.duplicate(false)
  for i in src.get_surface_count():
   var mat=src.surface_get_material(i)
   if mat!=null:copy.surface_set_material(i,capture(mat))
 elif src is Material or src is Shape3D or src is Occluder3D:
  copy=src.duplicate(false)
 else:return src
 clones[src.get_instance_id()]=copy
 pins.append(src)
 var path:=src.resource_path
 if path.begins_with("res://") and not path.contains("::"):aliases[path]=copy
 return copy

func repack(original:PackedScene)->PackedScene:
 var node:=original.instantiate()
 node.scene_file_path=""
 for child in node.find_children("*","",true,false):
  if child is MeshInstance3D:
   child.mesh=capture(child.mesh)
  elif child is MultiMeshInstance3D:
   child.multimesh=capture(child.multimesh)
  elif child is CollisionShape3D:
   child.shape=capture(child.shape)
  elif child is OccluderInstance3D:
   child.occluder=capture(child.occluder)
  if child is GeometryInstance3D and child.material_override!=null:
   child.material_override=capture(child.material_override)
  child.owner=node
 var result=PackedScene.new()
 assert(result.pack(node)==OK)
 node.free()
 return result
func output_folder()->String:return DEST
func output_registry()->String:return "res://source/v40_stream/arrivals.json"
func apply_overrides(_stream)->void:pass
func _initialize():call_deferred("run")
func run():
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder()))
 var stream=load("res://world_stream_v30.gd").new()
 stream.definitions=json("res://assets/v30/world/index.json").zones
 stream.build_tile_index()
 stream.cleaned_namespace=json("res://source/v31/cache-profile.json").namespace
 stream.invalid_v31_scenes=json("res://source/v32/cache-policy.json").invalid_v31_scene_ids
 if FileAccess.file_exists("res://assets/v40/stream/world-overrides.json"):stream.shell_overrides=json("res://assets/v40/stream/world-overrides.json")
 stream.clean_proof=json("res://source/v40_stream/clean.json").rows
 var v33:Dictionary=json("res://source/v33/prepared-world.json")
 stream.prepared_signature=v33.signature
 for r:Dictionary in v33.rows:stream.prepared_world[r.id]=r.path
 apply_overrides(stream)
 var camera:Array=json("res://source/cameras-v8.json")
 var index:Dictionary={}
 for station in 3:
  var shot:Dictionary=camera[station*2];var p:Array=shot.get("walk_eye",shot.eye);var l:Array=shot.look
  var eye:=Vector3(p[0],p[1],p[2]);var foot:=eye-Vector3.UP*1.65
  var facing:=Vector3(l[0]-p[0],0,l[2]-p[2]).normalized()
  var needed:Array=stream.arrival_zones(foot,facing,stream.needed_zones(foot))
  clones.clear();aliases.clear();pins.clear()
  var tiles:Dictionary={}
  var records:Dictionary={}
  for d:Dictionary in needed:
   var path:String=stream.scene_path(d)
   var original:PackedScene=load(path)
   tiles[d.id]=repack(original)
   records[d.id]=[path,FileAccess.get_sha256(path)]
  var bundle:=Resource.new()
  bundle.set_meta("tiles",tiles)
  bundle.set_meta("external_paths",aliases)
  var path:String=output_folder()+["a","b","c"][station]+".res"
  var err:=ResourceSaver.save(bundle,path,ResourceSaver.FLAG_COMPRESS)
  if err!=OK:push_error("Could not pack "+path);quit(2);return
  index[str(station)]={"path":path,"tiles":records,"compressed_bytes":FileAccess.get_file_as_bytes(path).size()}
  print("STATION ",station," tiles ",tiles.size()," original resource IDs ",aliases.size()," bytes ",index[str(station)].compressed_bytes)
 var out:=FileAccess.open(output_registry(),FileAccess.WRITE)
 out.store_string(JSON.stringify({"format":2,"stations":index}))
 out.close()
 stream.free()
 quit()
