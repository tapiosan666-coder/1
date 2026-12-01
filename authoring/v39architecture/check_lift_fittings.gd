extends SceneTree
## Isolated Godot physics test of the production lift controller and cabin/landing fabrication.
class TestSite extends Node3D:
 var elevators:Node3D
 var font:Font
 func read_json(path:String)->Variant:return JSON.parse_string(FileAccess.get_file_as_string(path))
func _initialize():call_deferred("run")
func run()->void:
 var site:=TestSite.new();root.add_child(site)
 site.font=load("res://assets/NotoSansCJKjp-Regular.otf")
 var player:=CharacterBody3D.new();site.add_child(player)
 var shape:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new()
 capsule.radius=.30;capsule.height=1.74;shape.shape=capsule;shape.position=Vector3.UP*.87;player.add_child(shape)
 var palette:Dictionary=load("res://assets/v36/runtime-palette.tres").get_meta("materials")
 site.elevators=load("res://elevators_v11.gd").new();site.add_child(site.elevators)
 site.elevators.setup(site.read_json("res://source/elevators-v7.json"),player,palette,site.font)
 var fit=load("res://lift_architecture_v39.gd").new();fit.setup(site,load("res://assets/v39architecture/elevation.tres"))
 var rows:Array=[];var rides:Array=[];var failures:Array=[];var tested_wings:={}
 for idx in site.elevators.records.size():
  var r:Dictionary=site.elevators.records[idx];var d:Dictionary=r.data
  for k in d.stops.size():
   var door:StaticBody3D=r.doors[k]
   fit.update(door.position)
   var id:=str(d.id)+"/"+str(k)
   var label_ok:bool=fit.landings.has(id) and fit.landings[id].display.text==str(d.stops[int(r.current)].label)
   var readable:bool=site.elevators.cabin_displays[d.id].global_basis.determinant()>.98 and fit.landings[id].display.global_basis.determinant()>.98
   var mesh_ok:bool=r.car.has_node("FittedCabin")
   for j in 2:
    var mesh:MeshInstance3D=door.get_meta("panels")[j];var col:CollisionShape3D=door.get_meta("panel_colliders")[j]
    var aabb:=mesh.mesh.get_aabb();var dim:Vector3=col.shape.size
    mesh_ok=mesh_ok and mesh.mesh is ArrayMesh and absf(aabb.size.y-dim.y)<.006 and absf(aabb.size.x-dim.x)<.006 and absf(aabb.size.z-dim.z)<.017 and mesh.position.is_equal_approx(col.position)
   var ok:bool=label_ok and mesh_ok and readable
   rows.append({"lift":d.id,"stop":d.stops[k].label,"correct_stop_and_door_geometry":ok,"cabin_and_hall_text_readable":readable})
   if not ok:failures.append(id)
  if d.wing not in ["A","B","C"] or tested_wings.has(d.wing):continue
  tested_wings[d.wing]=true
  var start:int=r.current;var target:int=start+1;var floor:float=d.stops[target].y
  player.global_position=r.car.position+Vector3.UP*.01
  await physics_frame;await physics_frame
  var accepted:bool=site.elevators.request(idx,target);var closed_seen:=false;var arrow_seen:=false
  for step in 700:
   await physics_frame
   if step%5==0:
    fit.update(player.position)
    var key:=str(d.id)+"/"+str(start)
    arrow_seen=arrow_seen or ("↑" in str(fit.landings[key].display.text))
    closed_seen=closed_seen or (r.state=="moving" and not r.gate.disabled)
   if r.state=="open" and r.current==target:break
  fit.update(player.position)
  var reached:bool=accepted and closed_seen and arrow_seen and r.current==target and r.state=="open" and absf(player.position.y-floor-.01)<.075 and fit.landings[str(d.id)+"/"+str(target)].display.text==d.stops[target].label
  rides.append({"id":d.id,"from":d.stops[start].label,"to":d.stops[target].label,"carried_and_open":reached,"display_moving":arrow_seen,"gate_closed_in_motion":closed_seen})
  if not reached:failures.append(str(d.id)+"-ride")
 var evidence:={"landings":rows.size(),"cabin_templates":fit.models.size(),"visible_lifts":fit.cars.size(),"failures":failures,"rides":rides,"rows":rows,"isolated_lift_physics":true,"human_playtest":false}
 var path:=OS.get_cmdline_user_args()[0];var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(evidence));f.close()
 print("LIFT_FITTING_TEST ",rows.size()," landings ",rides," failures=",failures);site.queue_free();await process_frame;quit(1 if not failures.is_empty() else 0)
