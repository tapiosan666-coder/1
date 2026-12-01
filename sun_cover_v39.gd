extends Node

## Fixed opaque slabs already shadow these patches of merchandise. Keep the
## geometry in the colour/depth passes and in local lighting; exclude only its
## redundant contribution to the mall's directional shadow atlas.
const COVER_LAYER := 1 << 19
var planes:Array[Dictionary]=[]
var sun:DirectionalLight3D
var slope:Vector2
var full_direction:Vector3
var grid_step:float=2.
var sheltered_instances:=0
var calibrated:=false
var last_direction:=Vector3.ZERO
var tested_instances:=0

func setup(scene:Node3D)->void:
 name="V39_SunCover"
 sun=scene.get_node_or_null("Daylight") as DirectionalLight3D
 if sun==null:return
 var data:Dictionary=scene.read_json("res://source/v39_stream/opaque-roofs.json")
 if data.is_empty():return
 grid_step=float(data.step)
 var euler:Array=data.sun_angles
 full_direction=Basis.from_euler(Vector3(deg_to_rad(euler[0]),deg_to_rad(euler[1]),deg_to_rad(euler[2]))).z
 slope=Vector2(full_direction.x,full_direction.z)/full_direction.y
 for floor:Dictionary in data.planes:
  var rows:Dictionary={}
  for run:Array in floor.runs:
   var z:=int(run[0])
   if not rows.has(z):rows[z]=[]
   rows[z].append(Vector2i(int(run[1]),int(run[2])))
  planes.append({"h":float(floor.h),"rows":rows})
 calibrated=not planes.is_empty()
 update_light()

func update_light()->void:
 if not calibrated:return
 var direction:=sun.global_transform.basis.z.normalized()
 if direction.is_equal_approx(last_direction):return
 last_direction=direction
 if direction.dot(full_direction)>.999999:
  sun.shadow_caster_mask &= ~COVER_LAYER
 else:
  # Alternate time-of-day or creative lighting invalidates the roof proof.
  sun.shadow_caster_mask |= COVER_LAYER

func _process(_delta:float)->void:
 update_light()

func under_opaque_roof(bounds:AABB)->bool:
 if bounds.size.length_squared()>.01 and bounds.size.x<50. and bounds.size.z<50.:
  var bottom:=bounds.position;var top:=bounds.end
  for layer:Dictionary in planes:
   var h:=float(layer.h)
   if h<top.y+.50:continue
   var a:=slope*(h-bottom.y);var b:=slope*(h-top.y)
   var low:=Vector2(bottom.x,bottom.z)+a.min(b)
   var high:=Vector2(top.x,top.z)+a.max(b)
   var start:=Vector2i(floori(low.x/grid_step),floori(low.y/grid_step))
   var end:=Vector2i(floori(high.x/grid_step),floori(high.y/grid_step))
   var covered:=true
   var rows:Dictionary=layer.rows
   for z in range(start.y,end.y+1):
    var found:=false
    for band:Vector2i in rows.get(z,[]):
     if band.x>start.x:break
     if band.y>=end.x:found=true;break
    if not found:
     covered=false
     break
   if covered:return true
 return false

func prepare(root_node:Node3D)->void:
 if not calibrated:return
 for n:GeometryInstance3D in root_node.find_children("*","GeometryInstance3D",true,false):
  prepare_one(n)

func prepare_one(n:GeometryInstance3D)->void:
 if not calibrated:return
 if n.layers!=1 or n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:return
 if not (n is MeshInstance3D or n is MultiMeshInstance3D):return
 var bounds:AABB=n.global_transform*n.get_aabb()
 tested_instances+=1
 if under_opaque_roof(bounds):
  n.layers=COVER_LAYER
  sheltered_instances+=1
