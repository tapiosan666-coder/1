extends "res://authoring/v36/bake_spawn_sales.gd"
var memo:Dictionary={}
func resource_signature(res: Resource) -> String:
 if res==null:return "<null>"
 if memo.has(res):return memo[res]
 var state:=HashingContext.new()
 state.start(HashingContext.HASH_SHA256)
 state.update(res.get_class().to_utf8_buffer())
 if res is Texture or res is Shader:
  # External shader/texture paths uniquely identify these immutable inputs.
  var identifier:=res.resource_path
  if identifier.is_empty():identifier="local#"+str(res.get_instance_id())
  state.update(identifier.to_utf8_buffer())
 else:
  for field:Dictionary in res.get_property_list():
   if int(field.usage)&PROPERTY_USAGE_STORAGE==0 or field.name in ["resource_path","resource_scene_unique_id","resource_local_to_scene"]:continue
   var val=res.get(field.name)
   if val is Resource:val=resource_signature(val)
   state.update(var_to_bytes([String(field.name),val]))
 var digest:=state.finish().hex_encode()
 memo[res]=digest
 return digest
func generate()->void:
 if RenderingServer.get_video_adapter_name().is_empty():push_error("Real backend required for section transform buffers");quit(2);return
 var known:Dictionary={}
 var aliases:Dictionary={}
 var dir:="res://assets/v40retail/sales/shared/"
 for file:String in DirAccess.get_files_at(dir):
  if not file.begins_with("mesh-"):continue
  var mesh:ArrayMesh=load(dir+file)
  var h:=HashingContext.new()
  h.start(HashingContext.HASH_SHA256)
  h.update(var_to_bytes([mesh.custom_aabb,mesh.lightmap_size_hint,mesh.blend_shape_mode,mesh.get_blend_shape_count(),resource_signature(mesh.shadow_mesh)]))
  for surface:Dictionary in mesh.get("_surfaces"):
   surface.material=resource_signature(surface.get("material"))
   h.update(var_to_bytes(surface))
  var digest:=h.finish().hex_encode()
  if known.has(digest):aliases[file]=known[digest]
  else:known[digest]=file
 print("EXACTLY_SHARED_MESHES ",known.size()," additional aliases=",aliases.size())
 var root_dir:=dir.trim_suffix("shared/")
 var sections_changed:=0
 for scene_path:String in DirAccess.get_files_at(root_dir):
  if not scene_path.ends_with(".scn"):continue
  var path:=root_dir+scene_path
  var scene:=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
  var section:=scene.instantiate()
  var changed:=false
  for item:MultiMeshInstance3D in section.find_children("*","MultiMeshInstance3D",true,false):
   var key:=item.multimesh.mesh.resource_path.get_file()
   if not aliases.has(key):continue
   item.multimesh.mesh=load(dir+str(aliases[key]))
   changed=true
  if changed:
   var saved:=PackedScene.new()
   if saved.pack(section)!=OK or ResourceSaver.save(saved,path,ResourceSaver.FLAG_COMPRESS)!=OK:
    push_error("Cannot save "+path);quit(3);return
   sections_changed+=1
  section.free()
 # Never remove a resource still needed by a scene, including indirect users.
 var removable:=aliases.duplicate()
 for path:String in DirAccess.get_files_at(root_dir):
  if not path.ends_with(".scn"):continue
  for dependency:String in ResourceLoader.get_dependencies(root_dir+path):
   removable.erase(dependency.get_file())
 var retired_bytes:=0
 for path:String in removable:
  var absolute:=ProjectSettings.globalize_path(dir+path)
  var f:=FileAccess.open(absolute,FileAccess.READ)
  retired_bytes+=f.get_length()
  f.close()
  var err:=DirAccess.remove_absolute(absolute)
  if err!=OK:push_error("Could not retire "+absolute)
 print("SALES_CANONICAL ",known.size()," canonical meshes; ",removable.size()," proven identical copies retired; ",retired_bytes," bytes; ",sections_changed," repointed sections")
 quit()
