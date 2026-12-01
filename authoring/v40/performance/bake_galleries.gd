extends SceneTree
## Rebuild only when authoring code or an imported input differs. All transforms are in world metres.
class Context extends Node3D:
 var player := Node3D.new()
 var font := preload("res://assets/NotoSansCJKjp-Regular.otf")
var destination := "res://assets/v40/gallery"
var entries: Dictionary
var group: Node3D
var building: String
var weight := 0
var failures := 0
var audits:Dictionary
var fingerprints:Dictionary
var expected:Dictionary
func visual_rows(n:Node, pose:Transform3D, inherited:bool, rows:Array)->void:
 var spatial:=n as Node3D
 var full:=pose*spatial.transform if spatial else pose
 var shown:=inherited and (spatial.visible if spatial else true)
 var quantities:Array=[]
 if n is MeshInstance3D and n.mesh:
  for surface:int in n.mesh.get_surface_count():
   quantities.append([n.mesh.surface_get_array_len(surface),n.mesh.surface_get_array_index_len(surface)] if n.mesh is ArrayMesh else str(n.mesh.get_aabb()))
 elif n is MultiMeshInstance3D and n.multimesh:quantities=[n.multimesh.instance_count,str(n.multimesh.get_aabb())]
 elif n is Light3D:quantities=[str(n.light_color),n.light_energy]
 elif n is Label3D:quantities=[n.text,n.pixel_size,n.font_size]
 elif n is CollisionShape3D and n.shape:quantities=[n.shape.get_class(),str(n.shape.get_debug_mesh().get_aabb()),n.disabled]
 elif n is CollisionObject3D:quantities=[n.collision_layer,n.collision_mask]
 if quantities.size():rows.append(JSON.stringify([n.get_class(),str(full),shown,quantities]))
 for child:Node in n.get_children():visual_rows(child,full,shown,rows)
func input_files()->Dictionary:
 var paths:Array=["res://mall_art_v34.gd","res://a_west_gallery_v35.gd","res://b_gallery_v35.gd","res://c_promenade_v35.gd","res://c_courtyard_v34.gd","res://north_garden_crossing_v36.gd","res://authoring/v40/performance/bake_galleries.gd"]
 var re:=RegEx.new()
 re.compile('res://[a-zA-Z0-9_./-]+')
 var hashes:Dictionary
 var cursor:=0
 while cursor<paths.size():
  var path:String=paths[cursor];cursor+=1
  if hashes.has(path) or not FileAccess.file_exists(path):continue
  hashes[path]=FileAccess.get_sha256(path)
  if path.ends_with(".gd"):
   for item:RegExMatch in re.search_all(FileAccess.get_file_as_string(path)):
    var ref:=item.get_string()
    if not ref.begins_with("res://assets/v40/") and not ref.ends_with(".gd") and FileAccess.file_exists(ref):paths.append(ref)
  else:
   for d:String in ResourceLoader.get_dependencies(path):
    var dep:=d.get_slice("::",d.get_slice_count("::")-1)
    if dep.begins_with("res://"):paths.append(dep)
 return hashes
func cache_valid()->bool:
 fingerprints=input_files()
 if not FileAccess.file_exists(destination+"/index.json"):return false
 var old=JSON.parse_string(FileAccess.get_file_as_string(destination+"/index.json"))
 if old.get("inputs",{})!=fingerprints:return false
 for pieces:Array in old.groups.values():
  for shard:Dictionary in pieces:
   if not FileAccess.file_exists(shard.path) or FileAccess.get_sha256(shard.path)!=shard.sha256:return false
 return true

func _initialize()->void:
 call_deferred("run")
func own(n:Node,root_node:Node)->void:
 n.scene_file_path=""
 n.owner=root_node
 for c:Node in n.get_children():own(c,root_node)
func flush()->void:
 if group==null or not group.get_child_count():return
 var packed:=PackedScene.new()
 var file: String="%s/%s-%03d.scn"%[destination,building,entries[building].size()]
 if packed.pack(group)!=OK or ResourceSaver.save(packed,file,ResourceSaver.FLAG_COMPRESS)!=OK:
  failures+=1
 else:entries[building].append({"path":file,"bytes":FileAccess.get_file_as_bytes(file).size(),"sha256":FileAccess.get_sha256(file)})
 group.free()
 group=null
 weight=0
