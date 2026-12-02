extends SceneTree
## Re-home the sign and its two original feet as one assembly. The legacy C layout
## filtered out unsupported benches but had already baked these three signs parts.
const AREA := "res://assets/v41/roof-rest/"
const BOARD := "d28af347c088b8a11ca572f93411d5bb6c9e0e8fd46900a0449eeb21b7db8021"
const POST := "7b1fed4d32907e131143c07ed6c6b77c00a34f7cd23175ee11e99040565e7441"
var host := Node3D.new()
var stream=preload("res://world_stream_v30.gd").new()
var choices:Array
var plans:Array=[]
var lifts:Dictionary={}
var replacements:Dictionary={}
var counts:Dictionary={}
var world:PhysicsDirectSpaceState3D

func data(path:String):return JSON.parse_string(FileAccess.get_file_as_string(path))
func save_json(path:String,value)->void:
 var f:=FileAccess.open(path,FileAccess.WRITE)
 f.store_string(JSON.stringify(value))
func _initialize()->void:call_deferred("run")
func run()->void:
 choices=data(OS.get_cmdline_user_args()[0])
 root.add_child(host)
 stream.definitions=data("res://assets/v30/world/index.json").zones
 stream.cleaned_namespace=data("res://source/v40_stream/clean.json").namespace
 stream.invalid_v31_scenes=data("res://source/v32/cache-policy.json").invalid_v31_scene_ids
 stream.clean_proof=data("res://source/v40_stream/clean.json").rows
 stream.movement_cells=data("res://assets/v40/stream/es_cells/index.json")
 stream.shell_overrides=data("res://assets/v40/stream/world-overrides.json")
 for r in data("res://source/v33/prepared-world.json").rows:stream.prepared_world[r.id]=r.path
 for d in stream.definitions:
  if d.tier!="physics" or not relevant(d):continue
  host.add_child(load(stream.scene_path(d)).instantiate())
 for i in 4:await physics_frame
 world=host.get_world_3d().direct_space_state
 for car in data("res://source/elevators-v7.json"):lifts[car.id]=car
 for h in choices:
  if not choose(h):
   push_error("No supported reader and bench position for "+str(h.id));quit(2);return
 for d in stream.definitions:
  if not (d.tier in ["detail","interior"] and d.level==3 and relevant(d)):continue
  migrate_cell(d)
 var catalog:Array=[]
 for h in plans:
  if counts.get(h.id,0)!=4:
   push_error("Expected label, panel, two posts for %s; found %s"%[h.id,counts.get(h.id,0)]);quit(3);return
  var path:=AREA+str(h.core)+"-seat.tscn"
  var seat:=make_seat(h)
  var packed:=PackedScene.new()
  if packed.pack(seat)!=OK or ResourceSaver.save(packed,path)!=OK:quit(4);return
  seat.free()
  catalog.append([path,h.position[0],16.4,h.position[2],1.55])
 save_json(AREA+"mounts.json",plans)
 save_json(AREA+"cells.json",replacements)
 save_json(AREA+"index.json",catalog)
 print("Relocated ",counts," seats ",catalog.size()," staged cells ",replacements.size())
 host.free();stream.free();quit()

func relevant(d:Dictionary)->bool:
 for h in choices:
  if absf((d.x+.5)*48.-h.old[0])<43. and absf((d.z+.5)*48.-h.old[2])<43.:return true
 return false
func basis_of(n:Vector3)->Basis:return Basis(Vector3.UP.cross(n),Vector3.UP,n)
func choose(h:Dictionary)->bool:
 var capsule:=PhysicsShapeQueryParameters3D.new()
 var envelope:=BoxShape3D.new()
 envelope.size=Vector3(2.09,1.9,1.92)
 capsule.shape=envelope
 for c in h.candidates:
  var at:=Vector3(c[0],16.4,c[1])
  var n:=Vector3(c[2],0,c[3]).normalized()
  var basis:=basis_of(n)
  var supported:=true
  for x:float in [-1.03,0.,1.03]:
   for z:float in [-.65,.15,1.2]:
    var base:=at+basis*Vector3(x,0,z)
    var q:=PhysicsRayQueryParameters3D.create(base+Vector3.UP*.16,base-Vector3.UP*.14,1)
    var hit:=world.intersect_ray(q)
    if hit.is_empty() or hit.normal.y<.94 or absf(hit.position.y-16.4)>.055:
     supported=false;break
   if not supported:break
  if not supported:continue
  capsule.transform=Transform3D(basis,at+n*.31+Vector3.UP*1.0)
  if not world.intersect_shape(capsule,1).is_empty():continue
  var path:=preload("res://authoring/v41/signs/roof_lobby_route.gd").route(world,at,n,lifts["C-"+str(h.core)])
  if path.size()<2:continue
  var route_length:=0.
  for i in range(1,path.size()):route_length+=path[i].distance_to(path[i-1])
  plans.append({"id":h.id,"route_m":snappedf(route_length,.01),"core":h.core,"old":h.old,"old_n":h.old_n,"position":[at.x,at.y,at.z],"normal":[n.x,n.z],"arrow":preload("res://authoring/v41/signs/roof_lobby_route.gd").arrow(path,n)})
  return true
 return false

