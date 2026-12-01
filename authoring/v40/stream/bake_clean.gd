extends SceneTree

const DIR:="res://assets/v40/stream/clean/"
const PROOF:="res://source/v40_stream/clean.json"

class Host extends Node3D:
 var mats:Dictionary
 func read_json(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
 func v3(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])

class EmptyStream extends Node:
 var definitions:Array=[]
 var active:Dictionary={}
 var cleaned_namespace:String=""

class Sales extends "res://sales_v34.gd":
 func update_near()->void:pass

func snapshot(n:Node)->PackedInt64Array:
 var arr:=PackedInt64Array()
 for child in n.find_children("*","",true,false):
  arr.append(child.get_instance_id())
  if child.is_queued_for_deletion():arr.append(-1)
  if child is GeometryInstance3D and not child.visible:arr.append(-2)
  if child is MeshInstance3D and child.mesh:arr.append(child.mesh.get_instance_id())
  elif child is MultiMeshInstance3D and child.multimesh:arr.append(child.multimesh.get_instance_id())
  elif child is CollisionShape3D and child.shape:arr.append(child.shape.get_instance_id())
  elif child is StaticBody3D:arr.append(child.collision_layer)
 return arr

func save_node(n:Node,path:String)->Error:
 var retire:Array=[]
 for d in n.find_children("*","",true,false):
  if d.is_queued_for_deletion() or (d is GeometryInstance3D and not d.visible) or (d is StaticBody3D and d.collision_layer==0):
   retire.append(d)
 for d in retire:
  if is_instance_valid(d) and d.get_parent():d.get_parent().remove_child(d);d.free()
 for d in n.find_children("*","",true,false):d.owner=n
 var p:=PackedScene.new()
 var ret:=p.pack(n)
 if ret!=OK:return ret
 return ResourceSaver.save(p,path,ResourceSaver.FLAG_COMPRESS)

func write_json(path:String,obj:Dictionary)->void:
 var out:=FileAccess.open(path,FileAccess.WRITE)
 out.store_string(JSON.stringify(obj))
 out.close()

func _initialize():call_deferred("run")

func run()->void:
 root.disable_3d=true
 RenderingServer.set_render_loop_enabled(false)
 var host:=Host.new()
 root.add_child(host)
 host.mats=load("res://assets/v36/runtime-palette.tres").get_meta("materials")
 var dummy:=EmptyStream.new()
 dummy.name="V30_Runtime"
 host.add_child(dummy)
 var sales:=Sales.new()
 host.add_child(sales);sales.setup(host)
 var signs=load("res://signs_stream_v34.gd").new()
 host.add_child(signs);signs.initialize(host)
 var core=load("res://architecture_stream_v40.gd").new()
 host.add_child(core)
 core.setup_baked(host,load("res://assets/v40/stream/b_core.scn").instantiate(),load("res://assets/v40/stream/b_core_rules.res"))
 var ns:String=host.read_json("res://source/v31/cache-profile.json").namespace
 var inv:Array=host.read_json("res://source/v32/cache-policy.json").invalid_v31_scene_ids
 var v33:Dictionary={}
 var prepared=host.read_json("res://source/v33/prepared-world.json")
 for row:Dictionary in prepared.rows:v33[row.id]=row.path
 var merged:Dictionary={}
 if FileAccess.file_exists("res://assets/v40/stream/world-overrides.json"):
  merged=host.read_json("res://assets/v40/stream/world-overrides.json")
 var defs:Array=host.read_json("res://assets/v30/world/index.json").zones
 var cameras:Array=host.read_json("res://source/cameras-v8.json")
 var order:Dictionary={}
 for d:Dictionary in defs:
  var p:=Vector2((float(d.x)+.5)*48.,(float(d.z)+.5)*48.)
  var nearest:=999999.
  for i in [0,2,4]:
   var eye:Array=cameras[i].get("walk_eye",cameras[i].eye)
   nearest=minf(nearest,p.distance_to(Vector2(eye[0],eye[2])))
  order[d.id]=nearest
 defs.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return order[a.id]<order[b.id])
 var proof:Dictionary={"format":1,"namespace":ns,"signature":prepared.signature,"rows":{}}
 if FileAccess.file_exists(PROOF):proof=host.read_json(PROOF)
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
 var keep_alive:Array=[]
 var changed:=0
 var started:=Time.get_ticks_msec()
 for d:Dictionary in defs:
  var id:String=d.id
  var base:String=d.path
  var clean_path:="res://assets/v31/world/"+ns+"/"+id+".scn"
  var repaired:="res://assets/v32/world/"+id+".scn"
  if merged.has(id):base=merged[id]
  elif v33.has(id):base=v33[id]
  elif id in inv:
   if ResourceLoader.exists(repaired):base=repaired
  elif ResourceLoader.exists(clean_path):base=clean_path
  if proof.rows.has(id) and proof.rows[id][0]==base:continue
  var packed:PackedScene=load(base) as PackedScene
  if packed==null:quit(2);return
  keep_alive.append(packed)
  if keep_alive.size()>56:keep_alive.pop_front()
  var st:=packed.get_state()
  for i in st.get_node_count():
   if st.get_node_instance(i)!=null or st.get_node_type(i)==&"":
    push_error("Unexpected instanced static cell: "+id);quit(3);return
  if st.get_connection_count()!=0:
   push_error("Unexpected signal inside static cell: "+id);quit(4);return
  var n:Node=packed.instantiate()
  host.add_child(n)
  var before:=snapshot(n)
  if n.get_meta("v31_cleaned","")!=ns:sales.clean_chunk(n,d)
  sales.clean_old_bookstock(n)
  signs.clean_chunk(n)
  core.apply_chunk(n)
  var out:String=""
  if snapshot(n)!=before:
   n.set_meta("v31_cleaned",ns)
   n.set_meta("v32_book_stock",true)
   n.set_meta("v32_core",true)
   out=DIR+id+".scn"
   n.scene_file_path=""
   if save_node(n,out)!=OK:quit(1);return
   changed+=1
  proof.rows[id]=[base,out,FileAccess.get_sha256(base)]
  n.free();packed=null;st=null
  if proof.rows.size()%12==0:
   write_json(PROOF,proof)
   print("V40_CLEAN_BAKE ",proof.rows.size()," / ",defs.size()," changed ",changed," elapsed_s ",(Time.get_ticks_msec()-started)/1000.)
   await process_frame
 write_json(PROOF,proof)
 print("V40_CLEAN_DONE ",proof.rows.size()," / ",defs.size()," changed ",changed)
 quit()