func emit(n:Node,model:Transform3D,visible_inherited:bool)->void:
 var spatial:=n as Node3D
 var pose:=model*spatial.transform if spatial!=null else model
 var shown:=visible_inherited and (spatial.visible if spatial else true)
 # Preserve a physics body's shape children and the clock spindle/hand hierarchy as a single unit.
 var atomic:=n is CollisionObject3D or n.has_meta("clock_slot")
 if spatial and (atomic or n is VisualInstance3D):
  var copy:=n.duplicate(0) as Node3D
  if not atomic:
   for child:Node in copy.get_children():child.free()
  copy.set_script(null)
  if group==null:group=Node3D.new();group.name="BakedFixtures"
  group.add_child(copy,true)
  copy.transform=pose
  copy.visible=shown
  own(copy,group)
  weight+=1+copy.get_child_count()
  if weight>=7:flush()
 if not atomic:
  for c:Node in n.get_children():emit(c,pose,shown)
func bake(id:String,area:Node3D)->void:
 building=id
 entries[id]=[]
 var authored:Array=[]
 visual_rows(area,Transform3D.IDENTITY,true,authored)
 emit(area,Transform3D.IDENTITY,true)
 flush()
 var actual:Array=[]
 for shard:Dictionary in entries[id]:
  var packed:=ResourceLoader.load(shard.path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
  var chunk:=packed.instantiate()
  visual_rows(chunk,Transform3D.IDENTITY,true,actual)
  chunk.free()
 authored.sort();actual.sort()
 audits[id]={"before":authored.size(),"after":actual.size(),"equal":authored==actual}
 if actual!=authored:failures+=1;push_error("Gallery visual/collision poses differ: "+id);print("ART40_DIFF ",authored.filter(func(row):return not row in actual).slice(0,2)," | ",actual.filter(func(row):return not row in authored).slice(0,2))

 print("ART40_BAKED ",id," ",entries[id].size())
func run()->void:
 if cache_valid() and not OS.get_cmdline_user_args().has("--force-bake"):
  print("ART40 Up to date, 7 sets; retained content hashes.");quit();return
 var ctx:=Context.new()
 root.add_child(ctx)
 ctx.add_child(ctx.player);ctx.player.position=Vector3(10000,10000,10000)
 var v34=load("res://mall_art_v34.gd").new()
 ctx.add_child(v34);v34.game=ctx
 for key:String in v34.centers:
  v34.build_area(key,v34.centers[key]);bake(key,v34.resident[key]);v34.resident[key].free()
 var a=load("res://a_west_gallery_v35.gd").new()
 ctx.add_child(a);a.display_font=ctx.font;a.build_gallery();bake("A_West",a.gallery)
 var b=load("res://b_gallery_v35.gd").new()
 ctx.add_child(b);b.game=ctx;b.build()
 for i:int in b.clock_hands.size():b.clock_hands[i].set_meta("clock_slot",i)
 bake("B_Time",b.installation)
 var c=load("res://c_promenade_v35.gd").new()
 ctx.add_child(c);c.display_font=ctx.font;c.build_promenade();bake("C_Promenade",c.promenade)
 var dependencies={}
 for p:String in ["mall_art_v34.gd","a_west_gallery_v35.gd","b_gallery_v35.gd","c_promenade_v35.gd","c_courtyard_v34.gd","north_garden_crossing_v36.gd","authoring/v40/performance/bake_galleries.gd"]:
  dependencies[p]=FileAccess.get_sha256("res://"+p)
 if failures>0:ctx.free();quit(1);return
 var f:=FileAccess.open(destination+"/index.json",FileAccess.WRITE)
 f.store_string(JSON.stringify({"format":2,"authoring_sha256":dependencies,"inputs":fingerprints,"groups":entries,"drawables_and_collision_audit":audits}," "));f.close()
 ctx.free();quit(1 if failures else 0)
