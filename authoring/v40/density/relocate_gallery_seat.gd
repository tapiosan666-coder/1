extends SceneTree
const PATH := "res://assets/v38/districts/2F_11_-2.scn"
const OLD := Vector3(352.07, 5.527, -56.454)
const NEW := Vector3(355.5, 5.527, -59.0)
const SHIFT := NEW-OLD
var changed:=[]
func inputs(r:Node3D)->Dictionary:
 var values:={}
 for n in r.get_children():
  if n is MultiMeshInstance3D:
   var mm=n.multimesh
   for i in mm.instance_count:
    var key="%s/%d"%[n.name,i]
    values[key]=[mm.mesh.resource_path,r.transform*n.transform*mm.get_instance_transform(i)]
  if n is StaticBody3D:
   for c in n.get_children():
    if c is CollisionShape3D:
     values[str(n.name)+"/"+str(c.name)]=[c.shape.get_class(),r.transform*n.transform*c.transform]
 return values
func _initialize()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 var orig=ResourceLoader.load(PATH,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP)
 var scene:Node3D=orig.instantiate()
 var before:=inputs(scene)
 for n in scene.get_children():
  if n is MultiMeshInstance3D:
   var mm=n.multimesh
   if not mm.mesh.resource_path.get_file() in ["civic-0-0.res","potted_plant_04-0.res"]:continue
   var expected:=OLD if mm.mesh.resource_path.ends_with("civic-0-0.res") else OLD+Basis(Vector3.UP,1.546)*Vector3(1.04,.608,0.)
   for i in mm.instance_count:
    var frame:Transform3D=mm.get_instance_transform(i)
    if ((scene.transform*n.transform)*frame.origin).distance_to(expected)>.002:continue
    changed.append("%s/%d"%[n.name,i])
    frame.origin+=(scene.transform*n.transform).basis.inverse()*SHIFT;mm.set_instance_transform(i,frame)
    var bounds:AABB=mm.get_instance_transform(0)*mm.mesh.get_aabb()
    for j in range(1,mm.instance_count):bounds=bounds.merge(mm.get_instance_transform(j)*mm.mesh.get_aabb())
    mm.custom_aabb=bounds.grow(.05)
  if n is StaticBody3D:
   for c in n.get_children():
    if not (c is CollisionShape3D and c.shape is BoxShape3D):continue
    var size:Vector3=c.shape.size
    var local:Vector3
    if size.is_equal_approx(Vector3(.61,.5,.64)):local=Vector3(1.04,.25,0.)
    elif size.is_equal_approx(Vector3(2.54,.75,.74)):local=Vector3(-.52,.375,0.)
    else:continue
    var expected:=OLD+Basis(Vector3.UP,1.546)*local
    if ((scene.transform*n.transform)*c.position).distance_to(expected)>.002:continue
    changed.append(str(n.name)+"/"+str(c.name))
    c.position+=(scene.transform*n.transform).basis.inverse()*SHIFT
 if changed.is_empty():
  var found:=false
  for node in scene.get_children():
   if node is MultiMeshInstance3D and node.multimesh.mesh.resource_path.ends_with("civic-0-0.res"):
    for i in node.multimesh.instance_count:
     var frame:Transform3D=scene.transform*node.transform*node.multimesh.get_instance_transform(i)
     if frame.origin.distance_to(NEW)<.002:found=true
  if found:scene.free();print("Gallery bench already at its recorded position.");quit();return
 if changed.size()!=4:push_error("Expected two visual/two physical components: "+str(changed));quit(2);return
 var updated:=PackedScene.new();assert(updated.pack(scene)==OK);assert(ResourceSaver.save(updated,PATH,ResourceSaver.FLAG_COMPRESS)==OK)
 scene.free()
 var result=ResourceLoader.load(PATH,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP).instantiate()
 var after:=inputs(result)
 assert(after.size()==before.size())
 for key in before:
  assert(after.has(key))
  assert(before[key][0]==after[key][0])
  var initial:Transform3D=before[key][1];var final:Transform3D=after[key][1]
  assert(initial.basis.is_equal_approx(final.basis))
  var shift:=SHIFT if key in changed else Vector3.ZERO
  assert((final.origin-initial.origin).distance_to(shift)<.0001)
 print("BAY_RELOCATED ",changed.size()," changed; ",after.size()-changed.size()," unchanged instances/colliders; ",changed)
 result.free();quit()
