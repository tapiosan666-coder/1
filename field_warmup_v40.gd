extends Node3D
const Loader:=preload("res://resource_queue_v40.gd")
## Register only the scanner's first-use passes. Invisible instances allow Forward+ to prepare pipelines.
## Loaded scene handles are shared by ResourceLoader with the real equipment; no script/AI runs here.
const EQUIPMENT := ["res://assets/v39field/reader.glb","res://assets/v39field/glove.glb","res://assets/v39field/optics.glb","res://assets/v39field/case.glb","res://assets/v39field/search_cat.glb"]
const NPC := ["res://assets/gameplay/pedestrian.res","res://assets/gameplay/v40/mid.res"]
const SHADERS := ["res://assets/gameplay/echo_aperture.gdshader","res://assets/gameplay/pedestrian.gdshader","res://assets/gameplay/v40/distance.gdshader"]
var paths:Array=[]
var handles:Dictionary
var cursor:int
var waiting:=false
var cooloff:int
var started:int
var registered:=0
var failures:=0
func _ready()->void:
 hide()
 if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
  set_process(false);return
 paths.append_array(SHADERS);paths.append_array(NPC);paths.append_array(EQUIPMENT)
 started=Time.get_ticks_usec()
func register_variant(index:int)->void:
 var shader:Shader=handles.get(SHADERS[index])
 if shader==null:return
 var mat:=ShaderMaterial.new();mat.shader=shader
 var node:GeometryInstance3D
 if index==0:
  var disc:=MeshInstance3D.new();disc.mesh=PlaneMesh.new();disc.mesh.size=Vector2(1.32,1.32);node=disc
 else:
  var mesh:Mesh=handles.get(NPC[index-1])
  if mesh==null:return
  var buffer:=MultiMesh.new();buffer.transform_format=MultiMesh.TRANSFORM_3D;buffer.use_custom_data=true
  buffer.mesh=mesh;buffer.instance_count=1;buffer.visible_instance_count=0
  var group:=MultiMeshInstance3D.new();group.multimesh=buffer;node=group
 node.material_override=mat
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if index==1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node);registered+=1
func _process(_delta:float)->void:
 if Time.get_ticks_usec()-started<400000:return
 if cooloff>0:cooloff-=1;return
 if cursor>=paths.size():set_process(false);return
 var path:String=paths[cursor]
 if not waiting:
  if Loader.request(path,"",false,ResourceLoader.CACHE_MODE_REUSE,Loader.SPECULATIVE)!=OK:failures+=1;cursor+=1;return
  waiting=true;return
 var state:=Loader.status(path)
 if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
 if state==ResourceLoader.THREAD_LOAD_LOADED:
  handles[path]=Loader.take(path)
  if cursor==0:register_variant(0)
  if cursor==3:register_variant(1)
  if cursor==4:register_variant(2)
 else:failures+=1
 waiting=false;cursor+=1;cooloff=2

func _exit_tree()->void:
 if waiting and cursor<paths.size():Loader.abandon(paths[cursor])
