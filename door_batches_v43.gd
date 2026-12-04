extends Node3D

## Store the repeated visual parts in bounded batches. The interactive door,
## collider and the sign retain their own transform/identity.
const TILE := 48.0
const BAND := 11.0
var box := BoxMesh.new()
var slots: Array[Dictionary] = []

func assemble(records:Array, regular:Material, public_finish:Material, hardware:Material)->void:
 var cells:Dictionary={}
 var finishes:Array[Material]=[regular,public_finish,hardware]
 for i in records.size():
  var row:Dictionary=records[i]
  var p:Vector3=row.center
  var key:=Vector3i(floori(p.x/TILE),floori(p.y/BAND),floori(p.z/TILE))
  if not cells.has(key):cells[key]=[[],[],[]]
  var kind:=1 if row.data.get("amenity_v13",false) else 0
  cells[key][kind].append(i)
  cells[key][2].append(i)
  slots.append({})
 for key:Vector3i in cells:
  var origin:=Vector3((key.x+.5)*TILE,(key.y+.5)*BAND,(key.z+.5)*TILE)
  for kind in 3:
   var members:Array=cells[key][kind]
   if members.is_empty():continue
   var cluster:=MultiMeshInstance3D.new()
   cluster.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
   var batch:=MultiMesh.new()
   batch.transform_format=MultiMesh.TRANSFORM_3D
   batch.mesh=box
   batch.instance_count=members.size()
   cluster.name="Door_%d_%d_%d_%d"%[key.x,key.y,key.z,kind]
   cluster.position=origin
   cluster.material_override=finishes[kind]
   cluster.multimesh=batch
   add_child(cluster)
   for index in members.size():
    var i:int=members[index]
    var w:=float(records[i].data.leaf_width_m)
    var h:=float(records[i].data.height_m)
    var part:=Transform3D(Basis.from_scale(Vector3(.055,.25,.018)),Vector3(w-.10,1.03,-.035)) if kind==2 else Transform3D(Basis.from_scale(Vector3(w,h,.042)),Vector3(w*.5,h*.5+.015,0))
    var binding:=[batch,index,origin,part]
    slots[i][kind]=binding
    move_part(binding,records[i].closed)

func move_part(part:Array,pivot:Transform3D)->void:
 var final:Transform3D=pivot*part[3]
 final.origin-=part[2]
 var batch:MultiMesh=part[0]
 batch.set_instance_transform(part[1],final)

func move_door(index:int,pivot:Transform3D)->void:
 for part:Array in slots[index].values():move_part(part,pivot)