func relocation(h)->Transform3D:
 var old_n:=Vector3(h.old_n[0],0,h.old_n[1]).normalized()
 var n:=Vector3(h.normal[0],0,h.normal[1]).normalized()
 var p:=Vector3(h.position[0],h.position[1],h.position[2])
 var old_p:=Vector3(h.old[0],h.old[1],h.old[2])
 var old_sign:=old_p+Vector3.UP*2.2+old_n*.4
 var new_sign:=p+Vector3.UP*2.2-n*.49
 return Transform3D(basis_of(n),new_sign)*Transform3D(basis_of(old_n),old_sign).affine_inverse()

func find_hub(p:Vector3)->Dictionary:
 for h in plans:
  var origin:=Vector3(h.old[0],h.old[1],h.old[2])
  if Vector2(p.x-origin.x,p.z-origin.z).length()<1.41 and p.y>origin.y+.67 and p.y<origin.y+2.28:return h
 return {}

func migrate_cell(d:Dictionary)->void:
 var cell=load(stream.scene_path(d)).instantiate()
 host.add_child(cell)
 var changed:=false
 for node in cell.find_children("*","Node3D",true,false):
  if node is Label3D:
   var h:=find_hub(node.global_position)
   if h.is_empty() or not node.text.contains(h.core) or not node.text.contains("屋上デッキ"):continue
   node.global_transform=relocation(h)*node.global_transform
   node.text="屋上デッキ / 休憩所\nEVロビー %s %s"%[h.arrow,h.core]
   counts[h.id]=counts.get(h.id,0)+1;changed=true
  elif node is MultiMeshInstance3D:
   var original:MultiMesh=node.multimesh
   var mesh_key:=original.mesh.resource_path.get_file().get_basename()
   if mesh_key not in [BOARD,POST]:continue
   var copy:MultiMesh
   for i in original.instance_count:
    var transform:Transform3D=node.global_transform*original.get_instance_transform(i)
    var h:=find_hub(transform.origin)
    if h.is_empty():continue
    if copy==null:copy=original.duplicate()
    copy.set_instance_transform(i,node.global_transform.affine_inverse()*relocation(h)*transform)
    counts[h.id]=counts.get(h.id,0)+1;changed=true
   if copy:
    var bounds:=AABB()
    for i in copy.instance_count:
     var inst:=copy.get_instance_transform(i)*copy.mesh.get_aabb()
     bounds=inst if i==0 else bounds.merge(inst)
    copy.custom_aabb=bounds
    node.multimesh=copy
 if changed:
  var packed:=PackedScene.new()
  var path:String=AREA+d.id+".scn"
  if packed.pack(cell)!=OK or ResourceSaver.save(packed,path,ResourceSaver.FLAG_COMPRESS)!=OK:
   push_error("Could not write "+path);quit(5);return
  replacements[d.id]=path
 cell.free()

func box(root3:Node3D,owner_node:Node3D,where:Vector3,size:Vector3,mat:Material)->void:
 var part:=MeshInstance3D.new()
 var mesh:=BoxMesh.new()
 mesh.size=size
 mesh.material=mat
 part.mesh=mesh;part.position=where;root3.add_child(part);part.owner=owner_node

func make_seat(h:Dictionary)->Node3D:
 var assembly:=Node3D.new()
 assembly.name=str(h.core)+"_RoofRest"
 var frame:=Node3D.new()
 var n:=Vector3(h.normal[0],0,h.normal[1])
 frame.transform=Transform3D(basis_of(n),Vector3(h.position[0],h.position[1],h.position[2]))
 assembly.add_child(frame);frame.owner=assembly
 var metal:=StandardMaterial3D.new()
 metal.albedo_color=Color("#3a5856");metal.metallic=.55;metal.roughness=.61
 var woods:Array[StandardMaterial3D]=[]
 for tone:String in ["#aa7045","#bd8959","#a76f4c"]:
  var wood:=StandardMaterial3D.new();wood.albedo_color=Color(tone);wood.roughness=.67;woods.append(wood)
 for i in 5:box(frame,assembly,Vector3(0,.457,-.22+i*.104),Vector3(1.94,.057,.094),woods[i%3])
 for i in 3:box(frame,assembly,Vector3(0,.65+i*.084,-.284-i*.018),Vector3(1.94,.071,.052),woods[(i+2)%3])
 for side:float in [-.71,.71]:
  box(frame,assembly,Vector3(side,.040,-.03),Vector3(.13,.08,.52),metal)
  box(frame,assembly,Vector3(side,.223,-.03),Vector3(.084,.35,.096),metal)
  box(frame,assembly,Vector3(side,.408,-.03),Vector3(.12,.05,.52),metal)
  var back:=Node3D.new();frame.add_child(back);back.owner=assembly
  back.position=Vector3(side,.425,-.275);back.rotation.x=-.16
  box(back,assembly,Vector3(0,.195,0),Vector3(.064,.39,.044),metal)
 var body:=StaticBody3D.new();frame.add_child(body);body.owner=assembly
 var col:=CollisionShape3D.new();var collision:=BoxShape3D.new()
 collision.size=Vector3(1.94,.83,.62)
 col.shape=collision;col.position=Vector3(0,.415,-.057)
 body.add_child(col);col.owner=assembly
 return assembly
